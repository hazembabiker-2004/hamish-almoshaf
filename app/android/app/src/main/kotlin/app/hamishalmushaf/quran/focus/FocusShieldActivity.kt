package app.hamishalmushaf.quran.focus

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

/**
 * صفحة الحجب التي تظهر فوق التطبيق المحظور عند فتحه بأي
 * طريق، بهوية «الهامش الحي»: ورق دافئ وقوس مسجدي ونجمة
 * ثمانية ذهبية وخطا التطبيق نفسهما، وكلمات عربية بسيطة
 * يفهمها كل عمر بلا شرح تقني.
 *
 * تعرض ما بقي من الوقت واسم التطبيق الذي ينتظر، وطريق
 * العودة إلى «هامش المصحف» أو الشاشة الرئيسية أو مكالمة
 * طوارئ. لا زر إنهاء هنا احتكاكاً مقصوداً. تنسحب فوراً
 * عند انتهاء الوقت أو بدء مكالمة، والمكالمات والطوارئ
 * والمنبهات ومواقيت الصلاة تعمل كالعادة دائماً.
 */
internal class FocusShieldActivity : Activity() {

    private val handler = Handler(Looper.getMainLooper())
    private lateinit var remainingView: TextView
    private lateinit var waitingView: TextView
    private var receiverRegistered = false

    private val endedReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            finish()
        }
    }

    private val ticker = object : Runnable {
        override fun run() {
            if (refresh()) {
                handler.postDelayed(this, 1_000L)
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.decorView.layoutDirection = View.LAYOUT_DIRECTION_RTL
        hideSystemBars()
        setContentView(buildContent())
        val filter = IntentFilter(FocusSessionManager.ACTION_SESSION_ENDED)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(endedReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(endedReceiver, filter)
        }
        receiverRegistered = true
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (::waitingView.isInitialized) {
            waitingView.text = waitingText()
        }
    }

    override fun onResume() {
        super.onResume()
        // ظاهرة فعلاً الآن وحدها؛ إن غطاها شيء آخر عرفت
        // مراقبة التركيز أنها ليست وجه الشاشة فأعادتها.
        isShowing = true
        handler.removeCallbacks(ticker)
        handler.post(ticker)
    }

    override fun onPause() {
        isShowing = false
        handler.removeCallbacks(ticker)
        super.onPause()
    }

    override fun onDestroy() {
        isShowing = false
        handler.removeCallbacks(ticker)
        if (receiverRegistered) {
            try {
                unregisterReceiver(endedReceiver)
            } catch (_: RuntimeException) {
                // مسجل أصلاً من النظام؛ لا شيء يحرر.
            }
            receiverRegistered = false
        }
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        // الرجوع يذهب إلى الشاشة الرئيسية لا إلى المحظور.
        goHome()
    }

    /** يعيد true ما دامت الجلسة سارية والصفحة يجب أن تبقى. */
    private fun refresh(): Boolean {
        val session = FocusStore.load(this)
        val now = System.currentTimeMillis()
        if (session == null || !session.isActive(this)) {
            if (session != null) {
                FocusSessionManager.onTimeExpired(this)
            }
            finish()
            return false
        }
        if (FocusGuard.isCallInProgress(this)) {
            // مكالمة واردة أو جارية: تنسحب الصفحة فوراً.
            finish()
            return false
        }
        val remainingSeconds = (session.remainingMillis(this) + 999L) / 1_000L
        val hours = remainingSeconds / 3_600L
        val minutes = (remainingSeconds % 3_600L) / 60L
        val seconds = remainingSeconds % 60L
        remainingView.text = if (hours > 0) {
            "%d:%02d:%02d".format(hours, minutes, seconds)
        } else {
            "%02d:%02d".format(minutes, seconds)
        }
        remainingView.contentDescription =
            "بقي على انتهاء وقت التركيز $minutes دقيقة و$seconds ثانية"
        return true
    }

    private fun waitingText(): String {
        val label = intent.getStringExtra(EXTRA_BLOCKED_LABEL)
            ?.takeIf { it.isNotBlank() } ?: "هذا التطبيق"
        return "«$label» ينتظر حتى ينتهي وقتك"
    }

    private fun buildContent(): View {
        val amiri = appTypeface("Amiri-Bold.ttf", bold = true)
        val plex = appTypeface("IBMPlexSansArabic-Regular.ttf", bold = false)
        val plexBold = appTypeface("IBMPlexSansArabic-Bold.ttf", bold = true)

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            background = archBackground()
            setPadding(dp(28), dp(40), dp(28), dp(32))
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            )
        }
        card.addView(
            EightPointStarView(this).apply {
                layoutParams = LinearLayout.LayoutParams(dp(76), dp(76))
                contentDescription = "نجمة هامش المصحف"
            },
        )
        card.addView(spacer(10))
        card.addView(text("وقت التركيز", 34f, MOSQUE_DARK, amiri))
        card.addView(text("ارجع إلى وردك وحفظك", 18f, GOLD_DARK, plexBold))
        card.addView(spacer(18))
        card.addView(text("بقي من الوقت", 15f, INK, plex))
        remainingView = text("00:00", 58f, MOSQUE, plexBold).apply {
            setPadding(0, 0, 0, 0)
        }
        card.addView(remainingView)
        waitingView = text(waitingText(), 17f, INK, plex)
        card.addView(waitingView)
        card.addView(spacer(22))
        card.addView(button("أرجع إلى هامش المصحف", MOSQUE, PAPER, plexBold) {
            openOwnApp()
        })
        card.addView(spacer(12))
        card.addView(button("الشاشة الرئيسية", PAPER, MOSQUE_DARK, plexBold, outlined = true) {
            goHome()
        })
        card.addView(spacer(12))
        card.addView(button("مكالمة طوارئ", PAPER, CLAY, plexBold, outlined = true) {
            dialEmergency()
        })
        card.addView(spacer(20))
        card.addView(
            text(
                "لا إيقاف مبكراً حتى ينتهي الوقت. المكالمات والطوارئ " +
                    "والمنبهات ومواقيت الصلاة تعمل كالعادة",
                14f, GOLD_DARK, plexBold,
            ),
        )

        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(20), dp(28), dp(20), dp(28))
            addView(card)
        }
        return ScrollView(this).apply {
            setBackgroundColor(PAPER)
            isFillViewport = true
            addView(
                column,
                FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                ),
            )
        }
    }

    /** قوس ورقي دافئ بحافة ذهبية، كقوس محراب بسيط. */
    private fun archBackground(): GradientDrawable =
        GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            setColor(PAPER_WARM)
            setStroke(dp(2), GOLD)
            val arch = dp(140).toFloat()
            val corner = dp(24).toFloat()
            cornerRadii = floatArrayOf(
                arch, arch, arch, arch,
                corner, corner, corner, corner,
            )
        }

    /**
     * خط التطبيق نفسه من أصوله، فصفحة الحجب من عائلة
     * الواجهة لا غريبة عنها؛ وإن تعذر قراءته خط النظام.
     */
    private fun appTypeface(fileName: String, bold: Boolean): Typeface =
        try {
            Typeface.createFromAsset(
                assets,
                "flutter_assets/assets/fonts/$fileName",
            )
        } catch (_: RuntimeException) {
            if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
        }

    private fun text(
        value: String,
        sizeSp: Float,
        color: Int,
        typeface: Typeface,
    ): TextView = TextView(this).apply {
        text = value
        textSize = sizeSp
        setTextColor(color)
        gravity = Gravity.CENTER
        this.typeface = typeface
        setPadding(0, dp(5), 0, dp(5))
        layoutParams = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        )
    }

    private fun button(
        label: String,
        background: Int,
        foreground: Int,
        typeface: Typeface,
        outlined: Boolean = false,
        onClick: () -> Unit,
    ): Button = Button(this).apply {
        text = label
        textSize = 18f
        setTextColor(foreground)
        this.typeface = typeface
        minHeight = dp(58)
        stateListAnimator = null
        this.background = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            setColor(background)
            cornerRadius = dp(16).toFloat()
            if (outlined) {
                setStroke(dp(2), GOLD)
            }
        }
        layoutParams = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        )
        setOnClickListener { onClick() }
    }

    private fun spacer(heightDp: Int): View = View(this).apply {
        layoutParams = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT, dp(heightDp),
        )
    }

    private fun openOwnApp() {
        val launch = packageManager.getLaunchIntentForPackage(packageName)
        if (launch != null) {
            launch.addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP,
            )
            startActivity(launch)
        }
        finish()
    }

    private fun goHome() {
        startActivity(
            Intent(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_HOME)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
        finish()
    }

    private fun dialEmergency() {
        // لوحة الاتصال بلا إذن مكالمات، والمستخدم يطلب بنفسه؛
        // الطوارئ لا تحظر ولا تؤخر أبداً.
        try {
            startActivity(
                Intent(Intent.ACTION_DIAL, Uri.parse("tel:"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        } catch (_: RuntimeException) {
            goHome()
            return
        }
        finish()
    }

    private fun hideSystemBars() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.insetsController?.apply {
                hide(WindowInsets.Type.statusBars() or WindowInsets.Type.navigationBars())
                systemBarsBehavior =
                    WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            }
        } else {
            @Suppress("DEPRECATION")
            window.decorView.systemUiVisibility =
                View.SYSTEM_UI_FLAG_FULLSCREEN or
                    View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
                    View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
        }
    }

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density).toInt()

    companion object {
        const val EXTRA_BLOCKED_LABEL = "blocked_label"

        /** تعرف به الخدمة أن الصفحة وجه الشاشة الآن. */
        @Volatile
        var isShowing: Boolean = false
            private set

        // ألوان «الهامش الحي» نفسها في lib/core/theme/app_colors.dart.
        private val PAPER = Color.rgb(0xFF, 0xFD, 0xF4)
        private val PAPER_WARM = Color.rgb(0xFF, 0xF8, 0xE6)
        private val INK = Color.rgb(0x2B, 0x21, 0x18)
        private val MOSQUE = Color.rgb(0x17, 0x57, 0x3A)
        private val MOSQUE_DARK = Color.rgb(0x0E, 0x3D, 0x28)
        private val GOLD = Color.rgb(0xB0, 0x8A, 0x3C)
        private val GOLD_DARK = Color.rgb(0x7A, 0x5A, 0x1E)
        private val CLAY = Color.rgb(0xA3, 0x4A, 0x2A)
    }

    /** نجمة ثمانية ذهبية داخل حلقة، علامة الهامش الحي. */
    private class EightPointStarView(context: Context) : View(context) {
        private val ringPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 3f * resources.displayMetrics.density
            color = GOLD
        }
        private val starPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            color = MOSQUE
        }
        private val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            color = GOLD
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val cx = width / 2f
            val cy = height / 2f
            val outer = minOf(width, height) / 2f - ringPaint.strokeWidth
            canvas.drawCircle(cx, cy, outer, ringPaint)
            val starOuter = outer * 0.78f
            val starInner = outer * 0.42f
            val path = Path()
            for (i in 0 until 16) {
                val radius = if (i % 2 == 0) starOuter else starInner
                val angle = Math.PI / 8 * i - Math.PI / 2
                val x = cx + (radius * Math.cos(angle)).toFloat()
                val y = cy + (radius * Math.sin(angle)).toFloat()
                if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
            }
            path.close()
            canvas.drawPath(path, starPaint)
            canvas.drawCircle(cx, cy, outer * 0.16f, dotPaint)
        }
    }
}
