import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:hamish_almushaf/core/data/arabic_search.dart'
    show normalizeArabic;
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/core/widgets/page_loading.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/live_follow.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/drawn_portrait.dart';
import 'package:hamish_almushaf/features/share_ayah/share_ayah_sheet.dart'
    show showShareAyahSheet;
import 'package:shared_preferences/shared_preferences.dart';

/// درس «تعلّم التلاوة» يفتح من الأسفل كما اعتمد: نص المصحف
/// كاملاً من بذرة Tanzil عبر مستودع المصحف، 114 سورة و6236
/// آية، باختيار سورة وآية بداية وبحث وانتقال سريع في السور
/// والآيات، آية كبيرة بهامش مذهب، تتبع آية وكلمة وحرف مع
/// موضع الصوت الفعلي عبر بوابة الصوت وحالة مشغلها الواحدة،
/// تكرار آية ومقطع بعدد مرات وسرعة، إخفاء واكشف وإتقان،
/// حفظ موضع وهدف يومي وتقدم لكل شيخ، تنزيل الآية المفردة
/// وآيات السورة آية آية ملف مصدرها نفسه إلى ذاكرة الهاتف
/// العامة بترخيصه CC BY-NC-ND 4.0 مع النسبة وبلا تعديل
/// فتظهر منزّلة وتشغّل بلا إنترنت، مشاركة الآية صورة ونسخاً
/// بنسبتها، ونسبة المصدر وترخيصه. الآية تكتمل كاملة فلا
/// قطع ولا انتقال قبل انتهائها الفعلي. لا عينة سور ولا نص
/// مكتوب في الواجهة.
class TeacherSheet extends StatefulWidget {
  const TeacherSheet({
    super.key,
    required this.teacher,
    required this.audioGateway,
    this.repository,
    this.favorite = false,
    this.onToggleFavorite,
  });

  final Reciter teacher;
  final ReciterAudioGateway audioGateway;

  /// مستودع المصحف؛ يمرره الهيكل إن شاركه، وبلا تمرير ينشأ
  /// مستودع بذرة Tanzil الحقيقي هنا عند فتح اللوح.
  final QuranRepository? repository;
  final bool favorite;
  final VoidCallback? onToggleFavorite;

  @override
  State<TeacherSheet> createState() => _TeacherSheetState();
}

class _TeacherSheetState extends State<TeacherSheet> {
  late bool _favorite = widget.favorite;
  late final QuranRepository _repository =
      widget.repository ?? SqliteQuranRepository.app();
  final TextEditingController _searchController = TextEditingController();

  List<Surah> _surahs = const <Surah>[];
  List<Ayah> _ayahs = const <Ayah>[];
  List<SearchHit> _searchHits = const <SearchHit>[];
  bool _loading = true;
  bool _loadingAyahs = false;
  bool _loadFailed = false;
  bool _searching = false;
  bool _searchFailed = false;
  bool _searched = false;
  String _query = '';
  Timer? _searchDebounce;
  int _loadGeneration = 0;

  int _surahNumber = 1;
  int _ayahIndex = 0;

  /// هدف التكرار؛ صفر يعني بلا نهاية حتى يوقف الطالب بنفسه.
  int _repeatTarget = 3;
  int _repeatDone = 0;
  String _speed = 'متوسطة';
  bool _hidden = false;
  bool _playing = false;
  String? _gatewayMessage;
  final Set<String> _mastered = <String>{};

  /// تكرار مقطع: من آية إلى آية داخل السورة نفسها، ينتقل
  /// للآية التالية داخل المقطع بعد اكتمال الحالية وحدها،
  /// ويعيد المقطع من أوله حتى يكتمل عدد مراته.
  bool _segmentMode = false;
  int _segmentFrom = 1;
  int _segmentTo = 5;

  /// هدف إتقان اليوم وعدد ما أتقن اليوم فعلاً، يحفظان مع
  /// الموضع والتقدم فيعود الدرس كما ترك.
  int _dailyGoal = 5;
  int _masteredToday = 0;
  String _goalDate = '';

  /// تنزيل آيات السورة آية آية جارٍ الآن وتقدمه وإلغاؤه.
  bool _downloadingSurah = false;
  bool _cancelSurahDownload = false;
  int _surahDownloadDone = 0;
  int _surahDownloadTotal = 0;
  String? _downloadMessage;

  final TextEditingController _jumpController = TextEditingController();
  String? _jumpMessage;

  /// موضع الصوت المستكمل بسلاسة بين تحديثات المشغل، منه
  /// كلمة الآية الجارية، ونبض خفيف أثناء التشغيل وحده.
  final SmoothPosition _smooth = SmoothPosition();
  Timer? _ticker;

  /// كلمة الآية الجارية وكسر تقدمها من موضع الصوت الفعلي
  /// داخل مدتها، وفهرس -1 بلا تشغيل لهذه الآية. به يمسح
  /// التظليل الكلمة حرفاً حرفاً بلا قفز ولا سبق للصوت.
  ({int wordIndex, double wordFraction}) get _sweep {
    final state = widget.audioGateway.playbackState.value;
    if (!state.isCurrent(_currentRequest) ||
        state.duration <= Duration.zero ||
        (!state.isPlaying && !state.isPaused)) {
      return (wordIndex: -1, wordFraction: 0);
    }
    return wordSweepAt(_words, _smooth.fraction());
  }

  int get _wordIndex => _sweep.wordIndex;

  Surah? get _surah {
    for (final Surah surah in _surahs) {
      if (surah.id == _surahNumber) {
        return surah;
      }
    }
    return null;
  }

  /// عدد آيات السورة الحالية من مصحفك على هاتفك، وجدول المرآة
  /// احتياط قبل اكتمال التحميل لعرض التقدم وحده.
  int get _ayahCount => _surah?.ayahCount ?? kSurahAyahCounts[_surahNumber - 1];

  int get _totalAyahs =>
      _surahs.fold<int>(0, (int sum, Surah surah) => sum + surah.ayahCount);

  bool get _hasAyah => _ayahIndex >= 0 && _ayahIndex < _ayahs.length;

  String get _ayahText => _hasAyah ? _ayahs[_ayahIndex].textUthmani : '';

  /// السور المطابقة لبحث الاختيار: بالاسم مطبّعاً أو بالرقم.
  List<Surah> get _filteredSurahs {
    final String query = _query.trim();
    if (query.isEmpty) {
      return _surahs;
    }
    final String normalized = normalizeArabic(query);
    return <Surah>[
      for (final Surah surah in _surahs)
        if (surah.id.toString() == query ||
            normalizeArabic(surah.nameAr).contains(normalized))
          surah,
    ];
  }

  List<String> get _words => _ayahText.split(' ');
  String get _masteryKey => '$_surahNumber:${_ayahIndex + 1}';

  /// طلب الآية الحالية: مقطعها الحي من ملف السورة الكامل
  /// بتوقيتات المصدر، لا ملف آية مفرد ولا رابط فارغ.
  AudioTrackRequest get _currentRequest => _requestFor(_ayahIndex + 1);

  AudioTrackRequest _requestFor(int ayahNumber) =>
      AudioTrackRequest.forTeacherAyah(
        widget.teacher,
        _surahNumber,
        ayahNumber,
      );

  String get _prefsKey => 'teacher_lesson_v1_${widget.teacher.id}';

  static String get _today {
    final DateTime now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  /// يستعيد موضع الدرس وهدفه وتقدمه لهذا الشيخ: السورة
  /// والآية وعدد التكرار والسرعة والمقطع والآيات المتقنة
  /// وهدف اليوم، فيكمل الطالب من حيث وقف ولو أغلق التطبيق.
  Future<void> _restoreLesson() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (!mounted) {
        return;
      }
      final int surah = prefs.getInt('${_prefsKey}_surah') ?? 1;
      final int ayah = prefs.getInt('${_prefsKey}_ayah') ?? 1;
      setState(() {
        _surahNumber = surah.clamp(1, 114);
        _ayahIndex =
            (ayah - 1).clamp(0, kSurahAyahCounts[_surahNumber - 1] - 1);
        _repeatTarget = prefs.getInt('${_prefsKey}_repeat') ?? 3;
        _speed = prefs.getString('${_prefsKey}_speed') ?? 'متوسطة';
        _segmentMode = prefs.getBool('${_prefsKey}_segment') ?? false;
        _segmentFrom = (prefs.getInt('${_prefsKey}_segment_from') ?? 1)
            .clamp(1, kSurahAyahCounts[_surahNumber - 1]);
        _segmentTo = (prefs.getInt('${_prefsKey}_segment_to') ?? 5)
            .clamp(_segmentFrom, kSurahAyahCounts[_surahNumber - 1]);
        _mastered
          ..clear()
          ..addAll(
              prefs.getStringList('${_prefsKey}_mastered') ?? const <String>[]);
        _dailyGoal = prefs.getInt('${_prefsKey}_goal') ?? 5;
        _goalDate = prefs.getString('${_prefsKey}_goal_date') ?? _today;
        _masteredToday = _goalDate == _today
            ? (prefs.getInt('${_prefsKey}_goal_done') ?? 0)
            : 0;
        _goalDate = _today;
      });
    } on Object {
      // تعذر استعادة الدرس لا يمنع فتحه من أول المصحف.
    }
  }

  /// يحفظ موضع الدرس وهدفه وتقدمه فور كل تغيير.
  Future<void> _saveLesson() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt('${_prefsKey}_surah', _surahNumber);
      await prefs.setInt('${_prefsKey}_ayah', _ayahIndex + 1);
      await prefs.setInt('${_prefsKey}_repeat', _repeatTarget);
      await prefs.setString('${_prefsKey}_speed', _speed);
      await prefs.setBool('${_prefsKey}_segment', _segmentMode);
      await prefs.setInt('${_prefsKey}_segment_from', _segmentFrom);
      await prefs.setInt('${_prefsKey}_segment_to', _segmentTo);
      await prefs.setStringList(
        '${_prefsKey}_mastered',
        _mastered.toList()..sort(),
      );
      await prefs.setInt('${_prefsKey}_goal', _dailyGoal);
      await prefs.setString('${_prefsKey}_goal_date', _goalDate);
      await prefs.setInt('${_prefsKey}_goal_done', _masteredToday);
    } on Object {
      // تعذر الحفظ لا يوقف الدرس؛ يعاد عند التغيير التالي.
    }
  }

  /// يفحص ما نزّل فعلاً من آيات السورة الحالية في ذاكرة
  /// الهاتف العامة فتظهر منزّلة بحجمها ولو نزّلت في جلسة
  /// سابقة، بلا حجب للدرس.
  void _refreshDownloaded() {
    final ReciterAudioGateway gateway = widget.audioGateway;
    if (gateway is! ReciterDownloadManager) {
      return;
    }
    final int count = kSurahAyahCounts[_surahNumber - 1];
    unawaited(
      (gateway as ReciterDownloadManager)
          .refreshDownloadedStates(<AudioTrackRequest>[
        if (AyahAudioMirror.hasBasmala(_surahNumber)) _requestFor(0),
        for (int ayah = 1; ayah <= count; ayah++) _requestFor(ayah),
      ]),
    );
  }

  @override
  void initState() {
    super.initState();
    widget.audioGateway.playbackState.addListener(_onPlaybackChanged);
    widget.audioGateway.downloadStates.addListener(_onDownloadsChanged);
    // توقيتات الشيخ تجلب وتخزن عند فتح الدرس، فلا يحجب
    // جلبها بدء أول آية عند ضغط التشغيل.
    final AyahTeacher? teacher = widget.teacher.ayahTeacher;
    if (teacher != null) {
      unawaited(widget.audioGateway.ayahTimings(teacher));
    }
    unawaited(() async {
      await _restoreLesson();
      await _load();
      _refreshDownloaded();
    }());
  }

  void _onDownloadsChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  /// تحميل السور الـ114 وآيات سورة البداية من بذرة Tanzil.
  /// يتعافى وحده من تعثر عابر بثلاث محاولات قبل إظهار
  /// زر إعادة المحاولة، فلا تقف الآيات غائبة عند أول هفوة.
  Future<void> _load({int attempt = 0}) async {
    final int generation = ++_loadGeneration;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final List<Surah> surahs = await _repository.surahs();
      final List<Ayah> ayahs = await _repository.ayahsInSurah(_surahNumber);
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      setState(() {
        _surahs = surahs;
        _ayahs = ayahs;
        _loading = false;
      });
    } on Object {
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      if (attempt < 2) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
        if (mounted && generation == _loadGeneration) {
          await _load(attempt: attempt + 1);
        }
        return;
      }
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  /// اختيار سورة وآية بداية منها، بتحميل آياتها من البذرة.
  Future<void> _selectSurah(int surahNumber, {int ayahNo = 1}) async {
    _stopPlayback();
    final int generation = ++_loadGeneration;
    setState(() {
      _surahNumber = surahNumber;
      _ayahIndex = ayahNo - 1;
      _repeatDone = 0;
      _hidden = false;
      _loadingAyahs = true;
      _loadFailed = false;
      final int count = kSurahAyahCounts[surahNumber - 1];
      _segmentFrom = _segmentFrom.clamp(1, count);
      _segmentTo = _segmentTo.clamp(_segmentFrom, count);
      _downloadMessage = null;
      _jumpMessage = null;
    });
    unawaited(_saveLesson());
    _refreshDownloaded();
    try {
      final List<Ayah> ayahs = await _repository.ayahsInSurah(surahNumber);
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      setState(() {
        _ayahs = ayahs;
        _ayahIndex = _ayahIndex.clamp(0, ayahs.isEmpty ? 0 : ayahs.length - 1);
        _loadingAyahs = false;
      });
    } on Object {
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _loadingAyahs = false;
          _loadFailed = true;
        });
      }
    }
  }

  /// بحث اختيار السورة فورياً، وبحث نص الآيات في البذرة
  /// كلها بعد مهلة قصيرة، بلا تشكيل كما في بحث المصحف.
  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    setState(() {
      _query = value;
      _searchFailed = false;
      if (value.trim().length < 2) {
        _searched = false;
        _searchHits = const <SearchHit>[];
      }
    });
    if (value.trim().length < 2) {
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_searchAyahs(value.trim()));
    });
  }

  Future<void> _searchAyahs(String query) async {
    setState(() => _searching = true);
    try {
      final List<SearchHit> hits = await _repository.search(query, limit: 20);
      if (!mounted || _searchController.text.trim() != query) {
        return;
      }
      setState(() {
        _searchHits = hits;
        _searched = true;
        _searching = false;
      });
    } on Object {
      if (mounted) {
        setState(() {
          _searching = false;
          _searchFailed = true;
        });
      }
    }
  }

  String _surahName(int surahId) {
    for (final Surah surah in _surahs) {
      if (surah.id == surahId) {
        return surah.nameAr;
      }
    }
    return 'سورة $surahId';
  }

  /// التظليل كلمة كلمة يتبع موضع الصوت الفعلي في حالة
  /// المشغل الواحدة مستكملاً بسلاسة، فلا يتحرك بلا صوت
  /// ولا يسبقه ولا يبقى مشتغلاً إذا أُوقف من موضع آخر.
  /// الآية تكتمل كاملة: لا تكرار ولا وقوف ولا انتقال إلا
  /// عند اكتمالها الفعلي في المشغل، وتغيير السرعة أو
  /// التكرار أو الإخفاء أثناءها لا يقطعها أبداً.
  void _onPlaybackChanged() {
    if (!mounted) {
      return;
    }
    final state = widget.audioGateway.playbackState.value;
    final mine = state.isCurrent(_currentRequest);
    if (mine) {
      _smooth.report(
        position: state.position,
        duration: state.duration,
        speed: state.speed,
        playing: state.isPlaying && !state.buffering,
      );
    }
    if (mine && state.isPlaying && !state.buffering && _ticker == null) {
      _ticker = Timer.periodic(const Duration(milliseconds: 50), (_) {
        if (mounted) {
          setState(() {});
        }
      });
    } else if (!state.isPlaying) {
      _ticker?.cancel();
      _ticker = null;
    }
    if (mine && state.completed && _playing) {
      // انتهاء الآية كاملة وحده يقود التكرار والانتقال:
      // داخل المقطع ينتقل للآية التالية بعد تمام الحالية،
      // وعند آخر المقطع يعيده من أوله حتى يكتمل عدد
      // مراته، وفي الآية المفردة يعيدها حتى هدف الترديد،
      // ثم يقف عند نهايتها بلا قطع ولا انتقال مبكر أبداً.
      final int ayahNo = _ayahIndex + 1;
      if (_segmentMode && ayahNo < _segmentTo) {
        setState(() {
          _ayahIndex++;
          _hidden = false;
        });
        unawaited(_saveLesson());
        unawaited(() async {
          await widget.audioGateway.setSpeed(_speedValue);
          await widget.audioGateway.play(_currentRequest);
        }());
      } else if (_repeatTarget == 0 || _repeatDone + 1 < _repeatTarget) {
        setState(() {
          _repeatDone++;
          if (_segmentMode) {
            _ayahIndex = _segmentFrom - 1;
            _hidden = false;
          }
        });
        unawaited(_saveLesson());
        unawaited(() async {
          await widget.audioGateway.setSpeed(_speedValue);
          await widget.audioGateway.play(_currentRequest);
        }());
      } else {
        setState(() {
          _repeatDone = _repeatTarget;
          _playing = false;
        });
      }
      return;
    }
    if (mine && state.isPlaying && !_playing) {
      setState(() {
        _playing = true;
        _gatewayMessage = null;
      });
    } else if ((!mine || !state.isPlaying) && _playing) {
      setState(() => _playing = false);
    } else if (mine) {
      setState(() {});
    }
    final message = mine &&
            (state.status == AudioPlaybackStatus.unavailable ||
                state.status == AudioPlaybackStatus.error)
        ? state.message
        : null;
    if (message != _gatewayMessage) {
      setState(() => _gatewayMessage = message);
    }
  }

  /// سرعة المشغل الفعلية لكل زر سرعة، وتظليل الكلمات يتبع
  /// موضع الصوت نفسه فتتبع السرعة تلقائياً بلا مؤقت موازٍ.
  double get _speedValue => switch (_speed) {
        'هادئة' => 0.5,
        'بطيئة' => 0.7,
        'أسرع' => 1.25,
        'عادية' => 1.7,
        _ => 1,
      };

  @override
  void dispose() {
    widget.audioGateway.playbackState.removeListener(_onPlaybackChanged);
    widget.audioGateway.downloadStates.removeListener(_onDownloadsChanged);
    _ticker?.cancel();
    _searchDebounce?.cancel();
    _searchController.dispose();
    _jumpController.dispose();
    super.dispose();
  }

  void _stopPlayback() {
    _ticker?.cancel();
    _ticker = null;
    final state = widget.audioGateway.playbackState.value;
    if (state.request?.reciterId == widget.teacher.id &&
        state.status != AudioPlaybackStatus.idle) {
      unawaited(widget.audioGateway.stop());
    }
    if (mounted) {
      setState(() => _playing = false);
    }
  }

  void _togglePlay() {
    if (!_hasAyah || _loadingAyahs) {
      return;
    }
    final state = widget.audioGateway.playbackState.value;
    if (state.isCurrent(_currentRequest) &&
        state.status == AudioPlaybackStatus.loading) {
      // الآية تجهز؛ ضغطة ثانية توقف تجهيزها ولا تعيد تحميلها،
      // وضغطة بعدها تستأنف طلبها نفسه من البوابة.
      unawaited(widget.audioGateway.pause());
      return;
    }
    if (_playing || (state.isCurrent(_currentRequest) && state.isPlaying)) {
      unawaited(widget.audioGateway.pause());
      return;
    }
    if (state.isCurrent(_currentRequest) &&
        state.isPaused &&
        !state.completed) {
      unawaited(widget.audioGateway.resume());
      return;
    }
    setState(() {
      _repeatDone = 0;
      _gatewayMessage = null;
      // بدء المقطع من أوله إن كان الموضع خارجه، ومن
      // الموضع نفسه إن كان داخله فيكمل الطالب مقطعه.
      if (_segmentMode &&
          (_ayahIndex + 1 < _segmentFrom || _ayahIndex + 1 > _segmentTo)) {
        _ayahIndex = _segmentFrom - 1;
        _hidden = false;
      }
    });
    unawaited(_saveLesson());
    unawaited(() async {
      await widget.audioGateway.setSpeed(_speedValue);
      await widget.audioGateway.play(_currentRequest);
    }());
  }

  void _goToAyah(int index) {
    _stopPlayback();
    setState(() {
      _ayahIndex = index < 0
          ? 0
          : index > _ayahs.length - 1
              ? _ayahs.length - 1
              : index;
      _repeatDone = 0;
      _hidden = false;
    });
    unawaited(_saveLesson());
  }

  /// انتقال سريع برقم آية داخل السورة الحالية، برسالة
  /// عربية صادقة إن خرج الرقم عن آياتها.
  void _jumpToAyah() {
    final int? ayahNo = int.tryParse(_jumpController.text.trim());
    if (ayahNo == null || ayahNo < 1 || ayahNo > _ayahCount) {
      setState(() {
        _jumpMessage =
            'اكتب رقم آية بين 1 و$_ayahCount من سورة ${_surah?.nameAr ?? ''}.';
      });
      return;
    }
    setState(() => _jumpMessage = null);
    _goToAyah(ayahNo - 1);
  }

  /// تنزيل هذه الآية وحدها إلى ذاكرة الهاتف العامة، أو
  /// إلغاء جاريها، أو حذف منزّلتها.
  Future<void> _downloadCurrentAyah() async {
    setState(() => _downloadMessage = null);
    await widget.audioGateway.download(_currentRequest);
    if (!mounted) {
      return;
    }
    final AudioDownloadState? state =
        widget.audioGateway.downloadStates.value[_currentRequest.key];
    setState(() {
      _downloadMessage = switch (state?.status) {
        AudioDownloadStatus.downloaded =>
          'نزّلت الآية ${_ayahIndex + 1} إلى هاتفك في '
              'Music/هامش المصحف، وتشغّل الآن بلا إنترنت.',
        AudioDownloadStatus.error ||
        AudioDownloadStatus.unavailable =>
          state?.message ?? 'تعذّر تنزيل الآية إلى هاتفك الآن، حاول مرة أخرى.',
        _ => null,
      };
    });
  }

  Future<void> _cancelCurrentDownload() async {
    final ReciterAudioGateway gateway = widget.audioGateway;
    if (gateway is ReciterDownloadManager) {
      await (gateway as ReciterDownloadManager).cancelDownload(_currentRequest);
    }
  }

  Future<void> _deleteCurrentDownload() async {
    final ReciterAudioGateway gateway = widget.audioGateway;
    if (gateway is ReciterDownloadManager) {
      final bool deleted = await (gateway as ReciterDownloadManager)
          .deleteDownload(_currentRequest);
      if (mounted) {
        setState(() {
          _downloadMessage = deleted
              ? 'حذفت الآية المنزّلة من هاتفك، وبثها وتكرارها يعملان كما هما.'
              : 'تعذّر حذف الآية المنزّلة الآن؛ حالتها الظاهرة هي الحقيقية.';
        });
      }
    }
  }

  /// تنزيل آيات السورة كلها آية آية ببسملتها حيث توجد،
  /// ملف مصدر كل آية كما هو إلى ذاكرة الهاتف العامة،
  /// بتقدم ظاهر وإلغاء يقف عند الآية الجارية، وما نزّل
  /// قبلاً لا يعاد جلبه.
  Future<void> _downloadSurahAyahs() async {
    if (_downloadingSurah) {
      setState(() => _cancelSurahDownload = true);
      await _cancelCurrentDownload();
      return;
    }
    final int count = _ayahCount;
    final List<int> ayahs = <int>[
      if (AyahAudioMirror.hasBasmala(_surahNumber)) 0,
      for (int ayah = 1; ayah <= count; ayah++) ayah,
    ];
    setState(() {
      _downloadingSurah = true;
      _cancelSurahDownload = false;
      _surahDownloadDone = 0;
      _surahDownloadTotal = ayahs.length;
      _downloadMessage = null;
    });
    int failed = 0;
    for (final int ayah in ayahs) {
      if (_cancelSurahDownload || !mounted) {
        break;
      }
      final AudioTrackRequest request = _requestFor(ayah);
      await widget.audioGateway.download(request);
      if (!mounted) {
        return;
      }
      final AudioDownloadStatus? status =
          widget.audioGateway.downloadStates.value[request.key]?.status;
      if (status == AudioDownloadStatus.error ||
          status == AudioDownloadStatus.unavailable) {
        failed++;
      }
      setState(() => _surahDownloadDone++);
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _downloadingSurah = false;
      _downloadMessage = _cancelSurahDownload
          ? 'أوقف تنزيل آيات السورة عند $_surahDownloadDone من '
              '$_surahDownloadTotal، وما نزّل باقٍ على هاتفك ويشغّل بلا إنترنت.'
          : failed == 0
              ? 'نزّلت آيات سورة ${_surah?.nameAr ?? ''} كلها آية آية '
                  'إلى هاتفك، وتشغّل بلا إنترنت.'
              : 'نزّل ما أمكن من آيات السورة وتعذر $failed منها الآن؛ '
                  'حاول مرة أخرى فيكمل من حيث وقف بلا إعادة ما نزّل.';
    });
    _refreshDownloaded();
  }

  /// عدد آيات السورة الحالية المنزّلة فعلاً على الهاتف
  /// ببسملتها، من حالة التنزيل الحقيقية لا من ادعاء.
  int get _surahDownloadedCount {
    final Map<String, AudioDownloadState> states =
        widget.audioGateway.downloadStates.value;
    int downloaded = 0;
    final int count = kSurahAyahCounts[_surahNumber - 1];
    for (int ayah = AyahAudioMirror.hasBasmala(_surahNumber) ? 0 : 1;
        ayah <= count;
        ayah++) {
      if (states[_requestFor(ayah).key]?.isDownloaded ?? false) {
        downloaded++;
      }
    }
    return downloaded;
  }

  int get _surahDownloadTotalCount =>
      _ayahCount + (AyahAudioMirror.hasBasmala(_surahNumber) ? 1 : 0);

  /// مشاركة الآية صورة بهوية الهامش من لوح المشاركة نفسه.
  void _shareAyahImage() {
    final Surah? surah = _surah;
    if (surah == null || !_hasAyah) {
      return;
    }
    unawaited(
      showShareAyahSheet(context, surah: surah, ayah: _ayahs[_ayahIndex]),
    );
  }

  /// نسخ نص الآية مع سورتها ورقمها وشيخها ومصدر تلاوتها
  /// وترخيصها، جاهزاً للصق والمشاركة.
  Future<void> _copyAyah() async {
    if (!_hasAyah) {
      return;
    }
    const String notice = AyahMirrorAttribution.notice;
    const String sourceUrl = AyahMirrorAttribution.sourceUrl;
    await Clipboard.setData(
      ClipboardData(
        text: '$_ayahText ﴿${_ayahIndex + 1}﴾\n'
            'سورة ${_surah?.nameAr ?? _surahNumber}، الآية '
            '${_ayahIndex + 1}، بتلاوة ${widget.teacher.name}.\n'
            '$notice\n$sourceUrl',
      ),
    );
    if (mounted) {
      setState(() {
        _downloadMessage = 'نسخت الآية بنسبتها، الصقها حيث تشاركها.';
      });
    }
  }

  void _toggleFavorite() {
    setState(() => _favorite = !_favorite);
    widget.onToggleFavorite?.call();
  }

  /// نص الآية مقاطع تظليل: كلمات مضت مذهبة، والكلمة
  /// الجارية يمسحها التظليل حرفاً حرفاً بمقدار ما نطق
  /// منها فعلاً، وما بعدها بحبره، فالتتبع آية وكلمة
  /// وحرف مع موضع الصوت بلا قفز ولا سبق.
  List<TextSpan> _ayahSpans() {
    final ({int wordIndex, double wordFraction}) sweep = _sweep;
    final List<TextSpan> spans = <TextSpan>[];
    for (int i = 0; i < _words.length; i++) {
      final String word = _words[i];
      final String suffix = i == _words.length - 1 ? '' : ' ';
      if (i == sweep.wordIndex) {
        final List<String> clusters = letterClusters(word);
        final List<double> letters = letterSweep(word, sweep.wordFraction);
        for (int j = 0; j < clusters.length; j++) {
          spans.add(
            TextSpan(
              text: clusters[j],
              style: TextStyle(
                backgroundColor: AppColors.mist.withValues(
                  alpha: 0.25 + 0.75 * letters[j],
                ),
                color: AppColors.mosqueDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }
        if (suffix.isNotEmpty) {
          spans.add(const TextSpan(text: ' '));
        }
      } else {
        spans.add(
          TextSpan(
            text: '$word$suffix',
            style: TextStyle(
              color: sweep.wordIndex >= 0 && i < sweep.wordIndex
                  ? AppColors.goldDark
                  : AppColors.ink,
              fontWeight: FontWeight.w400,
            ),
          ),
        );
      }
    }
    spans.add(
      TextSpan(
        text: '  ﴿${_ayahIndex + 1}﴾',
        style: TextStyle(
          fontFamily: 'Amiri',
          fontSize: 22,
          color: AppColors.goldDark,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.92;
    final masteredHere = _mastered.contains(_masteryKey);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 52,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.gold, width: 2.5),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: DrawnPortrait(
                      seed: widget.teacher.portraitSeed,
                      photoAsset: widget.teacher.photoAsset,
                      height: 96,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            widget.teacher.name,
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        Text(
                          'تعلّم التلاوة · مصحف كامل 114 سورة · آية آية',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.goldDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.onToggleFavorite != null) ...[
                    const SizedBox(width: 10),
                    Semantics(
                      button: true,
                      selected: _favorite,
                      label: _favorite
                          ? 'إزالة ${widget.teacher.name} من المفضلين'
                          : 'جعل ${widget.teacher.name} مفضلاً',
                      onTap: _toggleFavorite,
                      child: ExcludeSemantics(
                        child: InkWell(
                          onTap: _toggleFavorite,
                          customBorder: const CircleBorder(),
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _favorite
                                  ? AppColors.mist
                                  : AppColors.paperWarm,
                              border: Border.all(color: AppColors.goldDark),
                            ),
                            child: Center(
                              child: HamishIconView(
                                icon: HamishIcon.star,
                                size: 28,
                                color: _favorite
                                    ? AppColors.goldDark
                                    : AppColors.mosque,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              MarginFrame(
                marginLabel: 'الآية ${_ayahIndex + 1}',
                child: !_hasAyah
                    ? Text(
                        'جارٍ تحميل الآية من مصحفك على هاتفك، لحظة هادئة…',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 17,
                          height: 1.7,
                          color: AppColors.ink,
                        ),
                      )
                    : _hidden
                        ? Column(
                            children: [
                              Text(
                                'الآية مخفية لتسمع وتردد من حفظك.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 17,
                                  height: 1.7,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 56,
                                child: FilledButton(
                                  onPressed: () =>
                                      setState(() => _hidden = false),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.mosque,
                                    foregroundColor: AppColors.paper,
                                    textStyle: const TextStyle(
                                      fontFamily: 'IBMPlexSansArabic',
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  child: const Text('اكشف الآية'),
                                ),
                              ),
                            ],
                          )
                        : AnimatedSwitcher(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 320),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder:
                                (Widget child, Animation<double> animation) {
                              return FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, 0.04),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              );
                            },
                            child: RichText(
                              key: ValueKey<String>(
                                '$_surahNumber:${_ayahIndex + 1}',
                              ),
                              textAlign: TextAlign.center,
                              textDirection: TextDirection.rtl,
                              text: TextSpan(
                                style: TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: 32,
                                  height: 2,
                                  color: AppColors.ink,
                                ),
                                children: _ayahSpans(),
                              ),
                            ),
                          ),
              ),
              if (_wordIndex >= 0) ...[
                const SizedBox(height: 10),
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: _smooth.fraction()),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  curve: Curves.linear,
                  builder: (BuildContext context, double value, _) {
                    return LinearProgressIndicator(
                      value: value,
                      minHeight: 4,
                      backgroundColor: AppColors.mist,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(AppColors.mosque),
                    );
                  },
                ),
              ],
              const SizedBox(height: 14),
              Text(
                'تقدم الدرس: سورة ${_surah?.nameAr ?? _surahNumber}، '
                'الآية ${_ayahIndex + 1} من $_ayahCount، '
                '${_segmentMode ? 'المقطع من $_segmentFrom إلى $_segmentTo، ' : ''}'
                'التكرار $_repeatDone من '
                '${_repeatTarget == 0 ? 'بلا نهاية' : _repeatTarget}، '
                'أتقنت ${_mastered.length} آية في هذا الدرس، '
                'وهدف اليوم $_masteredToday من $_dailyGoal آية. '
                'الآية تكتمل كاملة ثم تتكرر أو ينتقل داخل '
                'المقطع، لا تقطع ولا توقف قبل تمامها.',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 56,
                      child: FilledButton.icon(
                        onPressed: _togglePlay,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.mosque,
                          foregroundColor: AppColors.paper,
                          textStyle: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        icon: HamishIconView(
                          icon: _playing ? HamishIcon.pause : HamishIcon.play,
                          size: 24,
                          color: AppColors.paper,
                        ),
                        label: Text(
                          _playing ? 'إيقاف الترديد' : 'شغّل وردد مع الشيخ',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_gatewayMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  _gatewayMessage!,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mosque,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _ActionButton(
                    label: _hidden ? 'الآية مخفية' : 'إخفاء الآية',
                    icon: HamishIcon.star,
                    active: _hidden,
                    onTap: () => setState(() => _hidden = !_hidden),
                  ),
                  _ActionButton(
                    label: 'السابق',
                    icon: HamishIcon.chevron,
                    flipIcon: true,
                    active: false,
                    onTap:
                        _ayahIndex > 0 ? () => _goToAyah(_ayahIndex - 1) : null,
                  ),
                  _ActionButton(
                    label: 'التالي',
                    icon: HamishIcon.chevron,
                    active: false,
                    onTap: _ayahIndex < _ayahs.length - 1
                        ? () => _goToAyah(_ayahIndex + 1)
                        : null,
                  ),
                  _ActionButton(
                    label: masteredHere
                        ? 'أتقنت هذه الآية'
                        : 'أتقنت هذه الآية؟ علّمها',
                    icon: HamishIcon.check,
                    active: masteredHere,
                    onTap: () {
                      setState(() {
                        if (_goalDate != _today) {
                          _goalDate = _today;
                          _masteredToday = 0;
                        }
                        if (masteredHere) {
                          _mastered.remove(_masteryKey);
                          if (_masteredToday > 0) {
                            _masteredToday--;
                          }
                        } else {
                          _mastered.add(_masteryKey);
                          _masteredToday++;
                        }
                      });
                      unawaited(_saveLesson());
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // تنزيل فعلي: ملف المصدر نفسه إلى ذاكرة الهاتف
              // العامة، بحالته الحقيقية من بوابة الصوت:
              // جارٍ بتقدمه، أو منزّل بحجمه، أو خطأ برسائله.
              Builder(
                builder: (BuildContext context) {
                  final AudioDownloadState? state = widget
                      .audioGateway.downloadStates.value[_currentRequest.key];
                  final bool downloaded = state?.isDownloaded ?? false;
                  final bool downloading = state?.isDownloading ?? false;
                  final int percent = ((state?.progress ?? 0) * 100).round();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _ActionButton(
                            label: downloaded
                                ? 'الآية منزّلة على هاتفك'
                                    '${state?.sizeBytes != null ? ' · ${formatDownloadSize(state!.sizeBytes!)}' : ''}'
                                : downloading
                                    ? 'جارٍ تنزيل الآية $percent٪ · اضغط للإلغاء'
                                    : 'تنزيل هذه الآية',
                            icon: downloaded
                                ? HamishIcon.check
                                : HamishIcon.download,
                            active: downloaded,
                            onTap: !_hasAyah
                                ? null
                                : downloaded
                                    ? null
                                    : downloading
                                        ? () => unawaited(
                                              _cancelCurrentDownload(),
                                            )
                                        : () => unawaited(
                                              _downloadCurrentAyah(),
                                            ),
                          ),
                          if (downloaded)
                            _ActionButton(
                              label: 'حذف الآية المنزّلة',
                              icon: HamishIcon.chevron,
                              active: false,
                              onTap: () => unawaited(_deleteCurrentDownload()),
                            ),
                          _ActionButton(
                            label: _downloadingSurah
                                ? 'جارٍ تنزيل آيات السورة '
                                    '$_surahDownloadDone من '
                                    '$_surahDownloadTotal · اضغط للإيقاف'
                                : 'تنزيل آيات السورة آية آية '
                                    '($_surahDownloadedCount من '
                                    '$_surahDownloadTotalCount منزّلة)',
                            icon: HamishIcon.download,
                            active: _downloadingSurah,
                            onTap: !_hasAyah
                                ? null
                                : () => unawaited(_downloadSurahAyahs()),
                          ),
                          _ActionButton(
                            label: 'مشاركة الآية صورة',
                            icon: HamishIcon.star,
                            active: false,
                            onTap: _hasAyah ? _shareAyahImage : null,
                          ),
                          _ActionButton(
                            label: 'نسخ الآية بنسبتها',
                            icon: HamishIcon.bookmark,
                            active: false,
                            onTap:
                                _hasAyah ? () => unawaited(_copyAyah()) : null,
                          ),
                        ],
                      ),
                      if (downloading || _downloadingSurah) ...[
                        const SizedBox(height: 10),
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(
                            end: _downloadingSurah && _surahDownloadTotal > 0
                                ? _surahDownloadDone / _surahDownloadTotal
                                : (state?.progress ?? 0),
                          ),
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          builder: (BuildContext context, double value, _) {
                            return LinearProgressIndicator(
                              value: value.clamp(0, 1).toDouble(),
                              minHeight: 5,
                              backgroundColor: AppColors.mist,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                AppColors.goldDark,
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  );
                },
              ),
              if (_downloadMessage != null) ...[
                const SizedBox(height: 10),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _downloadMessage!,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14,
                      height: 1.6,
                      fontWeight: FontWeight.w800,
                      color: AppColors.mosque,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                AyahMirrorAttribution.ayahDownloadNotice,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                  color: AppColors.goldDark,
                ),
              ),
              const SectionTitle(title: 'عدد مرات التكرار'),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final count in [1, 3, 5, 10, 0])
                    _ChoiceChip(
                      label: count == 0 ? 'بلا نهاية' : '$count مرات',
                      selected: _repeatTarget == count,
                      onTap: () {
                        setState(() {
                          _repeatTarget = count;
                          _repeatDone = 0;
                        });
                        unawaited(_saveLesson());
                      },
                    ),
                ],
              ),
              const SectionTitle(title: 'تكرار مقطع من السورة'),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _ChoiceChip(
                    label: 'آية واحدة',
                    selected: !_segmentMode,
                    onTap: () {
                      setState(() => _segmentMode = false);
                      unawaited(_saveLesson());
                    },
                  ),
                  _ChoiceChip(
                    label: 'مقطع من آية إلى آية',
                    selected: _segmentMode,
                    onTap: () {
                      setState(() {
                        _segmentMode = true;
                        _segmentFrom = _ayahIndex + 1;
                        _segmentTo = (_ayahIndex + 5).clamp(1, _ayahCount);
                        if (_segmentTo < _segmentFrom) {
                          _segmentTo = _segmentFrom;
                        }
                      });
                      unawaited(_saveLesson());
                    },
                  ),
                ],
              ),
              if (_segmentMode) ...[
                const SizedBox(height: 10),
                Text(
                  'المقطع من الآية $_segmentFrom إلى الآية '
                  '$_segmentTo: كل آية تكتمل كاملة ثم ينتقل '
                  'للتالية داخل المقطع، ويعيد المقطع من أوله '
                  'بعدد مرات التكرار فوقه.',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    height: 1.6,
                    fontWeight: FontWeight.w700,
                    color: AppColors.goldDark,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _ActionButton(
                      label: 'بداية المقطع: الآية الحالية',
                      icon: HamishIcon.bookmark,
                      active: _segmentFrom == _ayahIndex + 1,
                      onTap: () {
                        setState(() {
                          _segmentFrom = _ayahIndex + 1;
                          if (_segmentTo < _segmentFrom) {
                            _segmentTo = _segmentFrom;
                          }
                        });
                        unawaited(_saveLesson());
                      },
                    ),
                    _ActionButton(
                      label: 'نهاية المقطع: الآية الحالية',
                      icon: HamishIcon.check,
                      active: _segmentTo == _ayahIndex + 1,
                      onTap: () {
                        setState(() {
                          _segmentTo = _ayahIndex + 1;
                          if (_segmentFrom > _segmentTo) {
                            _segmentFrom = _segmentTo;
                          }
                        });
                        unawaited(_saveLesson());
                      },
                    ),
                  ],
                ),
              ],
              const SectionTitle(title: 'هدف إتقان اليوم'),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final goal in [3, 5, 10, 20])
                    _ChoiceChip(
                      label: '$goal آيات اليوم',
                      selected: _dailyGoal == goal,
                      onTap: () {
                        setState(() => _dailyGoal = goal);
                        unawaited(_saveLesson());
                      },
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  end: _dailyGoal == 0
                      ? 0
                      : (_masteredToday / _dailyGoal).clamp(0, 1).toDouble(),
                ),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                builder: (BuildContext context, double value, _) {
                  return LinearProgressIndicator(
                    value: value,
                    minHeight: 6,
                    backgroundColor: AppColors.mist,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(AppColors.goldDark),
                  );
                },
              ),
              const SizedBox(height: 6),
              Text(
                _masteredToday >= _dailyGoal
                    ? 'أتممت هدف اليوم: أتقنت $_masteredToday آية، '
                        'بارك الله فيك، واصل إن شئت.'
                    : 'تقدم هدف اليوم: أتقنت $_masteredToday من '
                        '$_dailyGoal آية، وموضعك وتقدمك محفوظان '
                        'لعودتك.',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.6,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
              const SectionTitle(title: 'سرعة الترديد'),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final speed in [
                    'هادئة',
                    'بطيئة',
                    'متوسطة',
                    'أسرع',
                    'عادية',
                  ])
                    _ChoiceChip(
                      label: switch (speed) {
                        'هادئة' => 'هادئة نحو ٠٫٥×',
                        'بطيئة' => 'بطيئة نحو ٠٫٧×',
                        'متوسطة' => 'متوسطة ١×',
                        'أسرع' => 'أسرع قليلاً ١٫٢٥×',
                        _ => 'سريعة نحو ١٫٧×',
                      },
                      selected: _speed == speed,
                      onTap: () {
                        setState(() => _speed = speed);
                        unawaited(_saveLesson());
                        // تغيير السرعة أثناء الآية لا يقطعها
                        // ولا يعيدها؛ يطبق على موضعها الجاري.
                        unawaited(
                          widget.audioGateway.setSpeed(_speedValue),
                        );
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),
              ExpansionTile(
                key: const ValueKey<String>('teacher-picker'),
                initiallyExpanded: true,
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 8),
                title: Text(
                  'اختر السورة وآية البداية',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mosqueDark,
                  ),
                ),
                subtitle: Text(
                  'ابحث باسم سورة أو برقمها أو بكلمات من آية، '
                  'ثم اختر آية للبدء منها.',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    height: 1.6,
                    color: AppColors.goldDark,
                  ),
                ),
                children: [
                  if (_loading)
                    const SizedBox(
                      height: 420,
                      child: PageLoading(pageName: 'تعلّم التلاوة'),
                    )
                  else if (_loadFailed && _surahs.isEmpty) ...[
                    Text(
                      'تعذر تحميل نص المصحف من هاتفك الآن؛ '
                      'النص على هاتفك، حاول مرة أخرى.',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        height: 1.7,
                        fontWeight: FontWeight.w800,
                        color: AppColors.mosque,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 56,
                      child: FilledButton(
                        onPressed: () => unawaited(_load()),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.mosque,
                          foregroundColor: AppColors.paper,
                          textStyle: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: const Text('حاول تحميل المصحف مرة أخرى'),
                      ),
                    ),
                  ] else ...[
                    Text(
                      'في المصحف هنا ${_surahs.length} سورة '
                      'و$_totalAyahs آية، وآيات سورة '
                      '${_surah?.nameAr ?? _surahNumber} كلها '
                      '($_ayahCount آية) للدرس.',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        height: 1.6,
                        fontWeight: FontWeight.w700,
                        color: AppColors.goldDark,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      textInputAction: TextInputAction.search,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        color: AppColors.ink,
                      ),
                      decoration: InputDecoration(
                        labelText: 'بحث في المصحف',
                        hintText: 'ابحث عن سورة أو آية، مثل: الكهف '
                            'أو اياك نعبد',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 18,
                        ),
                        hintStyle: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          color: AppColors.goldDark,
                        ),
                        prefixIcon: Padding(
                          padding: const EdgeInsets.all(12),
                          child: HamishIconView(
                            icon: HamishIcon.search,
                            size: 24,
                            color: AppColors.mosque,
                          ),
                        ),
                        filled: true,
                        fillColor: AppColors.paperWarm,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: AppColors.goldDark),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: AppColors.goldDark),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: AppColors.mosque,
                            width: 1.6,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: OutlinedButton(
                        onPressed: _searchController.text.trim().isEmpty
                            ? null
                            : () {
                                _searchController.clear();
                                _onSearchChanged('');
                              },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.mosqueDark,
                          side: BorderSide(
                            color: AppColors.goldDark,
                            width: 1.4,
                          ),
                          textStyle: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: const Text('امسح بحث المصحف'),
                      ),
                    ),
                    if (_searching) ...[
                      const SizedBox(height: 10),
                      Text(
                        'جارٍ البحث في آيات المصحف كلها…',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ],
                    if (_searchFailed) ...[
                      const SizedBox(height: 10),
                      Text(
                        'تعذر بحث الآيات الآن؛ اختيار السورة وآية '
                        'البداية يعمل، وحاول البحث مرة أخرى.',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          height: 1.6,
                          fontWeight: FontWeight.w800,
                          color: AppColors.mosque,
                        ),
                      ),
                    ],
                    if (_searched && !_searching) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _searchHits.isEmpty
                              ? 'لا آية بهذه الكلمات في المصحف، جرّب '
                                  'كلمات أقصر بلا تشكيل.'
                              : 'آيات وجدت (${_searchHits.length})، '
                                  'اضغط آية لتبدأ الدرس منها:',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.goldDark,
                          ),
                        ),
                      ),
                      for (final SearchHit hit in _searchHits)
                        Semantics(
                          button: true,
                          label: 'ابدأ من سورة ${_surahName(hit.ayah.surahId)} '
                              'آية ${hit.ayah.ayahNo}: '
                              '${hit.ayah.textUthmani}',
                          child: ExcludeSemantics(
                            child: InkWell(
                              onTap: () => unawaited(
                                _selectSurah(
                                  hit.ayah.surahId,
                                  ayahNo: hit.ayah.ayahNo,
                                ),
                              ),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                margin: const EdgeInsets.only(top: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.paperWarm,
                                  border: Border.all(color: AppColors.gold),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'سورة ${_surahName(hit.ayah.surahId)} '
                                      '· آية ${hit.ayah.ayahNo}',
                                      style: TextStyle(
                                        fontFamily: 'IBMPlexSansArabic',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.mosque,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      hit.ayah.textUthmani,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Amiri',
                                        fontSize: 19,
                                        height: 1.8,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 14),
                    if (_filteredSurahs.isEmpty)
                      Text(
                        'لا سورة بهذا الاسم أو الرقم، جرّب اسماً أقصر.',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.goldDark,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final Surah surah in _filteredSurahs)
                            _ChoiceChip(
                              label: '${surah.id} ${surah.nameAr}',
                              selected: _surahNumber == surah.id,
                              onTap: () => unawaited(_selectSurah(surah.id)),
                            ),
                        ],
                      ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _jumpController,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.go,
                            onSubmitted: (_) => _jumpToAyah(),
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 16,
                              color: AppColors.ink,
                            ),
                            decoration: InputDecoration(
                              labelText: 'انتقال سريع لآية برقمها',
                              hintText: 'رقم بين 1 و$_ayahCount',
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 18,
                              ),
                              hintStyle: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                color: AppColors.goldDark,
                              ),
                              filled: true,
                              fillColor: AppColors.paperWarm,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide:
                                    BorderSide(color: AppColors.goldDark),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide:
                                    BorderSide(color: AppColors.goldDark),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: AppColors.mosque,
                                  width: 1.6,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 56,
                          child: FilledButton(
                            onPressed: _jumpToAyah,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.mosque,
                              foregroundColor: AppColors.paper,
                              textStyle: const TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            child: const Text('انتقل للآية'),
                          ),
                        ),
                      ],
                    ),
                    if (_jumpMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _jumpMessage!,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.mosque,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      'آية البداية من سورة ${_surah?.nameAr ?? ''}:',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_loadingAyahs)
                      Text(
                        'جارٍ تحميل آيات السورة من مصحفك على هاتفك، '
                        'لحظة هادئة…',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.goldDark,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var i = 0; i < _ayahs.length; i++)
                            _ChoiceChip(
                              label: 'آية ${i + 1}',
                              selected: _ayahIndex == i,
                              onTap: () => _goToAyah(i),
                            ),
                        ],
                      ),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              Text(
                AyahMirrorAttribution.notice,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.7,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 6),
              SelectableText(
                '${AyahMirrorAttribution.sourceUrl} · '
                'الترخيص ${AyahMirrorAttribution.licenseName}: '
                '${AyahMirrorAttribution.licenseUrl}',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.6,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 56,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.mosque,
                    side: BorderSide(color: AppColors.mosque, width: 1.4),
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('إنهاء الدرس وإغلاقه'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 56, minWidth: 76),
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
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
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

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
    this.flipIcon = false,
  });

  final String label;
  final HamishIcon icon;
  final bool active;
  final bool flipIcon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: active,
      label: enabled || label.contains('غير متاح الآن')
          ? label
          : '$label، غير متاح الآن',
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 56, minWidth: 118),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: active ? AppColors.mist : AppColors.paperWarm,
              border: Border.all(
                color: enabled ? AppColors.goldDark : AppColors.gold,
                width: 1.2,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                HamishIconView(
                  icon: icon,
                  flipHorizontal: flipIcon,
                  size: 24,
                  color: enabled ? AppColors.mosque : AppColors.goldDark,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: enabled ? AppColors.ink : AppColors.goldDark,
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
