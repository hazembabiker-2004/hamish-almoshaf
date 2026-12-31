/// واجهة تحديث «هامش المصحف» داخل التطبيق نفسه.
///
/// في «عن التطبيق» قسم دائم لفحص التحديث يدوياً، وعند
/// فتح التطبيق فحص تلقائي مهذب بمهلة يعرض لوحاً من
/// الأسفل إن وجد إصدار أحدث ولم يؤجله المستخدم. التنزيل
/// كله داخل التطبيق بتقدم ظاهر وإلغاء، والتحقق من
/// الحجم والبصمة والتوقيع قبل التثبيت، والتثبيت بمثبت
/// نظام Android وبإذن المستخدم وتأكيده وحدهما. لا زر
/// ولا رابط يفتح GitHub أو Google Play أو متصفحاً.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/app_version.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/update/app_update.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';

/// حالة لوح التحديث كما تعرض للمستخدم.
enum _UpdatePhase {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  downloaded,
  permissionNeeded,
  failed,
}

/// قسم التحديث الدائم في «عن التطبيق».
class AppUpdateSection extends StatelessWidget {
  const AppUpdateSection({super.key, this.service, this.platform});

  /// حقن للاختبارات؛ بلا تمرير الخدمة والمنصة الحيتان.
  final AppUpdateService? service;
  final AppUpdatePlatform? platform;

  @override
  Widget build(BuildContext context) {
    if (!kInAppUpdateEnabled) {
      return const SizedBox.shrink();
    }
    return AppUpdatePanel(service: service, platform: platform);
  }
}

/// لوح التحديث الواحد: فحص وتنزيل بتقدم وتثبيت، يستعمل
/// في الإعدادات وفي لوح الإشعار عند فتح التطبيق معاً.
class AppUpdatePanel extends StatefulWidget {
  const AppUpdatePanel({
    super.key,
    this.service,
    this.platform,
    this.initialRelease,
    this.isPrompt = false,
  });

  final AppUpdateService? service;
  final AppUpdatePlatform? platform;

  /// إصدار وجد فعلاً بالفحص التلقائي فيعرض فوراً.
  final AppUpdateRelease? initialRelease;

  /// لوح منبثق عند الفتح: فيه «لاحقاً» يؤجل هذا الإصدار.
  final bool isPrompt;

  @override
  State<AppUpdatePanel> createState() => _AppUpdatePanelState();
}

class _AppUpdatePanelState extends State<AppUpdatePanel> {
  late final AppUpdateService _service = widget.service ?? AppUpdateService();
  late final AppUpdatePlatform _platform =
      widget.platform ?? AppUpdatePlatform();

  _UpdatePhase _phase = _UpdatePhase.idle;
  AppVersionNumber _current =
      AppVersionNumber.tryParse(kAppVersion) ?? const AppVersionNumber(0, 0, 0);
  AppUpdateRelease? _release;
  UpdateDownloadProgress? _progress;
  UpdateCancelToken? _cancelToken;
  File? _downloadedFile;
  String _message = '';

  @override
  void initState() {
    super.initState();
    _release = widget.initialRelease;
    if (_release != null) {
      _phase = _UpdatePhase.available;
    }
    unawaited(_loadCurrent());
  }

  /// الإصدار المثبت فعلاً من النظام، وبديله المعلن.
  Future<void> _loadCurrent() async {
    final InstalledAppInfo? info = await _platform.installedInfo();
    final AppVersionNumber? installed =
        AppVersionNumber.tryParse(info?.versionName);
    if (installed != null && mounted) {
      setState(() => _current = installed);
    }
  }

  Future<void> _check() async {
    setState(() {
      _phase = _UpdatePhase.checking;
      _message = '';
    });
    await _loadCurrent();
    final UpdateCheckResult result = await _service.check(_current);
    await _service.markChecked();
    if (!mounted) {
      return;
    }
    setState(() {
      switch (result) {
        case UpdateAvailable(:final AppUpdateRelease release):
          _release = release;
          _phase = _UpdatePhase.available;
        case UpdateUpToDate():
          _release = null;
          _phase = _UpdatePhase.upToDate;
        case UpdateCheckFailed(:final String reasonAr):
          _phase = _UpdatePhase.failed;
          _message = reasonAr;
      }
    });
  }

  Future<void> _download() async {
    final AppUpdateRelease? release = _release;
    if (release == null) {
      return;
    }
    final UpdateCancelToken token = UpdateCancelToken();
    setState(() {
      _phase = _UpdatePhase.downloading;
      _cancelToken = token;
      _progress = UpdateDownloadProgress(
        receivedBytes: 0,
        totalBytes: release.asset.sizeBytes,
      );
      _message = '';
    });
    try {
      final File file = await _service.download(
        release,
        cancelToken: token,
        onProgress: (UpdateDownloadProgress progress) {
          if (mounted) {
            setState(() => _progress = progress);
          }
        },
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _downloadedFile = file;
        _phase = _UpdatePhase.downloaded;
      });
      // التنزيل اكتمل وتحققت بصمته؛ التثبيت خطوة
      // المستخدم التالية بزر واضح، لا قفز تلقائي للمثبت.
    } on UpdateDownloadException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _phase =
            token.isCancelled ? _UpdatePhase.available : _UpdatePhase.failed;
        _message = error.messageAr;
      });
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _phase = _UpdatePhase.failed;
        _message = 'تعذر تنزيل التحديث الآن. تحقق من الإنترنت وحاول مرة أخرى.';
      });
    }
  }

  Future<void> _install() async {
    final File? file = _downloadedFile;
    if (file == null) {
      return;
    }
    final UpdateInstallResult result = await _platform.installApk(file.path);
    if (!mounted) {
      return;
    }
    setState(() {
      switch (result.outcome) {
        case UpdateInstallOutcome.installerOpened:
          _phase = _UpdatePhase.downloaded;
          _message = 'فتحنا مثبت النظام؛ أكّد التثبيت عنده ليكتمل التحديث.';
        case UpdateInstallOutcome.installPermissionNeeded:
          _phase = _UpdatePhase.permissionNeeded;
          _message = result.messageAr;
        case UpdateInstallOutcome.rejected:
        case UpdateInstallOutcome.failed:
          _phase = _UpdatePhase.failed;
          _message = result.messageAr;
      }
    });
  }

  Future<void> _later() async {
    final AppUpdateRelease? release = _release;
    if (release != null) {
      await _service.dismissVersion(release.version);
    }
    if (mounted) {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final HamishPalette c = context.hamish;
    final AppUpdateRelease? release = _release;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.card,
        border: Border.all(color: c.gold, width: 1.4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              HamishIconView(
                  icon: HamishIcon.download, size: 30, color: c.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'تحديث التطبيق',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _statusText(release),
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14.5,
                        height: 1.7,
                        color: c.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (release != null &&
              (_phase == _UpdatePhase.available ||
                  _phase == _UpdatePhase.downloading ||
                  _phase == _UpdatePhase.downloaded ||
                  _phase == _UpdatePhase.permissionNeeded)) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              'الإصدار الجديد ${release.version} · '
              'حجمه ${formatUpdateSize(release.asset.sizeBytes)} · '
              'ينزّل ويُثبّت من داخل التطبيق مباشرة.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14.5,
                height: 1.7,
                fontWeight: FontWeight.w700,
                color: c.ink,
              ),
            ),
            if (release.notes.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 132),
                child: SingleChildScrollView(
                  child: Text(
                    release.notes,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 13.5,
                      height: 1.7,
                      color: c.inkMuted,
                    ),
                  ),
                ),
              ),
            ],
          ],
          if (_phase == _UpdatePhase.downloading) ...<Widget>[
            const SizedBox(height: 14),
            _ProgressView(progress: _progress),
          ],
          if (_message.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                _message,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14.5,
                  height: 1.7,
                  color: c.ink,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          ..._actions(c),
        ],
      ),
    );
  }

  String _statusText(AppUpdateRelease? release) {
    return switch (_phase) {
      _UpdatePhase.idle =>
        'نسختك $_current. افحص التحديث ونزّله وثبّته من هنا مباشرة.',
      _UpdatePhase.checking => 'نفحص أحدث إصدار الآن…',
      _UpdatePhase.upToDate => 'نسختك $_current هي الأحدث. بارك الله فيك.',
      _UpdatePhase.available => 'وجدنا إصداراً أحدث من نسختك $_current.',
      _UpdatePhase.downloading => 'ينزّل التحديث الآن داخل التطبيق…',
      _UpdatePhase.downloaded =>
        'اكتمل التنزيل وتحققت بصمة الملف وتوقيعه. ثبّته الآن.',
      _UpdatePhase.permissionNeeded =>
        'اكتمل التنزيل، وبقي إذن التثبيت من إعدادات النظام.',
      _UpdatePhase.failed => 'نسختك $_current كما هي، لم يتغير شيء.',
    };
  }

  List<Widget> _actions(HamishPalette c) {
    final List<Widget> buttons = <Widget>[];
    void add(Widget button) {
      if (buttons.isNotEmpty) {
        buttons.add(const SizedBox(height: 10));
      }
      buttons.add(button);
    }

    switch (_phase) {
      case _UpdatePhase.idle:
      case _UpdatePhase.upToDate:
      case _UpdatePhase.failed:
        add(
          _primaryButton(
            c,
            label: _phase == _UpdatePhase.failed
                ? 'حاول الفحص مرة أخرى'
                : 'افحص التحديث الآن',
            onPressed: () => unawaited(_check()),
          ),
        );
        if (_phase == _UpdatePhase.failed && _release != null) {
          add(
            _secondaryButton(
              c,
              label: 'أعد تنزيل الإصدار ${_release!.version}',
              onPressed: () => unawaited(_download()),
            ),
          );
        }
      case _UpdatePhase.checking:
        add(
          _primaryButton(c, label: 'جارٍ الفحص…', onPressed: null),
        );
      case _UpdatePhase.available:
        add(
          _primaryButton(
            c,
            label: 'نزّل التحديث الآن',
            onPressed: () => unawaited(_download()),
          ),
        );
        if (widget.isPrompt) {
          add(
            _secondaryButton(
              c,
              label: 'لاحقاً',
              onPressed: () => unawaited(_later()),
            ),
          );
        }
      case _UpdatePhase.downloading:
        add(
          _secondaryButton(
            c,
            label: 'إلغاء التنزيل',
            onPressed: () => _cancelToken?.cancel(),
          ),
        );
      case _UpdatePhase.downloaded:
        add(
          _primaryButton(
            c,
            label: 'ثبّت التحديث الآن',
            onPressed: () => unawaited(_install()),
          ),
        );
        if (widget.isPrompt) {
          add(
            _secondaryButton(
              c,
              label: 'لاحقاً',
              onPressed: () => unawaited(_later()),
            ),
          );
        }
      case _UpdatePhase.permissionNeeded:
        add(
          _primaryButton(
            c,
            label: 'افتح إعدادات إذن التثبيت',
            onPressed: () =>
                unawaited(_platform.openInstallPermissionSettings()),
          ),
        );
        add(
          _secondaryButton(
            c,
            label: 'سمحت، ثبّت الآن',
            onPressed: () => unawaited(_install()),
          ),
        );
    }
    return buttons;
  }

  Widget _primaryButton(
    HamishPalette c, {
    required String label,
    required VoidCallback? onPressed,
  }) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        backgroundColor: AppColors.mosque,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: AppColors.paper,
        ),
      ),
    );
  }

  Widget _secondaryButton(
    HamishPalette c, {
    required String label,
    required VoidCallback? onPressed,
  }) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        side: BorderSide(color: c.gold, width: 1.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 15.5,
          fontWeight: FontWeight.w800,
          color: c.heading,
        ),
      ),
    );
  }
}

/// شريط تقدم التنزيل ونسبته وحجمه المنزّل من الكل.
class _ProgressView extends StatelessWidget {
  const _ProgressView({required this.progress});

  final UpdateDownloadProgress? progress;

  @override
  Widget build(BuildContext context) {
    final HamishPalette c = context.hamish;
    final UpdateDownloadProgress value = progress ??
        const UpdateDownloadProgress(receivedBytes: 0, totalBytes: 0);
    final int percent = (value.fraction * 100).round();
    return Semantics(
      liveRegion: true,
      label: 'تقدم تنزيل التحديث $percent بالمئة',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          LinearProgressIndicator(
            value: value.totalBytes > 0 ? value.fraction : null,
            minHeight: 10,
            borderRadius: BorderRadius.circular(6),
            color: AppColors.mosque,
            backgroundColor: AppColors.mist,
          ),
          const SizedBox(height: 8),
          Text(
            '$percent٪ · ${formatUpdateSize(value.receivedBytes)} '
            'من ${formatUpdateSize(value.totalBytes)}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: c.ink,
            ),
          ),
        ],
      ),
    );
  }
}

bool _promptShowing = false;

/// فحص تلقائي مهذب عند فتح التطبيق: بمهلة بين الفحوص،
/// وصامت عند التعذر أو عدم وجود جديد أو تأجيل المستخدم
/// هذا الإصدار، ولوح من الأسفل عند وجود تحديث أحدث.
/// لا يعطل إقلاعاً ولا يفتح شيئاً خارج التطبيق.
Future<void> maybeShowAppUpdatePrompt(
  BuildContext context, {
  AppUpdateService? service,
  AppUpdatePlatform? platform,
}) async {
  if (!kInAppUpdateEnabled || _promptShowing) {
    return;
  }
  final AppUpdateService svc = service ?? AppUpdateService();
  final AppUpdatePlatform plt = platform ?? AppUpdatePlatform();
  try {
    if (!await svc.shouldAutoCheck()) {
      return;
    }
    final InstalledAppInfo? info = await plt.installedInfo();
    final AppVersionNumber current =
        AppVersionNumber.tryParse(info?.versionName) ??
            AppVersionNumber.tryParse(kAppVersion) ??
            const AppVersionNumber(0, 0, 0);
    final UpdateCheckResult result = await svc.check(current);
    await svc.markChecked();
    if (result is! UpdateAvailable) {
      return;
    }
    if (await svc.isDismissed(result.release.version)) {
      return;
    }
    if (!context.mounted || _promptShowing) {
      return;
    }
    _promptShowing = true;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: AppColors.paper,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (BuildContext sheetContext) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: AppUpdatePanel(
              service: svc,
              platform: plt,
              initialRelease: result.release,
              isPrompt: true,
            ),
          );
        },
      );
    } finally {
      _promptShowing = false;
    }
  } on Object {
    // الفحص التلقائي صامت تماماً عند أي تعذر.
    _promptShowing = false;
  }
}
