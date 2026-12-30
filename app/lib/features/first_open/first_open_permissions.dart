/// أذونات أول فتح: بعد تثبيت التطبيق وأول فتح له وانتهاء
/// الإنترو، تطلب الأذونات كلها واحداً واحداً بكلمات بسيطة،
/// كما أمر صاحب التطبيق. كل خطوة تشرح ببساطة لماذا الإذن
/// وماذا يحدث إن رفض، وزرها يطلب إذن النظام أو يفتح صفحته
/// في الإعدادات إن كان من الأذونات التي لا يمنحها أندرويد
/// بنافذة. كل خطوة تقبل التخطي، والكل يقبل التخطي، وأي
/// تعذر في خطوة لا يكسر بدء التطبيق ولا يمنع بقية الخطوات.
/// ما منح أصلاً أو لا يحتاج إذناً على نسخة الهاتف يتخطى
/// وحده. إن أغلق التطبيق في المنتصف استؤنف من خطوته في
/// الفتح التالي، وإن أتم أو تخطى الكل لم يعرض مرة أخرى.
/// مستخدم قديم حدّث التطبيق لا يفاجأ به: لا يعرض إلا لمن
/// رأى إنترو أول مرة أو بدأه ولم يتمه.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/focus/focus_models.dart';
import 'package:hamish_almushaf/core/focus/focus_platform.dart';
import 'package:hamish_almushaf/core/focus/method_channel_focus_platform.dart';
import 'package:hamish_almushaf/core/notifications/notifications.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/features/settings/permissions_platform.dart'
    show PermissionsChannel;
import 'package:shared_preferences/shared_preferences.dart';

/// خطوة إذن واحدة في أول فتح، بترتيب طلبها.
enum FirstOpenPermissionStep {
  notifications(
    title: 'الإشعارات',
    why: 'لتصلك مواقيت الصلاة والأذكار وذكر كل ٣ دقائق. '
        'إن رفضت بقي التطبيق يعمل كما هو، ولن تصلك تنبيهات.',
    button: 'السماح بالإشعارات',
    opensSettings: false,
  ),
  exactAlarms(
    title: 'المنبهات الدقيقة',
    why: 'لتصل تنبيهات الصلاة والأذكار في وقتها تماماً. '
        'بدونها قد يؤخرها الهاتف قليلاً توفيراً للبطارية. '
        'هذا الإذن يمنح من صفحة في إعدادات الهاتف.',
    button: 'فتح صفحة المنبهات الدقيقة',
    opensSettings: true,
  ),
  preciseLocation(
    title: 'موقعك',
    why: 'لحساب اتجاه القبلة ومواقيت الصلاة على هاتفك وحده. '
        'لا نرسل موقعك إلى أحد ولا نتتبعك، واختيار مدينتك '
        'بيدك بديل كامل إن رفضت.',
    button: 'السماح بالموقع',
    opensSettings: false,
  ),
  publicStorage(
    title: 'ملفاتك الصوتية والصور',
    why: 'لحفظ تلاواتك المنزلة وصور الآيات والأذكار في '
        'ذاكرة هاتفك العامة، فتبقى لك حتى لو حذفت التطبيق '
        'وتجدها في المعرض والموسيقى. إن رفضت بقيت تنزيلاتك '
        'داخل التطبيق وحده.',
    button: 'السماح بالملفات',
    opensSettings: false,
  ),
  focusUsageAccess(
    title: 'معرفة التطبيق المفتوح',
    why: 'لوضع التركيز الصارم: يعرف التطبيق المفتوح الآن '
        'ليحجبه وقت جلستك. بدونه لا حظر، وبقية التطبيق '
        'تعمل كما هي. يمنح من صفحة في إعدادات الهاتف.',
    button: 'فتح صفحة هذا الإذن',
    opensSettings: true,
  ),
  focusOverlay(
    title: 'الظهور فوق التطبيقات',
    why: 'ليظهر شاشة التركيز فوق التطبيق المحجوب وقت '
        'جلستك. بدونه لا حظر. يمنح من صفحة في إعدادات '
        'الهاتف.',
    button: 'فتح صفحة هذا الإذن',
    opensSettings: true,
  ),
  focusDoNotDisturb(
    title: 'عدم الإزعاج',
    why: 'ليهدئ إشعارات هاتفك وقت جلسة التركيز، '
        'والمكالمات تصلك دائماً. يمنح من صفحة في إعدادات '
        'الهاتف، ويجوز تخطيه.',
    button: 'فتح صفحة هذا الإذن',
    opensSettings: true,
  );

  const FirstOpenPermissionStep({
    required this.title,
    required this.why,
    required this.button,
    required this.opensSettings,
  });

  /// اسم الإذن بكلمات بسيطة.
  final String title;

  /// لماذا يحتاجه التطبيق وماذا يحدث إن رفض، ببساطة.
  final String why;

  /// زر طلب الإذن أو فتح صفحته.
  final String button;

  /// هل يمنح من صفحة إعدادات لا من نافذة نظامية؟
  final bool opensSettings;
}

/// ما يحتاجه تدفق أول فتح من المنصة؛ وهمي في الاختبارات.
abstract interface class FirstOpenPermissionsGateway {
  /// هل الخطوة ممنوحة أصلاً أو لا تحتاج إذناً على هذا
  /// الهاتف، فتتخطى وحدها؟ تعذر القراءة يعني false فيعرض
  /// طلبها على المستخدم ولا يدّعى منح.
  Future<bool> isSatisfied(FirstOpenPermissionStep step);

  /// يطلب الإذن بنافذة النظام أو يفتح صفحته في الإعدادات.
  /// يعيد هل منح فعلاً، أو هل فتحت الصفحة لأذونات الإعدادات.
  Future<bool> request(FirstOpenPermissionStep step);
}

/// تنفيذ البوابة فوق قنوات المنصة المسجلة أصلاً، وقناة
/// الأذونات لطلب الموقع والملفات بنافذة النظام.
final class PlatformFirstOpenPermissionsGateway
    implements FirstOpenPermissionsGateway {
  PlatformFirstOpenPermissionsGateway({
    NotificationsPlatform? notificationsPlatform,
    FocusPlatform? focusPlatform,
    MethodChannel? permissionsChannel,
  })  : _notifications =
            notificationsPlatform ?? MethodChannelNotificationsPlatform(),
        _focus = focusPlatform ?? MethodChannelFocusPlatform(),
        _channel =
            permissionsChannel ?? const MethodChannel(PermissionsChannel.name);

  final NotificationsPlatform _notifications;
  final FocusPlatform _focus;
  final MethodChannel _channel;

  FocusPermission? _focusPermission(FirstOpenPermissionStep step) =>
      switch (step) {
        FirstOpenPermissionStep.focusUsageAccess => FocusPermission.usageAccess,
        FirstOpenPermissionStep.focusOverlay => FocusPermission.overlay,
        FirstOpenPermissionStep.focusDoNotDisturb =>
          FocusPermission.doNotDisturb,
        _ => null,
      };

  @override
  Future<bool> isSatisfied(FirstOpenPermissionStep step) async {
    try {
      return switch (step) {
        FirstOpenPermissionStep.notifications =>
          (await _notifications.permissionStatus()).notificationsGranted,
        FirstOpenPermissionStep.exactAlarms =>
          (await _notifications.permissionStatus()).exactAlarmsAllowed,
        FirstOpenPermissionStep.preciseLocation => await _runtimeGranted(
            'preciseLocation',
          ),
        FirstOpenPermissionStep.publicStorage => await _runtimeGranted(
            'publicStorage',
          ),
        _ => (await _focus.permissionStatus()).isGranted(
            _focusPermission(step)!,
          ),
      };
    } on Object {
      return false;
    }
  }

  Future<bool> _runtimeGranted(String permission) async {
    final Map<Object?, Object?>? raw =
        await _channel.invokeMapMethod<Object?, Object?>('getPermissionStatus');
    return raw?['${permission}Granted'] == true;
  }

  @override
  Future<bool> request(FirstOpenPermissionStep step) async {
    try {
      return switch (step) {
        FirstOpenPermissionStep.notifications =>
          await _notifications.requestNotificationPermission(),
        FirstOpenPermissionStep.exactAlarms =>
          await _notifications.openExactAlarmSettings() ||
              (await _notifications.permissionStatus()).exactAlarmsAllowed,
        FirstOpenPermissionStep.preciseLocation => await _requestRuntime(
            'preciseLocation',
          ),
        FirstOpenPermissionStep.publicStorage => await _requestRuntime(
            'publicStorage',
          ),
        _ => await _focus.openPermissionSettings(_focusPermission(step)!),
      };
    } on Object {
      return false;
    }
  }

  Future<bool> _requestRuntime(String permission) async {
    return await _channel.invokeMethod<bool>(
          'requestPermission',
          <String, Object?>{'permission': permission},
        ) ??
        false;
  }
}

/// حالة تدفق أول فتح المحفوظة على الهاتف.
abstract final class FirstOpenPermissionsState {
  static const String _doneKey = 'hamish_first_open_permissions_done_v1';
  static const String _startedKey = 'hamish_first_open_permissions_started_v1';
  static const String _stepKey = 'hamish_first_open_permissions_step_v1';

  /// هل يعرض التدفق الآن؟ لمن رأى إنترو أول مرة، أو بدأه
  /// ولم يتمه فيستأنف. تعذر القراءة يعني لا عرض، فلا يكسر
  /// بدء التطبيق أبداً.
  static Future<bool> shouldShow({required bool fullIntroShown}) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 2));
      if (prefs.getBool(_doneKey) ?? false) {
        return false;
      }
      return fullIntroShown || (prefs.getBool(_startedKey) ?? false);
    } on Object {
      return false;
    }
  }

  static Future<int> savedStep() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_stepKey) ?? 0;
    } on Object {
      return 0;
    }
  }

  static Future<void> markStarted(int step) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_startedKey, true);
      await prefs.setInt(_stepKey, step);
    } on Object {
      // تعذر الحفظ لا يكسر التدفق ولا البدء.
    }
  }

  static Future<void> markDone() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_doneKey, true);
      await prefs.remove(_stepKey);
    } on Object {
      // تعذر الحفظ لا يكسر البدء.
    }
  }
}

/// يعرض تدفق أذونات أول فتح لوحاً من الأسفل؛ لا يغلق بسحب
/// أو ضغط خارجه، بل بأزراره المكتوبة: طلب أو تخطي واحد أو
/// تخطي الكل، فلا يعلق المستخدم ولا يكسر بدؤه.
Future<void> showFirstOpenPermissions(
  BuildContext context, {
  FirstOpenPermissionsGateway? gateway,
}) {
  return showHamishSheet<void>(
    context: context,
    backgroundColor: AppColors.paper,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (BuildContext sheetContext) =>
        FirstOpenPermissionsSheet(gateway: gateway),
  );
}

class FirstOpenPermissionsSheet extends StatefulWidget {
  const FirstOpenPermissionsSheet({super.key, this.gateway});

  final FirstOpenPermissionsGateway? gateway;

  @override
  State<FirstOpenPermissionsSheet> createState() =>
      _FirstOpenPermissionsSheetState();
}

class _FirstOpenPermissionsSheetState extends State<FirstOpenPermissionsSheet>
    with WidgetsBindingObserver {
  late final FirstOpenPermissionsGateway _gateway =
      widget.gateway ?? PlatformFirstOpenPermissionsGateway();

  int _index = 0;
  bool _loading = true;
  bool _busy = false;
  bool _waitingSettingsReturn = false;
  String? _note;

  FirstOpenPermissionStep get _step => FirstOpenPermissionStep.values[_index];

  bool get _finished => _index >= FirstOpenPermissionStep.values.length;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // عودة من صفحة إذن في الإعدادات: إن منح أكملنا للخطوة
    // التالية وحدنا، وإن لم يمنح بقيت الخطوة بأزرارها.
    if (state == AppLifecycleState.resumed && _waitingSettingsReturn) {
      _waitingSettingsReturn = false;
      unawaited(_advanceIfSatisfied());
    }
  }

  Future<void> _start() async {
    final int saved = await FirstOpenPermissionsState.savedStep();
    _index = saved.clamp(0, FirstOpenPermissionStep.values.length);
    await FirstOpenPermissionsState.markStarted(_index);
    await _skipSatisfied();
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  /// يتخطى الخطوات الممنوحة أصلاً أو التي لا تحتاج إذناً.
  Future<void> _skipSatisfied() async {
    while (!_finished && await _gateway.isSatisfied(_step)) {
      _index++;
    }
    await FirstOpenPermissionsState.markStarted(_index);
  }

  Future<void> _advanceIfSatisfied() async {
    if (_finished || _busy) {
      return;
    }
    if (await _gateway.isSatisfied(_step)) {
      _index++;
      await _skipSatisfied();
      if (mounted) {
        setState(() => _note = null);
      }
    } else if (mounted) {
      setState(() {
        _note = 'لم يمنح هذا الإذن بعد. جرّب مرة أخرى أو تخطّه، '
            'وبقية التطبيق تعمل كما هي.';
      });
    }
  }

  Future<void> _request() async {
    if (_busy || _finished) {
      return;
    }
    setState(() {
      _busy = true;
      _note = null;
    });
    final FirstOpenPermissionStep step = _step;
    final bool outcome = await _gateway.request(step);
    if (!mounted) {
      return;
    }
    if (step.opensSettings) {
      // الصفحة فتحت أو الإذن ممنوح أصلاً؛ العودة من
      // الإعدادات تكمل وحدها إن منح.
      _waitingSettingsReturn = outcome;
      setState(() {
        _busy = false;
        _note = outcome
            ? 'أكمل في إعدادات الهاتف ثم عد إلى هنا، '
                'وسنكمل من حيث وقفنا.'
            : 'تعذر فتح صفحة هذا الإذن على هاتفك. تخطّه الآن '
                'وامنحه لاحقاً من إعدادات التطبيق متى شئت.';
      });
      if (outcome) {
        await _advanceIfSatisfied();
      }
      return;
    }
    // نافذة النظام أجيبت منحاً أو رفضاً؛ نكمل للخطوة التالية.
    _index++;
    await _skipSatisfied();
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  Future<void> _skipStep() async {
    if (_busy || _finished) {
      return;
    }
    _waitingSettingsReturn = false;
    _index++;
    await _skipSatisfied();
    if (mounted) {
      setState(() => _note = null);
    }
  }

  Future<void> _finish() async {
    await FirstOpenPermissionsState.markDone();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.92;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: _loading
                  ? Text(
                      'لحظة هادئة… جارٍ تجهيز أذونات التطبيق.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        height: 1.7,
                        color: AppColors.ink,
                      ),
                    )
                  : _finished
                      ? _doneView()
                      : _stepView(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _doneView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            'أهلاً بك في هامش المصحف',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 23,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'انتهينا من الأذونات. بقية ما يحتاجه التطبيق '
          '(الاتصال لتنزيل التلاوات، والاستئناف بعد إعادة '
          'تشغيل الهاتف، وحساس اتجاه القبلة، واهتزاز '
          'الإشعارات) لا يحتاج طلباً '
          'منك. أي إذن تخطيته تستطيع منحه لاحقاً من '
          'الإعدادات داخل التطبيق متى شئت.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            height: 1.8,
            fontWeight: FontWeight.w600,
            color: AppColors.goldDark,
          ),
        ),
        const SizedBox(height: 18),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: FilledButton(
            onPressed: () => unawaited(_finish()),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.mosque,
              foregroundColor: AppColors.paper,
              textStyle: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: const Text('ابدأ'),
          ),
        ),
      ],
    );
  }

  Widget _stepView() {
    final FirstOpenPermissionStep step = _step;
    final int total = FirstOpenPermissionStep.values.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            'أذونات التطبيق، واحداً واحداً',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          label: 'خطوة ${_index + 1} من $total: ${step.title}',
          child: ExcludeSemantics(
            child: Text(
              'خطوة ${_index + 1} من $total',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.goldDark,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: (_index + 1) / total,
            minHeight: 10,
            backgroundColor: AppColors.mist,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.mosque),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          step.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppColors.mosqueDark,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          step.why,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16.5,
            height: 1.8,
            fontWeight: FontWeight.w600,
            color: AppColors.ink,
          ),
        ),
        if (_note != null) ...<Widget>[
          const SizedBox(height: 14),
          Semantics(
            liveRegion: true,
            child: Text(
              _note!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                height: 1.7,
                fontWeight: FontWeight.w800,
                color: AppColors.goldDark,
              ),
            ),
          ),
        ],
        const SizedBox(height: 20),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: FilledButton(
            onPressed: _busy ? null : () => unawaited(_request()),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.mosque,
              foregroundColor: AppColors.paper,
              textStyle: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: Text(step.button),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: OutlinedButton(
                  onPressed: _busy ? null : () => unawaited(_skipStep()),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.mosqueDark,
                    side: BorderSide(color: AppColors.goldDark),
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('تخطي هذا الإذن'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: TextButton(
                  onPressed: _busy ? null : () => unawaited(_finish()),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.mosqueDark,
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('تخطي الكل'),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
