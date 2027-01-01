/// إصلاحا حازم العاجلان في «اليوم» والهيكل:
///
/// ١. تعليق فجأة عند فتح التطبيق في «اليوم»: كانت كل
/// بطاقة تنشئ مستودع مصحف جديداً بمثبت بذرة جديد،
/// فيعيد كل منها قراءة قاعدة البذرة كاملة وبصمتها
/// SHA-256 تزامنياً على خيط الواجهة عند أول استعلام،
/// ثلاث مرات (آية اليوم وآخر موضع والهيكل). الآن
/// مستودعات الهيكل المشتركة تمرر لليوم فالتحقق مرة
/// واحدة ويشارك مستقبله الجميع.
///
/// ٢. ترابط الصفحات تمريراً: كان مفتاح PageStorage على
/// نطاق الصفحة يجعل كل تمرير بلا مفتاح خاص داخلها
/// يتشارك معرّف تخزين واحداً، فيرث أي تمرير يعاد بناؤه
/// موضع غيره وينزل به. الآن لا مفتاح على النطاق
/// ومتحكمه لا يحفظ موضعه في التخزين، فكل صفحة وكل
/// تمرير داخلها مستقل تماماً.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio_player_service.dart';
import 'package:hamish_almushaf/core/audio/download_service.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/data/user_repository.dart';
import 'package:hamish_almushaf/features/home/today_screen.dart';
import 'package:hamish_almushaf/features/intro/intro_screen.dart';
import 'package:hamish_almushaf/features/shell/hamish_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/hamish_harness.dart';
import 'mushaf/fake_repositories.dart';

/// مستودع مصحف عدّاد: يثبت أن بطاقات اليوم تستعمل
/// النسخة المشتركة المحقونة نفسها لا نسخاً جديدة.
final class _CountingQuran implements QuranRepository {
  int ayahByRefCalls = 0;
  int ayahByIdCalls = 0;
  int surahCalls = 0;

  @override
  Future<Ayah> ayahByRef(int surahId, int ayahNo) async {
    ayahByRefCalls++;
    return fakeAyah(
      id: 2,
      surahId: surahId,
      ayahNo: ayahNo,
      textUthmani: 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ',
    );
  }

  @override
  Future<Ayah> ayahById(int ayahId) async {
    ayahByIdCalls++;
    return fakeAyah(
      id: ayahId,
      surahId: 1,
      ayahNo: 2,
      textUthmani: 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ',
    );
  }

  @override
  Future<Surah> surah(int surahId) async {
    surahCalls++;
    return fakeSurah(
      id: surahId,
      nameAr: 'الفاتحة',
      ayahCount: 7,
      startAyahId: 1,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// مستودع مستخدم عدّاد بآخر موضع محفوظ.
final class _CountingUser implements UserRepository {
  int lastPositionCalls = 0;

  @override
  Future<LastPosition?> lastPosition() async {
    lastPositionCalls++;
    return LastPosition(
      ayahId: 2,
      page: 1,
      updatedAt: DateTime.utc(2027),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() {
    mockHamishAudioChannels();
    addTearDown(AudioPlayerService.resetForTesting);
    addTearDown(DownloadService.resetForTesting);
  });

  testWidgets('تمرير يعاد بناؤه داخل الصفحة لا يرث موضع تمرير آخر فيها',
      (WidgetTester tester) async {
    bool showRail = false;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return Scaffold(
              body: HamishPageScrollScope(
                pageId: 'today',
                child: Column(
                  children: <Widget>[
                    Expanded(
                      child: ListView.builder(
                        primary: true,
                        itemExtent: 100,
                        itemCount: 50,
                        itemBuilder: (BuildContext c, int i) =>
                            Text('رئيسي $i'),
                      ),
                    ),
                    if (showRail)
                      SizedBox(
                        height: 200,
                        child: ListView.builder(
                          primary: false,
                          scrollDirection: Axis.horizontal,
                          itemExtent: 100,
                          itemCount: 50,
                          itemBuilder: (BuildContext c, int i) =>
                              Text('سكة $i'),
                        ),
                      ),
                  ],
                ),
              ),
              bottomNavigationBar: TextButton(
                onPressed: () => setState(() => showRail = !showRail),
                child: const Text('بدّل السكة'),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // مرّر الرئيسي لأسفل كثيراً، ثم ابنِ السكة من جديد:
    // كانت ترث ٩٠٠ من معرّف التخزين المشترك وتنزل بها.
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    final ScrollableState main =
        tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(main.position.pixels, greaterThan(300));
    final double mainOffset = main.position.pixels;

    await tester.tap(find.text('بدّل السكة'));
    await tester.pumpAndSettle();
    ScrollableState rail =
        tester.state<ScrollableState>(find.byType(Scrollable).last);
    expect(rail.position.pixels, 0,
        reason: 'السكة الجديدة ورثت موضع القائمة الرئيسية');

    // مرّر السكة، أعد بناءها، فتعود لصفرها ولا تمس الرئيسي.
    await tester.drag(find.byType(ListView).last, const Offset(-600, 0));
    await tester.pumpAndSettle();
    rail = tester.state<ScrollableState>(find.byType(Scrollable).last);
    expect(rail.position.pixels, greaterThan(100));
    await tester.tap(find.text('بدّل السكة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بدّل السكة'));
    await tester.pumpAndSettle();
    rail = tester.state<ScrollableState>(find.byType(Scrollable).last);
    expect(rail.position.pixels, 0);
    final ScrollableState mainAgain =
        tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(mainAgain.position.pixels, closeTo(mainOffset, 1));
  });

  testWidgets('اليوم تستعمل مستودع الهيكل المشترك نفسه بلا نسخ جديدة',
      (WidgetTester tester) async {
    final _CountingQuran quran = _CountingQuran();
    final _CountingUser user = _CountingUser();
    await pumpScreen(
      tester,
      HamishPageScrollScope(
        pageId: 'today',
        child: TodayScreen(
          onOpenReciters: () {},
          onOpenSettings: () {},
          quranRepository: quran,
          userRepository: user,
        ),
      ),
    );
    await settleLoading(tester);
    await tester.pump(const Duration(milliseconds: 600));

    // آية اليوم من النسخة المحقونة نفسها، بلا تعليق ولا فيض.
    expect(quran.ayahByRefCalls, 1);
    expect(hasText(tester, 'آية اليوم'), isTrue);
    expectNoLayoutException(tester, 'فتح اليوم');

    // انزل لآخر موضع: يقرأ من نسختي المستخدم والمصحف
    // المشتركتين نفسيهما، فلا مثبت بذرة جديد ولا بصمة
    // متزامنة ثانية عند الفتح.
    final Finder todayList = find.descendant(
      of: find.byType(TodayScreen),
      matching: find.byType(ListView),
    );
    for (int i = 0; i < 6 && user.lastPositionCalls == 0; i++) {
      await tester.drag(todayList.first, const Offset(0, -700));
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pump(const Duration(milliseconds: 600));
    expect(user.lastPositionCalls, 1);
    expect(quran.ayahByIdCalls, 1);
    expectNoLayoutException(tester, 'نزول اليوم لآخر موضع');
  });

  testWidgets('داخل الهيكل: تمرير اليوم لا ينزل القراء والعكس',
      (WidgetTester tester) async {
    await pumpScreen(
      tester,
      const HamishShell(),
      size: const Size(430, 932),
    );
    // أذونات أول فتح منجزة أصلاً عند حازم؛ بلا هذا يحجب
    // لوحها الأبواب في الاختبار وحده.
    SharedPreferences.setMockInitialValues(<String, Object>{
      'hamish_intro_seen': true,
      'hamish_first_open_permissions_done_v1': true,
    });
    final bool ready = await pumpUntil(
      tester,
      () =>
          find.byType(IntroScreen).evaluate().isEmpty &&
          kDoors.every((String d) => hasText(tester, d)),
    );
    expect(ready, isTrue, reason: 'الهيكل لم يصل إلى اليوم');
    await settleLoading(tester);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 400));

    // الهيكل مرر مستودعاته المشتركة لليوم فعلاً.
    final TodayScreen today =
        tester.widget<TodayScreen>(find.byType(TodayScreen));
    expect(today.quranRepository, isNotNull);
    expect(today.userRepository, isNotNull);
    expect(today.citiesRepository, isNotNull);

    double visibleVerticalOffset() {
      for (final Element e in find.byType(Scrollable).evaluate()) {
        final ScrollableState s =
            (e as StatefulElement).state as ScrollableState;
        if (s.position.axis == Axis.vertical &&
            s.position.maxScrollExtent > 0) {
          return s.position.pixels;
        }
      }
      return -1;
    }

    // مرّر اليوم لأسفل كثيراً.
    final Finder todayList = find.descendant(
      of: find.byType(TodayScreen),
      matching: find.byType(ListView),
    );
    await tester.drag(todayList.first, const Offset(0, -1000));
    await tester.pump(const Duration(milliseconds: 600));
    final double todayOffset = visibleVerticalOffset();
    expect(todayOffset, greaterThan(300),
        reason: 'اليوم لم تتمرر أصلاً: $todayOffset');

    // القراء تفتح من أولها، لا من موضع اليوم.
    await tapBottomLabel(tester, 'القراء');
    await settleLoading(tester);
    // انتظر اكتمال تحميل القراء حتى يصير لتمريرها مدى.
    await pumpUntil(tester, () => visibleVerticalOffset() >= 0);
    await tester.pump(const Duration(milliseconds: 600));
    expect(visibleVerticalOffset(), 0, reason: 'القراء فتحت منزلة بموضع اليوم');

    // مرّر القراء، ثم عد لليوم: موضعها محفوظ لها وحدها.
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -800),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final double recitersOffset = visibleVerticalOffset();
    expect(recitersOffset, greaterThan(100),
        reason: 'القراء لم تتمرر أصلاً: $recitersOffset');

    await tapBottomLabel(tester, 'اليوم');
    await settleLoading(tester);
    await tester.pump(const Duration(milliseconds: 600));
    expect(visibleVerticalOffset(), closeTo(todayOffset, 1),
        reason: 'موضع اليوم تبدل بتمرير القراء');

    // والعودة للمواقيت تجد موضعها كما تركته وحده.
    await tapBottomLabel(tester, 'القراء');
    await settleLoading(tester);
    await tester.pump(const Duration(milliseconds: 600));
    expect(visibleVerticalOffset(), closeTo(recitersOffset, 1),
        reason: 'موضع القراء تبدل بتمرير اليوم');
    // استنزف مؤقت استقرار إقلاع الهيكل (٢٠ ثانية) حتى
    // لا يبقى مؤقت معلقاً بعد تفكيك الشجرة.
    await tester.pump(const Duration(seconds: 25));
    expectNoLayoutException(tester, 'تبديل اليوم والقراء');
  });
}
