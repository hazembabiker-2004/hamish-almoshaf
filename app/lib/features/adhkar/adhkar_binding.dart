/// ربط شاشة الأذكار بطبقة البيانات — نقطة التكييف الوحيدة.
///
/// الطبقة كما وجدت فعلاً عند اكتمالها بالتوازي:
/// `lib/core/data/adhkar/adhkar.dart` برميل يصدّر `AdhkarCategory`
/// بقيم morning وevening وafterPrayer وsleep وistighfar وruqyah
/// ولكل قيمة `nameAr`، و`Dhikr` بحقول id وcategory وtext وrepeat
/// وsource وgrade، و`AdhkarRepository()` يحمّل من أصل
/// و`byCategory(category)` يعيد `Future<List<Dhikr>>`.
library;

import 'package:hamish_almushaf/core/data/adhkar/adhkar.dart';

export 'package:hamish_almushaf/core/data/adhkar/adhkar.dart'
    show AdhkarCategory, AdhkarRepository, Dhikr;

/// إنشاء مستودع الأذكار الحقيقي مرة واحدة لعمر الهيكل.
AdhkarRepository createAdhkarRepository() => AdhkarRepository();

/// أذكار فئة واحدة من المستودع الحقيقي.
Future<List<Dhikr>> loadAdhkarCategory(
  AdhkarRepository repository,
  AdhkarCategory category,
) {
  return repository.byCategory(category);
}
