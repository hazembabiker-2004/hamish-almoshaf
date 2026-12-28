import 'package:flutter/material.dart';
import 'package:hamish_almushaf/app.dart';
import 'package:hamish_almushaf/core/theme/appearance_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // اختيار المظهر المحفوظ يقرأ قبل أول إطار حتى يفتح التطبيق
  // بالمظهر الذي اختاره المستخدم مباشرة بلا وميض تبديل.
  await AppearanceController.shared.load();
  runApp(const HamishApp());
}
