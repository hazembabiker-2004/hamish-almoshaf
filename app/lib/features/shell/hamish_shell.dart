import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/backup/backup.dart' show BackupService;
import 'package:hamish_almushaf/core/data/data.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart'
    show SharedPreferencesWirdRepository;
import 'package:hamish_almushaf/core/diagnostics/crash_log.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widgets.dart';
import 'package:hamish_almushaf/core/notifications/notifications.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/core/widgets/page_loading.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_binding.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_screen.dart';
import 'package:hamish_almushaf/features/backup/backup_screen.dart';
import 'package:hamish_almushaf/features/calendar/calendar_screen.dart';
import 'package:hamish_almushaf/features/first_open/first_open_permissions.dart';
import 'package:hamish_almushaf/features/home/today_screen.dart';
import 'package:hamish_almushaf/features/intro/intro_screen.dart';
import 'package:hamish_almushaf/features/lectures/lectures_screen.dart';
import 'package:hamish_almushaf/features/lectures/lectures_sync.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_screen.dart';
import 'package:hamish_almushaf/features/names_duas/names_duas_screen.dart';
import 'package:hamish_almushaf/features/prayer/prayer_binding.dart';
import 'package:hamish_almushaf/features/prayer/prayer_screen.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_repository.dart'
    show SharedPreferencesRamadanRepository;
import 'package:hamish_almushaf/features/ramadan/ramadan_widget_data.dart'
    show collectRamadanWidgetValues;
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/reciters_screen.dart';
import 'package:hamish_almushaf/features/reciters/widgets/player_bar.dart';
import 'package:hamish_almushaf/features/settings/settings_screen.dart';
import 'package:hamish_almushaf/features/shell/bottom_doors.dart';
import 'package:hamish_almushaf/features/shell/page_scroll_scope.dart';
import 'package:hamish_almushaf/features/shell/player_inset.dart';
import 'package:hamish_almushaf/features/wird/wird_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

export 'package:hamish_almushaf/features/shell/page_scroll_scope.dart'
    show HamishPageScrollScope;
export 'package:hamish_almushaf/features/shell/player_inset.dart'
    show HamishPlayerInset;

/// هيكل «هامش المصحف»: يبدأ بالإنترو، ثم خمسة أبواب سفلية ثابتة
/// (اليوم، المصحف، القراء، الأذكار، المواقيت)، وLoading أساسي قصير
/// هادئ عند فتح كل صفحة، ودخول متدرج سلس، وذاكرة تنقل تحفظ حالة كل
/// صفحة وموضعها، والإعدادات والورد والختمة والحفظ والأسماء
/// والأدعية والتقويم والنسخ الاحتياطي صفحات فوق الأبواب بزر
/// رجوع مكتوب، بلا كسر الأبواب الخمسة. المشغل السفلي يحجز
/// مساحته خارج الجسم مع خلوص سفلي ديناميكي حول كل صفحة عند
/// ظهوره فلا يقص محتوى أبداً ([HamishPlayerInset])، وضغط
/// الباب المفتوح يعيد صفحته لأعلاها. عند فتح التطبيق يجدد أفق الإشعارات المحلية
/// وبيانات ودجتات الشاشة الرئيسية بلا طلب أي إذن، ويوجه قسم فتح
/// الودجت (hamish_section) إلى بابه بعد الإنترو.
///
/// الإنترو كامل أول مرة ومختصر بعدها، والحالة محفوظة دائماً عبر
/// shared_preferences التي وفرها عماد البنية. إن تعذرت القراءة لأي سبب
/// رجعنا إلى ذاكرة الجلسة ([_introSeenInSession]) دون أن يتعطل البدء.
/// بعد إنترو أول مرة مباشرة تطلب أذونات التطبيق كلها واحداً
/// واحداً بكلمات بسيطة ([showFirstOpenPermissions])، بلا حجب
/// «اليوم» ولا التهيئات الخلفية وبلا كسر بدء عند أي تعذر.
class HamishShell extends StatefulWidget {
  const HamishShell({super.key, this.previousCrash});

  /// وصف خروج التشغيل السابق قبل استقراره إن حدث؛ يعرض مرة
  /// واحدة ببساطة فوق «اليوم» ويغلقه المستخدم.
  final PreviousCrash? previousCrash;

  @override
  State<HamishShell> createState() => _HamishShellState();
}

class _HamishShellState extends State<HamishShell> {
  /// هل عُرض الإنترو الكامل في هذه الجلسة؟ انظر توثيق [HamishShell].
  static bool _introSeenInSession = false;

  static const String _introSeenKey = 'hamish_intro_seen';

  bool _introDone = false;

  /// الأبواب التي بنيت فعلاً: «اليوم» أولاً وحدها عند الإقلاع،
  /// وبقية الأبواب تبنى عند أول فتح لها فلا يحمل الإقلاع
  /// المصحف والقراء والأذكار والمواقيت دفعة واحدة. ما بني
  /// يبقى حياً بذاكرته كما كان.
  final Set<int> _visitedDoors = <int>{0};

  bool _crashNoticeDismissed = false;
  bool _backgroundStarted = false;

  /// مستودعا بيانات المصحف والمستخدم ينشآن مرة واحدة لعمر الهيكل.
  late final QuranRepository _quranRepository = SqliteQuranRepository.app();
  late final UserRepository _userRepository = SqliteUserRepository.app();
  late final AdhkarRepository _adhkarRepository = createAdhkarRepository();
  late final CitiesRepository _citiesRepository = createCitiesRepository();

  /// محوّل صوت القراء إلى محرك الصوت والتنزيل، واحد لعمر الهيكل
  /// فتبقى حالة المشغل الواحدة حية عبر الأبواب.
  late final CoreReciterAudioGateway _reciterAudioGateway =
      CoreReciterAudioGateway();

  /// خدمتا الدمج عند فتح التطبيق: تجديد أفق الإشعارات المحلية
  /// وكتابة بيانات الودجتات السبعة وبث تحديثها، بلا طلب إذن.
  late final NotificationsService _notificationsService =
      NotificationsService();
  late final HomeWidgetDataService _homeWidgetDataService =
      HomeWidgetDataService(
    citiesRepository: _citiesRepository,
    quranRepository: _quranRepository,
    userRepository: _userRepository,
    adhkarRepository: _adhkarRepository,
    extraCollector: () =>
        collectRamadanWidgetValues(citiesRepository: _citiesRepository),
  );
  final AppSectionReceiver _sectionReceiver = AppSectionReceiver();

  /// قسم فتح من ودجت وصل قبل انتهاء الإنترو، يطبق بعده فوراً.
  AppSection? _pendingSection;

  /// هدف إشعار محاضرة جديدة وصل قبل انتهاء الإنترو.
  LectureNotificationTarget? _pendingLectureTarget;

  /// هدف محاضرة الإشعار الحالي وعدّاد وصوله، يمرران
  /// لشاشة المحاضرات فتفتح مكان المحاضرة بعينها.
  LectureNotificationTarget? _lectureTarget;
  int _lectureTargetToken = 0;

  /// null حتى تُقرأ حالة الإنترو المحفوظة؛ عندها يبدأ الإنترو فوراً.
  bool? _fullIntro;

  @override
  void initState() {
    super.initState();
    // إقلاع متدرج 0.1.4: لا تهيئة خلفية مع أول إطار أبداً.
    // حالة الإنترو وحدها تقرأ بمهلة قصيرة، وقسم الودجت
    // والإشعارات والودجتات وقاعدة البذرة كلها بعد ظهور
    // «اليوم» واستقرارها، خطوة خطوة بمهلات وبدائل.
    _resolveIntro();
    _sectionReceiver.listen(
      _routeSection,
      onLectureTarget: _routeLectureTarget,
    );
  }

  /// قسم الفتح الابتدائي من نقر ودجت والتطبيق مغلق.
  /// مهلة محروسة بمؤقت الهيكل نفسه فيلغى عند التخلص منه،
  /// وبديلها قيمة آمنة عند انقضائها أو تعذر الخطوة.
  Future<T> _guarded<T>(
    Future<T> future,
    Duration timeout,
    T fallback,
  ) {
    final Completer<T> completer = Completer<T>();
    final Timer timer = Timer(timeout, () {
      if (!completer.isCompleted) {
        completer.complete(fallback);
      }
    });
    _timers.add(timer);
    unawaited(
      future.then(
        (T value) {
          timer.cancel();
          if (!completer.isCompleted) {
            completer.complete(value);
          }
        },
        onError: (Object _) {
          timer.cancel();
          if (!completer.isCompleted) {
            completer.complete(fallback);
          }
        },
      ),
    );
    return completer.future;
  }

  Future<void> _readInitialSection() async {
    try {
      // هدف إشعار محاضرة بعينها أولاً: يفتح مكانها مباشرة
      // ولا يكتفي بقسم المحاضرات.
      final LectureNotificationTarget? target =
          await _guarded<LectureNotificationTarget?>(
        _sectionReceiver.initialLectureTarget(),
        const Duration(seconds: 3),
        null,
      );
      if (target != null && mounted) {
        _routeLectureTarget(target);
        return;
      }
      final AppSection? section = await _guarded<AppSection?>(
        _sectionReceiver.initialSection(),
        const Duration(seconds: 3),
        null,
      );
      if (section != null && mounted) {
        _routeSection(section);
      }
    } on Object {
      // قسم الودجت ينتظر فتحاً تالياً؛ «اليوم» ظاهرة أصلاً.
    }
  }

  /// التهيئات الخلفية بعد «اليوم»: تبدأ مرة واحدة بعد مهلة
  /// استقرار قصيرة، وتسير خطوة خطوة لا دفعة واحدة، وكل
  /// خطوة محروسة بمهلة وبديل فتعذر أي منها لا يخرج التطبيق.
  /// عند اكتمالها أو انقضاء سقفها الكلي يعلّم الإقلاع مستقراً
  /// في سجل الانهيار المحلي.
  void _startBackgroundAfterToday() {
    if (_backgroundStarted) {
      return;
    }
    _backgroundStarted = true;
    CrashLog.shared.markStage(StartupStage.todayShown);
    _after(const Duration(milliseconds: 900), () {
      unawaited(_runBackgroundStages());
    });
    // سقف كلي: إن طالت خطوة ما بقي الإقلاع مستقراً في السجل
    // ما دامت «اليوم» ظاهرة والمستخدم يتصفح.
    _after(const Duration(seconds: 20), () {
      CrashLog.shared.markStage(StartupStage.stable);
    });
  }

  Future<void> _runBackgroundStages() async {
    CrashLog.shared.markStage(StartupStage.backgroundRefresh);
    await _readInitialSection();
    // إطار كامل بين كل مرحلة خلفية والتالية: عمل المرحلة
    // المتزامن لا يلتصق بعمل التي بعدها في إطار واحد
    // فيتعليق «اليوم» فجأة بعد فتح التطبيق.
    await WidgetsBinding.instance.endOfFrame;
    await _refreshOnOpen();
    CrashLog.shared.markStage(StartupStage.stable);
  }

  /// عند فتح التطبيق: تجديد أفق الإشعارات باختيار المواقيت
  /// المحفوظ وكتابة بيانات الودجتات. لا طلب إذن هنا أبداً،
  /// وتعذر أي منهما لا يعطل بدء التطبيق.
  Future<void> _refreshOnOpen() async {
    try {
      final SavedPrayerChoice? choice =
          await loadSavedPrayerChoice(_citiesRepository);
      if (choice != null) {
        bool ramadanManualTrial = false;
        try {
          ramadanManualTrial =
              (await const SharedPreferencesRamadanRepository().load())
                  .manualTrial;
        } on Object {
          ramadanManualTrial = false;
        }
        await _guarded<Object?>(
          _notificationsService.refresh(
            city: choice.city,
            method: choice.method,
            asrFactor: choice.asrFactor,
            ramadanManualTrial: ramadanManualTrial,
          ),
          const Duration(seconds: 6),
          null,
        );
      }
    } on Object {
      // تجديد الأفق ينتظر الفتح التالي؛ الإعدادات محفوظة.
    }
    await WidgetsBinding.instance.endOfFrame;
    try {
      // تسجيل مصادر جديد المحاضرات للفحص الخلفي الدوري
      // وإشعاراته؛ صامت تماماً عند التعذر.
      await _guarded<bool>(
          registerLectureSync(), const Duration(seconds: 6), false);
    } on Object {
      // التسجيل ينتظر الفتح التالي؛ المحاضرات تعمل حية.
    }
    await WidgetsBinding.instance.endOfFrame;
    try {
      await _guarded<int>(
        _homeWidgetDataService.refresh(),
        const Duration(seconds: 10),
        0,
      );
    } on Object {
      // الودجتات تبقى على آخر بيانات كتبت أو دعوتها الصادقة.
    }
  }

  /// توجيه قسم فتح ودجت إلى بابه؛ قبل انتهاء الإنترو يحفظ
  /// ويطبق بعده. يعيد true عند استلامه فيمسحه الأصلي.
  bool _routeSection(AppSection section) {
    if (!_introDone) {
      _pendingSection = section;
      return true;
    }
    if (section == AppSection.ayah) {
      unawaited(_openAyahOfDay());
    } else if (section == AppSection.lectures) {
      _openLectures();
    } else if (section == AppSection.update) {
      // لا مكان ولا زر تحديث داخل التطبيق بقرار حازم:
      // إشعار إصدار أحدث يفتح التطبيق على بابه الأول فقط.
      Navigator.of(context).popUntil(
        (Route<dynamic> route) => route.isFirst,
      );
      _selectDoor(section.doorIndex);
    } else {
      _selectDoor(section.doorIndex);
    }
    return true;
  }

  /// توجيه إشعار محاضرة جديدة إلى مكان المحاضرة بعينها
  /// داخل التطبيق؛ قبل انتهاء الإنترو يحفظ ويطبق بعده.
  /// يعيد true عند استلامه فيمسحه الأصلي.
  bool _routeLectureTarget(LectureNotificationTarget target) {
    if (!_introDone) {
      _pendingLectureTarget = target;
      return true;
    }
    // لوح مفتوح فوق الشاشات يغلق أولاً حتى يظهر لوح
    // المحاضرة الجديدة فوق قسمها لا فوق لوح آخر.
    Navigator.of(context).popUntil(
      (Route<dynamic> route) => route.isFirst,
    );
    _openLectures(target: target);
    return true;
  }

  /// آية اليوم من ودجتها: تفتح باب المصحف عند موضعها نفسه
  /// الذي كتب في الودجت، بمرجع اليوم الثابت.
  Future<void> _openAyahOfDay() async {
    try {
      final (int surahId, int ayahNo) = ayahOfDayRef(DateTime.now());
      final Ayah ayah = await _quranRepository.ayahByRef(surahId, ayahNo);
      if (mounted) {
        _openMushafAtAyah(ayah.id);
      }
    } on Object {
      if (mounted) {
        _selectDoor(1);
      }
    }
  }

  /// فتح باب المصحف عند آية بطلب صريح: من الورد أو آية اليوم.
  void _openMushafAtAyah(int ayahId) {
    _visitedDoors.add(1);
    _mushafAyahId = ayahId;
    _mushafAyahToken++;
    if (_index != 1) {
      _history.add(_index);
    }
    _openWithLoading(hamishDoors[1].loadingName, () {
      _index = 1;
      _closeAllOverlays();
      _entryTokens[1]++;
    });
  }

  /// فتح المصحف عند سورة المقطع الجاري وآيته من لوح
  /// المشغل، بمرجع السورة والآية من بيانات المصحف.
  void _openMushafAtSurahAyah(int surahNumber, int? ayahNumber) {
    unawaited(() async {
      try {
        final Ayah ayah =
            await _quranRepository.ayahByRef(surahNumber, ayahNumber ?? 1);
        if (mounted) {
          _openMushafAtAyah(ayah.id);
        }
      } on Object {
        if (mounted) {
          _selectDoor(1);
        }
      }
    }());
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
      CrashLog.shared.markStage(StartupStage.introShown);
      setState(() => _fullIntro = !seen);
    }
  }

  int _index = 0;
  bool _settingsOpen = false;
  bool _wirdOpen = false;
  bool _namesOpen = false;
  bool _calendarOpen = false;
  bool _backupOpen = false;
  bool _lecturesOpen = false;

  /// الشاشة فوق الأبواب فتحت من الإعدادات، فرجوعها إليها.
  bool _returnToSettings = false;

  bool get _anyOverlay =>
      _settingsOpen ||
      _wirdOpen ||
      _namesOpen ||
      _calendarOpen ||
      _backupOpen ||
      _lecturesOpen;

  void _closeAllOverlays() {
    _settingsOpen = false;
    _wirdOpen = false;
    _namesOpen = false;
    _calendarOpen = false;
    _backupOpen = false;
    _lecturesOpen = false;
    _returnToSettings = false;
  }

  /// آية يفتح عندها المصحف بطلب صريح وعدّاد طلبها.
  int? _mushafAyahId;
  int _mushafAyahToken = 0;

  /// اسم الصفحة الجاري فتحها أثناء Loading، وnull عند غيابه.
  String? _loadingName;

  /// سجل الأبواب المزارة لزر الرجوع في النظام.
  final List<int> _history = <int>[];

  /// عدّاد دخول لكل باب ليعيد الدخول المتدرج دون فقد ذاكرة الصفحة.
  final List<int> _entryTokens = List<int>.filled(hamishDoors.length, 0);
  int _settingsEntryToken = 0;
  int _wirdEntryToken = 0;
  int _namesEntryToken = 0;
  int _calendarEntryToken = 0;
  int _backupEntryToken = 0;
  int _lecturesEntryToken = 0;

  final List<Timer> _timers = <Timer>[];

  /// جيل التنقل الحالي: ضغط سريع متتابع على الأبواب لا يفتح صفحات
  /// وسيطة، فلا يطبق إلا آخر طلب وذاكرة الرجوع تبقى صادقة.
  int _navGeneration = 0;

  /// ارتفاع المشغل السفلي المقاس فعلياً إطاراً بإطار أثناء
  /// صعوده ونزوله؛ وحده يعاد بناؤه عند تغيره (الحشو حول
  /// الصفحات) فلا يعاد بناء أي صفحة مع حركة المشغل.
  final ValueNotifier<double> _playerHeight = ValueNotifier<double>(0);
  final GlobalKey _playerMeasureKey = GlobalKey();

  /// مفاتيح نطاقات تمرير الأبواب الخمسة لعودة الصفحة
  /// لأعلاها عند ضغط بابها المفتوح أصلاً.
  final List<GlobalKey<HamishPageScrollScopeState>> _doorScrollKeys =
      List<GlobalKey<HamishPageScrollScopeState>>.generate(
    hamishDoors.length,
    (int _) => GlobalKey<HamishPageScrollScopeState>(),
  );

  @override
  void dispose() {
    for (final Timer timer in _timers) {
      timer.cancel();
    }
    _sectionReceiver.stopListening();
    _playerHeight.dispose();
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
      _measurePlayerHeight();
      _startBackgroundAfterToday();
      _maybeShowFirstOpenPermissions();
      final LectureNotificationTarget? pendingTarget = _pendingLectureTarget;
      _pendingLectureTarget = null;
      final AppSection? pending = _pendingSection;
      _pendingSection = null;
      if (pendingTarget != null) {
        _routeLectureTarget(pendingTarget);
      } else if (pending != null) {
        _routeSection(pending);
      }
    }
  }

  /// أذونات أول فتح بعد الإنترو مباشرة: مهلة قصيرة حتى
  /// تسجل قنوات المنصة المؤجلة، وكل خطوة محروسة فتعذرها
  /// لا يكسر البدء ولا يوقف «اليوم» خلفها. مستخدم قديم
  /// حدّث التطبيق لا يعرض له، ومن بدأه ولم يتمه يستأنفه.
  void _maybeShowFirstOpenPermissions() {
    final bool fullIntroShown = _fullIntro ?? false;
    _after(const Duration(milliseconds: 1200), () {
      unawaited(() async {
        try {
          final bool show = await FirstOpenPermissionsState.shouldShow(
            fullIntroShown: fullIntroShown,
          );
          if (show && mounted) {
            await showFirstOpenPermissions(context);
          }
        } on Object {
          // تعذر عرض الأذونات لا يكسر بدء التطبيق أبداً؛
          // تمنح لاحقاً من الإعدادات متى شاء المستخدم.
        }
      }());
    });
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
    _visitedDoors.add(index);
    if (index == _index && !_anyOverlay) {
      // ضغط الباب المفتوح نفسه خطوة تالية واضحة: عودة
      // هادئة لأعلى صفحته، وتمرر كل صفحة مستقل كما هو.
      _doorScrollKeys[index].currentState?.scrollToTop();
      return;
    }
    if (recordHistory && index != _index) {
      _history.add(_index);
    }
    _openWithLoading(hamishDoors[index].loadingName, () {
      _index = index;
      _closeAllOverlays();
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

  /// فتح الورد والختمة والحفظ من بطاقة ورد اليوم فوق الأبواب.
  void _openWird() {
    if (_wirdOpen) {
      return;
    }
    _openWithLoading('الورد والختمة والحفظ', () {
      _wirdOpen = true;
      _wirdEntryToken++;
    });
  }

  void _closeWird() {
    if (!_wirdOpen) {
      return;
    }
    _openWithLoading(hamishDoors[_index].loadingName, () {
      _wirdOpen = false;
      _entryTokens[_index]++;
    });
  }

  /// فتح الأسماء والأدعية والرقية فوق الأبواب؛ من الإعدادات
  /// يعود رجوعها إلى الإعدادات، ومن الأبواب يعود إلى بابها.
  void _openNames({bool fromSettings = false}) {
    if (_namesOpen) {
      return;
    }
    _openWithLoading('الأسماء الحسنى والأدعية والرقية', () {
      _closeAllOverlays();
      _namesOpen = true;
      _returnToSettings = fromSettings;
      _namesEntryToken++;
    });
  }

  /// فتح التقويم الهجري والمناسبات فوق الأبواب.
  void _openCalendar({bool fromSettings = false}) {
    if (_calendarOpen) {
      return;
    }
    _openWithLoading('التقويم الهجري والمناسبات', () {
      _closeAllOverlays();
      _calendarOpen = true;
      _returnToSettings = fromSettings;
      _calendarEntryToken++;
    });
  }

  /// فتح النسخ الاحتياطي فوق الأبواب، من الإعدادات غالباً.
  void _openBackup({bool fromSettings = false}) {
    if (_backupOpen) {
      return;
    }
    _openWithLoading('النسخ الاحتياطي', () {
      _closeAllOverlays();
      _backupOpen = true;
      _returnToSettings = fromSettings;
      _backupEntryToken++;
    });
  }

  /// فتح المحاضرات الدينية ودوائر المشايخ فوق الأبواب،
  /// من مدخلها في «اليوم» أو من إشعار محاضرة جديدة
  /// بهدفها الدقيق فيفتح مكانها مباشرة ولو كانت الشاشة
  /// مفتوحة أصلاً على غيرها.
  void _openLectures({LectureNotificationTarget? target}) {
    if (target != null) {
      _lectureTarget = target;
      _lectureTargetToken++;
    }
    if (_lecturesOpen) {
      if (target != null) {
        setState(() {});
      }
      return;
    }
    _openWithLoading('المحاضرات الدينية', () {
      _closeAllOverlays();
      _lecturesOpen = true;
      _lecturesEntryToken++;
    });
  }

  /// إغلاق شاشة فوق الأبواب والعودة لمن فتحها: الإعدادات إن
  /// فتحت منها، وإلا الباب الحالي تحتها.
  void _closeOverlay() {
    final bool toSettings = _returnToSettings;
    _openWithLoading(
      toSettings ? 'الإعدادات' : hamishDoors[_index].loadingName,
      () {
        _closeAllOverlays();
        if (toSettings) {
          _settingsOpen = true;
          _settingsEntryToken++;
        } else {
          _entryTokens[_index]++;
        }
      },
    );
  }

  void _onSystemBack() {
    if (_namesOpen || _calendarOpen || _backupOpen || _lecturesOpen) {
      _closeOverlay();
    } else if (_wirdOpen) {
      _closeWird();
    } else if (_settingsOpen) {
      _closeSettings();
    } else if (_history.isNotEmpty) {
      _selectDoor(_history.removeLast(), recordHistory: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // «اليوم» تبنى وتظهر أولاً من أول إطار، والإنترو المعتمد
    // فوقها كما هو بلا حذف، فينكشف اليوم جاهزاً عند تلاشيه.
    final bool canPop = _introDone && !_anyOverlay && _history.isEmpty;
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
                  child: _pagesWithPlayerClearance(),
                ),
              ),
            ),
            // غطاء التحميل يتلاشى ظهوراً واختفاءً بهدوء، فلا
            // يقطع تداخل الصفحات بظهور أو اختفاء مفاجئ.
            Positioned.fill(
              child: HamishOverlap(
                duration: HamishMotion.small,
                child: _loadingName == null
                    ? const SizedBox.shrink(key: ValueKey<String>('no-loading'))
                    : PageLoading(
                        key: ValueKey<String>('loading-$_loadingName'),
                        pageName: _loadingName!,
                      ),
              ),
            ),
            if (_introDone &&
                widget.previousCrash != null &&
                !_crashNoticeDismissed)
              Positioned(
                left: 16,
                right: 16,
                top: 12,
                child: SafeArea(child: _crashNotice(widget.previousCrash!)),
              ),
            if (!_introDone)
              Positioned.fill(
                child: ColoredBox(
                  color: AppColors.paper,
                  child: _fullIntro == null
                      ? const Center(
                          child: HamishStar(progress: 0, size: 120),
                        )
                      : IntroScreen(
                          full: _fullIntro!,
                          onFinished: _finishIntro,
                        ),
                ),
              ),
          ],
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // مشغل واحد في كل الشاشات: فوق الأبواب الخمسة
            // وفوق الإعدادات والورد وكل شاشة فوقها، يظهر
            // بصعود سلس عند التشغيل ويختفي عند الخمول،
            // فلا يكسر باباً ولا يزحم صفحة. لا يظهر أثناء
            // الإنترو حتى لا ينافسه.
            if (_introDone)
              // قياس ارتفاع المشغل كلما تبدل حجمه (صعوده
              // ونزوله وكبر خط النظام) لنشر مساحته المحفوظة
              // وخلوصه الديناميكي حول الصفحات، انظر
              // HamishPlayerInset. القياس وحده يتحرك، فلا
              // يعاد بناء صفحة مع كل إطار من حركة المشغل.
              NotificationListener<SizeChangedLayoutNotification>(
                onNotification: (SizeChangedLayoutNotification _) {
                  _measurePlayerHeight();
                  return true;
                },
                child: SizeChangedLayoutNotifier(
                  child: KeyedSubtree(
                    key: _playerMeasureKey,
                    child: GlobalPlayerBar(
                      gateway: _reciterAudioGateway,
                      onOpenMushaf: _openMushafAtSurahAyah,
                    ),
                  ),
                ),
              ),
            BottomDoors(
              // أثناء الإعدادات لا باب مفتوحاً، فلا يوحي التمييز بغير ذلك.
              selectedIndex: _anyOverlay ? -1 : _index,
              onSelect: _selectDoor,
            ),
          ],
        ),
      ),
    );
  }

  /// رسالة الفتح التالي بعد خروج سابق قبل الاستقرار: جملة
  /// بسيطة واحدة وزر إغلاق، وتمسح من السجل عند إغلاقها.
  Widget _crashNotice(PreviousCrash crash) {
    return Material(
      color: AppColors.paperWarm,
      elevation: 6,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.goldDark, width: 1.5),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Text(
                crash.messageAr,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  height: 1.7,
                  color: AppColors.ink,
                ),
              ),
            ),
            IconButton(
              tooltip: 'إغلاق',
              onPressed: () {
                CrashLog.shared.clear();
                setState(() => _crashNoticeDismissed = true);
              },
              icon: const Icon(Icons.close, size: 24),
            ),
          ],
        ),
      ),
    );
  }

  /// قياس ارتفاع المشغل بعد الإطار الحالي ونشره إن تبدل؛
  /// يستدعى عند تبدل حجمه وبعد الإنترو، فلا قياس أثناء
  /// البناء ولا إعادة بناء إلا لحشو الصفحات وحده.
  void _measurePlayerHeight() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final RenderObject? render =
          _playerMeasureKey.currentContext?.findRenderObject();
      final double height =
          render is RenderBox && render.hasSize ? render.size.height : 0;
      if ((height - _playerHeight.value).abs() > 0.5) {
        _playerHeight.value = height;
      }
    });
  }

  /// الصفحات كلها (أبواباً وشاشات فوقها) داخل مساحة المشغل
  /// المحفوظة: المشغل في شريط التنقل السفلي فيحجز ارتفاعه
  /// خارج الجسم أصلاً فلا يغطي محتوى أبداً، وهنا حشو سفلي
  /// ديناميكي يتناسب مع تقدم ظهوره فيتحرك المحتوى معه
  /// إطاراً بإطار ولا يلتصق آخر بطاقة أو زر أو هدف عدّ به
  /// ولا يقص عند ظهوره. الصفحات نفسها تمر طفلاً ثابتاً فلا
  /// يعاد بناؤها مع حركة المشغل، وتمرير كل صفحة مستقل.
  Widget _pagesWithPlayerClearance() {
    final Widget pages = _pages();
    return ValueListenableBuilder<double>(
      valueListenable: _playerHeight,
      child: pages,
      builder: (BuildContext context, double height, Widget? child) {
        return HamishPlayerInset(
          reservedHeight: height,
          child: Padding(
            padding: EdgeInsets.only(
              bottom: HamishPlayerInset.clearanceFor(height),
            ),
            child: child,
          ),
        );
      },
    );
  }

  /// الصفحات الخمس حية في الذاكرة بذاكرة تنقل كاملة، والمخفية منها
  /// محجوبة عن اللمس وقارئ الشاشة، والإعدادات فوقها عند فتحها.
  Widget _pages() {
    // بناء كسول: باب لم يفتح بعد لا يبنى أصلاً عند الإقلاع،
    // فلا تحميل مصحف وقراء وأذكار ومواقيت مع أول إطار.
    Widget door(int index, Widget page) =>
        _visitedDoors.contains(index) ? page : const SizedBox.shrink();
    final List<Widget> pages = <Widget>[
      TodayScreen(
        onOpenReciters: () => _selectDoor(2),
        onOpenSettings: _openSettings,
        onOpenWird: _openWird,
        onOpenNamesDuas: _openNames,
        onOpenCalendar: _openCalendar,
        onOpenLectures: _openLectures,
        // مستودعات الهيكل المشتركة نفسها: بطاقات اليوم لا
        // تنشئ مستودع مصحف جديداً بمثبت بذرة جديد يعيد
        // قراءة القاعدة وبصمتها تزامنياً عند الفتح، فالتحقق
        // الثقيل مرة واحدة لعمر التطبيق ويشاركه الجميع.
        quranRepository: _quranRepository,
        userRepository: _userRepository,
        citiesRepository: _citiesRepository,
      ),
      door(
        1,
        MushafScreen(
          repository: _quranRepository,
          userRepository: _userRepository,
          audioGateway: _reciterAudioGateway,
          initialAyahId: _mushafAyahId,
          initialAyahToken: _mushafAyahToken,
        ),
      ),
      door(
        2,
        RecitersScreen(
          audioGateway: _reciterAudioGateway,
          repository: _quranRepository,
        ),
      ),
      door(
        3,
        AdhkarScreen(
          repository: _adhkarRepository,
          onOpenNamesDuas: _openNames,
        ),
      ),
      door(
        4,
        PrayerScreen(
          citiesRepository: _citiesRepository,
          onOpenCalendar: _openCalendar,
        ),
      ),
    ];
    // معرف تمرير مستقل لكل باب: تمرير القراء لأسفل لا ينزل
    // بقية الصفحات، وكل باب يحتفظ بموضعه وحده عند العودة.
    const List<String> doorScrollIds = <String>[
      'today',
      'mushaf',
      'reciters',
      'adhkar',
      'prayer',
    ];
    return Stack(
      children: <Widget>[
        for (int i = 0; i < pages.length; i++)
          Positioned.fill(
            child: Offstage(
              offstage: _anyOverlay || i != _index,
              child: TickerMode(
                enabled: !_anyOverlay && i == _index,
                child: HamishPageScrollScope(
                  key: _doorScrollKeys[i],
                  pageId: doorScrollIds[i],
                  child: _entered(i, pages[i]),
                ),
              ),
            ),
          ),
        if (_wirdOpen)
          Positioned.fill(
            child: ColoredBox(
              color: AppColors.paper,
              child: HamishPageScrollScope(
                key: const ValueKey<String>('scroll-wird'),
                pageId: 'wird',
                child: _PageEntry(
                  entryToken: _wirdEntryToken,
                  child: WirdScreen(
                    quranRepository: _quranRepository,
                    onBack: _closeWird,
                    onOpenAyah: _openMushafAtAyah,
                  ),
                ),
              ),
            ),
          ),
        if (_namesOpen)
          Positioned.fill(
            child: ColoredBox(
              color: AppColors.paper,
              child: HamishPageScrollScope(
                key: const ValueKey<String>('scroll-names-duas'),
                pageId: 'names-duas',
                child: _PageEntry(
                  entryToken: _namesEntryToken,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _OverlayBackBar(onBack: _closeOverlay),
                      const Expanded(child: NamesDuasScreen()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (_calendarOpen)
          Positioned.fill(
            child: ColoredBox(
              color: AppColors.paper,
              child: HamishPageScrollScope(
                key: const ValueKey<String>('scroll-calendar'),
                pageId: 'calendar',
                child: _PageEntry(
                  entryToken: _calendarEntryToken,
                  child: CalendarScreen(onBack: _closeOverlay),
                ),
              ),
            ),
          ),
        if (_backupOpen)
          Positioned.fill(
            child: ColoredBox(
              color: AppColors.paper,
              child: HamishPageScrollScope(
                key: const ValueKey<String>('scroll-backup'),
                pageId: 'backup',
                child: _PageEntry(
                  entryToken: _backupEntryToken,
                  child: BackupScreen(
                    onBack: _closeOverlay,
                    service: BackupService(
                      userRepository: _userRepository,
                      wirdRepository: const SharedPreferencesWirdRepository(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (_lecturesOpen)
          Positioned.fill(
            child: ColoredBox(
              color: AppColors.paper,
              child: HamishPageScrollScope(
                key: const ValueKey<String>('scroll-lectures'),
                pageId: 'lectures',
                child: _PageEntry(
                  entryToken: _lecturesEntryToken,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _OverlayBackBar(onBack: _closeOverlay),
                      Expanded(
                        child: LecturesScreen(
                          onOpenSurah: (int surahNumber) =>
                              _openMushafAtSurahAyah(surahNumber, 1),
                          initialTarget: _lectureTarget,
                          targetToken: _lectureTargetToken,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (_settingsOpen)
          Positioned.fill(
            child: ColoredBox(
              color: AppColors.paper,
              child: HamishPageScrollScope(
                key: const ValueKey<String>('scroll-settings'),
                pageId: 'settings',
                child: _PageEntry(
                  entryToken: _settingsEntryToken,
                  child: SettingsScreen(
                    onBack: _closeSettings,
                    repository: _quranRepository,
                    citiesRepository: _citiesRepository,
                    notificationsService: _notificationsService,
                    onOpenBackup: () => _openBackup(fromSettings: true),
                    onOpenNamesDuas: () => _openNames(fromSettings: true),
                    onOpenCalendar: () => _openCalendar(fromSettings: true),
                  ),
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
    duration: HamishMotion.page,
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
    // انتقالات جاهزة بلا إعادة بناء كل إطار، والصفحة داخل
    // حد رسم ترسم مرة وتتركب أثناء دخولها فلا تجمد الحركة
    // على صفحة طويلة.
    final Animation<double> curved = CurvedAnimation(
      parent: _controller,
      curve: HamishMotion.curve,
      reverseCurve: HamishMotion.reverseCurve,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.018),
          end: Offset.zero,
        ).animate(curved),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.992, end: 1).animate(curved),
          child: RepaintBoundary(child: widget.child),
        ),
      ),
    );
  }
}

/// شريط رجوع مكتوب فوق شاشة لا زر رجوع في عقدها، هدفه ٥٦ فأكثر.
class _OverlayBackBar extends StatelessWidget {
  const _OverlayBackBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Semantics(
          button: true,
          label: 'رجوع',
          onTap: onBack,
          child: ExcludeSemantics(
            child: InkWell(
              onTap: onBack,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                constraints: const BoxConstraints(minHeight: 56, minWidth: 116),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.paperWarm,
                  border: Border.all(color: AppColors.goldDark),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    HamishIconView(
                      icon: HamishIcon.chevron,
                      flipHorizontal: true,
                      size: 24,
                      color: AppColors.mosque,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'رجوع',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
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
    );
  }
}
