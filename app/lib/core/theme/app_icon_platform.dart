import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';

/// عقد أيقونة التطبيق البديلة على أندرويد: عند تغيير لون
/// التطبيق من الإعدادات تتبدل أيقونة الهاتف معه حيث يمكن.
///
/// العقد للجانب الأصلي (Kotlin وAndroidManifest خارج حدود
/// الثيم والإعدادات، ينفذه المنسّق):
/// - قناة [channelName]، وطريقة [methodSetIcon] بوسيطة واحدة
///   `{'choice': 'paper'|'mist'|'mosque'|'ink'}`، وترد `true`
///   عند التبديل و`false` عند التعذر، ولا ترمي خطأ للمستخدم.
/// - في المانيفست: النشاط الأصلي `.MainActivity` بأيقونة
///   «ورق المصحف» الحالية، وثلاثة `activity-alias` بأسماء
///   [AppColorChoice.androidIconAlias] (`.MainActivityMist`
///   و`.MainActivityMosque` و`.MainActivityInk`) كلٌّ بأيقونة
///   ملوّنة بلون بطاقة المشاركة نفسه (خلفية وإطار ونجمة)،
///   وهدفها `.MainActivity`، و`android:enabled="false"` ابتداءً
///   إلا الأصلي، وكلها بفلتر MAIN/LAUNCHER نفسه.
/// - التبديل بـ`PackageManager.setComponentEnabledSetting`
///   بـ`DONT_KILL_APP`: يفعّل مكوّن اللون المختار ويعطّل
///   البقية، فتبقى أيقونة واحدة في المشغّل. بعض المشغّلات
///   تؤخر ظهور الأيقونة الجديدة أو تبقي القديمة حتى إعادة
///   تشغيلها؛ هذا حدّ أندرويد لا خطأ في التطبيق، ولذلك تشرحه
///   الإعدادات للمستخدم بلا وعد فوري مطلق.
/// - على غير أندرويد أو قبل تنفيذ الجانب الأصلي ترد القناة
///   غائبة، فيبقى لون التطبيق متبدلاً والأيقونة كما هي،
///   ويعرف قسم المظهر ذلك من نتيجة [apply] فيقوله بصدق.
abstract final class AppIconChannel {
  /// اسم قناة الأيقونة البديلة.
  static const String channelName = 'app.hamishalmushaf.quran/app_icon';

  /// طريقة تبديل الأيقونة إلى لون التطبيق المختار.
  static const String methodSetIcon = 'setIcon';
}

/// بوابة تبديل أيقونة الهاتف مع لون التطبيق؛ تحقن في
/// الاختبارات ببوابة وهمية.
abstract interface class AppIconGateway {
  /// محاولة جعل أيقونة الهاتف بلون [choice]؛ `true` إن
  /// بدّلها النظام فعلاً، و`false` إن تعذر لأي سبب.
  Future<bool> apply(AppColorChoice choice);
}

/// بوابة القناة الحقيقية: غياب الجانب الأصلي أو أي خطأ منه
/// يعني `false` بهدوء، فلا يتعطل تغيير اللون نفسه أبداً.
final class MethodChannelAppIconGateway implements AppIconGateway {
  MethodChannelAppIconGateway({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(AppIconChannel.channelName);

  final MethodChannel _channel;

  @override
  Future<bool> apply(AppColorChoice choice) async {
    try {
      final bool? applied = await _channel.invokeMethod<bool>(
        AppIconChannel.methodSetIcon,
        <String, String>{'choice': choice.id},
      );
      return applied ?? false;
    } on Object {
      return false;
    }
  }
}
