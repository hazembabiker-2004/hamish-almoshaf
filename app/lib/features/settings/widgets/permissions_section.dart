import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/focus/focus_models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/settings/permissions_platform.dart';

/// الأذونات بحالتها الحقيقية من المنصة: موقع تقريبي اختياري،
/// إشعارات ومنبهات دقيقة، تخزين عام، حساس اتجاه، وأذونات
/// التركيز الصارم الستة، كل واحد مشروحاً قبل أي طلب وله زر
/// يفتح صفحته الصحيحة في إعدادات النظام.
///
/// فتح القسم يفحص الحالة فقط ولا يطلب إذناً أبداً، والعودة من
/// إعدادات النظام تحدّث الحالة تلقائياً. لا مفاتيح تبديل هنا:
/// منح الإذن وسحبه قرار المستخدم في صفحات النظام وحدها.
class PermissionsSection extends StatefulWidget {
  const PermissionsSection({super.key, this.gateway});

  /// بوابة الأذونات؛ تمرر في الاختبارات، وبلا تمرير تنشأ
  /// بوابة المنصة الحقيقية هنا.
  final PermissionsGateway? gateway;

  @override
  State<PermissionsSection> createState() => _PermissionsSectionState();
}

class _PermissionsSectionState extends State<PermissionsSection>
    with WidgetsBindingObserver {
  late final PermissionsGateway _gateway =
      widget.gateway ?? PlatformPermissionsGateway();

  Map<AppPermission, PermissionStatus>? _statuses;
  String? _note;
  AppPermission? _opening;

  static const List<(AppPermission, HamishIcon, String, String, String)>
      _items = [
    (
      AppPermission.coarseLocation,
      HamishIcon.compass,
      'الموقع التقريبي (اختياري)',
      'إن منحته عرف التطبيق مدينتك التقريبية لحساب مواقيتها '
          'واتجاه القبلة على هاتفك، ولا يغادر موقعك هاتفك. '
          'وبدونه تختار مدينتك بنفسك من قائمة المدن ويعمل كل شيء.',
      'فتح صفحة الموقع في الإعدادات',
    ),
    (
      AppPermission.notifications,
      HamishIcon.lantern,
      'الإشعارات',
      'لتنبيهك عند دخول وقت الصلاة ووقت أذكارك ووردك اليومي، '
          'ولا إشعارات غيرها. تفعيلها وإيقافها من قسم الإشعارات '
          'تحت، ومنح إذنها من صفحة النظام.',
      'فتح صفحة الإشعارات في الإعدادات',
    ),
    (
      AppPermission.exactAlarms,
      HamishIcon.minaret,
      'المنبهات الدقيقة',
      'حتى يصلك تنبيه الأذان ويرفع حظر التركيز في وقتهما '
          'تماماً لا بعدهما بدقائق. بدونه تعمل التنبيهات لكنها '
          'قد تتأخر قليلاً.',
      'فتح صفحة المنبهات الدقيقة في الإعدادات',
    ),
    (
      AppPermission.publicStorage,
      HamishIcon.download,
      'التخزين العام',
      'لحفظ التلاوات التي تنزّلها في Music/هامش المصحف داخل '
          'ذاكرة هاتفك العامة، فتبقى لك ولو حذفت التطبيق، '
          'ولرؤية ما نزلته من تثبيت سابق.',
      'فتح صفحة التخزين في الإعدادات',
    ),
    (
      AppPermission.orientationSensor,
      HamishIcon.kaaba,
      'حساس الاتجاه',
      'به تدور بوصلة القبلة مع هاتفك لتشير إلى الكعبة. لا إذن '
          'تشغيل له في النظام؛ إن غاب من هاتفك بقي اتجاه القبلة '
          'مكتوباً بالدرجات من مدينتك.',
      'فتح صفحة التطبيق في الإعدادات',
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_reload());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // عودة من إعدادات النظام: إعادة فحص الحالة فقط، بلا طلب.
    if (state == AppLifecycleState.resumed) {
      unawaited(_reload());
    }
  }

  Future<void> _reload() async {
    final Map<AppPermission, PermissionStatus> statuses =
        await _gateway.statuses();
    if (mounted) {
      setState(() => _statuses = statuses);
    }
  }

  Future<void> _openSettings(AppPermission permission, String title) async {
    setState(() {
      _opening = permission;
      _note = null;
    });
    final bool opened = await _gateway.openSettings(permission);
    if (!mounted) {
      return;
    }
    setState(() {
      _opening = null;
      _note = opened
          ? 'فتحنا صفحة «$title» في إعدادات هاتفك؛ قرر هناك ثم '
              'عد، وستتحدث الحالة هنا وحدها.'
          : 'تعذر فتح صفحة «$title» من هذا البناء الآن؛ افتح '
              'إعدادات هاتفك ثم التطبيقات ثم هامش المصحف.';
    });
    if (opened) {
      await _reload();
    }
  }

  PermissionStatus _statusOf(AppPermission permission) =>
      _statuses?[permission] ?? PermissionStatus.unknown;

  @override
  Widget build(BuildContext context) {
    final bool loading = _statuses == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(
          title: 'الأذونات',
          subtitle: 'حالة كل إذن كما هي فعلاً على هاتفك الآن، '
              'مشروحاً قبل أن يطلب منك. فتح هذا القسم لا يطلب '
              'إذناً؛ الزر يفتح صفحة الإذن في إعدادات هاتفك '
              'وأنت تقرر هناك.',
        ),
        if (loading)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'جارٍ قراءة حالة الأذونات من هاتفك، لحظة هادئة…',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.goldDark,
              ),
            ),
          ),
        for (final (permission, icon, title, explanation, buttonLabel)
            in _items)
          _PermissionCard(
            icon: icon,
            title: title,
            explanation: explanation,
            status: _statusOf(permission),
            buttonLabel: buttonLabel,
            opening: _opening == permission,
            onOpen: () => unawaited(_openSettings(permission, title)),
          ),
        _FocusPermissionsCard(
          statusOf: _statusOf,
          opening: _opening,
          onOpen: (AppPermission permission, String title) =>
              unawaited(_openSettings(permission, title)),
        ),
        if (_note != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _note!,
              style: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                height: 1.6,
                fontWeight: FontWeight.w800,
                color: AppColors.mosque,
              ),
            ),
          ),
        SizedBox(
          height: 52,
          child: OutlinedButton(
            onPressed: () => unawaited(_reload()),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.mosque,
              side: const BorderSide(color: AppColors.mosque, width: 1.4),
              textStyle: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: const Text('تحديث حالة الأذونات'),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// بطاقة إذن واحد بالتصميم المعتمد: أيقونة رسمية، عنوان، شرح،
/// حالة مكتوبة، وزر لصفحة الإذن في النظام.
class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.explanation,
    required this.status,
    required this.buttonLabel,
    required this.opening,
    required this.onOpen,
  });

  final HamishIcon icon;
  final String title;
  final String explanation;
  final PermissionStatus status;
  final String buttonLabel;
  final bool opening;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HamishIconView(icon: icon, size: 30, color: AppColors.mosque),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      explanation,
                      style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        height: 1.6,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _StatusLine(status: status),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 52,
            child: OutlinedButton(
              onPressed: opening ? null : onOpen,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.mosque,
                side: const BorderSide(color: AppColors.mosque, width: 1.4),
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(opening ? 'جارٍ فتح الإعدادات…' : buttonLabel),
            ),
          ),
        ],
      ),
    );
  }
}

/// سطر الحالة مكتوباً كاملاً، ومعه شرح المنصة إن أرسلته.
class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.status});

  final PermissionStatus status;

  @override
  Widget build(BuildContext context) {
    final bool granted = status.state == PermissionState.granted ||
        status.state == PermissionState.notRequired;
    return Semantics(
      liveRegion: true,
      label: status.labelAr,
      child: Text(
        status.detailAr == null
            ? status.labelAr
            : '${status.labelAr}، ${status.detailAr}',
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 13,
          height: 1.6,
          fontWeight: FontWeight.w800,
          color: granted ? AppColors.mosque : AppColors.goldDark,
        ),
      ),
    );
  }
}

/// بطاقة التركيز الصارم: أذوناته الستة بحالتها الحقيقية، كل
/// واحد بشرحه المعتمد وزر صفحته، والإلزامي موسوماً باسمه.
/// طلبها الفعلي يبقى عند أول ضغط على بدء التركيز في قسمه تحت،
/// واحداً واحداً؛ هنا عرض حالة وطريق إلى الصفحات فقط.
class _FocusPermissionsCard extends StatelessWidget {
  const _FocusPermissionsCard({
    required this.statusOf,
    required this.opening,
    required this.onOpen,
  });

  final PermissionStatus Function(AppPermission) statusOf;
  final AppPermission? opening;
  final void Function(AppPermission, String) onOpen;

  static const List<AppPermission> _focusPermissions = <AppPermission>[
    AppPermission.focusUsageAccess,
    AppPermission.focusOverlay,
    AppPermission.focusDoNotDisturb,
    AppPermission.focusNotifications,
    AppPermission.focusExactAlarms,
    AppPermission.focusBoot,
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HamishIconView(
                icon: HamishIcon.star,
                size: 30,
                color: AppColors.mosque,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'التركيز الصارم',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'أذونات حظر التطبيقات المشتتة أثناء جلستك. '
                      'لا تطلب إلا عند أول ضغط على بدء التركيز '
                      'في قسمه تحت، واحداً واحداً بشرحه؛ وهنا '
                      'حالتها الآن وطريق صفحاتها. المكالمات '
                      'والطوارئ والمنبهات والمواقيت لا تحظر أبداً.',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        height: 1.6,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          for (final AppPermission permission in _focusPermissions) ...[
            const SizedBox(height: 14),
            const Divider(color: AppColors.gold, height: 1),
            const SizedBox(height: 12),
            _FocusPermissionRow(
              permission: permission,
              status: statusOf(permission),
              opening: opening == permission,
              onOpen: onOpen,
            ),
          ],
        ],
      ),
    );
  }
}

class _FocusPermissionRow extends StatelessWidget {
  const _FocusPermissionRow({
    required this.permission,
    required this.status,
    required this.opening,
    required this.onOpen,
  });

  final AppPermission permission;
  final PermissionStatus status;
  final bool opening;
  final void Function(AppPermission, String) onOpen;

  @override
  Widget build(BuildContext context) {
    final FocusPermission focus = permission.focusPermission!;
    final String title =
        focus.isRequired ? '${focus.titleAr} (إلزامي للحظر)' : focus.titleAr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _focusExplanation(focus),
          style: const TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 14,
            height: 1.6,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        _StatusLine(status: status),
        const SizedBox(height: 10),
        SizedBox(
          height: 52,
          child: OutlinedButton(
            onPressed: opening ? null : () => onOpen(permission, focus.titleAr),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.mosque,
              side: const BorderSide(color: AppColors.mosque, width: 1.4),
              textStyle: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: Text(
              opening
                  ? 'جارٍ فتح الإعدادات…'
                  : 'فتح صفحة «${focus.titleAr}» في الإعدادات',
            ),
          ),
        ),
      ],
    );
  }
}

/// شرح أذونات التركيز في قسم الأذونات، بنفس معنى شرح قسم
/// التركيز المعتمد وبلا كلمات محظورة في الإعدادات.
String _focusExplanation(FocusPermission focus) => switch (focus) {
      FocusPermission.usageAccess =>
        'به يعرف التطبيق أي تطبيق فتحته الآن، فإذا كان من '
            'المحظورين أظهر شاشة التركيز فوقه. لا يقرأ محتوى '
            'أي تطبيق ولا يغادر هذا البيان جهازك. بدونه لا حظر.',
      FocusPermission.overlay =>
        'به تظهر شاشة التركيز كاملة فوق التطبيق المحظور عند '
            'فتحه. بدونه لا يستطيع التطبيق مقاطعة فتحه، فلا حظر.',
      FocusPermission.doNotDisturb =>
        'يهدئ الإشعارات المشتتة أثناء جلستك، بسياسة تسمح دائماً '
            'بالمكالمات والمنبهات والتذكيرات فلا يحجب مكالمة ولا '
            'منبهاً ولا تنبيه مواقيت. اختياري ويعمل الحظر بدونه.',
      FocusPermission.notifications =>
        'به يبقى إشعار ظاهر بأن التركيز يعمل ومتى ينتهي، وينبهك '
            'عند انتهاء الوقت ورفع الحظر. اختياري، لكنك لن '
            'تتلقى تنبيه الانتهاء بدونه.',
      FocusPermission.exactAlarms =>
        'به يرفع الحظر في لحظة انتهاء الوقت ولو كان التطبيق '
            'مغلقاً والهاتف نائماً. بدونه قد يتأخر الرفع دقائق '
            'حتى يستيقظ الهاتف. اختياري.',
      FocusPermission.boot =>
        'به تستأنف جلسة سارية بعد إعادة تشغيل الهاتف. يمنح '
            'عادة بالتثبيت، وبعض الهواتف تضيف «بدءاً تلقائياً» '
            'من إعداداتها تراجعه بنفسك. اختياري.',
    };
