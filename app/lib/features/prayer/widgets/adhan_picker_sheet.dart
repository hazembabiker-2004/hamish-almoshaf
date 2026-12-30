/// ورقة اختيار مؤذن الأذان: ١٤ مؤذناً مختاراً، مكة والمدينة والقدس أولاً، بمصدر كل صوت
/// وحقوقه وحجمه ومدته، ينزّل المختار مرة واحدة ثم يعمل
/// الأذان عند دخول وقت كل صلاة بلا إنترنت نهائياً، مع
/// معاينة وإيقاف واهتزاز إشعارات الصلاة كما هو مضبوط.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/calendar/hijri_date.dart'
    show arabicIndicDigits;
import 'package:hamish_almushaf/core/notifications/notification_models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/prayer/adhan_catalog.dart';
import 'package:hamish_almushaf/features/prayer/adhan_service.dart';
import 'package:hamish_almushaf/features/prayer/prayer_binding.dart';

/// يفتح ورقة المؤذنين بمدينة وطريقة المواقيت الحالية،
/// فيجدول الأذان عليها فور تفعيله.
Future<void> showAdhanPickerSheet(
  BuildContext context, {
  required City city,
  required CalculationMethod method,
  required int asrFactor,
  AdhanService? service,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.paper,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (BuildContext sheetContext) => AdhanPickerSheet(
      city: city,
      method: method,
      asrFactor: asrFactor,
      service: service,
    ),
  );
}

class AdhanPickerSheet extends StatefulWidget {
  const AdhanPickerSheet({
    super.key,
    required this.city,
    required this.method,
    required this.asrFactor,
    this.service,
  });

  final City city;
  final CalculationMethod method;
  final int asrFactor;
  final AdhanService? service;

  @override
  State<AdhanPickerSheet> createState() => _AdhanPickerSheetState();
}

class _AdhanPickerSheetState extends State<AdhanPickerSheet> {
  late final AdhanService _service = widget.service ?? AdhanService();
  NotificationSettings _settings = const NotificationSettings();
  final Set<String> _downloadedIds = <String>{};
  String? _busyId;
  double _progress = 0;
  String? _previewingId;
  String? _message;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    unawaited(_service.stopPreview());
    super.dispose();
  }

  Future<void> _load() async {
    final NotificationSettings settings = await _service.settings();
    if (!mounted) {
      return;
    }
    // القائمة تظهر فوراً، وعلامات «على هاتفك» تلحقها عند
    // فحص الملفات فلا ينتظر المستخدم فحص كل الملفات.
    setState(() {
      _settings = settings;
      _loading = false;
    });
    final Set<String> downloaded = <String>{};
    for (final AdhanMuezzin muezzin in adhanCatalog) {
      if (await _service.isDownloaded(muezzin)) {
        downloaded.add(muezzin.id);
      }
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _downloadedIds
        ..clear()
        ..addAll(downloaded);
    });
  }

  Future<void> _choose(AdhanMuezzin muezzin) async {
    if (_busyId != null) {
      return;
    }
    setState(() {
      _busyId = muezzin.id;
      _progress = 0;
      _message = null;
    });
    final String? path = await _service.download(
      muezzin,
      onProgress: (double fraction) {
        if (mounted) {
          setState(() => _progress = fraction);
        }
      },
    );
    if (!mounted) {
      return;
    }
    if (path == null) {
      setState(() {
        _busyId = null;
        _message = 'تعذر تنزيل صوت ${muezzin.nameAr}؛ '
            'تحقق من الإنترنت ثم حاول مرة أخرى، '
            'ولم يفعّل أذان بلا صوت';
      });
      return;
    }
    _downloadedIds.add(muezzin.id);
    final AdhanResult result = await _service.enable(
      muezzin: muezzin,
      filePath: path,
      city: widget.city,
      method: widget.method,
      asrFactor: widget.asrFactor,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _busyId = null;
      _message = result.messageAr;
    });
    await _load();
  }

  Future<void> _disable() async {
    await _service.disable(
      city: widget.city,
      method: widget.method,
      asrFactor: widget.asrFactor,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _previewingId = null;
      _message = 'أوقف الأذان الصوتي، وبقيت تنبيهات الصلاة '
          'واهتزازها كما هي';
    });
    await _load();
  }

  Future<void> _togglePreview(AdhanMuezzin muezzin) async {
    if (_previewingId == muezzin.id) {
      await _service.stopPreview();
      if (mounted) {
        setState(() => _previewingId = null);
      }
      return;
    }
    final String? path = await _service.downloadedPath(muezzin);
    if (path == null || !mounted) {
      return;
    }
    final bool started = await _service.preview(path, muezzin.nameAr);
    if (!mounted) {
      return;
    }
    setState(() {
      _previewingId = started ? muezzin.id : null;
      if (!started) {
        _message = 'تعذرت معاينة الصوت على هذا الهاتف';
      }
    });
  }

  String _sizeLabel(int bytes) {
    final double mb = bytes / (1024 * 1024);
    return '${arabicIndicDigits(mb.toStringAsFixed(1))} ميغابايت';
  }

  String _durationLabel(int seconds) {
    final int minutes = seconds ~/ 60;
    final int rest = seconds % 60;
    return '${arabicIndicDigits(minutes)}:'
        '${arabicIndicDigits(rest.toString().padLeft(2, '0'))} دقيقة';
  }

  @override
  Widget build(BuildContext context) {
    final double height = MediaQuery.sizeOf(context).height * 0.88;
    return SizedBox(
      height: height,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'مؤذن الأذان',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosqueDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'مكة والمدينة والقدس أولاً، ثم صيغ وأصوات '
                  'مختارة حديثة. اختر مؤذناً فينزّل صوته مرة '
                  'واحدة إلى هاتفك، ثم يؤذن عند دخول وقت كل '
                  'صلاة في ${widget.city.nameAr} بلا إنترنت '
                  'نهائياً ولو كان التطبيق مغلقاً. كل صوت '
                  'برخصة حرة ومصدره وحقوقه مكتوبة تحته.',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    height: 1.7,
                    fontWeight: FontWeight.w600,
                    color: AppColors.goldDark,
                  ),
                ),
                if (_settings.adhanActive) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'الأذان مفعّل الآن بأذان '
                          '${_settings.adhanMuezzinNameAr}',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.mosque,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _busyId == null ? _disable : null,
                        child: const Text('إيقاف الأذان'),
                      ),
                    ],
                  ),
                ],
                if (_message != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _message!,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14,
                      height: 1.6,
                      fontWeight: FontWeight.w700,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: _groupedCards(),
                  ),
          ),
        ],
      ),
    );
  }

  /// البطاقات بمجموعاتها: الحرمين والقدس أولاً كما في
  /// ترتيب الكتالوج، وعنوان كل مجموعة قبل بطاقاتها.
  List<Widget> _groupedCards() {
    final List<Widget> children = <Widget>[];
    String? group;
    for (final AdhanMuezzin muezzin in adhanCatalog) {
      if (muezzin.groupAr != group) {
        group = muezzin.groupAr;
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
            child: Text(
              group,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: AppColors.mosqueDark,
              ),
            ),
          ),
        );
      }
      children.add(_muezzinCard(muezzin));
    }
    return children;
  }

  Widget _muezzinCard(AdhanMuezzin muezzin) {
    final bool selected =
        _settings.adhanActive && _settings.adhanMuezzinId == muezzin.id;
    final bool downloaded = _downloadedIds.contains(muezzin.id);
    final bool busy = _busyId == muezzin.id;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: selected ? AppColors.mist : AppColors.paperWarm,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? AppColors.mosque : AppColors.gold,
          width: selected ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    muezzin.nameAr,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                ),
                if (selected)
                  Text(
                    'المختار الآن',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.mosque,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${muezzin.formulaAr} · ${muezzin.placeAr} · '
              '${_durationLabel(muezzin.durationSeconds)}'
              ' · ${_sizeLabel(muezzin.sizeBytes)}'
              '${downloaded ? ' · على هاتفك' : ''}',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 13,
                height: 1.6,
                fontWeight: FontWeight.w600,
                color: AppColors.goldDark,
              ),
            ),
            if (muezzin.noteAr.isNotEmpty)
              Text(
                muezzin.noteAr,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 13,
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                  color: AppColors.goldDark,
                ),
              ),
            Text(
              'المصدر: ${muezzin.recorder} · ${muezzin.sourceUrl}\n'
              'الحقوق: ${muezzin.licenseName} · ${muezzin.licenseUrl}',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 11,
                height: 1.6,
                color: AppColors.goldDark,
              ),
            ),
            const SizedBox(height: 8),
            if (busy)
              LinearProgressIndicator(value: _progress > 0 ? _progress : null)
            else
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed:
                          _busyId == null ? () => _choose(muezzin) : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.mosque,
                        minimumSize: const Size.fromHeight(48),
                        textStyle: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      child: Text(
                        selected
                            ? 'مفعّل بهذا الصوت'
                            : downloaded
                                ? 'اختيار وتفعيل'
                                : 'تنزيل واختيار',
                      ),
                    ),
                  ),
                  if (downloaded) ...[
                    const SizedBox(width: 10),
                    OutlinedButton(
                      onPressed: () => _togglePreview(muezzin),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(110, 48),
                        textStyle: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      child: Text(
                        _previewingId == muezzin.id ? 'إيقاف' : 'استماع',
                      ),
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}
