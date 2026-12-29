import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/data/user_repository.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_feature_sheet.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_page.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_search.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/listen_sheet.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/surah_index.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/tafsir_sheet.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/word_by_word_sheet.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/live_follow.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/share_ayah/share_ayah.dart';

/// شاشة المصحف مربوطة ببيانات Tanzil الحقيقية عبر عقد
/// TANZIL_SLICE.md §9: فهرس السور كاملاً، آيات السورة بالنص العثماني
/// الحرفي، بحث الآيات بلا تشكيل بنتائجه ومواضعها، علامات وآخر موضع
/// من قاعدة المستخدم المنفصلة. على الشاشات الواسعة عمودان، وعلى
/// الضيقة مفتاح مكتوب بين الصفحة والفهرس، والتصميم المعتمد كما هو.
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
    with WidgetsBindingObserver {
  bool _loading = true;
  bool _failed = false;
  List<Surah> _surahs = const [];
  Surah? _surah;
  List<Ayah> _ayahs = const [];
  String _basmalaText = '';
  int _selectedAyahId = 1;
  Set<int> _bookmarkedAyahIds = <int>{};
  bool _showPageOnNarrow = true;

  /// متابعة التلاوة الحية في المصحف: شيخها وجيل جلستها،
  /// فلا يتقدم تقدمٌ من جلسة أوقفت ولا يقطع صوت بدأ من باب
  /// آخر. الموضع يستكمل بسلاسة بين تحديثات المشغل.
  CoreReciterAudioGateway? _ownedGateway;
  String? _followTeacherId;
  int _followGeneration = 0;
  String? _followRequestKey;
  final SmoothPosition _smooth = SmoothPosition();
  Timer? _followTicker;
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

  Ayah? get _selectedAyah {
    for (final ayah in _ayahs) {
      if (ayah.id == _selectedAyahId) return ayah;
    }
    return _ayahs.isEmpty ? null : _ayahs.first;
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
  Future<void> _openAyahById(int ayahId) async {
    final repository = _repository;
    if (repository == null) return;
    try {
      final ayah = await repository.ayahById(ayahId);
      final surah = _surahs.firstWhere(
        (item) => item.id == ayah.surahId,
        orElse: () => _surahs.first,
      );
      await _openSurah(surah, ayahId: ayah.id);
    } on Object {
      if (!mounted) return;
      _showMessage('تعذر فتح الآية المطلوبة، حاول مرة أخرى.');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gateway?.playbackState.removeListener(_onPlaybackChanged);
    _followTicker?.cancel();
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
  /// المصحف مغلقاً عند أول هفوة تجهيز على الجهاز.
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
    try {
      // الأساسي أولاً ومتوازياً: السور والبسملة. علامات المستخدم
      // وآخر موضعه تحسين لا شرط؛ تعذرهما لا يمنع فتح المصحف.
      final results = await Future.wait<Object?>(<Future<Object?>>[
        repository.surahs(),
        repository.ayahByRef(1, 1),
      ]);
      final surahs = results[0]! as List<Surah>;
      final basmala = results[1]! as Ayah;
      List<Bookmark> bookmarks = const <Bookmark>[];
      LastPosition? last;
      try {
        if (_userRepository != null) {
          bookmarks = await _userRepository!
              .bookmarks()
              .timeout(const Duration(seconds: 5));
          last = await _userRepository!
              .lastPosition()
              .timeout(const Duration(seconds: 5));
        }
      } on Object {
        bookmarks = const <Bookmark>[];
        last = null;
      }

      var surah = surahs.first;
      var selectedAyahId = surah.startAyahId;
      String? restoredNote;
      // طلب فتح صريح عند آية (ورد أو آية اليوم) يتقدم آخر موضع.
      final int? requestedAyahId = widget.initialAyahId;
      try {
        if (requestedAyahId != null) {
          final ayah = await repository.ayahById(requestedAyahId);
          surah = surahs.firstWhere(
            (item) => item.id == ayah.surahId,
            orElse: () => surahs.first,
          );
          selectedAyahId = ayah.id;
        } else if (last != null) {
          final ayah = await repository.ayahById(last.ayahId);
          surah = surahs.firstWhere(
            (item) => item.id == ayah.surahId,
            orElse: () => surahs.first,
          );
          selectedAyahId = ayah.id;
          restoredNote = 'فتحنا لك آخر موضع: سورة ${surah.nameAr}، '
              'الآية ${ayah.ayahNo}.';
        }
      } on Object {
        // موضع محفوظ تعذر فتحه: نفتح الفاتحة ولا نغلق المصحف.
        surah = surahs.first;
        selectedAyahId = surah.startAyahId;
        restoredNote = null;
      }
      final ayahs = await repository.ayahsInSurah(surah.id);
      if (!mounted) return;
      setState(() {
        _surahs = surahs;
        _basmalaText = basmala.textUthmani;
        _bookmarkedAyahIds = bookmarks.map((item) => item.ayahId).toSet();
        _surah = surah;
        _ayahs = ayahs;
        _selectedAyahId = selectedAyahId;
        _restoredNote = restoredNote;
        _loading = false;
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

  Future<void> _openSurah(Surah surah, {int? ayahId}) async {
    final repository = _repository;
    if (repository == null) return;
    try {
      final ayahs = await repository.ayahsInSurah(surah.id);
      if (!mounted) return;
      setState(() {
        _surah = surah;
        _ayahs = ayahs;
        _selectedAyahId = ayahId ?? surah.startAyahId;
        _showPageOnNarrow = true;
        _restoredNote = null;
      });
      _scheduleSaveLastPosition();
    } on Object {
      if (!mounted) return;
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
    if (state.isPlaying &&
        !state.buffering &&
        _isFollowing &&
        _followTicker == null) {
      _followTicker = Timer.periodic(
        const Duration(milliseconds: 100),
        (_) {
          if (mounted) {
            setState(() {});
          }
        },
      );
    } else if (!state.isPlaying || state.buffering) {
      _followTicker?.cancel();
      _followTicker = null;
    }
    if (!_isFollowing) {
      return;
    }
    final AudioTrackRequest? request = state.request;
    if (state.status == AudioPlaybackStatus.idle || request == null) {
      setState(() {
        _followTeacherId = null;
        _followRequestKey = null;
      });
      return;
    }
    if (request.reciterId != _followTeacherId || request.ayahNumber == null) {
      // تلاوة أخرى من باب آخر: المتابعة تنتهي والصوت يبقى.
      setState(() {
        _followTeacherId = null;
        _followRequestKey = null;
      });
      return;
    }
    if (state.completed && request.key == _followRequestKey) {
      final int generation = _followGeneration;
      _followRequestKey = null;
      unawaited(_advanceFollow(request, generation));
      return;
    }
    _followRequestKey = request.key;
    // مزامنة المختارة مع الجارية إن كانت في السورة المفتوحة.
    if (_surah?.id == request.surahNumber) {
      for (final Ayah ayah in _ayahs) {
        if (ayah.ayahNo == request.ayahNumber && ayah.id != _selectedAyahId) {
          setState(() => _selectedAyahId = ayah.id);
          _scheduleSaveLastPosition();
          break;
        }
      }
    }
    setState(() {});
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
        await _openSurah(next);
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

  /// بدء الاستماع والمتابعة مع شيخ من الآية المختارة.
  void _startFollow(Reciter teacher) {
    final Surah? surah = _surah;
    final Ayah? selected = _selectedAyah;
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
    unawaited(_ensureGateway().play(request));
  }

  void _stopFollow() {
    setState(() {
      _followTeacherId = null;
      _followRequestKey = null;
      _followGeneration++;
    });
    _followTicker?.cancel();
    _followTicker = null;
    unawaited(_ensureGateway().stop());
  }

  /// زر «استمع وتابع» أسفل الصفحة: يفتح لوح المشايخ من
  /// الأسفل، وإن كانت المتابعة جارية أوقفها.
  void _onListen() {
    if (_isFollowing) {
      _stopFollow();
      return;
    }
    final Surah? surah = _surah;
    final Ayah? selected = _selectedAyah;
    if (surah == null || selected == null) {
      return;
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
              _startFollow(teacher);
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

  /// آية المتابعة الجارية في السورة المفتوحة وكلمتها
  /// وكسر تقدمها، من حالة المشغل وموضعه المستكمل.
  ({int? ayahId, int wordIndex, double fraction}) get _followView {
    final AudioPlaybackState? state = _gateway?.playbackState.value;
    final AudioTrackRequest? request = state?.request;
    if (!_isFollowing ||
        state == null ||
        request == null ||
        request.ayahNumber == null ||
        _surah?.id != request.surahNumber) {
      return (ayahId: null, wordIndex: -1, fraction: 0);
    }
    Ayah? ayah;
    for (final Ayah item in _ayahs) {
      if (item.ayahNo == request.ayahNumber) {
        ayah = item;
        break;
      }
    }
    if (ayah == null) {
      return (ayahId: null, wordIndex: -1, fraction: 0);
    }
    final double fraction =
        state.duration > Duration.zero ? _smooth.fraction() : state.progress;
    return (
      ayahId: ayah.id,
      wordIndex: wordIndexAt(ayahWords(ayah.textUthmani), fraction),
      fraction: fraction,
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
    final userRepository = _userRepository;
    if (userRepository == null) {
      _showMessage('العلامات تحفظ على هاتفك بعد تجهيز بيانات المصحف.');
      return;
    }
    try {
      final saved = await userRepository.toggleBookmark(selected.id);
      if (!mounted) return;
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
    } on Object {
      if (!mounted) return;
      _showMessage('تعذر حفظ العلامة، حاول مرة أخرى.');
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

  String _surahNameOf(int surahId) {
    for (final surah in _surahs) {
      if (surah.id == surahId) return surah.nameAr;
    }
    return '$surahId';
  }

  void _openHit(SearchHit hit) {
    for (final surah in _surahs) {
      if (surah.id == hit.ayah.surahId) {
        unawaited(_openSurah(surah, ayahId: hit.ayah.id));
        return;
      }
    }
  }

  Widget _page() {
    final surah = _surah!;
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
        AyahPage(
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
          followWordIndex: _followView.wordIndex,
          followFraction: _followView.fraction,
          isListening: _isFollowing,
        ),
      ],
    );
  }

  Widget _panel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PanelSwitch(
          tab: _panelTab,
          onChanged: (tab) => setState(() => _panelTab = tab),
        ),
        const SizedBox(height: 14),
        if (_panelTab == _PanelTab.surahs)
          SurahIndex(
            surahs: _surahs,
            selectedId: _surah?.id ?? 1,
            onSelect: (surah) => unawaited(_openSurah(surah)),
          )
        else
          AyahSearch(
            repository: _repository!,
            surahNameOf: _surahNameOf,
            onOpenHit: _openHit,
          ),
      ],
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

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (_loading) {
      content = _stateCard(
        title: 'جارٍ تجهيز المصحف',
        body: 'لحظة هادئة… نفتح لك صفحته وفهرس سوره وبحث آياته '
            'من بيانات محفوظة على هاتفك.',
      );
    } else if (_failed) {
      content = _stateCard(
        title: 'تعذر فتح المصحف',
        body: 'لم نستطع تجهيز المصحف على هاتفك هذه المرة، '
            'ولم يضع موضعك المحفوظ. حاول مرة أخرى.',
      );
    } else if (_repository == null || _surah == null) {
      content = _stateCard(
        title: 'المصحف يجهز على هاتفك',
        body: 'جارٍ تجهيز المصحف على هاتفك، وستفتح صفحته هنا '
            'بفهرس السور والبحث والعلامات وآخر موضع وقفت عنده.',
      );
    } else {
      content = LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          if (wide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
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
              if (_showPageOnNarrow) _page() else _panel(),
            ],
          );
        },
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'المصحف',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _surah == null
                    ? 'صفحتك وفهرس السور وبحث الآيات في مكان واحد هادئ.'
                    : 'سورة ${_surah!.nameAr} مفتوحة، وآخر موضع محفوظ '
                        'على هاتفك.',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 16),
              content,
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
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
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
