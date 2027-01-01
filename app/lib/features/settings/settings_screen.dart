import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer.dart'
    show CitiesRepository;
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/notifications/notifications.dart'
    show NotificationsService;
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/casting/casting_section.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/reciters/widgets/download_all_surahs_card.dart';
import 'package:hamish_almushaf/features/settings/permissions_platform.dart';
import 'package:hamish_almushaf/features/settings/sources_screen.dart';
import 'package:hamish_almushaf/features/settings/widgets/about_card.dart';
import 'package:hamish_almushaf/features/settings/widgets/appearance_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/focus_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/notifications_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/permissions_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/widgets_section.dart';

/// شاشة الإعدادات: الأذونات المشروحة، الإشعارات المحلية،
/// الـWidgets، وضع التركيز الصارم، المظهر ولون التطبيق، ثم
/// «عن التطبيق» وفيه وحده تفاصيل التطبيق ومصادره وحقوقه وعن
/// مطوره، وزر رجوع مكتوب، وفهرس أقسام مكتوب أعلى الصفحة
/// يقفز لكل قسم، ومداخل النسخ الاحتياطي والأسماء والتقويم
/// إن مررها الهيكل.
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
  final GlobalKey _entriesKey = GlobalKey();
  final GlobalKey<_FoldedSectionState> _appearanceKey =
      GlobalKey<_FoldedSectionState>();
  final GlobalKey<_FoldedSectionState> _aboutKey =
      GlobalKey<_FoldedSectionState>();
  final GlobalKey<_FoldedSectionState> _permissionsKey =
      GlobalKey<_FoldedSectionState>();
  final GlobalKey<_FoldedSectionState> _notificationsKey =
      GlobalKey<_FoldedSectionState>();
  final GlobalKey<_FoldedSectionState> _widgetsKey =
      GlobalKey<_FoldedSectionState>();
  final GlobalKey<_FoldedSectionState> _focusKey =
      GlobalKey<_FoldedSectionState>();
  final GlobalKey<_FoldedSectionState> _castingKey =
      GlobalKey<_FoldedSectionState>();
  final GlobalKey<_FoldedSectionState> _downloadKey =
      GlobalKey<_FoldedSectionState>();

  bool get _hasEntries =>
      widget.onOpenBackup != null ||
      widget.onOpenNamesDuas != null ||
      widget.onOpenCalendar != null;

  /// قفزة الفهرس: القسم المطوي ينفتح أولاً بحركته الهادئة،
  /// والتمرير إليه يسير معها بالمنحنى نفسه فلا قفزة ولا تسارع.
  void _jumpTo(GlobalKey key) {
    if (key is GlobalKey<_FoldedSectionState>) {
      key.currentState?.expand();
    }
    final BuildContext? target = key.currentContext;
    if (target == null) {
      return;
    }
    unawaited(hamishScrollTo(target));
  }

  void _openSources(BuildContext context) {
    unawaited(
      Navigator.of(context).push(
        HamishPageRoute<void>(
          reduceMotion: HamishMotion.reduceMotionOf(context),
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
                'كل إعداداتك في مكان واحد هادئ. '
                'اختر قسماً من الفهرس، أو افتحه من عنوانه.',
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
                  _indexButton('تنزيل السور', _downloadKey),
                  _indexButton('الأذونات', _permissionsKey),
                  _indexButton('الإشعارات', _notificationsKey),
                  _indexButton('الودجتات', _widgetsKey),
                  _indexButton('الأجهزة والمزامنة', _castingKey),
                  _indexButton('التركيز', _focusKey),
                  _indexButton('المظهر ولون التطبيق', _appearanceKey),
                  _indexButton('عن التطبيق والمصادر والحقوق', _aboutKey),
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
                    description: 'الأسماء بشرحها، وأدعية ورقية شرعية.',
                    onTap: widget.onOpenNamesDuas!,
                  ),
                if (widget.onOpenCalendar != null)
                  _entryCard(
                    icon: HamishIcon.lantern,
                    title: 'التقويم الهجري والمناسبات',
                    description: 'شهرك الهجري ومناسباته والأيام الفاضلة.',
                    onTap: widget.onOpenCalendar!,
                  ),
                if (widget.onOpenBackup != null)
                  _entryCard(
                    icon: HamishIcon.bookmark,
                    title: 'النسخ الاحتياطي',
                    description: 'احفظ علاماتك ووردك في ملف عندك.',
                    onTap: widget.onOpenBackup!,
                  ),
              ],
              _FoldedSection(
                key: _downloadKey,
                title: 'تنزيل السور',
                hint: 'نزّل كل السور دفعة واحدة لتعمل بلا إنترنت.',
                child: const DownloadAllSurahsCard(),
              ),
              _FoldedSection(
                key: _permissionsKey,
                title: 'الأذونات',
                hint: 'ما يطلبه التطبيق من هاتفك، ولماذا.',
                child: PermissionsSection(
                  gateway: widget.permissionsGateway,
                  deferLoad: true,
                ),
              ),
              _FoldedSection(
                key: _notificationsKey,
                title: 'الإشعارات',
                hint: 'الأذان والذكر والمواقيت والورد، بأوقات تختارها.',
                child: NotificationsSection(
                  service: widget.notificationsService,
                  citiesRepository: widget.citiesRepository,
                  deferLoad: true,
                ),
              ),
              _FoldedSection(
                key: _widgetsKey,
                title: 'الودجتات على شاشتك',
                hint: 'اضغط أي ودجت لتعديل تصميمه وخطه وألوانه.',
                child: const WidgetsSection(deferLoad: true),
              ),
              _FoldedSection(
                key: _castingKey,
                title: 'الأجهزة والمزامنة',
                hint: 'اعرض على شاشة أخرى وزامن أجهزتك.',
                child: const CastingSection(),
              ),
              _FoldedSection(
                key: _focusKey,
                title: 'التركيز وحجب التطبيقات',
                hint: 'وقت محمي لوردك، بلا مشتتات.',
                child: const FocusSection(deferLoad: true),
              ),
              // كل الأقسام تظهر بالطريقة نفسها: عنوان مطوي
              // كسول ينفتح بحركة الهامش عند طلبه وحده، فلا
              // قسم مفتوح دائماً يثقل فتح الإعدادات ولا قسم
              // يختلف عرضه عن بقية الأقسام.
              _FoldedSection(
                key: _appearanceKey,
                title: 'المظهر ولون التطبيق',
                hint: 'فاتح أو ليلي، ولون التطبيق وخطوط الودجتات.',
                child: const AppearanceSection(),
              ),
              _FoldedSection(
                key: _aboutKey,
                title: 'عن التطبيق والمطور',
                hint: 'المصادر والرخص والحقوق كلها هنا.',
                child: AboutCard(onOpenSources: () => _openSources(context)),
              ),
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

/// قسم إعدادات مطوي كسول حقاً: لا يبنى محتواه ولا يقرأ قناة
/// أصلية ولا حالة جهاز قبل أول فتح له، فتفتح الإعدادات كلها
/// خفيفة فوراً. ما بني مرة يبقى حياً بحالته عند الطي وإعادة
/// الفتح فلا يعاد عمل ثقيل ولا تفقد اختيارات. الفتح والإغلاق
/// بحركة الهامش الهادئة: انكشاف متدرج وتلاشٍ وصعود خفيف،
/// بلا تسارع مزعج، ومع تقليل الحركة يظهر ويختفي فوراً.
class _FoldedSection extends StatefulWidget {
  const _FoldedSection({
    super.key,
    required this.title,
    required this.child,
    this.hint,
  });

  final String title;

  /// معلومة القسم وخطوته التالية في سطر واحد قصير كامل،
  /// يظهر تحت العنوان وهو مطوي ومفتوح معاً.
  final String? hint;
  final Widget child;

  @override
  State<_FoldedSection> createState() => _FoldedSectionState();
}

class _FoldedSectionState extends State<_FoldedSection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: HamishMotion.section,
    reverseDuration: HamishMotion.sectionReverse,
  );

  bool _expanded = false;

  /// بني المحتوى مرة على الأقل؛ قبلها لا وجود له في الشجرة.
  bool _built = false;

  /// المحتوى مرئي أو في طريقه للظهور/الاختفاء؛ عند تمام الطي
  /// يحجب عن التخطيط واللمس وقارئ الشاشة مع بقاء حالته حية.
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.dismissed && _visible && mounted) {
        setState(() => _visible = false);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// فتح القسم من فهرس الإعدادات؛ إن كان مفتوحاً بقي كما هو.
  void expand() {
    if (!_expanded) {
      _toggle();
    }
  }

  void _toggle() {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    setState(() {
      _expanded = !_expanded;
      if (_expanded) {
        _built = true;
        _visible = true;
      }
    });
    if (reduceMotion) {
      _controller.value = _expanded ? 1 : 0;
      if (!_expanded) {
        setState(() => _visible = false);
      }
    } else if (_expanded) {
      unawaited(_controller.forward());
    } else {
      unawaited(_controller.reverse());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          button: true,
          header: true,
          expanded: _expanded,
          label: '${widget.title}، ${_expanded ? 'مفتوح' : 'مطوي'}',
          onTap: _toggle,
          child: ExcludeSemantics(
            child: InkWell(
              onTap: _toggle,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                constraints: const BoxConstraints(minHeight: 64),
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            widget.title,
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: AppColors.mosqueDark,
                            ),
                          ),
                          if (widget.hint != null) ...<Widget>[
                            const SizedBox(height: 2),
                            Text(
                              widget.hint!,
                              style: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 14,
                                height: 1.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.goldDark,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: _expanded ? 0.25 : 0,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : HamishMotion.small,
                      curve: HamishMotion.curve,
                      child: HamishIconView(
                        icon: HamishIcon.chevron,
                        size: 26,
                        color: AppColors.goldDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_built)
          Offstage(
            offstage: !_visible,
            // انكشاف الهامش الموحد: المحتوى يرسم مرة داخل
            // حد رسم ثم يقص ويتركب، فلا يعاد رسم قسم طويل
            // كل إطار ولا تجمد حركة فتحه أو طيه.
            child: HamishReveal(
              animation: _controller,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: widget.child,
              ),
            ),
          ),
      ],
    );
  }
}
