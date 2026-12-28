/// نموذج الذكر وفئاته — المحتوى من «حصن المسلم» (SOURCES.md §5).
///
/// صدق المحتوى خط أحمر: الدرجة «صحيح» أو «حسن» فقط فيما هو ثابت
/// مشهور، وما لم تثبت درجته عندنا بيقين مصدره «حصن المسلم» ودرجته
/// «—» صراحة، فلا رقم حديث مخترع ولا درجة مدّعاة.
library;

import 'package:flutter/foundation.dart';

/// فئات الأذكار الست في التطبيق.
enum AdhkarCategory {
  morning('morning', 'أذكار الصباح'),
  evening('evening', 'أذكار المساء'),
  afterPrayer('afterPrayer', 'أذكار بعد الصلاة'),
  sleep('sleep', 'أذكار النوم'),
  istighfar('istighfar', 'الاستغفار والتوبة'),
  ruqyah('ruqyah', 'الرقية الشرعية');

  const AdhkarCategory(this.jsonValue, this.nameAr);

  /// القيمة المخزنة في أصل `assets/data/adhkar.json`.
  final String jsonValue;

  /// اسم الفئة كما يعرض للمستخدم.
  final String nameAr;

  static AdhkarCategory fromJsonValue(String value) {
    return switch (value) {
      'morning' => AdhkarCategory.morning,
      'evening' => AdhkarCategory.evening,
      'afterPrayer' => AdhkarCategory.afterPrayer,
      'sleep' => AdhkarCategory.sleep,
      'istighfar' => AdhkarCategory.istighfar,
      'ruqyah' => AdhkarCategory.ruqyah,
      _ => throw FormatException('فئة ذكر غير معروفة: $value'),
    };
  }
}

/// ذكر واحد بنصه المشكول وعدد تكراره ومصدره ودرجته.
@immutable
final class Dhikr {
  const Dhikr({
    required this.id,
    required this.category,
    required this.text,
    required this.repeat,
    required this.source,
    required this.grade,
  });

  factory Dhikr.fromJson(Map<String, Object?> json) {
    final Object? id = json['id'];
    final Object? category = json['category'];
    final Object? text = json['text'];
    final Object? repeat = json['repeat'];
    final Object? source = json['source'];
    final Object? grade = json['grade'];
    if (id is! int ||
        category is! String ||
        text is! String ||
        text.isEmpty ||
        repeat is! int ||
        repeat < 1 ||
        source is! String ||
        source.isEmpty ||
        grade is! String ||
        grade.isEmpty) {
      throw FormatException('ذكر ناقص الحقول في الأصل: $json');
    }
    return Dhikr(
      id: id,
      category: AdhkarCategory.fromJsonValue(category),
      text: text,
      repeat: repeat,
      source: source,
      grade: grade,
    );
  }

  /// معرف ثابت داخل الأصل، يبدأ من 1 بترتيب الفئات.
  final int id;

  final AdhkarCategory category;

  /// نص الذكر مشكولاً كما في حصن المسلم.
  final String text;

  /// عدد مرات التكرار المشروع (1 فأكثر).
  final int repeat;

  /// مصدر الذكر، مثل «رواه مسلم» أو «متفق عليه» أو «حصن المسلم».
  final String source;

  /// «صحيح» أو «حسن» فيما ثبتت درجته، و«—» فيما لم تثبت عندنا.
  final String grade;

  @override
  bool operator ==(Object other) =>
      other is Dhikr &&
      other.id == id &&
      other.category == category &&
      other.text == text &&
      other.repeat == repeat &&
      other.source == source &&
      other.grade == grade;

  @override
  int get hashCode => Object.hash(id, category, text, repeat, source, grade);
}
