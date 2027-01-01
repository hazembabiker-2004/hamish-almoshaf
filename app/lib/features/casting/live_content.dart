/// محتوى الواجهة الحية الكاملة من مصادر التطبيق الحقيقية
/// نفسها: مصحف Tanzil، كتالوج القراء، كتالوج المحاضرات
/// وحلقاتها الحية، أذكار حصن المسلم، ومواقيت مدينة
/// المستخدم المحفوظة. لا محتوى نموذجياً ولا روابط مخترعة،
/// وكل قسم يتعذر يرجع بملاحظة صادقة وحده ولا يسقط الباقي.
///
/// خصوصية: إحداثيات الموقع الدقيق لا ترسل إلى الشاشة
/// أبداً؛ اسم المدينة والمواقيت واتجاه القبلة فقط. روابط
/// صوت التلاوة والمحاضرة لا ترسل أيضاً؛ التشغيل يبدأ على
/// مشغل الهاتف ويبث صوته من خادمه المحلي.
library;

import 'dart:async';

import 'package:hamish_almushaf/core/app_version.dart';
import 'package:hamish_almushaf/core/audio/audio_models.dart';
import 'package:hamish_almushaf/core/audio/audio_player_service.dart';
import 'package:hamish_almushaf/core/audio/download_service.dart';
import 'package:hamish_almushaf/core/calendar/hijri_date.dart'
    show HijriDate, arabicIndicDigits, gregorianMonthNamesAr, weekdayNamesAr;
import 'package:hamish_almushaf/core/casting/casting_models.dart';
import 'package:hamish_almushaf/core/data/data.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widget_data_service.dart'
    show ayahOfDayRef;
import 'package:hamish_almushaf/core/theme/appearance_controller.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_binding.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_data.dart';
import 'package:hamish_almushaf/features/lectures/hisn_al_muslim_data.dart';
import 'package:hamish_almushaf/features/lectures/lectures_data.dart';
import 'package:hamish_almushaf/features/lectures/lectures_feed.dart';
import 'package:hamish_almushaf/features/lectures/lectures_models.dart';
import 'package:hamish_almushaf/features/names_duas/names_duas_models.dart';
import 'package:hamish_almushaf/features/names_duas/names_duas_repository.dart';
import 'package:hamish_almushaf/features/prayer/prayer_binding.dart';
import 'package:hamish_almushaf/features/prayer/prayer_data.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';

/// مزود محتوى الواجهة الحية ومنفذ أوامر تشغيلها من
/// الكتالوجات، يعيش مع قسم الأجهزة عمر التطبيق.
class CastingLiveContent {
  CastingLiveContent({
    QuranRepository? quranRepository,
    AdhkarRepository? adhkarRepository,
    CitiesRepository? citiesRepository,
    CoreReciterAudioGateway? reciterGateway,
    NamesDuasRepository? namesRepository,
    WirdRepository? wirdRepository,
    AppearanceController? appearance,
  })  : _quran = quranRepository ?? SqliteQuranRepository.app(),
        _adhkar = adhkarRepository ?? createAdhkarRepository(),
        _cities = citiesRepository ?? createCitiesRepository(),
        _injectedGateway = reciterGateway,
        _names = namesRepository ?? NamesDuasRepository(),
        _wird = wirdRepository ?? const SharedPreferencesWirdRepository(),
        _appearance = appearance ?? AppearanceController.shared;

  final QuranRepository _quran;
  final AdhkarRepository _adhkar;
  final CitiesRepository _cities;
  final CoreReciterAudioGateway? _injectedGateway;
  final NamesDuasRepository _names;
  final WirdRepository _wird;
  final AppearanceController _appearance;
  CoreReciterAudioGateway? _gateway;

  /// بوابة القراء تنشأ عند أول تشغيل من الشاشة وحده،
  /// فبناء المحتوى وحده لا يمس المشغل ولا قنواته.
  CoreReciterAudioGateway get _reciterGateway =>
      _gateway ??= _injectedGateway ?? CoreReciterAudioGateway();

  /// حلقات آخر بودكاست عرض حياً، بمعرفاتها المعروضة وحدها
  /// يقبل أمر التشغيل، فلا رابط غريب يصل المشغل من الشبكة.
  final Map<String, ({PodcastEpisode episode, String artist})> _episodes =
      <String, ({PodcastEpisode episode, String artist})>{};

  /// رقم عربي مشرقي كما يعرض في التطبيق، فلا أرقام
  /// غربية تنعكس على الشاشة الأخرى.
  String _ar(Object value) => arabicIndicDigits(value);

  /// يبني محتوى الصفحات التسع لحالة مشتركة واحدة.
  Future<Map<String, Object?>> build(CastingSharedState shared) async {
    final DateTime now = DateTime.now();
    final List<Map<String, Object?>> parts =
        await Future.wait<Map<String, Object?>>(<Future<Map<String, Object?>>>[
      _guarded('today', () => _today(now)),
      _guarded('mushaf', () => _mushaf(shared)),
      Future<Map<String, Object?>>.value(
        <String, Object?>{'recitation': _recitation()},
      ),
      _guarded('lectures', () => _lectures(shared)),
      _guarded('adhkar', () => _adhkarContent(shared)),
      _guarded('prayer', () => _prayer(now)),
      _guarded('names', () => _namesContent(shared)),
      _guarded('wird', () => _wirdContent(now)),
      _guarded('settings', _settingsContent),
    ]);
    return <String, Object?>{
      for (final Map<String, Object?> part in parts) ...part,
    };
  }

  Future<Map<String, Object?>> _guarded(
    String key,
    Future<Map<String, Object?>> Function() build,
  ) async {
    try {
      return <String, Object?>{key: await build()};
    } on Object {
      return <String, Object?>{
        key: <String, Object?>{
          'note': 'تعذر تحميل هذا القسم على الهاتف الآن؛ '
              'بقية الأقسام تعمل، وحاول ثانية بعد لحظات.',
        },
      };
    }
  }

  Future<Map<String, Object?>> _today(DateTime now) async {
    final HijriDate hijri = HijriDate.fromGregorian(now);
    final (int surahId, int ayahNo) = ayahOfDayRef(now);
    final Ayah ayah = await _quran.ayahByRef(surahId, ayahNo);
    final Surah surah = await _quran.surah(surahId);
    final Map<String, Object?> prayer = await _prayer(now);
    final ({String title, AdhkarCategory category}) timed =
        adhkarOfTheTime(now);
    final List<Dhikr> adhkar = await _adhkar.byCategory(timed.category);
    final Dhikr? dhikr =
        adhkar.isEmpty ? null : adhkar[now.day % adhkar.length];
    return <String, Object?>{
      'weekdayLabel': weekdayNamesAr[now.weekday - 1],
      'hijriLabel': '${arabicIndicDigits(hijri.day)} ${hijri.monthNameAr} '
          '${arabicIndicDigits(hijri.year)}هـ',
      'gregorianLabel': '${arabicIndicDigits(now.day)} '
          '${gregorianMonthNamesAr[now.month - 1]} '
          '${arabicIndicDigits(now.year)}م',
      'ayahOfDay': <String, Object?>{
        'refLabel': 'سورة ${surah.nameAr} · الآية '
            '${arabicIndicDigits(ayahNo)}',
        'text': ayah.textUthmani,
      },
      'nextPrayer': prayer['next'],
      if (dhikr != null)
        'dhikrOfTime': <String, Object?>{
          'title': timed.title,
          'text': dhikr.text,
          'sourceLine': dhikrSourceLine(dhikr),
        },
    };
  }

  Future<Map<String, Object?>> _mushaf(CastingSharedState shared) async {
    final List<Surah> surahs = await _quran.surahs();
    final Surah selected = await _quran.surah(shared.surahNumber);
    final List<Ayah> ayahs = await _quran.ayahsInSurah(selected.id);
    return <String, Object?>{
      'surahs': <Map<String, Object?>>[
        for (final Surah surah in surahs)
          <String, Object?>{
            'id': surah.id,
            'name': surah.nameAr,
            'ayahCount': surah.ayahCount,
          },
      ],
      'selected': <String, Object?>{
        'id': selected.id,
        'name': selected.nameAr,
        'metaLabel': '${_ar(selected.ayahCount)} آية · '
            '${selected.revelationType == RevelationType.meccan ? 'مكية' : 'مدنية'}'
            '${ayahs.isEmpty ? '' : ' · صفحة ${_ar(ayahs.first.page)}'
                ' · الجزء ${_ar(ayahs.first.juz)}'}',
        'ayahs': <Map<String, Object?>>[
          for (final Ayah ayah in ayahs)
            <String, Object?>{
              'no': ayah.ayahNo,
              'text': ayah.textUthmani,
              'page': ayah.page,
              'juz': ayah.juz,
            },
        ],
      },
    };
  }

  Map<String, Object?> _recitation() {
    return <String, Object?>{
      'surahNames': kSurahNames,
      'reciters': <Map<String, Object?>>[
        for (final Reciter reciter in kAllReciters)
          if (reciter.hasPlayableAudio)
            <String, Object?>{
              'id': reciter.id,
              'name': reciter.name,
              'riwayaLabel': '${reciter.riwayaLabel} · ${reciter.country}',
              'playableAll': reciter.playableSurahs.length >= 114,
              if (reciter.playableSurahs.length < 114)
                'playableSurahs': reciter.playableSurahs,
            },
      ],
    };
  }

  Future<Map<String, Object?>> _lectures(CastingSharedState shared) async {
    List<Map<String, Object?>>? episodes;
    String? episodesNote;
    final String? selectedId = shared.lectureId;
    if (selectedId != null) {
      final ({LectureSheikh sheikh, Lecture lecture})? found =
          _findLecture(selectedId);
      if (found != null &&
          (found.lecture.kind == LectureKind.podcastFeed ||
              found.lecture.kind == LectureKind.youtubeFeed)) {
        try {
          if (found.lecture.kind == LectureKind.podcastFeed) {
            final List<PodcastEpisode> fetched = await fetchPodcastEpisodes(
              found.lecture.url ?? '',
              titleContains: found.lecture.episodeFilter,
            ).timeout(const Duration(seconds: 50));
            _episodes.clear();
            episodes = <Map<String, Object?>>[];
            for (int i = 0; i < fetched.length; i++) {
              final String id = '${found.lecture.id}:$i';
              _episodes[id] = (episode: fetched[i], artist: found.sheikh.name);
              episodes.add(<String, Object?>{
                'id': id,
                'title': fetched[i].title,
                'durationLabel': fetched[i].durationLabel,
                'publishedLabel': fetched[i].publishedLabel,
              });
            }
          } else {
            final List<YoutubeEpisode> fetched = await fetchYoutubeEpisodes(
              found.lecture.url ?? '',
              titleContains: found.lecture.episodeFilter,
            ).timeout(const Duration(seconds: 50));
            episodes = <Map<String, Object?>>[
              for (final YoutubeEpisode episode in fetched)
                <String, Object?>{
                  'id': episode.videoId,
                  'title': episode.title,
                  'videoId': episode.videoId,
                  'publishedLabel': episode.publishedLabel,
                },
            ];
          }
        } on Object {
          episodes = const <Map<String, Object?>>[];
          episodesNote = 'تعذر جلب الحلقات الحية من مصدرها الآن؛ '
              'افتحها عند المصدر أو حاول ثانية.';
        }
      }
    }
    return <String, Object?>{
      'sheikhs': <Map<String, Object?>>[
        for (final LectureSheikh sheikh in lectureSheikhs)
          <String, Object?>{
            'id': sheikh.id,
            'name': sheikh.name,
            'tagline': sheikh.tagline,
            'sudanese': sheikh.sudanese,
            'lectures': <Map<String, Object?>>[
              for (final Lecture lecture in sheikh.lectures)
                <String, Object?>{
                  'id': lecture.id,
                  'title': lecture.title,
                  'kind': lecture.kind.name,
                  'kindLabel': _lectureKindLabel(lecture.kind),
                  'sourceLabel': lecture.sourceLabel,
                  'rightsNote': lecture.rightsNote,
                  'seriesLabel': lecture.seriesLabel,
                  'youtubeId': lecture.youtubeId,
                  'playlistId': lecture.playlistId,
                  // رابط المصدر للفيديو وصفحة المصدر وحدهما؛
                  // صوت المحاضرة والبودكاست لا يرسل رابطه،
                  // يشغل على الهاتف ويبث منه.
                  'watchUrl': lecture.kind == LectureKind.audio ||
                          lecture.kind == LectureKind.podcastFeed
                      ? null
                      : lecture.watchUrl,
                },
            ],
          },
      ],
      if (episodes != null) 'episodes': episodes,
      if (episodesNote != null) 'episodesNote': episodesNote,
    };
  }

  String _lectureKindLabel(LectureKind kind) => switch (kind) {
        LectureKind.audio => 'صوت داخل التطبيق',
        LectureKind.video => 'فيديو بمشغل يوتيوب الرسمي',
        LectureKind.playlist => 'قائمة بمشغل يوتيوب الرسمي',
        LectureKind.podcastFeed => 'بودكاست حي من مصدره',
        LectureKind.youtubeFeed => 'جديد القناة حياً',
        LectureKind.sourcePage => 'عند المصدر',
      };

  Future<Map<String, Object?>> _adhkarContent(
    CastingSharedState shared,
  ) async {
    AdhkarCategory category = AdhkarCategory.morning;
    for (final AdhkarCategory candidate in AdhkarCategory.values) {
      if (candidate.jsonValue == shared.adhkarCategory) {
        category = candidate;
      }
    }
    final List<Dhikr> items = await _adhkar.byCategory(category);
    final int hisnChapter = shared.hisnChapter;
    final HisnChapter? selectedHisn =
        hisnChapter >= 0 && hisnChapter < hisnAlMuslimChapters.length
            ? hisnAlMuslimChapters[hisnChapter]
            : null;
    return <String, Object?>{
      'categories': <Map<String, Object?>>[
        for (final AdhkarCategory item in kAdhkarCategoryOrder)
          <String, Object?>{'id': item.jsonValue, 'name': item.nameAr},
      ],
      'items': <Map<String, Object?>>[
        for (final Dhikr dhikr in items)
          <String, Object?>{
            'id': dhikr.id,
            'text': dhikr.text,
            'repeat': dhikr.repeat,
            'repeatLabel': repeatLabel(dhikr.repeat),
            'sourceLine': dhikrSourceLine(dhikr),
          },
      ],
      // «حصن المسلم» كاملاً: قائمة أبوابه الـ132 والمقدمة
      // بعناوينها، ونص الباب المفتوح وحده كاملاً كما نشر،
      // فلا يثقل المحتوى المتجدد بنص الكتاب كله كل مرة.
      'hisnAttribution': hisnAttribution,
      'hisnChapters': <Map<String, Object?>>[
        for (final HisnChapter chapter in hisnAlMuslimChapters)
          <String, Object?>{
            'number': chapter.number,
            'title': chapter.title,
            'paragraphCount': chapter.paragraphs.length,
          },
      ],
      if (selectedHisn != null)
        'hisnSelected': <String, Object?>{
          'number': selectedHisn.number,
          'title': selectedHisn.title,
          'paragraphs': selectedHisn.paragraphs,
        },
    };
  }

  Future<Map<String, Object?>> _prayer(DateTime now) async {
    final SavedPrayerChoice? choice = await loadSavedPrayerChoice(_cities);
    if (choice == null) {
      return <String, Object?>{
        'note': 'لا مدينة مواقيت محفوظة على الهاتف بعد؛ اخترها '
            'من شاشة المواقيت فتظهر هنا.',
        'entries': const <Map<String, Object?>>[],
      };
    }
    final List<PrayerEntry> today = computePrayerDay(
      city: choice.city,
      date: now,
      method: choice.method,
      asrFactor: choice.asrFactor,
    );
    final List<PrayerEntry> tomorrow = computePrayerDay(
      city: choice.city,
      date: now.add(const Duration(days: 1)),
      method: choice.method,
      asrFactor: choice.asrFactor,
    );
    final PrayerEntry next = nextPrayerEntry(now, today, tomorrow);
    final double qibla = qiblaDegreesFor(choice.city);
    return <String, Object?>{
      // اسم المدينة وحده؛ إحداثيات الموقع الدقيق لا تخرج.
      'cityLabel': choice.city.nameAr,
      'methodLabel': choice.method.nameAr,
      'entries': <Map<String, Object?>>[
        for (final PrayerEntry entry in today)
          <String, Object?>{
            'name': entry.name,
            'clock': entry.clockLabel,
            'atMs': entry.at.millisecondsSinceEpoch,
            'isPrayer': entry.isPrayer,
          },
      ],
      'next': <String, Object?>{
        'name': next.name,
        'clock': next.clockLabel,
        'atMs': next.at.millisecondsSinceEpoch,
      },
      'qiblaLabel': 'القبلة نحو ${qiblaDirectionName(qibla)} '
          '(${arabicIndicDigits(qibla.round())}° من الشمال) · '
          '${arabicIndicDigits(qiblaDistanceKmFor(choice.city).round())} كم',
      'qiblaDegrees': qibla,
      'qiblaDirection': qiblaDirectionName(qibla),
      'qiblaDistanceLabel':
          '${arabicIndicDigits(qiblaDistanceKmFor(choice.city).round())} '
              'كيلومتراً من '
              '${choice.city.nameAr}',
    };
  }

  /// أسماء الله الحسنى والأدعية والرقية من أصلها نفسه:
  /// الفئة المفتوحة وحدها كاملة بمصدر كل نص ودرجته كما
  /// في التطبيق، ونسبة الأصل وشرح درجته أسفلها.
  Future<Map<String, Object?>> _namesContent(
    CastingSharedState shared,
  ) async {
    NamesDuasCategory category = NamesDuasCategory.names;
    for (final NamesDuasCategory candidate in NamesDuasCategory.values) {
      if (candidate.jsonValue == shared.namesCategory) {
        category = candidate;
      }
    }
    final NamesDuasContent content = await _names.loadAll();
    return <String, Object?>{
      'categories': <Map<String, Object?>>[
        for (final NamesDuasCategory item in NamesDuasCategory.values)
          <String, Object?>{'id': item.jsonValue, 'name': item.nameAr},
      ],
      'category': category.jsonValue,
      'categoryLabel': category.nameAr,
      if (category == NamesDuasCategory.names)
        'names': <Map<String, Object?>>[
          for (final DivineName name in content.names)
            <String, Object?>{
              'id': name.id,
              'name': name.name,
              'meaning': name.meaning,
              'source': name.source,
              'grade': name.grade,
            },
        ]
      else
        'duas': <Map<String, Object?>>[
          for (final DuaText dua in content.duasOf(category))
            <String, Object?>{
              'id': dua.id,
              'title': dua.title,
              'text': dua.text,
              'source': dua.source,
              'grade': dua.grade,
              'repeatLabel': repeatLabel(dua.repeat),
            },
        ],
      'note': content.note,
      'attribution': <Map<String, Object?>>[
        for (final AttributionNote note in content.attribution)
          <String, Object?>{'title': note.title, 'text': note.text},
      ],
    };
  }

  /// الورد والختمة والحفظ من حالة الهاتف المحفوظة نفسها،
  /// عرضاً حياً: هدف اليوم وإنجازه وموضعه، وخطة الختمة
  /// وتقدمها ومقدار يومها، وحضور آخر ٢٨ يوماً. لا تعديل
  /// من الشاشة؛ الإنجاز يعلّم من الهاتف كما في التطبيق.
  Future<Map<String, Object?>> _wirdContent(DateTime now) async {
    final WirdState state = await _wird.load();
    final DailyWird daily = state.daily;
    final KhatmaPlan khatma = state.khatma;
    final int done = state.wirdDoneToday(now);
    final bool byAyahs = daily.unit == WirdUnit.ayahs;
    final String unitLabel = byAyahs ? 'آية' : 'صفحة';
    final String positionLabel = await _ayahPositionLabel(
      daily.positionAyahId,
    );
    final String khatmaPositionLabel = await _ayahPositionLabel(
      khatma.positionAyahId,
    );
    final List<bool> presence = state.presenceLast28(now);
    return <String, Object?>{
      'goalLabel': 'هدف اليوم ${_ar(daily.goal)} $unitLabel',
      'doneLabel': 'أنجزت اليوم ${_ar(done)} من ${_ar(daily.goal)} $unitLabel',
      'done': done,
      'goal': daily.goal,
      'positionLabel': byAyahs
          ? 'موضع وردك عند $positionLabel'
          : 'موضع وردك عند الصفحة ${_ar(daily.positionPage)} '
              'من ${_ar(kTotalPages)}',
      'completionsLabel': daily.completions == 0
          ? 'لم يتم الورد المصحف كله بعد'
          : 'أتم الورد المصحف كله ${_ar(daily.completions)} مرة',
      'presence': presence,
      'presenceLabel': 'حضرت ${_ar(state.presenceCount(now))} من آخر '
          '${_ar(kPresenceWindowDays)} يوماً',
      'khatmaStarted': khatma.started,
      'khatmaLabel': khatma.started
          ? 'ختمة في ${_ar(khatma.totalDays)} يوماً · بقي '
              '${_ar(khatma.daysLeft(now))} يوماً شاملاً اليوم'
          : 'لا خطة ختمة جارية بعد؛ ابدأها من صفحة الورد على الهاتف',
      'khatmaProgress': khatma.progress,
      'khatmaPositionLabel': 'موضع الختمة عند $khatmaPositionLabel',
      'khatmaDailyLabel': khatma.started
          ? 'مقدار اليوم ${_ar(khatma.dailyAyahs(now))} آية · '
              'بقي ${_ar(khatma.remainingAyahs)} آية حتى آخر المصحف'
          : 'مقدارها اليومي يحسب من باقي المصحف على أيامها',
      'khatmaCompletedLabel': khatma.completedKhatmas == 0
          ? 'لا ختمة متمة مسجلة بعد'
          : 'ختمات متمة: ${_ar(khatma.completedKhatmas)}',
      'hifz': <Map<String, Object?>>[
        for (final HifzItem item in state.hifz)
          <String, Object?>{
            'label': 'سورة ${kSurahNames[item.surahId - 1]} · '
                'الآيات ${_ar(item.fromAyah)} إلى ${_ar(item.toAyah)}',
            'masteryLabel': item.mastery.label,
            'reviewLabel': item.reviewDue(now)
                ? 'حان وقت مراجعة لطيفة'
                : 'روجع ${_ar(item.reviewCount)} مرة',
          },
      ],
      'note': 'هذا عرض حي من هاتفك؛ تعليم الإنجاز وتغيير الهدف '
          'والخطة من صفحة الورد على الهاتف نفسه.',
    };
  }

  /// اسم موضع آية شاملة من المصحف نفسه، أو رقمها وحده إن
  /// تعذرت القراءة فلا اسم مخمناً.
  Future<String> _ayahPositionLabel(int ayahId) async {
    try {
      final Ayah ayah = await _quran.ayahById(ayahId);
      final Surah surah = await _quran.surah(ayah.surahId);
      return 'سورة ${surah.nameAr} · الآية ${_ar(ayah.ayahNo)}';
    } on Object {
      return 'الآية ${_ar(ayahId)} من المصحف';
    }
  }

  /// الإعدادات عرضاً فقط: المظهر ولون التطبيق ومدينة
  /// المواقيت وطريقتها وإصدار التطبيق، كما هي محفوظة على
  /// الهاتف. لا مفتاح يبدل من الشاشة ولا بيانات حساب؛
  /// التغيير من إعدادات الهاتف وحده ويظهر هنا متزامناً.
  Future<Map<String, Object?>> _settingsContent() async {
    if (!_appearance.loaded) {
      await _appearance.load();
    }
    final SavedPrayerChoice? choice = await loadSavedPrayerChoice(_cities);
    return <String, Object?>{
      'rows': <Map<String, Object?>>[
        <String, Object?>{
          'title': 'المظهر',
          'value': _appearance.mode.labelAr,
          'note': _appearance.mode.descriptionAr,
        },
        <String, Object?>{
          'title': 'لون التطبيق',
          'value': _appearance.colorChoice.labelAr,
          'note': _appearance.colorChoice.descriptionAr,
        },
        <String, Object?>{
          'title': 'مدينة المواقيت',
          'value': choice?.city.nameAr ?? 'لم تختر بعد',
          'note': choice == null
              ? 'اخترها من شاشة المواقيت على الهاتف'
              : 'طريقة الحساب: ${choice.method.nameAr}',
        },
        const <String, Object?>{
          'title': 'إصدار التطبيق',
          'value': kAppVersion,
          'note': 'هامش المصحف كاملاً مجاناً',
        },
        const <String, Object?>{
          'title': 'الواجهة الحية على الشاشات',
          'value': 'تعمل الآن من هاتفك',
          'note': 'صفحة حية على شبكة الواي فاي نفسها بصوت '
              'وتحكم راجع؛ ليست مرآة شاشة',
        },
      ],
      'note': 'الإعدادات تعرض هنا كما هي على هاتفك، وتغير '
          'من الهاتف وحده؛ لا حساب ولا بيانات خاصة تعرض '
          'على الشاشة.',
    };
  }

  ({LectureSheikh sheikh, Lecture lecture})? _findLecture(String id) {
    for (final LectureSheikh sheikh in lectureSheikhs) {
      for (final Lecture lecture in sheikh.lectures) {
        if (lecture.id == id) {
          return (sheikh: sheikh, lecture: lecture);
        }
      }
    }
    return null;
  }

  /// تنفيذ أوامر التشغيل من الكتالوجات؛ يعيد هل عرف الأمر.
  Future<bool> handleCommand(CastingCommand command) async {
    switch (command.action) {
      case CastingAction.playRecitation:
        final Reciter? reciter =
            command.reciterId == null ? null : reciterById(command.reciterId!);
        final int? surah = command.surahNumber;
        if (reciter == null ||
            surah == null ||
            !reciter.playableSurahs.contains(surah)) {
          return false;
        }
        await _reciterGateway.play(
          AudioTrackRequest.forReciter(reciter, surah),
        );
        return true;
      case CastingAction.playLecture:
        final ({LectureSheikh sheikh, Lecture lecture})? found =
            command.lectureId == null ? null : _findLecture(command.lectureId!);
        if (found == null || found.lecture.kind != LectureKind.audio) {
          return false;
        }
        final List<AudioTrack> queue = <AudioTrack>[
          for (final Lecture lecture in found.sheikh.lectures)
            if (lecture.kind == LectureKind.audio)
              await _lectureTrack(found.sheikh, lecture),
        ];
        final AudioTrack track = queue.firstWhere(
          (AudioTrack item) => item.id == 'lecture:${found.lecture.id}',
        );
        await AudioPlayerService.instance.playTrack(track, queue: queue);
        return true;
      case CastingAction.playEpisode:
        final ({PodcastEpisode episode, String artist})? found =
            command.episodeId == null ? null : _episodes[command.episodeId];
        if (found == null) {
          return false;
        }
        await AudioPlayerService.instance.playTrack(
          AudioTrack.remote(
            id: 'lecture:podcast:${found.episode.audioUrl.hashCode}',
            title: found.episode.title,
            uri: found.episode.audioUrl,
            reciterName: found.artist,
          ),
        );
        return true;
      case CastingAction.togglePlayPause:
      case CastingAction.next:
      case CastingAction.previous:
      case CastingAction.seekBack:
      case CastingAction.seekForward:
      case CastingAction.seekTo:
      case CastingAction.setSpeed:
      case CastingAction.setRepeat:
      case CastingAction.setSleepTimer:
      case CastingAction.openSection:
      case CastingAction.openSurah:
      case CastingAction.openAdhkar:
      case CastingAction.countDhikr:
      case CastingAction.resetDhikr:
      case CastingAction.openLecture:
      case CastingAction.openHisn:
      case CastingAction.openNames:
        return false;
    }
  }

  Future<AudioTrack> _lectureTrack(
    LectureSheikh sheikh,
    Lecture lecture,
  ) async {
    final String fileName = '${sheikh.name} - ${lecture.title}';
    try {
      final DownloadedAudioFile? saved = await DownloadService.instance
          .findDownloaded(fileName)
          .timeout(const Duration(seconds: 2));
      if (saved != null) {
        return saved.toTrack(
          id: 'lecture:${lecture.id}',
          title: lecture.title,
          reciterName: sheikh.name,
        );
      }
    } on Object {
      // بلا ملف منزل يشغل من مصدره مباشرة.
    }
    return AudioTrack.remote(
      id: 'lecture:${lecture.id}',
      title: lecture.title,
      uri: lecture.url ?? '',
      reciterName: sheikh.name,
    );
  }
}
