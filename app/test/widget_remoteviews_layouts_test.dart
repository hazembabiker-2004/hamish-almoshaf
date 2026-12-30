/// عقد تحميل الودجتات على الشاشة الرئيسية: RemoteViews
/// لا يدعم إلا قائمة عناصر مغلقة، وأي عنصر خارجها
/// (كـ`<View>` العادي) يجعل المشغّل يعرض
/// «Can't load widget» بدل الودجت كله، في كل مقاس
/// وبيانات فارغة أو ممتلئة. اختبار مصدر لأن التخطيطات
/// XML أصلية والمنطق Kotlin.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

/// العناصر التي يدعمها RemoteViews رسمياً.
const Set<String> _supported = <String>{
  'FrameLayout',
  'LinearLayout',
  'RelativeLayout',
  'GridLayout',
  'TextView',
  'ImageView',
  'ImageButton',
  'Button',
  'Chronometer',
  'ProgressBar',
  'AnalogClock',
  'ViewFlipper',
  'ListView',
  'GridView',
  'StackView',
  'AdapterViewFlipper',
};

const List<String> _widgets = <String>[
  'prayer',
  'wird',
  'dhikr',
  'recitation',
  'ayah',
  'qibla',
  'ramadan',
];

const List<String> _sizes = <String>['small', 'medium', 'large'];

void main() {
  test('كل تخطيطات الودجتات بعناصر RemoteViews مدعومة فقط', () {
    final List<String> files = <String>[
      for (final String widget in _widgets)
        for (final String size in _sizes)
          'android/app/src/main/res/layout/widget_${widget}_$size.xml',
      'android/app/src/main/res/layout/widget_fallback.xml',
    ];
    expect(files.length, 22);
    for (final String path in files) {
      final String layout = _read(path);
      final Iterable<String> tags = RegExp('<([A-Za-z][A-Za-z0-9._]*)')
          .allMatches(layout)
          .map((RegExpMatch match) => match.group(1)!);
      for (final String tag in tags) {
        expect(
          _supported,
          contains(tag),
          reason: '$path: <$tag> غير مدعوم في RemoteViews '
              "وسيظهر «Can't load widget»",
        );
      }
      // المعرّفات التي يربطها الأساس في كل قصاصة.
      for (final String id in <String>[
        'widget_root',
        'widget_primary',
        'widget_secondary',
      ]) {
        expect(layout, contains('@+id/$id'), reason: '$path: $id');
      }
    }
  });

  test('لا فعل على معرّف غائب، والاحتياطية تخطيط مستقل بسيط', () {
    const String dir =
        'android/app/src/main/kotlin/app/hamishalmushaf/quran/widgets';
    final String provider = _read('$dir/HamishWidgetProvider.kt');
    final String appearance = _read('$dir/HamishWidgetAppearance.kt');
    // حضور المعرّفات يحسب بحسب المقاس والودجت قبل أي فعل.
    expect(appearance, contains('fun presentIds('));
    expect(provider, contains('presentIds(size, section)'));
    // الاحتياطية لا تعيد استعمال تخطيط الودجت نفسه.
    expect(provider, contains('R.layout.widget_fallback'));
    expect(
      provider,
      isNot(contains('layoutFor(HamishWidgetSize.MEDIUM)')),
    );
  });
}
