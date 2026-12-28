/// نماذج أسماء الله الحسنى والأدعية والرقية الشرعية.
///
/// صدق المحتوى خط أحمر كما في الأذكار: لكل نص مصدره ودرجته
/// مكتوبان، و«صحيح» لما في الصحيحين أو أحدهما، و«حسن» لما حسّنه
/// الترمذي أو اشتهر تحسينه، و«—» لما لم تثبت درجته عندنا بيقين
/// فاكتفينا بنسبة مصدره، فلا درجة مدّعاة ولا نص مخترع.
library;

import 'package:flutter/foundation.dart';

/// فئات شاشة الأسماء والأدعية والرقية الأربع.
enum NamesDuasCategory {
  names('names', 'أسماء الله الحسنى'),
  quranic('quranic', 'أدعية قرآنية'),
  prophetic('prophetic', 'أدعية نبوية'),
  ruqyah('ruqyah', 'الرقية الشرعية');

  const NamesDuasCategory(this.jsonValue, this.nameAr);

  /// القيمة المخزنة في أصل `assets/data/names_duas.json`.
  final String jsonValue;

  /// اسم الفئة كما يعرض للمستخدم مكتوباً.
  final String nameAr;

  static NamesDuasCategory fromJsonValue(String value) {
    return switch (value) {
      'names' => NamesDuasCategory.names,
      'quranic' => NamesDuasCategory.quranic,
      'prophetic' => NamesDuasCategory.prophetic,
      'ruqyah' => NamesDuasCategory.ruqyah,
      _ => throw FormatException('فئة أدعية غير معروفة: $value'),
    };
  }
}

/// الدرجات المسموحة في الأصل، وما عداها يرفض عند التحليل.
const Set<String> kNamesDuasGrades = <String>{'صحيح', 'حسن', '—'};

String _requiredText(Map<String, Object?> json, String key) {
  final Object? value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('حقل $key ناقص أو فارغ في أصل الأسماء والأدعية');
  }
  return value;
}

int _requiredId(Map<String, Object?> json) {
  final Object? value = json['id'];
  if (value is! int || value < 1) {
    throw const FormatException('معرف ناقص في أصل الأسماء والأدعية');
  }
  return value;
}

String _requiredGrade(Map<String, Object?> json) {
  final String grade = _requiredText(json, 'grade');
  if (!kNamesDuasGrades.contains(grade)) {
    throw FormatException('درجة غير مسموحة في الأصل: $grade');
  }
  return grade;
}

/// اسم من أسماء الله الحسنى التسعة والتسعين بمعناه المختصر.
///
/// أصل العدد ثابت متفق عليه، وسرد الأسماء وترتيبها من رواية
/// الترمذي (3507) المختلف في إسناد سردها، فدرجة كل اسم «—»
/// بصراحة، والمعنى المختصر صياغة التطبيق بألفاظه.
@immutable
final class DivineName {
  const DivineName({
    required this.id,
    required this.name,
    required this.meaning,
    required this.source,
    required this.grade,
  });

  factory DivineName.fromJson(Map<String, Object?> json) {
    return DivineName(
      id: _requiredId(json),
      name: _requiredText(json, 'name'),
      meaning: _requiredText(json, 'meaning'),
      source: _requiredText(json, 'source'),
      grade: _requiredGrade(json),
    );
  }

  /// ترتيب الاسم في قائمة الرواية، من 1 إلى 99.
  final int id;

  final String name;

  /// المعنى المختصر بصياغة التطبيق.
  final String meaning;

  final String source;

  /// «—» دائماً في هذا الأصل، لأن سرد القائمة مختلف في إسناده.
  final String grade;

  @override
  bool operator ==(Object other) =>
      other is DivineName &&
      other.id == id &&
      other.name == name &&
      other.meaning == meaning &&
      other.source == source &&
      other.grade == grade;

  @override
  int get hashCode => Object.hash(id, name, meaning, source, grade);
}

/// دعاء قرآني أو نبوي أو نص رقية شرعية، بمصدره ودرجته.
@immutable
final class DuaText {
  const DuaText({
    required this.id,
    required this.category,
    required this.title,
    required this.text,
    required this.source,
    required this.grade,
    required this.repeat,
  });

  factory DuaText.fromJson(Map<String, Object?> json) {
    final NamesDuasCategory category = NamesDuasCategory.fromJsonValue(
      _requiredText(json, 'category'),
    );
    if (category == NamesDuasCategory.names) {
      throw const FormatException('دعاء بفئة الأسماء في الأصل');
    }
    final Object? repeat = json['repeat'];
    if (repeat != null && (repeat is! int || repeat < 1)) {
      throw const FormatException('عدد تكرار غير صالح في الأصل');
    }
    return DuaText(
      id: _requiredId(json),
      category: category,
      title: _requiredText(json, 'title'),
      text: _requiredText(json, 'text'),
      source: _requiredText(json, 'source'),
      grade: _requiredGrade(json),
      repeat: repeat is int ? repeat : 1,
    );
  }

  final int id;

  /// إحدى فئات الأدعية الثلاث: قرآنية أو نبوية أو رقية.
  final NamesDuasCategory category;

  /// عنوان قصير مكتوب يصف موضع الدعاء.
  final String title;

  /// نص الدعاء مشكولاً كما ورد في مصدره.
  final String text;

  /// مصدر النص، مثل «القرآن الكريم: البقرة 201» أو «رواه مسلم».
  final String source;

  /// «صحيح» أو «حسن» فيما ثبتت درجته، و«—» فيما لم تثبت.
  final String grade;

  /// عدد مرات التكرار المشروع إن ورد، وإلا 1.
  final int repeat;

  @override
  bool operator ==(Object other) =>
      other is DuaText &&
      other.id == id &&
      other.category == category &&
      other.title == title &&
      other.text == text &&
      other.source == source &&
      other.grade == grade &&
      other.repeat == repeat;

  @override
  int get hashCode =>
      Object.hash(id, category, title, text, source, grade, repeat);
}

/// فقرة نسبة وترخيص تعرض أسفل الشاشة كما هي في الأصل.
@immutable
final class AttributionNote {
  const AttributionNote({required this.title, required this.text});

  factory AttributionNote.fromJson(Map<String, Object?> json) {
    return AttributionNote(
      title: _requiredText(json, 'title'),
      text: _requiredText(json, 'text'),
    );
  }

  final String title;
  final String text;

  @override
  bool operator ==(Object other) =>
      other is AttributionNote && other.title == title && other.text == text;

  @override
  int get hashCode => Object.hash(title, text);
}

/// محتوى الأصل كاملاً بعد التحليل والتحقق.
@immutable
final class NamesDuasContent {
  const NamesDuasContent({
    required this.names,
    required this.duas,
    required this.attribution,
    required this.note,
  });

  /// الأسماء التسعة والتسعون بترتيب الرواية.
  final List<DivineName> names;

  /// الأدعية القرآنية والنبوية ونصوص الرقية بترتيب الأصل.
  final List<DuaText> duas;

  /// فقرات النسبة والترخيص كما في الأصل.
  final List<AttributionNote> attribution;

  /// شرح وسم الدرجة «—» كما في الأصل.
  final String note;

  /// نصوص فئة أدعية واحدة بترتيبها في الأصل.
  List<DuaText> duasOf(NamesDuasCategory category) {
    return List<DuaText>.unmodifiable(
      duas.where((DuaText dua) => dua.category == category),
    );
  }
}
