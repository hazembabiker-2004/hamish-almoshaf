import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/backup/backup.dart';
import 'package:hamish_almushaf/core/data/user_repository.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widget_data_service.dart'
    show arabicDigits;
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// شاشة النسخ الاحتياطي والاستيراد بالتصميم المعتمد: تصدير
/// ملف ببصمة إلى ذاكرة الهاتف العامة، وقائمة النسخ المحفوظة،
/// واختيار ملف من النظام، ومعاينة ملخص وتأكيد صريح قبل أي
/// استبدال. بلا حساب وبلا خادم.
///
/// الخدمة تمرر من الهيكل أو الاختبارات؛ بلا تمرير تنشأ
/// الحقيقية بمستودع المستخدم وورد التفضيلات وقناة النسخ.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key, required this.onBack, this.service});

  final VoidCallback onBack;
  final BackupService? service;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  late final BackupService _service = widget.service ??
      BackupService(
        userRepository: SqliteUserRepository.app(),
        wirdRepository: const SharedPreferencesWirdRepository(),
      );

  List<BackupStoredFile> _files = const <BackupStoredFile>[];
  bool _loadingList = true;
  bool _busy = false;
  String? _error;
  String? _notice;
  BackupPreview? _preview;
  String? _previewSourceName;

  @override
  void initState() {
    super.initState();
    unawaited(_refreshList());
  }

  Future<void> _refreshList() async {
    try {
      final List<BackupStoredFile> files = await _service.listBackups();
      if (!mounted) {
        return;
      }
      setState(() {
        _files = files;
        _loadingList = false;
      });
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loadingList = false;
        _error = _messageOf(error);
      });
    }
  }

  Future<void> _export() async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final BackupExportResult result = await _service.exportToPublicStorage();
      if (!mounted) {
        return;
      }
      setState(() {
        _notice = 'حفظت نسختك في ذاكرة الهاتف العامة باسم '
            '${result.file.displayName}، فيها '
            '${arabicDigits(result.summary.bookmarkCount)} علامة ووردك '
            'وختمتك وحفظك وإعداداتك. تبقى بعد حذف التطبيق، '
            'وانقلها أين شئت.';
      });
      await _refreshList();
    } on Object catch (error) {
      if (mounted) {
        setState(() => _error = _messageOf(error));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _previewStored(BackupStoredFile file) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final BackupPreview preview = await _service.previewStored(file.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _preview = preview;
        _previewSourceName = file.displayName;
      });
    } on Object catch (error) {
      if (mounted) {
        setState(() => _error = _messageOf(error));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _pickAndPreview() async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final BackupPreview? preview = await _service.pickAndPreview();
      if (!mounted) {
        return;
      }
      if (preview == null) {
        setState(() => _notice = 'لم تختر ملفاً، فلم يتغير شيء.');
      } else {
        setState(() {
          _preview = preview;
          _previewSourceName = 'ملف اخترته من هاتفك';
        });
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() => _error = _messageOf(error));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _confirmImport() async {
    final BackupPreview? preview = _preview;
    if (preview == null) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final BackupImportResult result = await _service.applyImport(preview);
      if (!mounted) {
        return;
      }
      setState(() {
        _preview = null;
        _previewSourceName = null;
        _notice = _resultText(result);
      });
    } on Object catch (error) {
      if (mounted) {
        setState(() => _error = _messageOf(error));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  String _resultText(BackupImportResult result) {
    final StringBuffer text = StringBuffer(
      'تم الاستيراد والحمد لله: أضيفت '
      '${arabicDigits(result.bookmarksAdded)} علامة، وحذفت '
      '${arabicDigits(result.bookmarksRemoved)} لم تكن في النسخة، '
      'واستبدل وردك وختمتك وحفظك بما فيها',
    );
    if (result.lastPositionApplied) {
      text.write('، وكتب آخر موضعك منها');
    }
    if (result.lastPositionKeptBecauseBackupEmpty) {
      text.write('، وبقي آخر موضعك على الهاتف كما هو لأن النسخة '
          'بلا آخر موضع');
    }
    if (result.settingsApplied) {
      text.write('، وكتبت إعداداتها');
    }
    text.write('.');
    return text.toString();
  }

  String _messageOf(Object error) {
    return switch (error) {
      final BackupException e => e.message,
      final BackupPlatformException e => e.message,
      _ => 'حدث خلل غير متوقع، حاول مرة أخرى.',
    };
  }

  String _dateText(DateTime moment) {
    final DateTime local = moment.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return arabicDigits(
      '${two(local.day)}/${two(local.month)}/${local.year} '
      '${two(local.hour)}:${two(local.minute)}',
    );
  }

  String _sizeText(int bytes) {
    if (bytes < 1024) {
      return '${arabicDigits(bytes)} بايت';
    }
    return '${arabicDigits((bytes / 1024).round())} كيلوبايت';
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(),
              const SizedBox(height: 6),
              const Text(
                'نسختك ملف واحد في ذاكرة هاتفك العامة، فيه علاماتك '
                'وآخر موضعك ووردك وختمتك وحفظك وإعداداتك، بلا حساب '
                'وبلا خادم. يبقى الملف بعد حذف التطبيق، وانقله إلى '
                'هاتف آخر متى شئت.',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                  color: AppColors.goldDark,
                ),
              ),
              if (_error != null) _messageCard(_error!, isError: true),
              if (_notice != null) _messageCard(_notice!, isError: false),
              if (_preview != null) _previewCard(_preview!),
              const SectionTitle(title: 'حفظ نسخة جديدة'),
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'تحفظ النسخة في مجلد «هامش المصحف» داخل '
                      'التنزيلات، ببصمة سلامة تكشف أي تلف أو عبث '
                      'بالملف قبل استيراده.',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 15,
                        height: 1.7,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 56,
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _export,
                        style: _filledStyle(),
                        icon: const HamishIconView(
                          icon: HamishIcon.download,
                          size: 24,
                          color: AppColors.paper,
                        ),
                        label: const Text('احفظ نسخة احتياطية الآن'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'تقدم القراءة اليومي لا تشمله النسخة بعد، '
                      'وكل ما عداه مما ذكر أعلاه مشمول.',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        height: 1.6,
                        color: AppColors.goldDark,
                      ),
                    ),
                  ],
                ),
              ),
              const SectionTitle(title: 'استيراد نسخة'),
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'اختر نسخة محفوظة أو ملفاً من مكان آخر، وسترى '
                      'ملخصها أولاً وتؤكد بنفسك قبل أن يستبدل شيء.',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 15,
                        height: 1.7,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 56,
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _pickAndPreview,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.mosque,
                          side: const BorderSide(color: AppColors.mosque),
                          textStyle: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        icon: const HamishIconView(
                          icon: HamishIcon.search,
                          size: 24,
                          color: AppColors.mosque,
                        ),
                        label: const Text('اختر ملف نسخة من هاتفك'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_loadingList)
                      const Text(
                        'جارٍ النظر في النسخ المحفوظة…',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15,
                          color: AppColors.ink,
                        ),
                      )
                    else if (_files.isEmpty)
                      const Text(
                        'لا نسخ محفوظة في ذاكرة الهاتف العامة بعد.',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15,
                          color: AppColors.ink,
                        ),
                      )
                    else
                      for (final BackupStoredFile file in _files)
                        _fileRow(file),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                height: 56,
                child: FilledButton(
                  onPressed: widget.onBack,
                  style: _filledStyle(),
                  child: const Text('رجوع إلى الإعدادات'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        Semantics(
          button: true,
          label: 'رجوع',
          child: InkWell(
            onTap: widget.onBack,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              constraints: const BoxConstraints(
                minHeight: 56,
                minWidth: 116,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: AppColors.paperWarm,
                border: Border.all(color: AppColors.goldDark),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  HamishIconView(
                    icon: HamishIcon.chevron,
                    flipHorizontal: true,
                    size: 24,
                    color: AppColors.mosque,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'رجوع',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Text(
            'النسخ الاحتياطي',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
        ),
      ],
    );
  }

  ButtonStyle _filledStyle() {
    return FilledButton.styleFrom(
      backgroundColor: AppColors.mosque,
      foregroundColor: AppColors.paper,
      textStyle: const TextStyle(
        fontFamily: 'IBMPlexSansArabic',
        fontSize: 17,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }

  Widget _messageCard(String message, {required bool isError}) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.paper,
          border: Border.all(
            color: isError ? AppColors.clay : AppColors.mosque,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HamishIconView(
              icon: isError ? HamishIcon.star : HamishIcon.check,
              size: 24,
              color: isError ? AppColors.clay : AppColors.mosque,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  height: 1.7,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fileRow(BackupStoredFile file) {
    final String? modified = file.modifiedAtMs == null
        ? null
        : _dateText(
            DateTime.fromMillisecondsSinceEpoch(file.modifiedAtMs!),
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        label: 'معاينة النسخة ${file.displayName}',
        child: InkWell(
          onTap: _busy ? null : () => _previewStored(file),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.paperWarm,
              border: Border.all(color: AppColors.mist),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const HamishIconView(
                  icon: HamishIcon.bookmark,
                  size: 28,
                  color: AppColors.mosque,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        file.displayName,
                        style: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        modified == null
                            ? _sizeText(file.sizeBytes)
                            : '$modified · ${_sizeText(file.sizeBytes)}',
                        style: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const HamishIconView(
                  icon: HamishIcon.chevron,
                  size: 24,
                  color: AppColors.goldDark,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _previewCard(BackupPreview preview) {
    final BackupSummary summary = preview.summary;
    final String wirdGoal = summary.wirdUnit == WirdUnit.ayahs
        ? '${arabicDigits(summary.wirdGoalAyahs)} آية في اليوم'
        : '${arabicDigits(summary.wirdGoalPages)} صفحة في اليوم';
    final List<(String, String)> rows = <(String, String)>[
      ('أنشئت', _dateText(preview.exportedAt)),
      (
        'العلامات',
        '${arabicDigits(summary.bookmarkCount)} علامة، منها '
            '${arabicDigits(summary.bookmarkNotesCount)} بملاحظة',
      ),
      (
        'آخر موضع',
        summary.hasLastPosition ? 'محفوظ في النسخة' : 'لا آخر موضع فيها',
      ),
      ('الورد', 'هدفه $wirdGoal'),
      (
        'الختمة',
        summary.khatmaStarted
            ? 'جارية، وأتممت قبلها '
                '${arabicDigits(summary.completedKhatmas)} ختمة'
            : 'ليست جارية، وأتممت '
                '${arabicDigits(summary.completedKhatmas)} ختمة',
      ),
      ('مقاطع الحفظ', arabicDigits(summary.hifzCount)),
      (
        'أيام الحضور المسجلة',
        arabicDigits(summary.presenceDaysRecorded),
      ),
      (
        'تقدم القراءة اليومي',
        summary.readingProgressDays == null
            ? 'غير مشمول في هذه النسخة'
            : '${arabicDigits(summary.readingProgressDays!)} يوم',
      ),
      ('الإعدادات', summary.hasSettings ? 'مشمولة' : 'غير مشمولة'),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.paper,
          border: Border.all(color: AppColors.mosque, width: 1.5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'معاينة النسخة${_previewSourceName == null ? '' : ': $_previewSourceName'}',
              style: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'تحققنا من بصمة الملف ومحتواه كاملاً، ولم يكتب شيء بعد.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                height: 1.6,
                color: AppColors.goldDark,
              ),
            ),
            const SizedBox(height: 10),
            for (final (String label, String value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 150,
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.mosque,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        value,
                        style: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15,
                          height: 1.6,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            const Text(
              'الاستيراد يستبدل علاماتك ووردك وختمتك وحفظك الحالية '
              'بما في هذه النسخة. إن أردت الاحتفاظ بما على الهاتف، '
              'احفظ نسخة منه أولاً.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                height: 1.7,
                fontWeight: FontWeight.w700,
                color: AppColors.clay,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _confirmImport,
                    style: _filledStyle(),
                    icon: const HamishIconView(
                      icon: HamishIcon.check,
                      size: 24,
                      color: AppColors.paper,
                    ),
                    label: const Text('تأكيد الاستيراد والاستبدال'),
                  ),
                ),
                SizedBox(
                  height: 56,
                  child: OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _preview = null;
                              _previewSourceName = null;
                            }),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.ink,
                      side: const BorderSide(color: AppColors.goldDark),
                      textStyle: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: const Text('إلغاء'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
