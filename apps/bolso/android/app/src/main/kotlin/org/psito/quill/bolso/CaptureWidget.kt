package org.psito.quill.bolso

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews

/** O botão "Anotar uma ideia" da tela de início (D-140): abre o app já na folha de anotar. */
class CaptureWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val open = Intent(Intent.ACTION_VIEW, Uri.parse("psitoquill://anotar"), context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val views = RemoteViews(context.packageName, R.layout.widget_anotar)
        views.setOnClickPendingIntent(
            R.id.anotar,
            PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE),
        )
        manager.updateAppWidget(ids, views)
    }
}
