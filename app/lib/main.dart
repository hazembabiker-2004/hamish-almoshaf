import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/app.dart';
import 'package:hamish_almushaf/core/diagnostics/crash_log.dart';
import 'package:hamish_almushaf/core/theme/appearance_controller.dart';

/// إقلاع متدرج آمن — 0.1.4 بعد انهيار إقلاع 0.1.3 على الجهاز.
///
/// أول إطار فوراً بلا انتظار أي قراءة محلية، وكل خطأ Dart
/// يمسكه حارس ويحفظ سببه محلياً ليظهر ببساطة في الفتح
/// التالي، وفتات مراحل الإقلاع تكتب عند كل مرحلة فإذا خرجت
/// العملية فجأة بلا رسالة عرفنا آخر مرحلة بلغتها. المظهر
/// يقرأ بالتوازي بمهلة ثانيتين وبديله «حسب النظام»، وبقية
/// التهيئات الخلفية (إشعارات وودجتات وقاعدة بذرة) مؤجلة في
/// الهيكل إلى ما بعد ظهور «اليوم» واستقرارها، كل واحدة
/// محروسة بمهلة وبديل فلا ينهار الإقلاع بسبب أي منها.
void main() {
  final CrashLog crashLog = CrashLog.shared;
  // 0.1.5: لا قراءة ملف قبل runApp تستطيع قتل الإقلاع؛ كل
  // سجل الانهيار محروس وبديله فارغ.
  PreviousCrash? previousCrash;
  try {
    previousCrash = crashLog.readPreviousCrash();
    crashLog.markStage(StartupStage.mainStarted);
  } on Object catch (_) {
    previousCrash = null;
  }

  FlutterError.onError = (FlutterErrorDetails details) {
    crashLog.recordError('واجهة', details.exception);
    FlutterError.presentError(details);
  };
  ui.PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    crashLog.recordError('نظام', error);
    return true;
  };
  ErrorWidget.builder = (FlutterErrorDetails details) {
    crashLog.recordError('واجهة', details.exception);
    return const _FriendlyErrorBox();
  };

  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      runApp(HamishApp(previousCrash: previousCrash));
      crashLog.markStage(StartupStage.firstFrame);
      unawaited(
        AppearanceController.shared
            .load()
            .timeout(const Duration(seconds: 2), onTimeout: () {})
            .catchError((Object _) {}),
      );
    },
    (Object error, StackTrace stack) {
      crashLog.recordError('إقلاع', error);
    },
  );
}

/// بديل هادئ لأي جزء واجهة تعذر بناؤه: جملة بسيطة بدل شاشة
/// الخطأ الحمراء أو خروج التطبيق، وبقية الشاشة تعمل حوله.
class _FriendlyErrorBox extends StatelessWidget {
  const _FriendlyErrorBox();

  @override
  Widget build(BuildContext context) {
    return const Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: Color(0xFFF7F0DC),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'تعذر عرض هذا الجزء الآن، وبقية التطبيق تعمل. '
              'أغلق التطبيق وافتحه من جديد.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 17,
                height: 1.7,
                color: Color(0xFF20302A),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
