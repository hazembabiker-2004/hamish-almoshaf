/// لوح «مشاركة المواقيت صورة» من أسفل الشاشة: اختيار مواقيت
/// اليوم كاملة أو صلاة واحدة لوحدها، ومعاينة حية لبطاقتها،
/// واختيار خلفيتها من خلفيات مشاركة الآية، ثم تنزيلها في
/// ذاكرة الهاتف العامة أو مشاركتها مشاركة أصلية.
///
/// الحفظ والمشاركة والالتقاط يعاد استعمالها من مشاركة الآية
/// كما هي دون تعديلها: قناة MethodChannel الأصلية نفسها
/// ([ShareAyahPlatform]) والتقاط RepaintBoundary نفسه
/// ([captureShareAyahPng])، فالصورة النهائية بعرض 1080 بكسل
/// وتحفظ تحت Pictures/هامش المصحف وتظهر في معرض الصور.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/prayer/prayer_data.dart';
import 'package:hamish_almushaf/features/prayer_share/prayer_image_card.dart';
import 'package:hamish_almushaf/features/prayer_share/prayer_share_data.dart';
import 'package:hamish_almushaf/features/share_ayah/ayah_image_card.dart';
import 'package:hamish_almushaf/features/share_ayah/share_ayah_platform.dart';
import 'package:hamish_almushaf/features/share_ayah/share_ayah_sheet.dart'
    show captureShareAyahPng;

/// ما يعرض على بطاقة الصورة: مواقيت اليوم كاملة، أو صلاة
/// واحدة لوحدها.
enum PrayerShareMode {
  /// مواقيت اليوم كلها في بطاقة واحدة.
  day(label: 'كل المواقيت', subLabel: 'بطاقة اليوم كاملة'),

  /// صلاة واحدة مختارة في بطاقة لوحدها.
  single(label: 'صلاة واحدة', subLabel: 'بطاقة لكل صلاة لوحدها');

  const PrayerShareMode({required this.label, required this.subLabel});

  /// اسم الاختيار مكتوباً للمستخدم.
  final String label;

  /// شرح الاختيار مكتوباً تحت اسمه.
  final String subLabel;
}

/// يفتح لوح مشاركة المواقيت صورة من أسفل الشاشة.
///
/// هذا هو مدخل الربط الوحيد الذي تحتاجه صفحة المواقيت: تمرر
/// مواقيت اليوم كما حسبتها واسم المدينة وبلدها وطريقة الحساب،
/// فيبنى التاريخان الهجري والميلادي من [date] (أو من أول
/// موعد إن لم يمرر). [initialEntry] يفتح اللوح على بطاقة تلك
/// الصلاة لوحدها، لزر مشاركة في سطر كل صلاة. [highlightName]
/// اسم الصلاة القادمة لتظليلها في بطاقة اليوم. و[platform]
/// اختياري لحقن تنفيذ بديل في الاختبار.
Future<void> showPrayerShareSheet(
  BuildContext context, {
  required List<PrayerEntry> entries,
  required String cityName,
  String? countryName,
  DateTime? date,
  String? methodName,
  String? highlightName,
  PrayerEntry? initialEntry,
  ShareAyahPlatform? platform,
}) {
  final PrayerShareData data = PrayerShareData(
    entries: entries,
    cityName: cityName,
    countryName: countryName,
    date: date,
    methodName: methodName,
    highlightName: highlightName,
  );
  return showHamishSheet<void>(
    context: context,
    backgroundColor: AppColors.paper,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (BuildContext sheetContext) => PrayerShareSheet(
      data: data,
      initialEntry: initialEntry,
      platform: platform,
    ),
  );
}

/// لوح مشاركة المواقيت صورة بمحتواه كاملاً.
class PrayerShareSheet extends StatefulWidget {
  const PrayerShareSheet({
    required this.data,
    this.initialEntry,
    this.platform,
    super.key,
  });

  /// مواقيت اليوم ومدينته وتاريخه.
  final PrayerShareData data;

  /// صلاة تفتح بطاقتها لوحدها أولاً، أو فارغ لليوم كاملاً.
  final PrayerEntry? initialEntry;

  /// منصة الحفظ والمشاركة؛ بلا تمرير تستعمل قناة مشاركة
  /// الآية الأصلية نفسها.
  final ShareAyahPlatform? platform;

  @override
  State<PrayerShareSheet> createState() => _PrayerShareSheetState();
}

class _PrayerShareSheetState extends State<PrayerShareSheet> {
  final GlobalKey _boundaryKey = GlobalKey();
  late PrayerShareMode _mode;
  late PrayerEntry _entry;
  AyahCardPalette _palette = AyahCardPalette.paper;
  bool _busy = false;
  String? _message;
  bool _messageIsError = false;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialEntry == null
        ? PrayerShareMode.day
        : PrayerShareMode.single;
    _entry = widget.initialEntry ?? _defaultEntry();
  }

  /// الصلاة المختارة أولاً عند التبديل لصلاة واحدة: القادمة
  /// إن عرفت، وإلا أول صلاة، وإلا أول موعد.
  PrayerEntry _defaultEntry() {
    for (final PrayerEntry entry in widget.data.entries) {
      if (entry.name == widget.data.highlightName) {
        return entry;
      }
    }
    for (final PrayerEntry entry in widget.data.entries) {
      if (entry.isPrayer) {
        return entry;
      }
    }
    return widget.data.entries.first;
  }

  ShareAyahPlatform get _platform =>
      widget.platform ?? MethodChannelShareAyahPlatform();

  PrayerEntry? get _selectedEntry =>
      _mode == PrayerShareMode.single ? _entry : null;

  String get _fileName => widget.data.fileNameFor(
        entry: _selectedEntry,
        paletteId: _palette.id,
      );

  String get _shareText => widget.data.shareTextFor(entry: _selectedEntry);

  String get _chooserTitle => _mode == PrayerShareMode.day
      ? 'مشاركة مواقيت الصلاة صورة'
      : 'مشاركة ${widget.data.titleFor(_entry)} صورة';

  Future<void> _save() async {
    await _run(() async {
      final Uint8List pngBytes = await captureShareAyahPng(_boundaryKey);
      final ShareAyahSaveResult result = await _platform.saveImage(
        fileName: _fileName,
        pngBytes: pngBytes,
      );
      final String place =
          result.displayPath.isEmpty ? 'ذاكرة الهاتف' : result.displayPath;
      return 'نزلت الصورة في $place، تجدها في معرض الصور.';
    });
  }

  Future<void> _share() async {
    await _run(() async {
      final Uint8List pngBytes = await captureShareAyahPng(_boundaryKey);
      final bool opened = await _platform.shareImage(
        fileName: _fileName,
        pngBytes: pngBytes,
        chooserTitle: _chooserTitle,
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
    if (_busy) {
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

  void _choose(VoidCallback change) {
    if (_busy) {
      return;
    }
    setState(() {
      change();
      _message = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final double maxSheetHeight = MediaQuery.sizeOf(context).height * 0.92;
    final Duration motion = HamishMotion.durationFor(
      context,
      HamishMotion.overlap,
    );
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
                    'مشاركة المواقيت صورة',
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
                    'مواقيت ${widget.data.cityLabel}، اختر كل '
                    'المواقيت أو صلاة واحدة والخلفية، ثم نزل '
                    'الصورة أو شاركها.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppFonts.plexArabic,
                      fontSize: 15,
                      height: 1.6,
                      color: AppColors.goldDark,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _SectionLabel('البطاقة'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: <Widget>[
                      for (final PrayerShareMode mode in PrayerShareMode.values)
                        _ChoiceButton(
                          label: mode.label,
                          subLabel: mode.subLabel,
                          selected: mode == _mode,
                          onTap:
                              _busy ? null : () => _choose(() => _mode = mode),
                        ),
                    ],
                  ),
                  AnimatedSize(
                    duration: motion,
                    curve: HamishMotion.curve,
                    alignment: Alignment.topCenter,
                    child: _mode == PrayerShareMode.single
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              const SizedBox(height: 16),
                              const _SectionLabel('الصلاة'),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: <Widget>[
                                  for (final PrayerEntry entry
                                      in widget.data.entries)
                                    _ChoiceButton(
                                      label: entry.name,
                                      subLabel: entry.clockLabel,
                                      selected: entry.name == _entry.name,
                                      onTap: _busy
                                          ? null
                                          : () => _choose(() => _entry = entry),
                                    ),
                                ],
                              ),
                            ],
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                  const SizedBox(height: 16),
                  AnimatedSize(
                    duration: motion,
                    curve: HamishMotion.curve,
                    alignment: Alignment.topCenter,
                    child: _preview(),
                  ),
                  const SizedBox(height: 18),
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
                              : () => _choose(() => _palette = palette),
                        ),
                    ],
                  ),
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
                          label: 'تنزيل في ذاكرة الهاتف',
                          icon: HamishIcon.download,
                          filled: false,
                          onTap: _busy ? null : () => unawaited(_save()),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ActionButton(
                          label: 'مشاركة الصورة',
                          icon: HamishIcon.lantern,
                          filled: true,
                          onTap: _busy ? null : () => unawaited(_share()),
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
    final Size designSize = _mode == PrayerShareMode.day
        ? PrayerCardLayout.dayDesignSize(widget.data)
        : PrayerCardLayout.singleDesignSize;
    final String label = _mode == PrayerShareMode.day
        ? 'معاينة بطاقة مواقيت الصلاة في ${widget.data.cityLabel}، '
            '${widget.data.hijriLabel}، خلفية ${_palette.label}'
        : 'معاينة بطاقة ${widget.data.titleFor(_entry)} في '
            '${widget.data.cityLabel} الساعة ${_entry.clockLabel}، '
            'خلفية ${_palette.label}';
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 520),
        child: AspectRatio(
          aspectRatio: designSize.width / designSize.height,
          child: Semantics(
            container: true,
            image: true,
            label: label,
            child: ExcludeSemantics(
              child: FittedBox(
                fit: BoxFit.contain,
                child: RepaintBoundary(
                  key: _boundaryKey,
                  child: _mode == PrayerShareMode.day
                      ? PrayerDayImageCard(
                          data: widget.data,
                          palette: _palette,
                        )
                      : PrayerSingleImageCard(
                          data: widget.data,
                          entry: _entry,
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
/// لقارئ الشاشة ومبينة بعلامة صح وحد غليظ لا باللون وحده،
/// كما أزرار لوح مشاركة الآية.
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
