package org.psito.quill.bolso

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.net.Inet4Address
import java.util.concurrent.Executors

/**
 * A ponte com o Android (a porta `Phone`, em `lib/src/phone.dart`): a pasta
 * particular do app e o seletor de pastas do sistema, que dá acesso só à pasta
 * escolhida e dispensa permissão. O livro é copiado e a original não muda.
 * E, para o acerto com o computador (D-129), o link do QR e a busca do
 * endereço dele na rede local (mDNS).
 */
class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var channel: MethodChannel? = null
    private var link: String? = null
    private val copier = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        this.channel = channel
        channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "filesDir" -> result.success(filesDir.path)
                    "pickBook" -> pick(result)
                    "deviceName" -> result.success(deviceName())
                    "takeLink" -> {
                        result.success(link)
                        link = null
                    }
                    "findComputer" -> find(call.arguments as String, result)
                    else -> result.notImplemented()
                }
            }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) link = linkOf(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        linkOf(intent)?.let { channel?.invokeMethod("link", it) }
    }

    /** O link de parear de [intent]; o de uma volta pelos recentes já foi usado. */
    private fun linkOf(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_VIEW) return null
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        return intent.data?.takeIf { it.scheme == "psitoquill" }?.toString()
    }

    /** A marca e o modelo, e não o nome que a pessoa deu ao aparelho. */
    private fun deviceName(): String {
        val maker = Build.MANUFACTURER.replaceFirstChar { it.uppercase() }
        return if (Build.MODEL.startsWith(maker, ignoreCase = true)) Build.MODEL else "$maker ${Build.MODEL}"
    }

    /** O endereço ("192.168.0.5:48231") do serviço [name]; null se não aparece a tempo. */
    private fun find(name: String, result: MethodChannel.Result) {
        val nsd = getSystemService(NSD_SERVICE) as NsdManager
        val main = Handler(Looper.getMainLooper())
        var listener: NsdManager.DiscoveryListener? = null
        var answered = false
        fun finish(address: String?) = main.post {
            if (!answered) {
                answered = true
                main.removeCallbacksAndMessages(null)
                try {
                    listener?.let { nsd.stopServiceDiscovery(it) }
                } catch (e: IllegalArgumentException) {
                    // A busca nem começou.
                }
                result.success(address)
            }
        }
        val resolver = object : NsdManager.ResolveListener {
            override fun onResolveFailed(info: NsdServiceInfo, error: Int) { finish(null) }

            @Suppress("DEPRECATION")
            override fun onServiceResolved(info: NsdServiceInfo) {
                val host = info.host as? Inet4Address
                finish(host?.let { "${it.hostAddress}:${info.port}" })
            }
        }
        listener = object : NsdManager.DiscoveryListener {
            private var resolving = false
            override fun onDiscoveryStarted(type: String) {}
            override fun onDiscoveryStopped(type: String) {}
            override fun onStartDiscoveryFailed(type: String, error: Int) { finish(null) }
            override fun onStopDiscoveryFailed(type: String, error: Int) {}
            override fun onServiceLost(info: NsdServiceInfo) {}
            override fun onServiceFound(info: NsdServiceInfo) {
                if (resolving || info.serviceName != name) return
                resolving = true
                @Suppress("DEPRECATION")
                nsd.resolveService(info, resolver)
            }
        }
        main.postDelayed({ finish(null) }, FIND_MS)
        nsd.discoverServices(SERVICE, NsdManager.PROTOCOL_DNS_SD, listener)
    }

    override fun onDestroy() {
        copier.shutdown()
        super.onDestroy()
    }

    private fun pick(result: MethodChannel.Result) {
        if (pending != null) {
            result.error("busy", null, null)
            return
        }
        pending = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), PICK)
        } catch (e: ActivityNotFoundException) {
            pending = null
            result.error("no-picker", null, null)
        }
    }

    @Deprecated("A FlutterActivity não é uma ComponentActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pending ?: return
        pending = null
        val tree = data?.data
        if (resultCode != Activity.RESULT_OK || tree == null) {
            result.success(null)
            return
        }
        copier.execute {
            val target = File(filesDir, "entrada-${System.currentTimeMillis()}")
            val answer: () -> Unit = try {
                val name = copyBook(tree, target)
                if (name == null) {
                    { result.error("not-a-book", null, null) }
                } else {
                    { result.success(mapOf("dir" to target.path, "name" to name)) }
                }
            } catch (e: Exception) {
                // Só o tipo: a mensagem de uma exceção traz caminhos.
                target.deleteRecursively();
                { result.error("copy-failed", e.javaClass.simpleName, null) }
            }
            runOnUiThread(answer)
        }
    }

    private class Entry(val id: String, val name: String, val isFolder: Boolean)

    /** Copia o livro de [tree] para [target]; null se a pasta não é um livro. */
    private fun copyBook(tree: Uri, target: File): String? {
        val root = DocumentsContract.getTreeDocumentId(tree)
        val entries = list(tree, root)
        if (entries.none { !it.isFolder && it.name == "livro.json" }) return null
        for (e in entries) {
            if (e.isFolder) {
                // As versões e a lixeira ficam no computador.
                if (e.name in FOLDERS) copyFolder(tree, e.id, File(target, e.name))
            } else if (e.name == "livro.json") {
                copyFile(tree, e.id, File(target, e.name))
            }
        }
        return nameOf(tree, root)
    }

    private fun copyFolder(tree: Uri, id: String, target: File) {
        for (e in list(tree, id)) {
            if (!e.isFolder && e.name.endsWith(".odt")) {
                copyFile(tree, e.id, File(target, e.name))
            }
        }
    }

    private fun copyFile(tree: Uri, id: String, target: File) {
        target.parentFile?.mkdirs()
        val source = contentResolver.openInputStream(DocumentsContract.buildDocumentUriUsingTree(tree, id))
            ?: throw IOException()
        source.use { from -> target.outputStream().use { from.copyTo(it) } }
    }

    private fun list(tree: Uri, id: String): List<Entry> {
        val out = mutableListOf<Entry>()
        val cursor = contentResolver.query(
            DocumentsContract.buildChildDocumentsUriUsingTree(tree, id),
            arrayOf(Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME, Document.COLUMN_MIME_TYPE),
            null, null, null,
        ) ?: throw IOException()
        cursor.use {
            while (it.moveToNext()) {
                val name = it.getString(1) ?: continue
                // Quem dá os nomes é outro app: nenhum sai da pasta do livro.
                if (name.contains('/') || name.startsWith(".")) continue
                out.add(Entry(it.getString(0), name, it.getString(2) == Document.MIME_TYPE_DIR))
            }
        }
        return out
    }

    private fun nameOf(tree: Uri, id: String): String {
        val uri = DocumentsContract.buildDocumentUriUsingTree(tree, id)
        contentResolver.query(uri, arrayOf(Document.COLUMN_DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst()) return it.getString(0) ?: ""
        }
        return ""
    }

    private companion object {
        const val CHANNEL = "org.psito.quill.bolso/telefone"
        const val PICK = 4201
        const val SERVICE = "_psitoquill._tcp"
        const val FIND_MS = 5000L
        val FOLDERS = setOf("capitulos", "rascunhos", "referencia", "notas")
    }
}
