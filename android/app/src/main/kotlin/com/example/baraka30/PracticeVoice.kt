package com.example.baraka30

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** User-initiated device speech only. Never fall back to a network voice. */
internal class PracticeVoice(context: Context, messenger: BinaryMessenger) {
    private val app = context.applicationContext
    private val channel = MethodChannel(messenger, "baraka30/practice_voice")
    private val main = Handler(Looper.getMainLooper())
    private var engine: TextToSpeech? = null
    private var ready = false
    private var active: String? = null
    private var pending: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "stop" -> { stop(); result.success(null) }
                "speak" -> {
                    val text = call.argument<String>("text")
                    val id = call.argument<String>("id")
                    if (id == null || text.isNullOrBlank() || text.length > 1500) {
                        result.error("input", "Invalid phrase", null)
                    } else {
                        stop()
                        active = id
                        pending = result
                        val speed = if (call.argument<Boolean>("slow") == true) 0.62f else 0.85f
                        if (ready) speak(id, text, speed)
                        else {
                            try {
                                engine = TextToSpeech(app) { status ->
                                    main.post {
                                        if (active == id) {
                                            if (status != TextToSpeech.SUCCESS) fail(id)
                                            else {
                                                ready = true
                                                speak(id, text, speed)
                                            }
                                        }
                                    }
                                }
                            } catch (_: RuntimeException) { fail(id) }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun speak(id: String, text: String, rate: Float) {
        val tts = engine ?: return fail(id)
        try {
            val voice = tts.voices.orEmpty().filter {
                it.locale.language == "ar" && !it.isNetworkConnectionRequired &&
                    TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features.orEmpty()
            }.maxByOrNull { it.quality } ?: return fail(id)
            if (tts.setVoice(voice) != TextToSpeech.SUCCESS ||
                tts.voice?.isNetworkConnectionRequired != false ||
                tts.voice?.locale?.language != "ar" ||
                tts.setSpeechRate(rate) != TextToSpeech.SUCCESS) return fail(id)
            tts.setOnUtteranceProgressListener(object: UtteranceProgressListener() {
                override fun onStart(utteranceId: String) {}
                override fun onDone(utteranceId: String) { main.post { finish(utteranceId, true) } }
                @Deprecated("Android callback")
                override fun onError(utteranceId: String) { main.post { fail(utteranceId) } }
            })
            if (tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, id) != TextToSpeech.SUCCESS) fail(id)
        } catch (_: RuntimeException) { fail(id) }
    }

    private fun finish(id: String, ok: Boolean) {
        if (active != id) return
        active = null
        pending?.success(ok)
        pending = null
    }

    private fun fail(id: String) {
        if (active != id) return
        finish(id, false)
        release()
    }

    private fun release() {
        engine?.shutdown()
        engine = null
        ready = false
    }

    fun stop() {
        active?.let { finish(it, true) }
        if (ready) engine?.stop() else release()
    }

    fun close() {
        stop()
        release()
        channel.setMethodCallHandler(null)
    }
}
