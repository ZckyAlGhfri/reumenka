package com.reumenka.reumenka

import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.media.MediaScannerConnection
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

class MainActivity : AudioServiceActivity() {
    private val CHANNEL = "com.reumenka.player/media_store"
    private val ioExecutor = Executors.newFixedThreadPool(4)
    private val mainHandler = Handler(Looper.getMainLooper())
    private var methodChannel: MethodChannel? = null
    private var pendingWidgetRoute: String? = null

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val route = intent.getStringExtra(ReumenkaWidgetHelper.EXTRA_WIDGET_ROUTE)
        if (!route.isNullOrBlank()) {
            pendingWidgetRoute = route
            methodChannel?.invokeMethod("onWidgetRoute", route)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pendingWidgetRoute = intent?.getStringExtra(ReumenkaWidgetHelper.EXTRA_WIDGET_ROUTE)

        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "querySongs" -> {
                    ioExecutor.execute {
                        try {
                            val songs = queryAudioMediaStore()
                            mainHandler.post { result.success(songs) }
                        } catch (e: Exception) {
                            mainHandler.post { result.error("SCAN_ERROR", e.message, null) }
                        }
                    }
                }
                "getArtwork" -> {
                    val filePath = call.argument<String>("filePath")
                    val songId = call.argument<Number>("id")?.toLong()
                    val maxDim = call.argument<Number>("maxDim")?.toInt() ?: 720
                    ioExecutor.execute {
                        val resolvedPath = if (!filePath.isNullOrBlank()) {
                            filePath
                        } else if (songId != null) {
                            resolveFilePathByMediaStoreId(songId)
                        } else {
                            null
                        }
                        val bytes = if (!resolvedPath.isNullOrBlank()) {
                            Mp3Id3TagHelper.extractEmbeddedArtwork(resolvedPath, maxDim)
                        } else {
                            null
                        }
                        mainHandler.post { result.success(bytes) }
                    }
                }
                "readAudioMetadata" -> {
                    val filePath = call.argument<String>("filePath")
                    if (filePath != null) {
                        ioExecutor.execute {
                            val meta = Mp3Id3TagHelper.readAudioMetadata(filePath)
                            mainHandler.post { result.success(meta) }
                        }
                    } else {
                        result.error("INVALID_ARGS", "filePath cannot be null", null)
                    }
                }
                "computeFingerprint" -> {
                    val filePath = call.argument<String>("filePath")
                    if (filePath != null) {
                        ioExecutor.execute {
                            val fp = Mp3Id3TagHelper.computeAudioFingerprint(filePath)
                            mainHandler.post { result.success(fp) }
                        }
                    } else {
                        result.error("INVALID_ARGS", "filePath cannot be null", null)
                    }
                }
                "computeFingerprintsBatch" -> {
                    val paths = call.argument<List<String>>("filePaths") ?: emptyList()
                    ioExecutor.execute {
                        val out = HashMap<String, String?>()
                        for (path in paths) {
                            out[path] = Mp3Id3TagHelper.computeAudioFingerprint(path)
                        }
                        mainHandler.post { result.success(out) }
                    }
                }
                "updateMp3Tags" -> {
                    val filePath = call.argument<String>("filePath")
                    val title = call.argument<String>("title")
                    val artist = call.argument<String>("artist")
                    val album = call.argument<String>("album")
                    val genre = call.argument<String>("genre")
                    val year = call.argument<Int>("year")
                    val clearYear = call.argument<Boolean>("clearYear") ?: false
                    val artworkBytes = call.argument<ByteArray>("artworkBytes")
                    val removeArtwork = call.argument<Boolean>("removeArtwork") ?: false

                    if (filePath == null) {
                        result.error("INVALID_ARGS", "filePath cannot be null", null)
                        return@setMethodCallHandler
                    }

                    ioExecutor.execute {
                        val ok = Mp3Id3TagHelper.updateMp3Tags(
                            filePath = filePath,
                            newTitle = title,
                            newArtist = artist,
                            newAlbum = album,
                            newGenre = genre,
                            newYear = year,
                            clearYear = clearYear,
                            newArtworkBytes = artworkBytes,
                            removeArtwork = removeArtwork
                        )
                        if (ok) {
                            scanPathsAndWait(arrayOf(filePath))
                        }
                        val file = File(filePath)
                        val payload = mapOf(
                            "success" to ok,
                            "fileSize" to if (file.exists()) file.length() else 0L,
                            "dateModified" to if (file.exists()) file.lastModified() / 1000L else 0L
                        )
                        mainHandler.post { result.success(payload) }
                    }
                }
                "getMusicRootDirectory" -> {
                    val musicDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC)
                    if (!musicDir.exists()) {
                        musicDir.mkdirs()
                    }
                    result.success(musicDir.absolutePath)
                }
                "renamePhysicalFile" -> {
                    val oldPath = call.argument<String>("oldPath")
                    val newPath = call.argument<String>("newPath")
                    if (oldPath != null && newPath != null) {
                        ioExecutor.execute {
                            val ok = renamePhysicalFile(oldPath, newPath)
                            mainHandler.post { result.success(ok) }
                        }
                    } else {
                        result.error("INVALID_ARGS", "Path cannot be null", null)
                    }
                }
                "movePhysicalFile" -> {
                    val sourcePath = call.argument<String>("sourcePath")
                    val targetPath = call.argument<String>("targetPath")
                    if (sourcePath != null && targetPath != null) {
                        ioExecutor.execute {
                            val ok = movePhysicalFile(sourcePath, targetPath)
                            mainHandler.post { result.success(ok) }
                        }
                    } else {
                        result.error("INVALID_ARGS", "Path cannot be null", null)
                    }
                }
                "deletePhysicalFile" -> {
                    val filePath = call.argument<String>("filePath")
                    if (filePath != null) {
                        ioExecutor.execute {
                            val ok = deletePhysicalFile(filePath)
                            mainHandler.post { result.success(ok) }
                        }
                    } else {
                        result.error("INVALID_ARGS", "Path cannot be null", null)
                    }
                }
                // FITUR BERBAGI STORY & CEK INTERNET (PHASE 12C)
                "checkInternet" -> {
                    result.success(isInternetAvailable())
                }
                "shareToInstagramStory" -> {
                    val imagePath = call.argument<String>("imagePath")
                    if (imagePath != null) {
                        result.success(shareToInstagram(imagePath))
                    } else {
                        result.error("INVALID_PATH", "Image path cannot be null", null)
                    }
                }
                "shareToSystemSheet" -> {
                    val imagePath = call.argument<String>("imagePath")
                    if (imagePath != null) {
                        shareToGenericSheet(imagePath)
                        result.success(true)
                    } else {
                        result.error("INVALID_PATH", "Image path cannot be null", null)
                    }
                }
                "updateHomeWidgets" -> {
                    val title = call.argument<String>("title") ?: "Reumenka"
                    val artist = call.argument<String>("artist") ?: "Ketuk untuk memutar musik"
                    val isPlaying = call.argument<Boolean>("isPlaying") ?: false
                    val artPath = call.argument<String>("artPath")
                    ReumenkaWidgetHelper.saveAndRefresh(
                        context = this,
                        title = title,
                        artist = artist,
                        isPlaying = isPlaying,
                        artPath = artPath
                    )
                    result.success(true)
                }
                "consumePendingWidgetRoute" -> {
                    val route = pendingWidgetRoute
                    pendingWidgetRoute = null
                    result.success(route)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun scanPathsAndWait(paths: Array<String>) {
        if (paths.isEmpty()) return
        val latch = CountDownLatch(paths.size)
        MediaScannerConnection.scanFile(this, paths, null) { _, _ ->
            latch.countDown()
        }
        try {
            latch.await(1500, TimeUnit.MILLISECONDS)
        } catch (_: InterruptedException) {
        }
    }

    private fun resolveFilePathByMediaStoreId(songId: Long): String? {
        val projection = arrayOf(MediaStore.Audio.Media.DATA)
        val selection = "${MediaStore.Audio.Media._ID} = ?"
        val selectionArgs = arrayOf(songId.toString())
        return try {
            contentResolver.query(
                MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                projection,
                selection,
                selectionArgs,
                null
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    cursor.getString(cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATA))
                } else {
                    null
                }
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun isInternetAvailable(): Boolean {
        val connectivityManager = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val network = connectivityManager.activeNetwork ?: return false
        val capabilities = connectivityManager.getNetworkCapabilities(network) ?: return false
        return capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
    }

    private fun shareToInstagram(imagePath: String): Boolean {
        return try {
            val file = File(imagePath)
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)

            // Intent Resmi Instagram Stories
            val storiesIntent = Intent("com.instagram.share.ADD_TO_STORY").apply {
                setDataAndType(uri, "image/png")
                flags = Intent.FLAG_GRANT_READ_URI_PERMISSION
            }

            if (packageManager.resolveActivity(storiesIntent, 0) != null) {
                startActivity(storiesIntent)
                true
            } else {
                // Fallback jika aplikasi Instagram tidak terpasang di HP
                shareToGenericSheet(imagePath)
                false
            }
        } catch (e: Exception) {
            shareToGenericSheet(imagePath)
            false
        }
    }

    private fun shareToGenericSheet(imagePath: String) {
        val file = File(imagePath)
        val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
        val shareIntent = Intent(Intent.ACTION_SEND).apply {
            type = "image/png"
            putExtra(Intent.EXTRA_STREAM, uri)
            flags = Intent.FLAG_GRANT_READ_URI_PERMISSION
        }
        startActivity(Intent.createChooser(shareIntent, "Bagikan Kartu Reumenka"))
    }

    private fun queryAudioMediaStore(): List<Map<String, Any?>> {
        val songList = mutableListOf<Map<String, Any?>>()
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.SIZE,
            MediaStore.Audio.Media.DATA,
            MediaStore.Audio.Media.DISPLAY_NAME,
            MediaStore.Audio.Media.DATE_ADDED,
            MediaStore.Audio.Media.DATE_MODIFIED,
            MediaStore.Audio.Media.YEAR
        )

        val queryUri = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI

        contentResolver.query(queryUri, projection, null, null, "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC")?.use { cursor ->
            val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val albumCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val durationCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)
            val dataCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATA)
            val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)
            val dateAddedCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_ADDED)
            val dateModifiedCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_MODIFIED)
            val yearCol = cursor.getColumnIndex(MediaStore.Audio.Media.YEAR)

            while (cursor.moveToNext()) {
                val id = cursor.getLong(idCol)
                val dataPath = cursor.getString(dataCol) ?: ""
                if (dataPath.isNotEmpty() && !File(dataPath).exists()) {
                    continue
                }
                val contentUri = ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id).toString()

                val yearVal = if (yearCol >= 0) cursor.getInt(yearCol) else 0
                val map = mapOf(
                    "id" to id,
                    "title" to (cursor.getString(titleCol) ?: ""),
                    "artist" to (cursor.getString(artistCol) ?: "<unknown>"),
                    "album" to (cursor.getString(albumCol) ?: "<unknown>"),
                    "duration" to cursor.getLong(durationCol),
                    "size" to cursor.getLong(sizeCol),
                    "data" to dataPath,
                    "displayName" to (cursor.getString(nameCol) ?: ""),
                    "dateAdded" to cursor.getLong(dateAddedCol),
                    "dateModified" to cursor.getLong(dateModifiedCol),
                    "year" to if (yearVal > 1900) yearVal else null,
                    "contentUri" to contentUri
                )
                songList.add(map)
            }
        }
        return songList
    }

    private fun renamePhysicalFile(oldPath: String, newPath: String): Boolean {
        return try {
            val oldFile = File(oldPath)
            val newFile = File(newPath)
            if (!oldFile.exists() || newFile.exists()) return false
            val success = oldFile.renameTo(newFile)
            if (success) {
                scanPathsAndWait(arrayOf(oldPath, newPath))
            }
            success
        } catch (e: Exception) {
            false
        }
    }

    private fun movePhysicalFile(sourcePath: String, targetPath: String): Boolean {
        return try {
            val sourceFile = File(sourcePath)
            val targetFile = File(targetPath)
            if (!sourceFile.exists() || targetFile.exists()) return false
            targetFile.parentFile?.mkdirs()
            val success = sourceFile.renameTo(targetFile)
            if (success) {
                scanPathsAndWait(arrayOf(sourcePath, targetPath))
            }
            success
        } catch (e: Exception) {
            false
        }
    }

    private fun deletePhysicalFile(filePath: String): Boolean {
        return try {
            val file = File(filePath)
            if (!file.exists()) return false
            val success = file.delete()
            if (success) {
                scanPathsAndWait(arrayOf(filePath))
            }
            success
        } catch (e: Exception) {
            false
        }
    }
}
