import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/home/today_data.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_card.dart';

/// بطاقات صفحة «اليوم» بهيكل النموذج المعتمد: آية اليوم في هامش مذهب،
/// والصلاة القادمة، وورد اليوم مع شبكة الحضور، وآخر موضع.
///
/// البيانات كلها نموذج موسوم في أعلى الصفحة. لا أزرار ميتة هنا؛
/// بطاقة الورد وحدها تفتح شاشة الورد والختمة والحفظ عند تمرير
/// معالجها من الهيكل، وبقية التنقل من الأبواب السفلية.

const String _plex = 'IBMPlexSansArabic';
const String _amiri = 'Amiri';

TextStyle _cardTitle() => TextStyle(
      fontFamily: _plex,
      fontSize: 19,
      height: 1.5,
      fontWeight: FontWeight.w700,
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
      color: AppColors.ink.withValues(alpha: 0.72),
    );

/// إطار بطاقة بهامش ذهبي في جهة البداية كما في النموذج.
class _MarginCard extends StatelessWidget {
  const _MarginCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(18),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: <Widget>[
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: 6,
              child: ColoredBox(color: AppColors.gold),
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

/// آية اليوم في هامش مذهب مزدوج الإطار.
class AyahTodayCard extends StatelessWidget {
  const AyahTodayCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'آية اليوم: ألا بذكر الله تطمئن القلوب، سورة الرعد الآية ٢٨',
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
            borderRadius: BorderRadius.circular(20),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: AppColors.goldDark.withValues(alpha: 0.18),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
              borderRadius: BorderRadius.circular(14),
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
                Text(
                  'أَلَا بِذِكْرِ ٱللَّهِ تَطْمَئِنُّ ٱلْقُلُوبُ',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: _amiri,
                    fontSize: 34,
                    height: 1.95,
                    color: AppColors.mosqueDark,
                  ),
                ),
                Text(
                  'سورة الرعد · الآية ٢٨',
                  style: TextStyle(
                    fontFamily: _plex,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink.withValues(alpha: 0.72),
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

/// الصلاة القادمة ووقتها وما بعدها في الهامش.
class NextPrayerCard extends StatelessWidget {
  const NextPrayerCard({super.key});

  @override
  Widget build(BuildContext context) {
    return _MarginCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              HamishIconView(
                icon: HamishIcon.minaret,
                size: 24,
                color: AppColors.mosque,
              ),
              Text('الصلاة القادمة: العصر', style: _cardTitle()),
              Text(
                'بعد ١:٢٤',
                style: TextStyle(
                  fontFamily: _plex,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.goldDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'يدخل وقتها ٣:١٨ عصراً. أذكار المساء بعدها في الهامش.',
            style: _body(),
          ),
        ],
      ),
    );
  }
}

/// ورد اليوم وتقدمه وشبكة حضور ٢٨ يوماً لا تصفّر بفوات يوم.
/// النقر يفتح شاشة الورد والختمة والحفظ عند تمرير [onTap] من
/// الهيكل؛ بلا تمرير تبقى البطاقة عرضاً فقط بلا زر ميت.
class WirdCard extends StatelessWidget {
  const WirdCard({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget card = _MarginCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              HamishIconView(
                icon: HamishIcon.bookmark,
                size: 24,
                color: AppColors.mosque,
              ),
              const SizedBox(width: 8),
              Expanded(
                  child: Text('ورد اليوم — الجزء الخامس', style: _cardTitle())),
            ],
          ),
          const SizedBox(height: 4),
          Text('سورة النساء، من الآية ٢٤ إلى ٤٠. أكملت ٦ من ١٧ آية.',
              style: _body()),
          const SizedBox(height: 10),
          Semantics(
            label: 'تقدم الورد ٣٥ بالمئة',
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
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: 0.35,
                    heightFactor: 1,
                    child: ColoredBox(color: AppColors.mosque),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'حضرت ٢١ من ٢٨ يوماً — حضورك الماضي محفوظ، وفوات يوم لا يصفّر شيئاً.',
            style: _muted(),
          ),
          const SizedBox(height: 8),
          const _PresenceGrid(),
          if (onTap != null) ...<Widget>[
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
    if (onTap == null) {
      return card;
    }
    return Semantics(
      button: true,
      label: 'ورد اليوم، الجزء الخامس، سورة النساء من الآية ٢٤ '
          'إلى ٤٠، أكملت ٦ من ١٧ آية، حضرت ٢١ من ٢٨ يوماً. '
          'اضغط لفتح الورد والختمة والحفظ',
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: card,
          ),
        ),
      ),
    );
  }
}

class _PresenceGrid extends StatelessWidget {
  const _PresenceGrid();

  @override
  Widget build(BuildContext context) {
    final int done =
        todayPresence.where((int state) => state == 1 || state == 2).length;
    // عند خط مكبّر تقل الأعمدة فتكبر الخلية ويبقى الرقم مقروءاً
    // بحجمه الحقيقي بلا تصغير قسري، والأرقام مستبعدة دلالياً
    // والاسم الجامع وحده يقرأ (م-5).
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    return Semantics(
      label: 'شبكة حضور ٢٨ يوماً، حضرت ${_arabicNumber(done)} منها',
      child: ExcludeSemantics(
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: todayPresence.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: textScale > 1.4 ? 4 : 7,
            mainAxisSpacing: 7,
            crossAxisSpacing: 7,
          ),
          itemBuilder: (BuildContext context, int index) {
            final int state = todayPresence[index];
            final bool doneDay = state == 1;
            final bool isToday = state == 2;
            return Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: doneDay || isToday ? AppColors.mosque : AppColors.mist,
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
                    fontWeight:
                        doneDay || isToday ? FontWeight.w800 : FontWeight.w600,
                    color: doneDay || isToday
                        ? Colors.white
                        : AppColors.ink.withValues(alpha: 0.72),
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

/// آخر موضع توقفت عنده القراءة.
class LastPositionCard extends StatelessWidget {
  const LastPositionCard({super.key});

  @override
  Widget build(BuildContext context) {
    return _MarginCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              HamishIconView(
                icon: HamishIcon.mushaf,
                size: 24,
                color: AppColors.mosque,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text('آخر موضع', style: _cardTitle())),
            ],
          ),
          const SizedBox(height: 4),
          Text('سورة النساء — الآية ٢٩، صفحة ٨٣. توقفت أمس بعد العشاء.',
              style: _body()),
        ],
      ),
    );
  }
}

/// بطاقة «وضع رمضان» في «اليوم»: بارزة تلقائياً في رمضان،
/// وهادئة خارج الشهر مع تفعيل يدوي للتجربة من البطاقة نفسها.
/// تنفيذها كله في `features/ramadan`، وهنا ربطها ببطاقات اليوم.
class RamadanTodayCard extends StatelessWidget {
  const RamadanTodayCard({super.key, this.onActiveChanged});

  /// يعلم «اليوم» هل الوضع ظاهر الآن ليتقدم موضع البطاقة.
  final ValueChanged<bool>? onActiveChanged;

  @override
  Widget build(BuildContext context) {
    return RamadanCard(onActiveChanged: onActiveChanged);
  }
}

/// أرقام عربية مشرقية كما في النموذج المعتمد.
String _arabicNumber(int value) {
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
      .map((String d) => digits[int.parse(d)])
      .join();
}
