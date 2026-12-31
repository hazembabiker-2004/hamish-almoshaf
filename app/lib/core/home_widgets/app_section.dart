/// قسم فتح التطبيق من نقر ودجت الشاشة الرئيسية: قيمة extra
/// باسم hamish_section في Intent، يقرؤها MainActivity ويمررها
/// عبر قناة الودجتات، فيوجهها الهيكل إلى بابها. القيم حرفياً
/// كما في مقدمي الودجتات السبعة في Kotlin.
library;

import 'package:flutter/services.dart';

/// أبواب الفتح من الودجتات السبعة.
enum AppSection {
  prayer('prayer'),
  mushaf('mushaf'),
  adhkar('adhkar'),
  reciters('reciters'),
  ayah('ayah'),
  qibla('qibla'),
  ramadan('ramadan'),
  lectures('lectures');

  const AppSection(this.id);

  /// القيمة حرفياً في extra ‏hamish_section.
  final String id;

  /// القسم من قيمته، وفارغ إن لم تعرف فلا توجيه خاطئ.
  static AppSection? fromId(Object? id) {
    for (final AppSection section in values) {
      if (section.id == id) {
        return section;
      }
    }
    return null;
  }

  /// باب الهيكل السفلي الذي يفتحه القسم: اليوم 0، المصحف 1،
  /// القراء 2، الأذكار 3، المواقيت والقبلة 4. آية اليوم تفتح
  /// باب المصحف عند موضعها، والورد يفتح المصحف عند آخر موضع،
  /// ورمضان يفتح باب اليوم حيث بطاقة وضع رمضان وشاشته.
  int get doorIndex => switch (this) {
        AppSection.ramadan => 0,
        AppSection.mushaf || AppSection.ayah => 1,
        AppSection.reciters => 2,
        AppSection.adhkar => 3,
        AppSection.prayer || AppSection.qibla => 4,
        // المحاضرات تفتح فوق باب اليوم من الهيكل نفسه.
        AppSection.lectures => 0,
      };
}

/// قناة الودجتات الأصلية في MainActivity: كتابة بيانات الودجتات
/// وبث تحديثها، وقسم الفتح الابتدائي ومن نقر لاحق والتطبيق حي.
abstract final class HomeWidgetsChannel {
  static const String name = 'app.hamishalmushaf.quran/widgets';
}

/// مستقبل قسم الفتح في Dart: يقرأ القسم الابتدائي مرة، ويستمع
/// لنقر ودجت لاحق والتطبيق حي عبر onSection فيعيد true عند
/// استلامه فيمسحه الأصلي من عنده.
final class AppSectionReceiver {
  AppSectionReceiver({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(HomeWidgetsChannel.name);

  final MethodChannel _channel;

  /// القسم الذي فتح به التطبيق من ودجت، وفارغ عند الفتح العادي
  /// أو غياب القناة في هذا البناء؛ يستهلك مرة واحدة في الأصلي.
  Future<AppSection?> initialSection() async {
    try {
      final String? id =
          await _channel.invokeMethod<String>('getInitialSection');
      return AppSection.fromId(id);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// الاستماع لنقر ودجت والتطبيق حي؛ [onSection] يعيد هل عولج
  /// القسم فعلاً. إلغاء الاستماع بـ[stopListening].
  void listen(bool Function(AppSection section) onSection) {
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method != 'onSection') {
        return null;
      }
      final AppSection? section = AppSection.fromId(call.arguments);
      if (section == null) {
        return false;
      }
      return onSection(section);
    });
  }

  void stopListening() {
    _channel.setMethodCallHandler(null);
  }
}
