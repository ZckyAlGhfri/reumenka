package com.reumenka.reumenka

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.os.SystemClock
import android.view.KeyEvent

class ReumenkaWidget4x1Provider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        ReumenkaWidgetHelper.updateAllWidgets(context)
    }
}

class ReumenkaWidget4x2Provider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        ReumenkaWidgetHelper.updateAllWidgets(context)
    }
}

class ReumenkaWidgetActionReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_PREV = "com.reumenka.reumenka.WIDGET_PREV"
        const val ACTION_PLAY_PAUSE = "com.reumenka.reumenka.WIDGET_PLAY_PAUSE"
        const val ACTION_NEXT = "com.reumenka.reumenka.WIDGET_NEXT"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return

        if (!ReumenkaWidgetHelper.hasSavedTrack(context)) {
            val launch = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            context.startActivity(launch)
            return
        }

        val keyCode = when (action) {
            ACTION_PREV -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
            ACTION_PLAY_PAUSE -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
            ACTION_NEXT -> KeyEvent.KEYCODE_MEDIA_NEXT
            else -> return
        }

        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        val eventTime = SystemClock.uptimeMillis()
        audioManager?.dispatchMediaKeyEvent(KeyEvent(eventTime, eventTime, KeyEvent.ACTION_DOWN, keyCode, 0))
        audioManager?.dispatchMediaKeyEvent(KeyEvent(eventTime, eventTime, KeyEvent.ACTION_UP, keyCode, 0))
    }
}
