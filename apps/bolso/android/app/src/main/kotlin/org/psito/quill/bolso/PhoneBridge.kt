package org.psito.quill.bolso

import android.app.job.JobInfo
import android.app.job.JobScheduler
import android.content.ComponentName
import android.content.Context
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.net.Inet4Address

/**
 * O que o app pede ao Android e não depende da tela: serve à [MainActivity] e
 * ao trabalho do fundo ([SyncJob]). A busca do endereço do computador na rede
 * local é por mDNS (D-129).
 */
class PhoneBridge(private val context: Context) {
    /** true se o pedido era daqui. */
    fun handle(call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
            "filesDir" -> result.success(context.filesDir.path)
            "deviceName" -> result.success(deviceName())
            "findComputer" -> find(call.arguments as String, result)
            "scheduleSync" -> {
                schedule(call.arguments as Boolean)
                result.success(null)
            }
            else -> return false
        }
        return true
    }

    /**
     * Marca ou desmarca o acerto de tempos em tempos (D-134): só numa rede sem
     * tarifa e com a bateria boa. O já marcado fica como está, senão cada
     * volta ao app recomeçaria a espera.
     */
    private fun schedule(on: Boolean) {
        val jobs = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
        if (!on) return jobs.cancel(JOB)
        if (jobs.allPendingJobs.any { it.id == JOB }) return
        jobs.schedule(
            JobInfo.Builder(JOB, ComponentName(context, SyncJob::class.java))
                .setPeriodic(JobInfo.getMinPeriodMillis())
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_UNMETERED)
                .setRequiresBatteryNotLow(true)
                .setPersisted(true)
                .build(),
        )
    }

    /** A marca e o modelo, e não o nome que a pessoa deu ao aparelho. */
    private fun deviceName(): String {
        val maker = Build.MANUFACTURER.replaceFirstChar { it.uppercase() }
        return if (Build.MODEL.startsWith(maker, ignoreCase = true)) Build.MODEL else "$maker ${Build.MODEL}"
    }

    /** O endereço ("192.168.0.5:48231") do serviço [name]; null se não aparece a tempo. */
    private fun find(name: String, result: MethodChannel.Result) {
        val nsd = context.getSystemService(Context.NSD_SERVICE) as NsdManager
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

    companion object {
        const val CHANNEL = "org.psito.quill.bolso/telefone"
        private const val JOB = 1
        private const val SERVICE = "_psitoquill._tcp"
        private const val FIND_MS = 5000L
    }
}
