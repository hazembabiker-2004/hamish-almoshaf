import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/prayer/prayer_data.dart';
import 'package:hamish_almushaf/features/prayer/widgets/qibla_compass.dart';

/// شاشة المواقيت: بطل الصلاة القادمة بعدّ تنازلي حيّ من ساعة الجهاز،
/// بطاقات الصلوات والشروق بأجراس تنبيه تعمل، وقبلة ببوصلة مرسومة ودرجة
/// وإرشاد مكتوب. الأوقات نموذج موسوم حتى يدخل الحساب المحلي لمدينتك.
class PrayerScreen extends StatefulWidget {
  const PrayerScreen({super.key});

  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> {
  Timer? _timer;
  DateTime _now = DateTime.now();
  final Set<String> _alertsOn = <String>{
    for (final p in kPrayerTimesSample.where((p) => p.isPrayer)) p.name,
  };

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _countdownLabel(Duration remaining) {
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes % 60;
    final seconds = remaining.inSeconds % 60;
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(hours)}:${two(minutes)}:${two(seconds)}';
  }

  @override
  Widget build(BuildContext context) {
    final next = nextPrayer(_now);
    final remaining = next.at.difference(_now);

    final timesColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(
          title: 'مواقيت اليوم',
          subtitle:
              'أوقات نموذج، والحساب المحلي لمدينتك يدخل في موجة المواقيت.',
        ),
        for (final prayer in kPrayerTimesSample)
          _PrayerRow(
            prayer: prayer,
            isNext: prayer.name == next.prayer.name,
            alertOn: _alertsOn.contains(prayer.name),
            onToggleAlert: prayer.isPrayer
                ? () => setState(() {
                      if (_alertsOn.contains(prayer.name)) {
                        _alertsOn.remove(prayer.name);
                      } else {
                        _alertsOn.add(prayer.name);
                      }
                    })
                : null,
          ),
      ],
    );

    const qiblaColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: const [
        SectionTitle(
          title: 'القبلة',
          subtitle: 'درجة نموذج، وتحسب من موقعك على هاتفك في موجة المواقيت.',
        ),
        MarginFrame(
          marginLabel: 'القبلة',
          child: Column(
            children: [
              QiblaCompass(degrees: kQiblaDegreesSample),
              SizedBox(height: 14),
              Text(
                'اتجاه القبلة 58 درجة من الشمال',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'قف ووجه الهاتف أمامك، ثم در ببطء حتى يستقر سهم الكعبة '
                'في الأعلى، فذلك وجهك إلى القبلة بإذن الله. '
                'أبعد الهاتف عن الحديد والمغناطيس حتى لا تختل البوصلة.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  height: 1.7,
                  color: AppColors.ink,
                ),
              ),
              SizedBox(height: 10),
              SampleTag(label: 'درجة نموذج'),
            ],
          ),
        ),
      ],
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MarginFrame(
                    marginLabel: 'الصلاة القادمة',
                    child: Column(
                      children: [
                        const Row(
                          children: [
                            HamishIconView(
                              icon: HamishIcon.minaret,
                              size: 30,
                              color: AppColors.mosque,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'الصلاة القادمة',
                                style: TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                            SampleTag(label: 'وقت نموذج'),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          next.prayer.name,
                          style: const TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 52,
                            fontWeight: FontWeight.w700,
                            color: AppColors.mosqueDark,
                          ),
                        ),
                        Text(
                          'عند الساعة ${next.prayer.clockLabel}',
                          style: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.goldDark,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Semantics(
                          label:
                              'المتبقي على ${next.prayer.name} ${_countdownLabel(remaining)}',
                          child: Text(
                            _countdownLabel(remaining),
                            style: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 44,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        const Text(
                          'المتبقي من ساعة هاتفك الآن',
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
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: timesColumn),
                        const SizedBox(width: 24),
                        const Expanded(flex: 5, child: qiblaColumn),
                      ],
                    )
                  else ...[
                    timesColumn,
                    qiblaColumn,
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({
    required this.prayer,
    required this.isNext,
    required this.alertOn,
    required this.onToggleAlert,
  });

  final PrayerTimeSample prayer;
  final bool isNext;
  final bool alertOn;
  final VoidCallback? onToggleAlert;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 68),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isNext ? AppColors.mist : AppColors.paper,
        border: Border.all(
          color: isNext ? AppColors.mosque : AppColors.gold,
          width: isNext ? 1.8 : 1.2,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  prayer.name,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 25,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                Text(
                  isNext
                      ? 'الصلاة القادمة · وقت نموذج'
                      : prayer.isPrayer
                          ? 'وقت نموذج'
                          : 'علامة وقت الشروق · نموذج',
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.goldDark,
                  ),
                ),
              ],
            ),
          ),
          Text(
            prayer.clockLabel,
            style: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.mosqueDark,
            ),
          ),
          const SizedBox(width: 14),
          if (onToggleAlert != null)
            Semantics(
              button: true,
              selected: alertOn,
              label: alertOn
                  ? 'تنبيه ${prayer.name} يعمل، اضغط لإسكاته'
                  : 'تنبيه ${prayer.name} صامت، اضغط لتشغيله',
              child: InkWell(
                onTap: onToggleAlert,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  constraints:
                      const BoxConstraints(minWidth: 76, minHeight: 56),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: alertOn ? AppColors.paperWarm : AppColors.paper,
                    border: Border.all(color: AppColors.goldDark),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      DrawnBell(active: alertOn),
                      Text(
                        alertOn ? 'التنبيه يعمل' : 'التنبيه صامت',
                        style: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            const SizedBox(
              width: 76,
              child: Text(
                'بلا تنبيه',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
