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
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/prayer/clock_format.dart';
import 'package:hamish_almushaf/features/prayer/prayer_binding.dart';
import 'package:hamish_almushaf/features/prayer/prayer_data.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_card.dart';

/// بطاقات صفحة «اليوم» ببيانات المستخدم الحقيقية فقط: آية اليوم
/// الدوّارة من مستودع المصحف، والصلاة القادمة من مدينة المستخدم
/// وطريقة حسابه المحفوظتين، وورد اليوم وحضوره من حالته المحفوظة،
/// وآخر موضع من قاعدة المستخدم. ما تعذّرت قراءته يظهر حالة صادقة
/// مكتوبة، ولا رقم ولا موضع ولا وقت من نموذج تجريبي أبداً.

const String _plex = 'IBMPlexSansArabic';
const String _amiri = 'Amiri';

TextStyle _cardTitle() => TextStyle(
      fontFamily: _plex,
      fontSize: 19,
      height: 1.5,
      fontWeight: FontWeight.w800,
      color: AppColors.mosqueDark,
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
      color: AppColors.ink.withValues(alpha: 0.78),
    );

/// إطار بطاقة بهامش ذهبي في جهة البداية، بظل هادئ وزوايا أوسع.
class _MarginCard extends StatelessWidget {
  const _MarginCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[AppColors.paperWarm, AppColors.paper],
        ),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.55)),
        borderRadius: BorderRadius.circular(22),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.09),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: <Widget>[
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: 6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[AppColors.gold, AppColors.mosque],
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              end: 10,
              top: 10,
              child: Opacity(
                opacity: 0.16,
                child: HamishIconView(
                  icon: HamishIcon.star,
                  size: 34,
                  color: AppColors.goldDark,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 24, 18),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

Widget _cardHeading(HamishIcon icon, String title, {Widget? trailing}) {
  return Row(
    children: <Widget>[
      Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.mist,
          border: Border.all(color: AppColors.gold, width: 1.6),
        ),
        alignment: Alignment.center,
        child: HamishIconView(icon: icon, size: 24, color: AppColors.mosque),
      ),
      const SizedBox(width: 10),
      Expanded(child: Text(title, style: _cardTitle())),
      if (trailing != null) Flexible(child: trailing),
    ],
  );
}

Widget _quietState(String text) => Text(text, style: _body());

/// آية اليوم الدوّارة بالأيام من مستودع المصحف الحقيقي، في هامش
/// مذهّب مزدوج الإطار. النص والمرجع يقرآن حرفياً من البذرة.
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
            : 'سورة ${data.$2.nameAr} · الآية ${_arabicNumber(data.$1.ayahNo)}';
        return Semantics(
          label: 'آية اليوم: $ayahText، $ref',
          child: ExcludeSemantics(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    AppColors.paperWarm,
                    AppColors.mist.withValues(alpha: 0.55),
                  ],
                ),
                border: Border.all(color: AppColors.gold, width: 1.8),
                borderRadius: BorderRadius.circular(24),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppColors.goldDark.withValues(alpha: 0.18),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  border:
                      Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: <Widget>[
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: <Widget>[
                        HamishIconView(
                          icon: HamishIcon.star,
                          size: 18,
                          color: AppColors.goldDark,
                        ),
                        Text(
                          'آية اليوم',
                          style: TextStyle(
                            fontFamily: _plex,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.goldDark,
                          ),
                        ),
                        HamishIconView(
                          icon: HamishIcon.star,
                          size: 18,
                          color: AppColors.goldDark,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 350),
                      child: Text(
                        ayahText,
                        key: ValueKey<String>(ayahText),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: data == null ? _plex : _amiri,
                          fontSize: data == null ? 17 : 34,
                          height: data == null ? 1.8 : 1.95,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                    ),
                    Text(
                      ref,
                      style: TextStyle(
                        fontFamily: _plex,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// الصلاة القادمة الحقيقية من اختيار المواقيت المحفوظ (المدينة
/// والطريقة وعامل العصر)، بعدّ متبقٍّ يتحدث كل دقيقة.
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
      return _MarginCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _cardHeading(HamishIcon.minaret, 'الصلاة القادمة'),
            const SizedBox(height: 8),
            _quietState(
              _failed
                  ? 'تعذّر حساب المواقيت على هاتفك الآن، افتح المواقيت للمحاولة.'
                  : 'لحظة هادئة… نحسب صلاتك القادمة لمدينتك.',
            ),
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
        ? 'بعد ${_arabicNumber(remaining.inHours)} ساعة و'
            '${_arabicNumber(remaining.inMinutes % 60)} دقيقة'
        : 'بعد ${_arabicNumber(remaining.inMinutes)} دقيقة';
    return _MarginCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _cardHeading(
            HamishIcon.minaret,
            'الصلاة القادمة: ${next.name}',
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.mist,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.gold),
              ),
              child: Text(
                remainingLabel,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: _plex,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.mosqueDark,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'يدخل وقتها ${_arabicClock(next.at)} في ${choice.city.nameAr} '
            'بطريقة ${choice.method.nameAr}.',
            style: _body(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final PrayerEntry entry in today)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: entry.name == next.name && entry.at.day == _now.day
                        ? AppColors.mosque
                        : AppColors.mist.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.gold),
                  ),
                  child: Text(
                    '${entry.name} ${_arabicClock(entry.at)}',
                    style: TextStyle(
                      fontFamily: _plex,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: entry.name == next.name && entry.at.day == _now.day
                          ? AppColors.paper
                          : AppColors.mosqueDark,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// ورد اليوم الحقيقي: هدفه وإنجازه وحضور آخر ٢٨ يوماً من حالة
/// الورد المحفوظة على الهاتف. النقر يفتح شاشة الورد عند تمرير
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
        final String headline = state == null
            ? (snap.hasError
                ? 'تعذّرت قراءة وردك المحفوظ الآن.'
                : 'لحظة هادئة… نقرأ وردك المحفوظ.')
            : done >= goal && goal > 0
                ? 'أتممت ورد اليوم، تقبّل الله.'
                : 'أنجزت ${_arabicNumber(done)} من ${_arabicNumber(goal)} $unit '
                    'في ورد اليوم.';
        final Widget card = _MarginCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _cardHeading(
                HamishIcon.bookmark,
                'ورد اليوم',
                trailing: state == null
                    ? null
                    : Text(
                        '${_arabicNumber((progress * 100).round())}٪',
                        style: TextStyle(
                          fontFamily: _plex,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.goldDark,
                        ),
                      ),
              ),
              const SizedBox(height: 8),
              Text(headline, style: _body()),
              if (state != null) ...<Widget>[
                const SizedBox(height: 10),
                Semantics(
                  label:
                      'تقدم الورد ${_arabicNumber((progress * 100).round())} '
                      'بالمئة',
                  child: Container(
                    height: 12,
                    decoration: BoxDecoration(
                      color: AppColors.mist,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.45),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: progress),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 620),
                        curve: Curves.easeInOutCubic,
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
                const SizedBox(height: 10),
                Text(
                  'حضرت ${_arabicNumber(presence)} من ٢٨ يوماً — حضورك '
                  'الماضي محفوظ، وفوات يوم لا يصفّر شيئاً.',
                  style: _muted(),
                ),
                const SizedBox(height: 8),
                _PresenceGrid(presence: state.presenceLast28(now)),
              ],
              if (widget.onTap != null) ...<Widget>[
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'افتح الورد والختمة والحفظ',
                        style: TextStyle(
                          fontFamily: _plex,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ),
                    HamishIconView(
                      icon: HamishIcon.chevron,
                      size: 20,
                      color: AppColors.goldDark,
                    ),
                  ],
                ),
              ],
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
                borderRadius: BorderRadius.circular(22),
                child: card,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PresenceGrid extends StatelessWidget {
  const _PresenceGrid({required this.presence});

  /// حضور آخر ٢٨ يوماً من الأقدم إلى اليوم، من حالة الورد نفسها.
  final List<bool> presence;

  @override
  Widget build(BuildContext context) {
    final int done = presence.where((bool present) => present).length;
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    return Semantics(
      label: 'شبكة حضور ٢٨ يوماً، حضرت ${_arabicNumber(done)} منها',
      child: ExcludeSemantics(
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: presence.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: textScale > 1.4 ? 4 : 7,
            mainAxisSpacing: 7,
            crossAxisSpacing: 7,
          ),
          itemBuilder: (BuildContext context, int index) {
            final bool present = presence[index];
            final bool isToday = index == presence.length - 1;
            return Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: present ? AppColors.mosque : AppColors.mist,
                border: Border.all(
                  color: isToday ? AppColors.goldDark : AppColors.gold,
                  width: isToday ? 3 : 2,
                ),
              ),
              alignment: Alignment.center,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Text(
                  _arabicNumber(index + 1),
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: _plex,
                    fontSize: 14,
                    fontWeight: present ? FontWeight.w800 : FontWeight.w600,
                    color: present
                        ? (AppColors.night
                            ? AppColors.mosqueDark
                            : Colors.white)
                        : AppColors.ink.withValues(alpha: 0.78),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// آخر موضع قراءة محفوظ فعلاً في قاعدة المستخدم، باسمه من
/// مستودع المصحف؛ وإن لم يحفظ موضع بعد فدعوة صادقة للبدء.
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
    return 'سورة ${surah.nameAr} — الآية ${_arabicNumber(ayah.ayahNo)}، '
        'صفحة ${_arabicNumber(last.page ?? ayah.page)}. أكمل من حيث وقفت.';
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
        return _MarginCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _cardHeading(HamishIcon.mushaf, 'أكمل من حيث وقفت'),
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
