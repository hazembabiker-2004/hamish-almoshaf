/// نماذج الإشعارات المحلية في «هامش المصحف»: قنوات مواقيت
/// وأذكار وورد ورمضان (إفطار وإمساك)، وإعدادات أوقات قابلة
/// للضبط، بلا Firebase وبلا Supabase. العقد الكامل في
/// README.md بجانب هذا الملف.
library;

import 'package:flutter/foundation.dart';

/// فئة الإشعار، وهي نفسها قناة Android التي يعرض عليها.
/// كل القنوات عالية الأهمية في Android، فيظهر كل إشعار
/// منبثقاً عند وصوله بالطريقة نفسها مهما كانت فئته، ويبقى
/// في درج الإشعارات حتى يغلقه المستخدم.
enum NotificationCategory {
  /// مواقيت الصلاة الخمس.
  prayer('hamish_prayer', 'مواقيت الصلاة'),

  /// أذكار الصباح والمساء وذكر اليوم. معرف v2 لأن قناة
  /// `hamish_adhkar` القديمة أنشئت بأهمية افتراضية لا تظهر
  /// منبثقة، وAndroid لا يرفع أهمية قناة موجودة؛ فالمعرف
  /// الجديد وحده يصلح الظهور على الأجهزة المثبتة أصلاً.
  adhkar('hamish_adhkar_v2', 'الأذكار'),

  /// الورد اليومي وآية اليوم؛ v2 لسبب الأذكار نفسه.
  wird('hamish_wird_v2', 'الورد اليومي'),

  /// رمضان: تنبيه قبل الإفطار وعنده، وقبل الإمساك وعنده،
  /// في أيام رمضان بالتقويم الحسابي أو تجربة وضع رمضان.
  ramadan('hamish_ramadan', 'رمضان: الإفطار والإمساك'),

  /// المناسبات والتحديثات بدفع Firebase؛ v2 لسبب الأذكار
  /// نفسه، ولا جدولة محلية لها في المخطط.
  occasions('hamish_occasions_v2', 'المناسبات والتحديثات'),

  /// جديد المحاضرات والبودكاست والقنوات: فحص خلفي دوري
  /// وإشعار محلي عند حلقة أو فيديو جديد فعلياً فقط.
  lectures('hamish_lectures', 'جديد المحاضرات والبودكاست'),

  /// تحديث التطبيق: فحص خلفي دوري لأحدث إصدار رسمي
  /// وإشعار غني عند إصدار أحدث فعلياً فقط بلا تكرار،
  /// ضغطه يفتح قسم التحديث داخل التطبيق مباشرة.
  appUpdate('hamish_app_update', 'تحديثات التطبيق');

  const NotificationCategory(this.channelId, this.nameAr);

  /// معرف قناة Android حرفياً كما في NotificationChannels.kt.
  final String channelId;

  /// اسم الفئة كما يعرض في الإعدادات.
  final String nameAr;

  /// معرفات القنوات القديمة منخفضة الظهور، تقرأ فقط لتحويل
  /// مجدول قديم أو دفع مرسل بها إلى قناة فئته الحالية.
  static const Map<String, NotificationCategory> _legacyChannels =
      <String, NotificationCategory>{
    'hamish_adhkar': NotificationCategory.adhkar,
    'hamish_wird': NotificationCategory.wird,
    'hamish_occasions': NotificationCategory.occasions,
  };

  /// الفئة من معرف قناتها الحالية أو القديمة، أو null إن
  /// لم تعرف.
  static NotificationCategory? fromChannelId(String channelId) {
    for (final NotificationCategory category in values) {
      if (category.channelId == channelId) {
        return category;
      }
    }
    return _legacyChannels[channelId];
  }
}

/// الصلوات الخمس التي ينبه عند دخول وقتها؛ الشروق ليس صلاة
/// فلا إشعار له، وأذكار الصباح لها وقتها المضبوط وحدها.
enum PrayerKind {
  fajr('الفجر'),
  dhuhr('الظهر'),
  asr('العصر'),
  maghrib('المغرب'),
  isha('العشاء');

  const PrayerKind(this.nameAr);

  /// اسم الصلاة كما يعرض في الإشعار.
  final String nameAr;
}

/// وقت من اليوم بساعة ودقيقة على ساعة الجهاز، لأذكار الصباح
/// والمساء والورد؛ قابل للضبط من الإعدادات.
@immutable
final class DayTime {
  const DayTime(this.hour, this.minute)
      : assert(hour >= 0 && hour <= 23, 'الساعة 0..23'),
        assert(minute >= 0 && minute <= 59, 'الدقيقة 0..59');

  factory DayTime.fromJson(Map<String, Object?> json) {
    final Object? hour = json['hour'];
    final Object? minute = json['minute'];
    if (hour is! int || minute is! int) {
      throw FormatException('وقت ناقص الحقول: $json');
    }
    return DayTime(hour, minute);
  }

  final int hour;
  final int minute;

  /// هذا الوقت في يوم [day] على ساعة الجهاز المحلية.
  DateTime onDay(DateTime day) =>
      DateTime(day.year, day.month, day.day, hour, minute);

  Map<String, Object?> toJson() =>
      <String, Object?>{'hour': hour, 'minute': minute};

  @override
  bool operator ==(Object other) =>
      other is DayTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

/// إعدادات الإشعارات كما يضبطها المستخدم؛ الفئات ذات الوقت
/// مغلقة افتراضياً، و«ذكر كل ٣ دقائق» وحده يعمل افتراضياً
/// بأمر صاحب التطبيق ويوقف من شاشة الأذكار أو الإعدادات،
/// وهدوؤه الليلي يعمل افتراضياً فلا يزعج ليلاً.
@immutable
final class NotificationSettings {
  const NotificationSettings({
    this.prayerEnabled = false,
    this.adhkarEnabled = false,
    this.wirdEnabled = false,
    this.ramadanEnabled = false,
    this.prayerReminderMinutesBefore = 0,
    this.iftarMinutesBefore = 15,
    this.imsakMinutesBefore = 0,
    this.morningAdhkarTime = const DayTime(6, 0),
    this.eveningAdhkarTime = const DayTime(17, 0),
    this.wirdTime = const DayTime(20, 0),
    this.dailyDhikrEnabled = false,
    this.dailyDhikrTime = const DayTime(10, 0),
    this.dailyAyahEnabled = false,
    this.dailyAyahTime = const DayTime(7, 0),
    this.frequentDhikrEnabled = true,
    this.frequentDhikrIntervalMinutes = 3,
    this.frequentDhikrQuietNightEnabled = true,
    this.frequentDhikrQuietStart = const DayTime(23, 0),
    this.frequentDhikrQuietEnd = const DayTime(5, 0),
    this.vibrationEnabled = true,
    this.adhanEnabled = false,
    this.adhanMuezzinId = '',
    this.adhanFilePath = '',
    this.adhanMuezzinNameAr = '',
  })  : assert(
          prayerReminderMinutesBefore >= 0 && prayerReminderMinutesBefore <= 60,
          'التذكير قبل الصلاة 0..60 دقيقة',
        ),
        assert(
          iftarMinutesBefore >= 0 && iftarMinutesBefore <= 60,
          'التذكير قبل الإفطار 0..60 دقيقة',
        ),
        assert(
          imsakMinutesBefore >= 0 && imsakMinutesBefore <= 60,
          'التذكير قبل الإمساك 0..60 دقيقة',
        );

  factory NotificationSettings.fromJson(Map<String, Object?> json) {
    DayTime time(String key, DayTime fallback) {
      final Object? raw = json[key];
      return raw is Map<String, Object?> ? DayTime.fromJson(raw) : fallback;
    }

    const NotificationSettings defaults = NotificationSettings();
    int minutes(String key, int fallback) {
      final Object? raw = json[key];
      return raw is int ? raw.clamp(0, 60) : fallback;
    }

    String text(String key) {
      final Object? raw = json[key];
      return raw is String ? raw : '';
    }

    return NotificationSettings(
      prayerEnabled: json['prayerEnabled'] == true,
      adhkarEnabled: json['adhkarEnabled'] == true,
      wirdEnabled: json['wirdEnabled'] == true,
      ramadanEnabled: json['ramadanEnabled'] == true,
      prayerReminderMinutesBefore: minutes('prayerReminderMinutesBefore', 0),
      iftarMinutesBefore:
          minutes('iftarMinutesBefore', defaults.iftarMinutesBefore),
      imsakMinutesBefore:
          minutes('imsakMinutesBefore', defaults.imsakMinutesBefore),
      morningAdhkarTime: time('morningAdhkarTime', defaults.morningAdhkarTime),
      eveningAdhkarTime: time('eveningAdhkarTime', defaults.eveningAdhkarTime),
      wirdTime: time('wirdTime', defaults.wirdTime),
      dailyDhikrEnabled: json['dailyDhikrEnabled'] == true,
      dailyDhikrTime: time('dailyDhikrTime', defaults.dailyDhikrTime),
      dailyAyahEnabled: json['dailyAyahEnabled'] == true,
      dailyAyahTime: time('dailyAyahTime', defaults.dailyAyahTime),
      // غياب الحقل في محفوظ قديم يعني الافتراضي الجديد:
      // ذكر كل ٣ دقائق يعمل وهدوؤه الليلي يعمل، حتى يوقفهما
      // المستخدم صراحة فيحفظ false.
      frequentDhikrEnabled: json['frequentDhikrEnabled'] != false,
      frequentDhikrIntervalMinutes: switch (
          json['frequentDhikrIntervalMinutes']) {
        final int value => value.clamp(1, 120),
        _ => defaults.frequentDhikrIntervalMinutes,
      },
      frequentDhikrQuietNightEnabled:
          json['frequentDhikrQuietNightEnabled'] != false,
      frequentDhikrQuietStart:
          time('frequentDhikrQuietStart', defaults.frequentDhikrQuietStart),
      frequentDhikrQuietEnd:
          time('frequentDhikrQuietEnd', defaults.frequentDhikrQuietEnd),
      vibrationEnabled: json['vibrationEnabled'] != false,
      adhanEnabled: json['adhanEnabled'] == true,
      adhanMuezzinId: text('adhanMuezzinId'),
      adhanFilePath: text('adhanFilePath'),
      adhanMuezzinNameAr: text('adhanMuezzinNameAr'),
    );
  }

  /// تنبيه عند دخول وقت كل صلاة.
  final bool prayerEnabled;

  /// تنبيه أذكار الصباح والمساء.
  final bool adhkarEnabled;

  /// تنبيه الورد اليومي.
  final bool wirdEnabled;

  /// تنبيهات رمضان: قبل الإفطار وعنده وقبل الإمساك وعنده.
  final bool ramadanEnabled;

  /// دقائق التذكير قبل وقت الصلاة؛ صفر يعني عند الوقت نفسه.
  final int prayerReminderMinutesBefore;

  /// دقائق التنبيه قبل مغرب الإفطار؛ صفر يعني عند المغرب فقط
  /// بلا تنبيه قبله، وتنبيه عند المغرب نفسه دائماً.
  final int iftarMinutesBefore;

  /// دقائق التنبيه قبل فجر الإمساك؛ صفر يعني عند الفجر فقط
  /// بلا تنبيه قبله، وتنبيه عند الفجر نفسه دائماً.
  final int imsakMinutesBefore;

  /// وقت أذكار الصباح على ساعة الجهاز.
  final DayTime morningAdhkarTime;

  /// وقت أذكار المساء على ساعة الجهاز.
  final DayTime eveningAdhkarTime;

  /// وقت الورد اليومي على ساعة الجهاز.
  final DayTime wirdTime;

  /// إشعار ذكر إضافي مستقل في وسط النهار، على قناة الأذكار
  /// نفسها؛ مغلق افتراضياً ككل الفئات حتى يفعّله المستخدم.
  final bool dailyDhikrEnabled;

  /// وقت الذكر الإضافي على ساعة الجهاز.
  final DayTime dailyDhikrTime;

  /// إشعار آية إضافي مستقل في الصباح، على قناة الورد نفسها؛
  /// مغلق افتراضياً حتى يفعّله المستخدم.
  final bool dailyAyahEnabled;

  /// وقت الآية الإضافية على ساعة الجهاز.
  final DayTime dailyAyahTime;

  /// إشعار ذكر بلا وقت ثابت يأتي كل ٣ دقائق بذكر جديد من
  /// الأذكار، على قناة الأذكار وبمعرف واحد يستبدل نفسه فلا
  /// تكدس في الدرج. يعمل افتراضياً ويوقف من شاشة الأذكار
  /// ومن إعدادات الإشعارات.
  final bool frequentDhikrEnabled;

  /// كل كم دقيقة يأتي الذكر المتكرر؛ يختارها المستخدم
  /// بسهولة من إعدادات الإشعارات (افتراضياً ٣).
  final int frequentDhikrIntervalMinutes;

  /// هدوء ليلي للذكر المتكرر: لا إشعار بين وقتيه على
  /// ساعة الجهاز، ويستأنف وحده بعدها. يعمل افتراضياً
  /// ووقتاه يعدّلان من الإعدادات.
  final bool frequentDhikrQuietNightEnabled;
  final DayTime frequentDhikrQuietStart;
  final DayTime frequentDhikrQuietEnd;

  /// اهتزاز الهاتف مع كل إشعار يعرضه التطبيق: مواقيت
  /// وأذكار وذكر كل ٣ دقائق وورد ورمضان ومناسبات وانتهاء
  /// تركيز. يعمل افتراضياً ويوقف من إعدادات الإشعارات.
  /// ينفذه التطبيق عند العرض لا قناة النظام، لأن أندرويد
  /// لا يغير اهتزاز قناة موجودة؛ بذلك يعمل الإيقاف على
  /// الأجهزة المثبتة أصلاً أيضاً.
  final bool vibrationEnabled;

  /// أذان صوتي عند دخول وقت كل صلاة بصوت مؤذن اختاره
  /// المستخدم ونزّل صوته إلى هاتفه؛ مغلق افتراضياً حتى
  /// يختار وينزّل، وبعد التنزيل يعمل بلا إنترنت نهائياً.
  /// الكتالوج وحقوق كل صوت في features/prayer/adhan_catalog.dart.
  final bool adhanEnabled;

  /// معرف المؤذن المختار في الكتالوج، فارغ قبل الاختيار.
  final String adhanMuezzinId;

  /// مسار ملف صوت المؤذن المنزّل على الهاتف؛ فارغ يعني لا
  /// ملف فلا أذان ولو كان المفتاح مفعّلاً، بصدق.
  final String adhanFilePath;

  /// اسم المؤذن كما يعرض في إشعار الأذان.
  final String adhanMuezzinNameAr;

  /// هل الأذان جاهز فعلاً: مفعّل وملفه على الهاتف؟
  bool get adhanActive => adhanEnabled && adhanFilePath.isNotEmpty;

  /// هل أي فئة مفعلة؟
  bool get anyEnabled =>
      prayerEnabled ||
      adhkarEnabled ||
      wirdEnabled ||
      ramadanEnabled ||
      dailyDhikrEnabled ||
      dailyAyahEnabled ||
      frequentDhikrEnabled ||
      adhanActive;

  /// هل على قناة الفئة أي تنبيه مفعل؟ ذكر اليوم على قناة
  /// الأذكار وآية اليوم على قناة الورد، فتفعيل أي منهما وحده
  /// يبقي قناته حية ولا تلغى جدولة تنبيهه اليومي.
  bool isEnabled(NotificationCategory category) => switch (category) {
        NotificationCategory.prayer => prayerEnabled || adhanActive,
        NotificationCategory.adhkar =>
          adhkarEnabled || dailyDhikrEnabled || frequentDhikrEnabled,
        NotificationCategory.wird => wirdEnabled || dailyAyahEnabled,
        NotificationCategory.ramadan => ramadanEnabled,
        // المناسبات دفع Firebase لا جدولة محلية، وإغلاقها من
        // خدمة الدفع وحدها؛ اعتبارها حية هنا يمنع إعادة
        // الجدولة المحلية من إلغاء إشعار مناسبة مؤجل بزر
        // «ذكر لاحقاً» ما زال ينتظر وقته.
        NotificationCategory.occasions => true,
        // جديد المحاضرات فحص خلفي لا جدولة محلية؛ حي
        // دائماً هنا حتى لا تلغيه إعادة الجدولة، وإيقافه
        // من قناته في إعدادات النظام.
        NotificationCategory.lectures => true,
        // تحديث التطبيق فحص خلفي كالمحاضرات؛ حي دائماً
        // هنا حتى لا تلغي إعادة الجدولة مؤجله بـ«ذكر
        // لاحقاً»، وإيقافه من قناته في إعدادات النظام.
        NotificationCategory.appUpdate => true,
      };

  NotificationSettings copyWith({
    bool? prayerEnabled,
    bool? adhkarEnabled,
    bool? wirdEnabled,
    bool? ramadanEnabled,
    int? prayerReminderMinutesBefore,
    int? iftarMinutesBefore,
    int? imsakMinutesBefore,
    DayTime? morningAdhkarTime,
    DayTime? eveningAdhkarTime,
    DayTime? wirdTime,
    bool? dailyDhikrEnabled,
    DayTime? dailyDhikrTime,
    bool? dailyAyahEnabled,
    DayTime? dailyAyahTime,
    bool? frequentDhikrEnabled,
    int? frequentDhikrIntervalMinutes,
    bool? frequentDhikrQuietNightEnabled,
    DayTime? frequentDhikrQuietStart,
    DayTime? frequentDhikrQuietEnd,
    bool? vibrationEnabled,
    bool? adhanEnabled,
    String? adhanMuezzinId,
    String? adhanFilePath,
    String? adhanMuezzinNameAr,
  }) {
    return NotificationSettings(
      prayerEnabled: prayerEnabled ?? this.prayerEnabled,
      adhkarEnabled: adhkarEnabled ?? this.adhkarEnabled,
      wirdEnabled: wirdEnabled ?? this.wirdEnabled,
      ramadanEnabled: ramadanEnabled ?? this.ramadanEnabled,
      prayerReminderMinutesBefore:
          prayerReminderMinutesBefore ?? this.prayerReminderMinutesBefore,
      iftarMinutesBefore: iftarMinutesBefore ?? this.iftarMinutesBefore,
      imsakMinutesBefore: imsakMinutesBefore ?? this.imsakMinutesBefore,
      morningAdhkarTime: morningAdhkarTime ?? this.morningAdhkarTime,
      eveningAdhkarTime: eveningAdhkarTime ?? this.eveningAdhkarTime,
      wirdTime: wirdTime ?? this.wirdTime,
      dailyDhikrEnabled: dailyDhikrEnabled ?? this.dailyDhikrEnabled,
      dailyDhikrTime: dailyDhikrTime ?? this.dailyDhikrTime,
      dailyAyahEnabled: dailyAyahEnabled ?? this.dailyAyahEnabled,
      dailyAyahTime: dailyAyahTime ?? this.dailyAyahTime,
      frequentDhikrEnabled: frequentDhikrEnabled ?? this.frequentDhikrEnabled,
      frequentDhikrIntervalMinutes:
          frequentDhikrIntervalMinutes ?? this.frequentDhikrIntervalMinutes,
      frequentDhikrQuietNightEnabled:
          frequentDhikrQuietNightEnabled ?? this.frequentDhikrQuietNightEnabled,
      frequentDhikrQuietStart:
          frequentDhikrQuietStart ?? this.frequentDhikrQuietStart,
      frequentDhikrQuietEnd:
          frequentDhikrQuietEnd ?? this.frequentDhikrQuietEnd,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      adhanEnabled: adhanEnabled ?? this.adhanEnabled,
      adhanMuezzinId: adhanMuezzinId ?? this.adhanMuezzinId,
      adhanFilePath: adhanFilePath ?? this.adhanFilePath,
      adhanMuezzinNameAr: adhanMuezzinNameAr ?? this.adhanMuezzinNameAr,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'prayerEnabled': prayerEnabled,
        'adhkarEnabled': adhkarEnabled,
        'wirdEnabled': wirdEnabled,
        'ramadanEnabled': ramadanEnabled,
        'prayerReminderMinutesBefore': prayerReminderMinutesBefore,
        'iftarMinutesBefore': iftarMinutesBefore,
        'imsakMinutesBefore': imsakMinutesBefore,
        'morningAdhkarTime': morningAdhkarTime.toJson(),
        'eveningAdhkarTime': eveningAdhkarTime.toJson(),
        'wirdTime': wirdTime.toJson(),
        'dailyDhikrEnabled': dailyDhikrEnabled,
        'dailyDhikrTime': dailyDhikrTime.toJson(),
        'dailyAyahEnabled': dailyAyahEnabled,
        'dailyAyahTime': dailyAyahTime.toJson(),
        'frequentDhikrEnabled': frequentDhikrEnabled,
        'frequentDhikrIntervalMinutes': frequentDhikrIntervalMinutes,
        'frequentDhikrQuietNightEnabled': frequentDhikrQuietNightEnabled,
        'frequentDhikrQuietStart': frequentDhikrQuietStart.toJson(),
        'frequentDhikrQuietEnd': frequentDhikrQuietEnd.toJson(),
        'vibrationEnabled': vibrationEnabled,
        'adhanEnabled': adhanEnabled,
        'adhanMuezzinId': adhanMuezzinId,
        'adhanFilePath': adhanFilePath,
        'adhanMuezzinNameAr': adhanMuezzinNameAr,
      };

  @override
  bool operator ==(Object other) =>
      other is NotificationSettings &&
      other.prayerEnabled == prayerEnabled &&
      other.adhkarEnabled == adhkarEnabled &&
      other.wirdEnabled == wirdEnabled &&
      other.ramadanEnabled == ramadanEnabled &&
      other.prayerReminderMinutesBefore == prayerReminderMinutesBefore &&
      other.iftarMinutesBefore == iftarMinutesBefore &&
      other.imsakMinutesBefore == imsakMinutesBefore &&
      other.morningAdhkarTime == morningAdhkarTime &&
      other.eveningAdhkarTime == eveningAdhkarTime &&
      other.wirdTime == wirdTime &&
      other.dailyDhikrEnabled == dailyDhikrEnabled &&
      other.dailyDhikrTime == dailyDhikrTime &&
      other.dailyAyahEnabled == dailyAyahEnabled &&
      other.dailyAyahTime == dailyAyahTime &&
      other.frequentDhikrEnabled == frequentDhikrEnabled &&
      other.frequentDhikrIntervalMinutes == frequentDhikrIntervalMinutes &&
      other.frequentDhikrQuietNightEnabled == frequentDhikrQuietNightEnabled &&
      other.frequentDhikrQuietStart == frequentDhikrQuietStart &&
      other.frequentDhikrQuietEnd == frequentDhikrQuietEnd &&
      other.vibrationEnabled == vibrationEnabled &&
      other.adhanEnabled == adhanEnabled &&
      other.adhanMuezzinId == adhanMuezzinId &&
      other.adhanFilePath == adhanFilePath &&
      other.adhanMuezzinNameAr == adhanMuezzinNameAr;

  @override
  int get hashCode => Object.hashAll(<Object?>[
        prayerEnabled,
        adhkarEnabled,
        wirdEnabled,
        ramadanEnabled,
        prayerReminderMinutesBefore,
        iftarMinutesBefore,
        imsakMinutesBefore,
        morningAdhkarTime,
        eveningAdhkarTime,
        wirdTime,
        dailyDhikrEnabled,
        dailyDhikrTime,
        dailyAyahEnabled,
        dailyAyahTime,
        frequentDhikrEnabled,
        frequentDhikrIntervalMinutes,
        frequentDhikrQuietNightEnabled,
        frequentDhikrQuietStart,
        frequentDhikrQuietEnd,
        vibrationEnabled,
        adhanEnabled,
        adhanMuezzinId,
        adhanFilePath,
        adhanMuezzinNameAr,
      ]);
}

/// إشعار واحد جاهز للجدولة: معرف ثابت وفئة ونص ووقت إطلاق.
/// يحسب في Dart كاملاً ويمرر إلى Android كما هو.
@immutable
final class ScheduledNotificationItem {
  const ScheduledNotificationItem({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    required this.triggerAt,
    this.subText = '',
    this.section = '',
    this.listenSection = '',
    this.snoozeMinutes = 0,
    this.snoozed = false,
    this.repeatEveryMinutes = 0,
    this.quietNight = false,
    this.quietStartMinutes = 23 * 60,
    this.quietEndMinutes = 5 * 60,
    this.dhikrPool = const <({String text, String source, int repeat})>[],
    this.poolIndex = 0,
    this.adhanFilePath = '',
    this.adhanMuezzinNameAr = '',
  });

  /// معرف ثابت؛ إعادة جدولة المعرف نفسه تستبدل القديم.
  /// النطاقات موثقة في README.md.
  final int id;

  final NotificationCategory category;
  final String title;

  /// النص الكامل: ذكر كامل أو آية كاملة أو تنبيه مواقيت
  /// بوقته ومدينته، يعرض مفتوحاً كله في الإشعار الغني.
  final String body;

  /// لحظة الإطلاق؛ تمرر إلى Android بمللي ثانية من epoch.
  final DateTime triggerAt;

  /// سطر البيانات تحت العنوان: مصدر الذكر وعدد تكراره
  /// والوقت والمدينة حيث يناسب. فارغ يعني بلا سطر.
  final String subText;

  /// باب التطبيق الذي يفتحه ضغط الإشعار أو زر «فتح»، بقيم
  /// hamish_section نفسها في الودجتات. فارغ يعني فتح التطبيق.
  final String section;

  /// باب زر «استماع» إن وجد (القراء للورد، الأذكار للذكر).
  /// فارغ يعني بلا زر استماع.
  final String listenSection;

  /// دقائق زر «ذكر لاحقاً»؛ صفر يعني بلا زر تأجيل.
  final int snoozeMinutes;

  /// هل هذا المجدول نتيجة ضغط المستخدم «ذكر لاحقاً» على
  /// إشعار ظهر فعلاً؟ المؤجل يبقى كما هو عند تجديد أفق
  /// الجدولة، فلا يلغى ولا يستبدل بموعد الخطة التالي قبل
  /// أن يظهر في وقته المؤجل.
  final bool snoozed;

  /// تكرار ذاتي كل كم دقيقة؛ صفر يعني إشعار مرة واحدة.
  /// ذكر كل ٣ دقائق وحده يستعمله: منبه واحد في كل مرة،
  /// ومستقبِل Android يعرضه ثم يسلّح التالي بذكر جديد من
  /// [dhikrPool]، فلا آلاف المنبهات ولا أفق ينفد.
  final int repeatEveryMinutes;

  /// مع التكرار: لا عرض من ٢٣:٠٠ إلى ٠٥:٠٠ على ساعة
  /// الجهاز، والمنبه التالي يؤجل إلى نهاية الهدوء.
  final bool quietNight;

  /// بداية الهدوء ونهايته بدقائق من منتصف الليل على
  /// ساعة الجهاز، كما اختارهما المستخدم في الإعدادات.
  final int quietStartMinutes;
  final int quietEndMinutes;

  /// مجموعة الأذكار التي يدور عليها التكرار، نصاً ومصدراً
  /// وعدد تكرار، تحفظ مع المجدول عند Android فيستمر الدوران
  /// والتطبيق مغلق وبعد إعادة الإقلاع.
  final List<({String text, String source, int repeat})> dhikrPool;

  /// موضع الذكر الحالي داخل [dhikrPool].
  final int poolIndex;

  /// ملف صوت الأذان المنزّل على الهاتف؛ غير فارغ يعني أن
  /// مستقبِل المنبه يشغّل الأذان كاملاً عند إطلاق هذا
  /// الإشعار، ولو كان التطبيق مغلقاً وبلا إنترنت.
  final String adhanFilePath;

  /// اسم المؤذن كما يعرض أثناء الأذان.
  final String adhanMuezzinNameAr;

  /// اسم التطبيق كما يظهر في رأس إشعار الهاتف وسطر بياناته.
  static const String appNameAr = 'هامش المصحف';

  /// علامة اتجاه من اليمين لليسار (RLM) تسبق كل نص يعبر إلى
  /// Android، فتبقى بداية السطر عربية الاتجاه ولو خالط النص
  /// أرقام أو لاتيني، مهما كانت لغة واجهة الهاتف.
  static String rtlFirst(String text) =>
      text.isEmpty || text.startsWith('\u200F') ? text : '\u200F$text';

  /// صورة العقد كما تعبر MethodChannel: RTL أولاً في العنوان
  /// والنص وسطر البيانات، واسم التطبيق أول سطر البيانات دائماً
  /// (فوق ما يعرضه النظام من اسم التطبيق وأيقونته الكاملة)،
  /// وعلم `rtl` صريح لمنصة العرض.
  Map<String, Object?> toChannelMap() => <String, Object?>{
        'id': id,
        'channel': category.channelId,
        'appName': appNameAr,
        'rtl': true,
        'title': rtlFirst(title),
        'body': rtlFirst(body),
        'triggerAtMillis': triggerAt.millisecondsSinceEpoch,
        'subText': rtlFirst(
          subText.isEmpty || subText.startsWith(appNameAr)
              ? (subText.isEmpty ? appNameAr : subText)
              : '$appNameAr · $subText',
        ),
        'section': section,
        'listenSection': listenSection,
        'snoozeMinutes': snoozeMinutes,
        'snoozed': snoozed,
        'repeatEveryMinutes': repeatEveryMinutes,
        'quietNight': quietNight,
        'quietStartMinutes': quietStartMinutes,
        'quietEndMinutes': quietEndMinutes,
        'poolIndex': poolIndex,
        'adhanFilePath': adhanFilePath,
        'adhanMuezzinNameAr': rtlFirst(adhanMuezzinNameAr),
        'dhikrPool': <Map<String, Object?>>[
          for (final ({String text, String source, int repeat}) dhikr
              in dhikrPool)
            <String, Object?>{
              'text': rtlFirst(dhikr.text),
              'source': rtlFirst(dhikr.source),
              'repeat': dhikr.repeat,
            },
        ],
      };

  @override
  bool operator ==(Object other) =>
      other is ScheduledNotificationItem &&
      other.id == id &&
      other.category == category &&
      other.title == title &&
      other.body == body &&
      other.triggerAt == triggerAt &&
      other.subText == subText &&
      other.section == section &&
      other.listenSection == listenSection &&
      other.snoozeMinutes == snoozeMinutes &&
      other.snoozed == snoozed &&
      other.repeatEveryMinutes == repeatEveryMinutes &&
      other.quietNight == quietNight &&
      other.quietStartMinutes == quietStartMinutes &&
      other.quietEndMinutes == quietEndMinutes &&
      other.poolIndex == poolIndex &&
      other.adhanFilePath == adhanFilePath &&
      other.adhanMuezzinNameAr == adhanMuezzinNameAr &&
      listEquals(other.dhikrPool, dhikrPool);

  @override
  int get hashCode => Object.hash(
        id,
        category,
        title,
        body,
        triggerAt,
        subText,
        section,
        listenSection,
        snoozeMinutes,
        snoozed,
        repeatEveryMinutes,
        quietNight,
        quietStartMinutes,
        quietEndMinutes,
        poolIndex,
        adhanFilePath,
        adhanMuezzinNameAr,
        Object.hashAll(dhikrPool),
      );
}

/// حالة إذني النظام كما هي فعلاً، لعرضها بصدق في الإعدادات.
@immutable
final class NotificationPermissionStatus {
  const NotificationPermissionStatus({
    required this.notificationsGranted,
    required this.exactAlarmsAllowed,
    required this.sdkInt,
  });

  /// إذن عرض الإشعارات؛ قبل Android 13 ممنوح دائماً.
  final bool notificationsGranted;

  /// إذن المنبهات الدقيقة؛ قبل Android 12 مسموح دائماً.
  /// غيابه لا يلغي الإشعارات لكنها قد تتأخر عن وقتها.
  final bool exactAlarmsAllowed;

  /// مستوى Android على الجهاز.
  final int sdkInt;
}

/// حصيلة جدولة دفعة واحدة كما أبلغها Android بصدق.
@immutable
final class ScheduleResult {
  const ScheduleResult({
    required this.scheduled,
    required this.exact,
    required this.inexact,
    required this.skippedPast,
  });

  /// كم إشعاراً جدول فعلاً.
  final int scheduled;

  /// كم منها بمنبه دقيق يصل في وقته.
  final int exact;

  /// كم منها بمنبه غير دقيق قد يؤخره النظام.
  final int inexact;

  /// كم رفض لأن وقته فات؛ لا يعرض متأخراً.
  final int skippedPast;
}
