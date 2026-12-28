import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer.dart'
    show CitiesRepository;
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/notifications/notifications.dart'
    show NotificationsService;
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/settings/permissions_platform.dart';
import 'package:hamish_almushaf/features/settings/sources_screen.dart';
import 'package:hamish_almushaf/features/settings/widgets/about_card.dart';
import 'package:hamish_almushaf/features/settings/widgets/focus_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/notifications_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/permissions_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/widgets_section.dart';

/// شاشة الإعدادات: عن التطبيق والمطور، المصادر بنسبة Tanzil
/// وإشعارها، الأذونات المشروحة، الإشعارات المحلية، الـWidgets،
/// وضع التركيز الصارم، وزر رجوع مكتوب، ولا شيء غير ذلك.
/// المستودع يمرر من الهيكل لقراءة meta المصادر؛ بلا تمرير تعرض
/// صفحة المصادر النسبة الموثقة في TANZIL_SLICE.md §2.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.onBack,
    this.repository,
    this.citiesRepository,
    this.notificationsService,
    this.permissionsGateway,
  });

  final VoidCallback onBack;
  final QuranRepository? repository;

  /// مستودع المدن وخدمة الإشعارات يمررهما الهيكل لقسم الإشعارات؛
  /// بلا تمرير ينشآن في القسم نفسه.
  final CitiesRepository? citiesRepository;
  final NotificationsService? notificationsService;

  /// بوابة أذونات قسم الأذونات؛ بلا تمرير تنشأ بوابة المنصة
  /// الحقيقية في القسم نفسه، وتمرر في الاختبارات.
  final PermissionsGateway? permissionsGateway;

  void _openSources(BuildContext context) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (routeContext) => Scaffold(
            backgroundColor: AppColors.paperWarm,
            body: SafeArea(
              child: SourcesScreen(
                repository: repository,
                onBack: () => Navigator.of(routeContext).pop(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'رجوع',
                    child: InkWell(
                      onTap: onBack,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        constraints: const BoxConstraints(
                          minHeight: 56,
                          minWidth: 116,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.paperWarm,
                          border: Border.all(color: AppColors.goldDark),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            HamishIconView(
                              icon: HamishIcon.chevron,
                              flipHorizontal: true,
                              size: 24,
                              color: AppColors.mosque,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'رجوع',
                              style: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Text(
                      'الإعدادات',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'كل ما لا تحتاجه كل يوم، في مكان واحد هادئ: عن التطبيق، '
                'والمصادر، والأذونات المشروحة، والإشعارات، وودجتات '
                'شاشتك، والتركيز.',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 18),
              const AboutCard(),
              const SectionTitle(title: 'المصادر'),
              Semantics(
                button: true,
                label: 'المصادر، نص المصحف وبياناته ومصدرهما وترخيصهما',
                child: InkWell(
                  onTap: () => _openSources(context),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 64),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.paper,
                      border: Border.all(color: AppColors.gold),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      children: [
                        HamishIconView(
                          icon: HamishIcon.mushaf,
                          size: 30,
                          color: AppColors.mosque,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'المصادر',
                                style: TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'نص المصحف وبيانات بنيته: مشروع Tanzil، '
                                'النسبة والترخيص وإشعار الحقوق كاملاً.',
                                style: TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 15,
                                  height: 1.7,
                                  color: AppColors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                        HamishIconView(
                          icon: HamishIcon.chevron,
                          size: 24,
                          color: AppColors.goldDark,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              PermissionsSection(gateway: permissionsGateway),
              NotificationsSection(
                service: notificationsService,
                citiesRepository: citiesRepository,
              ),
              const WidgetsSection(),
              const FocusSection(),
              const SizedBox(height: 22),
              SizedBox(
                height: 56,
                child: FilledButton(
                  onPressed: onBack,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.mosque,
                    foregroundColor: AppColors.paper,
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('رجوع إلى اليوم'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
