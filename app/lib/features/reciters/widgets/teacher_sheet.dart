import 'dart:async';

import 'package:flutter/material.dart';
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

/// درس «تعلّم التلاوة» يفتح من الأسفل كما اعتمد: نص المصحف
/// كاملاً من بذرة Tanzil عبر مستودع المصحف، 114 سورة و6236
/// آية، باختيار سورة وآية بداية وبحث في السور والآيات، آية
/// كبيرة بهامش مذهب، تظليل كلمة كلمة مع بث الآية حياً مقطعاً
/// من ملف السورة الكامل على archive.org بتوقيتات مصدر آية بآية
/// عبر بوابة الصوت وحالة مشغلها الواحدة، تكرار وسرعة وإخفاء
/// واكشف وإتقان، ونسبة المصدر وترخيصه. تنزيل الآية المفردة أو
/// آيات السورة آية آية معطّل بصدق الآن وسبب التعطيل مكتوب في
/// اللوح نفسه، فلا ملف آية مفرد ينزّل كما هو بالمقطع الحي.
/// لا عينة سور ولا نص مكتوب في الواجهة.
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
  int _repeatTarget = 3;
  int _repeatDone = 0;
  String _speed = 'متوسطة';
  bool _hidden = false;
  bool _playing = false;
  String? _gatewayMessage;
  final Set<String> _mastered = <String>{};

  /// موضع الصوت المستكمل بسلاسة بين تحديثات المشغل، منه
  /// كلمة الآية الجارية، ونبض خفيف أثناء التشغيل وحده.
  final SmoothPosition _smooth = SmoothPosition();
  Timer? _ticker;

  /// كلمة الآية الجارية من موضع الصوت الفعلي داخل مدتها،
  /// و-1 بلا تشغيل لهذه الآية.
  int get _wordIndex {
    final state = widget.audioGateway.playbackState.value;
    if (!state.isCurrent(_currentRequest) ||
        state.duration <= Duration.zero ||
        (!state.isPlaying && !state.isPaused)) {
      return -1;
    }
    return wordIndexAt(_words, _smooth.fraction());
  }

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

  @override
  void initState() {
    super.initState();
    widget.audioGateway.playbackState.addListener(_onPlaybackChanged);
    // توقيتات الشيخ تجلب وتخزن عند فتح الدرس، فلا يحجب
    // جلبها بدء أول آية عند ضغط التشغيل.
    final AyahTeacher? teacher = widget.teacher.ayahTeacher;
    if (teacher != null) {
      unawaited(widget.audioGateway.ayahTimings(teacher));
    }
    unawaited(_load());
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
    });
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
      _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (mounted) {
          setState(() {});
        }
      });
    } else if (!state.isPlaying) {
      _ticker?.cancel();
      _ticker = null;
    }
    if (mine && state.completed && _playing) {
      // انتهاء الآية كاملة يقود التكرار وحده: يعيدها حتى
      // يكتمل هدف الترديد ثم يقف عند نهايتها بلا قطع.
      if (_repeatDone + 1 < _repeatTarget) {
        setState(() {
          _repeatDone++;
          _playing = false;
        });
        unawaited(widget.audioGateway.play(_currentRequest));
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
        'بطيئة' => 0.7,
        'عادية' => 1.7,
        _ => 1,
      };

  @override
  void dispose() {
    widget.audioGateway.playbackState.removeListener(_onPlaybackChanged);
    _ticker?.cancel();
    _searchDebounce?.cancel();
    _searchController.dispose();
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
    });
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
  }

  void _toggleFavorite() {
    setState(() => _favorite = !_favorite);
    widget.onToggleFavorite?.call();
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
                        : RichText(
                            textAlign: TextAlign.center,
                            textDirection: TextDirection.rtl,
                            text: TextSpan(
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 32,
                                height: 2,
                                color: AppColors.ink,
                              ),
                              children: [
                                for (var i = 0; i < _words.length; i++)
                                  TextSpan(
                                    text: i == _words.length - 1
                                        ? _words[i]
                                        : '${_words[i]} ',
                                    style: TextStyle(
                                      backgroundColor: i == _wordIndex
                                          ? AppColors.mist
                                          : null,
                                      color: i == _wordIndex
                                          ? AppColors.mosqueDark
                                          : _wordIndex >= 0 && i < _wordIndex
                                              ? AppColors.goldDark
                                              : AppColors.ink,
                                      fontWeight: i == _wordIndex
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                    ),
                                  ),
                                TextSpan(
                                  text: '  ﴿${_ayahIndex + 1}﴾',
                                  style: TextStyle(
                                    fontFamily: 'Amiri',
                                    fontSize: 22,
                                    color: AppColors.goldDark,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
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
                'التكرار $_repeatDone من $_repeatTarget، '
                'أتقنت ${_mastered.length} آية في هذا الدرس. '
                'الآية تكتمل كاملة ثم تتكرر، لا تقطع ولا توقف '
                'قبل تمامها.',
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
              const SizedBox(height: 12),
              // معطّلان بصدق: بالمقطع الحي لا ملف آية مفرد
              // ينزّل كما هو، والسبب مكتوب تحتهما حرفياً من
              // AyahMirrorAttribution.ayahDownloadBlockReason.
              const Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _ActionButton(
                    label: 'تنزيل هذه الآية غير متاح الآن',
                    icon: HamishIcon.download,
                    active: false,
                    onTap: null,
                  ),
                  _ActionButton(
                    label: 'تنزيل آيات السورة آية آية غير متاح الآن',
                    icon: HamishIcon.download,
                    active: false,
                    onTap: null,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                AyahMirrorAttribution.ayahDownloadBlockReason,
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
                  for (final count in [1, 3, 5, 10])
                    _ChoiceChip(
                      label: '$count مرات',
                      selected: _repeatTarget == count,
                      onTap: () => setState(() {
                        _repeatTarget = count;
                        _repeatDone = 0;
                      }),
                    ),
                ],
              ),
              const SectionTitle(title: 'سرعة الترديد'),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final speed in ['بطيئة', 'متوسطة', 'عادية'])
                    _ChoiceChip(
                      label: switch (speed) {
                        'بطيئة' => 'بطيئة نحو ٠٫٧×',
                        'متوسطة' => 'متوسطة ١×',
                        _ => 'سريعة نحو ١٫٧×',
                      },
                      selected: _speed == speed,
                      onTap: () {
                        setState(() => _speed = speed);
                        // تغيير السرعة أثناء الآية لا يقطعها
                        // ولا يعيدها؛ يطبق على موضعها الجاري.
                        unawaited(
                          widget.audioGateway.setSpeed(_speedValue),
                        );
                      },
                    ),
                ],
              ),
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
                    onTap: () => setState(() {
                      if (masteredHere) {
                        _mastered.remove(_masteryKey);
                      } else {
                        _mastered.add(_masteryKey);
                      }
                    }),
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
          child: Container(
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
          child: Container(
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
