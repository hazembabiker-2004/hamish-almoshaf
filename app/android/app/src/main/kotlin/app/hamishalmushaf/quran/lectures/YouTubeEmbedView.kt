package app.hamishalmushaf.quran.lectures

import android.content.Context
import android.view.View
import android.webkit.WebChromeClient
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

/**
 * فيديو يوتيوب مضمن بمشغل يوتيوب الرسمي داخل التطبيق.
 *
 * WebView أصلي صغير يعرض صفحة تضمين youtube-nocookie
 * الرسمية وحدها: لا تبعية خارجية ثقيلة، ولا استخراج
 * روابط بث، ولا تنزيل فيديو. المعرفات تتحقق بنمط صارم
 * قبل بناء الرابط فلا يحقن أي نص آخر في الصفحة، والعرض
 * ينشأ عند فتح محاضرة مرئية ويدمر عند إغلاق لوحها.
 */
class YouTubeEmbedViewFactory : PlatformViewFactory(StandardMessageCodec.INSTANCE) {

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val params = args as? Map<*, *>
        val youtubeId = params?.get("youtubeId") as? String
        val playlistId = params?.get("playlistId") as? String
        return YouTubeEmbedView(context, youtubeId, playlistId)
    }

    companion object {
        /** نوع العرض المتفق عليه مع Dart في youtube_embed.dart. */
        const val VIEW_TYPE = "app.hamishalmushaf.quran/youtube_embed"
    }
}

private class YouTubeEmbedView(
    context: Context,
    youtubeId: String?,
    playlistId: String?,
) : PlatformView {

    private val webView: WebView = WebView(context).apply {
        settings.javaScriptEnabled = true
        settings.domStorageEnabled = true
        settings.mediaPlaybackRequiresUserGesture = true
        settings.loadWithOverviewMode = true
        settings.useWideViewPort = true
        settings.cacheMode = WebSettings.LOAD_DEFAULT
        webChromeClient = WebChromeClient()
        webViewClient = object : WebViewClient() {
            // التنقل يبقى داخل تضمين يوتيوب الرسمي وحده؛
            // أي رابط آخر لا يفتح داخل هذا العرض الصغير.
            override fun shouldOverrideUrlLoading(
                view: WebView?,
                request: android.webkit.WebResourceRequest?,
            ): Boolean {
                val host = request?.url?.host ?: return true
                return !(host.endsWith("youtube-nocookie.com") ||
                    host.endsWith("youtube.com") ||
                    host.endsWith("google.com") ||
                    host.endsWith("gstatic.com"))
            }
        }
        setBackgroundColor(0xFF000000.toInt())
    }

    init {
        val embedUrl = embedUrl(youtubeId, playlistId)
        if (embedUrl != null) {
            val html = """
                <!DOCTYPE html>
                <html>
                <head>
                <meta name="viewport" content="width=device-width, initial-scale=1">
                <style>
                  html, body { margin: 0; padding: 0; background: #000; height: 100%; }
                  iframe { border: 0; width: 100%; height: 100%; display: block; }
                </style>
                </head>
                <body>
                <iframe src="$embedUrl" title="YouTube video player"
                  allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture"
                  allowfullscreen referrerpolicy="strict-origin-when-cross-origin"></iframe>
                </body>
                </html>
            """.trimIndent()
            webView.loadDataWithBaseURL(
                "https://www.youtube-nocookie.com",
                html,
                "text/html",
                "UTF-8",
                null,
            )
        }
    }

    override fun getView(): View = webView

    override fun dispose() {
        webView.stopLoading()
        webView.webChromeClient = null
        webView.destroy()
    }

    private fun embedUrl(youtubeId: String?, playlistId: String?): String? {
        val videoPattern = Regex("^[A-Za-z0-9_-]{6,20}$")
        val playlistPattern = Regex("^[A-Za-z0-9_-]{10,64}$")
        return when {
            youtubeId != null && videoPattern.matches(youtubeId) ->
                "https://www.youtube-nocookie.com/embed/$youtubeId?rel=0&playsinline=1"
            playlistId != null && playlistPattern.matches(playlistId) ->
                "https://www.youtube-nocookie.com/embed/videoseries" +
                    "?list=$playlistId&rel=0&playsinline=1"
            else -> null
        }
    }
}
