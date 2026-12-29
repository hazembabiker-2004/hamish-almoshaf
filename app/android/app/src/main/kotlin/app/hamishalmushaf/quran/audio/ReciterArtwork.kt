package app.hamishalmushaf.quran.audio

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Typeface

/**
 * صورة الشيخ للمشغل الخلفي وشاشة القفل والإشعار والودجت.
 *
 * الصورة الحقيقية من أصول التطبيق المرخصة وحدها: إما أصل صريح
 * يحمله المقطع، أو مطابقة معرّف/اسم معروف من الصور السبع
 * المرخصة. من لا صورة مرخصة له يظهر بالبورتريه التوضيحي
 * العام الذي زوده حازم، وهو رسم عام لا يمثل شيخاً بعينه ولا
 * يقدم على أنه صورة القارئ؛ وحرف الاسم احتياط أخير عند غياب
 * المقطع أو تعذر قراءة الأصل.
 */
internal object ReciterArtwork {
    private const val SIZE = 512

    /** البورتريه التوضيحي العام، يقابل kGenericReciterPortraitAsset في Dart. */
    private const val GENERIC_ASSET =
        "assets/reciters/generic-reciter-portrait.webp"
    private var cachedKey: String? = null
    private var cachedBitmap: Bitmap? = null

    private val knownAssetsById = mapOf(
        "alzain-mohamed-ahmed" to "assets/reciters/alzain-mohamed-ahmed.webp",
        "mishari-rashid-alafasy" to "assets/reciters/mishari-rashid-alafasy.webp",
        "mahmoud-khalil-alhusary" to "assets/reciters/mahmoud-khalil-alhusary.webp",
        "mohamed-siddig-alminshawi" to "assets/reciters/mohamed-siddig-alminshawi.webp",
        "abdul-rahman-alsudais" to "assets/reciters/abdul-rahman-alsudais.webp",
        "saud-alshuraim" to "assets/reciters/saud-alshuraim.webp",
        "maher-almuaiqly" to "assets/reciters/maher-almuaiqly.webp",
    )

    private val knownAssetsByName = mapOf(
        "الزين محمد أحمد" to "assets/reciters/alzain-mohamed-ahmed.webp",
        "مشاري راشد العفاسي" to "assets/reciters/mishari-rashid-alafasy.webp",
        "محمود خليل الحصري" to "assets/reciters/mahmoud-khalil-alhusary.webp",
        "محمد صديق المنشاوي" to "assets/reciters/mohamed-siddig-alminshawi.webp",
        "عبد الرحمن السديس" to "assets/reciters/abdul-rahman-alsudais.webp",
        "سعود الشريم" to "assets/reciters/saud-alshuraim.webp",
        "ماهر المعيقلي" to "assets/reciters/maher-almuaiqly.webp",
    )

    fun assetFor(track: AudioEngine.Track?): String? {
        if (track == null) return null
        val explicit = track.reciterPhotoAsset?.trim().orEmpty()
        if (explicit.matches(Regex("assets/reciters/[A-Za-z0-9._-]+\\.webp"))) {
            return explicit
        }
        track.reciterId?.trim()?.let { knownAssetsById[it]?.let { asset -> return asset } }
        track.reciterName?.trim()?.let { knownAssetsByName[it]?.let { asset -> return asset } }
        // معرّفات المقاطع الحالية تبدأ غالباً بمعرّف القارئ.
        knownAssetsById.entries.firstOrNull { (id, _) ->
            track.id == id || track.id.startsWith("$id-") || track.id.startsWith("$id:")
        }?.value?.let { return it }
        // قارئ فعلي بلا صورة مرخصة: البورتريه التوضيحي العام،
        // كما في دوائر القراء والمشغل داخل التطبيق تماماً.
        return GENERIC_ASSET
    }

    fun bitmap(context: Context, track: AudioEngine.Track?): Bitmap {
        val asset = assetFor(track)
        val key = asset ?: "initial:${track?.reciterName.orEmpty()}"
        cachedBitmap?.takeIf { cachedKey == key && !it.isRecycled }?.let { return it }
        val decoded = asset?.let { loadAsset(context, it) }
        val result = if (decoded != null) {
            circularCrop(decoded)
        } else {
            initialBitmap(track?.reciterName)
        }
        cachedKey = key
        cachedBitmap = result
        return result
    }

    private fun loadAsset(context: Context, asset: String): Bitmap? = try {
        context.assets.open("flutter_assets/$asset").use { input ->
            BitmapFactory.decodeStream(input)
        }
    } catch (_: Exception) {
        null
    }

    private fun circularCrop(source: Bitmap): Bitmap {
        val side = minOf(source.width, source.height)
        val left = (source.width - side) / 2
        // الوجه أعلى الصورة عادة؛ قص علوي لطيف بدل مركز يقطع الجبهة.
        val top = ((source.height - side) * 0.22f).toInt().coerceAtLeast(0)
        val output = Bitmap.createBitmap(SIZE, SIZE, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(output)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        canvas.drawCircle(SIZE / 2f, SIZE / 2f, SIZE / 2f, paint)
        paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
        canvas.drawBitmap(
            source,
            Rect(left, top, left + side, top + side),
            RectF(0f, 0f, SIZE.toFloat(), SIZE.toFloat()),
            paint,
        )
        paint.xfermode = null
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = 10f
        paint.color = Color.rgb(0xB0, 0x8A, 0x3C)
        canvas.drawCircle(SIZE / 2f, SIZE / 2f, SIZE / 2f - 5f, paint)
        return output
    }

    private fun initialBitmap(name: String?): Bitmap {
        val output = Bitmap.createBitmap(SIZE, SIZE, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(output)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        paint.color = Color.rgb(0x17, 0x57, 0x3A)
        canvas.drawCircle(SIZE / 2f, SIZE / 2f, SIZE / 2f, paint)
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = 12f
        paint.color = Color.rgb(0xB0, 0x8A, 0x3C)
        canvas.drawCircle(SIZE / 2f, SIZE / 2f, SIZE / 2f - 8f, paint)
        paint.style = Paint.Style.FILL
        paint.color = Color.rgb(0xFF, 0xFD, 0xF4)
        paint.textAlign = Paint.Align.CENTER
        paint.typeface = Typeface.DEFAULT_BOLD
        paint.textSize = SIZE * 0.42f
        val initial = name?.trim()?.firstOrNull()?.toString() ?: "هـ"
        val metrics = paint.fontMetrics
        val baseline = SIZE / 2f - (metrics.ascent + metrics.descent) / 2f
        canvas.drawText(initial, SIZE / 2f, baseline, paint)
        return output
    }
}
