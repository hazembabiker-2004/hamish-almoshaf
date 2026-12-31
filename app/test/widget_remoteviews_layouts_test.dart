/// عقد تحميل الودجتات على الشاشة الرئيسية الحقيقي،
/// لا المعاينة: القصاصة تطبق في عملية المشغّل
/// (Samsung وغيره)، فأي عنصر أو سمة أو مورد أو فعل
/// خارج ما يدعمه RemoteViews فعلاً ينهار بتطبيق
/// القصاصة كلها ويعرض «Can't load widget»، بينما
/// معاينة التطبيق وpreviewLayout لا تشغلان أفعال
/// المزود فتبدوان سليمتين. وقع هذا فعلاً في 0.2.6:
/// `setTextAppearance` انعكاساً بلا
/// `@RemotableViewMethod`.
///
/// لذلك هذا الفحص قائمة بيضاء صارمة يمسح كل
/// تخطيطات `widget_*.xml` (بما فيها نسخ عائلات
/// الخط) وكل كود الودجتات الأصلي، ويرفض أي شيء
/// خارجها: عناصر، سمات، موارد رسم (لا vector ولا
/// backgroundTint؛ الأيقونات PNG والخلفيات
/// shape/layer-list فقط)، خطوط التخطيط، وأفعال
/// RemoteViews (الانعكاس الوحيد المسموح
/// `setBackgroundResource` الموسوم
/// `@RemotableViewMethod` في View).
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

/// بلا تعليقات: التوثيق يسمي الممنوع ليحذر منه،
/// والفحص على الكود المنفذ وحده.
String _stripXmlComments(String xml) =>
    xml.replaceAll(RegExp('<!--.*?-->', dotAll: true), '');

String _stripKotlinComments(String code) => code
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .replaceAll(RegExp(r'//[^\n]*'), '');

const String _layoutDir = 'android/app/src/main/res/layout';
const String _drawableDir = 'android/app/src/main/res/drawable';
const String _drawableNodpiDir = 'android/app/src/main/res/drawable-nodpi';
const String _widgetsDir =
    'android/app/src/main/kotlin/app/hamishalmushaf/quran/widgets';

const List<String> _widgets = <String>[
  'prayer',
  'prayer_card',
  'prayer_glass',
  'wird',
  'dhikr',
  'recitation',
  'ayah',
  'qibla',
  'ramadan',
];

const List<String> _sizes = <String>['small', 'medium', 'large'];

/// عائلة الأساس plex، ونسخة مولدة لكل عائلة أخرى.
const Map<String, String> _familyFonts = <String, String>{
  'plex': '@font/ibm_plex_sans_arabic_bold',
  'amiri': '@font/amiri_bold',
  'ruqaa': '@font/aref_ruqaa',
};

/// النصوص الخاضعة لاختيار عائلة الخط من الإعدادات.
const Set<String> _familyTextIds = <String>{
  'widget_title',
  'widget_primary',
  'widget_secondary',
  'widget_tertiary',
  'widget_footer',
  'widget_action',
  // داوم الورد: سلسلة وحلقات أسبوع بخط العائلة نفسه.
  'widget_wird_streak',
  'widget_wird_day_1',
  'widget_wird_day_2',
  'widget_wird_day_3',
  'widget_wird_day_4',
  'widget_wird_day_5',
  'widget_wird_day_6',
  'widget_wird_day_7',
};

/// العناصر المستعملة فعلاً، وكلها مدعومة رسمياً
/// في RemoteViews. القائمة أضيق من الرسمية عمداً:
/// عنصر جديد يحتاج إثبات دعم وإضافة واعية هنا.
const Set<String> _supportedElements = <String>{
  'LinearLayout',
  // FrameLayout مدعوم رسمياً في RemoteViews، ويستعمل
  // وحده لتراكب الوقت الكبير فوق صورة بطاقة المسجد.
  'FrameLayout',
  'TextView',
  'ImageView',
  'ProgressBar',
};

/// السمات المستعملة فعلاً في التخطيطات. أي سمة
/// خارجها (backgroundTint وtint وsrcCompat
/// وforeground وelevation وautoSize...) مرفوضة
/// حتى تثبت سلامتها في عملية مشغّل حقيقي.
const Set<String> _supportedAttributes = <String>{
  'xmlns:android',
  'style',
  'android:id',
  'android:layout_width',
  'android:layout_height',
  'android:layout_weight',
  'android:layout_gravity',
  'android:layout_marginTop',
  'android:layout_marginBottom',
  'android:layout_marginStart',
  'android:layoutDirection',
  'android:orientation',
  'android:gravity',
  'android:padding',
  'android:paddingTop',
  'android:paddingBottom',
  'android:paddingLeft',
  'android:paddingRight',
  'android:minHeight',
  'android:background',
  'android:src',
  'android:scaleType',
  'android:contentDescription',
  'android:text',
  'android:textColor',
  'android:textSize',
  'android:textStyle',
  'android:fontFamily',
  'android:ellipsize',
  'android:maxLines',
  'android:includeFontPadding',
  'android:lineSpacingMultiplier',
  'android:visibility',
  'android:max',
  'android:progress',
};

/// عناصر موارد الرسم الخلفية المسموحة: shape
/// وlayer-list بسيطان فقط، لا vector ولا ripple
/// ولا selector ولا inset ولا bitmap.
const Set<String> _supportedDrawableElements = <String>{
  'layer-list',
  'item',
  'shape',
  'corners',
  'solid',
  'stroke',
  'gradient',
  'size',
};

/// أفعال RemoteViews الرسمية المستعملة فعلاً.
/// أي فعل انعكاسي آخر (setFloat وsetBoolean
/// وsetString وsetUri وsetBitmap وsetBundle
/// وsetCharSequence وsetColorStateList...) مرفوض،
/// وsetInt لا يقبل إلا setBackgroundResource.
const Set<String> _supportedActions = <String>{
  'setTextViewText',
  'setTextViewTextSize',
  'setTextColor',
  'setViewVisibility',
  'setOnClickPendingIntent',
  'setProgressBar',
  'setImageViewBitmap',
  'setImageViewResource',
  'setContentDescription',
  'setInt',
};

List<String> _layoutPaths() {
  final List<String> paths = Directory(_layoutDir)
      .listSync()
      .whereType<File>()
      .map((File file) => file.path)
      .where((String path) => path.split('/').last.startsWith('widget_'))
      .toList()
    ..sort();
  return paths;
}

String _baseLayout(String widget, String size) =>
    '$_layoutDir/widget_${widget}_$size.xml';

void main() {
  test('كل تخطيطات الودجتات بعناصر وسمات مدعومة فقط', () {
    final List<String> paths = _layoutPaths();
    // ٩ ودجتات × ٣ مقاسات × ٣ عائلات خط + احتياطية.
    expect(paths.length, 82, reason: paths.join('\n'));
    for (final String path in paths) {
      final String layout = _stripXmlComments(_read(path));
      for (final RegExpMatch match
          in RegExp('<([A-Za-z][A-Za-z0-9._]*)').allMatches(layout)) {
        expect(
          _supportedElements,
          contains(match.group(1)),
          reason: '$path: <${match.group(1)}> غير مدعوم في RemoteViews '
              "وسيظهر «Can't load widget»",
        );
      }
      for (final RegExpMatch match
          in RegExp('([A-Za-z]+(?::[A-Za-z_]+)?)="').allMatches(layout)) {
        final String attribute = match.group(1)!;
        if (attribute == 'version' || attribute == 'encoding') continue;
        expect(
          _supportedAttributes,
          contains(attribute),
          reason: '$path: السمة $attribute خارج القائمة البيضاء',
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
      // ProgressBar مدعوم رسمياً، لكن بأسلوب النظام
      // الأفقي وحده وفي ودجتي التلاوة وداوم الورد وحدهما.
      final int progressBars = '<ProgressBar'.allMatches(layout).length;
      if (path.contains('widget_recitation_') ||
          path.contains('widget_wird_')) {
        expect(progressBars, 1, reason: path);
        expect(
          layout,
          contains('style="?android:attr/progressBarStyleHorizontal"'),
          reason: path,
        );
      } else {
        expect(progressBars, 0, reason: path);
      }
    }
  });

  test('موارد الرسم: أيقونات PNG وخلفيات shape فقط، لا vector', () {
    final Set<String> referenced = <String>{};
    for (final String path in _layoutPaths()) {
      final String layout = _stripXmlComments(_read(path));
      for (final RegExpMatch match
          in RegExp('@drawable/([A-Za-z0-9_]+)').allMatches(layout)) {
        referenced.add(match.group(1)!);
      }
      // مصدر الصورة PNG دائماً، لا vector كخلفية
      // ولا كمصدر.
      for (final RegExpMatch match
          in RegExp('android:src="@drawable/([A-Za-z0-9_]+)"')
              .allMatches(layout)) {
        expect(
          File('$_drawableNodpiDir/${match.group(1)}.png').existsSync(),
          isTrue,
          reason: '$path: src ${match.group(1)} ليس PNG في drawable-nodpi',
        );
      }
    }
    // خلفيات الأسلوب واللون تصل بانعكاس
    // setBackgroundResource، فتدخل الفحص أيضاً.
    final String appearance =
        _stripKotlinComments(_read('$_widgetsDir/HamishWidgetAppearance.kt'));
    for (final RegExpMatch match
        in RegExp(r'R\.drawable\.([A-Za-z0-9_]+)').allMatches(appearance)) {
      referenced.add(match.group(1)!);
    }
    expect(referenced, isNotEmpty);
    for (final String name in referenced) {
      final File png = File('$_drawableNodpiDir/$name.png');
      final File xml = File('$_drawableDir/$name.xml');
      expect(
        png.existsSync() ^ xml.existsSync(),
        isTrue,
        reason: '$name: مورد رسم واحد بالضبط (PNG أو XML)',
      );
      if (png.existsSync()) {
        // توقيع PNG الحقيقي، لا ملف متنكر.
        expect(
          png.readAsBytesSync().take(8).toList(),
          <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A],
          reason: name,
        );
      } else {
        final String drawable = _stripXmlComments(xml.readAsStringSync());
        for (final RegExpMatch match
            in RegExp('<([A-Za-z][A-Za-z0-9._-]*)').allMatches(drawable)) {
          expect(
            _supportedDrawableElements,
            contains(match.group(1)),
            reason: '$name.xml: <${match.group(1)}> خارج القائمة البيضاء '
                '(vector مرفوض في الودجتات)',
          );
        }
      }
    }
  });

  test('عائلة الخط في التخطيطات المولدة، بلا أي انعكاس', () {
    for (final String widget in _widgets) {
      for (final String size in _sizes) {
        final String base = _stripXmlComments(_read(_baseLayout(widget, size)));
        for (final MapEntry<String, String> family in _familyFonts.entries) {
          final String path = family.key == 'plex'
              ? _baseLayout(widget, size)
              : '$_layoutDir/widget_${widget}_${size}_${family.key}.xml';
          final String layout = _stripXmlComments(_read(path));
          // النسخة لا تختلف عن الأساس إلا في
          // fontFamily: لا انحراف صامت بين العائلات.
          String withoutFonts(String xml) => xml
              .replaceAll(
                RegExp('android:fontFamily="[^"]+"'),
                'android:fontFamily="X"',
              )
              // سطر تعليق التوليد في النسخ وحدها.
              .replaceAll(RegExp(r'\n\s*\n'), '\n');
          expect(withoutFonts(layout), withoutFonts(base), reason: path);
          for (final RegExpMatch match
              in RegExp(r'<TextView\b.*?(?:/>|>)', dotAll: true)
                  .allMatches(layout)) {
            final String tag = match.group(0)!;
            final String id = RegExp(r'android:id="@\+id/([^"]+)"')
                .firstMatch(tag)!
                .group(1)!;
            final String font = RegExp('android:fontFamily="([^"]+)"')
                .firstMatch(tag)!
                .group(1)!;
            final String expected = _familyTextIds.contains(id)
                ? family.value
                : id == 'widget_app_name'
                    ? _familyFonts['ruqaa']!
                    : _familyFonts['amiri']!;
            expect(font, expected, reason: '$path: $id');
          }
        }
      }
    }
    // المزود يختار تخطيط العائلة، والخريطة كاملة:
    // كل نسخة مولدة تصل من layoutForFamily.
    final String provider =
        _stripKotlinComments(_read('$_widgetsDir/HamishWidgetProvider.kt'));
    expect(provider, contains('layoutForFamily('));
    expect(provider, contains('fontChoice(prefs, appWidgetId).family'));
    final String appearance =
        _stripKotlinComments(_read('$_widgetsDir/HamishWidgetAppearance.kt'));
    for (final String widget in _widgets) {
      for (final String size in _sizes) {
        for (final String family in <String>['amiri', 'ruqaa']) {
          expect(
            appearance,
            contains(
              'R.layout.widget_${widget}_$size -> '
              'R.layout.widget_${widget}_${size}_$family',
            ),
            reason: '$widget/$size/$family',
          );
        }
      }
    }
  });

  test('أفعال RemoteViews قائمة بيضاء، وانعكاس واحد مضمون فقط', () {
    final List<File> sources = Directory(_widgetsDir)
        .listSync()
        .whereType<File>()
        .where((File file) => file.path.endsWith('.kt'))
        .toList();
    expect(sources.length, greaterThanOrEqualTo(10));
    int backgroundReflections = 0;
    for (final File file in sources) {
      final String code = _stripKotlinComments(file.readAsStringSync());
      // أفعال على مستقبل views صراحة.
      for (final RegExpMatch match
          in RegExp(r'\bviews\.([A-Za-z0-9_]+)\s*\(').allMatches(code)) {
        expect(
          _supportedActions,
          contains(match.group(1)),
          reason: '${file.path}: views.${match.group(1)} خارج القائمة '
              'البيضاء',
        );
      }
      // أفعال عارية داخل apply على RemoteViews
      // وbindOptional في المزود الأساسي.
      if (file.path.endsWith('HamishWidgetProvider.kt')) {
        for (final RegExpMatch match in RegExp(
          r'^\s+(set[A-Za-z0-9_]+)\s*\(',
          multiLine: true,
        ).allMatches(code)) {
          expect(
            _supportedActions,
            contains(match.group(1)),
            reason: '${file.path}: ${match.group(1)} خارج القائمة البيضاء',
          );
        }
      }
      // الانعكاس الوحيد المسموح، باسمه الحرفي.
      for (final RegExpMatch match in RegExp(
        r'\.setInt\s*\(\s*[^,]+,\s*"([^"]+)"',
        dotAll: true,
      ).allMatches(code)) {
        expect(
          match.group(1),
          'setBackgroundResource',
          reason: '${file.path}: انعكاس ${match.group(1)} غير مضمون '
              '@RemotableViewMethod وينهار في المشغّل',
        );
        backgroundReflections++;
      }
      // لا عودة لسبب عطل 0.2.6 ولا لأقاربه.
      for (final String forbidden in <String>[
        'setTextAppearance',
        'setFloat(',
        'setBoolean(',
        'setString(',
        'setUri(',
        'setBitmap(',
        'setBundle(',
        'setCharSequence(',
        'setColorStateList(',
        'R.style.WidgetFont',
      ]) {
        expect(
          code,
          isNot(contains(forbidden)),
          reason: '${file.path}: $forbidden ممنوع في الودجتات',
        );
      }
    }
    // خلفية الأسلوب وزر اللون وحلقة يوم داوم الورد وحدها.
    expect(backgroundReflections, 3);
  });

  test('لا فعل على معرّف غائب، والاحتياطية والتحديث مضمونان', () {
    final String provider = _read('$_widgetsDir/HamishWidgetProvider.kt');
    final String appearance = _read('$_widgetsDir/HamishWidgetAppearance.kt');
    // حضور المعرّفات يحسب بحسب المقاس والودجت قبل أي فعل.
    expect(appearance, contains('fun presentIds('));
    expect(provider, contains('presentIds(size, layoutKind)'));
    // الاحتياطية تخطيط مستقل بأبسط العناصر: بلا
    // خطوط ولا رسوم ولا صور ولا تقدم.
    expect(provider, contains('R.layout.widget_fallback'));
    expect(
      provider,
      isNot(contains('layoutFor(HamishWidgetSize.MEDIUM)')),
    );
    final String fallback =
        _stripXmlComments(_read('$_layoutDir/widget_fallback.xml'));
    expect(fallback, isNot(contains('fontFamily')));
    expect(fallback, isNot(contains('@drawable/')));
    expect(fallback, isNot(contains('<ImageView')));
    expect(fallback, isNot(contains('<ProgressBar')));
    // التحديث التلقائي باقٍ: فترة النظام في كل
    // تعريف، ومنبه الحدّ في المزود، والآية
    // الجارية في ودجت التلاوة.
    for (final String widget in _widgets) {
      final String info = _stripXmlComments(
        _read('android/app/src/main/res/xml/widget_${widget}_info.xml'),
      );
      expect(info, contains('android:updatePeriodMillis="1800000"'),
          reason: widget);
    }
    expect(provider, contains('WidgetUpdateScheduler.schedule'));
    final String widgets = _read('$_widgetsDir/HamishWidgets.kt');
    expect(widgets, contains('bindLiveFollow('));
    expect(widgets, contains('R.id.widget_follow_text'));
    expect(widgets, contains('R.drawable.widget_ic_audio_play'));
    expect(widgets, contains('R.drawable.widget_ic_audio_pause'));
  });

  test('بطاقتا الصلاة القادمة: تحجيم حر وتحديث تلقائي وتصميم ثابت', () {
    // تعريفا الودجتين: تحجيم أفقي وعمودي بلا حد أقصى
    // مثبت (لا maxResize) فلا تتوقفان إن تغير حجمهما في
    // الهاتف، وفترة تحديث النظام، وبلا شاشة إعداد تبدل
    // تصميمهما الثابت.
    for (final String widget in <String>['prayer_card', 'prayer_glass']) {
      final String info = _stripXmlComments(
        _read('android/app/src/main/res/xml/widget_${widget}_info.xml'),
      );
      expect(info, contains('android:resizeMode="horizontal|vertical"'),
          reason: widget);
      expect(info, isNot(contains('maxResize')), reason: widget);
      expect(info, contains('android:minResizeWidth="40dp"'), reason: widget);
      expect(info, contains('android:minResizeHeight="40dp"'), reason: widget);
      expect(info, contains('android:updatePeriodMillis="1800000"'),
          reason: widget);
      expect(info, isNot(contains('android:configure')), reason: widget);
    }
    // مسجلتان في المانيفست، وفي جدولة التحديث التلقائي
    // وبث كتابة البيانات وطلب الإضافة المباشرة.
    final String manifest = _read('android/app/src/main/AndroidManifest.xml');
    expect(manifest, contains('.widgets.PrayerCardWidgetProvider'));
    expect(manifest, contains('.widgets.PrayerGlassWidgetProvider'));
    final String scheduler = _read('$_widgetsDir/WidgetUpdateScheduler.kt');
    expect(scheduler, contains('PrayerCardWidgetProvider::class.java'));
    expect(scheduler, contains('PrayerGlassWidgetProvider::class.java'));
    final String mainActivity = _read(
      'android/app/src/main/kotlin/app/hamishalmushaf/quran/MainActivity.kt',
    );
    expect(mainActivity, contains('"prayer_card"'));
    expect(mainActivity, contains('"prayer_glass"'));
    // التصميم ثابت: الأساس يتخطى أسلوب الودجتات العام
    // للودجتين وحدهما، والخط العام يصلهما.
    final String provider = _read('$_widgetsDir/HamishWidgetProvider.kt');
    expect(provider, contains('if (!dedicatedDesign)'));
    expect(provider, contains('layoutKind'));
    final String nextPrayer = _read('$_widgetsDir/NextPrayerWidgets.kt');
    expect(nextPrayer, contains('override val dedicatedDesign = true'));
    expect(nextPrayer, contains('prayer_next_at_epoch_millis'));
    expect(nextPrayer, contains('dynamicPrayerRemaining(prefs)'));
    // صورة المسجد PNG حقيقية في drawable-nodpi ومصدرها
    // تخطيطات البطاقة وحدها بخاصية centerCrop.
    final File mosque = File('$_drawableNodpiDir/widget_mosque_card.png');
    expect(mosque.existsSync(), isTrue);
    expect(
      mosque.readAsBytesSync().take(8).toList(),
      <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A],
    );
    for (final String size in _sizes) {
      final String layout = _read(_baseLayout('prayer_card', size));
      expect(layout, contains('android:src="@drawable/widget_mosque_card"'),
          reason: size);
      expect(layout, contains('android:scaleType="centerCrop"'), reason: size);
      expect(layout, contains('<FrameLayout'), reason: size);
    }
  });
}
