import 'package:hamish_almushaf/core/focus/focus_models.dart';
import 'package:hamish_almushaf/core/focus/focus_platform.dart';

/// خطوة إذن واحدة في مسار أول ضغط على بدء التركيز.
///
/// الواجهة تعرض [permission] بشرحه، فإذا ضغط المستخدم فتحت
/// صفحته في الإعدادات، وعند عودته تعاد قراءة الحالة وتطلب
/// الخطوة التالية. لا تعرض خطوتان معاً أبداً، ولا يطلب إذن
/// قبل أول ضغط على البدء.
final class FocusPermissionStep {
  const FocusPermissionStep({
    required this.permission,
    required this.position,
    required this.totalMissing,
  });

  final FocusPermission permission;

  /// موضعها بين الناقص الآن، يبدأ من 1 لعرض «١ من ٣» ونحوه.
  final int position;
  final int totalMissing;

  bool get canSkip => !permission.isRequired;
}

/// منطق مسار الأذونات والتحقق قبل البدء، خالص قابل للاختبار
/// بلا جهاز. الأصلي يتحقق ثانية عند البدء فلا يعتمد على هذا.
abstract final class FocusFlow {
  /// الخطوة التالية واحداً واحداً، أو null إن اكتمل المطلوب
  /// ومنح الإلزامي وتخطي الاختياري أو منح.
  static FocusPermissionStep? nextStep(
    FocusPermissionStatus status, {
    Set<FocusPermission> skipped = const <FocusPermission>{},
  }) {
    final missing = status.missing(skipped: skipped);
    if (missing.isEmpty) {
      return null;
    }
    return FocusPermissionStep(
      permission: missing.first,
      position: 1,
      totalMissing: missing.length,
    );
  }

  /// هل يجوز عرض البدء الآن؟ الإلزامي ممنوح، والاختياري إما
  /// ممنوح أو تخطاه المستخدم صراحة في هذا المسار.
  static bool canStart(
    FocusPermissionStatus status, {
    Set<FocusPermission> skipped = const <FocusPermission>{},
  }) {
    return status.requiredGranted && status.missing(skipped: skipped).isEmpty;
  }

  /// تحقق محلي من طلب البدء قبل عبوره؛ يعيد رسالة عربية أو null.
  static String? validateRequest(FocusStartRequest request) {
    if (request.minutes < FocusStartRequest.minMinutes ||
        request.minutes > FocusStartRequest.maxMinutes) {
      return 'مدة التركيز بين ${FocusStartRequest.minMinutes} '
          'و${FocusStartRequest.maxMinutes} دقيقة';
    }
    if (!request.commitUntilEnd) {
      return 'بدء الحجب التزام حتى ينتهي وقته، ولا يوجد إيقاف مبكر';
    }
    if (FocusNeverBlock.filterBlockable(request.blockedPackages).isEmpty) {
      return 'اختر تطبيقاً واحداً على الأقل يجوز حظره؛ '
          'المكالمات والطوارئ والمنبهات والمواقيت لا تحظر أبداً';
    }
    return null;
  }

  /// عدّاد المتبقي mm:ss، أو hh:mm:ss فوق الساعة.
  static String remainingLabel(Duration remaining) {
    final totalSeconds = remaining.inSeconds < 0 ? 0 : remaining.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    String two(int value) => value.toString().padLeft(2, '0');
    if (hours > 0) {
      return '${two(hours)}:${two(minutes)}:${two(seconds)}';
    }
    return '${two(minutes)}:${two(seconds)}';
  }
}

/// واجهة استعمال للواجهة: تجمع المنصة والمسار في مكان واحد.
///
/// الاستعمال المقصود في الإعدادات (خارج حدود هذا الوكيل):
/// عند أول ضغط على «ابدأ التركيز» فقط تنادى [prepareStart]،
/// فإن أعادت خطوة عرض شرحها وزر إعداداتها وزر تخطٍّ إن جاز،
/// وعند عودة المستخدم من الإعدادات تنادى ثانية حتى تعيد null
/// فيبدأ [start]. لا مناداة عند فتح التطبيق أو الإعدادات.
final class FocusController {
  FocusController(this._platform);

  final FocusPlatform _platform;
  final Set<FocusPermission> _skipped = <FocusPermission>{};

  Set<FocusPermission> get skipped => Set<FocusPermission>.unmodifiable(
        _skipped,
      );

  /// الخطوة التالية في مسار أول ضغط، أو null إن جاز البدء.
  /// إن رفض إلزامي بقيت خطوته تعاد ولا يبدأ الحظر بدونه.
  Future<FocusPermissionStep?> prepareStart() async {
    final status = await _platform.permissionStatus();
    return FocusFlow.nextStep(status, skipped: _skipped);
  }

  /// يفتح صفحة إذن الخطوة الحالية في الإعدادات مباشرة.
  Future<bool> openStepSettings(FocusPermissionStep step) {
    return _platform.openPermissionSettings(step.permission);
  }

  /// تخطي إذن اختياري صراحة؛ الإلزامي لا يتخطى.
  void skipStep(FocusPermissionStep step) {
    if (step.canSkip) {
      _skipped.add(step.permission);
    }
  }

  /// نسيان التخطي ليعاد عرض الاختياري في مسار بدء جديد.
  void resetSkipped() => _skipped.clear();

  Future<List<FocusAppInfo>> launchableApps() => _platform.launchableApps();

  /// يبدأ الجلسة بعد اكتمال المسار؛ التحقق المحلي أولاً ثم
  /// الأصلي، ويرمي [FocusException] برمز ثابت عند الرفض.
  Future<FocusSessionStatus> start(FocusStartRequest request) async {
    final problem = FocusFlow.validateRequest(request);
    if (problem != null) {
      throw FocusException(
        request.minutes < FocusStartRequest.minMinutes ||
                request.minutes > FocusStartRequest.maxMinutes
            ? 'INVALID_DURATION'
            : !request.commitUntilEnd
                ? 'SESSION_LOCKED_UNTIL_END'
                : 'NO_BLOCKED_APPS',
        problem,
      );
    }
    // منع الاستبدال أو التقصير حكم الأصلي عند البدء نفسه،
    // فيرفض SESSION_ALREADY_ACTIVE ولو تجاوز عميل هذا المتحكم.
    final status = await _platform.permissionStatus();
    if (!FocusFlow.canStart(status, skipped: _skipped)) {
      throw const FocusException(
        'PERMISSION_MISSING',
        'أكمل أذونات التركيز واحداً واحداً قبل البدء',
      );
    }
    return _platform.startSession(request);
  }

  /// لا إيقاف مبكراً من الواجهة أو من مطور يستعمل هذا المتحكم:
  /// جلسة سارية ترفض هنا قبل أي منصة، ولا جلسة تعيد الخاملة.
  Future<FocusSessionStatus> stop() async {
    final current = await _platform.sessionStatus();
    if (current.active) {
      throw const FocusException(
        'SESSION_LOCKED_UNTIL_END',
        'الحجب مستمر حتى ينتهي وقته، والمكالمات والطوارئ '
            'والمنبهات ومواقيت الصلاة تعمل كالعادة',
      );
    }
    return current;
  }

  Future<FocusSessionStatus> status() => _platform.sessionStatus();
}
