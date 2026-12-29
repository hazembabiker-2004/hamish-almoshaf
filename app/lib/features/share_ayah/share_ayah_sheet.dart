/// لوح «مشاركة الآية صورة» من أسفل الشاشة: معاينة حية لبطاقة
/// الآية، واختيار مقاسها وخلفيتها بأزرار مكتوبة لا تقل عن 56،
/// ثم حفظها في ذاكرة الهاتف العامة أو مشاركتها مشاركة أصلية.
///
/// الالتقاط من RepaintBoundary حول البطاقة بمقاس تصميمها الثابت
/// ونسبة بكسل 2، فالصورة النهائية 1080 بكسل عرضاً دائماً مهما
/// صغرت المعاينة على الشاشة. إن لم تتسع الآية كاملة للمقاس
/// المختار بخط مقروء ظهر تحذير مكتوب وتعطل الحفظ والمشاركة،
/// فلا تخرج صورة ناقصة من كلام الله.
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/share_ayah/ayah_image_card.dart';
import 'package:hamish_almushaf/features/share_ayah/share_ayah_platform.dart';

/// يفتح لوح مشاركة الآية صورة من أسفل الشاشة.
///
/// هذا هو مدخل الربط الوحيد الذي يحتاجه زر المشاركة في المصحف:
/// يمرر السورة والآية المختارتين كما هما من بيانات المصحف،
/// و[platform] اختياري لحقن تنفيذ بديل في الاختبار.
Future<void> showShareAyahSheet(
  BuildContext context, {
  required Surah surah,
  required Ayah ayah,
  ShareAyahPlatform? platform,
}) {
  return showHamishSheet<void>(
    context: context,
    backgroundColor: AppColors.paper,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (BuildContext sheetContext) => ShareAyahSheet(
      surah: surah,
      ayah: ayah,
      platform: platform,
    ),
  );
}

/// يلتقط بطاقة الآية داخل RepaintBoundary المفتاح [boundaryKey]
/// إلى بايتات PNG بعرض 1080 بكسل.
///
/// ينتظر اكتمال رسم البطاقة قبل الالتقاط، ويرمي
/// [ShareAyahException] برمز capture_failed إن تعذر الالتقاط،
/// فلا تسلم بايتات فارغة أو ناقصة للحفظ أو المشاركة.
Future<Uint8List> captureShareAyahPng(GlobalKey boundaryKey) async {
  final BuildContext? boundaryContext = boundaryKey.currentContext;
  final RenderObject? renderObject = boundaryContext?.findRenderObject();
  if (renderObject is! RenderRepaintBoundary) {
    throw const ShareAyahException(
      'تعذّر تجهيز الصورة، حاول مرة أخرى.',
      code: 'capture_failed',
    );
  }
  // إن كانت البطاقة لم ترسم بعد (أول إطار بعد تغيير المقاس أو
  // الخلفية) انتظر إطاراً وكرر بحد معلوم، فلا تلتقط صورة فارغة.
  int attempts = 0;
  while (renderObject.debugNeedsPaint && attempts < 10) {
    await WidgetsBinding.instance.endOfFrame;
    attempts++;
  }
  if (renderObject.debugNeedsPaint) {
    throw const ShareAyahException(
      'تعذّر تجهيز الصورة، حاول مرة أخرى.',
      code: 'capture_failed',
    );
  }
  final ui.Image image = await renderObject.toImage(
    pixelRatio: AyahImageFormat.capturePixelRatio,
  );
  try {
    final ByteData? bytes = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (bytes == null || bytes.lengthInBytes == 0) {
      throw const ShareAyahException(
        'تعذّر تجهيز الصورة، حاول مرة أخرى.',
        code: 'capture_failed',
      );
    }
    return bytes.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

/// لوح مشاركة الآية صورة بمحتواه كاملاً.
class ShareAyahSheet extends StatefulWidget {
  const ShareAyahSheet({
    required this.surah,
    required this.ayah,
    this.platform,
    super.key,
  });

  /// السورة التي منها الآية.
  final Surah surah;

  /// الآية المختارة بنصها العثماني الحرفي.
  final Ayah ayah;

  /// منصة الحفظ والمشاركة؛ بلا تمرير تستعمل قناة MethodChannel.
  final ShareAyahPlatform? platform;

  @override
  State<ShareAyahSheet> createState() => _ShareAyahSheetState();
}

class _ShareAyahSheetState extends State<ShareAyahSheet> {
  final GlobalKey _boundaryKey = GlobalKey();
  AyahImageFormat _format = AyahImageFormat.square;
  AyahCardPalette _palette = AyahCardPalette.paper;
  bool _busy = false;
  String? _message;
  bool _messageIsError = false;

  ShareAyahPlatform get _platform =>
      widget.platform ?? MethodChannelShareAyahPlatform();

  AyahCardFit get _fit => AyahCardLayout.fit(widget.ayah.textUthmani, _format);

  String get _fileName {
    return 'hamish-ayah-${widget.surah.id}-${widget.ayah.ayahNo}'
        '-${_format.id}-${_palette.id}.png';
  }

  String get _shareText {
    return '${widget.ayah.textUthmani}\n'
        'سورة ${widget.surah.nameAr}، الآية ${widget.ayah.ayahNo}. '
        'نص القرآن الكريم: مشروع Tanzil، https://tanzil.net';
  }

  Future<void> _save() async {
    await _run(() async {
      final Uint8List pngBytes = await captureShareAyahPng(_boundaryKey);
      final ShareAyahSaveResult result = await _platform.saveImage(
        fileName: _fileName,
        pngBytes: pngBytes,
      );
      final String place =
          result.displayPath.isEmpty ? 'ذاكرة الهاتف' : result.displayPath;
      return 'حفظت الصورة في $place، تجدها في معرض الصور.';
    });
  }

  Future<void> _share() async {
    await _run(() async {
      final Uint8List pngBytes = await captureShareAyahPng(_boundaryKey);
      final bool opened = await _platform.shareImage(
        fileName: _fileName,
        pngBytes: pngBytes,
        chooserTitle: 'مشاركة الآية صورة',
        text: _shareText,
      );
      if (!opened) {
        throw const ShareAyahException(
          'تعذّرت مشاركة الصورة، حاول مرة أخرى.',
          code: 'share_failed',
        );
      }
      return 'فتحت مشاركة الصورة، اختر التطبيق الذي تريد الإرسال إليه.';
    });
  }

  Future<void> _run(Future<String> Function() action) async {
    if (_busy || !_fit.fits) {
      return;
    }
    setState(() {
      _busy = true;
      _message = 'جارٍ تجهيز الصورة…';
      _messageIsError = false;
    });
    try {
      final String message = await action();
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _message = message;
        _messageIsError = false;
      });
    } on ShareAyahException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _message = error.message;
        _messageIsError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AyahCardFit fit = _fit;
    final double maxSheetHeight = MediaQuery.sizeOf(context).height * 0.92;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxSheetHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 48,
                      height: 5,
                      decoration: BoxDecoration(
                        color: AppColors.mist,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'مشاركة الآية صورة',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppFonts.plexArabic,
                      fontSize: 21,
                      height: 1.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'الآية ${widget.ayah.ayahNo} من سورة '
                    '${widget.surah.nameAr}، اختر المقاس والخلفية '
                    'ثم احفظ الصورة أو شاركها.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppFonts.plexArabic,
                      fontSize: 15,
                      height: 1.6,
                      color: AppColors.goldDark,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _preview(),
                  const SizedBox(height: 18),
                  const _SectionLabel('المقاس'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: <Widget>[
                      for (final AyahImageFormat format
                          in AyahImageFormat.values)
                        _ChoiceButton(
                          label: format.label,
                          subLabel: format.sizeLabel,
                          selected: format == _format,
                          onTap: _busy
                              ? null
                              : () => setState(() {
                                    _format = format;
                                    _message = null;
                                  }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const _SectionLabel('الخلفية'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: <Widget>[
                      for (final AyahCardPalette palette
                          in AyahCardPalette.values)
                        _ChoiceButton(
                          label: palette.label,
                          subLabel: palette.isDark ? 'داكنة' : 'فاتحة',
                          swatch: palette.inner,
                          swatchBorder: palette.frameOuter,
                          selected: palette == _palette,
                          onTap: _busy
                              ? null
                              : () => setState(() {
                                    _palette = palette;
                                    _message = null;
                                  }),
                        ),
                    ],
                  ),
                  if (!fit.fits) ...<Widget>[
                    const SizedBox(height: 16),
                    _warning(),
                  ],
                  if (_message != null) ...<Widget>[
                    const SizedBox(height: 16),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _message!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: AppFonts.plexArabic,
                          fontSize: 15.5,
                          height: 1.6,
                          fontWeight: FontWeight.w700,
                          color: _messageIsError
                              ? AppColors.clay
                              : AppColors.mosqueDark,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: _ActionButton(
                          label: 'حفظ في ذاكرة الهاتف',
                          icon: HamishIcon.download,
                          filled: false,
                          onTap: _busy || !fit.fits
                              ? null
                              : () => unawaited(_save()),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ActionButton(
                          label: 'مشاركة الصورة',
                          icon: HamishIcon.lantern,
                          filled: true,
                          onTap: _busy || !fit.fits
                              ? null
                              : () => unawaited(_share()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _busy ? null : () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 56),
                      foregroundColor: AppColors.mosque,
                      textStyle: const TextStyle(
                        fontFamily: AppFonts.plexArabic,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: const Text('إغلاق'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _preview() {
    final Size designSize = _format.designSize;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 460),
        child: AspectRatio(
          aspectRatio: designSize.width / designSize.height,
          child: Semantics(
            container: true,
            image: true,
            label: 'معاينة بطاقة الآية ${widget.ayah.ayahNo} من سورة '
                '${widget.surah.nameAr}، مقاس ${_format.label} '
                '${_format.sizeLabel}، خلفية ${_palette.label}',
            child: ExcludeSemantics(
              child: FittedBox(
                fit: BoxFit.contain,
                child: RepaintBoundary(
                  key: _boundaryKey,
                  child: AyahImageCard(
                    surah: widget.surah,
                    ayah: widget.ayah,
                    format: _format,
                    palette: _palette,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _warning() {
    final String text = _format == AyahImageFormat.story
        ? 'الآية أطول من أن تظهر كاملة في صورة واحدة بخط مقروء، '
            'فلا تحفظ صورة ناقصة من كلام الله.'
        : 'الآية طويلة ولا تظهر كاملة بهذا المقاس بخط مقروء. '
            'اختر المقاس القصصي الطولي لتظهر كاملة.';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.clay, width: 1.2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Semantics(
        liveRegion: true,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppFonts.plexArabic,
            fontSize: 15,
            height: 1.6,
            fontWeight: FontWeight.w700,
            color: AppColors.clay,
          ),
        ),
      ),
    );
  }
}

/// عنوان قسم اختيار مكتوب دائماً.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 16,
        height: 1.5,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
      ),
    );
  }
}

/// زر اختيار مكتوب بارتفاع 56 على الأقل، وحالة اختياره معلنة
/// لقارئ الشاشة ومبينة بعلامة صح وحد غليظ لا باللون وحده.
class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.label,
    required this.subLabel,
    required this.selected,
    required this.onTap,
    this.swatch,
    this.swatchBorder,
  });

  final String label;
  final String subLabel;
  final bool selected;
  final VoidCallback? onTap;
  final Color? swatch;
  final Color? swatchBorder;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: selected ? '$label، $subLabel، المختارة' : '$label، $subLabel',
      child: ExcludeSemantics(
        child: Material(
          color: selected ? AppColors.mist : AppColors.paper,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: selected ? AppColors.mosque : AppColors.gold,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (swatch != null) ...<Widget>[
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: swatch,
                          border: Border.all(
                            color: swatchBorder ?? AppColors.gold,
                            width: 1.4,
                          ),
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            label,
                            style: TextStyle(
                              fontFamily: AppFonts.plexArabic,
                              fontSize: 15.5,
                              height: 1.4,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          Text(
                            subLabel,
                            style: TextStyle(
                              fontFamily: AppFonts.plexArabic,
                              fontSize: 13,
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                              color: AppColors.goldDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (selected) ...<Widget>[
                      const SizedBox(width: 8),
                      HamishIconView(
                        icon: HamishIcon.check,
                        size: 20,
                        color: AppColors.mosque,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// زر فعل رئيسي مكتوب بارتفاع 56 على الأقل وأيقونة إسلامية مرسومة.
class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.filled,
    required this.onTap,
  });

  final String label;
  final HamishIcon icon;
  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color foreground = filled ? AppColors.paper : AppColors.mosque;
    final ButtonStyle style = filled
        ? FilledButton.styleFrom(
            backgroundColor: AppColors.mosque,
            foregroundColor: foreground,
            minimumSize: const Size(0, 56),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          )
        : OutlinedButton.styleFrom(
            foregroundColor: foreground,
            minimumSize: const Size(0, 56),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            side: BorderSide(color: AppColors.mosque, width: 1.4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          );
    final Widget child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        HamishIconView(icon: icon, size: 22, color: foreground),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: AppFonts.plexArabic,
              fontSize: 16,
              height: 1.4,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
    if (filled) {
      return FilledButton(onPressed: onTap, style: style, child: child);
    }
    return OutlinedButton(onPressed: onTap, style: style, child: child);
  }
}
