/// أخطاء طبقة البيانات مكتوبة النوع — TANZIL_SLICE.md §9.2.
///
/// الواجهة تترجم كل نوع رسالة عربية وزر إعادة محاولة. الرسائل هنا
/// للمطور والسجل فقط: طبقة البيانات محلية بالكامل.
sealed class HamishDataException implements Exception {
  const HamishDataException(this.message, {this.cause});

  /// وصف تقني موجز لسبب الفشل.
  final String message;

  /// الخطأ الأصلي إن وجد، للتشخيص فقط.
  final Object? cause;

  String get _typeName => switch (this) {
        SeedCorruptException() => 'SeedCorruptException',
        SeedVersionException() => 'SeedVersionException',
        UserDbException() => 'UserDbException',
      };

  @override
  String toString() => '$_typeName: $message';
}

/// أصل البذرة أو القاعدة المستخرجة تالفة أو بصمتها مختلفة، وبقيت
/// كذلك بعد إعادة استخراج واحدة.
final class SeedCorruptException extends HamishDataException {
  const SeedCorruptException(super.message, {super.cause});
}

/// إصدار مخطط قاعدة البذرة أو معرف تطبيقها لا يطابق المثبت.
final class SeedVersionException extends HamishDataException {
  const SeedVersionException(super.message, {super.cause});
}

/// فشل في قاعدة المستخدم المنفصلة: فتح أو كتابة أو هجرة. بيانات
/// المستخدم لا تحذف عند الفشل أبداً.
final class UserDbException extends HamishDataException {
  const UserDbException(super.message, {super.cause});
}
