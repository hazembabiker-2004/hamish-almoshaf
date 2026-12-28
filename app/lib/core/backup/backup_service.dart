/// خدمة النسخ الاحتياطي والاستيراد في «هامش المصحف».
///
/// التصدير يجمع العلامات وآخر موضع والورد والختمة والحفظ
/// والإعدادات المحفوظة من واجهاتها الحالية، ويرمّزها ملفاً
/// مُصدَّراً ببصمة، ويحفظه في ذاكرة الهاتف العامة. الاستيراد
/// يتحقق من الملف كاملاً أولاً ويعاين ملخصه، ولا يكتب حرفاً
/// قبل تأكيد المستخدم؛ عند التأكيد تستبدل أقسام النسخة بما
/// فيها. بلا حساب وبلا خادم في أي خطوة.
///
/// حدود الواجهات الحالية بصدق (عقود إضافتها في README بجانب
/// هذا الملف): تقدم القراءة اليومي لا يصدَّر لأن قاعدة
/// المستخدم لا تعدّد أيامه، وطوابع العلامات وآخر موضع لا
/// تستعاد بطوابعها لأن الكتابة الحالية تختم بوقت الاستيراد،
/// وآخر موضع فارغ في النسخة لا يمسح موضع الهاتف لأن لا واجهة
/// مسح، ولا معاملة واحدة عبر القاعدة والتفضيلات فعطل تخزين
/// نادر أثناء الكتابة قد يترك استيراداً جزئياً يقال عنه بصدق.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hamish_almushaf/core/backup/backup_format.dart';
import 'package:hamish_almushaf/core/backup/backup_platform.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer_choice.dart'
    show PrayerChoiceKeys;
import 'package:hamish_almushaf/core/data/user_repository.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart';
import 'package:hamish_almushaf/core/notifications/notification_models.dart'
    show NotificationSettings;
import 'package:shared_preferences/shared_preferences.dart';

/// حصيلة تصدير ناجح: الملف المحفوظ فعلاً وملخصه وبصمته.
@immutable
final class BackupExportResult {
  const BackupExportResult({
    required this.file,
    required this.summary,
    required this.checksumHex,
    required this.exportedAt,
  });

  final BackupStoredFile file;
  final BackupSummary summary;
  final String checksumHex;
  final DateTime exportedAt;
}

/// حصيلة استيراد مؤكد كما حدثت فعلاً، بأعدادها الصادقة.
@immutable
final class BackupImportResult {
  const BackupImportResult({
    required this.bookmarksAdded,
    required this.bookmarksRemoved,
    required this.bookmarkNotesUpdated,
    required this.lastPositionApplied,
    required this.lastPositionKeptBecauseBackupEmpty,
    required this.readingDaysApplied,
    required this.readingDaysSkippedExisting,
    required this.settingsApplied,
  });

  final int bookmarksAdded;
  final int bookmarksRemoved;
  final int bookmarkNotesUpdated;

  /// هل كتب آخر موضع النسخة على الهاتف.
  final bool lastPositionApplied;

  /// النسخة بلا آخر موضع وموضع الهاتف باقٍ كما هو، لأن لا
  /// واجهة مسح في قاعدة المستخدم الحالية.
  final bool lastPositionKeptBecauseBackupEmpty;

  /// أيام تقدم قراءة كتبت لأنها لم تكن على الهاتف.
  final int readingDaysApplied;

  /// أيام تقدم كانت على الهاتف فتركت كما هي، لأن واجهة
  /// التسجيل الحالية تجمع ولا تضع قيمة مطلقة.
  final int readingDaysSkippedExisting;

  /// هل كان في النسخة إعدادات وكتبت.
  final bool settingsApplied;
}

/// يجمع النسخة ويصدّرها ويستوردها عبر الواجهات الحالية.
final class BackupService {
  BackupService({
    required UserRepository userRepository,
    required WirdRepository wirdRepository,
    BackupFileStore? fileStore,
    DateTime Function()? clock,
    Future<SharedPreferences> Function()? preferencesProvider,
  })  : _userRepository = userRepository,
        _wirdRepository = wirdRepository,
        _fileStore = fileStore ?? MethodChannelBackupFileStore(),
        _clock = clock ?? DateTime.now,
        _preferencesProvider =
            preferencesProvider ?? SharedPreferences.getInstance;

  /// مفتاح إعدادات الإشعارات كما في خدمتها حرفياً؛ كتابته هنا
  /// مباشرة تحفظ الإعدادات، وجدولتها تتجدد عند فتح التطبيق
  /// التالي أو بتجديد المنسق بعد الاستيراد (انظر README).
  static const String notificationsSettingsKey =
      'hamish_notifications_settings_v1';

  final UserRepository _userRepository;
  final WirdRepository _wirdRepository;
  final BackupFileStore _fileStore;
  final DateTime Function() _clock;
  final Future<SharedPreferences> Function() _preferencesProvider;

  /// اسم ملف نسخة الآن، مرتباً زمنياً باسمه وحده.
  String fileNameFor(DateTime moment) {
    String two(int value) => value.toString().padLeft(2, '0');
    return 'hamish-backup-${moment.year}${two(moment.month)}'
        '${two(moment.day)}-${two(moment.hour)}${two(moment.minute)}'
        '${two(moment.second)}.json';
  }

  /// يجمع ما على الهاتف الآن نسخة واحدة بلا كتابة أي شيء.
  ///
  /// تقدم القراءة اليومي غير مشمول: واجهة قاعدة المستخدم
  /// تقرأ يوماً واحداً باسمه ولا تعدّد الأيام المسجلة.
  Future<BackupData> collect() async {
    final List<Bookmark> bookmarks = await _userRepository.bookmarks();
    final LastPosition? lastPosition = await _userRepository.lastPosition();
    final WirdState wird = await _wirdRepository.load();
    final SharedPreferences prefs = await _preferencesProvider();
    return BackupData(
      bookmarks: bookmarks,
      lastPosition: lastPosition,
      wird: wird,
      settings: _settingsFrom(prefs),
    );
  }

  /// يصدّر نسخة الآن إلى ذاكرة الهاتف العامة.
  Future<BackupExportResult> exportToPublicStorage() async {
    final BackupData data = await collect();
    final DateTime exportedAt = _clock();
    final Uint8List bytes = BackupFormat.encode(data, exportedAt: exportedAt);
    final BackupStoredFile file = await _fileStore.writeBackup(
      fileName: fileNameFor(exportedAt.toLocal()),
      bytes: bytes,
    );
    return BackupExportResult(
      file: file,
      summary: data.summary,
      checksumHex: BackupFormat.checksumHexOf(data),
      exportedAt: exportedAt,
    );
  }

  /// النسخ المحفوظة في الذاكرة العامة، الأحدث أولاً.
  Future<List<BackupStoredFile>> listBackups() => _fileStore.listBackups();

  /// يعاين ملفاً محفوظاً: تحقق كامل بلا أي كتابة.
  Future<BackupPreview> previewStored(String id) async {
    return BackupFormat.decode(await _fileStore.readBackup(id));
  }

  /// يعاين بايتات ملف اختاره المستخدم: تحقق كامل بلا كتابة.
  BackupPreview previewBytes(Uint8List bytes) => BackupFormat.decode(bytes);

  /// يفتح منتقي ملفات النظام ويعاين المختار، وفارغ إن ألغى
  /// المستخدم الاختيار. لا كتابة هنا أبداً.
  Future<BackupPreview?> pickAndPreview() async {
    final BackupPickedFile? picked = await _fileStore.pickBackup();
    if (picked == null) {
      return null;
    }
    return BackupFormat.decode(picked.bytes);
  }

  /// يطبق نسخة معاينة ومؤكدة من المستخدم: يستبدل العلامات
  /// والورد والختمة والحفظ بما فيها، ويكتب آخر موضعها
  /// وإعداداتها الموجودة. التحقق الكامل حدث في المعاينة قبل
  /// أي كتابة، فلا يصل هنا ملف مشوّه.
  Future<BackupImportResult> applyImport(BackupPreview preview) async {
    final BackupData data = preview.data;

    // الورد والختمة والحفظ: حالة كاملة تستبدل كاملة.
    await _wirdRepository.save(data.wird);

    // الإعدادات: الموجود في النسخة يكتب، والغائب لا يمسح.
    final bool settingsApplied = await _applySettings(data.settings);

    // العلامات: فرق دقيق بين الهاتف والنسخة، فلا حذف وإعادة
    // لما هو موجود أصلاً بملاحظته.
    final List<Bookmark> current = await _userRepository.bookmarks();
    final Map<int, Bookmark> currentByAyah = <int, Bookmark>{
      for (final Bookmark bookmark in current) bookmark.ayahId: bookmark,
    };
    final Set<int> backupAyahs = <int>{
      for (final Bookmark bookmark in data.bookmarks) bookmark.ayahId,
    };
    int added = 0;
    int removed = 0;
    int notesUpdated = 0;
    for (final Bookmark bookmark in current) {
      if (!backupAyahs.contains(bookmark.ayahId)) {
        await _userRepository.toggleBookmark(bookmark.ayahId);
        removed++;
      }
    }
    for (final Bookmark bookmark in data.bookmarks) {
      final Bookmark? existing = currentByAyah[bookmark.ayahId];
      if (existing == null) {
        await _userRepository.toggleBookmark(bookmark.ayahId);
        added++;
        if (bookmark.note != null) {
          await _userRepository.setBookmarkNote(
            bookmark.ayahId,
            bookmark.note,
          );
        }
      } else if (existing.note != bookmark.note) {
        await _userRepository.setBookmarkNote(bookmark.ayahId, bookmark.note);
        notesUpdated++;
      }
    }

    // آخر موضع: يكتب إن وجد في النسخة؛ غيابه لا يمسح موضع
    // الهاتف لعدم واجهة مسح، ويقال ذلك في الحصيلة.
    bool lastPositionApplied = false;
    bool keptBecauseEmpty = false;
    final LastPosition? lastPosition = data.lastPosition;
    if (lastPosition != null) {
      await _userRepository.saveLastPosition(
        ayahId: lastPosition.ayahId,
        page: lastPosition.page,
      );
      lastPositionApplied = true;
    } else if (await _userRepository.lastPosition() != null) {
      keptBecauseEmpty = true;
    }

    // تقدم القراءة إن شمله الملف: يوم غير موجود على الهاتف
    // يكتب بقيمته تماماً، ويوم موجود يترك لأن التسجيل يجمع.
    int readingApplied = 0;
    int readingSkipped = 0;
    final List<ReadingProgress>? reading = data.readingProgress;
    if (reading != null) {
      for (final ReadingProgress progress in reading) {
        final ReadingProgress? existing =
            await _userRepository.readingProgressFor(progress.day);
        if (existing == null) {
          await _userRepository.recordReading(
            day: progress.day,
            ayahId: progress.ayahId,
            ayahsRead: progress.ayahsRead,
          );
          readingApplied++;
        } else {
          readingSkipped++;
        }
      }
    }

    return BackupImportResult(
      bookmarksAdded: added,
      bookmarksRemoved: removed,
      bookmarkNotesUpdated: notesUpdated,
      lastPositionApplied: lastPositionApplied,
      lastPositionKeptBecauseBackupEmpty: keptBecauseEmpty,
      readingDaysApplied: readingApplied,
      readingDaysSkippedExisting: readingSkipped,
      settingsApplied: settingsApplied,
    );
  }

  BackupSettings _settingsFrom(SharedPreferences prefs) {
    NotificationSettings? notifications;
    final String? rawNotifications = prefs.getString(notificationsSettingsKey);
    if (rawNotifications != null) {
      try {
        final Object? decoded = jsonDecode(rawNotifications);
        if (decoded is Map<String, Object?>) {
          notifications = NotificationSettings.fromJson(decoded);
        }
      } on FormatException {
        // محفوظ مشوّه لا يصدَّر ولا يصلح هنا؛ خدمة الإشعارات
        // نفسها تعود للافتراضي المغلق عند قراءته.
        notifications = null;
      }
    }
    return BackupSettings(
      prayerCity: prefs.getString(PrayerChoiceKeys.city),
      prayerMethod: prefs.getString(PrayerChoiceKeys.method),
      prayerAsrFactor: prefs.getInt(PrayerChoiceKeys.asrFactor),
      notifications: notifications,
    );
  }

  Future<bool> _applySettings(BackupSettings settings) async {
    if (settings.isEmpty) {
      return false;
    }
    final SharedPreferences prefs = await _preferencesProvider();
    if (settings.prayerCity != null) {
      await prefs.setString(PrayerChoiceKeys.city, settings.prayerCity!);
    }
    if (settings.prayerMethod != null) {
      await prefs.setString(PrayerChoiceKeys.method, settings.prayerMethod!);
    }
    if (settings.prayerAsrFactor != null) {
      await prefs.setInt(
        PrayerChoiceKeys.asrFactor,
        settings.prayerAsrFactor!,
      );
    }
    if (settings.notifications != null) {
      await prefs.setString(
        notificationsSettingsKey,
        jsonEncode(settings.notifications!.toJson()),
      );
    }
    return true;
  }
}
