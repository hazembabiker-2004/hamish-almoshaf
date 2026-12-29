/// بيانات بطاقة مواقيت الصلاة القابلة للمشاركة صورة.
///
/// تجمع مواقيت يوم واحد كما حسبتها شاشة المواقيت فعلاً
/// ([PrayerEntry] من طبقة المواقيت) مع اسم المدينة وبلدها وطريقة
/// الحساب إن عرفت، وتصوغ منها التاريخين الهجري الحسابي والميلادي
/// واسم ملف الصورة ونص المشاركة المرافق، فلا تخترع البطاقة وقتاً
/// ولا مدينة ولا تاريخاً من عندها.
library;

import 'package:flutter/foundation.dart';
import 'package:hamish_almushaf/core/calendar/hijri_date.dart';
import 'package:hamish_almushaf/features/prayer/prayer_data.dart';

/// مواقيت يوم واحد جاهزة لبطاقة صورة: كل المواقيت، أو صلاة
/// واحدة منها لوحدها.
@immutable
final class PrayerShareData {
  /// ينشئ البيانات من مواقيت يوم محسوب ومدينته.
  ///
  /// [date] يوم المواقيت؛ بلا تمرير يؤخذ من وقت أول موعد فيها.
  /// [highlightName] اسم الصلاة القادمة لتظليل سطرها في بطاقة
  /// اليوم كاملاً، ويترك فارغاً إن لم تعرف أو مضت صلوات اليوم.
  PrayerShareData({
    required List<PrayerEntry> entries,
    required this.cityName,
    this.countryName,
    DateTime? date,
    this.methodName,
    this.highlightName,
  })  : assert(entries.isNotEmpty, 'لا بطاقة مواقيت بلا مواقيت'),
        assert(cityName.trim().isNotEmpty, 'لا بطاقة مواقيت بلا مدينة'),
        entries = List<PrayerEntry>.unmodifiable(entries),
        date = date ?? entries.first.at;

  /// مواقيت اليوم مرتبة كما مررت من شاشة المواقيت، والشروق
  /// بينها علامة وقت لا صلاة.
  final List<PrayerEntry> entries;

  /// اسم المدينة كما يعرض في شاشة المواقيت.
  final String cityName;

  /// اسم البلد إن عرف، فيكتب بعد المدينة.
  final String? countryName;

  /// يوم المواقيت الذي تحسب منه التواريخ المكتوبة على البطاقة.
  final DateTime date;

  /// اسم طريقة الحساب بالعربية إن عرفت، فيكتب على البطاقة
  /// ونص المشاركة صدقاً لمصدر الأوقات.
  final String? methodName;

  /// اسم الصلاة القادمة لتظليلها في بطاقة اليوم، أو فارغ.
  final String? highlightName;

  /// المدينة وبلدها مكتوبين كما يعرضان للمستخدم.
  String get cityLabel {
    final String? country = countryName?.trim();
    if (country == null || country.isEmpty) {
      return cityName;
    }
    return '$cityName، $country';
  }

  /// التاريخ الهجري الحسابي كاملاً بيوم الأسبوع، مثل
  /// «الأربعاء ١٠ رجب ١٤٤٨ هـ».
  String get hijriLabel => HijriDate.fromGregorian(date).formatAr();

  /// التاريخ الميلادي بالعربية بيوم الأسبوع، مثل
  /// «الأربعاء ٣٠ ديسمبر ٢٠٢٦م».
  String get gregorianLabel => formatGregorianAr(date);

  /// عنوان بطاقة صلاة واحدة: «صلاة المغرب»، والشروق باسمه
  /// وحده لأنه علامة وقت لا صلاة.
  String titleFor(PrayerEntry entry) {
    return entry.isPrayer ? 'صلاة ${entry.name}' : entry.name;
  }

  /// اسم ملف PNG ثابت بأحرف لاتينية وأرقام فقط، لليوم كاملاً
  /// بلا [entry] أو لصلاة واحدة به، ويدخله معرف الخلفية.
  String fileNameFor({PrayerEntry? entry, required String paletteId}) {
    final String day = '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    final String what = entry == null ? 'day' : _slugFor(entry);
    return 'hamish-prayer-$day-$what-$paletteId.png';
  }

  /// نص المشاركة المرافق للصورة: المواقيت مكتوبة لتصل حتى
  /// لمن لا تفتح عنده الصورة، مع المدينة والتاريخين وطريقة
  /// الحساب إن عرفت.
  String shareTextFor({PrayerEntry? entry}) {
    final StringBuffer text = StringBuffer();
    if (entry == null) {
      text.writeln('مواقيت الصلاة في $cityLabel');
      for (final PrayerEntry item in entries) {
        text.writeln('${item.name}: ${item.clockLabel}');
      }
    } else {
      text.writeln('${titleFor(entry)} في $cityLabel: ${entry.clockLabel}');
    }
    text.writeln('$hijriLabel · $gregorianLabel');
    final String? method = methodName?.trim();
    if (method != null && method.isNotEmpty) {
      text.writeln('طريقة الحساب: $method');
    }
    text.write('من تطبيق هامش المصحف');
    return text.toString();
  }

  /// معرف لاتيني ثابت لاسم الموعد يدخل اسم الملف؛ المواعيد
  /// الستة المعروفة بأسمائها، وأي اسم آخر بموضعه في اليوم.
  String _slugFor(PrayerEntry entry) {
    return switch (entry.name) {
      'الفجر' => 'fajr',
      'الشروق' => 'sunrise',
      'الظهر' => 'dhuhr',
      'العصر' => 'asr',
      'المغرب' => 'maghrib',
      'العشاء' => 'isha',
      _ => 'time-${entries.indexOf(entry) + 1}',
    };
  }
}
