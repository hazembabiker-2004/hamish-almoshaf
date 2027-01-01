import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/focus/focus_models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/settings/deferred_load.dart';
import 'package:hamish_almushaf/features/settings/permissions_platform.dart';

/// الأذونات بحالتها الحقيقية من المنصة: إشعارات ومنبهات
/// دقيقة، تخزين عام، حساس اتجاه، وأذونات
/// التركيز الصارم الستة، كل واحد مشروحاً قبل أي طلب وله زر
/// يفتح صفحته الصحيحة في إعدادات النظام.
///
/// فتح القسم يفحص الحالة فقط ولا يطلب إذناً أبداً، والعودة من
/// إعدادات النظام تحدّث الحالة تلقائياً. لا مفاتيح تبديل هنا:
/// منح الإذن وسحبه قرار المستخدم في صفحات النظام وحدها.
class PermissionsSection extends StatefulWidget {
  const PermissionsSection({super.key, this.gateway, this.deferLoad = false});

  /// بوابة الأذونات؛ تمرر في الاختبارات، وبلا تمرير تنشأ
  /// بوابة المنصة الحقيقية هنا.
  final PermissionsGateway? gateway;

  /// تأجيل التحميل حتى تستقر حركة فتح القسم المطوي في
  /// الإعدادات؛ بلا تأجيل عند عرض القسم وحده مباشرة.
  final bool deferLoad;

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
      AppPermission.notifications,
      HamishIcon.lantern,
      'الإشعارات',
      'ينبهك لوقت الصلاة والأذكار والورد فقط.',
      'فتح صفحة الإشعارات في الإعدادات',
    ),
    (
      AppPermission.exactAlarms,
      HamishIcon.minaret,
      'المنبهات الدقيقة',
      'يجعل التنبيه يصلك في وقته تماماً.',
      'فتح صفحة المنبهات الدقيقة في الإعدادات',
    ),
    (
      AppPermission.publicStorage,
      HamishIcon.download,
      'التخزين العام',
      'يحفظ التلاوات التي تنزّلها في ذاكرة هاتفك.',
      'فتح صفحة التخزين في الإعدادات',
    ),
    (
      AppPermission.orientationSensor,
      HamishIcon.kaaba,
      'اتجاه القبلة',
      'يساعد على معرفة اتجاه القبلة من هاتفك.',
      'فتح صفحة التطبيق في الإعدادات',
    ),
    (
      AppPermission.preciseLocation,
      HamishIcon.kaaba,
      'الموقع الدقيق',
      'للقبلة والمواقيت من موضعك. يبقى على هاتفك فقط.',
      'فتح صفحة الموقع في الإعدادات',
    ),
  ];

  final DeferredSectionLoad _deferred = DeferredSectionLoad();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // فحص الحالات بعد استقرار حركة فتح القسم، لا معها.
    if (widget.deferLoad) {
      _deferred.schedule(() => mounted, _reload);
    } else {
      unawaited(_reload());
    }
  }

  @override
  void dispose() {
    _deferred.dispose();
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
          ? 'فتحنا صفحة «$title» في إعدادات هاتفك. قرر هناك ثم عد.'
          : 'تعذر فتح الصفحة. افتح إعدادات هاتفك ثم التطبيقات.';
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
          subtitle: 'كل إذن هنا بحالته الحقيقية. اضغط زره لتقرر بنفسك.',
        ),
        if (loading)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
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
        if (!loading)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(
              liveRegion: true,
              child: Text(
                'المسموح الآن: '
                '\u2066${_items.where((item) => _statusOf(item.$1).state == PermissionState.granted || _statusOf(item.$1).state == PermissionState.notRequired).length}\u2069'
                ' من \u2066${_items.length}\u2069 أذونات. '
                'الباقي قرارك متى احتجته.',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  height: 1.6,
                  color: AppColors.mosqueDark,
                ),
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
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                height: 1.6,
                fontWeight: FontWeight.w800,
                color: AppColors.mosque,
              ),
            ),
          ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: OutlinedButton(
            onPressed: () => unawaited(_reload()),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.mosque,
              side: BorderSide(color: AppColors.mosque, width: 1.4),
              textStyle: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: const Text('أعد فحص الأذونات'),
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
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      explanation,
                      style: TextStyle(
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
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: OutlinedButton(
              onPressed: opening ? null : onOpen,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.mosque,
                side: BorderSide(color: AppColors.mosque, width: 1.4),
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
    return Text(
      status.labelAr,
      style: TextStyle(
        fontFamily: 'IBMPlexSansArabic',
        fontSize: 14,
        height: 1.6,
        fontWeight: FontWeight.w800,
        color: granted ? AppColors.mosque : AppColors.goldDark,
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HamishIconView(
                icon: HamishIcon.star,
                size: 30,
                color: AppColors.mosque,
              ),
              const SizedBox(width: 12),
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
                    const SizedBox(height: 4),
                    Text(
                      'يحجب التطبيقات المشتتة وقت جلستك. '
                      'المكالمات والطوارئ تصلك دائماً.',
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
            Divider(color: AppColors.gold, height: 1),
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
        focus.isRequired ? '${focus.titleAr} · لازم' : focus.titleAr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _focusExplanation(focus),
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 14,
            height: 1.6,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        _StatusLine(status: status),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: OutlinedButton(
            onPressed: opening ? null : () => onOpen(permission, focus.titleAr),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.mosque,
              side: BorderSide(color: AppColors.mosque, width: 1.4),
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
        'يعرف التطبيق المفتوح الآن ليحجبه وقت التركيز.',
      FocusPermission.overlay => 'يظهر شاشة التركيز فوق التطبيق المحجوب.',
      FocusPermission.doNotDisturb =>
        'يهدئ الإشعارات وقت التركيز، والمكالمات تصلك دائماً.',
      FocusPermission.notifications => 'ينبهك عند انتهاء وقت التركيز.',
      FocusPermission.exactAlarms => 'ينهي التركيز في وقته تماماً.',
      FocusPermission.boot => 'يكمل جلستك بعد إعادة تشغيل الهاتف.',
    };
