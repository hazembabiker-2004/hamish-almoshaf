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
/// backgroundTint؛ الأيقونات PNG وألواح الصور
/// واللوحات المائلة 9-patch PNG والخلفيات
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
  'date',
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
  'cairo': '@font/cairo_extrabold',
  'tajawal': '@font/tajawal_bold',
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
  'widget_dense_1',
  // صف مواقيت الودجت الداكنة بخط العائلة نفسه.
  'widget_prayer_name_1', 'widget_prayer_name_2', 'widget_prayer_name_3',
  'widget_prayer_name_4', 'widget_prayer_name_5', 'widget_prayer_name_6',
  'widget_prayer_time_1', 'widget_prayer_time_2', 'widget_prayer_time_3',
  'widget_prayer_time_4', 'widget_prayer_time_5', 'widget_prayer_time_6',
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
  // وحده لتراكب البطل الكبير فوق صورة الحرم المائلة.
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
    // ١٠ ودجتات × ٣ مقاسات × ٥ عائلات خط + احتياطية.
    expect(paths.length, 152, reason: paths.join('\n'));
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
      // المعرّفات التي يربطها الأساس في كل قصاصة،
      // وقصاصة الصورة الواحدة بمعرّفاتها وحدها.
      final List<String> requiredIds = (path.endsWith('widget_bitmap.xml') ||
              path.contains('widget_preview_'))
          ? <String>[
              'widget_root',
              'widget_bitmap_image',
              if (path.endsWith('widget_bitmap.xml')) ...<String>[
                'widget_zone_left',
                'widget_zone_center',
                'widget_zone_right',
              ],
            ]
          : <String>[
              'widget_root',
              'widget_primary',
              'widget_secondary',
            ];
      for (final String id in requiredIds) {
        expect(layout, contains('@+id/$id'), reason: '$path: $id');
      }
      // ProgressBar مدعوم رسمياً، لكن بأسلوب النظام
      // الأفقي وحده، وفي كل ودجت له نسبة صادقة:
      // الكل إلا آية اليوم.
      final int progressBars = '<ProgressBar'.allMatches(layout).length;
      final bool hasProgress = <String>[
            'widget_prayer_',
            'widget_wird_',
            'widget_recitation_',
            'widget_qibla_',
            'widget_ramadan_',
          ].any(path.contains) &&
          !path.contains('widget_prayer_card_') &&
          !path.contains('widget_prayer_glass_');
      if (hasProgress) {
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

  test('موارد الرسم: PNG و9-patch مائل وshape فقط، لا vector', () {
    final Set<String> referenced = <String>{};
    for (final String path in _layoutPaths()) {
      final String layout = _stripXmlComments(_read(path));
      for (final RegExpMatch match
          in RegExp('@drawable/([A-Za-z0-9_]+)').allMatches(layout)) {
        referenced.add(match.group(1)!);
      }
      // مصدر الصورة PNG أو لوح 9-patch PNG مائل
      // الحافة دائماً، لا vector كخلفية ولا كمصدر.
      for (final RegExpMatch match
          in RegExp('android:src="@drawable/([A-Za-z0-9_]+)"')
              .allMatches(layout)) {
        final bool isPng =
            File('$_drawableNodpiDir/${match.group(1)}.png').existsSync() ||
                File('$_drawableNodpiDir/${match.group(1)}.9.png').existsSync();
        expect(
          isPng,
          isTrue,
          reason: '$path: src ${match.group(1)} ليس PNG/9-patch '
              'في drawable-nodpi',
        );
      }
    }
    // خلفيات الأسلوب واللون تصل بانعكاس
    // setBackgroundResource، فتدخل الفحص أيضاً.
    final String appearance =
        _stripKotlinComments(_read('$_widgetsDir/HamishWidgetAppearance.kt'));
    // البحث بالاسم بلاحقة العائلة يصل كل نسخة مولدة،
    // وغيابها يرجع الأساسي فلا Can't load.
    expect(appearance, contains('getResourceEntryName(baseLayout)'));
    expect(appearance, contains('getIdentifier('));
    expect(appearance, contains('"cairo" to "القاهرة العريض"'));
    expect(appearance, contains('"tajawal" to "تجوال"'));
    for (final String widget in _widgets) {
      for (final String size in _sizes) {
        for (final String family in <String>[
          'amiri',
          'ruqaa',
          'cairo',
          'tajawal',
        ]) {
          expect(
            File('$_layoutDir/widget_${widget}_${size}_$family.xml')
                .existsSync(),
            isTrue,
            reason: '$widget/$size/$family',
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
                : id == 'widget_app_name' || id == 'widget_weekday'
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
    // القصاصة الحية صورة واحدة مرسومة بخط زجاجي،
    // وعائلة خط المستخدم تصل الرسم نفسه.
    expect(provider, contains('WidgetGlassRenderer.render('));
    expect(provider, contains('R.layout.widget_bitmap'));
    final String renderer =
        _stripKotlinComments(_read('$_widgetsDir/WidgetGlassRenderer.kt'));
    expect(renderer, contains('fontChoice(prefs, appWidgetId).family'));
    expect(renderer, contains('glassText('));
    expect(renderer, contains('katibeh_regular'));
    expect(renderer, contains('ibm_plex_sans_arabic_regular'));
    expect(renderer, contains('ibm_plex_sans_arabic_bold'));
    final String appearance =
        _stripKotlinComments(_read('$_widgetsDir/HamishWidgetAppearance.kt'));
    // البحث بالاسم بلاحقة العائلة يصل كل نسخة مولدة،
    // وغيابها يرجع الأساسي فلا Can't load.
    expect(appearance, contains('getResourceEntryName(baseLayout)'));
    expect(appearance, contains('getIdentifier('));
    expect(appearance, contains('"cairo" to "القاهرة العريض"'));
    expect(appearance, contains('"tajawal" to "تجوال"'));
    for (final String widget in _widgets) {
      for (final String size in _sizes) {
        for (final String family in <String>[
          'amiri',
          'ruqaa',
          'cairo',
          'tajawal',
        ]) {
          expect(
            File('$_layoutDir/widget_${widget}_${size}_$family.xml')
                .existsSync(),
            isTrue,
            reason: '$widget/$size/$family',
          );
        }
      }
    }
  });

  test('موارد رسم الودجتات بعناصر بسيطة مدعومة فقط', () {
    for (final File file in Directory(_drawableDir)
        .listSync()
        .whereType<File>()
        .where((File f) =>
            f.uri.pathSegments.last.startsWith('widget_') &&
            f.path.endsWith('.xml'))) {
      final String xml = _stripXmlComments(_read(file.path));
      for (final RegExpMatch match
          in RegExp('<([A-Za-z][A-Za-z0-9._-]*)').allMatches(xml)) {
        expect(
          _supportedDrawableElements,
          contains(match.group(1)),
          reason: '${file.path}: <${match.group(1)}>',
        );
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
    // حضور المعرّفات يحسب بحسب المقاس والودجت،
    // والقصاصة الحية صورة واحدة فلا فعل على غائب.
    expect(appearance, contains('fun presentIds('));
    expect(provider, contains('R.id.widget_bitmap_image'));
    expect(provider, contains('R.id.widget_zone_center'));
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
    // الهاتف، وفترة تحديث النظام، وشاشة إعداد لخط كل
    // واحدة وحجمه وحدهما (تصميمهما ثابت لا يبدل).
    for (final String widget in <String>[
      'prayer',
      'prayer_card',
      'prayer_glass',
      'date',
      'dhikr',
    ]) {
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
      expect(
        info,
        contains(
          'android:configure="app.hamishalmushaf.quran.widgets.'
          'HamishWidgetConfigureActivity"',
        ),
        reason: widget,
      );
      expect(info, contains('android:widgetFeatures="reconfigurable"'),
          reason: widget);
    }
    // مسجلتان في المانيفست، وفي جدولة التحديث التلقائي
    // وبث كتابة البيانات وطلب الإضافة المباشرة.
    final String manifest = _read('android/app/src/main/AndroidManifest.xml');
    expect(manifest, contains('.widgets.PrayerCardWidgetProvider'));
    expect(manifest, contains('.widgets.PrayerGlassWidgetProvider'));
    expect(manifest, contains('.widgets.DateWidgetProvider'));
    final String scheduler = _read('$_widgetsDir/WidgetUpdateScheduler.kt');
    expect(scheduler, contains('PrayerCardWidgetProvider::class.java'));
    expect(scheduler, contains('PrayerGlassWidgetProvider::class.java'));
    expect(scheduler, contains('DateWidgetProvider::class.java'));
    final String mainActivity = _read(
      'android/app/src/main/kotlin/app/hamishalmushaf/quran/MainActivity.kt',
    );
    expect(mainActivity, contains('"prayer_card"'));
    expect(mainActivity, contains('"prayer_glass"'));
    expect(mainActivity, contains('"date"'));
    // التصميم ثابت: الأساس يتخطى أسلوب الودجتات العام
    // للودجتين وحدهما، والخط العام يصلهما.
    final String provider = _read('$_widgetsDir/HamishWidgetProvider.kt');
    expect(provider, contains('WidgetGlassRenderer.render('));
    expect(provider, contains('layoutKind'));
    final String nextPrayer = _read('$_widgetsDir/NextPrayerWidgets.kt');
    expect(nextPrayer, contains('override val dedicatedDesign = true'));
    expect(nextPrayer, contains('prayer_next_at_epoch_millis'));
    expect(nextPrayer, contains('dynamicPrayerRemaining(prefs)'));
    // صورة الكعبة الحقيقية لوح 9-patch مائل الحافة
    // في drawable-nodpi، تتمدد fitXY بلا تشويه ولا
    // قص في كل الأحجام، والرسم القديم زال.
    expect(
      File('$_drawableNodpiDir/widget_mosque_card.png').existsSync(),
      isFalse,
    );
    for (final String size in _sizes) {
      final String layout = _read(_baseLayout('prayer_card', size));
      expect(
        layout,
        contains('android:src="@drawable/widget_photo_mosque"'),
        reason: size,
      );
      expect(layout, contains('android:scaleType="fitXY"'), reason: size);
      expect(layout, contains('<FrameLayout'), reason: size);
      final String glass = _read(_baseLayout('prayer_glass', size));
      expect(
        glass,
        contains('android:src="@drawable/widget_glass_disc"'),
        reason: size,
      );
    }
  });

  test('العام يصل كل ودجت: الخاص المختلف وحده يثبّت، والقديم يرحّل', () {
    // كل الودجتات العشرة بشاشة إعداد وإعادة إعداد،
    // فلكل ودجت خطه الخاص أو وراثة العام.
    for (final String widget in _widgets) {
      final String info = _stripXmlComments(
        _read('android/app/src/main/res/xml/widget_${widget}_info.xml'),
      );
      expect(info, contains('android:configure='), reason: widget);
      expect(info, contains('android:widgetFeatures="reconfigurable"'),
          reason: widget);
    }
    final String appearance =
        _stripKotlinComments(_read('$_widgetsDir/HamishWidgetAppearance.kt'));
    // الحفظ يرث العام عند التساوي ويثبّت المختلف وحده،
    // في الخط والمظهر معاً: لا تثبيت صامت عند الاعتماد
    // يحجب تغيير إعدادات التطبيق عن ودجت مضاف.
    expect(appearance, contains('fun globalFontChoice('));
    expect(appearance, contains('fun globalChoice('));
    expect(
      appearance,
      contains('if (font.family == global.family)'),
    );
    expect(
      appearance,
      contains(r'editor.remove("widget_font_family_$appWidgetId")'),
    );
    expect(
      appearance,
      contains('if (scale == global.scalePercent)'),
    );
    expect(
      appearance,
      contains(
        r'editor.remove("widget_font_scale_percent_$appWidgetId")',
      ),
    );
    expect(appearance, contains('if (choice.style == global.style)'));
    // مسح مرة واحدة لتثبيتات الخط القسرية القديمة
    // كلها (لا تمييز بينها وبين مقصود قديم)، ينادى
    // قبل رسم المزود وفتح شاشة الإعداد، وعلم يمنع
    // تكراره فلا يمس اختيار خاص لاحق.
    expect(appearance, contains('fun migrateForcedFontPins('));
    expect(appearance, contains('widget_font_pin_migrated_v1'));
    final String provider = _read('$_widgetsDir/HamishWidgetProvider.kt');
    expect(provider, contains('migrateForcedFontPins('));
    final String configure =
        _read('$_widgetsDir/HamishWidgetConfigureActivity.kt');
    expect(configure, contains('migrateForcedFontPins(prefs)'));
    // بطاقتا التصميم الثابت: شاشة إعدادهما للخط وحده،
    // بلا مجموعات تصميم ووضعية ولون لا تصلانهما.
    expect(configure, contains('dedicatedDesign'));
    expect(configure, contains('PrayerCardWidgetProvider'));
    expect(configure, contains('PrayerGlassWidgetProvider'));
    expect(configure, contains('DateWidgetProvider'));
    expect(configure, contains('DhikrWidgetProvider'));
    expect(configure, contains('if (!dedicatedDesign)'));
    // سلسلة داوم الورد تقاس بمقياس الخط كسائر النصوص.
    expect(appearance, contains('R.id.widget_wird_streak to'));
    expect(appearance, contains('"mushaf" -> common + setOf('));
    expect(appearance, contains('R.id.widget_wird_streak,'));
  });
  test('وضوح أول نظرة: بطل وحبة حمراء وصف مواقيت وحلقة وقرص', () {
    // لا ميل ولا كثافة في أي تخطيط: التصميم الجديد
    // من صور حازم الأربع، بطل واحد وسطر أو سطران.
    for (final String path in _layoutPaths()) {
      final String layout = _stripXmlComments(_read(path));
      expect(layout, isNot(contains('slant')), reason: path);
      expect(layout, isNot(contains('widget_ornament')), reason: path);
    }
    for (final String size in _sizes) {
      // الداكنة: حبة حمراء ووقت بطل ويوم رقعة وصف مواقيت.
      final String prayer = _read(_baseLayout('prayer', size));
      expect(prayer, contains('@drawable/widget_bg_black'), reason: size);
      expect(prayer, contains('@drawable/widget_pill_red'), reason: size);
      expect(prayer, contains('@+id/widget_weekday'), reason: size);
      expect(prayer, contains('@+id/widget_prayer_row'), reason: size);
      expect(prayer, contains('@+id/widget_prayer_time_6'), reason: size);
      // البطاقة البيضاء بصورة مسجد حقيقية.
      final String card = _read(_baseLayout('prayer_card', size));
      expect(card, contains('@drawable/widget_bg_white'), reason: size);
      expect(card, contains('@drawable/widget_photo_mosque'), reason: size);
      expect(card, contains('الصلاة القادمة'), reason: size);
      // الدائرية الزجاجية بيوم الأسبوع كبيراً.
      final String glass = _read(_baseLayout('prayer_glass', size));
      expect(glass, contains('@drawable/widget_glass_disc'), reason: size);
      expect(glass, contains('@+id/widget_weekday'), reason: size);
      expect(glass, contains('@font/aref_ruqaa'), reason: size);
      // التاريخ بحبة حمراء، والذكر بحلقة نقاط.
      final String date = _read(_baseLayout('date', size));
      expect(date, contains('@drawable/widget_pill_red'), reason: size);
      final String dhikr = _read(_baseLayout('dhikr', size));
      expect(dhikr, contains('@drawable/widget_dhikr_ring_0'), reason: size);
    }
    // مصادر الصور الحقيقية موثقة بترخيصها، لا نسخ من
    // صور مرجعية محمية.
    final String widgets = _read('$_widgetsDir/HamishWidgets.kt');
    expect(widgets, contains('CC0 1.0'));
    expect(widgets, contains('File:Kaaba_at_night_in_2024.jpg'));
    expect(widgets, contains('Green'));
    expect(widgets, contains('File:Kiswah,_Kaaba_-_7_May_2016.jpg'));
    expect(widgets, contains('widget_dhikr_ring_12'));
    expect(widgets, contains('ForegroundColorSpan'));
    // الكثافة على المساحة الفعلية في المزود، بأفعال
    // رسمية وحدها، فلا قص ولا Can't load في أي حجم.
    final String provider = _read('$_widgetsDir/HamishWidgetProvider.kt');
    expect(provider, contains('widthDp, heightDp, appWidgetId'));
    final String renderer = _read('$_widgetsDir/WidgetGlassRenderer.kt');
    expect(renderer, contains('fun prayerCard('));
    expect(renderer, contains('fun prayerDark('));
    expect(renderer, contains('fun days('));
    expect(renderer, contains('glassText('));
    // نسبة تقدم الصلاة من لحظتي السابقة والقادمة.
    final String native = _read('$_widgetsDir/HamishWidgetNativeData.kt');
    expect(native, contains('prayer_previous_at_epoch_millis'));
    expect(widgets, contains('prayerProgressPercent('));
    expect(widgets, contains('countdownLine('));
  });
}
