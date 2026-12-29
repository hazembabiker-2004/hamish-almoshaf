# قواعد R8 لإصدار «هامش المصحف» — تقليص مكتبات وموارد فقط، بلا حذف ميزة.
# قياس 2026-12-28: dex غير مقلّص 10,146,944 بايت خاماً (3,672,409 مضغوطاً)
# صار بعد R8 ‏2,402,416 خاماً (950,709 مضغوطاً)، فعاد APK اليدوي من
# 24,265,159 إلى نحو 21.27MB، تحت هدف 24.0MB بهامش مريح. لا تحذف أي ميزة:
# R8 يزيل فقط كود مكتبات وموارد لا يصل إليها أي مسار في التطبيق
# (appcompat/preference/recyclerview وأمثالها جاءت تبعيات عابرة).
#
# بلا تعمية أسماء عمداً: أسماء الكلاسات والأعضاء تبقى كما هي فلا ينكسر
# أي وصول بالاسم (JNI من libflutter، حزمة jni من Dart، ServiceLoader)،
# وتبقى آثار الأعطال مقروءة. التقليص والتحسين وحدهما يكفيان للهدف.
-dontobfuscate
-keepattributes Signature,InnerClasses,EnclosingMethod,*Annotation*
-keepattributes RuntimeVisibleAnnotations,RuntimeInvisibleAnnotations
-keepattributes SourceFile,LineNumberTable

# مكافئ قواعد AGP الافتراضية proguard-android-optimize.txt (يضيفها
# Gradle تلقائياً؛ البناء اليدوي يمرر هذا الملف وحده فتُكتب هنا صراحة).
# أهمها إبقاء حقول R: بلا ذلك لا يرى مقلّص الموارد ثوابت R.layout
# وR.drawable في الكود فيحذف تخطيطات الودجت الصغيرة/الكبيرة وأيقونة
# الإشعارات رغم بقاء ثوابتها في dex (ثبت بالفحص 2026-12-28).
-optimizations !code/simplification/arithmetic,!code/simplification/cast,!field/*,!class/merging/*
-optimizationpasses 5
-allowaccessmodification
-keepclassmembers class **.R$* {
    public static <fields>;
}
-keepclasseswithmembernames class * {
    native <methods>;
}
-keepclasseswithmembers class * {
    public <init>(android.content.Context, android.util.AttributeSet);
}
-keepclasseswithmembers class * {
    public <init>(android.content.Context, android.util.AttributeSet, int);
}
-keepclassmembers enum * {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}
-keepclassmembers class * implements android.os.Parcelable {
    public static final android.os.Parcelable$Creator CREATOR;
}
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}

# قواعد Flutter الرسمية (flutter_proguard_rules.pro في flutter_tools).
-dontwarn io.flutter.plugin.**
-dontwarn android.**
-if class * implements io.flutter.embedding.engine.plugins.FlutterPlugin
-keep,allowshrinking,allowobfuscation class <1>

# libflutter.so الأصلي ينادي هذه الكلاسات وأعضاءها بأسماء JNI.
-keep class io.flutter.embedding.engine.FlutterJNI { *; }
-keep class io.flutter.embedding.engine.FlutterEngine { *; }
-keep class io.flutter.embedding.engine.dart.DartExecutor { *; }
-keep class io.flutter.view.TextureRegistry { *; }
-keep class io.flutter.plugin.platform.PlatformViewsController { *; }

# حزمة jni: libdartjni وكود Dart يصلان إليها بـJNI والانعكاس بالاسم.
-keep class com.github.dart_lang.jni.** { *; }

# مسجّل الإضافات تناديه طبقة التضمين انعكاسياً.
-keep class io.flutter.plugins.GeneratedPluginRegistrant { *; }

# مزوّدو ServiceLoader المسمّون في META-INF/services يجب بقاء أسمائهم.
-keep class kotlinx.coroutines.android.** { *; }

# كود protobuf المولّد في DataStore Preferences يستعمل الانعكاس.
-keep class androidx.datastore.preferences.protobuf.** { *; }

# مكتبات uses-library اختيارية (required=false): امتدادات النافذة وsidecar
# غير موجودة في الحزمة عمداً ويتحقق الكود من وجودها وقت التشغيل.
-dontwarn androidx.window.extensions.**
-dontwarn androidx.window.sidecar.**

# Firebase Cloud Messaging (يدخل فقط مع google-services.json محلياً):
# المكوّنات تكتشف بالانعكاس من meta-data في المانيفست
# (ComponentDiscoveryService) ومزوّد التهيئة وخدمة الرسائل
# ومستقبل IID تناديها Play services بالاسم، فتبقى كلها.
-keep class com.google.firebase.provider.FirebaseInitProvider { *; }
-keep class com.google.firebase.FirebaseApp { *; }
-keep class com.google.firebase.messaging.FirebaseMessaging { *; }
-keep class * implements com.google.firebase.components.ComponentRegistrar { *; }
-keep class com.google.firebase.messaging.FirebaseMessagingService { *; }
-keep class com.google.firebase.iid.FirebaseInstanceIdReceiver { *; }
-keep class app.hamishalmushaf.quran.push.HamishPushService { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**
-dontwarn com.google.android.datatransport.**
