package com.reumenka.reumenka

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.widget.RemoteViews
import java.io.File

object ReumenkaWidgetHelper {
    private const val PREFS_NAME = "reumenka_widget_prefs"
    private const val KEY_TITLE = "title"
    private const val KEY_ARTIST = "artist"
    private const val KEY_IS_PLAYING = "is_playing"
    private const val KEY_ART_PATH = "art_path"

    const val EXTRA_WIDGET_ROUTE = "reumenka_widget_route"

    fun saveAndRefresh(
        context: Context,
        title: String,
        artist: String,
        isPlaying: Boolean,
        artPath: String?
    ) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putString(KEY_TITLE, title)
            .putString(KEY_ARTIST, artist)
            .putBoolean(KEY_IS_PLAYING, isPlaying)
            .putString(KEY_ART_PATH, artPath ?: "")
            .apply()

        updateAllWidgets(context)
    }

    fun hasSavedTrack(context: Context): Boolean {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return !prefs.getString(KEY_TITLE, "").isNullOrBlank()
    }

    fun updateAllWidgets(context: Context) {
        val appWidgetManager = AppWidgetManager.getInstance(context)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

        val title = prefs.getString(KEY_TITLE, null)?.takeIf { it.isNotBlank() } ?: "Reumenka"
        val artist = prefs.getString(KEY_ARTIST, null)?.takeIf { it.isNotBlank() }
            ?: "Ketuk untuk memutar musik"
        val isPlaying = prefs.getBoolean(KEY_IS_PLAYING, false)
        val artPath = prefs.getString(KEY_ART_PATH, "") ?: ""
        val artBitmap = loadBoundedBitmap(context, artPath)

        // Update 4x1 widgets
        val ids4x1 = appWidgetManager.getAppWidgetIds(
            ComponentName(context, ReumenkaWidget4x1Provider::class.java)
        )
        if (ids4x1.isNotEmpty()) {
            val views = build4x1Views(context, title, artist, isPlaying, artBitmap)
            appWidgetManager.updateAppWidget(ids4x1, views)
        }

        // Update 4x2 widgets
        val ids4x2 = appWidgetManager.getAppWidgetIds(
            ComponentName(context, ReumenkaWidget4x2Provider::class.java)
        )
        if (ids4x2.isNotEmpty()) {
            val views = build4x2Views(context, title, artist, isPlaying, artBitmap)
            appWidgetManager.updateAppWidget(ids4x2, views)
        }
    }

    private fun build4x1Views(
        context: Context,
        title: String,
        artist: String,
        isPlaying: Boolean,
        artBitmap: Bitmap?
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_reumenka_4x1)
        views.setTextViewText(R.id.widget_title_4x1, title)
        views.setTextViewText(R.id.widget_artist_4x1, artist)
        views.setImageViewResource(
            R.id.widget_play_4x1,
            if (isPlaying) R.drawable.ic_widget_pause else R.drawable.ic_widget_play
        )
        if (artBitmap != null) {
            views.setImageViewBitmap(R.id.widget_art_4x1, artBitmap)
        } else {
            views.setImageViewResource(R.id.widget_art_4x1, R.drawable.ic_widget_music_note)
        }

        val openAppIntent = createLaunchIntent(context, null, 100)
        views.setOnClickPendingIntent(R.id.widget_art_4x1, openAppIntent)
        views.setOnClickPendingIntent(R.id.widget_info_4x1, openAppIntent)
        views.setOnClickPendingIntent(R.id.widget_logo_4x1, openAppIntent)

        views.setOnClickPendingIntent(
            R.id.widget_prev_4x1,
            createActionIntent(context, ReumenkaWidgetActionReceiver.ACTION_PREV, 101)
        )
        views.setOnClickPendingIntent(
            R.id.widget_play_4x1,
            createActionIntent(context, ReumenkaWidgetActionReceiver.ACTION_PLAY_PAUSE, 102)
        )
        views.setOnClickPendingIntent(
            R.id.widget_next_4x1,
            createActionIntent(context, ReumenkaWidgetActionReceiver.ACTION_NEXT, 103)
        )

        return views
    }

    private fun build4x2Views(
        context: Context,
        title: String,
        artist: String,
        isPlaying: Boolean,
        artBitmap: Bitmap?
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_reumenka_4x2)
        views.setTextViewText(R.id.widget_title_4x2, title)
        views.setTextViewText(R.id.widget_artist_4x2, artist)
        views.setImageViewResource(
            R.id.widget_play_4x2,
            if (isPlaying) R.drawable.ic_widget_pause else R.drawable.ic_widget_play
        )
        if (artBitmap != null) {
            views.setImageViewBitmap(R.id.widget_art_4x2, artBitmap)
        } else {
            views.setImageViewResource(R.id.widget_art_4x2, R.drawable.ic_widget_music_note)
        }

        views.setOnClickPendingIntent(
            R.id.widget_info_4x2,
            createLaunchIntent(context, null, 200)
        )
        views.setOnClickPendingIntent(
            R.id.widget_prev_4x2,
            createActionIntent(context, ReumenkaWidgetActionReceiver.ACTION_PREV, 201)
        )
        views.setOnClickPendingIntent(
            R.id.widget_play_4x2,
            createActionIntent(context, ReumenkaWidgetActionReceiver.ACTION_PLAY_PAUSE, 202)
        )
        views.setOnClickPendingIntent(
            R.id.widget_next_4x2,
            createActionIntent(context, ReumenkaWidgetActionReceiver.ACTION_NEXT, 203)
        )

        views.setOnClickPendingIntent(
            R.id.widget_btn_shuffle_4x2,
            createLaunchIntent(context, "shuffle_all", 210)
        )
        views.setOnClickPendingIntent(
            R.id.widget_btn_fav_4x2,
            createLaunchIntent(context, "favorites", 211)
        )
        views.setOnClickPendingIntent(
            R.id.widget_btn_recent_4x2,
            createLaunchIntent(context, "recent", 212)
        )
        views.setOnClickPendingIntent(
            R.id.widget_btn_stats_4x2,
            createLaunchIntent(context, "stats", 213)
        )

        return views
    }

    fun createLaunchIntent(context: Context, route: String?, requestCode: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
            if (route != null) {
                putExtra(EXTRA_WIDGET_ROUTE, route)
            }
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getActivity(context, requestCode, intent, flags)
    }

    private fun createActionIntent(context: Context, action: String, requestCode: Int): PendingIntent {
        val intent = Intent(context, ReumenkaWidgetActionReceiver::class.java).apply {
            this.action = action
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getBroadcast(context, requestCode, intent, flags)
    }

    private fun loadBoundedBitmap(context: Context, artPath: String): Bitmap? {
        if (artPath.isBlank()) return null
        return try {
            val filePath = if (artPath.startsWith("file://")) {
                Uri.parse(artPath).path ?: ""
            } else {
                artPath
            }
            if (filePath.isBlank()) return null
            val file = File(filePath)
            if (!file.exists()) return null

            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.absolutePath, bounds)
            var sampleSize = 1
            while (bounds.outWidth / sampleSize > 160 || bounds.outHeight / sampleSize > 160) {
                sampleSize *= 2
            }
            val opts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
            BitmapFactory.decodeFile(file.absolutePath, opts)
        } catch (_: Exception) {
            null
        }
    }
}
