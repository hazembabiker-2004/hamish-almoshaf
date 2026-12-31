/// صيغة ملف النسخة الاحتياطية في «هامش المصحف»: JSON مُصدَّر
/// بإصدار وبصمة SHA-256 على الحمولة، وتحقق صارم كامل قبل أي
/// كتابة، ورفض أي عبث أو نقص أو قيمة خارج النطاق.
///
/// البصمة بصمة سلامة تكشف التلف والتعديل العارض، وليست توقيعاً
/// يثبت المصدر؛ من يعيد حسابها يستطيع صنع ملف آخر، ولذلك التحقق
/// من كل قيمة ونطاقها قائم بذاته ولا يعتمد على البصمة وحدها.
/// بلا حساب وبلا خادم: الملف وحده هو النسخة، في ذاكرة الهاتف
/// العامة، وصاحبه ينقله أين شاء.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer_calculator.dart'
    show CalculationMethod;
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/notifications/notification_models.dart'
    show DayTime, NotificationSettings;

/// خطأ نسخة احتياطية برسالة عربية تصلح للعرض كما هي.
@immutable
final class BackupException implements Exception {
  const BackupException(this.message, {required this.code});

  /// رسالة عربية للمستخدم، بلا تفاصيل تقنية مخيفة.
  final String message;

  /// رمز ثابت للسجل والاختبار، مثل `checksum_mismatch`.
  final String code;

  @override
  String toString() => 'BackupException($code): $message';
}

/// إعدادات محفوظة تدخل النسخة: اختيار المواقيت وإعدادات
/// الإشعارات كما هي في التفضيلات المحلية. كل حقل اختياري؛
/// الغائب في الملف لا يمسح ما على الهاتف عند الاستيراد.
@immutable
final class BackupSettings {
  const BackupSettings({
    this.prayerCity,
    this.prayerMethod,
    this.prayerAsrFactor,
    this.notifications,
  });

  /// المدينة بصيغة `الاسم|الدولة` كما تحفظها شاشة المواقيت.
  final String? prayerCity;

  /// اسم طريقة الحساب كما في [CalculationMethod].
  final String? prayerMethod;

  /// عامل العصر: 1 للمثل و2 للمثلين.
  final int? prayerAsrFactor;

  /// إعدادات الإشعارات المحلية كاملة.
  final NotificationSettings? notifications;

  /// هل لا شيء محفوظ أصلاً في هذا القسم.
  bool get isEmpty =>
      prayerCity == null &&
      prayerMethod == null &&
      prayerAsrFactor == null &&
      notifications == null;

  @override
  bool operator ==(Object other) =>
      other is BackupSettings &&
      other.prayerCity == prayerCity &&
      other.prayerMethod == prayerMethod &&
      other.prayerAsrFactor == prayerAsrFactor &&
      other.notifications == notifications;

  @override
  int get hashCode =>
      Object.hash(prayerCity, prayerMethod, prayerAsrFactor, notifications);
}

/// محتوى نسخة احتياطية واحد بعد جمعه أو بعد التحقق منه كاملاً.
///
/// [readingProgress] فارغ يعني أن القسم غير مشمول في الملف،
/// لا أنه صفر؛ واجهة قاعدة المستخدم الحالية لا تعدّد أيام
/// التقدم كلها، فالتصدير اليوم لا يشمله (انظر README بجانب
/// هذا الملف لعقد الإضافة المطلوب)، والاستيراد يقبله إن وجد.
@immutable
final class BackupData {
  const BackupData({
    required this.bookmarks,
    required this.lastPosition,
    required this.wird,
    required this.settings,
    this.readingProgress,
  });

  /// العلامات بملاحظاتها وطوابعها.
  final List<Bookmark> bookmarks;

  /// آخر موضع قراءة، وفارغ إن لم يحفظ صاحب النسخة موضعاً.
  final LastPosition? lastPosition;

  /// الورد والختمة والحفظ والحضور كاملة.
  final WirdState wird;

  /// الإعدادات المحفوظة.
  final BackupSettings settings;

  /// تقدم القراءة اليومي إن شمله الملف، وإلا فارغ.
  final List<ReadingProgress>? readingProgress;

  /// ملخص أعداد للمعاينة قبل التأكيد.
  BackupSummary get summary => BackupSummary(
        bookmarkCount: bookmarks.length,
        bookmarkNotesCount:
            bookmarks.where((Bookmark b) => b.note != null).length,
        hasLastPosition: lastPosition != null,
        wirdGoalAyahs: wird.daily.goalAyahs,
        wirdGoalPages: wird.daily.goalPages,
        wirdUnit: wird.daily.unit,
        wirdPositionAyahId: wird.daily.positionAyahId,
        khatmaStarted: wird.khatma.started,
        khatmaPositionAyahId: wird.khatma.positionAyahId,
        completedKhatmas: wird.khatma.completedKhatmas,
        hifzCount: wird.hifz.length,
        presenceDaysRecorded: wird.days.length,
        readingProgressDays: readingProgress?.length,
        hasSettings: !settings.isEmpty,
      );
}

/// أعداد النسخة للمعاينة: ما سيستبدل به ما على الهاتف،
/// قبل أن يكتب حرف واحد.
@immutable
final class BackupSummary {
  const BackupSummary({
    required this.bookmarkCount,
    required this.bookmarkNotesCount,
    required this.hasLastPosition,
    required this.wirdGoalAyahs,
    required this.wirdGoalPages,
    required this.wirdUnit,
    required this.wirdPositionAyahId,
    required this.khatmaStarted,
    required this.khatmaPositionAyahId,
    required this.completedKhatmas,
    required this.hifzCount,
    required this.presenceDaysRecorded,
    required this.readingProgressDays,
    required this.hasSettings,
  });

  final int bookmarkCount;
  final int bookmarkNotesCount;
  final bool hasLastPosition;
  final int wirdGoalAyahs;
  final int wirdGoalPages;
  final WirdUnit wirdUnit;
  final int wirdPositionAyahId;
  final bool khatmaStarted;
  final int khatmaPositionAyahId;
  final int completedKhatmas;
  final int hifzCount;

  /// أيام نشاط مسجلة في سجل الورد والحضور.
  final int presenceDaysRecorded;

  /// أيام تقدم القراءة المشمولة، وفارغ إن لم يشملها الملف.
  final int? readingProgressDays;

  final bool hasSettings;
}

/// نتيجة قراءة ملف والتحقق منه كاملاً، جاهزة للمعاينة ثم
/// التأكيد؛ لا كتابة حدثت بعد.
@immutable
final class BackupPreview {
  const BackupPreview({
    required this.data,
    required this.exportedAt,
    required this.formatVersion,
    required this.checksumHex,
  });

  final BackupData data;

  /// وقت إنشاء النسخة كما في الملف.
  final DateTime exportedAt;

  /// إصدار صيغة الملف.
  final int formatVersion;

  /// بصمة الحمولة سداسية، للعرض عند الحاجة.
  final String checksumHex;

  BackupSummary get summary => data.summary;
}

/// ترميز ملف النسخة وفكّه والتحقق الصارم منه.
///
/// الصيغة الإصدار 1:
/// ```json
/// {
///   "format": "hamish-almushaf-backup",
///   "version": 1,
///   "exportedAt": "2026-12-28T16:25:32.000Z",
///   "checksum": "sha256:<بصمة الحمولة القانونية>",
///   "payload": { "bookmarks": [], "lastPosition": null,
///                "wird": {}, "settings": {} }
/// }
/// ```
/// البصمة على JSON القانوني للحمولة: مفاتيح مرتبة أبجدياً في
/// كل مستوى، بلا مسافات، UTF-8.
abstract final class BackupFormat {
  /// علامة الصيغة الثابتة في أول الملف.
  static const String formatMarker = 'hamish-almushaf-backup';

  /// إصدار الصيغة الحالي، والأحدث منه يرفض بصدق.
  static const int currentVersion = 1;

  /// سقف حجم الملف المقبول؛ نسخة حقيقية أصغر من ذلك بكثير.
  static const int maxFileBytes = 8 * 1024 * 1024;

  /// يرمّز [data] ملفاً كاملاً ببصمته، نصاً مقروءاً بمسافات
  /// بادئة ليطمئن صاحبه إن فتحه بنفسه.
  static Uint8List encode(BackupData data, {required DateTime exportedAt}) {
    final Map<String, Object?> payload = _payloadOf(data);
    final String checksum = _checksumOf(payload);
    final Map<String, Object?> envelope = <String, Object?>{
      'format': formatMarker,
      'version': currentVersion,
      'exportedAt': exportedAt.toUtc().toIso8601String(),
      'checksum': 'sha256:$checksum',
      'payload': payload,
    };
    const JsonEncoder encoder = JsonEncoder.withIndent('  ');
    return Uint8List.fromList(utf8.encode('${encoder.convert(envelope)}\n'));
  }

  /// بصمة حمولة [data] وحدها، لعرضها بعد التصدير.
  static String checksumHexOf(BackupData data) => _checksumOf(_payloadOf(data));

  /// يفك ملفاً ويتحقق منه كاملاً: الحجم، UTF-8، JSON، علامة
  /// الصيغة، الإصدار، البصمة، ثم كل قيمة ونطاق وتكرار.
  /// أي خلل يرمي [BackupException] ولا يعاد شيء ناقص.
  static BackupPreview decode(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const BackupException(
        'الملف فارغ، فلا نسخة فيه.',
        code: 'empty_file',
      );
    }
    if (bytes.length > maxFileBytes) {
      throw const BackupException(
        'الملف أكبر من أن يكون نسخة من هامش المصحف.',
        code: 'file_too_large',
      );
    }
    final String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      throw const BackupException(
        'الملف ليس نصاً سليماً، فلا يقرأ نسخة.',
        code: 'invalid_utf8',
      );
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const BackupException(
        'الملف مشوّه ولا يقرأ، لم يتغير شيء على هاتفك.',
        code: 'invalid_json',
      );
    }
    final Map<String, Object?> envelope = _asObject(decoded, 'الملف');
    _onlyKeys(
      envelope,
      const <String>{'format', 'version', 'exportedAt', 'checksum', 'payload'},
      'الملف',
    );
    if (envelope['format'] != formatMarker) {
      throw const BackupException(
        'هذا الملف ليس نسخة احتياطية من هامش المصحف.',
        code: 'wrong_format',
      );
    }
    final Object? version = envelope['version'];
    if (version is! int || version < 1) {
      throw const BackupException(
        'إصدار النسخة غير مفهوم، لم يتغير شيء على هاتفك.',
        code: 'invalid_version',
      );
    }
    if (version > currentVersion) {
      throw const BackupException(
        'هذه النسخة من إصدار أحدث من التطبيق، حدّث التطبيق أولاً.',
        code: 'version_too_new',
      );
    }
    final Object? exportedAtRaw = envelope['exportedAt'];
    final DateTime? exportedAt =
        exportedAtRaw is String ? DateTime.tryParse(exportedAtRaw) : null;
    if (exportedAt == null) {
      throw const BackupException(
        'وقت إنشاء النسخة غير سليم، لم يتغير شيء على هاتفك.',
        code: 'invalid_exported_at',
      );
    }
    final Object? checksumRaw = envelope['checksum'];
    if (checksumRaw is! String ||
        !RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(checksumRaw)) {
      throw const BackupException(
        'بصمة النسخة مفقودة أو مشوّهة، لم يتغير شيء على هاتفك.',
        code: 'invalid_checksum',
      );
    }
    final Map<String, Object?> payload =
        _asObject(envelope['payload'], 'محتوى النسخة');
    final String actual = _checksumOf(payload);
    if (actual != checksumRaw.substring('sha256:'.length)) {
      throw const BackupException(
        'بصمة النسخة لا تطابق محتواها، فقد عُبث بالملف أو تلف. '
        'لم يتغير شيء على هاتفك.',
        code: 'checksum_mismatch',
      );
    }
    return BackupPreview(
      data: _dataOf(payload),
      exportedAt: exportedAt.toUtc(),
      formatVersion: version,
      checksumHex: actual,
    );
  }

  static String _checksumOf(Map<String, Object?> payload) {
    return sha256.convert(utf8.encode(_canonicalJson(payload))).toString();
  }

  /// JSON قانوني: مفاتيح مرتبة في كل مستوى، بلا مسافات.
  /// الأعداد العشرية لا مكان لها في الصيغة وترفض هنا أيضاً،
  /// فلا يمر رقم بتمثيلين مختلفين على البصمة.
  static String _canonicalJson(Object? value) {
    return switch (value) {
      null => 'null',
      true => 'true',
      false => 'false',
      final int number => '$number',
      final String text => jsonEncode(text),
      final List<Object?> items => '[${items.map(_canonicalJson).join(',')}]',
      final Map<String, Object?> map => _canonicalObject(map),
      _ => throw const BackupException(
          'في النسخة قيمة لا تنتمي لصيغتها، لم يتغير شيء على هاتفك.',
          code: 'invalid_value_type',
        ),
    };
  }

  static String _canonicalObject(Map<String, Object?> map) {
    final List<String> keys = map.keys.toList()..sort();
    final String entries = keys
        .map((String key) => '${jsonEncode(key)}:${_canonicalJson(map[key])}')
        .join(',');
    return '{$entries}';
  }

  static Map<String, Object?> _payloadOf(BackupData data) {
    return <String, Object?>{
      'bookmarks': <Object?>[
        for (final Bookmark bookmark in data.bookmarks)
          <String, Object?>{
            'ayahId': bookmark.ayahId,
            'note': bookmark.note,
            'createdAtMs': bookmark.createdAt.toUtc().millisecondsSinceEpoch,
            'updatedAtMs': bookmark.updatedAt.toUtc().millisecondsSinceEpoch,
          },
      ],
      'lastPosition': data.lastPosition == null
          ? null
          : <String, Object?>{
              'ayahId': data.lastPosition!.ayahId,
              'page': data.lastPosition!.page,
              'updatedAtMs':
                  data.lastPosition!.updatedAt.toUtc().millisecondsSinceEpoch,
            },
      if (data.readingProgress != null)
        'readingProgress': <Object?>[
          for (final ReadingProgress progress in data.readingProgress!)
            <String, Object?>{
              'day': progress.day,
              'ayahId': progress.ayahId,
              'ayahsRead': progress.ayahsRead,
            },
        ],
      'wird': data.wird.toJson(),
      'settings': <String, Object?>{
        'prayerCity': data.settings.prayerCity,
        'prayerMethod': data.settings.prayerMethod,
        'prayerAsrFactor': data.settings.prayerAsrFactor,
        'notifications': data.settings.notifications?.toJson(),
      },
    };
  }

  static BackupData _dataOf(Map<String, Object?> payload) {
    _onlyKeys(
      payload,
      const <String>{
        'bookmarks',
        'lastPosition',
        'readingProgress',
        'wird',
        'settings',
      },
      'محتوى النسخة',
    );
    for (final String required in const <String>[
      'bookmarks',
      'lastPosition',
      'wird',
      'settings',
    ]) {
      if (!payload.containsKey(required)) {
        throw const BackupException(
          'في النسخة قسم أساسي مفقود، لم يتغير شيء على هاتفك.',
          code: 'missing_section',
        );
      }
    }
    return BackupData(
      bookmarks: _bookmarksOf(payload['bookmarks']),
      lastPosition: _lastPositionOf(payload['lastPosition']),
      readingProgress: payload.containsKey('readingProgress')
          ? _readingProgressOf(payload['readingProgress'])
          : null,
      wird: _wirdOf(_asObject(payload['wird'], 'الورد والختمة والحفظ')),
      settings: _settingsOf(_asObject(payload['settings'], 'الإعدادات')),
    );
  }

  static List<Bookmark> _bookmarksOf(Object? raw) {
    final List<Object?> items = _asList(raw, 'العلامات', maxItems: kTotalAyahs);
    final Set<int> seen = <int>{};
    final List<Bookmark> bookmarks = <Bookmark>[];
    for (final Object? item in items) {
      final Map<String, Object?> map = _asObject(item, 'علامة');
      _onlyKeys(
        map,
        const <String>{'ayahId', 'note', 'createdAtMs', 'updatedAtMs'},
        'علامة',
      );
      final int ayahId = _intIn(map['ayahId'], 1, kTotalAyahs, 'آية العلامة');
      if (!seen.add(ayahId)) {
        throw const BackupException(
          'في النسخة علامتان على الآية نفسها، لم يتغير شيء على هاتفك.',
          code: 'duplicate_bookmark',
        );
      }
      final Object? note = map['note'];
      if (note != null && (note is! String || note.length > 2000)) {
        throw const BackupException(
          'ملاحظة علامة في النسخة غير سليمة، لم يتغير شيء على هاتفك.',
          code: 'invalid_bookmark_note',
        );
      }
      final int createdAtMs = _timestampMs(map['createdAtMs']);
      final int updatedAtMs = _timestampMs(map['updatedAtMs']);
      if (updatedAtMs < createdAtMs) {
        throw const BackupException(
          'طوابع علامة في النسخة غير متسقة، لم يتغير شيء على هاتفك.',
          code: 'invalid_bookmark_timestamps',
        );
      }
      bookmarks.add(
        Bookmark(
          ayahId: ayahId,
          note: note as String?,
          createdAt:
              DateTime.fromMillisecondsSinceEpoch(createdAtMs, isUtc: true),
          updatedAt:
              DateTime.fromMillisecondsSinceEpoch(updatedAtMs, isUtc: true),
        ),
      );
    }
    return List<Bookmark>.unmodifiable(bookmarks);
  }

  static LastPosition? _lastPositionOf(Object? raw) {
    if (raw == null) {
      return null;
    }
    final Map<String, Object?> map = _asObject(raw, 'آخر موضع');
    _onlyKeys(
      map,
      const <String>{'ayahId', 'page', 'updatedAtMs'},
      'آخر موضع',
    );
    final Object? page = map['page'];
    return LastPosition(
      ayahId: _intIn(map['ayahId'], 1, kTotalAyahs, 'آية آخر موضع'),
      page: page == null ? null : _intIn(page, 1, kTotalPages, 'صفحة آخر موضع'),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        _timestampMs(map['updatedAtMs']),
        isUtc: true,
      ),
    );
  }

  static List<ReadingProgress> _readingProgressOf(Object? raw) {
    final List<Object?> items = _asList(raw, 'تقدم القراءة', maxItems: 36500);
    final Set<String> seen = <String>{};
    final List<ReadingProgress> progress = <ReadingProgress>[];
    for (final Object? item in items) {
      final Map<String, Object?> map = _asObject(item, 'يوم تقدم قراءة');
      _onlyKeys(
        map,
        const <String>{'day', 'ayahId', 'ayahsRead'},
        'يوم تقدم قراءة',
      );
      final String day = _dayKey(map['day']);
      if (!seen.add(day)) {
        throw const BackupException(
          'في النسخة يوم تقدم مكرر، لم يتغير شيء على هاتفك.',
          code: 'duplicate_reading_day',
        );
      }
      progress.add(
        ReadingProgress(
          day: day,
          ayahId: _intIn(map['ayahId'], 1, kTotalAyahs, 'آية تقدم القراءة'),
          ayahsRead: _intIn(map['ayahsRead'], 0, 1000000, 'آيات يوم القراءة'),
        ),
      );
    }
    return List<ReadingProgress>.unmodifiable(progress);
  }

  /// الورد والختمة والحفظ بتحقق صارم لا تثبيت صامت: قراءة
  /// [WirdState.fromJson] متسامحة لما على الهاتف، أما ملف
  /// يأتي من خارج فيرفض إن خرجت قيمة عن نطاقها.
  static WirdState _wirdOf(Map<String, Object?> json) {
    _onlyKeys(
      json,
      const <String>{'version', 'daily', 'days', 'khatma', 'hifz'},
      'الورد والختمة والحفظ',
    );
    if (json['version'] != WirdState.storageVersion) {
      throw const BackupException(
        'إصدار الورد في النسخة غير مدعوم، لم يتغير شيء على هاتفك.',
        code: 'invalid_wird_version',
      );
    }
    final Map<String, Object?> daily = _asObject(json['daily'], 'الورد اليومي');
    _onlyKeys(
      daily,
      const <String>{
        'unit',
        'goalAyahs',
        'goalPages',
        'positionAyahId',
        'positionPage',
        'completions',
      },
      'الورد اليومي',
    );
    final Object? unit = daily['unit'];
    if (unit != WirdUnit.ayahs.storageValue &&
        unit != WirdUnit.pages.storageValue) {
      throw const BackupException(
        'وحدة الورد في النسخة غير مفهومة، لم يتغير شيء على هاتفك.',
        code: 'invalid_wird_unit',
      );
    }
    _intIn(daily['goalAyahs'], 1, kTotalAyahs, 'هدف ورد الآيات');
    _intIn(daily['goalPages'], 1, kTotalPages, 'هدف ورد الصفحات');
    _intIn(daily['positionAyahId'], 1, kTotalAyahs, 'موضع الورد');
    _intIn(daily['positionPage'], 1, kTotalPages, 'صفحة الورد');
    _intIn(daily['completions'], 0, 100000, 'إتمامات الورد');

    final Map<String, Object?> days = _asObject(json['days'], 'سجل الأيام');
    if (days.length > 4000) {
      throw const BackupException(
        'سجل الأيام في النسخة أكبر من المعقول، لم يتغير شيء على هاتفك.',
        code: 'wird_days_too_many',
      );
    }
    for (final MapEntry<String, Object?> entry in days.entries) {
      _dayKey(entry.key);
      final Map<String, Object?> record = _asObject(entry.value, 'نشاط يوم');
      _onlyKeys(
        record,
        const <String>{
          'wirdAyahs',
          'wirdPages',
          'khatmaAyahs',
          'hifzReviews',
        },
        'نشاط يوم',
      );
      _intIn(record['wirdAyahs'], 0, kTotalAyahs, 'آيات ورد يوم');
      _intIn(record['wirdPages'], 0, kTotalPages, 'صفحات ورد يوم');
      _intIn(record['khatmaAyahs'], 0, kTotalAyahs, 'آيات ختمة يوم');
      _intIn(record['hifzReviews'], 0, 100000, 'مراجعات حفظ يوم');
    }

    final Map<String, Object?> khatma = _asObject(json['khatma'], 'الختمة');
    _onlyKeys(
      khatma,
      const <String>{
        'totalDays',
        'startDayKey',
        'positionAyahId',
        'completedKhatmas',
      },
      'الختمة',
    );
    _intIn(khatma['totalDays'], 1, 3650, 'أيام الختمة');
    final Object? startDayKey = khatma['startDayKey'];
    if (startDayKey != null) {
      _dayKey(startDayKey);
    }
    _intIn(khatma['positionAyahId'], 1, kTotalAyahs, 'موضع الختمة');
    _intIn(khatma['completedKhatmas'], 0, 100000, 'الختمات المتمة');

    final List<Object?> hifz = _asList(json['hifz'], 'الحفظ', maxItems: 10000);
    final Set<String> hifzIds = <String>{};
    for (final Object? item in hifz) {
      final Map<String, Object?> map = _asObject(item, 'مقطع حفظ');
      _onlyKeys(
        map,
        const <String>{
          'id',
          'surahId',
          'fromAyah',
          'ayahCount',
          'mastery',
          'repetitionsToday',
          'repetitionsDayKey',
          'reviewCount',
          'lastReviewedDayKey',
          'createdDayKey',
        },
        'مقطع حفظ',
      );
      final Object? id = map['id'];
      if (id is! String || id.isEmpty || id.length > 128) {
        throw const BackupException(
          'معرف مقطع حفظ في النسخة غير سليم، لم يتغير شيء على هاتفك.',
          code: 'invalid_hifz_id',
        );
      }
      if (!hifzIds.add(id)) {
        throw const BackupException(
          'في النسخة مقطعا حفظ بالمعرف نفسه، لم يتغير شيء على هاتفك.',
          code: 'duplicate_hifz_id',
        );
      }
      _intIn(map['surahId'], 1, 114, 'سورة مقطع الحفظ');
      final int fromAyah = _intIn(map['fromAyah'], 1, 286, 'أول آية الحفظ');
      final int ayahCount = _intIn(map['ayahCount'], 1, 286, 'آيات الحفظ');
      if (fromAyah + ayahCount - 1 > 286) {
        throw const BackupException(
          'مقطع حفظ في النسخة يتجاوز أطول سورة، لم يتغير شيء على هاتفك.',
          code: 'hifz_range_too_long',
        );
      }
      _intIn(map['mastery'], 0, HifzMastery.values.length - 1, 'درجة الإتقان');
      _intIn(map['repetitionsToday'], 0, 100000, 'تكرارات الحفظ');
      _optionalDayKey(map['repetitionsDayKey']);
      _intIn(map['reviewCount'], 0, 100000, 'مراجعات الحفظ');
      _optionalDayKey(map['lastReviewedDayKey']);
      _dayKey(map['createdDayKey']);
    }

    // كل قيمة تحقق منها صارماً أعلاه، فالقراءة المتسامحة الآن
    // لا تثبّت شيئاً ولا تخفي خللاً.
    return WirdState.fromJson(json);
  }

  static BackupSettings _settingsOf(Map<String, Object?> json) {
    _onlyKeys(
      json,
      const <String>{
        'prayerCity',
        'prayerMethod',
        'prayerAsrFactor',
        'notifications',
      },
      'الإعدادات',
    );
    final Object? city = json['prayerCity'];
    if (city != null &&
        (city is! String || city.isEmpty || city.length > 200)) {
      throw const BackupException(
        'مدينة المواقيت في النسخة غير سليمة، لم يتغير شيء على هاتفك.',
        code: 'invalid_prayer_city',
      );
    }
    final Object? method = json['prayerMethod'];
    if (method != null &&
        (method is! String ||
            !CalculationMethod.values
                .any((CalculationMethod m) => m.name == method))) {
      throw const BackupException(
        'طريقة حساب المواقيت في النسخة غير مفهومة، لم يتغير شيء على هاتفك.',
        code: 'invalid_prayer_method',
      );
    }
    final Object? asr = json['prayerAsrFactor'];
    if (asr != null && asr != 1 && asr != 2) {
      throw const BackupException(
        'عامل العصر في النسخة غير سليم، لم يتغير شيء على هاتفك.',
        code: 'invalid_asr_factor',
      );
    }
    final Object? notifications = json['notifications'];
    return BackupSettings(
      prayerCity: city as String?,
      prayerMethod: method as String?,
      prayerAsrFactor: asr as int?,
      notifications: notifications == null
          ? null
          : _notificationsOf(_asObject(notifications, 'إعدادات الإشعارات')),
    );
  }

  static NotificationSettings _notificationsOf(Map<String, Object?> json) {
    _onlyKeys(
      json,
      const <String>{
        'prayerEnabled',
        'adhkarEnabled',
        'wirdEnabled',
        'ramadanEnabled',
        'prayerReminderMinutesBefore',
        'iftarMinutesBefore',
        'imsakMinutesBefore',
        'morningAdhkarTime',
        'eveningAdhkarTime',
        'wirdTime',
        'dailyDhikrEnabled',
        'dailyDhikrTime',
        'dailyAyahEnabled',
        'dailyAyahTime',
        'frequentDhikrEnabled',
        'frequentDhikrIntervalMinutes',
        'frequentDhikrQuietNightEnabled',
        'frequentDhikrQuietStart',
        'frequentDhikrQuietEnd',
        'vibrationEnabled',
        'adhanEnabled',
        'adhanMuezzinId',
        'adhanFilePath',
        'adhanMuezzinNameAr',
      },
      'إعدادات الإشعارات',
    );
    for (final String key in const <String>[
      'prayerEnabled',
      'adhkarEnabled',
      'wirdEnabled',
    ]) {
      if (json[key] is! bool) {
        throw const BackupException(
          'إعداد إشعار في النسخة غير سليم، لم يتغير شيء على هاتفك.',
          code: 'invalid_notification_flag',
        );
      }
    }
    // مفاتيح أضيفت لاحقاً (رمضان وذكر اليوم وآية اليوم):
    // غيابها في نسخة قديمة مقبول ويرجع لافتراضيها المغلق،
    // وحضورها بغير bool مرفوض كغيره.
    for (final String key in const <String>[
      'ramadanEnabled',
      'dailyDhikrEnabled',
      'dailyAyahEnabled',
      'frequentDhikrEnabled',
      'frequentDhikrQuietNightEnabled',
      'vibrationEnabled',
      'adhanEnabled',
    ]) {
      if (json.containsKey(key) && json[key] is! bool) {
        throw const BackupException(
          'إعداد إشعار في النسخة غير سليم، لم يتغير شيء على هاتفك.',
          code: 'invalid_notification_flag',
        );
      }
    }
    for (final String key in const <String>[
      'adhanMuezzinId',
      'adhanFilePath',
      'adhanMuezzinNameAr',
    ]) {
      if (json.containsKey(key) && json[key] is! String) {
        throw const BackupException(
          'إعداد أذان في النسخة غير سليم، لم يتغير شيء على هاتفك.',
          code: 'invalid_adhan_setting',
        );
      }
    }
    _intIn(json['prayerReminderMinutesBefore'], 0, 60, 'تذكير الصلاة');
    if (json.containsKey('iftarMinutesBefore')) {
      _intIn(json['iftarMinutesBefore'], 0, 60, 'تذكير الإفطار');
    }
    if (json.containsKey('imsakMinutesBefore')) {
      _intIn(json['imsakMinutesBefore'], 0, 60, 'تذكير الإمساك');
    }
    _dayTimeOf(json['morningAdhkarTime']);
    _dayTimeOf(json['eveningAdhkarTime']);
    _dayTimeOf(json['wirdTime']);
    if (json.containsKey('dailyDhikrTime')) {
      _dayTimeOf(json['dailyDhikrTime']);
    }
    if (json.containsKey('dailyAyahTime')) {
      _dayTimeOf(json['dailyAyahTime']);
    }
    if (json.containsKey('frequentDhikrIntervalMinutes')) {
      _intIn(json['frequentDhikrIntervalMinutes'], 1, 120, 'فاصل الذكر');
    }
    if (json.containsKey('frequentDhikrQuietStart')) {
      _dayTimeOf(json['frequentDhikrQuietStart']);
    }
    if (json.containsKey('frequentDhikrQuietEnd')) {
      _dayTimeOf(json['frequentDhikrQuietEnd']);
    }
    return NotificationSettings.fromJson(json);
  }

  static void _dayTimeOf(Object? raw) {
    final Map<String, Object?> map = _asObject(raw, 'وقت إشعار');
    _onlyKeys(map, const <String>{'hour', 'minute'}, 'وقت إشعار');
    _intIn(map['hour'], 0, 23, 'ساعة الإشعار');
    _intIn(map['minute'], 0, 59, 'دقيقة الإشعار');
    // DayTime نفسه يتحقق بتوكيده، والبناء هنا إثبات سلامة فقط.
    DayTime(map['hour']! as int, map['minute']! as int);
  }

  static Map<String, Object?> _asObject(Object? raw, String what) {
    if (raw is Map) {
      final Map<String, Object?> result = <String, Object?>{};
      for (final MapEntry<Object?, Object?> entry in raw.entries) {
        final Object? key = entry.key;
        if (key is! String) {
          throw BackupException(
            'قسم $what في النسخة غير سليم، لم يتغير شيء على هاتفك.',
            code: 'invalid_section',
          );
        }
        result[key] = entry.value;
      }
      return result;
    }
    throw BackupException(
      'قسم $what في النسخة مفقود أو غير سليم، لم يتغير شيء على هاتفك.',
      code: 'invalid_section',
    );
  }

  static List<Object?> _asList(
    Object? raw,
    String what, {
    required int maxItems,
  }) {
    if (raw is! List) {
      throw BackupException(
        'قسم $what في النسخة مفقود أو غير سليم، لم يتغير شيء على هاتفك.',
        code: 'invalid_section',
      );
    }
    if (raw.length > maxItems) {
      throw BackupException(
        'قسم $what في النسخة أكبر من المعقول، لم يتغير شيء على هاتفك.',
        code: 'section_too_large',
      );
    }
    return raw.cast<Object?>();
  }

  static void _onlyKeys(
    Map<String, Object?> map,
    Set<String> allowed,
    String what,
  ) {
    for (final String key in map.keys) {
      if (!allowed.contains(key)) {
        throw BackupException(
          'في قسم $what من النسخة حقل لا ينتمي لصيغتها، '
          'لم يتغير شيء على هاتفك.',
          code: 'unknown_field',
        );
      }
    }
  }

  static int _intIn(Object? raw, int min, int max, String what) {
    if (raw is! int || raw < min || raw > max) {
      throw BackupException(
        'قيمة $what في النسخة خارج نطاقها، لم يتغير شيء على هاتفك.',
        code: 'value_out_of_range',
      );
    }
    return raw;
  }

  /// طابع بالملي ثانية بين 1970 و2100.
  static int _timestampMs(Object? raw) =>
      _intIn(raw, 0, 4102444800000, 'طابع وقت');

  static String _dayKey(Object? raw) {
    if (raw is! String || parseWirdDayKey(raw) == null) {
      throw const BackupException(
        'تاريخ يوم في النسخة غير سليم، لم يتغير شيء على هاتفك.',
        code: 'invalid_day_key',
      );
    }
    return raw;
  }

  static void _optionalDayKey(Object? raw) {
    if (raw != null) {
      _dayKey(raw);
    }
  }
}
