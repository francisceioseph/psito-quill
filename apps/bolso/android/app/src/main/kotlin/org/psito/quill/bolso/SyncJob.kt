package org.psito.quill.bolso

import android.app.job.JobParameters
import android.app.job.JobService
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * O acerto com o app fechado (D-134). Com o app na memória, quem acerta é ele;
 * senão, um motor do Flutter sem tela roda o `backgroundSync` do `main.dart`
 * e sai. Nunca os dois: abrir o app encerra este ([stopHeadless]).
 */
class SyncJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        val app = MainActivity.live
        if (app != null) {
            app.invokeMethod("sync", null, object : MethodChannel.Result {
                override fun success(result: Any?) = jobFinished(params, false)
                override fun error(code: String, message: String?, details: Any?) = jobFinished(params, false)
                override fun notImplemented() = jobFinished(params, false)
            })
            return true
        }
        if (engine != null) return false
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(applicationContext)
        loader.ensureInitializationComplete(applicationContext, null)
        // Sem plugins e sem tela: só o canal do telefone.
        val e = FlutterEngine(applicationContext, null, false)
        engine = e
        running = this to params
        val bridge = PhoneBridge(applicationContext)
        MethodChannel(e.dartExecutor.binaryMessenger, PhoneBridge.CHANNEL).setMethodCallHandler { call, result ->
            when {
                call.method == "syncDone" -> {
                    result.success(null)
                    stopHeadless()
                }
                !bridge.handle(call, result) -> result.notImplemented()
            }
        }
        e.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "backgroundSync"),
        )
        return true
    }

    /** O sistema tirou a vez (saiu do Wi-Fi, acabou o tempo): fica para a próxima. */
    override fun onStopJob(params: JobParameters): Boolean {
        if (running?.second?.jobId == params.jobId) {
            running = null
            stopHeadless()
        }
        return false
    }

    companion object {
        // Tudo na thread principal, a do sistema e a dos canais.
        private var engine: FlutterEngine? = null
        private var running: Pair<SyncJob, JobParameters>? = null

        /** Encerra o motor do fundo. Toda gravação dele é atômica. */
        fun stopHeadless() {
            engine?.destroy()
            engine = null
            running?.let { (job, params) -> job.jobFinished(params, false) }
            running = null
        }
    }
}
