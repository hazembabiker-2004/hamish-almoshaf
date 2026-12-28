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
import 'package:hamish_almushaf/features/settings/widgets/appearance_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/focus_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/notifications_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/permissions_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/widgets_section.dart';

/// شاشة الإعدادات: عن التطبيق والمطور، المصادر بنسبة Tanzil
/// وإشعارها، الأذونات المشروحة، الإشعارات المحلية، الـWidgets،
/// وضع التركيز الصارم، وزر رجوع مكتوب، وفهرس أقسام مكتوب أعلى
/// الصفحة يقفز لكل قسم، ومداخل النسخ الاحتياطي والأسماء
/// والتقويم إن مررها الهيكل.
/// المستودع يمرر من الهيكل لقراءة meta المصادر؛ بلا تمرير تعرض
/// صفحة المصادر النسبة الموثقة في TANZIL_SLICE.md §2.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.onBack,
    this.repository,
    this.citiesRepository,
    this.notificationsService,
    this.permissionsGateway,
    this.onOpenBackup,
    this.onOpenNamesDuas,
    this.onOpenCalendar,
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

  /// فتح النسخ الاحتياطي، يمرره الهيكل.
  final VoidCallback? onOpenBackup;

  /// فتح الأسماء الحسنى والأدعية والرقية، يمرره الهيكل.
  final VoidCallback? onOpenNamesDuas;

  /// فتح التقويم الهجري والمناسبات، يمرره الهيكل.
  final VoidCallback? onOpenCalendar;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final GlobalKey _aboutKey = GlobalKey();
  final GlobalKey _entriesKey = GlobalKey();
  final GlobalKey _sourcesKey = GlobalKey();
  final GlobalKey _permissionsKey = GlobalKey();
  final GlobalKey _notificationsKey = GlobalKey();
  final GlobalKey _widgetsKey = GlobalKey();
  final GlobalKey _focusKey = GlobalKey();

  bool get _hasEntries =>
      widget.onOpenBackup != null ||
      widget.onOpenNamesDuas != null ||
      widget.onOpenCalendar != null;

  void _jumpTo(GlobalKey key) {
    final BuildContext? target = key.currentContext;
    if (target == null) {
      return;
    }
    unawaited(
      Scrollable.ensureVisible(
        target,
        alignment: 0,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 350),
      ),
    );
  }

  void _openSources(BuildContext context) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (routeContext) => Scaffold(
            backgroundColor: AppColors.paperWarm,
            body: SafeArea(
              child: SourcesScreen(
                repository: widget.repository,
                onBack: () => Navigator.of(routeContext).pop(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _indexButton(String label, GlobalKey key) {
    return Semantics(
      button: true,
      label: 'اذهب إلى قسم $label',
      onTap: () => _jumpTo(key),
      child: ExcludeSemantics(
        child: InkWell(
          onTap: () => _jumpTo(key),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56, minWidth: 56),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.paperWarm,
              border: Border.all(color: AppColors.goldDark, width: 1.2),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _entryCard({
    required HamishIcon icon,
    required String title,
    required String description,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        button: true,
        label: '$title، $description',
        onTap: onTap,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.paper,
                border: Border.all(color: AppColors.gold),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  HamishIconView(icon: icon, size: 30, color: AppColors.mosque),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          description,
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    button: true,
                    label: 'رجوع',
                    onTap: widget.onBack,
                    child: ExcludeSemantics(
                      child: InkWell(
                        onTap: widget.onBack,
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
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              HamishIconView(
                                icon: HamishIcon.chevron,
                                flipHorizontal: true,
                                size: 24,
                                color: AppColors.mosque,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'رجوع',
                                  style: TextStyle(
                                    fontFamily: 'IBMPlexSansArabic',
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Semantics(
                      header: true,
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
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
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
              const SizedBox(height: 14),
              Semantics(
                header: true,
                child: Text(
                  'فهرس أقسام الإعدادات',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mosqueDark,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (_hasEntries) _indexButton('أبواب أخرى', _entriesKey),
                  _indexButton('المصادر', _sourcesKey),
                  _indexButton('الأذونات', _permissionsKey),
                  _indexButton('الإشعارات', _notificationsKey),
                  _indexButton('الودجتات', _widgetsKey),
                  _indexButton('التركيز', _focusKey),
                  _indexButton('عن التطبيق والمطور', _aboutKey),
                ],
              ),
              const SizedBox(height: 18),
              if (_hasEntries) ...[
                KeyedSubtree(
                  key: _entriesKey,
                  child: const SectionTitle(title: 'أبواب أخرى'),
                ),
                if (widget.onOpenNamesDuas != null)
                  _entryCard(
                    icon: HamishIcon.star,
                    title: 'أسماء الله الحسنى والأدعية والرقية',
                    description: 'الأسماء التسعة والتسعون بشرحها، '
                        'وأدعية مأثورة ورقية شرعية.',
                    onTap: widget.onOpenNamesDuas!,
                  ),
                if (widget.onOpenCalendar != null)
                  _entryCard(
                    icon: HamishIcon.lantern,
                    title: 'التقويم الهجري والمناسبات',
                    description: 'شهرك الهجري ومناسباته، '
                        'ومواضع الأيام الفاضلة.',
                    onTap: widget.onOpenCalendar!,
                  ),
                if (widget.onOpenBackup != null)
                  _entryCard(
                    icon: HamishIcon.bookmark,
                    title: 'النسخ الاحتياطي',
                    description: 'احفظ علاماتك ووردك وموضعك في ملف '
                        'عندك، واستعده متى شئت.',
                    onTap: widget.onOpenBackup!,
                  ),
              ],
              KeyedSubtree(
                key: _sourcesKey,
                child: const SectionTitle(title: 'المصادر'),
              ),
              _entryCard(
                icon: HamishIcon.mushaf,
                title: 'المصادر',
                description: 'نص المصحف وبيانات بنيته: مشروع Tanzil، '
                    'النسبة والترخيص وإشعار الحقوق كاملاً.',
                onTap: () => _openSources(context),
              ),
              KeyedSubtree(
                key: _permissionsKey,
                child: PermissionsSection(gateway: widget.permissionsGateway),
              ),
              KeyedSubtree(
                key: _notificationsKey,
                child: NotificationsSection(
                  service: widget.notificationsService,
                  citiesRepository: widget.citiesRepository,
                ),
              ),
              KeyedSubtree(
                key: _widgetsKey,
                child: const _FoldedSection(
                  title: 'الودجتات على شاشتك',
                  child: WidgetsSection(),
                ),
              ),
              KeyedSubtree(
                key: _focusKey,
                child: const _FoldedSection(
                  title: 'التركيز وحجب التطبيقات',
                  child: FocusSection(),
                ),
              ),
              const AppearanceSection(),
              KeyedSubtree(key: _aboutKey, child: const AboutCard()),
              const SizedBox(height: 22),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: FilledButton(
                  onPressed: widget.onBack,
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

/// قسم مطوي يبنى عند فتحه أول مرة، فتفتح الإعدادات أسرع ولا
/// تقرأ تطبيقات الجهاز ولا تبنى بطاقات الودجتات قبل الحاجة.
class _FoldedSection extends StatelessWidget {
  const _FoldedSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        title: Semantics(
          header: true,
          child: Text(
            title,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.mosqueDark,
            ),
          ),
        ),
        children: <Widget>[child],
      ),
    );
  }
}
