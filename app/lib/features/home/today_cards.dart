import 'dart:async';

import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/data/user_repository.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widget_data_service.dart'
    show ayahOfDayRef;
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/prayer/clock_format.dart';
import 'package:hamish_almushaf/features/prayer/prayer_binding.dart';
import 'package:hamish_almushaf/features/prayer/prayer_data.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_card.dart';

/// بطاقات صفحة «اليوم» الهادئة ببيانات المستخدم الحقيقية فقط:
/// آية اليوم كاملة بمصدرها، والصلاة القادمة وورد اليوم
/// بطاقتين خفيفتين لكل منهما معلومة واحدة وخطوة تالية واحدة
/// واضحة، وآخر موضع سطراً هادئاً. لا شبكات ولا شرائح ولا
/// زخارف تزاحم المعلومة، والأرقام والأوقات معزولة الاتجاه
/// فلا تنعكس داخل الجمل العربية.

const String _plex = 'IBMPlexSansArabic';
const String _amiri = 'Amiri';

TextStyle _label() => TextStyle(
      fontFamily: _plex,
      fontSize: 14.5,
      height: 1.6,
      fontWeight: FontWeight.w800,
      color: AppColors.goldDark,
    );

TextStyle _body() => TextStyle(
      fontFamily: _plex,
      fontSize: 16,
      height: 1.8,
      color: AppColors.ink,
    );

TextStyle _muted() => TextStyle(
      fontFamily: _plex,
      fontSize: 14,
      height: 1.75,
      fontWeight: FontWeight.w600,
      color: AppColors.ink.withValues(alpha: 0.74),
    );

/// إطار بطاقة واحد هادئ لكل «اليوم»: ورق، حد ذهبي رقيق،
/// حشو واسع، وظل بالكاد يُرى. لا هامش جانبي ولا نجمة خلفية.
class _QuietCard extends StatelessWidget {
  const _QuietCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(24),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
        child: child,
      ),
    );
  }
}

/// عنوان بطاقة صغير: أيقونة واحدة وكلمة كاملة، بلا قرص ولا إطار.
Widget _cardLabel(HamishIcon icon, String title) {
  return Row(
    children: <Widget>[
      HamishIconView(icon: icon, size: 22, color: AppColors.goldDark),
      const SizedBox(width: 8),
      Expanded(child: Text(title, style: _label())),
    ],
  );
}

/// الخطوة التالية الواحدة أسفل بطاقة: سطر واضح بسهم،
/// يفصله عن المعلومة فراغ وخط رقيق.
Widget _nextStep(String text) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      const SizedBox(height: 16),
      Divider(height: 1, color: AppColors.gold.withValues(alpha: 0.35)),
      const SizedBox(height: 12),
      Text('خطوتك التالية', style: _label()),
      const SizedBox(height: 4),
      Row(
        children: <Widget>[
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: _plex,
                fontSize: 15.5,
                height: 1.65,
                fontWeight: FontWeight.w800,
                color: AppColors.mosqueDark,
              ),
            ),
          ),
          const SizedBox(width: 8),
          HamishIconView(
            icon: HamishIcon.chevron,
            size: 20,
            color: AppColors.goldDark,
          ),
        ],
      ),
    ],
  );
}

/// آية اليوم: معلومة البطل الواحدة في الصفحة. النص كامل
/// يلتف بلا حد أسطر وبلا قص، ومصدره تحته كاملاً.
class AyahTodayCard extends StatefulWidget {
  const AyahTodayCard({super.key, this.repository, this.now});

  /// مستودع المصحف؛ بلا تمرير ينشأ مستودع التطبيق الحقيقي.
  final QuranRepository? repository;

  /// لحظة اليوم؛ للاختبار فقط، وإلا ساعة الجهاز.
  final DateTime? now;

  @override
  State<AyahTodayCard> createState() => _AyahTodayCardState();
}

class _AyahTodayCardState extends State<AyahTodayCard> {
  late final Future<(Ayah, Surah)> _future = _load();

  Future<(Ayah, Surah)> _load() async {
    final QuranRepository repository =
        widget.repository ?? SqliteQuranRepository.app();
    final (int surahId, int ayahNo) =
        ayahOfDayRef(widget.now ?? DateTime.now());
    final Ayah ayah = await repository.ayahByRef(surahId, ayahNo);
    final Surah surah = await repository.surah(surahId);
    return (ayah, surah);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(Ayah, Surah)>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<(Ayah, Surah)> snap) {
        final (Ayah, Surah)? data = snap.data;
        final String ayahText = data?.$1.textUthmani ??
            (snap.hasError
                ? 'تعذّرت قراءة آية اليوم من المصحف على هاتفك الآن.'
                : 'لحظة هادئة… نقرأ آية اليوم من المصحف.');
        final String ref = data == null
            ? 'آية اليوم من مصحفك'
            : 'سورة ${data.$2.nameAr} · الآية '
                '${ltrIsolate(_arabicNumber(data.$1.ayahNo))}';
        return Semantics(
          label: 'آية اليوم: $ayahText، $ref',
          child: ExcludeSemantics(
            child: _QuietCard(
              child: Column(
                children: <Widget>[
                  _cardLabel(HamishIcon.star, 'آية اليوم'),
                  const SizedBox(height: 14),
                  AnimatedSwitcher(
                    duration: HamishMotion.durationFor(
                      context,
                      const Duration(milliseconds: 520),
                    ),
                    switchInCurve: HamishMotion.curve,
                    switchOutCurve: HamishMotion.curve,
                    child: Text(
                      ayahText,
                      key: ValueKey<String>(ayahText),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: data == null ? _plex : _amiri,
                        fontSize: data == null ? 17 : 30,
                        height: data == null ? 1.8 : 2.0,
                        color: AppColors.mosqueDark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    ref,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: _plex,
                      fontSize: 14.5,
                      height: 1.7,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink.withValues(alpha: 0.74),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// الصلاة القادمة: اسمها ووقتها كبيرين، والمتبقي لها،
/// وخطوة تالية واحدة. بقية المواقيت في باب المواقيت لا هنا.
class NextPrayerCard extends StatefulWidget {
  const NextPrayerCard({super.key, this.citiesRepository, this.now});

  final CitiesRepository? citiesRepository;
  final DateTime? now;

  @override
  State<NextPrayerCard> createState() => _NextPrayerCardState();
}

class _NextPrayerCardState extends State<NextPrayerCard> {
  SavedPrayerChoice? _choice;
  bool _failed = false;
  Timer? _timer;
  late DateTime _now = widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    if (widget.now == null) {
      _timer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted && TickerMode.of(context)) {
          setState(() => _now = DateTime.now());
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final SavedPrayerChoice? choice = await loadSavedPrayerChoice(
        widget.citiesRepository ?? createCitiesRepository(),
      );
      if (mounted) {
        setState(() {
          _choice = choice;
          _failed = choice == null;
        });
      }
    } on Object {
      if (mounted) {
        setState(() => _failed = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final SavedPrayerChoice? choice = _choice;
    if (choice == null) {
      return _QuietCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _cardLabel(HamishIcon.minaret, 'الصلاة القادمة'),
            const SizedBox(height: 10),
            Text(
              _failed
                  ? 'تعذّر حساب المواقيت على هاتفك الآن.'
                  : 'لحظة هادئة… نحسب صلاتك القادمة لمدينتك.',
              style: _body(),
            ),
            if (_failed) _nextStep('افتح باب المواقيت'),
          ],
        ),
      );
    }
    final List<PrayerEntry> today = computePrayerDay(
      city: choice.city,
      date: _now,
      method: choice.method,
      asrFactor: choice.asrFactor,
    );
    final List<PrayerEntry> tomorrow = computePrayerDay(
      city: choice.city,
      date: _now.add(const Duration(days: 1)),
      method: choice.method,
      asrFactor: choice.asrFactor,
    );
    final PrayerEntry next = nextPrayerEntry(_now, today, tomorrow);
    final Duration remaining = next.at.difference(_now);
    final String remainingLabel = remaining.inHours > 0
        ? 'بعد ${ltrIsolate(_arabicNumber(remaining.inHours))} ساعة و'
            '${ltrIsolate(_arabicNumber(remaining.inMinutes % 60))} دقيقة'
        : 'بعد ${ltrIsolate(_arabicNumber(remaining.inMinutes))} دقيقة';
    return _QuietCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _cardLabel(HamishIcon.minaret, 'الصلاة القادمة'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                next.name,
                style: TextStyle(
                  fontFamily: _amiri,
                  fontSize: 34,
                  height: 1.45,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mosqueDark,
                ),
              ),
              // الوقت معزول الاتجاه فلا تنعكس أرقامه أبداً.
              Text(
                ltrIsolate(_arabicClock(next.at)),
                style: TextStyle(
                  fontFamily: _plex,
                  fontSize: 30,
                  height: 1.45,
                  fontWeight: FontWeight.w800,
                  color: AppColors.mosqueDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '$remainingLabel · ${choice.city.nameAr} بطريقة '
            '${choice.method.nameAr}',
            style: _muted(),
          ),
          _nextStep('تهيّأ لصلاة ${next.name} قبل وقتها'),
        ],
      ),
    );
  }
}

/// ورد اليوم: إنجازه وهدفه وشريط رقيق وحضوره في سطر،
/// وخطوة تالية واحدة تفتح الورد والختمة والحفظ عند تمرير
/// [onTap]؛ بلا تمرير تبقى البطاقة عرضاً فقط بلا زر ميت.
class WirdCard extends StatefulWidget {
  const WirdCard({super.key, this.onTap, this.repository, this.now});

  final VoidCallback? onTap;
  final WirdRepository? repository;
  final DateTime? now;

  @override
  State<WirdCard> createState() => _WirdCardState();
}

class _WirdCardState extends State<WirdCard> {
  late final Future<WirdState> _future =
      (widget.repository ?? const SharedPreferencesWirdRepository()).load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<WirdState>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<WirdState> snap) {
        final DateTime now = widget.now ?? DateTime.now();
        final WirdState? state = snap.data;
        final int done = state?.wirdDoneToday(now) ?? 0;
        final int goal = state?.daily.goal ?? 0;
        final String unit =
            state?.daily.unit == WirdUnit.pages ? 'صفحة' : 'آية';
        final double progress = goal <= 0 ? 0 : (done / goal).clamp(0.0, 1.0);
        final int presence = state?.presenceCount(now) ?? 0;
        final bool complete = state != null && goal > 0 && done >= goal;
        final String headline = state == null
            ? (snap.hasError
                ? 'تعذّرت قراءة وردك المحفوظ الآن.'
                : 'لحظة هادئة… نقرأ وردك المحفوظ.')
            : complete
                ? 'أتممت ورد اليوم، تقبّل الله.'
                : 'أنجزت ${ltrIsolate(_arabicNumber(done))} من '
                    '${ltrIsolate(_arabicNumber(goal))} $unit '
                    'في ورد اليوم.';
        final Widget card = _QuietCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(child: _cardLabel(HamishIcon.bookmark, 'ورد اليوم')),
                  if (state != null)
                    Text(
                      ltrIsolate(
                        '${_arabicNumber((progress * 100).round())}٪',
                      ),
                      style: TextStyle(
                        fontFamily: _plex,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.goldDark,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                headline,
                style: TextStyle(
                  fontFamily: _amiri,
                  fontSize: 24,
                  height: 1.7,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mosqueDark,
                ),
              ),
              if (state != null) ...<Widget>[
                const SizedBox(height: 14),
                Semantics(
                  label: 'تقدم الورد '
                      '${_arabicNumber((progress * 100).round())} بالمئة',
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.mist.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: progress),
                        duration: HamishMotion.durationFor(
                          context,
                          const Duration(milliseconds: 900),
                        ),
                        curve: HamishMotion.curve,
                        builder: (BuildContext context, double value,
                            Widget? child) {
                          return Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: FractionallySizedBox(
                              widthFactor: value,
                              heightFactor: 1,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: <Color>[
                                      AppColors.mosque,
                                      AppColors.gold,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'حضرت ${ltrIsolate(_arabicNumber(presence))} من '
                  '${ltrIsolate('٢٨')} يوماً، وفوات يوم لا يصفّر شيئاً.',
                  style: _muted(),
                ),
              ],
              if (widget.onTap != null) _nextStep('افتح الورد والختمة والحفظ'),
            ],
          ),
        );
        if (widget.onTap == null) {
          return card;
        }
        return Semantics(
          button: true,
          label: 'ورد اليوم. $headline حضرت ${_arabicNumber(presence)} '
              'من ٢٨ يوماً. اضغط لفتح الورد والختمة والحفظ',
          onTap: widget.onTap,
          child: ExcludeSemantics(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onTap,
                borderRadius: BorderRadius.circular(24),
                child: card,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// آخر موضع قراءة محفوظ فعلاً، سطراً هادئاً واحداً بلا بطاقة
/// تنافس الصلاة والورد؛ وإن لم يحفظ موضع بعد فدعوة للبدء.
class LastPositionCard extends StatefulWidget {
  const LastPositionCard(
      {super.key, this.userRepository, this.quranRepository});

  final UserRepository? userRepository;
  final QuranRepository? quranRepository;

  @override
  State<LastPositionCard> createState() => _LastPositionCardState();
}

class _LastPositionCardState extends State<LastPositionCard> {
  late final Future<String?> _future = _load();

  Future<String?> _load() async {
    final UserRepository user =
        widget.userRepository ?? SqliteUserRepository.app();
    final LastPosition? last = await user.lastPosition();
    if (last == null) {
      return null;
    }
    final QuranRepository quran =
        widget.quranRepository ?? SqliteQuranRepository.app();
    final Ayah ayah = await quran.ayahById(last.ayahId);
    final Surah surah = await quran.surah(ayah.surahId);
    return 'سورة ${surah.nameAr} — الآية '
        '${ltrIsolate(_arabicNumber(ayah.ayahNo))}، صفحة '
        '${ltrIsolate(_arabicNumber(last.page ?? ayah.page))}. '
        'أكمل من حيث وقفت.';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<String?> snap) {
        final String text = snap.data ??
            (snap.connectionState == ConnectionState.done && !snap.hasError
                ? 'لم تحفظ موضع قراءة بعد؛ افتح المصحف وابدأ، وسيحفظ '
                    'موضعك هنا لتكمل منه.'
                : snap.hasError
                    ? 'تعذّرت قراءة آخر موضع محفوظ الآن.'
                    : 'لحظة هادئة… نقرأ آخر موضع حفظته.');
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _cardLabel(HamishIcon.mushaf, 'أكمل من حيث وقفت'),
              const SizedBox(height: 8),
              Text(text, style: _body()),
            ],
          ),
        );
      },
    );
  }
}

/// بطاقة «وضع رمضان» في «اليوم»: بارزة تلقائياً في رمضان،
/// وهادئة خارج الشهر. تنفيذها كله في `features/ramadan`.
class RamadanTodayCard extends StatelessWidget {
  const RamadanTodayCard({super.key, this.onActiveChanged});

  /// يعلم «اليوم» هل الوضع ظاهر الآن ليتقدم موضع البطاقة.
  final ValueChanged<bool>? onActiveChanged;

  @override
  Widget build(BuildContext context) {
    return RamadanCard(onActiveChanged: onActiveChanged);
  }
}

String _arabicClock(DateTime at) => formatClock12Ar(at);

/// أرقام عربية مشرقية.
String _arabicNumber(Object value) {
  const List<String> digits = <String>[
    '٠',
    '١',
    '٢',
    '٣',
    '٤',
    '٥',
    '٦',
    '٧',
    '٨',
    '٩',
  ];
  return value
      .toString()
      .split('')
      .map((String d) => digits[int.tryParse(d) ?? 0])
      .join();
}
