package com.example.baraka30

import android.app.*
import android.content.*
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import android.os.PowerManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

object ListeningBridge {
    private var channel: MethodChannel? = null
    // Activity calls and service callbacks run on the main thread. Coalesce
    // updates while Android is starting a service, including a rapid Stop.
    private val starting = mutableMapOf<Class<out AudioTask>, Intent?>()
    private val running = mutableMapOf<Class<out AudioTask>, AudioTask>()

    private fun stop(type: Class<out AudioTask>) {
        if (starting.containsKey(type)) starting[type] = null
        running.remove(type)?.stopSelf()
    }

    private fun update(ctx: Context, type: Class<out AudioTask>, intent: Intent) {
        running[type]?.let { it.render(intent); return }
        if (!starting.containsKey(type)) {
            val service = if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(intent) else ctx.startService(intent)
            check(service != null)
        }
        starting[type] = intent
    }

    fun ready(task: AudioTask, intent: Intent) {
        val type = task.javaClass
        val next = starting.remove(type)
        // Even when stopped during startup, promote before stopping.
        task.render(next ?: intent)
        if (next == null) {
            finished(task)
            task.stopSelf()
        }
    }

    fun active(task: AudioTask) { running[task.javaClass] = task }
    fun finished(task: AudioTask) {
        if (running[task.javaClass] === task) running.remove(task.javaClass)
    }

    fun send(command: String, value: Long? = null) = channel?.invokeMethod(command, value)
    fun attach(ctx: Context, messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, "baraka30/listening").apply {
            setMethodCallHandler { call, result ->
                try {
                    if (call.method == "wifi") {
                        val cm = ctx.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
                        result.success(cm.getNetworkCapabilities(cm.activeNetwork)?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true)
                    } else {
                        val type = if (call.method == "download") AudioDownloadService::class.java else ListeningService::class.java
                        val intent = Intent(ctx, type)
                        if (call.argument<Boolean>("stop") == true) stop(type)
                        else {
                            intent.putExtra("title", call.argument<String>("title"))
                            intent.putExtra("artist", call.argument<String>("artist"))
                            intent.putExtra("playing", call.argument<Boolean>("playing") == true)
                            for (k in listOf("duration","position","speed")) intent.putExtra(k, call.argument<Number>(k)?.toLong() ?: 0L)
                            update(ctx, type, intent)
                        }
                        result.success(true)
                    }
                } catch (e: Exception) { result.error("listening", e.message, null) }
            }
        }
    }
    fun detach(ctx: Context) {
        channel?.setMethodCallHandler(null)
        channel = null
        stop(ListeningService::class.java)
        stop(AudioDownloadService::class.java)
    }
}

abstract class AudioTask : Service() {
    protected abstract fun showNotification(i: Intent)
    fun render(intent: Intent) {
        try {
            showNotification(intent)
            foreground = true
            ListeningBridge.active(this)
        } catch (failure: RuntimeException) {
            // Android can revoke service access while audio is loading.
            android.util.Log.w("Baraka", "Media controls unavailable", failure)
            ListeningBridge.finished(this)
            stopSelf()
        }
    }
    final override fun onStartCommand(i: Intent?, flags: Int, startId: Int): Int {
        when {
            i == null -> stopSelf(startId)
            i.action != null -> {
                ListeningBridge.send(i.action!!)
                if (!foreground) stopSelf(startId)
            }
            else -> ListeningBridge.ready(this, i)
        }
        return START_NOT_STICKY
    }
    private var foreground = false
    private lateinit var wake: PowerManager.WakeLock
    override fun onBind(intent: Intent?) = null
    override fun onCreate() {
        super.onCreate()
        wake = (getSystemService(POWER_SERVICE) as PowerManager).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "Baraka:" + javaClass.simpleName)
        wake.setReferenceCounted(false)
    }
    fun hold(active: Boolean) {
        if (active) wake.acquire(30 * 60 * 1000L) else if (wake.isHeld) wake.release()
    }
    @Suppress("DEPRECATION")
    fun notice(i: Intent, id: String, name: String): Notification.Builder {
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(NotificationChannel(id, name, NotificationManager.IMPORTANCE_LOW))
            Notification.Builder(this,id)
        } else Notification.Builder(this)
        return builder.setSmallIcon(android.R.drawable.ic_media_play)
            .setContentTitle(i.getStringExtra("title")).setContentText(i.getStringExtra("artist"))
            .setContentIntent(PendingIntent.getActivity(this, 7313, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_IMMUTABLE))
            .setShowWhen(false).setOnlyAlertOnce(true).setOngoing(true)
    }
    override fun onDestroy() {
        ListeningBridge.finished(this)
        hold(false)
        super.onDestroy()
    }
}

class AudioDownloadService : AudioTask() {
    override fun showNotification(i: Intent) {
        startForeground(7314, notice(i,"recitation_downloads","Audio downloads").build())
        hold(true)
    }
    override fun onTimeout(startId: Int, fgsType: Int) {
        ListeningBridge.send("pauseDownload")
        stopSelf()
    }
}

class ListeningService : AudioTask() {
    private lateinit var media: MediaSession
    private val noisy = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) { ListeningBridge.send("pause") }
    }
    private var registered = false
    private fun prepareSession() {
        if (::media.isInitialized) return
        media = MediaSession(this, "Baraka")
        media.setCallback(object : MediaSession.Callback() {
            override fun onPlay() { ListeningBridge.send("play") }
            override fun onPause() { ListeningBridge.send("pause") }
            override fun onStop() { ListeningBridge.send("stop") }
            override fun onSkipToNext() { ListeningBridge.send("next") }
            override fun onSkipToPrevious() { ListeningBridge.send("previous") }
            override fun onSeekTo(pos: Long) { ListeningBridge.send("seek", pos) }
        })
        media.isActive = true
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(noisy, filter, RECEIVER_NOT_EXPORTED)
        else registerReceiver(noisy, filter)
        registered = true
    }
    @Suppress("DEPRECATION")
    override fun showNotification(i: Intent) {
        prepareSession()
        val playing = i.getBooleanExtra("playing",false)
        val builder = notice(i,"recitation_session","Recitation")
        fun action(key: String, icon: Int) {
            builder.addAction(icon, key, PendingIntent.getService(this, 7315,
                Intent(this, ListeningService::class.java).setAction(key), PendingIntent.FLAG_IMMUTABLE))
        }
        action("previous", android.R.drawable.ic_media_previous)
        if (playing) action("pause",android.R.drawable.ic_media_pause) else action("play",android.R.drawable.ic_media_play)
        action("next",android.R.drawable.ic_media_next)
        action("stop",android.R.drawable.ic_menu_close_clear_cancel)
        media.setMetadata(MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE,i.getStringExtra("title"))
            .putString(MediaMetadata.METADATA_KEY_ARTIST,i.getStringExtra("artist"))
            .putLong(MediaMetadata.METADATA_KEY_DURATION,i.getLongExtra("duration",0)).build())
        media.setPlaybackState(PlaybackState.Builder()
            .setActions(PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or PlaybackState.ACTION_PLAY_PAUSE or PlaybackState.ACTION_SKIP_TO_NEXT or PlaybackState.ACTION_SKIP_TO_PREVIOUS or PlaybackState.ACTION_SEEK_TO or PlaybackState.ACTION_STOP)
            .setState(if (playing) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED,
                i.getLongExtra("position",0), if (playing) i.getLongExtra("speed",1000)/1000f else 0f).build())
        startForeground(7313,builder.setStyle(Notification.MediaStyle().setMediaSession(media.sessionToken).setShowActionsInCompactView(0,1,2)).build())
        hold(playing)
    }
    override fun onDestroy() {
        if (registered) unregisterReceiver(noisy)
        if (::media.isInitialized) media.release()
        super.onDestroy()
    }
}
