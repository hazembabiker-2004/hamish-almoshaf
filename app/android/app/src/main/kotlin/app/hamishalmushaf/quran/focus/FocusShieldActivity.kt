package app.hamishalmushaf.quran.focus

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Color
import android.graphics.Typeface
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
import android.widget.LinearLayout
import android.widget.TextView

/**
 * شاشة التركيز الكاملة التي تظهر فوق التطبيق المحظور عند فتحه.
 *
 * تعرض المتبقي واسم التطبيق المحظور وطريق العودة إلى «هامش
 * المصحف» أو الشاشة الرئيسية أو مكالمة طوارئ. لا زر إنهاء
 * هنا احتكاكاً مقصوداً، ولا وعد بقفل مطلق: الإعدادات وإيقاف
 * التطبيق قسراً وإلغاء التثبيت بيد المستخدم دائماً من النظام.
 * تنسحب فوراً عند انتهاء الوقت أو بدء مكالمة.
 */
internal class FocusShieldActivity : Activity() {

    private val handler = Handler(Looper.getMainLooper())
    private lateinit var remainingView: TextView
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
        isShowing = true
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

    override fun onResume() {
        super.onResume()
        isShowing = true
        handler.removeCallbacks(ticker)
        handler.post(ticker)
    }

    override fun onPause() {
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
        // الرجوع يذهب إلى الشاشة الرئيسية لا إلى التطبيق المحظور.
        goHome()
    }

    /** يعيد true ما دامت الجلسة سارية والشاشة يجب أن تبقى. */
    private fun refresh(): Boolean {
        val session = FocusStore.load(this)
        val now = System.currentTimeMillis()
        if (session == null || !session.isActiveAt(now)) {
            if (session != null) {
                FocusSessionManager.onTimeExpired(this)
            }
            finish()
            return false
        }
        if (FocusGuard.isCallInProgress(this)) {
            // مكالمة واردة أو جارية: تنسحب الشاشة فوراً.
            finish()
            return false
        }
        val remainingSeconds = (session.remainingMillis(now) + 999L) / 1_000L
        val minutes = remainingSeconds / 60L
        val seconds = remainingSeconds % 60L
        remainingView.text = "%02d:%02d".format(minutes, seconds)
        remainingView.contentDescription =
            "المتبقي على انتهاء التركيز $minutes دقيقة و$seconds ثانية"
        return true
    }

    private fun buildContent(): View {
        val blockedLabel = intent.getStringExtra(EXTRA_BLOCKED_LABEL)
            ?.takeIf { it.isNotBlank() } ?: "هذا التطبيق"
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(PAPER)
            setPadding(dp(28), dp(36), dp(28), dp(36))
        }
        root.addView(text("✦", 34f, GOLD_DARK, bold = true))
        root.addView(text("وضع التركيز الصارم", 30f, MOSQUE_DARK, bold = true))
        root.addView(
            text(
                "«$blockedLabel» محظور حتى ينتهي وقت وردك وحفظك",
                17f, INK, bold = false,
            ),
        )
        remainingView = text("00:00", 56f, MOSQUE, bold = true)
        root.addView(remainingView)
        root.addView(
            text(
                "المكالمات والطوارئ والمنبهات ومواقيت الصلاة لا تحظر أبداً",
                14f, GOLD_DARK, bold = true,
            ),
        )
        root.addView(spacer(24))
        root.addView(button("العودة إلى هامش المصحف", MOSQUE, PAPER) {
            openOwnApp()
        })
        root.addView(spacer(12))
        root.addView(button("الشاشة الرئيسية", PAPER_WARM, INK) { goHome() })
        root.addView(spacer(12))
        root.addView(button("مكالمة طوارئ", PAPER_WARM, CLAY) { dialEmergency() })
        root.addView(spacer(20))
        root.addView(
            text(
                "هذا احتكاك يحمي وقتك لا قفل مطلق؛ جهازك وإعداداته بيدك دائماً",
                13f, GOLD_DARK, bold = false,
            ),
        )
        return root
    }

    private fun text(
        value: String,
        sizeSp: Float,
        color: Int,
        bold: Boolean,
    ): TextView = TextView(this).apply {
        text = value
        textSize = sizeSp
        setTextColor(color)
        gravity = Gravity.CENTER
        typeface = if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
        setPadding(0, dp(6), 0, dp(6))
    }

    private fun button(
        label: String,
        background: Int,
        foreground: Int,
        onClick: () -> Unit,
    ): Button = Button(this).apply {
        text = label
        textSize = 17f
        setTextColor(foreground)
        setBackgroundColor(background)
        typeface = Typeface.DEFAULT_BOLD
        minHeight = dp(56)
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
        // ACTION_DIAL يفتح لوحة الاتصال بلا إذن مكالمات،
        // والمستخدم يطلب بنفسه؛ الطوارئ لا تحظر ولا تؤخر.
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

        /** تعرف به الخدمة أن الشاشة ظاهرة فلا تطلقها ثانية. */
        @Volatile
        var isShowing: Boolean = false
            private set

        // ألوان «الهامش الحي» نفسها في lib/core/theme/app_colors.dart.
        private val PAPER = Color.rgb(0xFF, 0xFD, 0xF4)
        private val PAPER_WARM = Color.rgb(0xFF, 0xF8, 0xE6)
        private val INK = Color.rgb(0x2B, 0x21, 0x18)
        private val MOSQUE = Color.rgb(0x17, 0x57, 0x3A)
        private val MOSQUE_DARK = Color.rgb(0x0E, 0x3D, 0x28)
        private val GOLD_DARK = Color.rgb(0x7A, 0x5A, 0x1E)
        private val CLAY = Color.rgb(0xA3, 0x4A, 0x2A)
    }
}
