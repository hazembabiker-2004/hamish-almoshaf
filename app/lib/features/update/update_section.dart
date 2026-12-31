/// واجهة تحديث «هامش المصحف» عبر Google Play وحده.
///
/// في «عن التطبيق» قسم دائم لفحص التحديث يدوياً، وعند
/// فتح التطبيق فحص Play صامت يعرض لوحاً من الأسفل إن
/// وجد إصدار أحدث في Play ولم يؤجله المستخدم، أو إن
/// كان تحديث مرن منزلاً جاهزاً لإعادة التشغيل. إشعار
/// Firebase بميزة قادمة يعلن الميزة وتصنيفها، وضغطه
/// يفتح هذا اللوح نفسه فيفحص Play مباشرة.
///
/// بقرار حازم لا محدّث داخلي مباشر ولا إذن تثبيت ولا
/// تنزيل APK ولا مثبت نظام ولا فحص GitHub للتنزيل:
/// البسيط تحديث Play مرن ينزّل في الخلفية بلا إغلاق،
/// والكبير تحديث Play فوري بواجهته الكاملة، وكل إصدار
/// ينشر في GitHub أيضاً. إن لم يرفع التطبيق إلى Play
/// بعد أو لم تثبّت هذه النسخة منه قيل ذلك بصدق، ولا
/// تحديث ذاتي خارج Play بديلاً أبداً.
library;

import 'dart:async';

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
  unavailable,
  available,
  starting,
  downloading,
  downloaded,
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
    return AppUpdatePanel(service: service, platform: platform);
  }
}

/// لوح التحديث الواحد: فحص Play وبدء تدفقه وإكمال
/// المرن، يستعمل في الإعدادات وفي لوح الفتح والإشعار.
class AppUpdatePanel extends StatefulWidget {
  const AppUpdatePanel({
    super.key,
    this.service,
    this.platform,
    this.initialState,
    this.isPrompt = false,
    this.checkOnOpen = false,
  });

  final AppUpdateService? service;
  final AppUpdatePlatform? platform;

  /// حالة Play وجدت فعلاً بالفحص التلقائي فتعرض فوراً.
  final PlayUpdateState? initialState;

  /// لوح منبثق عند الفتح: فيه «لاحقاً» يؤجل هذا الإصدار.
  final bool isPrompt;

  /// يفحص Play فور ظهوره: فتحه من إشعار ميزة قادمة
  /// فيعرض حالته مباشرة بلا ضغط فحص يدوي.
  final bool checkOnOpen;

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
  InstalledAppInfo? _installed;
  PlayUpdateState? _state;
  FeatureAnnouncement? _announcement;
  PlayUpdateFlow? _flow;
  String _message = '';
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    final PlayUpdateState? initial = widget.initialState;
    if (initial != null) {
      _applyState(initial);
    }
    unawaited(_loadContext());
    if (widget.checkOnOpen && initial == null) {
      // بعد أول إطار حتى يظهر اللوح بحالة الفحص لا فارغاً.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_check());
        }
      });
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  /// النسخة المثبتة ومصدرها وإعلان الميزة القادمة.
  Future<void> _loadContext() async {
    final InstalledAppInfo? info = await _platform.installedInfo();
    final FeatureAnnouncement? announcement =
        await _platform.featureAnnouncement();
    if (!mounted) {
      return;
    }
    setState(() {
      _installed = info;
      _announcement = announcement;
      final AppVersionNumber? installed =
          AppVersionNumber.tryParse(info?.versionName);
      if (installed != null) {
        _current = installed;
      }
      _flow = _state == null
          ? null
          : _service.chooseFlow(_state!, announcement: announcement);
    });
  }

  /// هل هذه النسخة من مصدر غير Google Play يقيناً؟
  bool get _definitelyNotFromPlay {
    final String installer = _installed?.installerPackage ?? '';
    return installer.isNotEmpty && installer != 'com.android.vending';
  }

  /// إعلان الميزة إن كان أحدث من المثبت أو بلا رقم.
  FeatureAnnouncement? get _upcomingFeature {
    final FeatureAnnouncement? announcement = _announcement;
    if (announcement == null || announcement.featureAr.isEmpty) {
      return null;
    }
    if (announcement.version != null && !announcement.isNewerThan(_current)) {
      return null;
    }
    return announcement;
  }

  Future<void> _check() async {
    setState(() {
      _phase = _UpdatePhase.checking;
      _message = '';
    });
    await _loadContext();
    final PlayUpdateState state = await _platform.checkPlayUpdate();
    await _service.markChecked();
    if (!mounted) {
      return;
    }
    setState(() => _applyState(state));
    _syncPolling();
  }

  /// يطبق حالة Play على اللوح بلا ادعاء فوق ما أعلنه.
  void _applyState(PlayUpdateState state) {
    _state = state;
    _flow = _service.chooseFlow(state, announcement: _announcement);
    _phase = switch (state.availability) {
      PlayUpdateAvailability.available => _UpdatePhase.available,
      PlayUpdateAvailability.inProgress =>
        state.downloaded ? _UpdatePhase.downloaded : _UpdatePhase.downloading,
      PlayUpdateAvailability.notAvailable => _definitelyNotFromPlay
          ? _UpdatePhase.unavailable
          : _UpdatePhase.upToDate,
      PlayUpdateAvailability.unknown => _UpdatePhase.unavailable,
    };
    if (state.downloaded) {
      _phase = _UpdatePhase.downloaded;
    }
  }

  /// متابعة تنزيل Play المرن حتى جاهزيته لإعادة التشغيل.
  void _syncPolling() {
    _pollTimer?.cancel();
    if (_phase != _UpdatePhase.downloading) {
      return;
    }
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      unawaited(_pollOnce());
    });
  }

  Future<void> _pollOnce() async {
    final PlayUpdateState state = await _platform.checkPlayUpdate();
    if (!mounted) {
      return;
    }
    setState(() => _applyState(state));
    _syncPolling();
  }

  Future<void> _start() async {
    final PlayUpdateFlow? flow = _flow;
    if (flow == null) {
      setState(() {
        _phase = _UpdatePhase.unavailable;
        _message = 'Google Play لا يتيح تدفق تحديث لهذه النسخة الآن، '
            'ولا تحديث ذاتي خارج Play.';
      });
      return;
    }
    setState(() {
      _phase = _UpdatePhase.starting;
      _message = '';
    });
    final PlayUpdateStartResult result = await _platform.startPlayUpdate(flow);
    if (!mounted) {
      return;
    }
    switch (result.outcome) {
      case PlayUpdateOutcome.started:
        _message = flow == PlayUpdateFlow.flexible
            ? 'بدأ Google Play تنزيل التحديث في الخلفية؛ '
                'واصل استعمالك بلا إغلاق، وسنعلمك عند جاهزيته.'
            : 'بدأ تحديث Google Play؛ أكمله في واجهته '
                'وسيعاد تشغيل التطبيق بالإصدار الجديد.';
        // حالة Play بعد القبول هي الحسم: مرن ينزّل أو
        // منزل جاهز، وفوري قد يعيد التشغيل قبل عودتنا.
        await _pollOnce();
        if (mounted && _phase == _UpdatePhase.starting) {
          setState(() {
            _phase = flow == PlayUpdateFlow.flexible
                ? _UpdatePhase.downloading
                : _UpdatePhase.available;
          });
          _syncPolling();
        }
      case PlayUpdateOutcome.cancelled:
        setState(() {
          _phase = _UpdatePhase.available;
          _message = 'ألغيت تحديث Google Play، فبقيت نسختك كما هي. '
              'يمكنك بدؤه متى شئت من هنا.';
        });
      case PlayUpdateOutcome.notAvailable:
        setState(() {
          _phase = _definitelyNotFromPlay
              ? _UpdatePhase.unavailable
              : _UpdatePhase.upToDate;
          _message = result.messageAr;
        });
      case PlayUpdateOutcome.notAllowed:
      case PlayUpdateOutcome.failed:
        setState(() {
          _phase = _UpdatePhase.failed;
          _message = result.messageAr.isEmpty
              ? 'تعذر بدء تحديث Google Play الآن. حاول مرة أخرى.'
              : result.messageAr;
        });
    }
  }

  Future<void> _complete() async {
    final bool started = await _platform.completePlayUpdate();
    if (!mounted) {
      return;
    }
    setState(() {
      _message = started
          ? 'يكمل Google Play التحديث الآن ويعيد تشغيل التطبيق.'
          : 'تعذر إكمال تحديث Google Play الآن. حاول مرة أخرى.';
      if (!started) {
        _phase = _UpdatePhase.failed;
      }
    });
  }

  Future<void> _later() async {
    final int code = _state?.availableVersionCode ?? 0;
    await _service.dismissVersionCode(code);
    if (mounted) {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final HamishPalette c = context.hamish;
    final FeatureAnnouncement? feature = _upcomingFeature;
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
                      _statusText(),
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
          if (feature != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              'الميزة الجديدة: ${feature.featureAr}',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15.5,
                height: 1.7,
                fontWeight: FontWeight.w800,
                color: c.primary,
              ),
            ),
          ],
          if (_phase == _UpdatePhase.available) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              _flow == PlayUpdateFlow.immediate
                  ? 'ميزة كبيرة: تحديث فوري عبر Google Play '
                      'داخل التطبيق حتى يكتمل ويعاد تشغيله.'
                  : 'تحديث بسيط عبر Google Play ينزّل في '
                      'الخلفية داخل التطبيق بلا إغلاقه.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14.5,
                height: 1.7,
                fontWeight: FontWeight.w700,
                color: c.ink,
              ),
            ),
          ],
          if (_phase == _UpdatePhase.downloading) ...<Widget>[
            const SizedBox(height: 14),
            _ProgressView(state: _state),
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

  String _statusText() {
    final FeatureAnnouncement? feature = _upcomingFeature;
    return switch (_phase) {
      _UpdatePhase.idle => 'نسختك $_current. التحديث التلقائي عبر Google Play '
          'داخل التطبيق وحده؛ افحصه من هنا.',
      _UpdatePhase.checking => 'نفحص Google Play الآن…',
      _UpdatePhase.upToDate =>
        'نسختك $_current هي الأحدث في Google Play. بارك الله فيك.',
      _UpdatePhase.unavailable => _unavailableText(feature),
      _UpdatePhase.available =>
        'وجد Google Play إصداراً أحدث من نسختك $_current.',
      _UpdatePhase.starting => 'يفتح Google Play تحديثه داخل التطبيق…',
      _UpdatePhase.downloading =>
        'ينزّل Google Play التحديث في الخلفية، واصل استعمالك بلا إغلاق…',
      _UpdatePhase.downloaded =>
        'اكتمل تنزيل Google Play. أكمل التحديث ليعاد تشغيل التطبيق.',
      _UpdatePhase.failed => 'نسختك $_current كما هي، لم يتغير شيء.',
    };
  }

  /// الصدق قبل رفع Play أو لنسخة ليست منه: لا وعد
  /// بتحديث تلقائي ولا بديل ذاتي خارج Play أبداً.
  String _unavailableText(FeatureAnnouncement? feature) {
    if (_definitelyNotFromPlay) {
      return 'نسختك $_current لم تثبّت من Google Play، '
          'فالتحديث التلقائي داخل التطبيق لا يعمل لها. '
          'بعد رفع التطبيق إلى Google Play ثبّته منه '
          'ليصلك كل تحديث تلقائياً، ولا تحديث ذاتي '
          'خارج Play حالياً.';
    }
    if (feature != null && !feature.playUploaded) {
      return 'ميزة قادمة لم ترفع إلى Google Play بعد، '
          'فلا تحديث ذاتي حالياً. عند رفعها سيصلك '
          'التحديث تلقائياً عبر Google Play داخل التطبيق.';
    }
    if (feature != null) {
      return 'أعلنت الميزة القادمة، لكن Google Play لم '
          'يتحها لهذه النسخة بعد. سيصلك التحديث تلقائياً '
          'عبره داخل التطبيق عند إتاحته، ولا تحديث ذاتي '
          'خارج Play.';
    }
    return 'لم يحسم Google Play تحديثاً لهذه النسخة الآن؛ '
        'قد لا يكون التطبيق رفع إليه بعد. التحديث '
        'التلقائي عبره وحده بعد رفعه وتثبيت النسخة منه، '
        'ولا تحديث ذاتي خارج Play حالياً.';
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
      case _UpdatePhase.unavailable:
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
      case _UpdatePhase.checking:
        add(_primaryButton(c, label: 'جارٍ الفحص…', onPressed: null));
      case _UpdatePhase.starting:
        add(
          _primaryButton(
            c,
            label: 'جارٍ فتح تحديث Google Play…',
            onPressed: null,
          ),
        );
      case _UpdatePhase.available:
        add(
          _primaryButton(
            c,
            label: _flow == PlayUpdateFlow.immediate
                ? 'حدّث الآن عبر Google Play'
                : 'نزّل التحديث في الخلفية',
            onPressed: () => unawaited(_start()),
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
          _primaryButton(
            c,
            label: 'جارٍ تنزيل Google Play…',
            onPressed: null,
          ),
        );
      case _UpdatePhase.downloaded:
        add(
          _primaryButton(
            c,
            label: 'أكمل التحديث وأعد التشغيل',
            onPressed: () => unawaited(_complete()),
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

/// شريط تقدم تنزيل Google Play المرن ونسبته وحجمه.
class _ProgressView extends StatelessWidget {
  const _ProgressView({required this.state});

  final PlayUpdateState? state;

  @override
  Widget build(BuildContext context) {
    final HamishPalette c = context.hamish;
    final PlayUpdateState value = state ?? PlayUpdateState.unknown;
    final int percent = (value.downloadFraction * 100).round();
    return Semantics(
      liveRegion: true,
      label: 'تقدم تنزيل تحديث Google Play $percent بالمئة',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          LinearProgressIndicator(
            value:
                value.totalBytesToDownload > 0 ? value.downloadFraction : null,
            minHeight: 10,
            borderRadius: BorderRadius.circular(6),
            color: AppColors.mosque,
            backgroundColor: AppColors.mist,
          ),
          const SizedBox(height: 8),
          if (value.totalBytesToDownload > 0)
            Text(
              '$percent٪ · ${formatUpdateSize(value.bytesDownloaded)} '
              'من ${formatUpdateSize(value.totalBytesToDownload)}',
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

/// فحص Google Play صامت عند فتح التطبيق: يلغي أي فحص
/// ذاتي مجدول من بناء سابق، ويعرض لوحاً إن كان تحديث
/// منزلاً جاهزاً أو جارياً، أو إصداراً أحدث في Play لم
/// يؤجله المستخدم وحانت مهلته. صامت تماماً عند عدم
/// وجود جديد أو تعذر Play أو قبل رفعه إليه، فلا يعطل
/// إقلاعاً ولا يوعد بتحديث ذاتي خارج Play.
Future<void> maybeShowAppUpdatePrompt(
  BuildContext context, {
  AppUpdateService? service,
  AppUpdatePlatform? platform,
}) async {
  if (_promptShowing) {
    return;
  }
  final AppUpdateService svc = service ?? AppUpdateService();
  final AppUpdatePlatform plt = platform ?? AppUpdatePlatform();
  unawaited(plt.cancelLegacySelfUpdate());
  try {
    final PlayUpdateState state = await plt.checkPlayUpdate();
    final bool actionable = state.downloaded ||
        state.availability == PlayUpdateAvailability.inProgress;
    if (!actionable && !state.updateAvailable) {
      return;
    }
    if (!actionable) {
      if (!await svc.shouldAutoCheck()) {
        return;
      }
      if (await svc.isDismissed(state.availableVersionCode)) {
        return;
      }
      await svc.markChecked();
    }
    if (!context.mounted || _promptShowing) {
      return;
    }
    await _showUpdateSheet(
      context,
      service: svc,
      platform: plt,
      initialState: state,
    );
  } on Object {
    // الفحص التلقائي صامت تماماً عند أي تعذر.
    _promptShowing = false;
  }
}

/// لوح التحديث من الأسفل كما يعرض عند الفتح ومن إشعار
/// ميزة قادمة معاً؛ واحد في كل مرة فلا لوحان مكدسان.
Future<void> _showUpdateSheet(
  BuildContext context, {
  required AppUpdateService service,
  required AppUpdatePlatform platform,
  PlayUpdateState? initialState,
  bool checkOnOpen = false,
}) async {
  if (_promptShowing || !context.mounted) {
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
            service: service,
            platform: platform,
            initialState: initialState,
            isPrompt: true,
            checkOnOpen: checkOnOpen,
          ),
        );
      },
    );
  } finally {
    _promptShowing = false;
  }
}

/// فتح قسم التحديث مباشرة من ضغط إشعار ميزة قادمة:
/// لوح التحديث نفسه يفحص Google Play فوراً فيعرض
/// الميزة وحالة تحديثها، بلا فتح GitHub أو متجر أو
/// متصفح وبلا بحث في الإعدادات. يفتح ولو أجّل
/// المستخدم هذا الإصدار من قبل، لأنه ضغط الإشعار الآن.
Future<void> showAppUpdateSheet(
  BuildContext context, {
  AppUpdateService? service,
  AppUpdatePlatform? platform,
}) async {
  await _showUpdateSheet(
    context,
    service: service ?? AppUpdateService(),
    platform: platform ?? AppUpdatePlatform(),
    checkOnOpen: true,
  );
}
