package app.hamishalmushaf.quran.lectures

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.view.View
import android.webkit.CookieManager
import android.webkit.GeolocationPermissions
import android.webkit.PermissionRequest
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

/**
 * فيديو يوتيوب مضمن بمشغل يوتيوب الرسمي داخل التطبيق.
 *
 * الطريقة الرسمية الموثقة لتطبيقات الهاتف بلا صفحة
 * محلية: تحميل رابط التضمين الرسمي مباشرة بـloadUrl مع
 * ترويسة Referer بهوية التطبيق https://<معرف التطبيق>،
 * فلا صفحة HTML مصنعة ولا أصل مزيف يدعي أنه يوتيوب
 * نفسه. غياب هذه الهوية أو تزويرها يجعل يوتيوب يعامل
 * المشغل كعميل مجهول فيقلل وظائفه ويطلب التحقق وتسجيل
 * الدخول؛ وهنا لا دخول داخل التطبيق أبداً، بل كوكيز
 * يوتيوب نفسها تحفظ في مخزن WebView التطبيق فيتذكر
 * الزائر وموافقته، وأي تحقق مفروض على فيديو بعينه
 * يفتح في تطبيق يوتيوب حيث حساب المستخدم مرتبط أصلاً.
 *
 * لا تبعية خارجية ثقيلة، ولا استخراج روابط بث، ولا
 * تنزيل فيديو. المعرفات تتحقق بنمط صارم قبل بناء
 * الرابط فلا يحقن أي نص آخر، والتنقل الرئيسي يبقى
 * داخل تضمين يوتيوب الرسمي وحده.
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
    private val context: Context,
    youtubeId: String?,
    playlistId: String?,
) : PlatformView {

    /** رابط المشاهدة الرسمي لفتحه في تطبيق يوتيوب عند الحاجة. */
    private val watchUrl: String? = watchUrl(youtubeId, playlistId)

    private val webView: WebView = WebView(context).apply {
        settings.javaScriptEnabled = true
        settings.domStorageEnabled = true
        settings.mediaPlaybackRequiresUserGesture = true
        settings.loadWithOverviewMode = true
        settings.useWideViewPort = true
        settings.cacheMode = WebSettings.LOAD_DEFAULT
        settings.mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
        settings.allowFileAccess = false
        settings.allowContentAccess = false
        settings.setSupportZoom(false)
        settings.builtInZoomControls = false
        settings.displayZoomControls = false
        settings.safeBrowsingEnabled = true
        // وكيل مستخدم سليم: وكيل WebView نفسه بلا علامة
        // «wv» ولا «Version/4.0» اللتين تثيران فحص الروبوت،
        // مع بقاء جهاز المستخدم وإصدار محركه الحقيقيين كما
        // هما بلا ادعاء جهاز أو متصفح آخر.
        settings.userAgentString = normalizedUserAgent(settings.userAgentString)
        // كوكيز يوتيوب الأولى والثالثة مقبولة وتحفظ في
        // مخزن هذا التطبيق، فيتذكر يوتيوب الزائر وموافقته
        // بين المحاضرات بدل معاملته مجهولاً كل مرة. هذه
        // ليست جلسة حساب المستخدم ولا تطلب دخوله هنا.
        CookieManager.getInstance().setAcceptCookie(true)
        CookieManager.getInstance().setAcceptThirdPartyCookies(this, true)
        webChromeClient = object : WebChromeClient() {
            // ملء الشاشة بوضعيات التطبيق العربية نفسها،
            // لا بعرض مخصص من الصفحة يفلت من استعادتها.
            override fun onShowCustomView(
                view: View?,
                callback: CustomViewCallback?,
            ) {
                callback?.onCustomViewHidden()
            }

            override fun onPermissionRequest(request: PermissionRequest?) {
                request?.deny()
            }

            override fun onGeolocationPermissionsShowPrompt(
                origin: String?,
                callback: GeolocationPermissions.Callback?,
            ) {
                callback?.invoke(origin, false, false)
            }
        }
        webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(
                view: WebView?,
                request: WebResourceRequest?,
            ): Boolean {
                val url = request?.url ?: return true
                // إطارات المشغل الرسمي الداخلية وموارده
                // شأن يوتيوب نفسه؛ الحارس على التنقل
                // الرئيسي الذي يغير ما يراه المستخدم.
                if (request.isForMainFrame.not()) {
                    return false
                }
                return handleMainFrameNavigation(url)
            }

            override fun onPageFinished(view: WebView?, url: String?) {
                // تثبيت كوكيز الزائر فوراً حتى لا تضيع
                // بإغلاق اللوح قبل مزامنة النظام الدورية.
                CookieManager.getInstance().flush()
            }
        }
        setBackgroundColor(0xFF000000.toInt())
    }

    init {
        val embedUrl = embedUrl(youtubeId, playlistId)
        if (embedUrl != null) {
            // هوية العميل الرسمية: Referer بصيغة
            // https://<معرف التطبيق> كما تشترط وثائق
            // يوتيوب لتطبيقات الهاتف بلا صفحة محلية.
            val referer = "https://" + context.packageName.lowercase()
            webView.loadUrl(embedUrl, mapOf("Referer" to referer))
        }
    }

    override fun getView(): View = webView

    override fun dispose() {
        CookieManager.getInstance().flush()
        webView.stopLoading()
        webView.webChromeClient = null
        webView.destroy()
    }

    /**
     * حارس التنقل الرئيسي: التضمين الرسمي وحده يبقى
     * داخل التطبيق، وروابط المشاهدة تفتح في تطبيق
     * يوتيوب، وطلبات الدخول لا تعرض هنا أبداً بل تفتح
     * الفيديو نفسه في تطبيق يوتيوب بحساب المستخدم
     * المرتبط هناك، وكل ما عداها محظور.
     *
     * @return true إن عولج التنقل هنا فلا يحمله WebView.
     */
    private fun handleMainFrameNavigation(url: Uri): Boolean {
        if (url.toString() == "about:blank") {
            return false
        }
        val host = url.host?.lowercase() ?: return true
        val path = url.path ?: ""
        val isYoutubeHost = host == "youtube.com" ||
            host.endsWith(".youtube.com") ||
            host == "youtube-nocookie.com" ||
            host.endsWith(".youtube-nocookie.com") ||
            host == "youtu.be"
        // طلب دخول أو حساب: لا يعرض داخل التطبيق أبداً؛
        // الفيديو نفسه يفتح في تطبيق يوتيوب حيث الحساب
        // المرتبط ظاهر مباشرة بلا أي دخول هنا.
        if (host == "accounts.google.com" ||
            (isYoutubeHost && (path.startsWith("/signin") ||
                path.startsWith("/account")))
        ) {
            openInYoutubeApp(watchUrl)
            return true
        }
        if (url.scheme != "https" || !isYoutubeHost) {
            return true
        }
        // صفحة الموافقة الرسمية على نطاق يوتيوب نفسه.
        if (host == "consent.youtube.com") {
            return false
        }
        // التضمين الرسمي وحده بمعرف سليم يبقى داخلاً.
        if (path.startsWith("/embed/") && isValidEmbedPath(path)) {
            return false
        }
        // مشاهدة أو قائمة أو شورتس أو قناة: في تطبيق
        // يوتيوب بحساب المستخدم، لا صفحة ويب هنا.
        if (host == "youtu.be" ||
            path.startsWith("/watch") ||
            path.startsWith("/playlist") ||
            path.startsWith("/shorts/") ||
            path.startsWith("/live/") ||
            path.startsWith("/channel/") ||
            path.startsWith("/@")
        ) {
            openInYoutubeApp(url.toString())
            return true
        }
        return true
    }

    private fun isValidEmbedPath(path: String): Boolean {
        val segment = path.removePrefix("/embed/").substringBefore("/")
        return segment == "videoseries" ||
            VIDEO_ID_PATTERN.matches(segment)
    }

    /** يفتح رابط يوتيوب الرسمي في تطبيق يوتيوب متى وجد. */
    private fun openInYoutubeApp(url: String?) {
        if (url == null) {
            return
        }
        try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
        } catch (_: Throwable) {
            // تعذر الفتح لا يعرض دخولاً هنا ولا يكسر المشغل؛
            // زر «المشاهدة بحسابك في يوتيوب» تحت المشغل
            // هو الطريق الواضح الباقي للمستخدم.
        }
    }

    private fun embedUrl(youtubeId: String?, playlistId: String?): String? {
        // بارامترات المشغل الرسمية وحدها: واجهة عربية،
        // بلا تشغيل تلقائي، وبلا زر ملء شاشة من الصفحة
        // لأن وضعيات التطبيق العربية تديره وتستعيده،
        // وذات الصلة من القناة نفسها، وبلا تعليقات
        // توضيحية فوق الفيديو.
        val params = "autoplay=0&controls=1&fs=0&hl=ar" +
            "&iv_load_policy=3&playsinline=1&rel=0"
        return when {
            youtubeId != null && VIDEO_ID_PATTERN.matches(youtubeId) ->
                "https://www.youtube.com/embed/$youtubeId?$params"
            playlistId != null && PLAYLIST_ID_PATTERN.matches(playlistId) ->
                "https://www.youtube.com/embed/videoseries" +
                    "?list=$playlistId&$params"
            else -> null
        }
    }

    private fun watchUrl(youtubeId: String?, playlistId: String?): String? {
        return when {
            youtubeId != null && VIDEO_ID_PATTERN.matches(youtubeId) ->
                "https://www.youtube.com/watch?v=$youtubeId"
            playlistId != null && PLAYLIST_ID_PATTERN.matches(playlistId) ->
                "https://www.youtube.com/playlist?list=$playlistId"
            else -> null
        }
    }

    companion object {
        /** معرف فيديو يوتيوب: أحد عشر حرفاً لا غير. */
        private val VIDEO_ID_PATTERN = Regex("^[A-Za-z0-9_-]{11}$")

        /** معرف قائمة يوتيوب كما في كتالوج المحاضرات. */
        private val PLAYLIST_ID_PATTERN = Regex("^[A-Za-z0-9_-]{10,64}$")

        /**
         * وكيل مستخدم WebView نفسه منقى من علامتيه
         * الصريحتين، بلا اختراع جهاز أو إصدار آخر.
         */
        private fun normalizedUserAgent(userAgent: String?): String? {
            return userAgent
                ?.replace("; wv", "")
                ?.replace("Version/4.0 ", "")
        }
    }
}
