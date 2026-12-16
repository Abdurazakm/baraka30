package com.example.baraka30

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.speech.tts.TextToSpeech
import android.util.Base64
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class ReadingTools(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger,"baraka30/study")
    private val worker = Executors.newSingleThreadExecutor()
    private val alias = "baraka30.local.v1"
    private var speech: TextToSpeech? = null
    private var generation = 0
    private var pending: MethodChannel.Result? = null
    private var secret: SecretKey? = null
    private fun key(create: Boolean): SecretKey {
        secret?.let { return it }
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = store.getKey(alias,null) as? SecretKey
        if (existing != null) { secret = existing; return existing }
        check(create)
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES,"AndroidKeyStore")
        generator.init(KeyGenParameterSpec.Builder(alias,KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).setKeySize(256).build())
        return generator.generateKey().also { secret = it }
    }
    private fun local(name:String, text:String, seal:Boolean):String {
        val c=Cipher.getInstance("AES/GCM/NoPadding")
        val bytes=if(seal) text.toByteArray() else Base64.decode(text,Base64.NO_WRAP)
        if(seal) c.init(Cipher.ENCRYPT_MODE,key(true))
        else c.init(Cipher.DECRYPT_MODE,key(false),GCMParameterSpec(128,bytes,0,12))
        c.updateAAD(name.toByteArray())
        if(!seal) return String(c.doFinal(bytes,12,bytes.size-12),Charsets.UTF_8)
        check(c.iv.size==12)
        return Base64.encodeToString(c.iv + c.doFinal(bytes),Base64.NO_WRAP)
    }
    init {
        channel.setMethodCallHandler { call, reply ->
            val text = call.argument<String>("text").orEmpty()
            when(call.method){
                "stop" -> { stop(); reply.success(null) }
                "speak" -> {
                    stop()
                    val ticket = generation
                    pending=reply
                    val lang=call.argument<String>("lang") ?: "en"
                    try {
                        speech=TextToSpeech(activity.applicationContext) { status ->
                            activity.runOnUiThread {
                                if(ticket!=generation) return@runOnUiThread
                                pending=null
                                try {
                                    check(status==TextToSpeech.SUCCESS)
                                    val engine=checkNotNull(speech)
                                    val voice=engine.voices.filter { it.locale.language==lang && !it.isNetworkConnectionRequired &&
                                        !it.features.orEmpty().contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED) }.maxByOrNull { it.quality }
                                    check(voice!=null && engine.setVoice(voice)==TextToSpeech.SUCCESS)
                                    text.chunked(3000).forEachIndexed { i, chunk ->
                                        check(engine.speak(chunk,TextToSpeech.QUEUE_ADD,null,"reading$i")==TextToSpeech.SUCCESS)
                                    }
                                    reply.success(true)
                                } catch (_:Exception) { stop(); reply.success(false) }
                            }
                        }
                    } catch (_: Exception) { stop() }
                }
                "voices" -> try {
                    activity.startActivity(Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA))
                    reply.success(true)
                } catch (_: Exception) { reply.success(false) }
                "source" -> try {
                    require(Regex("(bukhari|muslim):[0-9]{1,5}[a-z]?").matches(text))
                    activity.startActivity(Intent(Intent.ACTION_VIEW,Uri.parse("https://sunnah.com/$text")))
                    reply.success(true)
                } catch (_: Exception) { reply.success(false) }
                else -> worker.execute {
                    try {
                        val result = when(call.method) {
                            "seal","open" -> local(checkNotNull(call.argument<String>("name")),text,call.method=="seal")
                            "send","receive" -> {
                                val encrypt=call.method=="send"
                                val pass=checkNotNull(call.argument<String>("password")).toCharArray()
                                try {
                                    require(text.length <= 30000)
                                    val input=if(encrypt) text.toByteArray() else Base64.decode(text,Base64.NO_WRAP)
                                    val bytes=VaultCipher.run(encrypt,input,pass)
                                    if(encrypt) Base64.encodeToString(bytes,Base64.NO_WRAP) else String(bytes,Charsets.UTF_8)
                                } finally { pass.fill(0.toChar()) }
                            }
                            else -> error("Unsupported")
                        }
                        activity.runOnUiThread { reply.success(result) }
                    } catch (_: Exception) {
                        activity.runOnUiThread { reply.error("private","Unable to open or save data",null) }
                    }
                }
            }
        }
    }
    fun stop(){
        generation++
        pending?.success(false)
        pending=null
        speech?.stop()
        speech?.shutdown()
        speech=null
    }
    fun close(){ stop(); channel.setMethodCallHandler(null); worker.shutdown() }
}
