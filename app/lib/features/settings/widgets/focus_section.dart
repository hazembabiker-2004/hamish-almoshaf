import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/focus/focus.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/settings/deferred_load.dart';

/// وضع التركيز الصارم الحقيقي بالتصميم المعتمد: مدة مختارة،
/// تطبيقات الجهاز الحقيقية تختار منها ما يحجب، وبدء عبر
/// [FocusController] بأذونات واحداً واحداً عند أول ضغط على
/// البدء فقط، لا عند فتح الإعدادات. المكالمات والطوارئ
/// والمنبهات والمواقيت لا تحجب أبداً وتظهر معطلة بشرحها،
/// ولا وعد بقفل مطلق: جهازك وإعداداته بيدك دائماً.
class FocusSection extends StatefulWidget {
  const FocusSection({super.key, this.controller, this.deferLoad = false});

  /// متحكم التركيز؛ بلا تمرير ينشأ على القناة الأصلية،
  /// ويحقن في الاختبارات بمنصة وهمية.
  final FocusController? controller;

  /// تأجيل التحميل حتى تستقر حركة فتح القسم المطوي في
  /// الإعدادات؛ بلا تأجيل عند عرض القسم وحده مباشرة.
  final bool deferLoad;

  /// مسح قائمة التطبيقات المخزنة؛ للاختبارات حتى لا تتسرب
  /// قائمة منصة وهمية إلى اختبار آخر.
  @visibleForTesting
  static void debugClearAppsCache() {
    _FocusSectionState._cachedApps = null;
    _FocusSectionState._cachedAt = null;
  }

  @override
  State<FocusSection> createState() => _FocusSectionState();
}

class _FocusSectionState extends State<FocusSection>
    with WidgetsBindingObserver {
  /// قائمة تطبيقات الجهاز مخزنة لعمر العملية: قراءتها الأصلية
  /// أثقل عمل في الإعدادات كلها (استعلام مشغّل وفحص «لا يحجب
  /// أبداً» لكل تطبيق على خيط أندرويد الرئيسي)، فلا تعاد عند
  /// كل طي وفتح ولا عند كل دخول للإعدادات. تنتهي بعد خمس
  /// دقائق أو عند إعادة القراءة الصريحة بعد تعذر.
  static List<FocusAppInfo>? _cachedApps;
  static DateTime? _cachedAt;

  static bool get _cacheFresh =>
      _cachedApps != null &&
      _cachedAt != null &&
      DateTime.now().difference(_cachedAt!) < const Duration(minutes: 5);

  late final FocusController _controller =
      widget.controller ?? FocusController(MethodChannelFocusPlatform());

  int _minutes = 30;
  bool _doNotDisturb = true;
  List<FocusAppInfo>? _apps;
  final Set<String> _blocked = <String>{};
  String _query = '';
  final TextEditingController _searchController = TextEditingController();
  FocusSessionStatus _session = FocusSessionStatus.inactive;
  FocusPermissionStep? _step;
  bool _flowActive = false;
  bool _awaitingSettings = false;
  bool _busy = false;
  String? _note;
  Timer? _timer;

  /// تأجيل القراءة الأصلية حتى تستقر حركة فتح القسم،
  /// بالأداة الموحدة نفسها لبقية أقسام الإعدادات.
  final DeferredSectionLoad _deferred = DeferredSectionLoad();

  /// مؤقت تهدئة بحث التطبيقات حتى لا يعاد بناء القائمة مع كل حرف.
  Timer? _searchDebounce;

  /// قراءة جارية الآن؛ ضغطات متكررة لا تطلق قراءات متوازية.
  bool _loading = false;

  bool get _running => _session.active;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // لا قراءة أصلية عند البناء أبداً: القسم يبنى عند أول فتحه
    // فقط، والقراءة الثقيلة تؤجل حتى تستقر حركة الفتح كلها
    // فلا تجمد الحركة ولا التطبيق معها. قائمة مخزنة حديثة
    // تعرض فوراً بلا أي عبور أصلي. ولا إذن يطلب هنا أبداً؛
    // الأذونات عند أول ضغط على البدء وحده.
    if (_cacheFresh) {
      _apps = _cachedApps;
    }
    if (widget.deferLoad) {
      _deferred.schedule(() => mounted, _load);
    } else {
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _deferred.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      return;
    }
    if (_flowActive && _awaitingSettings) {
      // عودة من صفحة إذن: الخطوة التالية واحداً واحداً، أو
      // البدء إن اكتمل المطلوب.
      _awaitingSettings = false;
      unawaited(_advanceFlow());
    } else if (_running) {
      unawaited(_reloadSession());
    }
  }

  /// قراءة حالة الجلسة ثم قائمة التطبيقات، محروسة كلها:
  /// لا قراءتان متوازيتان، ومهلة لكل عبور أصلي حتى لا تعلق
  /// الواجهة على قناة صامتة، وقائمة مخزنة حديثة تغني عن
  /// العبور الثقيل كله. الحالة أولاً لأنها خفيفة وتظهر
  /// الجلسة الجارية فوراً، والقائمة بعدها وحدها.
  Future<void> _load({bool forceApps = false}) async {
    if (_loading) {
      return;
    }
    _loading = true;
    try {
      try {
        final FocusSessionStatus session =
            await _controller.status().timeout(const Duration(seconds: 4));
        if (mounted) {
          setState(() {
            _session = session;
            if (session.active) {
              _blocked
                ..clear()
                ..addAll(session.blockedPackages);
            }
          });
          _syncTimer();
        }
      } on Object {
        // حالة الجلسة تعذر قراءتها الآن؛ القائمة تكمل وحدها.
      }
      if (!forceApps && _cacheFresh) {
        if (mounted && _apps == null) {
          setState(() => _apps = _cachedApps);
        }
        return;
      }
      final List<FocusAppInfo> apps = List<FocusAppInfo>.of(
        await _controller.launchableApps().timeout(const Duration(seconds: 10)),
      );
      apps.sort((FocusAppInfo a, FocusAppInfo b) {
        if (a.neverBlocked != b.neverBlocked) {
          return a.neverBlocked ? 1 : -1;
        }
        return a.label.compareTo(b.label);
      });
      _cachedApps = List<FocusAppInfo>.unmodifiable(apps);
      _cachedAt = DateTime.now();
      if (!mounted) {
        return;
      }
      setState(() {
        _apps = _cachedApps;
        _note = null;
      });
    } on TimeoutException {
      if (mounted) {
        setState(() {
          _apps ??= const <FocusAppInfo>[];
          _note = 'طالت قراءة تطبيقات جهازك فأوقفناها حتى لا '
              'يعلق التطبيق؛ أعد القراءة متى شئت.';
        });
      }
    } on FocusException catch (error) {
      if (mounted) {
        setState(() {
          _apps ??= const <FocusAppInfo>[];
          _note = error.messageAr;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _apps ??= const <FocusAppInfo>[];
          _note = 'تعذر قراءة تطبيقات جهازك الآن، حاول مرة أخرى.';
        });
      }
    } finally {
      _loading = false;
    }
  }

  Future<void> _reloadSession() async {
    try {
      final FocusSessionStatus session =
          await _controller.status().timeout(const Duration(seconds: 4));
      if (mounted) {
        setState(() => _session = session);
        _syncTimer();
      }
    } on Object {
      // تبقى الحالة المعروضة كما هي حتى قراءة ناجحة.
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    if (!_running) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final int remaining =
          _session.endsAtMillis - DateTime.now().millisecondsSinceEpoch;
      if (remaining <= 0) {
        timer.cancel();
        unawaited(_reloadSession());
      } else {
        setState(() {
          _session = FocusSessionStatus(
            active: true,
            startedAtMillis: _session.startedAtMillis,
            endsAtMillis: _session.endsAtMillis,
            remainingMillis: remaining,
            blockedPackages: _session.blockedPackages,
            doNotDisturbApplied: _session.doNotDisturbApplied,
            durationMinutes: _session.durationMinutes,
          );
        });
      }
    });
  }

  /// أول ضغط على البدء: هنا فقط يبدأ مسار الأذونات واحداً واحداً.
  Future<void> _onStartPressed() async {
    if (_blocked.isEmpty) {
      setState(() {
        _note = 'اختر تطبيقاً واحداً على الأقل يجوز حجبه قبل البدء.';
      });
      return;
    }
    _controller.resetSkipped();
    _flowActive = true;
    await _advanceFlow();
  }

  /// الخطوة التالية في مسار الأذونات، أو بدء الجلسة إن اكتمل.
  Future<void> _advanceFlow() async {
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      final FocusPermissionStep? step = await _controller.prepareStart();
      if (!mounted) {
        return;
      }
      if (step != null) {
        setState(() {
          _step = step;
          _busy = false;
        });
        return;
      }
      setState(() => _step = null);
      await _startSession();
    } on FocusException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _flowActive = false;
        _step = null;
        _note = error.messageAr;
      });
    }
  }

  Future<void> _startSession() async {
    try {
      final FocusSessionStatus session = await _controller.start(
        FocusStartRequest(
          minutes: _minutes,
          blockedPackages: _blocked.toList(),
          enableDoNotDisturb: _doNotDisturb,
        ),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _session = session;
        _busy = false;
        _flowActive = false;
        _step = null;
        _note = session.active
            ? 'بدأ التركيز، وستظهر شاشة التركيز فوق التطبيقات المحجوبة.'
            : null;
      });
      _syncTimer();
    } on FocusException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _note = error.messageAr;
      });
      if (error.code == 'PERMISSION_MISSING') {
        // إذن سحب بين التحقق والبدء: نعود لمساره واحداً واحداً.
        _flowActive = true;
        await _advanceFlow();
      } else {
        _flowActive = false;
      }
    }
  }

  Future<void> _openStepSettings() async {
    final FocusPermissionStep? step = _step;
    if (step == null) {
      return;
    }
    _awaitingSettings = true;
    bool opened = false;
    try {
      opened = await _controller.openStepSettings(step);
    } on FocusException catch (error) {
      if (mounted) {
        setState(() => _note = error.messageAr);
      }
    }
    if (!opened && mounted) {
      _awaitingSettings = false;
      setState(() {
        _note = 'تعذر فتح صفحة الإذن مباشرة؛ افتحها من إعدادات '
            'هاتفك ثم عد واضغط «أكملت، تحقق وابدأ».';
      });
    }
  }

  Future<void> _skipStep() async {
    final FocusPermissionStep? step = _step;
    if (step == null || !step.canSkip) {
      return;
    }
    _controller.skipStep(step);
    await _advanceFlow();
  }

  void _cancelFlow() {
    setState(() {
      _flowActive = false;
      _awaitingSettings = false;
      _step = null;
      _busy = false;
      _note = 'ألغيت بدء التركيز، ولم يحجب أي تطبيق.';
    });
  }

  String get _remainingLabel => FocusFlow.remainingLabel(
        Duration(milliseconds: _session.remainingMillis),
      );

  List<FocusAppInfo> get _visibleApps {
    final List<FocusAppInfo> apps = _apps ?? const <FocusAppInfo>[];
    final String query = _query.trim();
    if (query.isEmpty) {
      return apps;
    }
    return apps
        .where(
          (FocusAppInfo app) =>
              app.label.contains(query) || app.packageName.contains(query),
        )
        .toList();
  }

  String _categoryAr(String category) => switch (category) {
        'social' => 'تواصل',
        'game' => 'ألعاب',
        'video' => 'فيديو وترفيه',
        'audio' => 'صوتيات',
        'image' => 'صور',
        'news' => 'أخبار',
        'maps' => 'خرائط',
        'productivity' => 'إنتاجية',
        _ => 'تطبيق',
      };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SectionTitle(
          title: 'وضع التركيز الصارم',
          subtitle: 'وقت محمي لوردك وحفظك: تحجب التطبيقات التي '
              'تختارها حتى ينتهي الوقت، والمكالمات والطوارئ '
              'والمنبهات والمواقيت لا تحجب أبداً، ولا قفل مطلق '
              'على جهازك فإعداداته بيدك دائماً.',
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'قد يظهر التطبيق المحجوب لحظة قصيرة قبل الحجب. '
            'وإذا كان في نصف الشاشة بجانب مكالمة أو منبه، '
            'فقد يبقى ظاهراً حتى يظهر وحده.',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 14,
              height: 1.6,
              fontWeight: FontWeight.w700,
              color: AppColors.goldDark,
            ),
          ),
        ),
        MarginFrame(
          marginLabel: 'التركيز',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  HamishIconView(
                    icon: HamishIcon.star,
                    size: 28,
                    color: AppColors.mosque,
                  ),
                  Text(
                    'مدة التركيز',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  for (final int minutes in FocusDurations.presetMinutes)
                    _FocusChip(
                      label: FocusDurations.labelAr(minutes),
                      selected: _minutes == minutes,
                      onTap: _running || _busy
                          ? null
                          : () => setState(() => _minutes = minutes),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'التطبيقات المشتتة التي تحجب أثناء التركيز',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              // وصول قائمة التطبيقات ينساب ارتفاعه بحركة
              // الهامش فلا يقفز القسم ولا يجمد عند ظهورها.
              AnimatedSize(
                duration:
                    HamishMotion.durationFor(context, HamishMotion.section),
                curve: HamishMotion.curve,
                alignment: AlignmentDirectional.topStart,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _appsArea(),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _blocked.isEmpty
                    ? 'لم تختر تطبيقاً للحجب بعد، اختر واحداً على الأقل قبل البدء.'
                    : 'سيحجب أثناء التركيز ${_blocked.length} '
                        '${_blocked.length == 1 ? 'تطبيق' : 'تطبيقات'} اخترتها.',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'عدم الإزعاج أثناء التركيز',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'يهدئ الإشعارات المشتتة، ويسمح دائماً '
                          'بالمكالمات والمنبهات والتذكيرات.',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            height: 1.6,
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Semantics(
                    label: 'عدم الإزعاج أثناء التركيز، '
                        '${_doNotDisturb ? 'مفعّل' : 'متوقف'}',
                    child: SizedBox(
                      width: 64,
                      height: 56,
                      child: Center(
                        child: Switch(
                          value: _doNotDisturb,
                          onChanged: _running || _busy
                              ? null
                              : (bool value) =>
                                  setState(() => _doNotDisturb = value),
                          activeThumbColor: AppColors.paper,
                          activeTrackColor: AppColors.mosque,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_step != null) ..._stepArea(_step!),
              if (_running) ...<Widget>[
                Center(
                  child: Semantics(
                    label: 'المتبقي على انتهاء التركيز نحو '
                        '${(_session.remainingMillis / 60000).ceil()} دقيقة',
                    child: ExcludeSemantics(
                      child: Text(
                        _remainingLabel,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 46,
                          fontWeight: FontWeight.w800,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                    ),
                  ),
                ),
                Center(
                  child: Text(
                    'التركيز يعمل الآن، والحجب مستمر حتى ينتهي '
                    'وقته وحده فلا زر ينهيه قبل ذلك. المكالمات '
                    'والطوارئ والمنبهات ومواقيت الصلاة تعمل '
                    'كالعادة دائماً.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.7,
                      color: AppColors.goldDark,
                    ),
                  ),
                ),
              ] else if (_step == null) ...<Widget>[
                Text(
                  'التزامك: بمجرد أن تبدأ يستمر حجب التطبيقات '
                  'المختارة ${FocusDurations.labelAr(_minutes)} '
                  'حتى ينتهي الوقت وحده، ولا يوجد زر إنهاء '
                  'مبكر داخل التطبيق. اختر مدتك وتطبيقاتك '
                  'بعناية قبل البدء، والمكالمات والطوارئ '
                  'والمنبهات ومواقيت الصلاة لا تحجب أبداً.',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.7,
                    color: AppColors.goldDark,
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: FilledButton(
                    onPressed: _busy || _blocked.isEmpty
                        ? null
                        : () => unawaited(_onStartPressed()),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.mosque,
                      foregroundColor: AppColors.paper,
                      textStyle: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: Text(
                        'ابدأ التركيز ${FocusDurations.labelAr(_minutes)}'),
                  ),
                ),
              ],
              if (_note != null) ...<Widget>[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _note!,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.7,
                      color: AppColors.goldDark,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _appsArea() {
    final List<FocusAppInfo>? apps = _apps;
    if (apps == null) {
      return <Widget>[
        Text(
          'لحظة هادئة… جارٍ قراءة تطبيقات جهازك.',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 15,
            fontWeight: FontWeight.w700,
            height: 1.7,
            color: AppColors.ink,
          ),
        ),
      ];
    }
    if (apps.isEmpty) {
      return <Widget>[
        OutlinedButton(
          onPressed: () => unawaited(_load(forceApps: true)),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(56, 56),
            foregroundColor: AppColors.mosque,
            side: BorderSide(color: AppColors.mosque, width: 1.4),
            textStyle: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          child: const Text('إعادة قراءة تطبيقات الجهاز'),
        ),
      ];
    }
    final List<FocusAppInfo> visible = _visibleApps;
    return <Widget>[
      TextField(
        controller: _searchController,
        onChanged: (String value) {
          // تهدئة قصيرة: القائمة تعاد تصفيتها بعد سكون الكتابة
          // لا مع كل حرف، فتبقى الكتابة والتمرير سلسين.
          _searchDebounce?.cancel();
          _searchDebounce = Timer(const Duration(milliseconds: 180), () {
            if (mounted) {
              setState(() => _query = value);
            }
          });
        },
        textInputAction: TextInputAction.search,
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 16,
          color: AppColors.ink,
        ),
        decoration: InputDecoration(
          labelText: 'بحث في التطبيقات',
          hintText: 'ابحث عن تطبيق باسمه',
          hintStyle: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 15,
            color: AppColors.goldDark,
          ),
          prefixIcon: HamishIconView(
            icon: HamishIcon.search,
            size: 24,
            color: AppColors.mosque,
          ),
          filled: true,
          fillColor: AppColors.paperWarm,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.gold),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.gold),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.mosque, width: 1.6),
          ),
        ),
      ),
      const SizedBox(height: 10),
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: OutlinedButton(
          onPressed: _query.trim().isEmpty
              ? null
              : () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
          child: const Text('امسح بحث التطبيقات'),
        ),
      ),
      const SizedBox(height: 10),
      Semantics(
        liveRegion: true,
        child: Text(
          'التطبيقات المطابقة الآن ${visible.length} تطبيقاً.',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.goldDark,
          ),
        ),
      ),
      const SizedBox(height: 10),
      // عمود لا قائمة تمرير داخلية: إطار الهامش بارتفاع جوهري
      // لا يحتمل viewport منكمشاً، وصفحة الإعدادات تمرر الكل.
      // يعرض أول ثلاثين مطابقاً والبحث يضيّق بقية التطبيقات.
      if (visible.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            'لا تطبيق يطابق بحثك.',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.goldDark,
            ),
          ),
        )
      else ...<Widget>[
        for (final FocusAppInfo app in visible.take(30))
          _BlockedRow(
            label: app.label,
            detail: app.neverBlocked
                ? (app.neverBlockReasonAr ?? 'لا يحجب أبداً')
                : _categoryAr(app.category),
            blocked: _blocked.contains(app.packageName),
            neverBlocked: app.neverBlocked,
            onTap: _running || _busy || app.neverBlocked
                ? null
                : () => setState(() {
                      if (_blocked.contains(app.packageName)) {
                        _blocked.remove(app.packageName);
                      } else {
                        _blocked.add(app.packageName);
                      }
                    }),
          ),
        if (visible.length > 30)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'يعرض أول ٣٠ تطبيقاً من ${visible.length}؛ '
              'ابحث باسم التطبيق لتضييق القائمة.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.6,
                color: AppColors.goldDark,
              ),
            ),
          ),
      ],
    ];
  }

  /// بطاقة خطوة إذن واحدة: شرحها قبل طلبها، وطريقها المباشر،
  /// وتخطيها إن كانت اختيارية، وإلغاء المسار كله.
  List<Widget> _stepArea(FocusPermissionStep step) {
    final FocusPermission permission = step.permission;
    return <Widget>[
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.paperWarm,
          border: Border.all(color: AppColors.gold, width: 1.4),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'إذن ${permission.titleAr} — بقي ${step.totalMissing} '
              '${step.totalMissing == 1 ? 'إذن' : 'أذونات'}، '
              'واحداً واحداً',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
                height: 1.6,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              permission.explanationAr,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                height: 1.7,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              permission.isRequired
                  ? 'هذا الإذن إلزامي للحجب، وبدونه لا يبدأ التركيز.'
                  : 'هذا الإذن اختياري، ويعمل الحجب بدونه إن تخطيته.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.6,
                color: AppColors.goldDark,
              ),
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: FilledButton(
                onPressed: _busy ? null : () => unawaited(_openStepSettings()),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.mosque,
                  foregroundColor: AppColors.paper,
                  textStyle: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: Text(permission.settingsButtonAr),
              ),
            ),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: OutlinedButton(
                onPressed: _busy ? null : () => unawaited(_advanceFlow()),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.mosque,
                  side: BorderSide(color: AppColors.mosque, width: 1.4),
                  textStyle: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: const Text('أكملت، تحقق وابدأ'),
              ),
            ),
            if (step.canSkip) ...<Widget>[
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: TextButton(
                  onPressed: _busy ? null : () => unawaited(_skipStep()),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.goldDark,
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('تخطَّ هذا الإذن وابدأ بدونه'),
                ),
              ),
            ],
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: TextButton(
                onPressed: _busy ? null : _cancelFlow,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.clay,
                  textStyle: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: const Text('إلغاء بدء التركيز'),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
    ];
  }
}

class _FocusChip extends StatelessWidget {
  const _FocusChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56, minWidth: 104),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: selected ? AppColors.mosque : AppColors.paperWarm,
              border: Border.all(
                color: selected ? AppColors.mosqueDark : AppColors.goldDark,
                width: 1.2,
              ),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (selected) ...<Widget>[
                  HamishIconView(
                    icon: HamishIcon.check,
                    size: 20,
                    color: AppColors.paper,
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? AppColors.paper : AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BlockedRow extends StatelessWidget {
  const _BlockedRow({
    required this.label,
    required this.detail,
    required this.blocked,
    required this.neverBlocked,
    required this.onTap,
  });

  final String label;
  final String detail;
  final bool blocked;
  final bool neverBlocked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: blocked,
      enabled: onTap != null,
      label: neverBlocked
          ? '$label، $detail، لا يحجب أبداً'
          : onTap == null
              ? '$label، ${blocked ? 'محجوب' : 'غير محجوب'}، '
                  'لا يغيّر أثناء التركيز'
              : blocked
                  ? '$label، محجوب أثناء التركيز'
                  : '$label، غير محجوب',
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: blocked ? AppColors.mist : AppColors.paperWarm,
              border: Border.all(
                color: blocked ? AppColors.mosque : AppColors.gold,
                width: blocked ? 1.6 : 1.2,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: <Widget>[
                HamishIconView(
                  icon: blocked ? HamishIcon.check : HamishIcon.star,
                  size: 26,
                  color: blocked ? AppColors.mosque : AppColors.goldDark,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        label,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: neverBlocked
                              ? AppColors.ink.withValues(alpha: 0.72)
                              : AppColors.ink,
                        ),
                      ),
                      Text(
                        detail,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: Text(
                    neverBlocked
                        ? 'لا يحجب أبداً'
                        : blocked
                            ? 'محجوب'
                            : 'غير محجوب',
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.goldDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
