package com.reumenka.reumenka

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.charset.Charset
import java.security.MessageDigest

object Mp3Id3TagHelper {

    private data class Id3Frame(
        val id: String,
        val flags: ByteArray,
        val data: ByteArray
    )

    private data class ParsedTagResult(
        val audioStartOffset: Long,
        val frames: MutableList<Id3Frame>
    )

    /**
     * Membaca gambar sampul yang benar-benar tertanam di dalam file audio fisik.
     * Tidak pernah mengambil gambar acak dari folder sekitar.
     */
    fun extractEmbeddedArtwork(filePath: String, maxDim: Int = 720): ByteArray? {
        val file = File(filePath)
        if (!file.exists() || !file.isFile) return null

        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(filePath)
            val rawBytes = retriever.embeddedPicture ?: return null
            downscaleImageIfNeeded(rawBytes, maxDim = maxDim, quality = if (maxDim <= 256) 82 else 90)
        } catch (_: Exception) {
            null
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {
            }
        }
    }

    /**
     * Membaca metadata langsung dari tag internal file audio fisik.
     */
    fun readAudioMetadata(filePath: String): Map<String, Any?>? {
        val file = File(filePath)
        if (!file.exists() || !file.isFile) return null

        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(filePath)
            val title = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_TITLE)?.trim()
            val artist = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_ARTIST)?.trim()
            val album = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_ALBUM)?.trim()
            val albumArtist = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_ALBUMARTIST)?.trim()
            val rawGenre = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_GENRE)?.trim()
            val rawYear = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_YEAR)?.trim()
            val durationStr = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)

            val cleanGenre = normalizeGenre(rawGenre)
            val cleanYear = extractFourDigitYear(rawYear)

            mapOf(
                "title" to title,
                "artist" to artist,
                "album" to album,
                "albumArtist" to albumArtist,
                "genre" to cleanGenre,
                "year" to cleanYear,
                "duration" to durationStr?.toLongOrNull()
            )
        } catch (_: Exception) {
            null
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {
            }
        }
    }

    /**
     * Menghitung sidik jari unik murni dari aliran audio (mengabaikan header ID3v2 & trailer ID3v1).
     * Sidik jari tetap identik meski file dipindah folder, diubah namanya, atau diedit tag/sampulnya.
     */
    fun computeAudioFingerprint(filePath: String): String? {
        val file = File(filePath)
        if (!file.exists() || !file.isFile || file.length() <= 0L) return null

        return try {
            RandomAccessFile(file, "r").use { raf ->
                val totalLength = raf.length()
                val audioStart = detectAudioStartOffset(raf, totalLength)
                val audioEnd = detectAudioEndOffset(raf, totalLength, audioStart)
                val audioLength = (audioEnd - audioStart).coerceAtLeast(0L)

                val digest = MessageDigest.getInstance("SHA-256")
                val lenBuf = ByteBuffer.allocate(8).putLong(audioLength).array()
                digest.update(lenBuf)

                if (audioLength > 0L) {
                    val sampleSize = 8192
                    val buf = ByteArray(sampleSize)

                    raf.seek(audioStart)
                    val firstRead = raf.read(buf, 0, minOf(sampleSize.toLong(), audioLength).toInt())
                    if (firstRead > 0) {
                        digest.update(buf, 0, firstRead)
                    }

                    if (audioLength > sampleSize * 2L) {
                        val midPos = audioStart + (audioLength / 2L)
                        raf.seek(midPos)
                        val midRead = raf.read(buf, 0, minOf(sampleSize.toLong(), audioEnd - midPos).toInt())
                        if (midRead > 0) {
                            digest.update(buf, 0, midRead)
                        }
                    }
                }

                digest.digest().joinToString("") { "%02x".format(it) }
            }
        } catch (_: Exception) {
            null
        }
    }

    /**
     * Menulis metadata & sampul secara permanen ke dalam file .mp3 fisik (format ID3v2.3 UTF-16).
     */
    fun updateMp3Tags(
        filePath: String,
        newTitle: String? = null,
        newArtist: String? = null,
        newAlbum: String? = null,
        newGenre: String? = null,
        newYear: Int? = null,
        clearYear: Boolean = false,
        newArtworkBytes: ByteArray? = null,
        removeArtwork: Boolean = false
    ): Boolean {
        val file = File(filePath)
        if (!file.exists() || !file.isFile) return false
        if (!file.name.lowercase().endsWith(".mp3")) return false

        return try {
            val parsed = parseExistingId3v2(file)
            val frames = parsed.frames

            if (newTitle != null) {
                replaceTextFrame(frames, "TIT2", newTitle)
            }
            if (newArtist != null) {
                replaceTextFrame(frames, "TPE1", newArtist)
            }
            if (newAlbum != null) {
                replaceTextFrame(frames, "TALB", newAlbum)
            }
            if (newGenre != null) {
                if (newGenre.isBlank()) {
                    frames.removeAll { it.id == "TCON" }
                } else {
                    replaceTextFrame(frames, "TCON", newGenre.trim())
                }
            }
            if (clearYear) {
                frames.removeAll { it.id == "TYER" || it.id == "TDRC" }
            } else if (newYear != null && newYear > 1900) {
                frames.removeAll { it.id == "TDRC" }
                replaceTextFrame(frames, "TYER", newYear.toString())
            }

            if (removeArtwork) {
                frames.removeAll { it.id == "APIC" }
            } else if (newArtworkBytes != null) {
                val preparedImage = downscaleImageIfNeeded(newArtworkBytes, maxDim = 1000, quality = 90)
                val apicData = buildApicFrameData(preparedImage)
                frames.removeAll { it.id == "APIC" }
                frames.add(Id3Frame("APIC", byteArrayOf(0, 0), apicData))
            }

            val newTagBytes = buildId3v23Tag(frames)

            val totalLength = file.length()
            val audioStart = parsed.audioStartOffset.coerceIn(0L, totalLength)
            val audioEnd = RandomAccessFile(file, "r").use { raf ->
                detectAudioEndOffset(raf, totalLength, audioStart)
            }
            val audioLength = (audioEnd - audioStart).coerceAtLeast(0L)

            val parentDir = file.parentFile ?: return false
            val tempFile = File(parentDir, ".reumenka_tmp_${System.currentTimeMillis()}_${file.name}")

            FileOutputStream(tempFile).use { out ->
                out.write(newTagBytes)

                FileInputStream(file).use { input ->
                    var skipped = 0L
                    while (skipped < audioStart) {
                        val s = input.skip(audioStart - skipped)
                        if (s <= 0) break
                        skipped += s
                    }

                    val buffer = ByteArray(65536)
                    var remaining = audioLength
                    while (remaining > 0L) {
                        val toRead = minOf(buffer.size.toLong(), remaining).toInt()
                        val read = input.read(buffer, 0, toRead)
                        if (read <= 0) break
                        out.write(buffer, 0, read)
                        remaining -= read
                    }
                }
                out.flush()
            }

            if (!tempFile.exists() || tempFile.length() < newTagBytes.size) {
                tempFile.delete()
                return false
            }

            if (!file.delete()) {
                // Fallback jika file tidak bisa dihapus langsung: timpa langsung
                FileInputStream(tempFile).use { src ->
                    FileOutputStream(file, false).use { dst ->
                        src.copyTo(dst)
                        dst.flush()
                    }
                }
                tempFile.delete()
                return true
            }

            if (!tempFile.renameTo(file)) {
                // Salin balik jika rename gagal
                FileInputStream(tempFile).use { src ->
                    FileOutputStream(file, false).use { dst ->
                        src.copyTo(dst)
                        dst.flush()
                    }
                }
                tempFile.delete()
            }

            true
        } catch (_: Exception) {
            false
        }
    }

    private fun detectAudioStartOffset(raf: RandomAccessFile, totalLength: Long): Long {
        if (totalLength < 10L) return 0L
        raf.seek(0L)
        val header = ByteArray(10)
        if (raf.read(header) != 10) return 0L

        if (header[0] == 'I'.code.toByte() && header[1] == 'D'.code.toByte() && header[2] == '3'.code.toByte()) {
            val major = header[3].toInt() and 0xFF
            val flags = header[5].toInt() and 0xFF
            val tagSize = decodeSyncSafeInt(header, 6)
            val footerSize = if (major == 4 && (flags and 0x10) != 0) 10L else 0L
            return (10L + tagSize + footerSize).coerceIn(0L, totalLength)
        }
        return 0L
    }

    private fun detectAudioEndOffset(raf: RandomAccessFile, totalLength: Long, audioStart: Long): Long {
        if (totalLength - audioStart >= 128L) {
            raf.seek(totalLength - 128L)
            val tagPrefix = ByteArray(3)
            if (raf.read(tagPrefix) == 3 &&
                tagPrefix[0] == 'T'.code.toByte() &&
                tagPrefix[1] == 'A'.code.toByte() &&
                tagPrefix[2] == 'G'.code.toByte()
            ) {
                return totalLength - 128L
            }
        }
        return totalLength
    }

    private fun parseExistingId3v2(file: File): ParsedTagResult {
        val frames = mutableListOf<Id3Frame>()
        val totalLength = file.length()
        if (totalLength < 10L) return ParsedTagResult(0L, frames)

        RandomAccessFile(file, "r").use { raf ->
            val header = ByteArray(10)
            raf.seek(0L)
            if (raf.read(header) != 10) return ParsedTagResult(0L, frames)

            if (header[0] != 'I'.code.toByte() || header[1] != 'D'.code.toByte() || header[2] != '3'.code.toByte()) {
                return ParsedTagResult(0L, frames)
            }

            val major = header[3].toInt() and 0xFF
            val flags = header[5].toInt() and 0xFF
            val tagSize = decodeSyncSafeInt(header, 6)
            val footerSize = if (major == 4 && (flags and 0x10) != 0) 10L else 0L
            val audioStart = (10L + tagSize + footerSize).coerceIn(0L, totalLength)

            if (major != 2 && major != 3 && major != 4) {
                return ParsedTagResult(audioStart, frames)
            }

            val bodySize = minOf(tagSize.toLong(), totalLength - 10L).toInt().coerceAtLeast(0)
            var body = ByteArray(bodySize)
            raf.readFully(body)

            val isTagUnsync = (flags and 0x80) != 0
            if (isTagUnsync && major <= 3) {
                body = deUnsynchronise(body)
            }

            var offset = 0
            val hasExtendedHeader = (flags and 0x40) != 0
            if (hasExtendedHeader && body.size >= 4) {
                offset = if (major == 4) {
                    decodeSyncSafeInt(body, 0).coerceAtLeast(4)
                } else {
                    (4 + decodeBigEndianInt(body, 0)).coerceAtLeast(4)
                }
            }

            if (major == 2) {
                // Upgrade dasar frame v2.2 (3-byte ID, 3-byte size)
                while (offset + 6 <= body.size) {
                    if (body[offset].toInt() == 0) break
                    val id2 = String(body, offset, 3, Charsets.US_ASCII)
                    val size = ((body[offset + 3].toInt() and 0xFF) shl 16) or
                        ((body[offset + 4].toInt() and 0xFF) shl 8) or
                        (body[offset + 5].toInt() and 0xFF)
                    offset += 6
                    if (size <= 0 || offset + size > body.size) break
                    val raw = body.copyOfRange(offset, offset + size)
                    offset += size
                    val mappedId = when (id2) {
                        "TT2" -> "TIT2"
                        "TP1" -> "TPE1"
                        "TAL" -> "TALB"
                        "TCO" -> "TCON"
                        "TYE" -> "TYER"
                        "TRK" -> "TRCK"
                        "TYE" -> "TYER"
                        "TCO" -> "TCON"
                        else -> null
                    }
                    if (mappedId != null) {
                        frames.add(Id3Frame(mappedId, byteArrayOf(0, 0), raw))
                    }
                }
            } else {
                while (offset + 10 <= body.size) {
                    if (body[offset].toInt() == 0) break
                    val frameId = String(body, offset, 4, Charsets.US_ASCII)
                    if (!isValidFrameId(frameId)) break

                    val frameSize = if (major == 4) {
                        decodeSyncSafeInt(body, offset + 4)
                    } else {
                        decodeBigEndianInt(body, offset + 4)
                    }

                    val frameFlags = byteArrayOf(body[offset + 8], body[offset + 9])
                    offset += 10

                    if (frameSize <= 0 || offset + frameSize > body.size) break

                    var frameData = body.copyOfRange(offset, offset + frameSize)
                    offset += frameSize

                    if (major == 4) {
                        val f2 = frameFlags[1].toInt() and 0xFF
                        val hasDataLengthIndicator = (f2 and 0x01) != 0
                        val hasFrameUnsync = (f2 and 0x02) != 0
                        val isCompressedOrEncrypted = (f2 and 0x0C) != 0
                        if (isCompressedOrEncrypted) continue

                        if (hasFrameUnsync || isTagUnsync) {
                            frameData = deUnsynchronise(frameData)
                        }
                        if (hasDataLengthIndicator && frameData.size >= 4) {
                            frameData = frameData.copyOfRange(4, frameData.size)
                        }
                    }

                    frames.add(Id3Frame(frameId, byteArrayOf(0, 0), frameData))
                }
            }

            return ParsedTagResult(audioStart, frames)
        }
    }

    private fun replaceTextFrame(frames: MutableList<Id3Frame>, frameId: String, text: String) {
        frames.removeAll { it.id == frameId }
        val trimmed = text.trim()
        if (trimmed.isEmpty()) return

        // ID3v2.3 UTF-16LE dengan BOM (0x01 0xFF 0xFE) untuk kompatibilitas Unicode penuh
        val utf16Bytes = trimmed.toByteArray(Charset.forName("UTF-16LE"))
        val data = ByteArray(3 + utf16Bytes.size)
        data[0] = 0x01
        data[1] = 0xFF.toByte()
        data[2] = 0xFE.toByte()
        System.arraycopy(utf16Bytes, 0, data, 3, utf16Bytes.size)

        frames.add(Id3Frame(frameId, byteArrayOf(0, 0), data))
    }

    private fun buildApicFrameData(imageBytes: ByteArray): ByteArray {
        val isPng = imageBytes.size >= 4 &&
            imageBytes[0] == 0x89.toByte() &&
            imageBytes[1] == 0x50.toByte() &&
            imageBytes[2] == 0x4E.toByte() &&
            imageBytes[3] == 0x47.toByte()
        val mimeBytes = (if (isPng) "image/png" else "image/jpeg").toByteArray(Charsets.US_ASCII)

        val out = ByteArrayOutputStream(1 + mimeBytes.size + 1 + 1 + 1 + imageBytes.size)
        out.write(0x00) // Encoding ISO-8859-1 untuk MIME & deskripsi kosong
        out.write(mimeBytes)
        out.write(0x00) // Null terminator MIME
        out.write(0x03) // Picture type: Cover (front)
        out.write(0x00) // Empty description null terminator
        out.write(imageBytes)
        return out.toByteArray()
    }

    private fun buildId3v23Tag(frames: List<Id3Frame>): ByteArray {
        val bodyStream = ByteArrayOutputStream()
        for (frame in frames) {
            if (frame.id.length != 4 || frame.data.isEmpty()) continue
            bodyStream.write(frame.id.toByteArray(Charsets.US_ASCII))
            bodyStream.write(encodeBigEndianInt(frame.data.size))
            bodyStream.write(0x00)
            bodyStream.write(0x00)
            bodyStream.write(frame.data)
        }
        // Padding 512 byte untuk kebersihan tag ID3v2.3
        bodyStream.write(ByteArray(512))
        val bodyBytes = bodyStream.toByteArray()

        val tag = ByteArray(10 + bodyBytes.size)
        tag[0] = 'I'.code.toByte()
        tag[1] = 'D'.code.toByte()
        tag[2] = '3'.code.toByte()
        tag[3] = 0x03 // ID3v2.3
        tag[4] = 0x00
        tag[5] = 0x00
        val sizeBytes = encodeSyncSafeInt(bodyBytes.size)
        System.arraycopy(sizeBytes, 0, tag, 6, 4)
        System.arraycopy(bodyBytes, 0, tag, 10, bodyBytes.size)
        return tag
    }

    private fun downscaleImageIfNeeded(bytes: ByteArray, maxDim: Int, quality: Int): ByteArray {
        return try {
            val boundsOpts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, boundsOpts)
            val w = boundsOpts.outWidth
            val h = boundsOpts.outHeight
            if (w <= 0 || h <= 0) return bytes

            if (w <= maxDim && h <= maxDim && bytes.size <= 1_200_000) {
                return bytes
            }

            var inSample = 1
            while ((w / inSample) > maxDim * 2 || (h / inSample) > maxDim * 2) {
                inSample *= 2
            }

            val decodeOpts = BitmapFactory.Options().apply { inSampleSize = inSample }
            val decoded = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, decodeOpts) ?: return bytes

            val scale = minOf(maxDim.toFloat() / decoded.width, maxDim.toFloat() / decoded.height, 1.0f)
            val finalBitmap = if (scale < 1.0f) {
                val targetW = (decoded.width * scale).toInt().coerceAtLeast(1)
                val targetH = (decoded.height * scale).toInt().coerceAtLeast(1)
                Bitmap.createScaledBitmap(decoded, targetW, targetH, true).also {
                    if (it != decoded) decoded.recycle()
                }
            } else {
                decoded
            }

            val out = ByteArrayOutputStream()
            finalBitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)
            finalBitmap.recycle()
            out.toByteArray()
        } catch (_: Exception) {
            bytes
        }
    }

    private fun isValidFrameId(id: String): Boolean {
        if (id.length != 4) return false
        return id.all { (it in 'A'..'Z') || (it in '0'..'9') }
    }

    private fun deUnsynchronise(data: ByteArray): ByteArray {
        val out = ByteArrayOutputStream(data.size)
        var i = 0
        while (i < data.size) {
            val b = data[i]
            out.write(b.toInt())
            if (b == 0xFF.toByte() && i + 1 < data.size && data[i + 1] == 0x00.toByte()) {
                i += 2
            } else {
                i += 1
            }
        }
        return out.toByteArray()
    }

    private fun decodeSyncSafeInt(bytes: ByteArray, offset: Int): Int {
        return ((bytes[offset].toInt() and 0x7F) shl 21) or
            ((bytes[offset + 1].toInt() and 0x7F) shl 14) or
            ((bytes[offset + 2].toInt() and 0x7F) shl 7) or
            (bytes[offset + 3].toInt() and 0x7F)
    }

    private fun encodeSyncSafeInt(value: Int): ByteArray {
        return byteArrayOf(
            ((value shr 21) and 0x7F).toByte(),
            ((value shr 14) and 0x7F).toByte(),
            ((value shr 7) and 0x7F).toByte(),
            (value and 0x7F).toByte()
        )
    }

    private fun decodeBigEndianInt(bytes: ByteArray, offset: Int): Int {
        return ((bytes[offset].toInt() and 0xFF) shl 24) or
            ((bytes[offset + 1].toInt() and 0xFF) shl 16) or
            ((bytes[offset + 2].toInt() and 0xFF) shl 8) or
            (bytes[offset + 3].toInt() and 0xFF)
    }

    private fun encodeBigEndianInt(value: Int): ByteArray {
        return byteArrayOf(
            ((value shr 24) and 0xFF).toByte(),
            ((value shr 16) and 0xFF).toByte(),
            ((value shr 8) and 0xFF).toByte(),
            (value and 0xFF).toByte()
        )
    }

    private fun extractFourDigitYear(raw: String?): Int? {
        if (raw.isNullOrBlank()) return null
        val match = Regex("(19\\d{2}|20\\d{2})").find(raw) ?: return null
        return match.value.toIntOrNull()
    }

    private fun normalizeGenre(raw: String?): String? {
        if (raw.isNullOrBlank()) return null
        val trimmed = raw.trim()
        // Strip leading numeric ID3v1 genre prefix like "(13)Pop" -> "Pop"
        val stripped = trimmed.replace(Regex("^\\(\\d+\\)\\s*"), "").trim()
        if (stripped.isEmpty()) return null
        // Ignore pure numeric codes without label
        if (stripped.all { it.isDigit() }) return null
        return stripped
    }
}
