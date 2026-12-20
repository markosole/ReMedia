package ba.reflect.remedia

import android.app.*
import android.content.*
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.SystemClock
import org.json.JSONObject
import java.io.FileDescriptor
import java.io.PrintWriter
import java.lang.ref.WeakReference

class PlaybackService : Service() {
    interface Controller {
        fun command(js: String)
        fun close()
    }

    companion object {
        private var controller = WeakReference<Controller>(null)
        private var instance: PlaybackService? = null
        private var state = JSONObject()
        private var started = false

        fun update(context: Context, owner: Controller, data: JSONObject) {
            state = data
            if (!started && data.optBoolean("playing")) {
                controller = WeakReference(owner)
                val intent = Intent(context, PlaybackService::class.java)
                try {
                    if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(intent)
                    else context.startService(intent)
                    started = true
                } catch (_: IllegalStateException) {
                    // Android may defer a new session until the activity is visible.
                }
            }
            if (controller.get() === owner) instance?.publish()
        }

        fun detach(context: Context, owner: Controller) {
            if (controller.get() !== owner) return
            controller.clear()
            started = false
            context.stopService(Intent(context, PlaybackService::class.java))
        }
    }

    private lateinit var session: MediaSession
    private var lastTitle = ""
    private var lastDuration = -1L
    private var lastPlaying: Boolean? = null
    private val noisy = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) controls.onPause()
        }
    }
    private val controls = object : MediaSession.Callback() {
        override fun onPlay() { controller.get()?.command("v.play()") }
        override fun onPause() { controller.get()?.command("v.pause()") }
        override fun onFastForward() { controller.get()?.command("v.currentTime += 10") }
        override fun onRewind() { controller.get()?.command("v.currentTime = Math.max(0, v.currentTime - 10)") }
        override fun onSeekTo(pos: Long) { controller.get()?.command("v.currentTime = ${pos.coerceAtLeast(0) / 1000.0}") }
        override fun onStop() { controller.get()?.close(); stopSelf() }
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel("media", "Playback", NotificationManager.IMPORTANCE_LOW))
        }
        session = MediaSession(this, "ReMedia").apply {
            setCallback(controls)
            setSessionActivity(PendingIntent.getActivity(this@PlaybackService, 0,
                Intent(this@PlaybackService, MainActivity::class.java).setAction(Intent.ACTION_MAIN),
                PendingIntent.FLAG_IMMUTABLE))
            isActive = true
        }
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(noisy, filter, RECEIVER_NOT_EXPORTED)
        else registerReceiver(noisy, filter)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, id: Int): Int {
        when (intent?.action) {
            "pause" -> controls.onPause()
            "play" -> controls.onPlay()
            "stop" -> controls.onStop()
        }
        publish()
        return START_NOT_STICKY
    }

    private fun action(name: String, icon: Int): Notification.Action {
        val intent = Intent(this, PlaybackService::class.java).setAction(name)
        return Notification.Action.Builder(icon, name.replaceFirstChar { it.uppercase() },
            PendingIntent.getService(this, 0, intent, PendingIntent.FLAG_IMMUTABLE)).build()
    }

    private fun publish() {
        val playing = state.optBoolean("playing")
        val title = state.optString("title").take(200).ifBlank { "ReMedia" }
        val duration = state.optLong("duration", 0)
        val actions = PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or
            PlaybackState.ACTION_PLAY_PAUSE or PlaybackState.ACTION_STOP
        session.setPlaybackState(PlaybackState.Builder()
            .setActions(if (duration > 0) actions or PlaybackState.ACTION_SEEK_TO or
                PlaybackState.ACTION_FAST_FORWARD or PlaybackState.ACTION_REWIND else actions)
            .setState(if (playing) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED,
                state.optLong("position"), if (playing) state.optDouble("rate",1.0).toFloat() else 0f,
                SystemClock.elapsedRealtime()).build())
        if (title == lastTitle && duration == lastDuration && playing == lastPlaying) return
        lastTitle = title
        lastDuration = duration
        lastPlaying = playing
        session.setMetadata(MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, title)
            .putLong(MediaMetadata.METADATA_KEY_DURATION, duration).build())
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this,"media") else Notification.Builder(this)
        startForeground(11, builder.setSmallIcon(R.drawable.mark)
            .setContentTitle(title).setContentIntent(session.controller.sessionActivity)
            .setOngoing(playing).setOnlyAlertOnce(true)
            .addAction(if (playing) action("pause",android.R.drawable.ic_media_pause)
                else action("play",android.R.drawable.ic_media_play))
            .addAction(action("stop",android.R.drawable.ic_menu_close_clear_cancel))
            .setStyle(Notification.MediaStyle().setMediaSession(session.sessionToken)
                .setShowActionsInCompactView(0,1)).build())
    }

    override fun dump(fd: FileDescriptor, writer: PrintWriter, args: Array<out String>) {
        writer.println(state)
    }
    override fun onBind(intent: Intent?) = null
    override fun onDestroy() {
        unregisterReceiver(noisy)
        session.release()
        instance = null
        started = false
        super.onDestroy()
    }
}
