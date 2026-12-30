/// اختبارات أذونات أول فتح: كلها واحداً واحداً بكلمات
/// بسيطة، تخطي واحد وتخطي الكل، الممنوح يتخطى وحده،
/// والاستئناف من الخطوة المحفوظة، ولا عرض على مستخدم
/// قديم حدّث التطبيق.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/features/first_open/first_open_permissions.dart';
import 'package:shared_preferences/shared_preferences.dart';

final class _FakeGateway implements FirstOpenPermissionsGateway {
  _FakeGateway({Set<FirstOpenPermissionStep>? satisfied})
      : satisfied = satisfied ?? <FirstOpenPermissionStep>{};

  final Set<FirstOpenPermissionStep> satisfied;
  final List<FirstOpenPermissionStep> requested = <FirstOpenPermissionStep>[];

  @override
  Future<bool> isSatisfied(FirstOpenPermissionStep step) async =>
      satisfied.contains(step);

  @override
  Future<bool> request(FirstOpenPermissionStep step) async {
    requested.add(step);
    if (!step.opensSettings) {
      satisfied.add(step);
    }
    return true;
  }
}

Widget _host(Widget child) {
  return MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('لا عرض على مستخدم قديم، وعرض بعد إنترو أول مرة', () async {
    expect(
      await FirstOpenPermissionsState.shouldShow(fullIntroShown: false),
      isFalse,
    );
    expect(
      await FirstOpenPermissionsState.shouldShow(fullIntroShown: true),
      isTrue,
    );
    await FirstOpenPermissionsState.markDone();
    expect(
      await FirstOpenPermissionsState.shouldShow(fullIntroShown: true),
      isFalse,
    );
  });

  test('من بدأ ولم يتم يستأنف ولو لم ير إنترو كاملاً', () async {
    await FirstOpenPermissionsState.markStarted(2);
    expect(
      await FirstOpenPermissionsState.shouldShow(fullIntroShown: false),
      isTrue,
    );
    expect(await FirstOpenPermissionsState.savedStep(), 2);
  });

  testWidgets('واحداً واحداً: طلب ثم تخطي ثم تخطي الكل', (
    WidgetTester tester,
  ) async {
    final _FakeGateway gateway = _FakeGateway();
    await tester.pumpWidget(
      _host(FirstOpenPermissionsSheet(gateway: gateway)),
    );
    await tester.pumpAndSettle();
    expect(find.text('خطوة 1 من 7'), findsOneWidget);
    expect(find.text('الإشعارات'), findsOneWidget);
    expect(find.textContaining('ذكر كل ٣ دقائق'), findsOneWidget);

    await tester.tap(find.text('السماح بالإشعارات'));
    await tester.pumpAndSettle();
    expect(gateway.requested, <FirstOpenPermissionStep>[
      FirstOpenPermissionStep.notifications,
    ]);
    expect(find.text('خطوة 2 من 7'), findsOneWidget);
    expect(find.text('المنبهات الدقيقة'), findsOneWidget);

    await tester.tap(find.text('تخطي هذا الإذن'));
    await tester.pumpAndSettle();
    expect(find.text('خطوة 3 من 7'), findsOneWidget);
    expect(find.text('موقعك'), findsOneWidget);

    await tester.tap(find.text('تخطي الكل'));
    await tester.pumpAndSettle();
    expect(
      await FirstOpenPermissionsState.shouldShow(fullIntroShown: true),
      isFalse,
    );
  });

  testWidgets('الممنوح أصلاً يتخطى وحده بلا طلب', (
    WidgetTester tester,
  ) async {
    final _FakeGateway gateway = _FakeGateway(
      satisfied: <FirstOpenPermissionStep>{
        FirstOpenPermissionStep.notifications,
        FirstOpenPermissionStep.exactAlarms,
        FirstOpenPermissionStep.preciseLocation,
        FirstOpenPermissionStep.publicStorage,
        FirstOpenPermissionStep.focusUsageAccess,
        FirstOpenPermissionStep.focusOverlay,
        FirstOpenPermissionStep.focusDoNotDisturb,
      },
    );
    await tester.pumpWidget(
      _host(FirstOpenPermissionsSheet(gateway: gateway)),
    );
    await tester.pumpAndSettle();
    expect(find.text('أهلاً بك في هامش المصحف'), findsOneWidget);
    expect(find.text('ابدأ'), findsOneWidget);
    expect(gateway.requested, isEmpty);
  });

  testWidgets('يستأنف من الخطوة المحفوظة بعد إغلاق في المنتصف', (
    WidgetTester tester,
  ) async {
    await FirstOpenPermissionsState.markStarted(3);
    final _FakeGateway gateway = _FakeGateway();
    await tester.pumpWidget(
      _host(FirstOpenPermissionsSheet(gateway: gateway)),
    );
    await tester.pumpAndSettle();
    expect(find.text('خطوة 4 من 7'), findsOneWidget);
    expect(find.text('ملفاتك الصوتية والصور'), findsOneWidget);
  });
}
