/// نماذج وضع التركيز الصارم وعقد أذوناته مع الأصلي.
///
/// لا إذن يطلب عند فتح التطبيق ولا عند فتح الإعدادات: عند أول
/// ضغط على بدء التركيز فقط، واحداً واحداً، بشرح قبل كل واحد
/// وطريق مباشر إلى صفحته في الإعدادات. الإلزامي للحظر اثنان،
/// والباقي يقوّي البقاء والتنبيه ويجوز تخطيه. لا وعد بقفل
/// مطلق في أي نص هنا: الجهاز وإعداداته بيد المستخدم دائماً.
library;

/// أذونات التركيز بترتيب طلبها واحداً واحداً.
enum FocusPermission {
  /// معرفة التطبيق الأمامي من أحداث الاستعمال. إلزامي.
  usageAccess,

  /// إظهار شاشة التركيز الكاملة فوق التطبيق المحظور. إلزامي.
  overlay,

  /// عدم الإزعاج أثناء الجلسة بسياسة تسمح بالمكالمات والمنبهات.
  doNotDisturb,

  /// إشعار الخدمة الدائم وإشعار انتهاء الوقت ورفع الحظر.
  notifications,

  /// منبه دقيق يرفع الحظر فور انتهاء الوقت ولو أغلق التطبيق.
  exactAlarms,

  /// استئناف جلسة سارية بعد إعادة تشغيل الجهاز.
  boot,
}

/// مدد الحجب الجاهزة: الموجودة سابقاً (١٥ و٣٠ و٤٥ وساعة)
/// مع ٥ دقائق وساعتين ومدد أطول حتى ٨ ساعات. أي مدة صحيحة
/// بين الحدين تقبل أيضاً، فالقائمة اختصار لا قيد إضافي.
abstract final class FocusDurations {
  static const List<int> presetMinutes = <int>[
    5,
    15,
    30,
    45,
    60,
    90,
    120,
    180,
    240,
    360,
    480,
  ];

  /// اسم المدة بالعربية كما يعرض على زر اختيارها.
  static String labelAr(int minutes) => switch (minutes) {
        5 => '٥ دقائق',
        15 => '١٥ دقيقة',
        30 => '٣٠ دقيقة',
        45 => '٤٥ دقيقة',
        60 => 'ساعة',
        90 => 'ساعة ونصف',
        120 => 'ساعتان',
        180 => '٣ ساعات',
        240 => '٤ ساعات',
        360 => '٦ ساعات',
        480 => '٨ ساعات',
        _ when minutes % 60 == 0 => '${minutes ~/ 60} ساعات',
        _ => '$minutes دقيقة',
      };
}

/// شرح كل إذن كما يعرض قبل طلبه، ومعرّفه في عقد القناة.
extension FocusPermissionInfo on FocusPermission {
  /// المعرّف الثابت في MethodChannel، يطابق FocusPermissions.kt.
  String get id => switch (this) {
        FocusPermission.usageAccess => 'usageAccess',
        FocusPermission.overlay => 'overlay',
        FocusPermission.doNotDisturb => 'doNotDisturb',
        FocusPermission.notifications => 'notifications',
        FocusPermission.exactAlarms => 'exactAlarms',
        FocusPermission.boot => 'boot',
      };

  /// بلا الإلزامي لا حظر حقيقياً، فلا تبدأ الجلسة بدونه.
  bool get isRequired =>
      this == FocusPermission.usageAccess || this == FocusPermission.overlay;

  String get titleAr => switch (this) {
        FocusPermission.usageAccess => 'معرفة التطبيق المفتوح',
        FocusPermission.overlay => 'الظهور فوق التطبيقات',
        FocusPermission.doNotDisturb => 'عدم الإزعاج',
        FocusPermission.notifications => 'الإشعارات',
        FocusPermission.exactAlarms => 'المنبهات الدقيقة',
        FocusPermission.boot => 'الاستئناف بعد إعادة التشغيل',
      };

  /// لماذا يحتاجه التركيز، وما الذي يحدث إن رفض، بصدق.
  String get explanationAr => switch (this) {
        FocusPermission.usageAccess =>
          'يعرف التطبيق المفتوح الآن ليحجبه وقت التركيز. بدونه لا حظر.',
        FocusPermission.overlay =>
          'يظهر شاشة التركيز فوق التطبيق المحجوب. بدونه لا حظر.',
        FocusPermission.doNotDisturb =>
          'يهدئ الإشعارات وقت التركيز، والمكالمات تصلك دائماً.',
        FocusPermission.notifications =>
          'ينبهك عند انتهاء وقت التركيز ورفع الحجب.',
        FocusPermission.exactAlarms => 'ينهي التركيز في وقته تماماً.',
        FocusPermission.boot => 'يكمل جلستك بعد إعادة تشغيل الهاتف.',
      };

  /// زر الانتقال المباشر إلى صفحة الإذن في الإعدادات.
  String get settingsButtonAr => switch (this) {
        FocusPermission.notifications => 'السماح بالإشعارات',
        _ => 'فتح صفحة الإذن في الإعدادات',
      };

  static FocusPermission? fromId(String id) {
    for (final permission in FocusPermission.values) {
      if (permission.id == id) {
        return permission;
      }
    }
    return null;
  }
}

/// حالة الأذونات كما أعادها الأصلي الآن.
final class FocusPermissionStatus {
  const FocusPermissionStatus(this.granted);

  factory FocusPermissionStatus.fromMap(Map<Object?, Object?> map) {
    return FocusPermissionStatus(<FocusPermission, bool>{
      for (final permission in FocusPermission.values)
        permission: map[permission.id] == true,
    });
  }

  final Map<FocusPermission, bool> granted;

  bool isGranted(FocusPermission permission) => granted[permission] ?? false;

  /// الأذونات الناقصة بترتيب الطلب، عدا ما تخطاه المستخدم.
  List<FocusPermission> missing({
    Set<FocusPermission> skipped = const <FocusPermission>{},
  }) {
    return <FocusPermission>[
      for (final permission in FocusPermission.values)
        if (!isGranted(permission) && !skipped.contains(permission)) permission,
    ];
  }

  bool get requiredGranted =>
      FocusPermission.values.where((p) => p.isRequired).every(isGranted);
}

/// تطبيق قابل للفتح يعرض للاختيار، موسوم إن كان لا يحظر أبداً.
final class FocusAppInfo {
  const FocusAppInfo({
    required this.packageName,
    required this.label,
    required this.category,
    required this.isSystem,
    required this.neverBlocked,
    required this.neverBlockReason,
  });

  factory FocusAppInfo.fromMap(Map<Object?, Object?> map) {
    return FocusAppInfo(
      packageName: map['packageName'] as String? ?? '',
      label: map['label'] as String? ?? '',
      category: map['category'] as String? ?? 'undefined',
      isSystem: map['isSystem'] == true,
      neverBlocked: map['neverBlocked'] == true,
      neverBlockReason: map['neverBlockReason'] as String?,
    );
  }

  final String packageName;
  final String label;

  /// فئة معلنة من مطور التطبيق: social/game/video/news وغيرها.
  final String category;
  final bool isSystem;

  /// مكالمات أو طوارئ أو منبه أو مواقيت أو نظام: لا يحظر أبداً.
  final bool neverBlocked;

  /// ownApp/calls/emergency/alarm/prayerTimes/system أو null.
  final String? neverBlockReason;

  /// شرح عربي لسبب عدم الحظر يعرض بجانب التطبيق المعطّل.
  String? get neverBlockReasonAr => switch (neverBlockReason) {
        'ownApp' => 'تطبيق هامش المصحف نفسه',
        'calls' => 'المكالمات لا تحظر أبداً',
        'emergency' => 'الطوارئ لا تحظر أبداً',
        'alarm' => 'المنبهات لا تحظر أبداً',
        'prayerTimes' => 'مواقيت الصلاة لا تحظر أبداً',
        'system' => 'من نظام الهاتف',
        _ => null,
      };
}

/// حالة جلسة التركيز كما أعادها الأصلي.
final class FocusSessionStatus {
  const FocusSessionStatus({
    required this.active,
    required this.startedAtMillis,
    required this.endsAtMillis,
    required this.remainingMillis,
    required this.blockedPackages,
    required this.doNotDisturbApplied,
    this.durationMinutes = 0,
    this.canStopEarly = false,
  });

  factory FocusSessionStatus.fromMap(Map<Object?, Object?> map) {
    final blocked = map['blockedPackages'];
    return FocusSessionStatus(
      active: map['active'] == true,
      startedAtMillis: (map['startedAtMillis'] as num?)?.toInt() ?? 0,
      endsAtMillis: (map['endsAtMillis'] as num?)?.toInt() ?? 0,
      remainingMillis: (map['remainingMillis'] as num?)?.toInt() ?? 0,
      blockedPackages: blocked is List
          ? <String>[for (final item in blocked) item.toString()]
          : const <String>[],
      doNotDisturbApplied: map['doNotDisturbApplied'] == true,
      durationMinutes: (map['durationMinutes'] as num?)?.toInt() ?? 0,
      // لا يصدق أي مصدر يدعي إمكان الإنهاء المبكر أثناء جلسة
      // سارية: الالتزام ينتهي بوقته وحده داخل التطبيق.
      canStopEarly: false,
    );
  }

  static const FocusSessionStatus inactive = FocusSessionStatus(
    active: false,
    startedAtMillis: 0,
    endsAtMillis: 0,
    remainingMillis: 0,
    blockedPackages: <String>[],
    doNotDisturbApplied: false,
  );

  final bool active;
  final int startedAtMillis;
  final int endsAtMillis;
  final int remainingMillis;
  final List<String> blockedPackages;
  final bool doNotDisturbApplied;

  /// مدة الالتزام الأصلية بالدقائق، وصفر إن لم تعرف.
  final int durationMinutes;

  /// دائماً false أثناء جلسة سارية: لا زر ولا واجهة برمجية
  /// داخل التطبيق تنهي الحجب قبل وقته، ولا يستبدل بجلسة أقصر.
  final bool canStopEarly;

  bool get lockedUntilEnd => active && !canStopEarly;

  DateTime? get endsAt => endsAtMillis == 0
      ? null
      : DateTime.fromMillisecondsSinceEpoch(endsAtMillis);
}

/// طلب بدء جلسة والتزام لا يوقف مبكراً من داخل التطبيق ولا
/// من واجهته البرمجية حتى ينتهي وقته. هذا لا يعد بقفل يتجاوز
/// إعدادات نظام الهاتف نفسها؛ المكالمات والطوارئ والمنبهات
/// ومواقيت الصلاة خارج الحجب دائماً.
final class FocusStartRequest {
  const FocusStartRequest({
    required this.minutes,
    required this.blockedPackages,
    this.enableDoNotDisturb = true,
    this.commitUntilEnd = true,
  });

  static const int minMinutes = 5;
  static const int maxMinutes = 480;

  final int minutes;
  final List<String> blockedPackages;
  final bool enableDoNotDisturb;

  /// ثابت عملياً: البدء التزام حتى النهاية. يرسل للأصلي صراحة
  /// حتى يرفض أي عميل قديم يطلب جلسة قابلة للإيقاف المبكر.
  final bool commitUntilEnd;
}

/// حزم معروفة لا تحظر أبداً، مرآة أولى لحارس الأصلي الذي يبقى
/// الحكم الأخير لأنه يعرف أدوار النظام الحالية على الجهاز.
abstract final class FocusNeverBlock {
  static const String ownPackage = 'app.hamishalmushaf.quran';

  static const Set<String> knownPackages = <String>{
    ownPackage,
    'com.android.emergency',
    'com.google.android.emergency',
    'com.android.phone',
    'com.android.server.telecom',
    'com.android.incallui',
    'com.google.android.incallui',
    'com.android.systemui',
    'com.android.settings',
    'com.android.deskclock',
    'com.google.android.deskclock',
  };

  static bool isKnownNeverBlocked(String packageName) =>
      knownPackages.contains(packageName.trim());

  /// يصفّي المختار من المعروف عدم حظره ومن التكرار والفراغ.
  static List<String> filterBlockable(Iterable<String> packages) {
    final seen = <String>{};
    return <String>[
      for (final package in packages)
        if (package.trim().isNotEmpty &&
            !isKnownNeverBlocked(package) &&
            seen.add(package.trim()))
          package.trim(),
    ];
  }
}
