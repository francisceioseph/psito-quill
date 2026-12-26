package org.psito.quill.bolso

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors

/**
 * A ponte com o Android (a porta `Phone`, em `lib/src/phone.dart`): a pasta
 * particular do app e o seletor de pastas do sistema, que dá acesso só à pasta
 * escolhida e dispensa permissão. O livro é copiado e a original não muda.
 * E o link do QR do computador (D-129). O que não precisa da tela está no
 * [PhoneBridge].
 */
class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var pendingScan: MethodChannel.Result? = null
    private var channel: MethodChannel? = null
    private var link: String? = null
    private val copier = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Dois acertos na mesma pasta, nunca: o do fundo sai antes deste começar.
        SyncJob.stopHeadless()
        val bridge = PhoneBridge(applicationContext)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PhoneBridge.CHANNEL)
        this.channel = channel
        live = channel
        channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickBook" -> pick(result)
                    "scanCode" -> scan(call.arguments as Map<*, *>, result)
                    "takeLink" -> {
                        result.success(link)
                        link = null
                    }
                    else -> if (!bridge.handle(call, result)) result.notImplemented()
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

    /** O link de parear ou de anotar de [intent]; o de uma volta pelos recentes já foi usado. */
    private fun linkOf(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_VIEW) return null
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        return intent.data?.takeIf { it.scheme == "psitoquill" }?.toString()
    }

    override fun onDestroy() {
        if (live === channel) live = null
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

    /** A tela da câmera ([ScanActivity]), com os textos [texts] já na língua da pessoa. */
    private fun scan(texts: Map<*, *>, result: MethodChannel.Result) {
        if (pendingScan != null) {
            result.error("busy", null, null)
            return
        }
        pendingScan = result
        val intent = Intent(this, ScanActivity::class.java)
        for ((k, v) in texts) intent.putExtra(k as String, v as String)
        @Suppress("DEPRECATION")
        startActivityForResult(intent, SCAN)
    }

    @Deprecated("A FlutterActivity não é uma ComponentActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == SCAN) {
            val scan = pendingScan ?: return
            pendingScan = null
            when (resultCode) {
                ScanActivity.DENIED -> scan.error("camera-denied", null, null)
                ScanActivity.FAILED -> scan.error("camera-failed", null, null)
                else -> scan.success(data?.getStringExtra(ScanActivity.CODE))
            }
            return
        }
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

    companion object {
        /** O canal do app na memória; null se a tela não existe. */
        var live: MethodChannel? = null
            private set
        private const val PICK = 4201
        private const val SCAN = 4202
        private val FOLDERS = setOf("capitulos", "rascunhos", "referencia", "notas")
    }
}
