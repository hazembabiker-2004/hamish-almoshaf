package app.hamishalmushaf.quran.focus

import android.animation.ValueAnimator
import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.res.Configuration
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.SweepGradient
import android.graphics.Typeface
import android.content.res.ColorStateList
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.animation.PathInterpolator
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.view.ViewGroup
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.sin

/**
 * صفحة الحجب التي تظهر فوق التطبيق المحظور عند فتحه بأي
 * طريق، بهوية «الهامش الحي» ولون التطبيق المختار نفسه
 * (فاتحاً وليلياً وبألوانه الأربعة)، وكلمات عربية بسيطة
 * يفهمها كل عمر بلا شرح تقني.
 *
 * إنتروها أصلي خفيف بلا أي مكتبة ولا أصل خارجي: بطاقة
 * القوس تدخل بمنظور ثلاثي الأبعاد تستقيم من ميلانها،
 * وطبلات قفل ثلاث مسننة تدور بمنظور مائل باتجاهات
 * متعاكسة ثم تصطف علاماتها عند القمة وتنزل حلقة القفل
 * وتغلق تماماً كما تغلق الطبلة عند القفل، ونجمة الهامش
 * في القلب. كلها رسم قماشي واحد بمحرك قيمة واحد يعيد
 * رسم موضع القفل وحده، بلا تخصيص ذاكرة أثناء الرسم،
 * فيبقى سلساً على الهواتف الضعيفة، ويقف مكتملاً ثابتاً
 * إن أوقف المستخدم حركات النظام.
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
    private lateinit var verseView: TextView
    private var ringView: ProgressRingView? = null
    private var verseIndex = 0
    private var verseShownAtMillis = 0L
    private var drumLock: DrumLockView? = null
    private var receiverRegistered = false

    /** لوحة لون التطبيق المختار، تقرأ مرة عند إنشاء الصفحة. */
    private val palette: ShieldPalette by lazy { ShieldPalette.read(this) }

    private val endedReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            finish()
        }
    }

    private val ticker = object : Runnable {
        override fun run() {
            if (refresh()) {
                handler.postDelayed(this, 250L)
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.decorView.layoutDirection = View.LAYOUT_DIRECTION_RTL
        // شريطا النظام ظاهران دائماً: الساعة والإشعارات وستارة
        // النظام بيد المستخدم، فلا تبدو الشاشة إيقافاً للجهاز.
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
        // عودة الحجب فوق محظور آخر: الطبلات تغلق من جديد.
        drumLock?.startIntro()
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
        drumLock?.stopIntro()
        super.onPause()
    }

    override fun onDestroy() {
        isShowing = false
        handler.removeCallbacks(ticker)
        drumLock?.stopIntro()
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
        remainingView.text = "\u2066" + arabicDigits(
            if (hours > 0) {
                "%d:%02d:%02d".format(hours, minutes, seconds)
            } else {
                "%02d:%02d".format(minutes, seconds)
            },
        ) + "\u2069"
        remainingView.contentDescription =
            "بقي على انتهاء وقت التركيز $minutes دقيقة و$seconds ثانية"
        val totalMillis = session.durationMinutes * 60_000L
        if (totalMillis > 0L) {
            ringView?.setFraction(
                (session.remainingMillis(this).toFloat() / totalMillis)
                    .coerceIn(0f, 1f),
            )
        }
        rotateVerseIfDue()
        return true
    }

    /** أرقام عربية مشرقية كما في بقية واجهة التطبيق. */
    private fun arabicDigits(value: String): String {
        val digits = "٠١٢٣٤٥٦٧٨٩"
        return buildString(value.length) {
            for (char in value) {
                append(if (char in '0'..'9') digits[char - '0'] else char)
            }
        }
    }

    /** آية أو ذكر يتبدل بهدوء كل اثنتي عشرة ثانية. */
    private fun rotateVerseIfDue() {
        if (!::verseView.isInitialized) return
        val now = System.currentTimeMillis()
        if (verseShownAtMillis == 0L) {
            verseShownAtMillis = now
            return
        }
        if (now - verseShownAtMillis < 12_000L) return
        verseShownAtMillis = now
        verseIndex = (verseIndex + 1) % VERSES.size
        val next = VERSES[verseIndex]
        if (!animationsEnabled()) {
            verseView.text = next
            return
        }
        verseView.animate().alpha(0f).translationY(dp(8).toFloat())
            .setDuration(420L)
            .withEndAction {
                verseView.text = next
                verseView.translationY = -dp(8).toFloat()
                verseView.animate().alpha(1f).translationY(0f)
                    .setDuration(520L).start()
            }.start()
    }

    private fun blockedLabels(): List<String> {
        val labels = intent.getStringArrayListExtra(EXTRA_BLOCKED_LABELS)
            ?.filter { it.isNotBlank() }
            ?.sortedBy { it.lowercase() }
        if (!labels.isNullOrEmpty()) return labels
        val single = intent.getStringExtra(EXTRA_BLOCKED_LABEL)
            ?.takeIf { it.isNotBlank() }
        return if (single != null) listOf(single) else emptyList()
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
        val colors = palette

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            background = archBackground(colors)
            setPadding(dp(28), dp(34), dp(28), dp(30))
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            )
            // طبقة عتاد واحدة للبطاقة أثناء دخولها ثلاثي
            // الأبعاد فتتركب على المعالج الرسومي بلا إعادة رسم.
            setLayerType(View.LAYER_TYPE_HARDWARE, null)
        }
        val lock = DrumLockView(this, colors).apply {
            layoutParams = LinearLayout.LayoutParams(dp(132), dp(132))
            contentDescription = "قفل التركيز أغلق فوق التطبيق المحجوب"
        }
        drumLock = lock
        card.addView(lock)
        card.addView(spacer(4))
        card.addView(text("وقت التركيز", 34f, colors.heading, amiri))
        card.addView(text("ارجع إلى وردك وحفظك", 18f, colors.goldText, plexBold))
        waitingView = text(waitingText(), 17f, colors.ink, plex)
        card.addView(waitingView)
        card.addView(spacer(14))
        // حلقة تقدم واضحة حول العد، والعد معزول LTR فلا
        // تنعكس أرقامه داخل الصفحة العربية أبداً.
        val ring = ProgressRingView(this, colors).apply {
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
            )
        }
        ringView = ring
        remainingView = text("٠٠:٠٠", 52f, colors.primary, plexBold).apply {
            layoutDirection = View.LAYOUT_DIRECTION_LTR
            textDirection = View.TEXT_DIRECTION_LTR
            setPadding(0, 0, 0, 0)
        }
        val ringCenter = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
            )
            addView(text("بقي من الوقت", 15f, colors.ink, plex))
            addView(remainingView)
        }
        card.addView(FrameLayout(this).apply {
            layoutParams = LinearLayout.LayoutParams(dp(236), dp(236))
            addView(ring)
            addView(ringCenter)
        })
        card.addView(spacer(14))
        verseView = text(VERSES[verseIndex], 19f, colors.heading, amiri).apply {
            setLineSpacing(0f, 1.5f)
        }
        card.addView(verseView)
        val labels = blockedLabels()
        if (labels.isNotEmpty()) {
            card.addView(spacer(16))
            card.addView(
                text("التطبيقات المحجوبة الآن فقط", 16f, colors.goldText, plexBold),
            )
            for (label in labels) {
                card.addView(text("•  $label", 16f, colors.ink, plex))
            }
            card.addView(
                text(
                    "بقية هاتفك يعمل طبيعياً كما هو",
                    15f, colors.goldText, plexBold,
                ),
            )
        }
        card.addView(spacer(18))
        card.addView(
            text(
                "الخطوة التالية: أكمل وردك، وعند انتهاء الوقت " +
                    "تفتح تطبيقاتك وحدها",
                15f, colors.ink, plex,
            ).apply { setLineSpacing(0f, 1.6f) },
        )
        card.addView(spacer(18))
        card.addView(
            button(
                "أرجع إلى هامش المصحف",
                colors.primaryButton,
                colors.onPrimaryButton,
                plexBold,
            ) { openOwnApp() },
        )
        card.addView(spacer(12))
        card.addView(
            button(
                "الشاشة الرئيسية",
                colors.card,
                colors.heading,
                plexBold,
                outlined = true,
            ) { goHome() },
        )
        card.addView(spacer(12))
        // زر الطوارئ كامل العرض بلونه وحده، لا يقص ولا يشبه غيره.
        card.addView(
            button(
                "مكالمة طوارئ",
                colors.clay,
                colors.card,
                plexBold,
                minHeightDp = 66,
            ) { dialEmergency() },
        )
        card.addView(spacer(18))
        card.addView(
            text(
                "لا إيقاف مبكراً حتى ينتهي الوقت. المكالمات والطوارئ " +
                    "والمنبهات ومواقيت الصلاة تعمل كالعادة",
                14f, colors.goldText, plexBold,
            ).apply { setLineSpacing(0f, 1.6f) },
        )

        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(20), dp(28), dp(20), dp(28))
            addView(card)
        }
        val scroll = ScrollView(this).apply {
            setBackgroundColor(colors.scaffold)
            isFillViewport = true
            addView(
                column,
                FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                ),
            )
        }
        enterWithIntro(card)
        lock.startIntro()
        return scroll
    }

    /**
     * دخول البطاقة بمنظور ثلاثي الأبعاد: تستقيم من ميلان
     * علوي وتصعد وتكبر قليلاً بمنحنى يهدأ تماماً عند
     * الاستقرار، وأبناؤها يظهرون متدرجين خلفها. إن أوقف
     * المستخدم حركات النظام ظهرت ثابتة مكتملة فوراً.
     */
    private fun enterWithIntro(card: LinearLayout) {
        if (!animationsEnabled()) {
            return
        }
        val ease = PathInterpolator(0.16f, 1f, 0.3f, 1f)
        card.cameraDistance = 18_000f * resources.displayMetrics.density
        card.alpha = 0f
        card.rotationX = 17f
        card.translationY = dp(64).toFloat()
        card.scaleX = 0.94f
        card.scaleY = 0.94f
        card.animate()
            .alpha(1f)
            .rotationX(0f)
            .translationY(0f)
            .scaleX(1f)
            .scaleY(1f)
            .setDuration(950L)
            .setInterpolator(ease)
            .start()
        for (index in 0 until card.childCount) {
            val child = card.getChildAt(index)
            child.alpha = 0f
            child.translationY = dp(22).toFloat()
            child.animate()
                .alpha(1f)
                .translationY(0f)
                .setStartDelay(110L + index * 52L)
                .setDuration(640L)
                .setInterpolator(ease)
                .start()
        }
    }

    private fun animationsEnabled(): Boolean =
        try {
            Settings.Global.getFloat(
                contentResolver,
                Settings.Global.ANIMATOR_DURATION_SCALE,
                1f,
            ) > 0f
        } catch (_: RuntimeException) {
            true
        }

    /** قوس بلون التطبيق بحافة ذهبية، كقوس محراب بسيط. */
    private fun archBackground(colors: ShieldPalette): GradientDrawable =
        GradientDrawable(
            GradientDrawable.Orientation.TOP_BOTTOM,
            intArrayOf(colors.card, colors.scaffold),
        ).apply {
            shape = GradientDrawable.RECTANGLE
            setStroke(dp(2), colors.gold)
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
        minHeightDp: Int = 60,
        onClick: () -> Unit,
    ): Button = Button(this).apply {
        text = label
        textSize = 18f
        maxLines = 1
        setTextColor(foreground)
        this.typeface = typeface
        minHeight = dp(minHeightDp)
        setPadding(dp(16), dp(14), dp(16), dp(14))
        stateListAnimator = null
        val shape = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            setColor(background)
            cornerRadius = dp(16).toFloat()
            if (outlined) {
                setStroke(dp(2), palette.gold)
            }
        }
        this.background = RippleDrawable(
            ColorStateList.valueOf(palette.gold), shape, null,
        )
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

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density).toInt()

    companion object {
        const val EXTRA_BLOCKED_LABEL = "blocked_label"
        const val EXTRA_BLOCKED_LABELS = "blocked_labels"

        private val VERSES = listOf(
            "﴿أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ﴾",
            "﴿فَاذْكُرُونِي أَذْكُرْكُمْ وَاشْكُرُوا لِي﴾",
            "﴿وَقُل رَّبِّ زِدْنِي عِلْمًا﴾",
            "سبحان الله وبحمده، سبحان الله العظيم",
            "﴿إِنَّ مَعَ الْعُسْرِ يُسْرًا﴾",
        )

        /** تعرف به الخدمة أن الصفحة وجه الشاشة الآن. */
        @Volatile
        var isShowing: Boolean = false
            private set
    }

    /**
     * حلقة تقدم العد: قوس ذهبي على مسار هادئ ينقص مع الوقت،
     * يتحرك بسلاسة بين كل تحديث وآخر فلا يقفز مع الثانية.
     */
    private class ProgressRingView(
        context: Context,
        private val colors: ShieldPalette,
    ) : View(context) {
        private var fraction = 1f
        private var animator: ValueAnimator? = null
        private val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            color = colors.mist
        }
        private val arcPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            color = colors.gold
        }
        private val rect = RectF()

        fun setFraction(target: Float) {
            if (kotlin.math.abs(target - fraction) < 0.0005f) return
            animator?.cancel()
            val from = fraction
            animator = ValueAnimator.ofFloat(from, target).apply {
                duration = 260L
                interpolator = android.view.animation.LinearInterpolator()
                addUpdateListener {
                    fraction = it.animatedValue as Float
                    invalidate()
                }
                start()
            }
        }

        override fun onDetachedFromWindow() {
            animator?.cancel()
            super.onDetachedFromWindow()
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val stroke = min(width, height) * 0.045f
            trackPaint.strokeWidth = stroke
            arcPaint.strokeWidth = stroke
            val inset = stroke / 2f + 2f
            rect.set(inset, inset, width - inset, height - inset)
            canvas.drawArc(rect, 0f, 360f, false, trackPaint)
            canvas.drawArc(rect, -90f, 360f * fraction, false, arcPaint)
        }
    }

    /**
     * طبلات القفل الثلاث بمنظور ثلاثي الأبعاد خفيف: حلقات
     * مسننة مائلة تدور متعاكسة بسرعات مختلفة ثم تصطف
     * علاماتها الذهبية عند القمة، وحلقة القفل تنزل وتغلق
     * في الثلث الأخير، ونجمة الهامش تكبر في القلب، ولمعة
     * ذهبية تعبر عند تمام الإغلاق. محرك قيمة واحد يعيد
     * رسم هذا الموضع وحده، وكل أدوات الرسم مهيأة سلفاً
     * فلا تخصيص أثناء الرسم ولا مكتبة ولا أصل خارجي.
     */
    private class DrumLockView(
        context: Context,
        private val colors: ShieldPalette,
    ) : View(context) {

        private var progress = 0f
        private var animator: ValueAnimator? = null

        private val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
        }
        private val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
        }
        private val toothPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
        }
        private val shacklePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            color = colors.goldText
        }
        private val shadowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            color = colors.heading
        }
        private val rect = RectF()
        private val starPath = Path()

        init {
            setLayerType(LAYER_TYPE_HARDWARE, null)
        }

        fun startIntro() {
            stopIntro()
            val scale = try {
                Settings.Global.getFloat(
                    context.contentResolver,
                    Settings.Global.ANIMATOR_DURATION_SCALE,
                    1f,
                )
            } catch (_: RuntimeException) {
                1f
            }
            if (scale <= 0f) {
                progress = 1f
                invalidate()
                return
            }
            progress = 0f
            animator = ValueAnimator.ofFloat(0f, 1f).apply {
                duration = 1_500L
                // منحنى يهدأ تماماً عند الاستقرار: الطبلات
                // تسرع أولاً ثم تزحف إلى اصطفافها بلا ارتداد.
                interpolator = PathInterpolator(0.16f, 1f, 0.3f, 1f)
                addUpdateListener { value ->
                    progress = value.animatedValue as Float
                    invalidate()
                }
                start()
            }
        }

        fun stopIntro() {
            animator?.cancel()
            animator = null
        }

        override fun onDetachedFromWindow() {
            stopIntro()
            super.onDetachedFromWindow()
        }

        private fun segment(start: Float, end: Float): Float =
            ((progress - start) / (end - start)).coerceIn(0f, 1f)

        /** تهدئة مكعبة لاصطفاف كل طبلة على حدة. */
        private fun easeOut(value: Float): Float {
            val rest = 1f - value
            return 1f - rest * rest * rest
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val cx = width / 2f
            val cy = height * 0.56f
            val unit = min(width, height) / 200f

            // ظل الأرضية يقترب ويشتد مع استقرار القفل.
            shadowPaint.alpha = ((0.16f + 0.14f * progress) * 255).toInt()
            rect.set(
                cx - 62f * unit * (0.8f + 0.2f * progress),
                height * 0.94f - 8f * unit,
                cx + 62f * unit * (0.8f + 0.2f * progress),
                height * 0.94f + 8f * unit,
            )
            canvas.drawOval(rect, shadowPaint)

            // حلقة القفل العليا تنزل وتغلق في الثلث الأخير.
            val close = easeOut(segment(0.55f, 1f))
            val lift = (1f - close) * 28f * unit
            shacklePaint.strokeWidth = 11f * unit
            rect.set(
                cx - 46f * unit,
                cy - 86f * unit - lift,
                cx + 46f * unit,
                cy + 18f * unit - lift,
            )
            canvas.drawArc(rect, 180f, 180f, false, shacklePaint)
            for (side in floatArrayOf(-1f, 1f)) {
                canvas.drawLine(
                    cx + side * 46f * unit,
                    cy - 34f * unit - lift,
                    cx + side * 46f * unit,
                    cy - 4f * unit - lift * 0.3f,
                    shacklePaint,
                )
            }

            // الطبلات الثلاث: منظور مائل يجعلها إهليجية
            // كأسطوانات ترى من أعلى قليلاً، وتدور متعاكسة.
            val radii = floatArrayOf(74f, 57f, 40f)
            val turns = floatArrayOf(1.6f, -2.3f, 3.1f)
            for (ring in 0..2) {
                val settle = easeOut(segment(ring * 0.12f, 0.82f))
                val angle = (1f - settle) * turns[ring] * PI.toFloat()
                val radius = radii[ring] * unit
                canvas.save()
                canvas.translate(cx, cy)
                canvas.scale(1f, 0.9f)
                fillPaint.color = if (ring == 1) colors.mist else colors.card
                canvas.drawCircle(0f, 0f, radius, fillPaint)
                strokePaint.color = if (ring == 1) colors.gold else colors.primary
                strokePaint.strokeWidth = (if (ring == 0) 7f else 5.5f) * unit
                canvas.drawCircle(0f, 0f, radius, strokePaint)
                toothPaint.color = if (ring == 1) colors.goldText else colors.heading
                toothPaint.strokeWidth = 4.5f * unit
                for (tooth in 0 until 12) {
                    val a = angle + tooth * (PI / 6).toFloat()
                    canvas.drawLine(
                        (radius - 9f * unit) * cos(a),
                        (radius - 9f * unit) * sin(a),
                        radius * cos(a),
                        radius * sin(a),
                        toothPaint,
                    )
                }
                // علامة الاصطفاف الذهبية تستقر عند القمة.
                val markAngle = angle - (PI / 2).toFloat()
                val markX = radius * cos(markAngle)
                val markY = radius * sin(markAngle)
                fillPaint.color = colors.gold
                canvas.drawCircle(markX, markY, 6.5f * unit, fillPaint)
                strokePaint.color = colors.card
                strokePaint.strokeWidth = 2f * unit
                canvas.drawCircle(markX, markY, 6.5f * unit, strokePaint)
                canvas.restore()
            }

            // لمعة ذهبية تعبر الحلقة الخارجية عند تمام الإغلاق.
            val shine = segment(0.82f, 1f)
            if (shine > 0f && shine < 1f) {
                canvas.save()
                canvas.translate(cx, cy)
                canvas.scale(1f, 0.9f)
                rect.set(-74f * unit, -74f * unit, 74f * unit, 74f * unit)
                strokePaint.shader = SweepGradient(
                    0f,
                    0f,
                    intArrayOf(
                        Color.TRANSPARENT,
                        colors.gold,
                        Color.TRANSPARENT,
                    ),
                    floatArrayOf(0f, 0.5f, 1f),
                )
                strokePaint.alpha = (sin(shine * PI).toFloat() * 200).toInt()
                strokePaint.strokeWidth = 9f * unit
                canvas.rotate(-90f + shine * 360f)
                canvas.drawArc(rect, -38f, 76f, false, strokePaint)
                strokePaint.shader = null
                strokePaint.alpha = 255
                canvas.restore()
            }

            // نجمة الهامش الثمانية في القلب تكبر وتستقيم.
            val starScale = 0.55f + 0.45f * close
            canvas.save()
            canvas.translate(cx, cy)
            canvas.rotate((1f - close) * 28f)
            canvas.scale(starScale, starScale * 0.9f)
            starPath.reset()
            for (i in 0 until 16) {
                val radius = (if (i % 2 == 0) 25f else 13f) * unit
                val a = i * (PI / 8).toFloat() - (PI / 2).toFloat()
                val x = radius * cos(a)
                val y = radius * sin(a)
                if (i == 0) starPath.moveTo(x, y) else starPath.lineTo(x, y)
            }
            starPath.close()
            fillPaint.color = colors.primary
            canvas.drawPath(starPath, fillPaint)
            fillPaint.color = colors.gold
            canvas.drawCircle(0f, 0f, 6f * unit, fillPaint)
            canvas.restore()
        }
    }

    /**
     * لوحة شاشة الحجب من لون التطبيق المختار ومظهره
     * المحفوظين في تفضيلات التطبيق نفسها، بقيم لوحات
     * الواجهة نفسها؛ أي غياب أو قيمة غريبة يعود إلى
     * «ورق المصحف» حسب نظام الهاتف فلا تنكسر الشاشة.
     */
    private data class ShieldPalette(
        val scaffold: Int,
        val card: Int,
        val ink: Int,
        val heading: Int,
        val primary: Int,
        val primaryButton: Int,
        val onPrimaryButton: Int,
        val gold: Int,
        val goldText: Int,
        val clay: Int,
        val mist: Int,
    ) {
        companion object {
            fun read(context: Context): ShieldPalette {
                var choice = "paper"
                var mode = "system"
                try {
                    val prefs = context.getSharedPreferences(
                        "FlutterSharedPreferences",
                        Context.MODE_PRIVATE,
                    )
                    choice = prefs.getString(
                        "flutter.hamish.appearance.color.v1",
                        choice,
                    ) ?: choice
                    mode = prefs.getString(
                        "flutter.hamish.appearance.mode.v1",
                        mode,
                    ) ?: mode
                } catch (_: RuntimeException) {
                    // الافتراضي الآمن أسفل.
                }
                val night = when (mode) {
                    "dark" -> true
                    "light" -> false
                    else -> (context.resources.configuration.uiMode and
                        Configuration.UI_MODE_NIGHT_MASK) ==
                        Configuration.UI_MODE_NIGHT_YES
                }
                return of(choice, night)
            }

            private fun rgb(hex: Int): Int = Color.rgb(
                (hex shr 16) and 0xFF,
                (hex shr 8) and 0xFF,
                hex and 0xFF,
            )

            private fun of(choice: String, night: Boolean): ShieldPalette =
                when (choice to night) {
                    "mist" to false -> ShieldPalette(
                        rgb(0xE5DBBF), rgb(0xFFF8E6), rgb(0x2B2118),
                        rgb(0x0E3D28), rgb(0x17573A), rgb(0x0E3D28),
                        rgb(0xFFFDF4), rgb(0xA18650), rgb(0x7A5A1E),
                        rgb(0x8A4E36), rgb(0xD8C89F),
                    )
                    "mist" to true -> ShieldPalette(
                        rgb(0x211806), rgb(0x2E210C), rgb(0xF5ECD7),
                        rgb(0xDCC9A6), rgb(0xDAC59C), rgb(0x7A5A1E),
                        rgb(0xFFFDF4), rgb(0xB59E6B), rgb(0xDCC9A6),
                        rgb(0xD9AD98), rgb(0x453312),
                    )
                    "mosque" to false -> ShieldPalette(
                        rgb(0xE6EFE3), rgb(0xFFFDF4), rgb(0x10261B),
                        rgb(0x0E3D28), rgb(0x17573A), rgb(0x0E3D28),
                        rgb(0xFFFDF4), rgb(0xA18650), rgb(0x7A5A1E),
                        rgb(0x93543D), rgb(0xD2E0D4),
                    )
                    "mosque" to true -> ShieldPalette(
                        rgb(0x0E3D28), rgb(0x17573A), rgb(0xFFFDF4),
                        rgb(0xE5DBBF), rgb(0xE5DBBF), rgb(0xE5DBBF),
                        rgb(0x0E3D28), rgb(0xA18650), rgb(0xE5DBBF),
                        rgb(0xE6C4AB), rgb(0x1E5C3D),
                    )
                    "ink" to false -> ShieldPalette(
                        rgb(0xF3EAD9), rgb(0xFFFDF4), rgb(0x2B2118),
                        rgb(0x2B2118), rgb(0x3A2C1E), rgb(0x2B2118),
                        rgb(0xFFFDF4), rgb(0xA18650), rgb(0x7A5A1E),
                        rgb(0x93543D), rgb(0xEADFC6),
                    )
                    "ink" to true -> ShieldPalette(
                        rgb(0x2B2118), rgb(0x3A2C1E), rgb(0xFFFDF4),
                        rgb(0xE5DBBF), rgb(0xDCC9A6), rgb(0xA18650),
                        rgb(0x2B2118), rgb(0xA18650), rgb(0xE5DBBF),
                        rgb(0xD9AD98), rgb(0x4A3826),
                    )
                    "paper" to true -> ShieldPalette(
                        rgb(0x081711), rgb(0x122B1E), rgb(0xF5ECD7),
                        rgb(0xDCC9A6), rgb(0xA7CAB7), rgb(0x1E5C3D),
                        rgb(0xFFFDF4), rgb(0xB59E6B), rgb(0xDCC9A6),
                        rgb(0xD9AD98), rgb(0x2A4A36),
                    )
                    else -> ShieldPalette(
                        rgb(0xFFF8E6), rgb(0xFFFDF4), rgb(0x2B2118),
                        rgb(0x0E3D28), rgb(0x17573A), rgb(0x17573A),
                        rgb(0xFFFDF4), rgb(0xA18650), rgb(0x7A5A1E),
                        rgb(0x93543D), rgb(0xE5DBBF),
                    )
                }
        }
    }
}
