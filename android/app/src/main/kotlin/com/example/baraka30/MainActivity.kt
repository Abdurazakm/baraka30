package com.example.baraka30

import android.content.Intent
import android.location.LocationManager
import androidx.core.location.LocationManagerCompat
import android.speech.RecognizerIntent
import android.view.KeyEvent
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var azan: AzanBridge? = null
    private var tools: ReadingTools? = null
    private var documents: ReadingDocuments? = null
    private var seerahRecordings: SeerahRecordings? = null
    private var compass: CompassStream? = null
    private var practice: PracticeVoice? = null
    private var recitationQuery: MethodChannel.Result? = null
    private val searchRequest = 43715

    private fun recite(result: MethodChannel.Result) {
        if (recitationQuery != null) {
            result.error("busy", "Voice search is already active", null)
            return
        }
        recitationQuery = result
        try {
            // The system recognizer owns the microphone and returns text only.
            startActivityForResult(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ar-SA")
                putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
                putExtra(RecognizerIntent.EXTRA_PROMPT, "اتلُ بعض الكلمات من الآية")
            }, searchRequest)
        } catch (_: RuntimeException) {
            recitationQuery = null
            result.error("unavailable", "Arabic voice input unavailable", null)
        }
    }

    private var volumeTurns = false
    private var reader: MethodChannel? = null
    private var locationStatus: MethodChannel? = null
    private var khatmah: MethodChannel? = null
    private var streak: MethodChannel? = null
    private var streakReady = false
    private var dhikr: MethodChannel? = null
    private var dhikrReady = false
    private val countChanged = android.content.SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
        if (key == "count" || key == "day") dhikr?.invokeMethod("count", DhikrReceiver.today(this))
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        // Android repeats the last intent when it rebuilds a closed app. A
        // reminder opened earlier must not open again.
        if (savedInstanceState != null && intent.action in setOf(StreakReceiver.OPEN,
                "SELECT_NOTIFICATION", "SELECT_FOREGROUND_NOTIFICATION")) {
            intent = Intent(intent).setAction(null)
        }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ListeningBridge.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        locationStatus = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "baraka30/location")
        locationStatus?.setMethodCallHandler { call, result ->
            if (call.method != "enabled") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            // Only check the device setting. This does not request a position.
            try {
                val manager = getSystemService(LocationManager::class.java)
                result.success(manager != null && LocationManagerCompat.isLocationEnabled(manager))
            } catch (_: RuntimeException) {
                result.error("unavailable", "Cannot check location settings", null)
            }
        }
        dhikr = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "baraka30/dhikr")
        DhikrReceiver.state(this).registerOnSharedPreferenceChangeListener(countChanged)
        dhikr?.setMethodCallHandler { call, result ->
            when (call.method) {
                "today" -> result.success(DhikrReceiver.today(this))
                "launch" -> {
                    dhikrReady = true
                    result.success(DhikrReceiver.launch(this, intent))
                }
                "reading" -> {
                    DhikrReceiver.reading = call.arguments == true
                    result.success(null)
                }
                "status", "test", "snooze", "add", "week" ->
                    DhikrReceiver.command(this, call.method, call.arguments as? Map<*, *>) { value ->
                        runOnUiThread { result.success(value) }
                    }
                "sync" -> DhikrReceiver.sync(this, call.arguments == true) { allowed ->
                    runOnUiThread { result.success(allowed) }
                }
                else -> result.notImplemented()
            }
        }
        khatmah = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "baraka30/khatmah")
        khatmah?.setMethodCallHandler { call, result ->
            when (call.method) {
                "launch" -> {
                    val resume = intent.action == KhatmahReceiver.OPEN
                    if (resume) intent.action = null
                    result.success(resume)
                }
                "scheduled" -> result.success(KhatmahReceiver.scheduled(this))
                "sync" -> KhatmahReceiver.sync(this) { allowed ->
                    runOnUiThread { result.success(allowed) }
                }
                else -> result.notImplemented()
            }
        }
        streak = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "baraka30/streak")
        streak?.setMethodCallHandler { call, result ->
            when (call.method) {
                "launch" -> {
                    streakReady = true
                    result.success(StreakReceiver.launch(this, intent))
                }
                "allowed" -> result.success(StreakReceiver.allowed(this, call.arguments as String))
                "sync" -> StreakReceiver.sync(this, call.arguments as String) { saved ->
                    runOnUiThread { result.success(saved) }
                }
                else -> result.notImplemented()
            }
        }
        azan = AzanBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        tools = ReadingTools(this, flutterEngine.dartExecutor.binaryMessenger)
        documents = ReadingDocuments(this, flutterEngine.dartExecutor.binaryMessenger)
        seerahRecordings = SeerahRecordings(this, flutterEngine.dartExecutor.binaryMessenger)
        compass = CompassStream(this, flutterEngine.dartExecutor.binaryMessenger)
        practice = PracticeVoice(this, flutterEngine.dartExecutor.binaryMessenger)
        reader = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "baraka30/reader")
        reader?.setMethodCallHandler { call, result ->
            if (call.method == "reciteSearch") {
                recite(result)
            } else if (call.method == "qiblaCamera") {
                try {
                    startActivity(Intent(this,QiblaCamera::class.java).apply {
                        putExtra("bearing",call.argument<Double>("bearing") ?: Double.NaN)
                        putExtra("lat",call.argument<Double>("lat") ?: Double.NaN)
                        putExtra("lon",call.argument<Double>("lon") ?: Double.NaN)
                        putExtra("am",call.argument<Boolean>("am") == true)
                    })
                    result.success(null)
                } catch (_:Exception) {
                    result.error("unavailable","Camera unavailable",null)
                }
            } else if (call.method == "configure") {
                volumeTurns = call.argument<Boolean>("volume") == true
                if (call.argument<Boolean>("awake") == true) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                }
                result.success(null)
            } else if (call.method == "shareAdhkarCard") {
                try {
                    val png = requireNotNull(call.argument<ByteArray>("png"))
                    require(png.size in 8..8_000_000)
                    val folder = java.io.File(cacheDir, "adhkar_cards")
                    folder.mkdirs()
                    folder.listFiles()?.filter { it.isFile && it.name.startsWith("dua_") &&
                        it.lastModified() < System.currentTimeMillis() - 86400000L }?.forEach { it.delete() }
                    val file = java.io.File.createTempFile("dua_", ".png", folder)
                    file.writeBytes(png)
                    val uri = androidx.core.content.FileProvider.getUriForFile(this, "$packageName.cards", file)
                    val send = Intent(Intent.ACTION_SEND).apply {
                        type = "image/png"
                        putExtra(Intent.EXTRA_STREAM, uri)
                        putExtra(Intent.EXTRA_TEXT, call.argument<String>("text"))
                        clipData = android.content.ClipData.newUri(contentResolver, "Dua card", uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    startActivity(Intent.createChooser(send, null))
                    result.success(null)
                } catch (_: Exception) {
                    result.error("card", "Could not share the card", null)
                }
            } else if (call.method == "shareAdhkar") {
                val text = call.argument<String>("text")
                if (text.isNullOrBlank()) {
                    result.error("empty", "Missing text", null)
                } else {
                    try {
                        val send = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                        }
                        startActivity(Intent.createChooser(send, null))
                        result.success(null)
                    } catch (_: android.content.ActivityNotFoundException) {
                        result.error("unavailable", "Sharing unavailable", null)
                    }
                }
            } else result.notImplemented()
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == DhikrReceiver.OPEN || intent.action == DhikrReceiver.LATER) {
            if (!dhikrReady) setIntent(intent)
            else DhikrReceiver.launch(this, intent)?.let { dhikr?.invokeMethod("open", it) }
            return
        }
        if (intent.action == StreakReceiver.OPEN) {
            if (!streakReady) setIntent(intent)
            else StreakReceiver.launch(this, intent)?.let { streak?.invokeMethod("open", it) }
            return
        }
        if (intent.action == KhatmahReceiver.OPEN) {
            khatmah?.invokeMethod("resume", null)
            intent.action = null
        }
        azan?.open(intent)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (seerahRecordings?.result(requestCode, resultCode, data) == true) return
        if (requestCode == searchRequest) {
            val pending = recitationQuery
            recitationQuery = null
            if (resultCode == RESULT_OK) {
                val choices = data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                    .orEmpty().filter { it.isNotBlank() }.distinct().take(5)
                pending?.success(choices)
            } else pending?.success(null)
            return
        }
        if (azan?.result(requestCode,resultCode,data) == true) return
        if (documents?.result(requestCode,resultCode,data) != true) {
            super.onActivityResult(requestCode,resultCode,data)
        }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (volumeTurns && hasWindowFocus() &&
            (event.keyCode == KeyEvent.KEYCODE_VOLUME_UP || event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN)) {
            if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
                reader?.invokeMethod("turn", if (event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN) 1 else -1)
            }
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onResume() {
        super.onResume()
        DhikrReceiver.foreground = true
    }

    override fun onPause() {
        DhikrReceiver.foreground = false
        tools?.stop()
        practice?.stop()
        super.onPause()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        azan?.close()
        azan = null
        tools?.close()
        tools = null
        seerahRecordings?.close()
        seerahRecordings = null
        documents?.close()
        documents = null
        compass?.close()
        compass = null
        practice?.close()
        practice = null
        recitationQuery?.success(null)
        recitationQuery = null
        locationStatus?.setMethodCallHandler(null)
        locationStatus = null
        reader?.setMethodCallHandler(null)
        reader = null
        khatmah?.setMethodCallHandler(null)
        khatmah = null
        streak?.setMethodCallHandler(null)
        streak = null
        streakReady = false
        DhikrReceiver.state(this).unregisterOnSharedPreferenceChangeListener(countChanged)
        dhikr?.setMethodCallHandler(null)
        dhikr = null
        dhikrReady = false
        DhikrReceiver.reading = false
        volumeTurns = false
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        ListeningBridge.detach(this)
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
