package ba.reflect.remedia

import android.content.Context
import android.content.pm.verify.domain.DomainVerificationManager
import android.content.pm.verify.domain.DomainVerificationUserState
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import android.os.Handler
import android.os.Looper
import org.json.JSONObject
import java.util.concurrent.atomic.AtomicInteger
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import android.view.View
import android.webkit.*
import android.widget.FrameLayout
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class MainActivity : FlutterActivity() {
    private lateinit var channel: MethodChannel
    private var player: Player? = null
    private val preferences by lazy { getSharedPreferences("playback", MODE_PRIVATE) }
    private var ready = false

    private fun incoming(intent: Intent): String? = when (intent.action) {
        Intent.ACTION_VIEW -> intent.dataString
        Intent.ACTION_SEND -> intent.getStringExtra(Intent.EXTRA_TEXT)
        else -> null
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (ready) incoming(intent)?.let { channel.invokeMethod("open", it) }
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, "remedia")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "websites" -> result.success(mapOf(
                    "TikTok" to preferences.getBoolean("TikTok",true),
                    "Instagram" to preferences.getBoolean("Instagram",false)))
                "setWebsites" -> {
                    val edit = preferences.edit()
                    for (key in listOf("TikTok","Instagram")) {
                        call.argument<Boolean>(key)?.let { edit.putBoolean(key,it) }
                    }
                    edit.apply()
                    result.success(null)
                }
                "muted" -> result.success(preferences.getBoolean("muted", true))
                "setMuted" -> {
                    preferences.edit().putBoolean("muted", call.arguments == true).apply()
                    result.success(null)
                }
                "initial" -> { ready = true; result.success(incoming(intent)) }
                "linkHosts" -> {
                    // Only inspect our own associations. Android owns the user's choices.
                    val hosts = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) runCatching {
                        val state = getSystemService(DomainVerificationManager::class.java)
                            ?.getDomainVerificationUserState(packageName) ?: return@runCatching null
                        state.hostToStateMap.mapValues { (_, value) ->
                            state.isLinkHandlingAllowed && (value == DomainVerificationUserState.DOMAIN_STATE_SELECTED ||
                                value == DomainVerificationUserState.DOMAIN_STATE_VERIFIED)
                        }
                    }.getOrNull() else null
                    result.success(hosts)
                }
                "settings" -> {
                    val uri = Uri.parse("package:$packageName")
                    val action = if (Build.VERSION.SDK_INT >= 31)
                        Settings.ACTION_APP_OPEN_BY_DEFAULT_SETTINGS else Settings.ACTION_APPLICATION_DETAILS_SETTINGS
                    result.success(runCatching { startActivity(Intent(action, uri)) }.isSuccess)
                }
                "youtubeSignedIn" -> {
                    val age = System.currentTimeMillis() - preferences.getLong("youtubeChecked",0L)
                    result.success(if (age in 0L..86400000L) preferences.getBoolean("youtubeSignedIn",false) else null)
                }
                "youtubeBack" -> result.success(player?.youtubeBack() == true)
                "youtubeHistory" -> {
                    player?.showHistory()
                    result.success(null)
                }
                "toggleMute" -> { player?.command("window.reMediaMute?.(!v.muted)"); result.success(null) }

                "togglePlay" -> { player?.command("v.paused ? v.play() : v.pause()"); result.success(null) }
                "speed" -> {
                    val speed = (call.arguments as? Number)?.toDouble()
                    if (speed in listOf(0.5,0.75,1.0,1.25,1.5,2.0)) player?.command("window.reMediaSpeed?.($speed)")
                    result.success(null)
                }
                "original" -> result.success(player?.openOriginal() == true)
                "profile" -> result.success(player?.openProfile() == true)
                "focusClip" -> {
                    player?.command("window.reMediaFullscreen?.(${call.arguments == true})")
                    result.success(null)
                }
                "exitFullscreen" -> result.success(player?.exitFullscreen() == true)
                else -> result.notImplemented()
            }
        }
        engine.platformViewsController.registry.registerViewFactory("video",
            object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
                override fun create(context: Context, id: Int, args: Any?) =
                    (if (args is Map<*,*>) Player(context,args["url"] as String,args["browser"] == true)
                    else Player(context,args as String,false)).also { player = it }
            })
    }

    override fun onDestroy() {
        player?.let { PlaybackService.detach(this, it) }
        super.onDestroy()
    }

    private inner class Player(context: Context, url: String, private var browser: Boolean) : PlatformView, PlaybackService.Controller {
        val frame = FrameLayout(context)
        val web: WebView = object : WebView(context) {
            override fun onWindowVisibilityChanged(visibility: Int) {
                super.onWindowVisibilityChanged(View.VISIBLE)
            }
        }
        private val provider = when (Uri.parse(url).host?.substringAfter('.')) {
            "instagram.com" -> "instagram.com"
            "tiktok.com" -> "tiktok.com"
            else -> "youtube.com"
        }
        private val hosts = when (provider) {
            "instagram.com" -> setOf("www.instagram.com","instagram.com","m.instagram.com")
            "tiktok.com" -> setOf("www.tiktok.com","vm.tiktok.com","vt.tiktok.com","m.tiktok.com","tiktok.com")
            else -> setOf("m.youtube.com","www.youtube.com","music.youtube.com","youtube.com")
        }
        private val accountHosts = setOf("accounts.google.com", "accounts.youtube.com", "consent.google.com", "consent.youtube.com")
        private var accountHost: String? = null

        private fun showAccountHost(host: String?) {
            if (player !== this || accountHost == host) return
            accountHost = host
            val secure = WindowManager.LayoutParams.FLAG_SECURE
            if (host != null) {
                window.addFlags(secure)
                PlaybackService.detach(applicationContext,this)
            } else {
                window.clearFlags(secure)
            }
            channel.invokeMethod("accountHost",host)
        }

        fun youtubeBack(): Boolean {
            if (provider != "youtube.com" || accountHost != null || !web.canGoBack()) return false
            val history = web.copyBackForwardList()
            val previous = history.getItemAtIndex(history.currentIndex - 1) ?: return false
            if (Uri.parse(previous.url).host !in hosts) return false
            web.goBack()
            return true
        }

        // A short-lived UI hint only. Never read credentials, cookies or profile details.
        private fun updateYouTubeHint() {
            if (provider != "youtube.com" || !canControlMedia()) return
            web.evaluateJavascript("window.ytcfg?.get?.('LOGGED_IN')") { value ->
                if (player !== this || !canControlMedia()) return@evaluateJavascript
                val signedIn = value?.toBooleanStrictOrNull() ?: return@evaluateJavascript
                preferences.edit().putBoolean("youtubeSignedIn",signedIn)
                    .putLong("youtubeChecked",System.currentTimeMillis()).apply()
                channel.invokeMethod("youtubeSignedIn",signedIn)
            }
        }

        fun showHistory() {
            if (provider == "youtube.com" && accountHost == null) {
                command("v.pause()")
                PlaybackService.detach(applicationContext,this)
                web.loadUrl("https://m.youtube.com/feed/history")
            }
        }

        private fun canControlMedia(): Boolean {
            if (provider != "youtube.com") return true
            return accountHost == null && Uri.parse(web.url.orEmpty()).host in hosts
        }

        private val muted = preferences.getBoolean("muted",true)
        private val script = assets.open(if (provider=="youtube.com") "player.js" else "social.js").bufferedReader().use { it.readText() }
            .replace("DEFAULT_MUTED", muted.toString())
        private var creator = ""
        private var original = Uri.parse(url.removeSuffix("embed/"))
        private val nativeApp = "com.instagram.android"
        fun openOriginal(): Boolean {
            if (provider != "instagram.com") return false
            // Explicit packages avoid sending the same link back into ReMedia.
            return runCatching { startActivity(Intent(Intent.ACTION_VIEW,original).setPackage(nativeApp)) }.isSuccess
        }
        private val username = Regex("[A-Za-z0-9_][A-Za-z0-9_.]{0,29}")
        fun openProfile(): Boolean {
            if (!username.matches(creator) || provider == "youtube.com") return false
            command("v.pause()")
            val path = if (provider == "tiktok.com") "@$creator" else "$creator/"
            val link = Uri.parse("https://www.$provider/$path")
            if (provider == "tiktok.com") {
                browser = true
                channel.invokeMethod("profileWebsite",null)
                clearWebsiteState()
                web.loadUrl(link.toString())
                return true
            }
            return runCatching { startActivity(Intent(Intent.ACTION_VIEW, link).setPackage(nativeApp)) }
                .recoverCatching { startActivity(Intent(Intent.ACTION_VIEW, link)) }.isSuccess
        }

        private fun loadTikTokEmbed(path: String): Boolean {
            val match = Regex("^/@([a-zA-Z0-9._]+)/video/([0-9]{15,22})/?$").matchEntire(path) ?: return false
            creator = match.groupValues[1]
            val page = assets.open("tiktok.html").bufferedReader().use { it.readText() }
                .replace("VIDEO_ID", match.groupValues[2]).replace("DEFAULT_MUTED", muted.toString())
            web.loadDataWithBaseURL("https://appassets.androidplatform.net/",page,"text/html","UTF-8",null)
            return true
        }
        private val blockedRequests = AtomicInteger()
        private val handler = Handler(Looper.getMainLooper())
        private var soundOff: Boolean? = null
        private var failed = false
        private var loaded = false
        private fun clearWebsiteState() {
            if (!browser || !loaded) return
            loaded = false
            creator = ""
            PlaybackService.detach(applicationContext,this)
            channel.invokeMethod("clip", null)
        }
        private fun failure() {
            if (player !== this || failed) return
            failed = true
            handler.removeCallbacksAndMessages(null)
            command("v.pause()")
            PlaybackService.detach(applicationContext,this)
            channel.invokeMethod("failed", null)
        }
        private val poll = object : Runnable {
            override fun run() {
                if (player !== this@Player) return
                handler.postDelayed(this, if (provider == "youtube.com") 750L else 350L)
                if (!canControlMedia()) return
                web.evaluateJavascript("window.reMediaState?.()") { raw ->
                    if (failed || player !== this@Player || !canControlMedia()) return@evaluateJavascript
                    if (raw != null && raw.startsWith("{")) {
                        val data = runCatching { JSONObject(raw) }.getOrNull() ?: return@evaluateJavascript
                        if (soundOff != data.optBoolean("muted")) {
                            soundOff = data.optBoolean("muted")
                            channel.invokeMethod("sound", soundOff)
                        }
                        if (provider != "youtube.com") {
                            if (data.optBoolean("failed")) {
                                failure()
                                return@evaluateJavascript
                            }
                            if (data.optBoolean("playing") || data.optLong("duration")>0) loaded=true
                            if (provider=="instagram.com" || browser) {
                                val name = data.optString("creator")
                                if (username.matches(name)) creator=name
                            }
                            if (creator.isNotEmpty()) data.put("title", "@$creator")
                            channel.invokeMethod("clip", mapOf(
                                "focused" to data.optBoolean("focused"), "canFocus" to data.optBoolean("canFocus"),
                                "creator" to creator, "playing" to data.optBoolean("playing"),
                                "rate" to data.optDouble("rate",1.0), "position" to data.optLong("position"),
                                "duration" to data.optLong("duration")))
                        }
                        data.put("requests", blockedRequests.get())
                        if (data.optBoolean("ended")) PlaybackService.detach(applicationContext,this@Player)
                        else PlaybackService.update(applicationContext,this@Player,data)
                    } else clearWebsiteState()
                }
            }
        }

        override fun command(js: String) {
            if (!canControlMedia()) return
            web.evaluateJavascript("(()=>{const v=window.reMediaMedia?.();if(v){$js;}})()",null)
        }

        override fun close() {
            command("v.pause()")
            channel.invokeMethod("close", null)
        }
        private var fullscreen: WebChromeClient.CustomViewCallback? = null

        fun exitFullscreen(): Boolean {
            val callback = fullscreen ?: return false
            fullscreen = null
            frame.removeViewAt(1)
            web.visibility = View.VISIBLE
            callback.onCustomViewHidden()
            if (player === this) channel.invokeMethod("fullscreen", false)
            return true
        }

        init {
            frame.addView(web, FrameLayout.LayoutParams(-1,-1))
            web.setBackgroundColor(0xff05070b.toInt())
            web.settings.apply {
                javaScriptEnabled = true
                domStorageEnabled = true
                allowFileAccess = false
                allowContentAccess = false
                mediaPlaybackRequiresUserGesture = false
                if (provider == "tiktok.com") {
                    useWideViewPort = true
                    loadWithOverviewMode = true
                    userAgentString = userAgentString.substringBefore("(") + "(X11; Linux x86_64)" +
                        userAgentString.substringAfter(")").replace("Version/4.0 ", "").replace(" Mobile ", " ")
                }
            }
            if (WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)) {
                WebViewCompat.addDocumentStartJavaScript(web,script,
                    hosts.map { "https://$it" }.toSet())
            }
            web.webChromeClient = object : WebChromeClient() {
                override fun onShowCustomView(view: View, callback: CustomViewCallback) {
                    if (fullscreen != null) return callback.onCustomViewHidden()
                    fullscreen = callback
                    web.visibility = View.INVISIBLE
                    frame.addView(view, FrameLayout.LayoutParams(-1,-1))
                    channel.invokeMethod("fullscreen", true)
                }
                override fun onHideCustomView() { exitFullscreen() }
            }
            web.webViewClient = object : WebViewClient() {
                override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                    val uri = request.url
                    val host = uri.host ?: return true
                    if (uri.scheme != "https") return true
                    if (!request.isForMainFrame) return false
                    if (provider == "youtube.com") {
                        if (uri.userInfo != null || uri.port !in setOf(-1, 443)) return true
                        // Follow the website's own sign-in links using the standard WebView.
                        return host !in hosts && host !in accountHosts
                    }
                    if (host !in hosts) return true
                    val path = uri.path.orEmpty()
                    if (browser) return false
                    if (provider=="tiktok.com") return loadTikTokEmbed(path)
                    val id = Regex("^/(?:[A-Za-z0-9._]+/)?(?:reels?|p|tv)/([A-Za-z0-9_-]{5,64})/?$")
                        .matchEntire(path)?.groupValues?.get(1) ?: return false
                    original = Uri.parse("https://www.instagram.com/p/$id/")
                    view.loadUrl("https://www.instagram.com/p/$id/embed/")
                    return true
                }
                override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? {
                    val host = request.url.host.orEmpty()
                    val path = request.url.path.orEmpty()
                    val blocked = adHosts.any { host == it || host.endsWith(".$it") } ||
                        (host.endsWith(".youtube.com") && adPaths.any { path.startsWith(it) })
                    if (blocked) blockedRequests.incrementAndGet()
                    return if (blocked) WebResourceResponse("text/plain","utf-8",204,"No Content",
                        emptyMap(), "".byteInputStream()) else null
                }
                override fun onPageStarted(view: WebView, url: String, favicon: android.graphics.Bitmap?) {
                    if (provider != "youtube.com") return
                    val host = Uri.parse(url).host
                    if (host in accountHosts) showAccountHost(host)
                }
                override fun onPageCommitVisible(view: WebView, url: String) {
                    if (provider == "youtube.com" && Uri.parse(url).host in hosts) {
                        showAccountHost(null)
                    }
                }
                override fun onPageFinished(view: WebView, url: String) {
                    if (Uri.parse(url).host in hosts) {
                        view.evaluateJavascript(script, null)
                        updateYouTubeHint()
                    }
                }
                override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
                    if (request.isForMainFrame) failure()
                }
            }
            player?.let { it.showAccountHost(null); PlaybackService.detach(applicationContext, it) }
            if (provider != "tiktok.com" || browser || !loadTikTokEmbed(original.path.orEmpty())) {
                web.loadUrl(if (provider=="instagram.com" && browser) original.toString() else url)
            }
            handler.post(poll)
            if (!browser && provider != "youtube.com") handler.postDelayed({ if (!loaded && !browser) failure() }, 20000)
        }
        override fun getView(): View = frame
        override fun dispose() {
            handler.removeCallbacksAndMessages(null)
            PlaybackService.detach(applicationContext, this)
            showAccountHost(null)
            if (player === this) player = null
            exitFullscreen()
            frame.removeAllViews()
            web.destroy()
        }
    }

    companion object {
        private val adHosts = listOf("doubleclick.net","googlesyndication.com","googleadservices.com","googletagservices.com")
        private val adPaths = listOf("/api/stats/ads","/pagead/","/get_midroll_info","/ptracking","/api/stats/atr")
    }
}
