import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/data.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/page_loading.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_binding.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_screen.dart';
import 'package:hamish_almushaf/features/home/today_screen.dart';
import 'package:hamish_almushaf/features/intro/intro_screen.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_screen.dart';
import 'package:hamish_almushaf/features/prayer/prayer_binding.dart';
import 'package:hamish_almushaf/features/prayer/prayer_screen.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/reciters_screen.dart';
import 'package:hamish_almushaf/features/settings/settings_screen.dart';
import 'package:hamish_almushaf/features/shell/bottom_doors.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// هيكل «هامش المصحف»: يبدأ بالإنترو، ثم خمسة أبواب سفلية ثابتة
/// (اليوم، المصحف، القراء، الأذكار، المواقيت)، وLoading أساسي قصير
/// هادئ عند فتح كل صفحة، ودخول متدرج سلس، وذاكرة تنقل تحفظ حالة كل
/// صفحة وموضعها، والإعدادات صفحة فوق الأبواب بزر رجوع.
///
/// الإنترو كامل أول مرة ومختصر بعدها، والحالة محفوظة دائماً عبر
/// shared_preferences التي وفرها عماد البنية. إن تعذرت القراءة لأي سبب
/// رجعنا إلى ذاكرة الجلسة ([_introSeenInSession]) دون أن يتعطل البدء.
class HamishShell extends StatefulWidget {
  const HamishShell({super.key});

  @override
  State<HamishShell> createState() => _HamishShellState();
}

class _HamishShellState extends State<HamishShell> {
  /// هل عُرض الإنترو الكامل في هذه الجلسة؟ انظر توثيق [HamishShell].
  static bool _introSeenInSession = false;

  static const String _introSeenKey = 'hamish_intro_seen';

  bool _introDone = false;

  /// مستودعا بيانات المصحف والمستخدم ينشآن مرة واحدة لعمر الهيكل.
  late final QuranRepository _quranRepository = SqliteQuranRepository.app();
  late final UserRepository _userRepository = SqliteUserRepository.app();
  late final AdhkarRepository _adhkarRepository = createAdhkarRepository();
  late final CitiesRepository _citiesRepository = createCitiesRepository();

  /// محوّل صوت القراء إلى محرك الصوت والتنزيل، واحد لعمر الهيكل
  /// فتبقى حالة المشغل الواحدة حية عبر الأبواب.
  late final CoreReciterAudioGateway _reciterAudioGateway =
      CoreReciterAudioGateway();

  /// null حتى تُقرأ حالة الإنترو المحفوظة؛ عندها يبدأ الإنترو فوراً.
  bool? _fullIntro;

  @override
  void initState() {
    super.initState();
    _resolveIntro();
  }

  Future<void> _resolveIntro() async {
    bool seen = _introSeenInSession;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(milliseconds: 300));
      seen = prefs.getBool(_introSeenKey) ?? seen;
    } on Object {
      // ذاكرة الجلسة بديل كافٍ؛ لا يتعطل بدء التطبيق أبداً.
    }
    if (mounted) {
      setState(() => _fullIntro = !seen);
    }
  }

  int _index = 0;
  bool _settingsOpen = false;

  /// اسم الصفحة الجاري فتحها أثناء Loading، وnull عند غيابه.
  String? _loadingName;

  /// سجل الأبواب المزارة لزر الرجوع في النظام.
  final List<int> _history = <int>[];

  /// عدّاد دخول لكل باب ليعيد الدخول المتدرج دون فقد ذاكرة الصفحة.
  final List<int> _entryTokens = List<int>.filled(hamishDoors.length, 0);
  int _settingsEntryToken = 0;

  final List<Timer> _timers = <Timer>[];

  /// جيل التنقل الحالي: ضغط سريع متتابع على الأبواب لا يفتح صفحات
  /// وسيطة، فلا يطبق إلا آخر طلب وذاكرة الرجوع تبقى صادقة.
  int _navGeneration = 0;

  @override
  void dispose() {
    for (final Timer timer in _timers) {
      timer.cancel();
    }
    _reciterAudioGateway.dispose();
    super.dispose();
  }

  void _after(Duration delay, VoidCallback action) {
    _timers.add(Timer(delay, () {
      if (mounted) {
        action();
      }
    }));
  }

  void _finishIntro() {
    _introSeenInSession = true;
    unawaited(_rememberIntroSeen());
    if (mounted) {
      setState(() => _introDone = true);
    }
  }

  Future<void> _rememberIntroSeen() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(milliseconds: 300));
      await prefs.setBool(_introSeenKey, true);
    } on Object {
      // الحفظ الدائم تعذر هذه المرة؛ ذاكرة الجلسة تحمل الحالة.
    }
  }

  /// فتح صفحة بـLoading أساسي قصير: تتبدل الصفحة تحت الغطاء ثم ينكشف
  /// دخولها المتدرج. مع تقليل الحركة يقصر الغطاء إلى لحظة ثابتة.
  void _openWithLoading(String loadingName, VoidCallback apply) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final int generation = ++_navGeneration;
    setState(() => _loadingName = loadingName);
    _after(
      Duration(milliseconds: reduceMotion ? 60 : 220),
      () {
        if (generation == _navGeneration) setState(apply);
      },
    );
    _after(
      Duration(milliseconds: reduceMotion ? 260 : 680),
      () {
        if (generation == _navGeneration) {
          setState(() => _loadingName = null);
        }
      },
    );
  }

  void _selectDoor(int index, {bool recordHistory = true}) {
    if (index == _index && !_settingsOpen) {
      return;
    }
    if (recordHistory && index != _index) {
      _history.add(_index);
    }
    _openWithLoading(hamishDoors[index].loadingName, () {
      _index = index;
      _settingsOpen = false;
      _entryTokens[index]++;
    });
  }

  void _openSettings() {
    if (_settingsOpen) {
      return;
    }
    _openWithLoading('الإعدادات', () {
      _settingsOpen = true;
      _settingsEntryToken++;
    });
  }

  void _closeSettings() {
    if (!_settingsOpen) {
      return;
    }
    _openWithLoading(hamishDoors[_index].loadingName, () {
      _settingsOpen = false;
      _entryTokens[_index]++;
    });
  }

  void _onSystemBack() {
    if (_settingsOpen) {
      _closeSettings();
    } else if (_history.isNotEmpty) {
      _selectDoor(_history.removeLast(), recordHistory: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_introDone) {
      final bool? full = _fullIntro;
      return Scaffold(
        backgroundColor: AppColors.paper,
        body: full == null
            ? const Center(child: HamishStar(progress: 0, size: 120))
            : IntroScreen(full: full, onFinished: _finishIntro),
      );
    }
    final bool canPop = !_settingsOpen && _history.isEmpty;
    return PopScope<void>(
      canPop: canPop,
      onPopInvokedWithResult: (bool didPop, void result) {
        if (!didPop) {
          _onSystemBack();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.paper,
        body: Stack(
          children: <Widget>[
            SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: _pages(),
                ),
              ),
            ),
            if (_loadingName != null)
              Positioned.fill(child: PageLoading(pageName: _loadingName!)),
          ],
        ),
        bottomNavigationBar: BottomDoors(
          // أثناء الإعدادات لا باب مفتوحاً، فلا يوحي التمييز بغير ذلك.
          selectedIndex: _settingsOpen ? -1 : _index,
          onSelect: _selectDoor,
        ),
      ),
    );
  }

  /// الصفحات الخمس حية في الذاكرة بذاكرة تنقل كاملة، والمخفية منها
  /// محجوبة عن اللمس وقارئ الشاشة، والإعدادات فوقها عند فتحها.
  Widget _pages() {
    final List<Widget> pages = <Widget>[
      TodayScreen(
        onOpenReciters: () => _selectDoor(2),
        onOpenSettings: _openSettings,
      ),
      MushafScreen(
        repository: _quranRepository,
        userRepository: _userRepository,
      ),
      RecitersScreen(audioGateway: _reciterAudioGateway),
      AdhkarScreen(repository: _adhkarRepository),
      PrayerScreen(citiesRepository: _citiesRepository),
    ];
    return Stack(
      children: <Widget>[
        for (int i = 0; i < pages.length; i++)
          Positioned.fill(
            child: Offstage(
              offstage: _settingsOpen || i != _index,
              child: TickerMode(
                enabled: !_settingsOpen && i == _index,
                child: _entered(i, pages[i]),
              ),
            ),
          ),
        if (_settingsOpen)
          Positioned.fill(
            child: ColoredBox(
              color: AppColors.paper,
              child: _PageEntry(
                entryToken: _settingsEntryToken,
                child: SettingsScreen(
                  onBack: _closeSettings,
                  repository: _quranRepository,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _entered(int index, Widget page) {
    return _PageEntry(entryToken: _entryTokens[index], child: page);
  }
}

/// دخول متدرج سلس عند فتح الصفحة: تلاشٍ وصعود خفيف، يعاد عند تغير
/// [entryToken] دون إعادة بناء حالة الصفحة أو فقد موضع تمريرها.
/// مع تقليل الحركة لا حركة إطلاقاً.
class _PageEntry extends StatefulWidget {
  const _PageEntry({required this.entryToken, required this.child});

  final int entryToken;
  final Widget child;

  @override
  State<_PageEntry> createState() => _PageEntryState();
}

class _PageEntryState extends State<_PageEntry>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );

  @override
  void didUpdateWidget(_PageEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entryToken != widget.entryToken &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final double t = Curves.easeOutCubic.transform(_controller.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - t)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
