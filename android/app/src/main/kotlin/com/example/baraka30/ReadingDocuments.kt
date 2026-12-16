package com.example.baraka30

import android.app.Activity
import android.content.Intent
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

class ReadingDocuments(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "baraka30/backup")
    private val executor = Executors.newSingleThreadExecutor()
    private var pending: MethodChannel.Result? = null
    private var password: CharArray? = null
    private var source: String? = null
    private val request = 43807

    init {
        channel.setMethodCallHandler { call, reply ->
            val plain = call.argument<Boolean>("plain") == true
            val pass = call.argument<String>("password")
            if (pending != null || pass == null || (!plain && (Build.VERSION.SDK_INT < 26 || pass.length !in 12..256))) {
                reply.error("unavailable","Backup unavailable",null)
                return@setMethodCallHandler
            }
            val export = call.method == "export"
            if (!export && call.method != "import") {
                reply.notImplemented()
                return@setMethodCallHandler
            }
            val data = call.argument<String>("data")
            if (export && data.isNullOrEmpty()) {
                reply.error("empty","No reading data",null)
                return@setMethodCallHandler
            }
            source = if (export) data else null
            password = if (plain) charArrayOf() else pass.toCharArray()
            pending = reply
            val intent = Intent(if(export) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE)
                .setType(if (export && plain) "application/json" else if(export) "application/octet-stream" else "*/*")
            if (export) intent.putExtra(Intent.EXTRA_TITLE,if(plain) "Baraka-reading.json" else "Baraka-reading.b30")
            try { activity.startActivityForResult(intent, request) }
            catch (_: Exception) { finish(null,true) }
        }
    }

    private fun finish(value: String?, failed: Boolean) {
        val callback = pending
        pending = null
        password?.fill(0.toChar())
        password = null
        source = null
        if (failed) callback?.error("document","Could not process file",null)
        else callback?.success(value)
    }

    fun result(code: Int, status: Int, data: Intent?): Boolean {
        if (code != request) return false
        val uri = data?.data
        if (status != Activity.RESULT_OK || uri == null) {
            finish(null,false)
            return true
        }
        val key = password?.copyOf() ?: return true
        val text = source
        executor.execute {
            try {
                val resolver = activity.contentResolver
                val result = if (text != null) {
                    val bytes = if (key.isEmpty()) text.toByteArray() else VaultCipher.run(true,text.toByteArray(),key)
                    require(bytes.size <= VaultCipher.MAX)
                    checkNotNull(resolver.openOutputStream(uri,"wt")).use { it.write(bytes) }
                    "saved"
                } else {
                    val buffer = ByteArrayOutputStream()
                    checkNotNull(resolver.openInputStream(uri)).use { input ->
                        val chunk = ByteArray(8192)
                        while (true) {
                            val n = input.read(chunk)
                            if (n < 0) break
                            require(n > 0 && buffer.size()+n <= VaultCipher.MAX)
                            buffer.write(chunk,0,n)
                        }
                    }
                    String(if (key.isEmpty()) buffer.toByteArray() else VaultCipher.run(false,buffer.toByteArray(),key),Charsets.UTF_8)
                }
                activity.runOnUiThread { finish(result,false) }
            } catch (_: Exception) { activity.runOnUiThread { finish(null,true) } }
            finally { key.fill(0.toChar()) }
        }
        return true
    }
    fun close() {
        finish(null,false)
        executor.shutdown()
        channel.setMethodCallHandler(null)
    }
}
