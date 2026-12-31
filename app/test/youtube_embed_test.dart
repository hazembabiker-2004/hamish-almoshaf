/// اختبارات مشغل يوتيوب المضمن: وضعيات الفيديو العربية
/// وحفظها واستعادة اتجاه الهاتف وحوافه حتماً، وزر
/// المشاهدة بحساب المستخدم في تطبيق يوتيوب، وربط
/// الجانب الأصلي بالطريقة الرسمية بلا أصل مزيف وبلا
/// أي دخول داخل التطبيق.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/features/lectures/youtube_embed.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const MethodChannel linksChannel =
      MethodChannel('app.hamishalmushaf.quran/links');
  final List<MethodCall> linkCalls = <MethodCall>[];
  final List<MethodCall> systemCalls = <MethodCall>[];

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    linkCalls.clear();
    systemCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(linksChannel, (MethodCall call) async {
      linkCalls.add(call);
      return true;
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform,
            (MethodCall call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations' ||
          call.method == 'SystemChrome.setEnabledSystemUIMode') {
        systemCalls.add(call);
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(linksChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> pumpEmbed(WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: YoutubeEmbed(
                  title: 'محاضرة تجريبية',
                  youtubeId: 'I_zD5qxhk-I',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  double playerHeight(WidgetTester tester) =>
      tester.getSize(find.byType(AnimatedContainer).first).height;

  List<String> systemCallSummary() => <String>[
        for (final MethodCall call in systemCalls)
          '${call.method}:${call.arguments}',
      ];

  group('وضعيات الفيديو وروابطه', () {
    test('أربع وضعيات عربية بقيم حفظ ثابتة', () {
      expect(
        YoutubeVideoMode.values.map((YoutubeVideoMode m) => m.labelAr),
        <String>[
          'مضمن',
          'تكبير داخل الصفحة',
          'ملء الشاشة أفقياً',
          'ملء الشاشة عمودياً',
        ],
      );
      for (final YoutubeVideoMode mode in YoutubeVideoMode.values) {
        expect(YoutubeVideoMode.fromStorage(mode.storageValue), mode);
      }
      expect(YoutubeVideoMode.fromStorage(null), YoutubeVideoMode.embedded);
      expect(
        YoutubeVideoMode.fromStorage('قيمة تالفة'),
        YoutubeVideoMode.embedded,
      );
      expect(YoutubeVideoMode.embedded.isFullscreen, isFalse);
      expect(YoutubeVideoMode.enlarged.isFullscreen, isFalse);
      expect(YoutubeVideoMode.fullscreenLandscape.isFullscreen, isTrue);
      expect(YoutubeVideoMode.fullscreenPortrait.isFullscreen, isTrue);
    });

    test('رابط المشاهدة الرسمي بمعرفات صارمة وحدها', () {
      expect(
        youtubeWatchUrl(youtubeId: 'I_zD5qxhk-I'),
        'https://www.youtube.com/watch?v=I_zD5qxhk-I',
      );
      expect(
        youtubeWatchUrl(playlistId: 'PLfXwNzxm6Q0U'),
        'https://www.youtube.com/playlist?list=PLfXwNzxm6Q0U',
      );
      // حقن أو طول غريب لا يصنع رابطاً أبداً.
      expect(youtubeWatchUrl(youtubeId: 'قصير'), isNull);
      expect(youtubeWatchUrl(youtubeId: 'I_zD5qxhk-I&x=1'), isNull);
      expect(youtubeWatchUrl(playlistId: 'PL" onload="x'), isNull);
      expect(youtubeWatchUrl(), isNull);
    });
  });

  group('واجهة المشغل', () {
    testWidgets('أزرار عربية وزر الحساب يفتح رابط المشاهدة الرسمي',
        (WidgetTester tester) async {
      await pumpEmbed(tester);
      expect(find.text('وضعية الفيديو'), findsOneWidget);
      expect(find.text('مضمن'), findsOneWidget);
      expect(find.text('تكبير داخل الصفحة'), findsOneWidget);
      expect(find.text('ملء الشاشة أفقياً'), findsOneWidget);
      expect(find.text('ملء الشاشة عمودياً'), findsOneWidget);
      expect(find.text('المشاهدة بحسابك في يوتيوب'), findsOneWidget);
      expect(
        find.textContaining('ولا تسجل دخولك داخل هذا التطبيق أبداً'),
        findsOneWidget,
      );

      await tester.tap(find.text('المشاهدة بحسابك في يوتيوب'));
      await tester.pump();
      expect(linkCalls, hasLength(1));
      expect(linkCalls.single.method, 'openUrl');
      expect(
        (linkCalls.single.arguments as Map<Object?, Object?>)['url'],
        'https://www.youtube.com/watch?v=I_zD5qxhk-I',
      );
    });

    testWidgets('التكبير داخل الصفحة يكبر المشغل ويحفظ الوضعية',
        (WidgetTester tester) async {
      await pumpEmbed(tester);
      final double embeddedHeight = playerHeight(tester);
      expect(embeddedHeight, closeTo(360 * 9 / 16, 0.1));

      await tester.tap(find.text('تكبير داخل الصفحة'));
      await tester.pumpAndSettle();
      expect(playerHeight(tester), greaterThan(embeddedHeight * 1.4));

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(youtubeVideoModeStorageKey),
        YoutubeVideoMode.enlarged.storageValue,
      );
    });

    testWidgets('الوضعية المحفوظة داخل الصفحة تطبق عند الفتح',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        youtubeVideoModeStorageKey: YoutubeVideoMode.enlarged.storageValue,
      });
      await pumpEmbed(tester);
      await tester.pumpAndSettle();
      expect(playerHeight(tester), greaterThan(360 * 9 / 16 * 1.4));
    });

    testWidgets('ملء الشاشة المحفوظ لا يفرض الدوران عند الفتح',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        youtubeVideoModeStorageKey:
            YoutubeVideoMode.fullscreenLandscape.storageValue,
      });
      await pumpEmbed(tester);
      await tester.pumpAndSettle();
      expect(find.text('إغلاق ملء الشاشة'), findsNothing);
      expect(playerHeight(tester), closeTo(360 * 9 / 16, 0.1));
      expect(systemCalls, isEmpty);
    });

    testWidgets('ملء الشاشة أفقياً يغمر ويقيد ثم يستعيد حتماً عند الإغلاق',
        (WidgetTester tester) async {
      await pumpEmbed(tester);
      await tester.tap(find.text('ملء الشاشة أفقياً'));
      await tester.pumpAndSettle();

      expect(find.text('إغلاق ملء الشاشة'), findsWidgets);
      expect(find.text('الفيديو يعمل الآن بملء الشاشة'), findsOneWidget);
      expect(
        systemCallSummary().join('\n'),
        contains('DeviceOrientation.landscapeLeft'),
      );
      expect(
        systemCallSummary().join('\n'),
        contains('SystemUiMode.immersiveSticky'),
      );
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(youtubeVideoModeStorageKey),
        YoutubeVideoMode.fullscreenLandscape.storageValue,
      );

      systemCalls.clear();
      await tester.tap(find.text('إغلاق ملء الشاشة').last);
      await tester.pumpAndSettle();
      expect(find.text('الفيديو يعمل الآن بملء الشاشة'), findsNothing);
      expect(
        systemCallSummary().join('\n'),
        contains('DeviceOrientation.portraitUp'),
      );
      expect(
        systemCallSummary().join('\n'),
        contains('DeviceOrientation.landscapeRight'),
      );
      expect(
        systemCallSummary().join('\n'),
        contains('SystemUiMode.edgeToEdge'),
      );
      expect(
        prefs.getString(youtubeVideoModeStorageKey),
        YoutubeVideoMode.embedded.storageValue,
      );
    });

    testWidgets('ملء الشاشة عمودياً للشورتس والتبديل بين الاتجاهين',
        (WidgetTester tester) async {
      await pumpEmbed(tester);
      await tester.tap(find.text('ملء الشاشة عمودياً'));
      await tester.pumpAndSettle();
      expect(
        systemCallSummary().join('\n'),
        contains('[DeviceOrientation.portraitUp]'),
      );
      expect(
        systemCallSummary().join('\n'),
        contains('SystemUiMode.immersiveSticky'),
      );

      systemCalls.clear();
      await tester.tap(find.text('ملء الشاشة أفقياً').last);
      await tester.pumpAndSettle();
      expect(
        systemCallSummary().join('\n'),
        contains('DeviceOrientation.landscapeLeft'),
      );

      await tester.tap(find.text('إغلاق ملء الشاشة').last);
      await tester.pumpAndSettle();
      expect(find.text('الفيديو يعمل الآن بملء الشاشة'), findsNothing);
    });

    testWidgets('إغلاق المشغل وهو بملء الشاشة يستعيد النظام حتماً',
        (WidgetTester tester) async {
      await pumpEmbed(tester);
      await tester.tap(find.text('ملء الشاشة أفقياً'));
      await tester.pumpAndSettle();
      systemCalls.clear();

      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pump();
      expect(
        systemCallSummary().join('\n'),
        contains('SystemUiMode.edgeToEdge'),
      );
      expect(
        systemCallSummary().join('\n'),
        contains('DeviceOrientation.portraitUp'),
      );
    });
  });

  group('ربط الجانب الأصلي', () {
    test('التحميل المباشر الرسمي بهوية التطبيق وبلا أصل مزيف', () {
      final String kotlin = File(
        'android/app/src/main/kotlin/app/hamishalmushaf/quran/'
        'lectures/YouTubeEmbedView.kt',
      ).readAsStringSync();
      // الطريقة الرسمية الموثقة: رابط التضمين مباشرة مع
      // Referer بصيغة https://<معرف التطبيق>.
      expect(kotlin, contains('webView.loadUrl(embedUrl'));
      expect(kotlin, contains('mapOf("Referer" to referer)'));
      expect(kotlin, contains('context.packageName.lowercase()'));
      expect(kotlin, contains('https://www.youtube.com/embed/'));
      // لا صفحة مصنعة ولا iframe في أصل يدعي أنه يوتيوب.
      expect(kotlin, isNot(contains('loadDataWithBaseURL')));
      expect(kotlin, isNot(contains('<iframe')));
      expect(kotlin, isNot(contains('youtube-nocookie.com/embed')));
      // كوكيز الطرف الثالث ووكيل مستخدم منقى من علامة WebView.
      expect(kotlin, contains('setAcceptCookie(true)'));
      expect(kotlin, contains('setAcceptThirdPartyCookies(this, true)'));
      expect(kotlin, contains('replace("; wv", "")'));
      // بارامترات رسمية: عربي، بلا تشغيل تلقائي، وملء
      // الشاشة بوضعيات التطبيق لا بزر الصفحة.
      expect(kotlin, contains('autoplay=0'));
      expect(kotlin, contains('fs=0'));
      expect(kotlin, contains('hl=ar'));
      expect(kotlin, contains('playsinline=1'));
      expect(kotlin, contains('rel=0'));
    });

    test('لا دخول داخل التطبيق والتنقل بنطاقات صارمة', () {
      final String kotlin = File(
        'android/app/src/main/kotlin/app/hamishalmushaf/quran/'
        'lectures/YouTubeEmbedView.kt',
      ).readAsStringSync();
      // طلب الدخول يفتح الفيديو في تطبيق يوتيوب بدل عرضه هنا.
      expect(kotlin, contains('accounts.google.com'));
      expect(kotlin, contains('openInYoutubeApp(watchUrl)'));
      expect(kotlin, contains('Intent.ACTION_VIEW'));
      // مطابقة نطاق بحد نقطة، لا نهاية نص تخدع بنطاق شبيه.
      expect(kotlin, contains('endsWith(".youtube.com")'));
      expect(kotlin, isNot(contains('endsWith("youtube.com")')));
      expect(kotlin, isNot(contains('endsWith("google.com")')));
      // معرفات صارمة ولا استخراج بث ولا تنزيل.
      expect(kotlin, contains(r'^[A-Za-z0-9_-]{11}$'));
      expect(kotlin, isNot(contains('googlevideo')));
    });
  });
}
