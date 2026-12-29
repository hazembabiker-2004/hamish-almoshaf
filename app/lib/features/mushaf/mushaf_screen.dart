import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/data/user_repository.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_feature_sheet.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_page.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_search.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/full_mushaf_sheet.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/listen_sheet.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/surah_index.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/tafsir_sheet.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/word_by_word_sheet.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/live_follow.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/share_ayah/share_ayah.dart';

/// شاشة المصحف مربوطة ببيانات Tanzil الحقيقية عبر عقد
/// TANZIL_SLICE.md §9: فهرس السور كاملاً، آيات السورة بالنص العثماني
/// الحرفي، بحث الآيات بلا تشكيل بنتائجه ومواضعها، علامات وآخر موضع
/// من قاعدة المستخدم المنفصلة. على الشاشات الواسعة عمودان لكل
/// منهما تمريره المستقل، وعلى الضيقة مفتاح مكتوب بين الصفحة
/// والفهرس. الصفحة والفهرس ونتائج البحث افتراضية كسولة، وآيات
/// آخر سور مفتوحة مخزنة، ففتح سورة كبيرة فوري تدريجي بلا
/// بناء مئات الآيات ولا إعادة استعلام ما فتح قبل قليل.
///
/// الربط على واجهتي QuranRepository وUserRepository في
/// core/data كما صممتا في §9.4 و§9.6 حرفياً. الهيكل يمرر
/// المستودعين الحقيقيين؛ بلا تمرير تظهر حالة تجهيز صادقة
/// ولا تعرض بيانات نموذج على أنها المصحف.
class MushafScreen extends StatefulWidget {
  const MushafScreen({
    super.key,
    this.repository,
    this.userRepository,
    this.audioGateway,
    this.initialAyahId,
    this.initialAyahToken = 0,
  });

  final QuranRepository? repository;
  final UserRepository? userRepository;

  /// بوابة المشغل الواحد؛ يمررها الهيكل نفسها التي في كل
  /// الشاشات، وغيابها ينشئ المحوّل الحقيقي عند أول استماع.
  final ReciterAudioGateway? audioGateway;

  /// آية يفتح عندها المصحف بطلب صريح من الهيكل: موضع الورد أو
  /// الختمة من شاشة الورد، أو آية اليوم من ودجتها. بلا تمرير
  /// يفتح آخر موضع كما كان.
  final int? initialAyahId;

  /// عدّاد طلب الفتح؛ تغيّره وحده يعيد الفتح عند [initialAyahId]
  /// ولو كانت الآية نفسها، لأن الصفحة حية في ذاكرة الهيكل.
  final int initialAyahToken;

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

enum _PanelTab { surahs, search }

class _MushafScreenState extends State<MushafScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  bool _loading = true;
  bool _failed = false;
  List<Surah> _surahs = const [];
  Surah? _surah;
  List<Ayah> _ayahs = const [];
  String _basmalaText = '';
  int _selectedAyahId = 1;
  Set<int> _bookmarkedAyahIds = <int>{};
  bool _showPageOnNarrow = true;

  /// فهارس وذاكرة فتح: سورة برقمها وآية بمعرفها بلا بحث
  /// خطي، وآيات آخر أربع سور مفتوحة فإعادة فتحها فورية
  /// بلا استعلام. عدّاد الإظهار يطلب تمرير الصفحة إلى
  /// الآية المختارة عند كل فتح، وجيل الفتح يلغي نتيجة
  /// فتح تجاوزه فتح أحدث.
  Map<int, Surah> _surahById = const <int, Surah>{};
  Map<int, Ayah> _ayahById = const <int, Ayah>{};
  final LinkedHashMap<int, List<Ayah>> _surahAyahCache =
      LinkedHashMap<int, List<Ayah>>();
  int _revealToken = 0;
  int _openGeneration = 0;
  int? _openingSurahId;

  /// متابعة التلاوة الحية في المصحف: شيخها وجيل جلستها،
  /// فلا يتقدم تقدمٌ من جلسة أوقفت ولا يقطع صوت بدأ من باب
  /// آخر. الموضع يستكمل بسلاسة بين تحديثات المشغل.
  CoreReciterAudioGateway? _ownedGateway;
  String? _followTeacherId;
  int _followGeneration = 0;
  String? _followRequestKey;
  final SmoothPosition _smooth = SmoothPosition();

  /// نبض إطاري أثناء التشغيل وحده: يحدّث كسر تقدم الآية
  /// الجارية كل إطار فيمسح التظليل داخل الكلمة والحرف
  /// بسلاسة كاملة متزامناً مع القارئ، ويقف وقوفه تماماً
  /// عند الإيقاف أو التجهيز فلا يسبق الصوت ولا يتأخر.
  late final Ticker _followTicker = createTicker(_onFollowTick);
  final ValueNotifier<double> _followFractionNotifier =
      ValueNotifier<double>(0);

  /// حالة المتابعة منشورة للوح المصحف الكامل وحده: آيتها
  /// الجارية وقيام جلسة الاستماع، فاللوح فوق المصحف يتبع
  /// القارئ وينتقل لصفحته دون إعادة بناء من حالة الشاشة.
  final ValueNotifier<MushafFollowState> _followStateNotifier =
      ValueNotifier<MushafFollowState>((ayahId: null, isListening: false));

  void _publishFollowState() {
    final MushafFollowState next = (
      ayahId: _autoFollowing ? _autoFollowAyahId : null,
      isListening: _isFollowing,
    );
    if (_followStateNotifier.value != next) {
      _followStateNotifier.value = next;
    }
  }

  /// هدف المتابعة التلقائية لأي تلاوة جارية في السورة
  /// المفتوحة، لا جلسة شيخ المصحف وحدها: آية جارية
  /// وحدّا مقطعها داخل موضع المقطع، من توقيتات المصدر
  /// إن وجدت أو تقدير متناسب بوزن الآيات إن لم توجد.
  int? _autoFollowAyahId;

  /// مفتاح مقطع تصفح المستخدم يدوياً لسورة غير سورته أثناء
  /// تشغيله: لا تصارعه المتابعة بإعادة فتح سورة القارئ،
  /// وينتهي كبحها بتغير المقطع نفسه (سورة تالية مثلاً).
  String? _autoFollowSuppressedKey;

  /// مفتاح مقطع جارٍ فتح سورته للمتابعة، فلا يتكرر الفتح
  /// مع كل نبض موضع أثناء تحميل آياتها.
  String? _openingFollowKey;
  Duration _autoSegmentStart = Duration.zero;
  Duration _autoSegmentEnd = Duration.zero;
  bool _autoFollowing = false;
  int? _autoFollowSurah;
  AyahTimings? _timings;
  AyahTeacher? _timingsTeacher;
  int? _weightsSurahId;
  List<int> _ayahWeights = const <int>[];
  _PanelTab _panelTab = _PanelTab.surahs;
  String? _restoredNote;
  Timer? _saveDebounce;

  QuranRepository? get _repository => widget.repository;
  UserRepository? get _userRepository => widget.userRepository;
  ReciterAudioGateway? get _gateway => widget.audioGateway ?? _ownedGateway;

  ReciterAudioGateway _ensureGateway() {
    final ReciterAudioGateway? existing = _gateway;
    if (existing != null) {
      return existing;
    }
    final CoreReciterAudioGateway created = CoreReciterAudioGateway();
    _ownedGateway = created;
    created.playbackState.addListener(_onPlaybackChanged);
    return created;
  }

  bool get _isFollowing => _followTeacherId != null;

  Ayah? get _selectedAyah =>
      _ayahById[_selectedAyahId] ?? (_ayahs.isEmpty ? null : _ayahs.first);

  /// تثبيت آيات معروضة وبناء فهرسها مرة واحدة، وتخزينها
  /// إن كانت سورة كاملة من المستودع لا آية بذرة من بحث.
  void _setAyahs(Surah surah, List<Ayah> ayahs, {bool cache = false}) {
    _surah = surah;
    _ayahs = ayahs;
    _ayahById = <int, Ayah>{for (final Ayah ayah in ayahs) ayah.id: ayah};
    if (cache) {
      _surahAyahCache.remove(surah.id);
      _surahAyahCache[surah.id] = ayahs;
      while (_surahAyahCache.length > 4) {
        _surahAyahCache.remove(_surahAyahCache.keys.first);
      }
    }
  }

  /// سورة آية بمعرفها الشامل من مديات السور، بلا استعلام.
  Surah? _surahOfAyahId(int ayahId) {
    for (final Surah surah in _surahs) {
      if (ayahId >= surah.startAyahId && ayahId <= surah.endAyahId) {
        return surah;
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.audioGateway?.playbackState.addListener(_onPlaybackChanged);
    unawaited(_load());
  }

  @override
  void didUpdateWidget(MushafScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final int? ayahId = widget.initialAyahId;
    if (ayahId != null &&
        widget.initialAyahToken != oldWidget.initialAyahToken &&
        !_loading) {
      unawaited(_openAyahById(ayahId));
    }
  }

  /// فتح المصحف عند آية بمعرفها الشامل بطلب من الهيكل.
  /// سورتها من مديات السور مباشرة بلا استعلام آية زائد.
  Future<void> _openAyahById(int ayahId) async {
    if (_repository == null) return;
    final Surah? surah = _surahOfAyahId(ayahId);
    if (surah == null) {
      if (mounted) {
        _showMessage('تعذر فتح الآية المطلوبة، حاول مرة أخرى.');
      }
      return;
    }
    await _openSurah(surah, ayahId: ayahId);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gateway?.playbackState.removeListener(_onPlaybackChanged);
    _followTicker.dispose();
    _followFractionNotifier.dispose();
    _followStateNotifier.dispose();
    _ownedGateway?.dispose();
    _saveDebounce?.cancel();
    _saveLastPositionNow();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _saveDebounce?.cancel();
      _saveLastPositionNow();
    }
  }

  /// تحميل المصحف يتعافى وحده من تعثر عابر: ثلاث محاولات
  /// متباعدة قليلاً قبل إظهار زر إعادة المحاولة، فلا يقف
  /// المصحف مغلقاً عند أول هفوة تجهيز على الجهاز. السور
  /// والبسملة وعلامات المستخدم وآخر موضعه كلها متوازية،
  /// وسورة آخر موضع من مديات السور بلا استعلام آية زائد،
  /// فلا ينتظر الفتح سلسلة استعلامات متتابعة.
  Future<void> _load({int attempt = 0}) async {
    final repository = _repository;
    if (repository == null) {
      setState(() {
        _loading = false;
        _failed = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
    });
    Future<List<Bookmark>> loadBookmarks() async {
      try {
        if (_userRepository == null) return const <Bookmark>[];
        return await _userRepository!
            .bookmarks()
            .timeout(const Duration(seconds: 5));
      } on Object {
        return const <Bookmark>[];
      }
    }

    Future<LastPosition?> loadLast() async {
      try {
        if (_userRepository == null) return null;
        return await _userRepository!
            .lastPosition()
            .timeout(const Duration(seconds: 5));
      } on Object {
        return null;
      }
    }

    try {
      final results = await Future.wait<Object?>(<Future<Object?>>[
        repository.surahs(),
        repository.ayahByRef(1, 1),
        loadBookmarks(),
        loadLast(),
      ]);
      final surahs = results[0]! as List<Surah>;
      final basmala = results[1]! as Ayah;
      final bookmarks = results[2]! as List<Bookmark>;
      final last = results[3] as LastPosition?;

      var surah = surahs.first;
      var selectedAyahId = surah.startAyahId;
      String? restoredNote;
      // طلب فتح صريح عند آية (ورد أو آية اليوم) يتقدم آخر موضع.
      final int? targetAyahId = widget.initialAyahId ?? last?.ayahId;
      if (targetAyahId != null) {
        for (final Surah item in surahs) {
          if (targetAyahId >= item.startAyahId &&
              targetAyahId <= item.endAyahId) {
            surah = item;
            selectedAyahId = targetAyahId;
            if (widget.initialAyahId == null) {
              restoredNote = 'فتحنا لك آخر موضع: سورة ${surah.nameAr}، '
                  'الآية ${targetAyahId - surah.startAyahId + 1}.';
            }
            break;
          }
        }
      }
      final ayahs = await repository.ayahsInSurah(surah.id);
      if (!mounted) return;
      setState(() {
        _surahs = surahs;
        _surahById = <int, Surah>{
          for (final Surah item in surahs) item.id: item,
        };
        _basmalaText = basmala.textUthmani;
        _bookmarkedAyahIds = bookmarks.map((item) => item.ayahId).toSet();
        _setAyahs(surah, ayahs, cache: true);
        _selectedAyahId = selectedAyahId;
        _restoredNote = restoredNote;
        _loading = false;
        _revealToken++;
      });
    } on Object {
      if (!mounted) return;
      if (attempt < 2) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
        if (mounted) {
          await _load(attempt: attempt + 1);
        }
        return;
      }
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  /// فتح سورة فوري تدريجي: المخزنة تفتح في الإطار نفسه
  /// بلا استعلام، وغيرها تظهر صفحتها فوراً بآية البذرة من
  /// البحث إن وجدت أو بحالة فتح قصيرة، ثم تصل آياتها
  /// كاملة فتخزن لإعادة الفتح. فتح أحدث يلغي نتيجة أقدم.
  Future<void> _openSurah(
    Surah surah, {
    int? ayahId,
    bool fromFollow = false,
    Ayah? seedAyah,
  }) async {
    final repository = _repository;
    if (repository == null) return;
    if (!fromFollow) {
      // فتح يدوي لسورة غير سورة المقطع الجاري يكبح إعادة
      // فتح سورة القارئ لهذا المقطع وحده؛ وفتح سورة القارئ
      // نفسه يرفع الكبح فتعود المتابعة فوراً.
      final AudioTrackRequest? playing = _gateway?.playbackState.value.request;
      _autoFollowSuppressedKey =
          playing != null && playing.surahNumber != surah.id
              ? playing.key
              : null;
    }
    final int generation = ++_openGeneration;
    final int targetAyahId = ayahId ?? surah.startAyahId;
    final List<Ayah>? cached = _surahAyahCache.remove(surah.id);
    if (cached != null) {
      _surahAyahCache[surah.id] = cached;
      if (!mounted) return;
      setState(() {
        _setAyahs(surah, cached);
        _selectedAyahId = targetAyahId;
        _showPageOnNarrow = true;
        _restoredNote = null;
        _openingSurahId = null;
        _revealToken++;
      });
      _scheduleSaveLastPosition();
      final ReciterAudioGateway? gateway = _gateway;
      if (gateway != null) {
        _updateAutoFollow(gateway.playbackState.value);
      }
      return;
    }
    if (mounted) {
      setState(() {
        _setAyahs(
          surah,
          seedAyah == null ? const <Ayah>[] : <Ayah>[seedAyah],
        );
        _selectedAyahId = targetAyahId;
        _showPageOnNarrow = true;
        _restoredNote = null;
        _openingSurahId = surah.id;
        _revealToken++;
      });
    }
    try {
      final ayahs = await repository.ayahsInSurah(surah.id);
      if (!mounted || generation != _openGeneration) return;
      setState(() {
        _setAyahs(surah, ayahs, cache: true);
        _selectedAyahId = targetAyahId;
        _showPageOnNarrow = true;
        _restoredNote = null;
        _openingSurahId = null;
        _revealToken++;
      });
      _scheduleSaveLastPosition();
      // فتح سورة القارئ للمتابعة يحدد آيتها الجارية فوراً،
      // فلا تنتظر نبض موضع تالياً ولا تقف بلا تظليل إن
      // كان الصوت موقوفاً مؤقتاً عند آية بعينها.
      final ReciterAudioGateway? gateway = _gateway;
      if (gateway != null) {
        _updateAutoFollow(gateway.playbackState.value);
      }
    } on Object {
      if (!mounted || generation != _openGeneration) return;
      setState(() => _openingSurahId = null);
      _showMessage('تعذر فتح سورة ${surah.nameAr}، حاول مرة أخرى.');
    }
  }

  void _selectAyah(Ayah ayah) {
    setState(() {
      _selectedAyahId = ayah.id;
      _restoredNote = null;
    });
    _scheduleSaveLastPosition();
  }

  /// حالة المشغل الواحد تقود المتابعة: موضعها يستكمل
  /// بسلاسة، وآيتها الجارية تصير المختارة، واكتمال الآية
  /// وحده يقدم للتي بعدها فلا تقطع آية قبل تمامها ولا
  /// يوقفها مؤقت. صوت بدأ من باب آخر ينهي جلسة المتابعة
  /// دون مساس به.
  void _onPlaybackChanged() {
    if (!mounted) {
      return;
    }
    final AudioPlaybackState state = _gateway!.playbackState.value;
    _smooth.report(
      position: state.position,
      duration: state.duration,
      speed: state.speed,
      playing: state.isPlaying && !state.buffering,
    );
    // النبض الإطاري يعمل ما دام الصوت يعمل فعلاً، ويقف
    // لحظة يقف القارئ أو تجهز بياناته، فالتظليل لا يجري
    // وحده أبداً ولا يتجمد والصوت يعمل.
    if (state.isPlaying && !state.buffering) {
      if (!_followTicker.isActive) {
        _followTicker.start();
      }
    } else if (_followTicker.isActive) {
      _followTicker.stop();
    }
    _updateAutoFollow(state);
    if (!_isFollowing) {
      return;
    }
    final AudioTrackRequest? request = state.request;
    if (state.status == AudioPlaybackStatus.idle || request == null) {
      setState(() {
        _followTeacherId = null;
        _followRequestKey = null;
      });
      _publishFollowState();
      return;
    }
    if (request.reciterId != _followTeacherId || request.ayahNumber == null) {
      // تلاوة أخرى من باب آخر: جلسة الشيخ تنتهي والصوت
      // يبقى، ومتابعته التلقائية في المصحف تستمر معه.
      setState(() {
        _followTeacherId = null;
        _followRequestKey = null;
      });
      _publishFollowState();
      return;
    }
    if (state.completed && request.key == _followRequestKey) {
      final int generation = _followGeneration;
      _followRequestKey = null;
      unawaited(_advanceFollow(request, generation));
      return;
    }
    _followRequestKey = request.key;
    setState(() {});
  }

  /// نبض كل إطار: كسر تقدم الآية الجارية من موضع الصوت
  /// المستكمل بين تحديثات المشغل، فيمسح التظليل الكلمة
  /// والحرف بسلاسة كاملة. سطر الآية وحده يعاد بناؤه.
  void _onFollowTick(Duration _) {
    if (!mounted) {
      return;
    }
    _followFractionNotifier.value = _currentFollowFraction();
    // آية التوقيتات أو التقدير قد تتقدم بين تحديثي مشغل؛
    // فحصها هنا يجعل الانتقال والتمرير في لحظته لا بعدها.
    final AudioPlaybackState? state = _gateway?.playbackState.value;
    if (state != null && state.isPlaying && !_isFollowing) {
      _updateAutoFollow(state, fromTick: true);
    }
  }

  double _currentFollowFraction() {
    final Duration span = _autoSegmentEnd - _autoSegmentStart;
    if (span <= Duration.zero) {
      return 0;
    }
    final Duration inside = _smooth.estimate() - _autoSegmentStart;
    return progressFraction(inside, span);
  }

  /// متابعة تلقائية لأي تلاوة جارية: إن كانت في السورة
  /// المفتوحة حددت آيتها الجارية وحدّا مقطعها فتظلَّل
  /// وتمسح كلماتها وتمرر الصفحة إليها وتصير المختارة؛
  /// وإن انتقلت لسورة أخرى وكانت المتابعة جارية فتحت
  /// سورتها الجديدة فلا تنقطع المتابعة عند حد سورة.
  /// آية مقطع حي حدّاها مدته، وسورة شيخ من الثلاثة
  /// بتوقيتات مصدره، وغيرهما بتقدير متناسب بوزن الآيات.
  void _updateAutoFollow(AudioPlaybackState state, {bool fromTick = false}) {
    final AudioTrackRequest? request = state.request;
    if (request == null ||
        state.status == AudioPlaybackStatus.idle ||
        state.status == AudioPlaybackStatus.error ||
        state.status == AudioPlaybackStatus.unavailable) {
      if (_autoFollowing) {
        setState(() {
          _autoFollowing = false;
          _autoFollowAyahId = null;
        });
        _publishFollowState();
      }
      return;
    }
    if (_surah?.id != request.surahNumber) {
      if (_autoFollowing && request.surahNumber == _autoFollowSurah) {
        // المستخدم نفسه تنقل لسورة أخرى أثناء التشغيل:
        // لا تصارعه المتابعة، وتعود وحدها إن رجع لسورة
        // القارئ فوجدتها ما زالت تُتلى.
        _autoFollowing = false;
        _autoFollowAyahId = null;
        _publishFollowState();
      }
      // سورة القارئ غير المفتوحة: افتحها وتابع فيها ما
      // دام الصوت يعمل، سواء بدأ من باب القراء والمصحف
      // عند آخر موضع، أو انتقل لسورة تالية أثناء المتابعة،
      // فلا يقف التتبع لأن المصحف كان عند سورة أخرى.
      // تصفح يدوي لسورة أخرى أثناء المقطع نفسه يكبح هذا
      // وحده (انظر _autoFollowSuppressedKey).
      if (state.isPlaying &&
          !fromTick &&
          _surahs.isNotEmpty &&
          _autoFollowSuppressedKey != request.key &&
          _openingFollowKey != request.key) {
        for (final Surah item in _surahs) {
          if (item.id == request.surahNumber) {
            _openingFollowKey = request.key;
            unawaited(
              _openSurah(item, fromFollow: true).whenComplete(() {
                if (_openingFollowKey == request.key) {
                  _openingFollowKey = null;
                }
              }),
            );
            break;
          }
        }
      }
      return;
    }
    int? ayahNumber = request.ayahNumber;
    Duration segmentStart = Duration.zero;
    Duration segmentEnd = state.duration;
    if (ayahNumber == null) {
      final AyahTeacher? teacher = AyahTeacher.byReciterId(request.reciterId);
      if (teacher != null && teacher != _timingsTeacher) {
        _timingsTeacher = teacher;
        _timings = null;
        unawaited(
          _gateway!.ayahTimings(teacher).then((AyahTimings? timings) {
            if (mounted && _timingsTeacher == teacher) {
              _timings = timings;
              final AudioPlaybackState? current = _gateway?.playbackState.value;
              if (current != null) {
                _updateAutoFollow(current);
              }
            }
          }),
        );
      }
      final AyahTimings? timings = teacher == null ? null : _timings;
      if (timings != null && _timingsTeacher == teacher) {
        final AyahSegment segment =
            timings.ayahAt(request.surahNumber, _smooth.estimate());
        ayahNumber = segment.ayahNumber == 0 ? 1 : segment.ayahNumber;
        segmentStart = segment.start;
        segmentEnd = segment.end;
      } else if (state.duration > Duration.zero && _ayahs.isNotEmpty) {
        // لا توقيتات موثقة لهذا القارئ بعد أو أصلاً:
        // تقدير متناسب بوزن حروف الآيات، يتحرك مع الصوت
        // الفعلي ويقف بوقوفه، ولا يدّعى توقيت مصدر.
        if (_weightsSurahId != _surah!.id) {
          _weightsSurahId = _surah!.id;
          _ayahWeights = <int>[
            for (final Ayah ayah in _ayahs) ayahWeight(ayah.textUthmani),
          ];
        }
        final ({int index, double ayahFraction}) estimate =
            estimateAyahAt(_ayahWeights, _smooth.fraction());
        if (estimate.index >= 0 && estimate.index < _ayahs.length) {
          ayahNumber = _ayahs[estimate.index].ayahNo;
          final int total =
              _ayahWeights.fold<int>(0, (int sum, int w) => sum + w);
          int done = 0;
          for (int i = 0; i < estimate.index; i++) {
            done += _ayahWeights[i];
          }
          segmentStart = Duration(
            milliseconds:
                (state.duration.inMilliseconds * done / total).round(),
          );
          segmentEnd = Duration(
            milliseconds: (state.duration.inMilliseconds *
                    (done + _ayahWeights[estimate.index]) /
                    total)
                .round(),
          );
        }
      }
    }
    if (ayahNumber == null) {
      return;
    }
    Ayah? ayah;
    for (final Ayah item in _ayahs) {
      if (item.ayahNo == ayahNumber) {
        ayah = item;
        break;
      }
    }
    if (ayah == null) {
      return;
    }
    _autoSegmentStart = segmentStart;
    _autoSegmentEnd = segmentEnd;
    _followFractionNotifier.value = _currentFollowFraction();
    if (!_autoFollowing || _autoFollowAyahId != ayah.id) {
      setState(() {
        _autoFollowing = true;
        _autoFollowSurah = request.surahNumber;
        _autoFollowAyahId = ayah!.id;
        // المختارة هي الجارية ما دامت المتابعة جارية،
        // فأدواتها أسفل الصفحة لآية القارئ نفسها.
        if (_selectedAyahId != ayah.id) {
          _selectedAyahId = ayah.id;
          _scheduleSaveLastPosition();
        }
      });
      _publishFollowState();
    }
  }

  /// تقديم المتابعة بعد اكتمال آية كاملة: التي بعدها في
  /// السورة، أو أول التي بعدها، وآخر المصحف يقف بسلام.
  Future<void> _advanceFollow(
    AudioTrackRequest finished,
    int generation,
  ) async {
    final Reciter? teacher = reciterById(finished.reciterId);
    if (teacher == null || generation != _followGeneration) {
      return;
    }
    int surahNumber = finished.surahNumber;
    int ayahNumber = (finished.ayahNumber ?? 0) + 1;
    Surah? current;
    for (final Surah item in _surahs) {
      if (item.id == surahNumber) {
        current = item;
        break;
      }
    }
    if (current != null && ayahNumber > current.ayahCount) {
      surahNumber++;
      ayahNumber = 1;
    }
    if (surahNumber > 114) {
      if (mounted) {
        setState(() {
          _followTeacherId = null;
          _followRequestKey = null;
        });
        _showMessage('أتممت المصحف مع ${teacher.name}، تقبل الله.');
      }
      return;
    }
    if (_surah?.id != surahNumber) {
      Surah? next;
      for (final Surah item in _surahs) {
        if (item.id == surahNumber) {
          next = item;
          break;
        }
      }
      if (next != null) {
        await _openSurah(next, fromFollow: true);
      }
    }
    if (!mounted || generation != _followGeneration || !_isFollowing) {
      return;
    }
    final AudioTrackRequest next = AudioTrackRequest.forTeacherAyah(
      teacher,
      surahNumber,
      ayahNumber,
    );
    _followRequestKey = next.key;
    await _ensureGateway().play(next);
  }

  /// بدء الاستماع والمتابعة مع شيخ من الآية المختارة، أو
  /// من آية بعينها اختارها القارئ داخل المصحف الكامل.
  void _startFollow(Reciter teacher, {Surah? surah, Ayah? ayah}) {
    surah ??= _surah;
    final Ayah? selected = ayah ?? _selectedAyah;
    if (surah == null || selected == null) {
      return;
    }
    final AudioTrackRequest request = AudioTrackRequest.forTeacherAyah(
      teacher,
      surah.id,
      selected.ayahNo,
    );
    setState(() {
      _followTeacherId = teacher.id;
      _followRequestKey = request.key;
      _followGeneration++;
    });
    _publishFollowState();
    unawaited(_ensureGateway().play(request));
  }

  void _stopFollow() {
    setState(() {
      _followTeacherId = null;
      _followRequestKey = null;
      _followGeneration++;
    });
    _publishFollowState();
    if (_followTicker.isActive) {
      _followTicker.stop();
    }
    unawaited(_ensureGateway().stop());
  }

  /// زر «استمع وتابع» أسفل الصفحة: يفتح لوح المشايخ من
  /// الأسفل، وإن كانت المتابعة جارية أوقفها.
  void _onListen() {
    final Surah? surah = _surah;
    final Ayah? selected = _selectedAyah;
    if (surah == null || selected == null) {
      return;
    }
    _onListenFor(surah, selected);
  }

  /// الاستماع والمتابعة من آية بعينها، في صفحة السورة أو
  /// داخل المصحف الكامل: لوح المشايخ من الأسفل، وإن كانت
  /// المتابعة جارية أوقفها.
  void _onListenFor(Surah surah, Ayah selected) {
    if (_isFollowing) {
      _stopFollow();
      return;
    }
    // توقيتات المشايخ تجلب وتخزن أثناء اختيار المستخدم،
    // فلا يحجب جلبها بدء الصوت عند ضغط الشيخ.
    for (final AyahTeacher teacher in AyahTeacher.values) {
      unawaited(_ensureGateway().ayahTimings(teacher));
    }
    unawaited(
      showAyahFeatureSheet<void>(
        context,
        title: 'استمع وتابع',
        builder: (BuildContext sheetContext) {
          final AudioPlaybackState state =
              _gateway?.playbackState.value ?? const AudioPlaybackState.idle();
          return ListenSheet(
            surah: surah,
            ayah: selected,
            activeTeacherId: _followTeacherId,
            isPlaying: state.isPlaying,
            onChoose: (Reciter teacher) {
              Navigator.of(sheetContext).pop();
              _startFollow(teacher, surah: surah, ayah: selected);
            },
            onPauseResume: () {
              if (state.isPlaying) {
                unawaited(_ensureGateway().pause());
              } else {
                unawaited(_ensureGateway().resume());
              }
            },
            onStop: () {
              Navigator.of(sheetContext).pop();
              _stopFollow();
            },
          );
        },
      ),
    );
  }

  /// آية المتابعة الجارية في السورة المفتوحة وكسر
  /// تقدمها الآن، من هدف المتابعة التلقائية وموضع
  /// الصوت المستكمل إطاراً بإطار.
  ({int? ayahId, double fraction}) get _followView {
    if (!_autoFollowing || _autoFollowAyahId == null) {
      return (ayahId: null, fraction: 0);
    }
    return (
      ayahId: _autoFollowAyahId,
      fraction: _currentFollowFraction(),
    );
  }

  void _scheduleSaveLastPosition() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(
      const Duration(milliseconds: 600),
      _saveLastPositionNow,
    );
  }

  void _saveLastPositionNow() {
    final userRepository = _userRepository;
    final selected = _selectedAyah;
    if (userRepository == null || selected == null || _surah == null) return;
    unawaited(
      userRepository
          .saveLastPosition(ayahId: selected.id, page: selected.page)
          .catchError((Object _) {}),
    );
  }

  Future<void> _toggleBookmark() async {
    final selected = _selectedAyah;
    final surah = _surah;
    if (selected == null || surah == null) return;
    await _toggleBookmarkAyah(surah, selected);
  }

  /// تبديل علامة آية بعينها، في صفحة السورة أو داخل
  /// المصحف الكامل، ويعيد حالتها الجديدة للوح إن فتح منها.
  Future<bool?> _toggleBookmarkAyah(Surah surah, Ayah selected) async {
    final userRepository = _userRepository;
    if (userRepository == null) {
      _showMessage('العلامات تحفظ على هاتفك بعد تجهيز بيانات المصحف.');
      return null;
    }
    try {
      final saved = await userRepository.toggleBookmark(selected.id);
      if (!mounted) return saved;
      setState(() {
        if (saved) {
          _bookmarkedAyahIds.add(selected.id);
        } else {
          _bookmarkedAyahIds.remove(selected.id);
        }
      });
      _showMessage(
        saved
            ? 'حفظت علامة عند الآية ${selected.ayahNo} من سورة '
                '${surah.nameAr} على هاتفك.'
            : 'أزيلت العلامة عن الآية ${selected.ayahNo} من سورة '
                '${surah.nameAr}.',
      );
      return saved;
    } on Object {
      if (!mounted) return null;
      _showMessage('تعذر حفظ العلامة، حاول مرة أخرى.');
      return null;
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontFamily: 'IBMPlexSansArabic'),
        ),
      ),
    );
  }

  void _openTafsir() {
    final Surah? surah = _surah;
    final Ayah? selected = _selectedAyah;
    if (surah == null || selected == null) return;
    _openTafsirFor(surah, selected);
  }

  void _openTafsirFor(Surah surah, Ayah selected) {
    unawaited(
      showAyahFeatureSheet<void>(
        context,
        title: 'تفسير الآية',
        builder: (_) => TafsirSheet(surah: surah, ayah: selected),
      ),
    );
  }

  void _openWordByWord() {
    final Surah? surah = _surah;
    final Ayah? selected = _selectedAyah;
    if (surah == null || selected == null) return;
    _openWordByWordFor(surah, selected);
  }

  void _openWordByWordFor(Surah surah, Ayah selected) {
    unawaited(
      showAyahFeatureSheet<void>(
        context,
        title: 'كلمة كلمة',
        builder: (_) => WordByWordSheet(surah: surah, ayah: selected),
      ),
    );
  }

  /// مشاركة الآية من الأسفل ككل ميزة تحتاج مساحة: صورة
  /// بهوية الهامش من لوح المشاركة، أو نسخ نصي خياراً ثانياً.
  void _share() {
    final Surah? surah = _surah;
    final Ayah? selected = _selectedAyah;
    if (surah == null || selected == null) return;
    _shareFor(surah, selected);
  }

  void _shareFor(Surah surah, Ayah selected) {
    unawaited(
      showAyahFeatureSheet<void>(
        context,
        title: 'مشاركة الآية',
        builder: (BuildContext sheetContext) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              selected.textUthmani,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 24,
                height: 1.9,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'سورة ${surah.nameAr}، الآية ${selected.ayahNo}، '
              'صفحة ${selected.page}. '
              'نص القرآن الكريم: مشروع Tanzil، https://tanzil.net',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                height: 1.6,
                color: AppColors.goldDark,
              ),
            ),
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: FilledButton(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(
                    showShareAyahSheet(
                      context,
                      surah: surah,
                      ayah: selected,
                    ),
                  );
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.mosque,
                  foregroundColor: AppColors.paper,
                  textStyle: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: const Text('مشاركة الآية صورة'),
              ),
            ),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: OutlinedButton(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(
                      text: '${selected.textUthmani}\n'
                          'سورة ${surah.nameAr}، الآية '
                          '${selected.ayahNo}. '
                          'نص القرآن الكريم: مشروع Tanzil، '
                          'https://tanzil.net',
                    ),
                  );
                  if (sheetContext.mounted) {
                    Navigator.of(sheetContext).pop();
                  }
                  _showMessage('نسخت الآية وموضعها، الصقها حيث تشاء.');
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.mosque,
                  side: BorderSide(color: AppColors.mosque, width: 1.4),
                  textStyle: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: const Text('انسخ الآية نصاً'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _surahNameOf(int surahId) => _surahById[surahId]?.nameAr ?? '$surahId';

  /// ضغط نتيجة بحث يفتح الآية نفسها فوراً: بذرتها تظهر
  /// بمميزاتها وزر سماعها في الإطار نفسه، وآيات سورتها
  /// تصل بعدها مباشرة فتتمرر الصفحة إلى موضعها الدقيق.
  void _openHit(SearchHit hit) {
    final Surah? surah = _surahById[hit.ayah.surahId];
    if (surah == null) {
      return;
    }
    unawaited(
      _openSurah(surah, ayahId: hit.ayah.id, seedAyah: hit.ayah),
    );
  }

  /// فتح المصحف كاملاً من الأسفل عند الآية المختارة
  /// وصفحتها المطبوعة، ومتابعة القارئ ومميزات الآيات
  /// جارية داخله كما هنا. العودة تقف بالمصحف عند آخر آية
  /// اختارها القارئ داخل اللوح إن تحرك عن موضعه.
  Future<void> _openFullMushaf() async {
    final QuranRepository? repository = _repository;
    final Ayah? selected = _selectedAyah;
    if (repository == null || selected == null || _surahs.isEmpty) {
      return;
    }
    _publishFollowState();
    final Ayah? chosen = await showFullMushafSheet(
      context,
      repository: repository,
      surahs: _surahs,
      basmalaText: _basmalaText,
      initialAyah: selected,
      bookmarkedAyahIds: _bookmarkedAyahIds,
      followState: _followStateNotifier,
      followFraction: _followFractionNotifier,
      onToggleBookmark: (Ayah ayah) {
        final Surah? surah = _surahById[ayah.surahId];
        if (surah == null) {
          return Future<bool?>.value(null);
        }
        return _toggleBookmarkAyah(surah, ayah);
      },
      onListen: _onListenFor,
      onTafsir: _openTafsirFor,
      onWordByWord: _openWordByWordFor,
      onShare: _shareFor,
    );
    if (!mounted || chosen == null || chosen.id == _selectedAyahId) {
      return;
    }
    final Surah? surah = _surahById[chosen.surahId];
    if (surah != null) {
      await _openSurah(surah, ayahId: chosen.id, seedAyah: chosen);
    }
  }

  Widget _page() {
    final surah = _surah!;
    final bool opening = _openingSurahId == surah.id && _ayahs.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_restoredNote != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.mist,
              border: Border.all(color: AppColors.gold),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _restoredNote!,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.mosqueDark,
                      ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _restoredNote = null),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(72, 56),
                    foregroundColor: AppColors.mosqueDark,
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('حسناً'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        Expanded(
          child: opening
              ? MarginFrame(
                  marginLabel: 'سورة ${surah.nameAr}',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'سورة ${surah.nameAr}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          'جارٍ فتح آياتها…',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.goldDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : AyahPage(
                  surah: surah,
                  ayahs: _ayahs,
                  basmalaText: _basmalaText,
                  selectedAyahId: _selectedAyahId,
                  bookmarkedAyahIds: _bookmarkedAyahIds,
                  onSelectAyah: _selectAyah,
                  onTafsir: _openTafsir,
                  onWordByWord: _openWordByWord,
                  onToggleBookmark: () => unawaited(_toggleBookmark()),
                  onShare: _share,
                  onListen: _onListen,
                  followAyahId: _followView.ayahId,
                  followFraction: _followView.fraction,
                  followFractionListenable: _followFractionNotifier,
                  isListening: _isFollowing,
                  revealSelectedToken: _revealToken,
                ),
        ),
      ],
    );
  }

  Widget _panel() {
    return RepaintBoundary(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PanelSwitch(
            tab: _panelTab,
            onChanged: (tab) => setState(() => _panelTab = tab),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: _panelTab == _PanelTab.surahs
                ? SurahIndex(
                    surahs: _surahs,
                    selectedId: _surah?.id ?? 1,
                    onSelect: (surah) => unawaited(_openSurah(surah)),
                  )
                : AyahSearch(
                    repository: _repository!,
                    surahNameOf: _surahNameOf,
                    onOpenHit: _openHit,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _stateCard({required String title, required String body}) {
    return MarginFrame(
      marginLabel: 'المصحف',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.mosqueDark,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 16,
              height: 1.7,
              color: AppColors.ink,
            ),
          ),
          if (_failed) ...[
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: FilledButton(
                onPressed: () => unawaited(_load()),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.mosque,
                  foregroundColor: AppColors.paper,
                  textStyle: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: const Text('إعادة المحاولة'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// رأس المصحف: عنوانه وزر فتح المصحف كاملاً بجانبه،
  /// وعلى الشاشة الضيقة أو خط النظام الكبير يتكدس الزر
  /// تحت العنوان بعرض كامل فلا يفيض الرأس أبداً.
  Widget _header() {
    final Widget heading = Semantics(
      header: true,
      child: Text(
        'المصحف',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 26,
          height: 1.25,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
        ),
      ),
    );
    final Widget subtitle = Text(
      _surah == null
          ? 'صفحتك وفهرس السور وبحث الآيات في مكان واحد هادئ.'
          : 'سورة ${_surah!.nameAr} مفتوحة، وآخر موضع محفوظ '
              'على هاتفك.',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: 'IBMPlexSansArabic',
        fontSize: 15,
        height: 1.4,
        fontWeight: FontWeight.w600,
        color: AppColors.goldDark,
      ),
    );
    final Widget title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [heading, const SizedBox(height: 4), subtitle],
    );
    if (_repository == null || _surah == null) {
      return title;
    }
    final Widget button = Semantics(
      button: true,
      label: 'فتح المصحف كاملاً صفحة صفحة من الأسفل',
      onTap: () => unawaited(_openFullMushaf()),
      child: ExcludeSemantics(
        child: InkWell(
          onTap: () => unawaited(_openFullMushaf()),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.mosque,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                HamishIconView(
                  icon: HamishIcon.mushaf,
                  size: 22,
                  color: AppColors.paper,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'المصحف كاملاً',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.paper,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double textScale = MediaQuery.textScalerOf(context).scale(1);
        if (constraints.maxWidth < 320 || textScale > 1.3) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [title, const SizedBox(height: 12), button],
          );
        }
        // على الهاتف العنوان والزر في سطر واحد بارتفاع
        // الرأس القديم نفسه فلا تنكمش الصفحة، واسم السورة
        // المفتوحة مكتوب في رأس صفحتها أصلاً؛ وعلى الواسعة
        // يبقى الشرح تحت العنوان كما كان.
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: constraints.maxWidth >= 700 ? title : heading,
            ),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 156),
              child: button,
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (_loading) {
      content = SingleChildScrollView(
        child: _stateCard(
          title: 'جارٍ تجهيز المصحف',
          body: 'لحظة هادئة… نفتح لك صفحته وفهرس سوره وبحث آياته '
              'من بيانات محفوظة على هاتفك.',
        ),
      );
    } else if (_failed) {
      content = SingleChildScrollView(
        child: _stateCard(
          title: 'تعذر فتح المصحف',
          body: 'لم نستطع تجهيز المصحف على هاتفك هذه المرة، '
              'ولم يضع موضعك المحفوظ. حاول مرة أخرى.',
        ),
      );
    } else if (_repository == null || _surah == null) {
      content = SingleChildScrollView(
        child: _stateCard(
          title: 'المصحف يجهز على هاتفك',
          body: 'جارٍ تجهيز المصحف على هاتفك، وستفتح صفحته هنا '
              'بفهرس السور والبحث والعلامات وآخر موضع وقفت عنده.',
        ),
      );
    } else {
      // لكل عمود تمريره الافتراضي المستقل بارتفاع الشاشة،
      // فلا تمرير واحد يبني السورة والفهرس كاملين دفعة
      // واحدة ولا يثقل فتح سورة كبيرة أبداً.
      content = LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          if (wide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 5, child: _page()),
                const SizedBox(width: 24),
                Expanded(flex: 4, child: _panel()),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _NarrowSwitch(
                showPage: _showPageOnNarrow,
                onChanged: (showPage) =>
                    setState(() => _showPageOnNarrow = showPage),
              ),
              const SizedBox(height: 14),
              Expanded(child: _showPageOnNarrow ? _page() : _panel()),
            ],
          );
        },
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(),
              const SizedBox(height: 16),
              Expanded(child: content),
            ],
          ),
        ),
      ),
    );
  }
}

class _PanelSwitch extends StatelessWidget {
  const _PanelSwitch({required this.tab, required this.onChanged});

  final _PanelTab tab;
  final ValueChanged<_PanelTab> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _SwitchHalf(
            label: 'فهرس السور',
            selected: tab == _PanelTab.surahs,
            onTap: () => onChanged(_PanelTab.surahs),
          ),
          _SwitchHalf(
            label: 'بحث في الآيات',
            selected: tab == _PanelTab.search,
            onTap: () => onChanged(_PanelTab.search),
          ),
        ],
      ),
    );
  }
}

class _NarrowSwitch extends StatelessWidget {
  const _NarrowSwitch({required this.showPage, required this.onChanged});

  final bool showPage;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _SwitchHalf(
            label: 'الصفحة',
            selected: showPage,
            onTap: () => onChanged(true),
          ),
          _SwitchHalf(
            label: 'فهرس السور والبحث',
            selected: !showPage,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }
}

class _SwitchHalf extends StatelessWidget {
  const _SwitchHalf({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        onTap: onTap,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(11),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: selected ? AppColors.mosque : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (selected) ...[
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
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        height: 1.25,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                        color: selected ? AppColors.paper : AppColors.ink,
                      ),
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
