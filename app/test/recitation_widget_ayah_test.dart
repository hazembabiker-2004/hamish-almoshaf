/// عقد ودجت التلاوة بطلب حازم: الآية الجارية فقط كاملة
/// مظللة كلها متزامنة مع القارئ، بلا مسح حرف/كلمة في
/// الودجت (الهاتف كما هو)، وبلا قص في أي حجم: لا نافذة
/// كلمات ولا maxLines ولا ellipsize على نص الآية، وخطها
/// يحسب على أبعاد الودجت الحقيقية، ونبض التزامن مستمر
/// أثناء التشغيل لا يقتله خطأ عابر ولا يقف إلا بإيقاف
/// القارئ. اختبار مصدر لأن منطق الودجت Kotlin أصلي.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

const String _widgetsDir =
    'android/app/src/main/kotlin/app/hamishalmushaf/quran/widgets';

void main() {
  final String liveFollow = _read('$_widgetsDir/WidgetLiveFollow.kt');
  final String bridge = _read('$_widgetsDir/WidgetPlayerBridge.kt');
  final String widgets = _read('$_widgetsDir/HamishWidgets.kt');
  final String provider = _read('$_widgetsDir/HamishWidgetProvider.kt');

  test('لا مسح حرف ولا كلمة في الودجت، والآية تظلل كلها', () {
    for (final String source in <String>[liveFollow, bridge, widgets]) {
      expect(source, isNot(contains('letterSweep')));
      expect(source, isNot(contains('wordSweep')));
      expect(source, isNot(contains('letterClusters')));
      expect(source, isNot(contains('windowWords')));
      expect(source, isNot(contains('wordIndex')));
    }
    // التظليل على الآية بأكملها من أولها لآخرها دفعة واحدة.
    expect(liveFollow, contains('SpannableStringBuilder(state.ayahText)'));
    expect(liveFollow, contains('BackgroundColorSpan(mist)'));
    expect(liveFollow, contains('0, ayahEnd'));
    // لا حذف بنافذة كلمات حول موضع جارٍ.
    expect(liveFollow, isNot(contains('…')));
  });

  test('تخطيطات التلاوة: آية بلا قص تأخذ كل المساحة الباقية', () {
    for (final String size in <String>['small', 'medium', 'large']) {
      final String layout =
          _read('android/app/src/main/res/layout/widget_recitation_$size.xml');
      final int followStart = layout.indexOf('@+id/widget_follow_text');
      expect(followStart, greaterThanOrEqualTo(0), reason: size);
      final String follow = layout.substring(
        followStart,
        layout.indexOf('/>', followStart),
      );
      // الآية تملأ إطار صورة الكسوة المائل، والإطار
      // نفسه يأخذ كل المساحة الباقية بوزنه.
      expect(follow, contains('android:layout_height="match_parent"'),
          reason: size);
      expect(layout, contains('@drawable/widget_photo_kiswah"'), reason: size);
      expect(layout, contains('android:layout_weight="1"'), reason: size);
      expect(follow, isNot(contains('maxLines')), reason: size);
      expect(follow, isNot(contains('ellipsize')), reason: size);
      // سطر مختصر وتحكم مدمج، بلا أسطر حالة/تقدم تزاحم الآية.
      expect(layout, contains('@+id/widget_primary'), reason: size);
      expect(layout, contains('@+id/widget_play_pause'), reason: size);
      expect(layout, isNot(contains('widget_follow_label')), reason: size);
      expect(layout, isNot(contains('widget_tertiary')), reason: size);
      expect(layout, isNot(contains('widget_footer')), reason: size);
    }
  });

  test('خط الآية يحسب على أبعاد الودجت الحقيقية ويعاد عند التحجيم', () {
    expect(liveFollow, contains('fun fitTextSizeSp('));
    expect(liveFollow, contains('MIN_TEXT_SIZE_SP = 3f'));
    expect(widgets, contains('WidgetLiveFollow.fitTextSizeSp('));
    expect(widgets, contains('paint.measureText(follow.ayahText'));
    expect(widgets, contains('setTextViewTextSize('));
    // الأبعاد الحقيقية من خيارات النظام تصل الربط،
    // والتحجيم يعيد الرسم وتسليح النبض.
    expect(provider, contains('OPTION_APPWIDGET_MIN_WIDTH'));
    expect(provider, contains('OPTION_APPWIDGET_MIN_HEIGHT'));
    expect(widgets, contains('onAppWidgetOptionsChanged'));
  });

  test('سطر مختصر: قارئ وسورة ورقم آية فقط فوق الآية', () {
    expect(widgets, contains('recitation_reciter_label'));
    expect(widgets, contains('recitation_surah_label'));
    expect(widgets, contains('recitation_ayah_label'));
    final int linesStart = widgets.indexOf('class RecitationWidgetProvider');
    final String recitation = widgets.substring(linesStart);
    expect(recitation, isNot(contains('recitation_status_label')));
    expect(recitation, isNot(contains('recitation_progress_label')));
    expect(recitation, isNot(contains('recitation_favorites_label')));
  });

  test('نبض التزامن مستمر أثناء التشغيل ولا يقف إلا بإيقاف القارئ', () {
    expect(bridge, contains('FOLLOW_TICK_MS = 500L'));
    expect(bridge, contains('STATUS_PLAYING'));
    expect(bridge, contains('STATUS_LOADING'));
    // إعادة تسليح في finally فلا يقتل خطأ عابر النبض.
    expect(bridge, contains('} finally {'));
    expect(bridge, contains('handler.postDelayed(this, FOLLOW_TICK_MS)'));
    expect(bridge, contains('ensureTicking(context)'));
    // بصمة الرسم آية وحالة وثانية تقدم، لا حرف ولا كلمة.
    expect(liveFollow, contains(r'fun visibleKey(): String = "$surah:$ayah'));
  });

  test('هوية واحدة كصفحة المواقيت في كل الودجتات والمعاينة', () {
    // بطاقة واقعية: زاوية ٢٤ كودجتات سامسونج وحد مسجدي
    // وإطار ذهبي داخلي بزاوية ١٩ موازية، وشريط نجوم
    // الهامش بمعرّف يخفيه بحسب الوضعية في التخطيطات.
    final String background =
        _read('android/app/src/main/res/drawable/widget_background.xml');
    expect(background, contains('android:radius="24dp"'));
    expect(background, contains('android:radius="19dp"'));
    expect(background, contains('#FFFDF4'));
    expect(background, contains('#17573A'));
    expect(background, contains('#A18650'));
    final String night = _read(
      'android/app/src/main/res/drawable/widget_background_night.xml',
    );
    expect(night, contains('#0B1F2A'));
    // تصاميم جديدة ووضعياتها البسيطة بلا إطار داخلي.
    for (final String design in <String>['mihrab', 'zellij', 'dawn']) {
      final String framed = _read(
        'android/app/src/main/res/drawable/'
        'widget_background_$design.xml',
      );
      expect(framed, contains('android:radius="24dp"'), reason: design);
      final String plain = _read(
        'android/app/src/main/res/drawable/'
        'widget_background_${design}_plain.xml',
      );
      expect(plain, isNot(contains('android:left="5dp"')), reason: design);
    }
    final String mihrab = _read(
      'android/app/src/main/res/drawable/widget_background_mihrab.xml',
    );
    expect(mihrab, contains('android:topLeftRadius="120dp"'));
    // الهوية الجديدة مثل صور حازم: لا شريط زخرفة ولا
    // ميلان، واسم التطبيق بالرقعة في الكلاسيكية،
    // والثابتة التصميم ببطلها الواضح وحده.
    for (final String kind in <String>[
      'prayer',
      'wird',
      'dhikr',
      'recitation',
      'ayah',
      'qibla',
      'ramadan',
      'prayer_card',
      'prayer_glass',
      'date',
    ]) {
      for (final String size in <String>['small', 'medium', 'large']) {
        final String layout = _read(
          'android/app/src/main/res/layout/widget_${kind}_$size.xml',
        );
        expect(layout, isNot(contains('widget_ornament')), reason: kind);
        expect(layout, isNot(contains('_slant')), reason: kind);
        expect(layout, contains('@+id/widget_primary'), reason: kind);
        expect(layout, contains('@+id/widget_secondary'), reason: kind);
      }
    }
    for (final String kind in <String>[
      'wird',
      'recitation',
      'ayah',
      'qibla',
      'ramadan',
    ]) {
      final String layout = _read(
        'android/app/src/main/res/layout/widget_${kind}_medium.xml',
      );
      expect(layout, contains('@string/widget_app_name'), reason: kind);
      expect(layout, contains('@font/aref_ruqaa'), reason: kind);
    }
    // الأساس بعائلة plex الافتراضية، ونسخة أميري
    // المولدة تحمل خطها في التخطيط نفسه.
    expect(
      _read('android/app/src/main/res/layout/widget_prayer_medium_amiri.xml'),
      contains('@font/amiri_bold'),
    );
    expect(
      _read('android/app/src/main/res/layout/widget_recitation_medium.xml'),
      contains('@font/amiri_bold'),
    );
    // معاينة الإعدادات بالتصميم الجديد ونص الآية الكاملة.
    final String preview =
        _read('lib/features/settings/widgets/widgets_section.dart');
    expect(preview, contains('اضغط المعاينة لتعديل التصميم والخط وحجمه'));
    expect(preview, contains('الآية الجارية كاملة مظللة'));
    expect(preview, isNot(contains('متابعة كلمة كلمة')));
    expect(preview, isNot(contains('0xFF0B1F2A')));
  });

  test('عقد وضعيات الودجت: اختيار وحفظ وإخفاء بلا انعكاس جديد', () {
    final String appearance = _read('$_widgetsDir/HamishWidgetAppearance.kt');
    for (final String mode in <String>['hamish', 'glass', 'hero', 'compact']) {
      expect(appearance, contains('"$mode" to'), reason: mode);
    }
    for (final String design in <String>['mihrab', 'zellij', 'dawn']) {
      expect(appearance, contains('"$design" to'), reason: design);
      expect(
        appearance,
        contains('R.drawable.widget_background_${design}_plain'),
        reason: design,
      );
    }
    expect(appearance, contains(r'widget_mode_$appWidgetId'));
    expect(appearance, contains(r'remove("widget_mode_$id")'));
    expect(appearance, contains('fun clearChoice('));
    expect(appearance, contains('setViewVisibility(viewId, View.GONE)'));
    expect(appearance, isNot(contains('R.id.widget_ornament')));
    // شاشة الإعداد تختار الكل لهذا الودجت وحده وتحفظه.
    final String configure = _read(
      '$_widgetsDir/HamishWidgetConfigureActivity.kt',
    );
    expect(configure, contains('HamishWidgetAppearance.DESIGN_VARIANTS'));
    expect(configure, isNot(contains('HamishWidgetAppearance.MODES')));
    expect(configure, contains('HamishWidgetAppearance.FONT_FAMILIES'));
    expect(configure, contains('HamishWidgetAppearance.saveFont('));
    expect(configure, contains('HamishWidgetAppearance.clearChoice('));
    expect(configure, contains('مختار'));
  });

  test('عقد خط الودجت: عائلة ومقياس بأسبقية خاصة وحذف نظيف', () {
    final String appearance = _read('$_widgetsDir/HamishWidgetAppearance.kt');
    expect(appearance, contains(r'widget_font_family_$appWidgetId'));
    expect(appearance, contains(r'widget_font_scale_percent_$appWidgetId'));
    expect(appearance, contains('coerceIn(85, 130)'));
    expect(appearance, contains('?: "plex"'));
    expect(appearance, contains(r'remove("widget_font_family_$id")'));
    expect(appearance, contains(r'remove("widget_font_scale_percent_$id")'));
    // العائلة بتخطيطات مولدة لكل عائلة يختارها
    // المزود، لا بانعكاس setTextAppearance الذي
    // انهار في عملية المشغّل («Can't load widget»
    // في 0.2.6): الأساس plex ونسختا amiri/ruqaa،
    // والمقياس وحده بفعل رسمي.
    expect(appearance, contains('fun layoutForFamily('));
    expect(appearance, contains('getResourceEntryName(baseLayout)'));
    expect(appearance, contains('getIdentifier('));
    expect(appearance, contains('"cairo" to "القاهرة العريض"'));
    expect(appearance, contains('"tajawal" to "تجوال"'));
    expect(appearance, contains('setTextViewTextSize('));
    final String amiri = _read(
      'android/app/src/main/res/layout/widget_prayer_medium_amiri.xml',
    );
    expect(amiri, contains('@font/amiri_bold'));
    final String ruqaa = _read(
      'android/app/src/main/res/layout/widget_prayer_medium_ruqaa.xml',
    );
    expect(ruqaa, contains('@font/aref_ruqaa'));
    // بلا autosize يسقف المقياس، وكل نص مقصوص بسطره.
    final String prayer =
        _read('android/app/src/main/res/layout/widget_prayer_medium.xml');
    expect(prayer, isNot(contains('autoSize')));
    expect(prayer, contains('ellipsize'));
  });
}
