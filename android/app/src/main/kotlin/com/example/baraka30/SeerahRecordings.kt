package com.example.baraka30

import android.app.Activity
import android.content.Intent
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.widget.Toast
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/** Private, opt-in audio copies. The system picker grants one document only.
 * No microphone, media library access, network service or backup is required.
 */
class SeerahRecordings(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "baraka30/seerahAudio")
    private val folder = File(activity.noBackupFilesDir, "seerah-recordings")
    private val worker = Executors.newSingleThreadExecutor()
    private val request = 43812
    // Android restores the picker request code after process death, but the
    // Flutter callback and destination fields belong to the old process.
    private val surahRequestBase = 44000
    private var importing = false
    private var pending: MethodChannel.Result? = null
    private var destination: File? = null
    init {
        channel.setMethodCallHandler { call, reply ->
            val key = call.argument<String>("key") ?: ""
            val localRecitation = key == "personal-recitation" ||
                Regex("personal-recitation-([1-9]|[1-9][0-9]|10[0-9]|11[0-4])").matches(key)
            if (call.method == "localChapters") {
                reply.success((1..114).filter {
                    File(activity.noBackupFilesDir, "personal-recitation-$it.audio").isFile
                })
                return@setMethodCallHandler
            }
            if (!localRecitation && !Regex("(en|ar|am)-([1-9]|[1-9][0-9]|10[0-8])").matches(key)) {
                reply.error("id", "Invalid episode", null)
                return@setMethodCallHandler
            }
            val file = if (localRecitation) File(activity.noBackupFilesDir, "$key.audio")
                else File(folder, "$key.audio")
            if (pending != null || importing) {
                reply.error("busy", "Selection in progress", null)
                return@setMethodCallHandler
            }
            when (call.method) {
                "find" -> reply.success(if (file.isFile) file.path else null)
                "forget" -> reply.success(!file.exists() || file.delete())
                "choose" -> {
                    pending = reply
                    destination = file
                    val chapter = if (localRecitation) key.substringAfterLast('-').toIntOrNull() else null
                    val code = if (chapter != null) surahRequestBase + chapter else request
                    try {
                        activity.startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE).setType("audio/*")
                            .putExtra(Intent.EXTRA_LOCAL_ONLY, localRecitation), code)
                    } catch (_: Exception) { complete(null, true) }
                }
                else -> reply.notImplemented()
            }
        }
    }
    private fun complete(path: String?, failed: Boolean) {
        val response = pending
        pending = null
        destination = null
        if (failed) response?.error("audio", "Cannot import recording", null)
        else response?.success(path)
    }
    fun result(code: Int, status: Int, data: Intent?): Boolean {
        val chapter = code - surahRequestBase
        if (code != request && chapter !in 1..114) return false
        if (importing) return true
        val recovered = pending == null
        val file = if (chapter in 1..114) {
            File(activity.noBackupFilesDir, "personal-recitation-$chapter.audio")
        } else destination ?: return true
        if (!recovered && destination != file) return true
        val uri = data?.data
        if (status != Activity.RESULT_OK || uri == null) {
            complete(null, false)
            return true
        }
        importing = true
        worker.execute {
            val success = runCatching { importAudio(uri, file) }.isSuccess
            activity.runOnUiThread {
                importing = false
                if (recovered) {
                    // The user should decide when to resume playback.
                    val message = if (success) "Recording saved for surah $chapter. Open Listening to play."
                        else "Could not save the recording. Choose the file again."
                    Toast.makeText(activity.applicationContext, message, Toast.LENGTH_LONG).show()
                } else {
                    complete(if (success) file.path else null, !success)
                }
            }
        }
        return true
    }
    private fun importAudio(uri: Uri, file: File) {
        require(uri.scheme == "content")
        val destinationFolder = requireNotNull(file.parentFile)
        destinationFolder.mkdirs()
        val temp = File.createTempFile("selection-", ".tmp", destinationFolder)
        try {
            checkNotNull(activity.contentResolver.openInputStream(uri)).use { input ->
                temp.outputStream().use { output ->
                    val buffer = ByteArray(16384)
                    var total = 0L
                    while (true) {
                        val n = input.read(buffer)
                        if (n < 0) break
                        total += n
                        require(n > 0 && total <= 32L * 1024 * 1024)
                        output.write(buffer, 0, n)
                    }
                }
            }
            val check = MediaMetadataRetriever()
            try {
                check.setDataSource(temp.path)
                require(check.extractMetadata(MediaMetadataRetriever.METADATA_KEY_HAS_AUDIO) == "yes")
                require(check.extractMetadata(MediaMetadataRetriever.METADATA_KEY_HAS_VIDEO) != "yes")
                require((check.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0L) > 0)
            } finally { check.release() }
            require(temp.renameTo(file))
        } finally { temp.delete() }
    }
    fun close() {
        channel.setMethodCallHandler(null)
        complete(null, false)
        worker.shutdown()
    }
}
