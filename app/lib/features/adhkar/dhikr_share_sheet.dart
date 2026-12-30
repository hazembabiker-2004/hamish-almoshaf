/// مشاركة الذكر صورة وتنزيله صورة في معرض الهاتف، بنفس
/// بطاقة الآية وهويتها ومقاساتها وخلفياتها وقناة حفظها
/// ومشاركتها الأصلية، فلا قناة جديدة ولا تبعية جديدة.
/// الصورة تحمل نص الذكر كاملاً مشكولاً وفئته ومصدره وعدد
/// تكراره واسم التطبيق؛ وإن لم يتسع المقاس المختار للنص
/// كاملاً بخط مقروء تعطل الحفظ والمشاركة وقيل ذلك، فلا
/// تخرج صورة ناقصة من ذكر.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_binding.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_data.dart';
import 'package:hamish_almushaf/features/share_ayah/ayah_image_card.dart';
import 'package:hamish_almushaf/features/share_ayah/share_ayah_platform.dart';
import 'package:hamish_almushaf/features/share_ayah/share_ayah_sheet.dart'
    show captureShareAyahPng;

/// يفتح لوح مشاركة الذكر صورة من أسفل الشاشة.
Future<void> showDhikrShareSheet(
  BuildContext context, {
  required Dhikr dhikr,
  ShareAyahPlatform? platform,
}) {
  return showHamishSheet<void>(
    context: context,
    backgroundColor: AppColors.paper,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (BuildContext sheetContext) =>
        DhikrShareSheet(dhikr: dhikr, platform: platform),
  );
}

/// بطاقة الذكر القابلة للالتقاط بمقاس تصميم ثابت عرضه ٥٤٠،
/// فالتقاطها بنسبة بكسل ٢ يعطي صورة عرضها ١٠٨٠ دائماً.
class DhikrImageCard extends StatelessWidget {
  const DhikrImageCard({
    required this.dhikr,
    required this.format,
    required this.palette,
    super.key,
  });

  final Dhikr dhikr;
  final AyahImageFormat format;
  final AyahCardPalette palette;

  @override
  Widget build(BuildContext context) {
    final AyahCardFit fit = AyahCardLayout.fit(dhikr.text, format);
    final String sourceLine = dhikrSourceLine(dhikr);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: SizedBox(
          width: AyahImageFormat.designWidth,
          height: format.designHeight,
          child: ColoredBox(
            color: palette.background,
            child: Padding(
              padding: const EdgeInsets.all(AyahCardLayout.outerPadding),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.inner,
                  border: Border.all(color: palette.frameOuter, width: 2.5),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Container(
                  margin: const EdgeInsets.all(AyahCardLayout.frameGap),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: palette.frameInner,
                      width: AyahCardLayout.frameInnerBorderWidth,
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AyahCardLayout.contentPaddingH,
                      vertical: AyahCardLayout.contentPaddingV,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        SizedBox(
                          height: AyahCardLayout.headerHeight,
                          child: Center(
                            child: Text(
                              adhkarCategoryLabel(dhikr.category),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                color: palette.secondary,
                              ),
                            ),
                          ),
                        ),
                        _ornament(),
                        const SizedBox(height: AyahCardLayout.textGap),
                        Expanded(
                          child: Center(
                            child: Text(
                              dhikr.text,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: fit.fontSize,
                                height: AyahCardLayout.ayahLineHeight,
                                color: palette.text,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AyahCardLayout.textGap),
                        _ornament(),
                        SizedBox(
                          height: AyahCardLayout.referenceHeight,
                          child: Center(
                            child: Text(
                              sourceLine,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: palette.secondary,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          height: AyahCardLayout.attributionHeight,
                          child: Center(
                            child: Text(
                              'يكرر ${repeatLabel(dhikr.repeat)}',
                              maxLines: 1,
                              style: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: palette.secondary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AyahCardLayout.footerGap),
                        SizedBox(
                          height: AyahCardLayout.appNameHeight,
                          child: Center(
                            child: Text(
                              'هامش المصحف',
                              maxLines: 1,
                              style: TextStyle(
                                fontFamily: 'ArefRuqaa',
                                fontSize: AyahCardLayout.appNameFontSize,
                                fontWeight: FontWeight.w700,
                                color: palette.text,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _ornament() {
    return SizedBox(
      height: AyahCardLayout.ornamentHeight,
      child: Row(
        children: <Widget>[
          Expanded(child: Container(height: 1.2, color: palette.frameInner)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Icon(Icons.star, size: 13, color: palette.star),
          ),
          Expanded(child: Container(height: 1.2, color: palette.frameInner)),
        ],
      ),
    );
  }
}

/// لوح مشاركة الذكر صورة: معاينة حية واختيار مقاس وخلفية،
/// ثم تنزيل في المعرض أو مشاركة أصلية.
class DhikrShareSheet extends StatefulWidget {
  const DhikrShareSheet({required this.dhikr, this.platform, super.key});

  final Dhikr dhikr;

  /// منصة الحفظ والمشاركة؛ بلا تمرير تستعمل قناة صور الآيات.
  final ShareAyahPlatform? platform;

  @override
  State<DhikrShareSheet> createState() => _DhikrShareSheetState();
}

class _DhikrShareSheetState extends State<DhikrShareSheet> {
  final GlobalKey _boundaryKey = GlobalKey();
  AyahImageFormat _format = AyahImageFormat.square;
  AyahCardPalette _palette = AyahCardPalette.paper;
  bool _busy = false;
  String? _message;
  bool _messageIsError = false;

  ShareAyahPlatform get _platform =>
      widget.platform ?? MethodChannelShareAyahPlatform();

  AyahCardFit get _fit => AyahCardLayout.fit(widget.dhikr.text, _format);

  String get _fileName =>
      'hamish-dhikr-${widget.dhikr.id}-${_format.id}-${_palette.id}.png';

  String get _shareText {
    final String sourceLine = dhikrSourceLine(widget.dhikr);
    return '${widget.dhikr.text}\n'
        '${adhkarCategoryLabel(widget.dhikr.category)}'
        '${sourceLine.isEmpty ? '' : ' · $sourceLine'}'
        ' · يكرر ${repeatLabel(widget.dhikr.repeat)}';
  }

  Future<void> _save() async {
    await _run(() async {
      final pngBytes = await captureShareAyahPng(_boundaryKey);
      final ShareAyahSaveResult result = await _platform.saveImage(
        fileName: _fileName,
        pngBytes: pngBytes,
      );
      final String place =
          result.displayPath.isEmpty ? 'ذاكرة الهاتف' : result.displayPath;
      return 'نزّلت صورة الذكر في $place، تجدها في معرض الصور.';
    });
  }

  Future<void> _share() async {
    await _run(() async {
      final pngBytes = await captureShareAyahPng(_boundaryKey);
      final bool opened = await _platform.shareImage(
        fileName: _fileName,
        pngBytes: pngBytes,
        chooserTitle: 'مشاركة الذكر صورة',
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
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _message = 'تعذّر تجهيز الصورة الآن، حاول مرة أخرى.';
        _messageIsError = true;
      });
    }
  }

  Widget _choice({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: OutlinedButton(
        onPressed: _busy ? null : onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: selected ? AppColors.paper : AppColors.mosqueDark,
          backgroundColor: selected ? AppColors.mosque : AppColors.paperWarm,
          side: BorderSide(
            color: selected ? AppColors.mosque : AppColors.gold,
            width: 1.4,
          ),
          textStyle: const TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        child: Text(label),
      ),
    );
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
                  Semantics(
                    header: true,
                    child: Text(
                      'مشاركة الذكر صورة',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: RepaintBoundary(
                        key: _boundaryKey,
                        child: DhikrImageCard(
                          dhikr: widget.dhikr,
                          format: _format,
                          palette: _palette,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'مقاس الصورة',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final AyahImageFormat format
                          in AyahImageFormat.values)
                        _choice(
                          label: '${format.label} ${format.sizeLabel}',
                          selected: _format == format,
                          onTap: () => setState(() => _format = format),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'خلفية الصورة',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final AyahCardPalette palette
                          in AyahCardPalette.values)
                        _choice(
                          label: palette.label,
                          selected: _palette == palette,
                          onTap: () => setState(() => _palette = palette),
                        ),
                    ],
                  ),
                  if (!fit.fits) ...<Widget>[
                    const SizedBox(height: 14),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        'هذا الذكر طويل ولا يتسع له مقاس '
                        '«${_format.label}» كاملاً بخط مقروء. '
                        'اختر مقاساً أطول حتى تخرج الصورة كاملة.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          height: 1.7,
                          color: AppColors.clay,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 60),
                          child: FilledButton.icon(
                            onPressed: _busy || !fit.fits
                                ? null
                                : () => unawaited(_share()),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.mosque,
                              foregroundColor: AppColors.paper,
                              textStyle: const TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            icon: const Icon(Icons.share_outlined),
                            label: const Text('مشاركة الصورة'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 60),
                          child: OutlinedButton.icon(
                            onPressed: _busy || !fit.fits
                                ? null
                                : () => unawaited(_save()),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.mosqueDark,
                              side: BorderSide(
                                color: AppColors.mosque,
                                width: 1.4,
                              ),
                              textStyle: const TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            icon: const Icon(Icons.download_outlined),
                            label: const Text('تنزيل الصورة'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_message != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _message!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          height: 1.7,
                          color: _messageIsError
                              ? AppColors.clay
                              : AppColors.mosque,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.mosqueDark,
                        textStyle: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      child: const Text('إغلاق'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
