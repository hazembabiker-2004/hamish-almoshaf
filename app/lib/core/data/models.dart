/// نماذج طبقة البيانات الثابتة — TANZIL_SLICE.md §9.2.
///
/// معرف الآية الشامل 1..6236 بترتيب المصحف هو مفتاح كل شيء:
/// العلامات وآخر موضع والتقدم في قاعدة المستخدم، والبحث والتقسيمات
/// في قاعدة البذرة. نص البحث البسيط لا يخرج من طبقة البيانات إلى
/// الواجهة عرضاً أبداً، فلا حقل له في [Ayah].

/// نوع نزول السورة كما في بيانات Tanzil الوصفية.
library;

import 'package:flutter/foundation.dart';

enum RevelationType {
  meccan('Meccan'),
  medinan('Medinan');

  const RevelationType(this.databaseValue);

  /// القيمة المخزنة في عمود `revelation_type`.
  final String databaseValue;

  static RevelationType fromDatabaseValue(String value) {
    return switch (value) {
      'Meccan' => RevelationType.meccan,
      'Medinan' => RevelationType.medinan,
      _ => throw ArgumentError.value(value, 'value', 'نوع نزول غير معروف'),
    };
  }
}

/// نوع سجدة الآية إن كانت موضع سجدة.
enum SajdahType {
  recommended('recommended'),
  obligatory('obligatory');

  const SajdahType(this.databaseValue);

  /// القيمة المخزنة في عمود `sajdah_type`.
  final String databaseValue;

  static SajdahType? fromDatabaseValue(Object? value) {
    return switch (value) {
      null => null,
      'recommended' => SajdahType.recommended,
      'obligatory' => SajdahType.obligatory,
      _ => throw ArgumentError.value(value, 'value', 'نوع سجدة غير معروف'),
    };
  }
}

/// أنواع تقسيم المصحف في جدول `divisions`.
enum DivisionKind {
  juz('juz', 30),
  hizbQuarter('hizb_quarter', 240),
  manzil('manzil', 7),
  ruku('ruku', 556),
  page('page', 604);

  const DivisionKind(this.databaseKind, this.count);

  /// قيمة عمود `kind` في جدول التقسيمات.
  final String databaseKind;

  /// عدد أقسام هذا التقسيم في المصحف كله.
  final int count;
}

/// سورة واحدة ببياناتها الوصفية.
@immutable
final class Surah {
  const Surah({
    required this.id,
    required this.ayahCount,
    required this.startAyahId,
    required this.nameAr,
    required this.nameTranslit,
    required this.nameEn,
    required this.revelationType,
    required this.revelationOrder,
    required this.rukuCount,
  });

  /// بناء من صف جدول `surahs` — لطبقة البيانات وحدها.
  factory Surah.fromRow(Map<String, Object?> row) {
    return Surah(
      id: row['id']! as int,
      ayahCount: row['ayah_count']! as int,
      startAyahId: row['start_ayah_id']! as int,
      nameAr: row['name_ar']! as String,
      nameTranslit: row['name_translit']! as String,
      nameEn: row['name_en']! as String,
      revelationType:
          RevelationType.fromDatabaseValue(row['revelation_type']! as String),
      revelationOrder: row['revelation_order']! as int,
      rukuCount: row['ruku_count']! as int,
    );
  }

  /// رقم السورة 1..114.
  final int id;

  /// عدد آيات السورة.
  final int ayahCount;

  /// المعرف الشامل لأول آية في السورة.
  final int startAyahId;

  /// اسم السورة بالعربية.
  final String nameAr;

  /// اسم السورة منقولاً صوتياً كما في بيانات Tanzil.
  final String nameTranslit;

  /// اسم السورة بالإنجليزية كما في بيانات Tanzil.
  final String nameEn;

  /// مكية أو مدنية.
  final RevelationType revelationType;

  /// ترتيب النزول 1..114.
  final int revelationOrder;

  /// عدد ركوع السورة.
  final int rukuCount;

  /// المعرف الشامل لآخر آية في السورة.
  int get endAyahId => startAyahId + ayahCount - 1;

  @override
  bool operator ==(Object other) {
    return other is Surah &&
        other.id == id &&
        other.ayahCount == ayahCount &&
        other.startAyahId == startAyahId &&
        other.nameAr == nameAr &&
        other.nameTranslit == nameTranslit &&
        other.nameEn == nameEn &&
        other.revelationType == revelationType &&
        other.revelationOrder == revelationOrder &&
        other.rukuCount == rukuCount;
  }

  @override
  int get hashCode => Object.hash(id, ayahCount, startAyahId, nameAr,
      nameTranslit, nameEn, revelationType, revelationOrder, rukuCount);

  @override
  String toString() => 'Surah($id, $nameAr)';
}

/// آية واحدة بنصها العثماني الحرفي ومواضعها في التقسيمات.
@immutable
final class Ayah {
  const Ayah({
    required this.id,
    required this.surahId,
    required this.ayahNo,
    required this.textUthmani,
    required this.juz,
    required this.hizbQuarter,
    required this.manzil,
    required this.ruku,
    required this.page,
    required this.sajdahType,
  });

  /// بناء من صف جدول `ayahs` بلا عمود نص البحث — لطبقة البيانات وحدها.
  factory Ayah.fromRow(Map<String, Object?> row) {
    return Ayah(
      id: row['id']! as int,
      surahId: row['surah_id']! as int,
      ayahNo: row['ayah_no']! as int,
      textUthmani: row['text_uthmani']! as String,
      juz: row['juz']! as int,
      hizbQuarter: row['hizb_quarter']! as int,
      manzil: row['manzil']! as int,
      ruku: row['ruku']! as int,
      page: row['page']! as int,
      sajdahType: SajdahType.fromDatabaseValue(row['sajdah_type']),
    );
  }

  /// المعرف الشامل 1..6236 بترتيب المصحف.
  final int id;

  /// رقم السورة 1..114.
  final int surahId;

  /// رقم الآية داخل سورتها.
  final int ayahNo;

  /// النص العثماني حرفياً كما نزل من Tanzil، يعرض كما هو. البسملة
  /// مدمجة في الآية الأولى حيث وجدت، وفصلها عنواناً قرار عرض فقط.
  final String textUthmani;

  /// الجزء 1..30.
  final int juz;

  /// ربع الحزب 1..240، والحزب هو سقف القسمة على 4.
  final int hizbQuarter;

  /// المنزل 1..7.
  final int manzil;

  /// الركوع الشامل 1..556.
  final int ruku;

  /// صفحة مصحف المدينة 1..604 التي تبدأ فيها الآية أو تقع.
  final int page;

  /// نوع السجدة إن كانت الآية موضع سجدة، وإلا فارغ.
  final SajdahType? sajdahType;

  /// مرجع الآية بصيغة سورة:آية للعرض والسجل.
  String get ref => '$surahId:$ayahNo';

  @override
  bool operator ==(Object other) {
    return other is Ayah &&
        other.id == id &&
        other.surahId == surahId &&
        other.ayahNo == ayahNo &&
        other.textUthmani == textUthmani &&
        other.juz == juz &&
        other.hizbQuarter == hizbQuarter &&
        other.manzil == manzil &&
        other.ruku == ruku &&
        other.page == page &&
        other.sajdahType == sajdahType;
  }

  @override
  int get hashCode => Object.hash(id, surahId, ayahNo, textUthmani, juz,
      hizbQuarter, manzil, ruku, page, sajdahType);

  @override
  String toString() => 'Ayah($ref)';
}

/// نتيجة بحث واحدة: الآية ومدى المطابقة في نصها المطبّع.
@immutable
final class SearchHit {
  const SearchHit({
    required this.ayah,
    required this.matchStart,
    required this.matchEnd,
  });

  /// الآية المطابقة بنصها العثماني للعرض.
  final Ayah ayah;

  /// بداية المطابقة في النسخة المطبّعة من نص البحث، بوحدات UTF-16.
  /// تمييز الموضع في العرض يحتاج خريطة إزاحات لاحقة (§9.5).
  final int matchStart;

  /// نهاية المطابقة في النسخة المطبّعة، غير شاملة.
  final int matchEnd;

  @override
  bool operator ==(Object other) {
    return other is SearchHit &&
        other.ayah == ayah &&
        other.matchStart == matchStart &&
        other.matchEnd == matchEnd;
  }

  @override
  int get hashCode => Object.hash(ayah, matchStart, matchEnd);

  @override
  String toString() => 'SearchHit(${ayah.ref}, $matchStart..$matchEnd)';
}

/// علامة مستخدم على آية في قاعدة المستخدم المنفصلة.
@immutable
final class Bookmark {
  const Bookmark({
    required this.ayahId,
    required this.note,
    required this.createdAt,
    required this.updatedAt,
  });

  /// بناء من صف جدول `bookmarks` — لطبقة البيانات وحدها.
  factory Bookmark.fromRow(Map<String, Object?> row) {
    return Bookmark(
      ayahId: row['ayah_id']! as int,
      note: row['note'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at']! as int,
          isUtc: true),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at']! as int,
          isUtc: true),
    );
  }

  /// المعرف الشامل للآية المعلّمة.
  final int ayahId;

  /// ملاحظة المستخدم الاختيارية، حتى 2000 حرف.
  final String? note;

  /// وقت إنشاء العلامة.
  final DateTime createdAt;

  /// وقت آخر تعديل للعلامة أو ملاحظتها.
  final DateTime updatedAt;

  @override
  bool operator ==(Object other) {
    return other is Bookmark &&
        other.ayahId == ayahId &&
        other.note == note &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(ayahId, note, createdAt, updatedAt);

  @override
  String toString() => 'Bookmark($ayahId)';
}

/// آخر موضع قراءة وصل إليه المستخدم.
@immutable
final class LastPosition {
  const LastPosition({
    required this.ayahId,
    required this.page,
    required this.updatedAt,
  });

  /// بناء من صف جدول `last_position` — لطبقة البيانات وحدها.
  factory LastPosition.fromRow(Map<String, Object?> row) {
    return LastPosition(
      ayahId: row['ayah_id']! as int,
      page: row['page'] as int?,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at']! as int,
          isUtc: true),
    );
  }

  /// المعرف الشامل لآخر آية.
  final int ayahId;

  /// صفحة المصحف إن حفظتها الواجهة، 1..604.
  final int? page;

  /// وقت حفظ الموضع.
  final DateTime updatedAt;

  @override
  bool operator ==(Object other) {
    return other is LastPosition &&
        other.ayahId == ayahId &&
        other.page == page &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(ayahId, page, updatedAt);

  @override
  String toString() => 'LastPosition($ayahId)';
}

/// تقدم قراءة يوم واحد في قاعدة المستخدم.
@immutable
final class ReadingProgress {
  const ReadingProgress({
    required this.day,
    required this.ayahId,
    required this.ayahsRead,
  });

  /// بناء من صف جدول `reading_progress` — لطبقة البيانات وحدها.
  factory ReadingProgress.fromRow(Map<String, Object?> row) {
    return ReadingProgress(
      day: row['day']! as String,
      ayahId: row['ayah_id']! as int,
      ayahsRead: row['ayahs_read']! as int,
    );
  }

  /// اليوم بصيغة YYYY-MM-DD بتوقيت الجهاز المحلي.
  final String day;

  /// المعرف الشامل لآخر آية قرئت ذلك اليوم.
  final int ayahId;

  /// عدد الآيات المقروءة ذلك اليوم تراكمياً.
  final int ayahsRead;

  @override
  bool operator ==(Object other) {
    return other is ReadingProgress &&
        other.day == day &&
        other.ayahId == ayahId &&
        other.ayahsRead == ayahsRead;
  }

  @override
  int get hashCode => Object.hash(day, ayahId, ayahsRead);

  @override
  String toString() => 'ReadingProgress($day, $ayahId, $ayahsRead)';
}
