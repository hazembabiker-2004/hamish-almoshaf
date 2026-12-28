import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/app.dart';
import 'package:hamish_almushaf/core/theme/appearance_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // أول إطار فوراً: لا انتظار لأي قراءة محلية قبل فتح التطبيق،
  // فلا تعليق إقلاع مهما تأخرت التفضيلات. اختيار المظهر يقرأ
  // بالتوازي ويطبق فور وصوله، ومهلة قصوى تحسمه.
  runApp(const HamishApp());
  unawaited(
    AppearanceController.shared
        .load()
        .timeout(const Duration(seconds: 2), onTimeout: () {}),
  );
}
