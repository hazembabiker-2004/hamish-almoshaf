import 'package:flutter/material.dart';

/// ألوان «الهامش الحيّ»: ورق المصحف العاجي وحبره، والأخضر المسجدي
/// العميق، والذهبي المطفي للتذهيب، والأحمر الطيني بحدود ضيقة.
/// القيم مأخوذة من النموذج المعتمد `prototype/index.html`.
abstract final class AppColors {
  /// ورق عاجي فاتح: خلفية الصفحات والبطاقات.
  static const Color paper = Color(0xFFFFFDF4);

  /// ورق دافئ: خلفية الشاشة والهامش.
  static const Color paperWarm = Color(0xFFFFF8E6);

  /// حبر أسود مائل للبني: النص الأساسي.
  static const Color ink = Color(0xFF2B2118);

  /// أخضر مسجدي: اللون الرئيسي والأبواب والعناوين.
  static const Color mosque = Color(0xFF17573A);

  /// أخضر مسجدي عميق: الترويسات والخلفيات الوقورة.
  static const Color mosqueDark = Color(0xFF0E3D28);

  /// ذهبي مطفي: التذهيب والفواصل والنجوم الثمانية.
  static const Color gold = Color(0xFFB08A3C);

  /// ذهبي غامق: نصوص وأيقونات ذهبية مقروءة على الورق.
  static const Color goldDark = Color(0xFF7A5A1E);

  /// أحمر طيني محدود: تنبيهات وقورة وعلامات قليلة.
  static const Color clay = Color(0xFFA34A2A);

  /// ضباب ذهبي فاتح: فواصل وخلفيات خفيفة وحدود هادئة.
  static const Color mist = Color(0xFFF0DFAE);
}
