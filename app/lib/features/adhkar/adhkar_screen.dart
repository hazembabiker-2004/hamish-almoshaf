import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_binding.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_data.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_reciter_picker.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_reciter_player.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_tts.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_voice_picker.dart';
import 'package:hamish_almushaf/features/adhkar/dhikr_share_sheet.dart';
import 'package:hamish_almushaf/features/adhkar/frequent_dhikr_card.dart';
import 'package:hamish_almushaf/features/adhkar/hisn_al_muslim_sheet.dart';
import 'package:hamish_almushaf/features/adhkar/widgets/tasbih_counter.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// شاشة الأذكار بتجربة ظاهرة خطوة بخطوة: بطل «ابدأ من
/// هنا» بذكر الوقت وتقدم مجموعته وزر بدئها، ثم بحث في كل
/// الأذكار ومجموعات دوائر جنباً إلى جنب بعددها وتقدمها
/// ظاهرين وضغطها يصعد أذكارها من الأسفل، ثم سبحة كاملة،
/// ثم صوت الذكر (قراء حقيقيون ومتحدثو نطق الهاتف)، ثم
/// ذكر يرافق اليوم. كل خطوة مرقمة بعنوان يقول ما يفعل
/// المستخدم وما خطوته التالية، وبمساحات فارغة مريحة،
/// وأرقام عربية غير معكوسة، وبلا إنجليزي إلا اسم مصدر
/// ضروري. البيانات حقيقية من أصل محلي، والعدّ متزامن بين
/// الألواح والسبحة.
class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({
    super.key,
    this.repository,
    this.onOpenNamesDuas,
    this.ttsController,
    this.reciterController,
  });

  /// مستودع الأذكار الحقيقي يمرره الهيكل؛ بلا تمرير ينشأ هنا.
  final AdhkarRepository? repository;

  /// فتح أسماء الله الحسنى والأدعية والرقية، يمرره الهيكل.
  final VoidCallback? onOpenNamesDuas;

  /// متحكم استماع الأذكار؛ بلا تمرير ينشأ هنا لعمر الشاشة.
  final AdhkarTtsController? ttsController;

  /// متحكم قراء الأذكار الحقيقيين؛ بلا تمرير ينشأ هنا.
  final AdhkarReciterController? reciterController;

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  late final AdhkarRepository _repository =
      widget.repository ?? createAdhkarRepository();

  bool _loading = true;
  bool _failed = false;
  Map<AdhkarCategory, List<Dhikr>> _byCategory =
      const <AdhkarCategory, List<Dhikr>>{};
  late AdhkarCategory _category;
  Dhikr? _tasbihDhikr;
  final Map<Object, int> _cardCounts = <Object, int>{};
  final ScrollController _scrollController = ScrollController();
  late final AdhkarTtsController _tts =
      widget.ttsController ?? AdhkarTtsController();
  late final bool _ownsTts = widget.ttsController == null;
  late final AdhkarReciterController _reciters = widget.reciterController ??
      AdhkarReciterController(onBeforePlay: () => _tts.stop());
  late final bool _ownsReciters = widget.reciterController == null;
  final GlobalKey _tasbihKey = GlobalKey();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  /// ذكر أتمّته السبحة للتو: تصفيرها التلقائي بعد الانتقال لا
  /// يمحو عدد بطاقته المكتمل.
  Object? _tasbihJustCompletedId;

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    if (_ownsTts) {
      _tts.dispose();
    }
    if (_ownsReciters) {
      _reciters.dispose();
    }
    super.dispose();
  }

  /// إرسال ذكر إلى السبحة مع تمرير ظاهر إليها وإعلان لقارئ
  /// الشاشة، فلا يبدو الضغط بلا أثر (ع-5).
  void _sendToTasbih(Dhikr item) {
    setState(() => _tasbihDhikr = item);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? tasbihContext = _tasbihKey.currentContext;
      if (tasbihContext != null && mounted) {
        unawaited(
          Scrollable.ensureVisible(
            tasbihContext,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            alignment: 0.05,
          ),
        );
      }
    });
    SemanticsService.sendAnnouncement(
      View.of(context),
      'السبحة الآن على ذكر: ${_shortDhikr(item.text)}',
      TextDirection.rtl,
    );
  }

  String _shortDhikr(String text) =>
      text.length <= 48 ? text : '${text.substring(0, 48)}…';

  @override
  void initState() {
    super.initState();
    _category = adhkarOfTheTime(DateTime.now()).category;
    unawaited(_reciters.restore());
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final lists = await Future.wait<List<Dhikr>>(<Future<List<Dhikr>>>[
        for (final category in kAdhkarCategoryOrder)
          loadAdhkarCategory(_repository, category),
      ]);
      if (!mounted) {
        return;
      }
      final byCategory = <AdhkarCategory, List<Dhikr>>{
        for (var i = 0; i < kAdhkarCategoryOrder.length; i++)
          kAdhkarCategoryOrder[i]: lists[i],
      };
      setState(() {
        _byCategory = byCategory;
        _loading = false;
        _tasbihDhikr ??= _heroDhikr(byCategory);
      });
    } on Object {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  /// ذكر البطل المعروض: أقصر ذكر مكتمل المعنى في فئة
  /// الوقت (حتى ١٤٠ حرفاً) فيقرأ كاملاً بلا قص ولا يزاحم
  /// الصفحة، وإن لم يوجد فأول ذكر فيها.
  Dhikr? _heroDisplayDhikr() {
    final AdhkarCategory heroCategory =
        adhkarOfTheTime(DateTime.now()).category;
    final List<Dhikr> items = _byCategory[heroCategory] ?? const <Dhikr>[];
    for (final Dhikr item in items) {
      if (item.text.length <= 140) {
        return item;
      }
    }
    return items.isEmpty ? null : items.first;
  }

  /// ذكر البطل: أول ذكر في فئة الوقت، وإن خلت فأول ذكر متاح.
  Dhikr? _heroDhikr(Map<AdhkarCategory, List<Dhikr>> byCategory) {
    final heroCategory = adhkarOfTheTime(DateTime.now()).category;
    final heroItems = byCategory[heroCategory] ?? const <Dhikr>[];
    if (heroItems.isNotEmpty) {
      return heroItems.first;
    }
    for (final category in kAdhkarCategoryOrder) {
      final items = byCategory[category] ?? const <Dhikr>[];
      if (items.isNotEmpty) {
        return items.first;
      }
    }
    return null;
  }

  /// الذكر التالي لذكر السبحة في فئته نفسها، ويلف إلى أولها
  /// بعد آخرها فلا تقف السبحة عند نهاية الفئة.
  Dhikr? _nextDhikr(Dhikr current) {
    final items = _byCategory[current.category] ?? const <Dhikr>[];
    if (items.isEmpty) {
      return null;
    }
    final index = items.indexWhere((item) => item.id == current.id);
    if (index < 0) {
      return items.first;
    }
    return items[(index + 1) % items.length];
  }

  /// إتمام السبحة ينقلها إلى الذكر التالي في فئته ويجعل فئته
  /// هي المعروضة، فيرى المستخدم بطاقته وعدّها.
  void _onTasbihCompleted(Dhikr current) {
    final next = _nextDhikr(current);
    if (next == null || !mounted) {
      return;
    }
    setState(() {
      _tasbihJustCompletedId = current.id;
      _tasbihDhikr = next;
      _category = next.category;
    });
    if (mounted) {
      SemanticsService.sendAnnouncement(
        View.of(context),
        'أتممت ذكر ${_shortDhikr(current.text)}، تقبل الله. '
        'انتقلنا في السبحة إلى ${_shortDhikr(next.text)}',
        TextDirection.rtl,
      );
    }
  }

  /// كل عدّة في السبحة تحدّث عدّاد بطاقة ذكرها نفسه، فلا
  /// يتناقض عدد السبحة وعدد البطاقة أبداً.
  void _onTasbihCountChanged(Dhikr current, int count) {
    if (!mounted) {
      return;
    }
    if (count == 0 && _tasbihJustCompletedId == current.id) {
      _tasbihJustCompletedId = null;
      return;
    }
    if ((_cardCounts[current.id] ?? 0) == count) {
      return;
    }
    setState(() => _cardCounts[current.id] = count);
  }

  /// ضغط دائرة مجموعة: يصعد لوحها من الأسفل بنفس طريقة لوح
  /// القارئ والسور، وفيه أذكارها كاملة وعدّاد لكل ذكر وعدّاد
  /// تقدم المجموعة، فلا تظهر الأذكار إلا داخل لوح مجموعتها.
  void _openCategory(AdhkarCategory category) {
    setState(() => _category = category);
    final List<Dhikr> items = _byCategory[category] ?? const <Dhikr>[];
    showHamishSheet<void>(
      context: context,
      backgroundColor: AppColors.paper,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CategorySheet(
        category: category,
        items: items,
        counts: Map<Object, int>.of(_cardCounts),
        tasbihDhikrId: _tasbihDhikr?.id,
        onCountChanged: (Dhikr item, int count) {
          if (mounted) {
            setState(() => _cardCounts[item.id] = count);
          }
        },
        onOpenDhikr: _openDhikrSheet,
        onSendToTasbih: _sendToTasbih,
        tts: _tts,
        reciters: _reciters,
      ),
    );
  }

  /// ضغط دائرة ذكر: يصعد لوحه من الأسفل بنفس طريقة لوح
  /// القارئ والسور، فيه نصه كاملاً ومصدره وعدّاده متزامناً
  /// مع الشبكة والسبحة.
  void _openDhikrSheet(Dhikr item) {
    showHamishSheet<void>(
      context: context,
      backgroundColor: AppColors.paper,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _DhikrSheet(
        item: item,
        initialCount: _cardCounts[item.id] ?? 0,
        inTasbih: _tasbihDhikr?.id == item.id,
        onCountChanged: (int count) {
          if (mounted) {
            setState(() => _cardCounts[item.id] = count);
          }
        },
        onSendToTasbih: () => _sendToTasbih(item),
        tts: _tts,
        reciters: _reciters,
      ),
    );
  }

  /// دائرة مجموعة واحدة واسمها فقط، كدائرة القارئ واسمه:
  /// المختارة حلقتها بلون المسجد أسمك، وعدد أذكارها وتقدمها
  /// لقارئ الشاشة وحده لا نصاً زائداً في الشبكة.
  Widget _categoryTile(AdhkarCategory category) {
    final List<Dhikr> items = _byCategory[category] ?? const <Dhikr>[];
    final int doneItems = items.where((Dhikr item) {
      final int target = item.repeat < 1 ? 1 : item.repeat;
      return (_cardCounts[item.id] ?? 0) >= target;
    }).length;
    final bool selected = _category == category;
    final bool isTimeCategory =
        adhkarOfTheTime(DateTime.now()).category == category;
    return _CircleTile(
      icon: _categoryIcon(category),
      gradient: _categoryGradient(category),
      name: adhkarCategoryLabel(category),
      detail: '${adhkarDigits(items.length)} ذكراً · '
          'أتممت ${adhkarDigits(doneItems)}',
      progress: items.isEmpty ? 0 : doneItems / items.length,
      badge: isTimeCategory ? 'ابدأ هنا' : null,
      emphasized: selected,
      semanticsLabel: 'افتح فئة ${adhkarCategoryLabel(category)} من الأسفل، '
          'فيها ${adhkarDigits(items.length)} ذكراً، '
          'أتممت ${adhkarDigits(doneItems)} منها'
          '${isTimeCategory ? '، وهي مجموعة وقتك الآن' : ''}'
          '${selected ? '، وهي المختارة الآن' : ''}',
      selected: selected,
      onTap: () => _openCategory(category),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _failed) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: MarginFrame(
              marginLabel: 'الأذكار',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _failed
                        ? 'تعذر تجهيز الأذكار على هاتفك، حاول مرة أخرى.'
                        : 'لحظة هادئة… جارٍ تجهيز الأذكار على هاتفك.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      height: 1.7,
                      color: AppColors.ink,
                    ),
                  ),
                  if (_failed) ...[
                    const SizedBox(height: 16),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: FilledButton(
                        onPressed: () => unawaited(_load()),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.mosque,
                          foregroundColor: AppColors.paper,
                          textStyle: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: const Text('إعادة المحاولة'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    final heroDhikr = _heroDhikr(_byCategory);
    final tasbihDhikr = _tasbihDhikr ?? heroDhikr;
    final ({String title, AdhkarCategory category}) timeInfo =
        adhkarOfTheTime(DateTime.now());
    final List<Dhikr> timeItems =
        _byCategory[timeInfo.category] ?? const <Dhikr>[];
    final int timeDone = timeItems.where((Dhikr item) {
      final int target = item.repeat < 1 ? 1 : item.repeat;
      return (_cardCounts[item.id] ?? 0) >= target;
    }).length;

    // الخطوة الأولى: بطل «ابدأ من هنا» — أين يبدأ المستخدم
    // وما خطوته التالية، بلا بحث ولا تخمين.
    final Widget hero = _HeroCard(
      title: timeInfo.title,
      categoryLabel: adhkarCategoryLabel(timeInfo.category),
      categoryIcon: _categoryIcon(timeInfo.category),
      categoryGradient: _categoryGradient(timeInfo.category),
      dhikr: _heroDisplayDhikr(),
      done: timeDone,
      total: timeItems.length,
      onStart: () => _openCategory(timeInfo.category),
      onListen: _heroDisplayDhikr() == null
          ? null
          : () => unawaited(_listenDhikr(_heroDisplayDhikr()!)),
      isListening: () =>
          _heroDisplayDhikr() != null &&
          (_tts.speakingDhikrId == _heroDisplayDhikr()!.id ||
              _reciters.playingDhikrId == _heroDisplayDhikr()!.id),
      listenListenable: Listenable.merge(<Listenable>[_tts, _reciters]),
    );

    // الخطوة الثانية: بحث ومجموعات دوائر جنباً إلى جنب
    // بعددها وتقدمها ظاهرين، واختيار مجموعة يصعد أذكارها
    // من الأسفل، وبابا حصن المسلم والأسماء والأدعية.
    final Widget groupsStep = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _StepHeading(
          step: 2,
          title: 'اختر مجموعة أو ابحث عن ذكر',
          subtitle: 'اضغط أي مجموعة فتظهر أذكارها وعدّاداتها من الأسفل',
        ),
        _buildSearch(),
        const SizedBox(height: 20),
        _CircleGrid(
          tiles: <Widget>[
            for (final category in kAdhkarCategoryOrder)
              _categoryTile(category),
          ],
        ),
        const SizedBox(height: 20),
        _DoorRow(
          icon: HamishIcon.mushaf,
          title: 'حصن المسلم كاملاً',
          subtitle: 'أبوابه الـ${adhkarDigits(132)} · وقف لله تعالى',
          filled: true,
          onTap: () => unawaited(showHisnAlMuslimSheet(context)),
        ),
        if (widget.onOpenNamesDuas != null) ...[
          const SizedBox(height: 12),
          _DoorRow(
            icon: HamishIcon.lantern,
            title: 'أسماء الله الحسنى والأدعية والرقية',
            subtitle: 'أسماء وأدعية مأثورة بمعانيها',
            filled: false,
            onTap: widget.onOpenNamesDuas!,
          ),
        ],
      ],
    );

    // الخطوة الرابعة: صوت الذكر — قراء حقيقيون بدوائر
    // مميزة ومعاينة فورية، ومتحدثو نطق الهاتف ببطاقات
    // مميزة، فلا يتداخل صوتان أبداً.
    final Widget voiceStep = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _StepHeading(
          step: 4,
          title: 'اختر صوت الذكر',
          subtitle: 'اضغط أي صوت فتسمعه فوراً ويصير صوت أذكارك',
        ),
        AdhkarReciterPicker(
          controller: _reciters,
          onChoosePhone: () {
            unawaited(_reciters.stop());
            unawaited(_reciters.selectReciter(null));
            unawaited(_tts.previewVoice(_tts.voice));
          },
        ),
        const SizedBox(height: 16),
        AdhkarVoicePicker(
          controller: _tts,
          onChoose: () {
            // اختيار متحدث نطق يعيد الاستماع لنطق الهاتف
            // ويوقف صوت القارئ فلا يتداخل صوتان.
            unawaited(_reciters.stop());
            unawaited(_reciters.selectReciter(null));
          },
        ),
        _TtsNote(controller: _tts),
      ],
    );

    // الخطوة الخامسة: ذكر يرافق اليوم.
    const Widget frequentStep = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepHeading(
          step: 5,
          title: 'ذكر يرافق يومك',
          subtitle: 'إشعار ذكر قصير يأتيك وحده، وتوقفه متى شئت',
        ),
        FrequentDhikrCard(),
      ],
    );

    final Widget tasbihStep = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _StepHeading(
          step: 3,
          title: 'عدّ بالسبحة',
          subtitle: 'المس السبحة أو زر «عدّ مرة»، وعند الإتمام تنتقل للتالي',
        ),
        if (tasbihDhikr != null)
          KeyedSubtree(
            key: _tasbihKey,
            child: TasbihCounter(
              // مفتاح بالذكر: انتقال السبحة لذكر جديد يبدأ عدّه
              // من عدد بطاقته المحفوظ لا من صفر دائماً.
              key: ValueKey<Object>(tasbihDhikr.id),
              dhikrText: tasbihDhikr.text,
              initialTarget: tasbihDhikr.repeat < 1 ? 1 : tasbihDhikr.repeat,
              initialCount: _cardCounts[tasbihDhikr.id] ?? 0,
              onCompleted: () => _onTasbihCompleted(tasbihDhikr),
              onCountChanged: (count) =>
                  _onTasbihCountChanged(tasbihDhikr, count),
            ),
          ),
      ],
    );

    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 36),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool wide = constraints.maxWidth >= 900;
              if (wide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    HamishEntrance(index: 0, child: hero),
                    const SizedBox(height: 28),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 6,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              groupsStep,
                              const SizedBox(height: 28),
                              voiceStep,
                              const SizedBox(height: 28),
                              frequentStep,
                            ],
                          ),
                        ),
                        const SizedBox(width: 28),
                        Expanded(flex: 5, child: tasbihStep),
                      ],
                    ),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HamishEntrance(index: 0, child: hero),
                  const SizedBox(height: 28),
                  HamishEntrance(index: 1, child: groupsStep),
                  const SizedBox(height: 28),
                  HamishEntrance(index: 2, child: tasbihStep),
                  const SizedBox(height: 28),
                  HamishEntrance(index: 3, child: voiceStep),
                  const SizedBox(height: 28),
                  const HamishEntrance(index: 4, child: frequentStep),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// استماع ذكر واحد بصوت القارئ المختار إن غطاه، وإلا
  /// بنطق الهاتف بإعلان صادق، وبلا تداخل صوتين.
  Future<void> _listenDhikr(Dhikr item) async {
    if (_reciters.selectedReciter != null) {
      final bool handled = await _reciters.toggleDhikr(item);
      if (handled) {
        return;
      }
      _reciters.showMessage(
        'لا تسجيل عند ${_reciters.selectedReciter!.name} لهذا '
        'الذكر بعد، يقرأ بنطق هاتفك.',
      );
    }
    await _reciters.stop();
    await _tts.toggleDhikr(item);
  }

  /// بحث في كل الأذكار بلا تشكيل: حقل واضح ونتائج فورية
  /// تحته، كل نتيجة باسم ذكرها ومجموعتها وتكرارها،
  /// وضغطها يفتح ذكرها كبيراً وزرها يرسله إلى السبحة.
  Widget _buildSearch() {
    final String query = adhkarSearchKey(_searchQuery.trim());
    final List<Dhikr> results = query.isEmpty
        ? const <Dhikr>[]
        : <Dhikr>[
            for (final AdhkarCategory category in kAdhkarCategoryOrder)
              for (final Dhikr item in _byCategory[category] ?? const <Dhikr>[])
                if (adhkarSearchKey(item.text).contains(query) ||
                    adhkarSearchKey(adhkarCategoryLabel(category))
                        .contains(query))
                  item,
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _searchController,
          onChanged: (String value) => setState(() => _searchQuery = value),
          textInputAction: TextInputAction.search,
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
          decoration: InputDecoration(
            hintText: 'ابحث عن ذكر… مثل: سبحان الله',
            hintStyle: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.goldDark,
            ),
            prefixIcon: HamishIconView(
              icon: HamishIcon.search,
              size: 24,
              color: AppColors.mosque,
            ),
            suffixIcon: _searchQuery.isEmpty
                ? null
                : IconButton(
                    tooltip: 'امسح البحث',
                    icon: Icon(Icons.close_rounded, color: AppColors.clay),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  ),
            filled: true,
            fillColor: AppColors.paperWarm,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 18,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: AppColors.gold, width: 1.4),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: AppColors.gold, width: 1.4),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: AppColors.mosque, width: 2),
            ),
          ),
        ),
        AnimatedSize(
          duration: HamishMotion.durationFor(context, HamishMotion.section),
          curve: HamishMotion.enterCurve,
          alignment: Alignment.topCenter,
          child: query.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: results.isEmpty
                      ? Text(
                          'لا ذكر يطابق «$_searchQuery» — جرّب كلمة '
                          'أقصر من الذكر.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 15,
                            height: 1.7,
                            fontWeight: FontWeight.w700,
                            color: AppColors.goldDark,
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'وجدنا ${adhkarDigits(results.length)} ذكراً'
                              '${results.length > 30 ? ' — نعرض أول ${adhkarDigits(30)}' : ''}',
                              style: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.mosqueDark,
                              ),
                            ),
                            const SizedBox(height: 10),
                            for (final Dhikr item in results.take(30))
                              _SearchResultRow(
                                item: item,
                                onOpen: () => _openDhikrSheet(item),
                                onSendToTasbih: () => _sendToTasbih(item),
                              ),
                          ],
                        ),
                ),
        ),
      ],
    );
  }
}

/// عنوان خطوة مرقم: رقم الخطوة في دائرة ذهبية، وعنوان
/// يقول الفعل، وسطر يقول الخطوة التالية، فلا يضيع
/// المستخدم في الصفحة أبداً.
class _StepHeading extends StatelessWidget {
  const _StepHeading({
    required this.step,
    required this.title,
    required this.subtitle,
  });

  final int step;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[AppColors.gold, AppColors.goldDark],
              ),
              border: Border.all(color: AppColors.mosque, width: 1.4),
            ),
            child: Center(
              child: Text(
                adhkarDigits(step),
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.paperWarm,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 20,
                      height: 1.45,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    height: 1.6,
                    fontWeight: FontWeight.w600,
                    color: AppColors.goldDark,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// بطاقة البطل «ابدأ من هنا»: مجموعة وقتك الآن وذكر منها
/// كاملاً وتقدمك فيها وزر بدئها الكبير وزر استماعه، فأول
/// ما تراه العين هو الخطوة الأولى وزرها.
class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.title,
    required this.categoryLabel,
    required this.categoryIcon,
    required this.categoryGradient,
    required this.dhikr,
    required this.done,
    required this.total,
    required this.onStart,
    required this.onListen,
    required this.isListening,
    required this.listenListenable,
  });

  final String title;
  final String categoryLabel;
  final HamishIcon categoryIcon;
  final List<Color> categoryGradient;
  final Dhikr? dhikr;
  final int done;
  final int total;
  final VoidCallback onStart;
  final VoidCallback? onListen;
  final bool Function() isListening;
  final Listenable listenListenable;

  @override
  Widget build(BuildContext context) {
    final double progress = total == 0 ? 0 : done / total;
    final bool allDone = total > 0 && done >= total;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            categoryGradient.first.withValues(alpha: 0.16),
            AppColors.paperWarm,
          ],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.gold, width: 1.6),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.goldDark.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // التفاف لا صف قسري: شريحة «ابدأ من هنا» تلتف
          // نصاً داخل حد الشاشة عند خط كبير وتنزل المدالية
          // سطراً تالياً، بدل فيض مئات البكسلات يميناً.
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppColors.mosque,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '١ · ابدأ من هنا',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.paperWarm,
                  ),
                ),
              ),
              _DhikrMedallion(
                icon: categoryIcon,
                size: 62,
                gradient: categoryGradient,
                ringColor: AppColors.mosque,
                ringWidth: 2.6,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Semantics(
            header: true,
            child: Text(
              '$title — $categoryLabel',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 24,
                height: 1.5,
                fontWeight: FontWeight.w800,
                color: AppColors.mosqueDark,
              ),
            ),
          ),
          if (dhikr != null) ...[
            const SizedBox(height: 10),
            Text(
              dhikr!.text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 26,
                height: 1.9,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'يكرر ${repeatLabel(dhikr!.repeat)}'
              '${dhikrSourceLine(dhikr!).isEmpty ? '' : ' · ${dhikrSourceLine(dhikr!)}'}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.goldDark,
              ),
            ),
          ],
          const SizedBox(height: 16),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: progress),
            duration: HamishMotion.durationFor(context, HamishMotion.progress),
            curve: HamishMotion.enterCurve,
            builder: (BuildContext context, double value, Widget? child) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: value,
                  minHeight: 11,
                  backgroundColor: AppColors.mist,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    allDone ? AppColors.goldDark : AppColors.mosque,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Text(
            allDone
                ? 'أتممت $categoryLabel كلها، تقبّل الله — '
                    'اختر مجموعة أخرى أسفلاً أو أعدها'
                : 'أتممت ${adhkarDigits(done)} من ${adhkarDigits(total)} '
                    'في $categoryLabel',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: AppColors.mosqueDark,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: HamishPressable(
                  haptic: true,
                  child: FilledButton.icon(
                    onPressed: onStart,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.mosque,
                      foregroundColor: AppColors.paper,
                      minimumSize: const Size.fromHeight(62),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    icon: HamishIconView(
                      icon: HamishIcon.tasbih,
                      size: 24,
                      color: AppColors.paper,
                    ),
                    label: Text(
                      allDone
                          ? 'أعد $categoryLabel'
                          : done == 0
                              ? 'ابدأ $categoryLabel الآن'
                              : 'أكمل $categoryLabel',
                    ),
                  ),
                ),
              ),
              if (onListen != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ListenableBuilder(
                    listenable: listenListenable,
                    builder: (BuildContext context, Widget? child) {
                      final bool listening = isListening();
                      return HamishPressable(
                        haptic: true,
                        child: OutlinedButton.icon(
                          onPressed: onListen,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.mosqueDark,
                            backgroundColor: listening ? AppColors.mist : null,
                            side: BorderSide(
                              color: AppColors.mosque,
                              width: 1.5,
                            ),
                            minimumSize: const Size.fromHeight(62),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            textStyle: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          icon: Icon(
                            listening
                                ? Icons.stop_circle_outlined
                                : Icons.volume_up_outlined,
                            size: 22,
                          ),
                          label: Text(listening ? 'أوقف الصوت' : 'استمع'),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// صف باب كبير واضح: رمز في مدالية وعنوان وسطر شرح وسهم
/// فتح، بارتفاع لمس مريح ونظام واحد للبابين.
class _DoorRow extends StatelessWidget {
  const _DoorRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.filled,
    required this.onTap,
  });

  final HamishIcon icon;
  final String title;
  final String subtitle;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return HamishPressable(
      haptic: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: filled ? AppColors.mosque : AppColors.paperWarm,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: filled ? AppColors.mosqueDark : AppColors.gold,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: filled
                      ? AppColors.paperWarm.withValues(alpha: 0.16)
                      : AppColors.mist.withValues(alpha: 0.7),
                  border: Border.all(color: AppColors.gold, width: 1.6),
                ),
                child: Center(
                  child: HamishIconView(
                    icon: icon,
                    size: 27,
                    color: filled ? AppColors.paperWarm : AppColors.mosque,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16.5,
                        height: 1.5,
                        fontWeight: FontWeight.w800,
                        color: filled ? AppColors.paper : AppColors.mosqueDark,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 13.5,
                        height: 1.55,
                        fontWeight: FontWeight.w700,
                        color: filled
                            ? AppColors.paperWarm.withValues(alpha: 0.88)
                            : AppColors.goldDark,
                      ),
                    ),
                  ],
                ),
              ),
              HamishIconView(
                icon: HamishIcon.chevron,
                size: 22,
                color: filled ? AppColors.gold : AppColors.mosque,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// نتيجة بحث واحدة: اسم الذكر ومجموعته وتكراره، وضغطها
/// يفتحه كبيراً وزر السبحة بجانبها يرسله إليها مباشرة.
class _SearchResultRow extends StatelessWidget {
  const _SearchResultRow({
    required this.item,
    required this.onOpen,
    required this.onSendToTasbih,
  });

  final Dhikr item;
  final VoidCallback onOpen;
  final VoidCallback onSendToTasbih;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold, width: 1.2),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onOpen,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dhikrShortName(item.text),
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 19,
                        height: 1.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.mosqueDark,
                      ),
                    ),
                    Text(
                      '${adhkarCategoryLabel(item.category)} · '
                      'يكرر ${repeatLabel(item.repeat)}',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.goldDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: IconButton(
              tooltip: 'إلى السبحة',
              onPressed: onSendToTasbih,
              icon: HamishIconView(
                icon: HamishIcon.tasbih,
                size: 26,
                color: AppColors.mosque,
              ),
              style: IconButton.styleFrom(
                minimumSize: const Size(52, 52),
                backgroundColor: AppColors.mist.withValues(alpha: 0.65),
                side: BorderSide(color: AppColors.gold, width: 1.2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// أعمدة دوائر الأذكار بحسب العرض وخط النظام، بنفس حساب
/// صفحة القراء: ثلاثة على الهاتف، وأكثر على الشاشات
/// الواسعة، وأقل مع خط كبير.
int _circleColumns(double width, double textScale) {
  final int base = width >= 1024
      ? 6
      : width >= 760
          ? 5
          : width >= 540
              ? 4
              : width >= 300
                  ? 3
                  : 2;
  return textScale >= 1.6 && base > 2 ? base - 1 : base;
}

/// ارتفاع عنصر الدائرة: الدائرة والاسم بسطرين تحتها،
/// ويكبر مع خط النظام فلا يقص الاسم، كعنصر القارئ.
double _circleItemHeight(double width, int columns, double textScale) {
  final double itemWidth = (width - 14 * (columns - 1)) / columns;
  final double diameter = (itemWidth * 0.84).clamp(64, 104);
  return diameter + 10 + 13 + (17.5 * 1.45 * 2 + 12.5 * 1.5) * textScale + 4;
}

/// شبكة دوائر مجموعات الأذكار بنفس إيقاع شبكة القراء:
/// مسافات أفقية 14 ورأسية 18، وكل عنصر دائرة واسم فقط.
class _CircleGrid extends StatelessWidget {
  const _CircleGrid({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final double textScale = MediaQuery.textScalerOf(context).scale(1);
        final int columns = _circleColumns(width, textScale);
        final double itemWidth = (width - 14 * (columns - 1)) / columns;
        return Wrap(
          spacing: 14,
          runSpacing: 18,
          children: <Widget>[
            for (final Widget tile in tiles)
              SizedBox(
                width: itemWidth,
                height: _circleItemHeight(width, columns, textScale),
                child: RepaintBoundary(child: tile),
              ),
          ],
        );
      },
    );
  }
}

/// دائرة مجموعة مميزة بلونها ورمزها: حلقة تقدم حولها
/// تظهر ما أتممته منها، واسمها وعدد أذكارها وتقدمها
/// مكتوبين تحتها، وشارة «ابدأ هنا» لمجموعة وقتك، فتعرف
/// من نظرة واحدة أين تبدأ وأين وصلت.
class _CircleTile extends StatelessWidget {
  const _CircleTile({
    required this.icon,
    required this.gradient,
    required this.name,
    required this.detail,
    required this.progress,
    required this.semanticsLabel,
    required this.onTap,
    this.badge,
    this.emphasized = false,
    this.selected = false,
  });

  final HamishIcon icon;
  final List<Color> gradient;

  /// الاسم وحده تحت الدائرة، بسطرين كاسم القارئ.
  final String name;

  /// عدد الأذكار وما أتممته منها، ظاهراً لا لقارئ الشاشة وحده.
  final String detail;

  /// تقدم إتمام المجموعة (٠ إلى ١) حلقة حول الدائرة.
  final double progress;
  final String? badge;
  final String semanticsLabel;
  final VoidCallback onTap;
  final bool emphasized;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double diameter =
            math.min(104, math.max(64, constraints.maxWidth * 0.84));
        return Semantics(
          button: true,
          selected: selected,
          label: semanticsLabel,
          onTap: onTap,
          child: ExcludeSemantics(
            child: HamishPressable(
              haptic: true,
              child: InkWell(
                onTap: onTap,
                customBorder: const CircleBorder(),
                splashColor: AppColors.mist.withValues(alpha: 0.55),
                highlightColor: AppColors.mist.withValues(alpha: 0.35),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: progress),
                          duration: HamishMotion.durationFor(
                            context,
                            HamishMotion.progress,
                          ),
                          curve: HamishMotion.enterCurve,
                          builder:
                              (BuildContext context, double value, Widget? c) {
                            return SizedBox(
                              width: diameter + 10,
                              height: diameter + 10,
                              child: CircularProgressIndicator(
                                value: value <= 0 ? 0 : value,
                                strokeWidth: 4,
                                strokeCap: StrokeCap.round,
                                backgroundColor:
                                    AppColors.mist.withValues(alpha: 0.7),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  progress >= 1
                                      ? AppColors.goldDark
                                      : AppColors.mosque,
                                ),
                              ),
                            );
                          },
                        ),
                        _DhikrMedallion(
                          icon: icon,
                          size: diameter,
                          gradient: gradient,
                          ringColor:
                              emphasized ? AppColors.mosque : AppColors.gold,
                          ringWidth: emphasized ? 3.2 : 2.2,
                        ),
                        if (badge != null)
                          Positioned(
                            top: -8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.mosque,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AppColors.gold,
                                  width: 1.2,
                                ),
                              ),
                              child: Text(
                                badge!,
                                style: TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.paperWarm,
                                ),
                              ),
                            ),
                          ),
                        if (progress >= 1)
                          PositionedDirectional(
                            end: -2,
                            bottom: -2,
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.mosque,
                                border: Border.all(
                                  color: AppColors.gold,
                                  width: 1.6,
                                ),
                              ),
                              child: Center(
                                child: HamishIconView(
                                  icon: HamishIcon.check,
                                  size: 15,
                                  color: AppColors.paperWarm,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 17.5,
                        height: 1.45,
                        fontWeight: FontWeight.w700,
                        color: AppColors.mosqueDark,
                      ),
                    ),
                    Text(
                      detail,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 12.5,
                        height: 1.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.goldDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// مدالية دائرية كصورة القارئ في دائرته: تدرج ورقي هادئ
/// وحلقة خارجية وحلقة داخلية رفيعة وظل خفيف، ورمز إسلامي
/// كبير واضح داخلها بدل الصورة.
class _DhikrMedallion extends StatelessWidget {
  const _DhikrMedallion({
    required this.icon,
    this.size = 76,
    this.gradient,
    this.ringColor,
    this.ringWidth = 2.2,
  });

  final HamishIcon icon;
  final double size;

  /// تدرج المدالية المميز لصاحبها، وغيابه الورقي الهادئ.
  final List<Color>? gradient;

  /// لون الحلقة الخارجية، وغيابه الذهبي.
  final Color? ringColor;
  final double ringWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: gradient ??
              <Color>[
                AppColors.paperWarm,
                AppColors.mist,
              ],
        ),
        border:
            Border.all(color: ringColor ?? AppColors.gold, width: ringWidth),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.goldDark.withValues(alpha: 0.20),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: gradient == null
                ? AppColors.goldDark.withValues(alpha: 0.55)
                : AppColors.paperWarm.withValues(alpha: 0.55),
            width: 1.2,
          ),
        ),
        alignment: Alignment.center,
        child: HamishIconView(
          icon: icon,
          size: (size * 0.44).clamp(32, 56),
          color: gradient == null ? AppColors.mosqueDark : AppColors.paperWarm,
        ),
      ),
    );
  }
}

/// مقبض اللوح السفلي كما في لوح القارئ والسور.
class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 52,
        height: 5,
        decoration: BoxDecoration(
          color: AppColors.gold,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}

/// لوح مجموعة من الأسفل كلوح القارئ: دائرة رمزها واسمها،
/// وعدّاد تقدمها، وأذكارها كاملة كل ذكر ببطاقته: نصه كاملاً
/// ومصدره وتكراره وعدّاده (عدّ وتراجع وإلى السبحة) يعمل في
/// اللوح نفسه متزامناً مع السبحة، وضغط رأس الذكر يصعد لوحه
/// كبيراً بعدّاده كاملاً وتصفيره الآمن.
class _CategorySheet extends StatefulWidget {
  const _CategorySheet({
    required this.category,
    required this.items,
    required this.counts,
    required this.tasbihDhikrId,
    required this.onCountChanged,
    required this.onOpenDhikr,
    required this.onSendToTasbih,
    required this.tts,
    required this.reciters,
  });

  final AdhkarCategory category;
  final List<Dhikr> items;

  /// أعداد الأذكار لحظة فتح اللوح، ثم تتحدث حية مع عدّ اللوح.
  final Map<Object, int> counts;
  final Object? tasbihDhikrId;
  final void Function(Dhikr item, int count) onCountChanged;
  final void Function(Dhikr item) onOpenDhikr;
  final void Function(Dhikr item) onSendToTasbih;

  /// متحكم الاستماع المشترك مع الشاشة.
  final AdhkarTtsController tts;

  /// متحكم قراء الأذكار المشترك مع الشاشة.
  final AdhkarReciterController reciters;

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  late final Map<Object, int> _counts = Map<Object, int>.of(widget.counts);

  int _targetOf(Dhikr item) => item.repeat < 1 ? 1 : item.repeat;

  int _countOf(Dhikr item) => _counts[item.id] ?? 0;

  void _setCount(Dhikr item, int count) {
    setState(() => _counts[item.id] = count);
    widget.onCountChanged(item, count);
  }

  /// أول ذكر غير متم في المجموعة، لزر الذكر التالي في السبحة.
  Dhikr? get _nextUnfinished {
    for (final Dhikr item in widget.items) {
      if (_countOf(item) < _targetOf(item)) {
        return item;
      }
    }
    return null;
  }

  /// استماع المجموعة بصوت القارئ المختار إن وجد، وإلا
  /// بنطق الهاتف؛ وإن لم يغط القارئ أي ذكر منها قرئت
  /// كلها بنطق الهاتف بإعلان صادق، وبلا تداخل صوتين.
  Future<void> _listenCategory(List<Dhikr> items) async {
    if (widget.reciters.selectedReciter != null) {
      final int played = await widget.reciters.playCategory(items);
      if (played != 0) {
        return;
      }
      widget.reciters.showMessage(
        'لا تسجيل عند ${widget.reciters.selectedReciter!.name} '
        'لأذكار هذه المجموعة بعد، تقرأ بنطق هاتفك.',
      );
    }
    await widget.reciters.stop();
    await widget.tts.speakCategory(items);
  }

  @override
  Widget build(BuildContext context) {
    final List<Dhikr> items = widget.items;
    final int doneItems =
        items.where((Dhikr item) => _countOf(item) >= _targetOf(item)).length;
    final double progress = items.isEmpty ? 0 : doneItems / items.length;
    final Dhikr? nextUnfinished = _nextUnfinished;
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.88;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SheetHandle(),
              const SizedBox(height: 14),
              Center(
                child: _DhikrMedallion(
                  icon: _categoryIcon(widget.category),
                  gradient: _categoryGradient(widget.category),
                  size: 132,
                  ringColor: AppColors.mosque,
                  ringWidth: 3.2,
                ),
              ),
              const SizedBox(height: 14),
              Semantics(
                header: true,
                child: Text(
                  adhkarCategoryLabel(widget.category),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                label: 'تقدم ${adhkarCategoryLabel(widget.category)}: '
                    'أتممت ${adhkarDigits(doneItems)} من ${adhkarDigits(items.length)}',
                child: ExcludeSemantics(
                  child: Text(
                    'تقدم ${adhkarCategoryLabel(widget.category)} · '
                    'أتممت ${adhkarDigits(doneItems)} من ${adhkarDigits(items.length)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.goldDark,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: progress),
                duration:
                    HamishMotion.durationFor(context, HamishMotion.progress),
                curve: HamishMotion.enterCurve,
                builder: (BuildContext context, double value, Widget? child) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: value,
                      minHeight: 12,
                      backgroundColor: AppColors.mist,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(AppColors.mosque),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              Text(
                nextUnfinished == null
                    ? 'أتممت المجموعة كلها، تقبّل الله'
                    : 'عدّ كل ذكر حتى يكتمل، وذكرك التالي مميز '
                        'بشارة «التالي» أسفلاً',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.65,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 14),
              if (items.isNotEmpty)
                ListenableBuilder(
                  listenable: Listenable.merge(
                    <Listenable>[widget.tts, widget.reciters],
                  ),
                  builder: (BuildContext context, Widget? child) {
                    final bool speaking = widget.tts.speakingCategory ||
                        widget.reciters.playingCategory;
                    return ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: OutlinedButton.icon(
                        onPressed: () => unawaited(_listenCategory(items)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.mosqueDark,
                          backgroundColor:
                              speaking ? AppColors.mist : AppColors.paperWarm,
                          side: BorderSide(
                            color: AppColors.mosque,
                            width: 1.4,
                          ),
                          textStyle: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        icon: Icon(
                          speaking
                              ? Icons.stop_circle_outlined
                              : Icons.volume_up_outlined,
                        ),
                        label: Text(
                          speaking
                              ? 'أوقف الاستماع'
                              : 'استمع لأذكار هذه المجموعة',
                        ),
                      ),
                    );
                  },
                ),
              _TtsNote(controller: widget.tts),
              _ReciterNote(controller: widget.reciters),
              const SizedBox(height: 18),
              if (items.isEmpty)
                Text(
                  'لا أذكار في هذه الفئة بعد.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.goldDark,
                  ),
                )
              else
                for (final Dhikr item in items)
                  _dhikrCard(
                    context,
                    item,
                    isNext: nextUnfinished?.id == item.id,
                  ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: FilledButton.icon(
                  onPressed: nextUnfinished == null
                      ? null
                      : () {
                          Navigator.of(context).pop();
                          widget.onSendToTasbih(nextUnfinished);
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.mosque,
                    foregroundColor: AppColors.paper,
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  icon: HamishIconView(
                    icon: nextUnfinished == null
                        ? HamishIcon.check
                        : HamishIcon.tasbih,
                    size: 24,
                    color: AppColors.paper,
                  ),
                  label: Text(
                    nextUnfinished == null
                        ? 'أتممت أذكار هذه الفئة، تقبّل الله'
                        : 'الذكر التالي في السبحة',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.mosqueDark,
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('إغلاق'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// بطاقة ذكر واحد في لوح مجموعته: رأس بمدالية واسمه المختصر
  /// يفتح لوحه كبيراً، ونصه كاملاً ومصدره وتكراره، وعدّاده
  /// يعمل هنا (عدّ وتراجع وإلى السبحة) متزامناً مع السبحة.
  Widget _dhikrCard(BuildContext context, Dhikr item, {bool isNext = false}) {
    final int target = _targetOf(item);
    final int count = _countOf(item);
    final bool done = count >= target;
    final bool inTasbih = widget.tasbihDhikrId == item.id;
    final String sourceLine = dhikrSourceLine(item);
    final String shortText =
        item.text.length <= 48 ? item.text : '${item.text.substring(0, 48)}…';
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(
          color: done
              ? AppColors.mosque
              : isNext || inTasbih
                  ? AppColors.goldDark
                  : AppColors.gold,
          width: done || isNext || inTasbih ? 1.8 : 1.2,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            selected: inTasbih,
            label: 'افتح الذكر كبيراً: $shortText، '
                '${done ? 'أتممته، عددك ${adhkarDigits(count)} من ${adhkarDigits(target)}' : 'عددك ${adhkarDigits(count)} من ${adhkarDigits(target)}'}'
                '${inTasbih ? '، وهو في السبحة الآن' : ''}',
            onTap: () {
              Navigator.of(context).pop();
              widget.onOpenDhikr(item);
            },
            child: ExcludeSemantics(
              child: InkWell(
                onTap: () {
                  Navigator.of(context).pop();
                  widget.onOpenDhikr(item);
                },
                borderRadius: BorderRadius.circular(14),
                child: Row(
                  children: [
                    _DhikrMedallion(
                      icon: _dhikrIcon(item),
                      gradient: _categoryGradient(item.category),
                      size: 60,
                      ringColor: done
                          ? AppColors.mosque
                          : inTasbih
                              ? AppColors.goldDark
                              : AppColors.gold,
                      ringWidth: done || inTasbih ? 3.2 : 2.2,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dhikrShortName(item.text),
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 19,
                              height: 1.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.mosqueDark,
                            ),
                          ),
                          Text(
                            'يكرر ${repeatLabel(item.repeat)}'
                            '${sourceLine.isEmpty ? '' : ' · $sourceLine'}',
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              height: 1.6,
                              color: AppColors.goldDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isNext && !done)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.mosque,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'التالي',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.paperWarm,
                          ),
                        ),
                      )
                    else if (done)
                      Text(
                        '✓ أتممته',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.mosque,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            item.text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 23,
              height: 1.9,
              color: AppColors.mosqueDark,
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            label: done
                ? 'أتممت هذا الذكر، عددك ${adhkarDigits(count)} من ${adhkarDigits(target)}'
                : 'عددك ${adhkarDigits(count)} من ${adhkarDigits(target)}',
            child: ExcludeSemantics(
              child: Text(
                done
                    ? 'أتممت هذا الذكر، تقبّل الله · عددك ${adhkarDigits(count)} من ${adhkarDigits(target)}'
                    : 'عددك ${adhkarDigits(count)} من ${adhkarDigits(target)}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.mosqueDark,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(
              begin: 0,
              end: (count / target).clamp(0.0, 1.0),
            ),
            duration: HamishMotion.durationFor(context, HamishMotion.progress),
            curve: HamishMotion.curve,
            builder: (BuildContext context, double value, Widget? child) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: value,
                  minHeight: 10,
                  backgroundColor: AppColors.mist,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    done ? AppColors.goldDark : AppColors.mosque,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: FilledButton(
              onPressed: () => _setCount(item, count + 1),
              style: FilledButton.styleFrom(
                backgroundColor: done ? AppColors.mosqueDark : AppColors.mosque,
                foregroundColor: AppColors.paper,
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(done ? 'زد مرة أخرى' : 'عدّ مرة'),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: OutlinedButton(
                    onPressed:
                        count == 0 ? null : () => _setCount(item, count - 1),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.mosqueDark,
                      side: BorderSide(color: AppColors.goldDark),
                      textStyle: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: const Text('تراجع مرة'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onSendToTasbih(item);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.mosque,
                      backgroundColor: inTasbih ? AppColors.mist : null,
                      side: BorderSide(
                        color: AppColors.mosque,
                        width: 1.4,
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: Text(inTasbih ? 'في السبحة الآن' : 'إلى السبحة'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _DhikrListenShareRow(
              item: item, tts: widget.tts, reciters: widget.reciters),
        ],
      ),
    );
  }
}

/// صف استماع الذكر ومشاركته صورة وتنزيلها، في بطاقة الذكر
/// ولوحه الكبير معاً. الاستماع بصوت القارئ المختار إن غطى
/// هذا الذكر، وإلا بنطق الهاتف بإعلان صادق، وبلا تداخل
/// صوتين أبداً.
class _DhikrListenShareRow extends StatelessWidget {
  const _DhikrListenShareRow({
    required this.item,
    required this.tts,
    required this.reciters,
  });

  final Dhikr item;
  final AdhkarTtsController tts;
  final AdhkarReciterController reciters;

  Future<void> _listen() async {
    if (reciters.selectedReciter != null) {
      final bool handled = await reciters.toggleDhikr(item);
      if (handled) {
        return;
      }
      reciters.showMessage(
        'لا تسجيل عند ${reciters.selectedReciter!.name} لهذا '
        'الذكر بعد، يقرأ بنطق هاتفك.',
      );
    }
    await reciters.stop();
    await tts.toggleDhikr(item);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ListenableBuilder(
            listenable: Listenable.merge(<Listenable>[tts, reciters]),
            builder: (BuildContext context, Widget? child) {
              final bool speaking = tts.speakingDhikrId == item.id ||
                  reciters.playingDhikrId == item.id;
              return ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: OutlinedButton.icon(
                  onPressed: () => unawaited(_listen()),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.mosqueDark,
                    backgroundColor: speaking ? AppColors.mist : null,
                    side: BorderSide(color: AppColors.mosque, width: 1.4),
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  icon: Icon(
                    speaking
                        ? Icons.stop_circle_outlined
                        : Icons.volume_up_outlined,
                  ),
                  label: Text(speaking ? 'أوقف الصوت' : 'استمع للذكر'),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: OutlinedButton.icon(
              onPressed: () =>
                  unawaited(showDhikrShareSheet(context, dhikr: item)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.mosqueDark,
                side: BorderSide(color: AppColors.goldDark, width: 1.4),
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              icon: const Icon(Icons.image_outlined),
              label: const Text('مشاركة وتنزيل صورة'),
            ),
          ),
        ),
      ],
    );
  }
}

/// رسالة قارئ الأذكار الصادقة وزر إيقاف صوته، تظهر حيث
/// ضغط المستخدم الاستماع في لوح المجموعة ولوح الذكر.
class _ReciterNote extends StatelessWidget {
  const _ReciterNote({required this.controller});

  final AdhkarReciterController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? child) {
        final String? message = controller.message;
        if (message == null && !controller.isPlaying) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (message != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14.5,
                      height: 1.7,
                      fontWeight: FontWeight.w800,
                      color: AppColors.clay,
                    ),
                  ),
                ),
              if (controller.isPlaying) ...[
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: OutlinedButton.icon(
                    onPressed: () => unawaited(controller.stop()),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.clay,
                      side: BorderSide(color: AppColors.clay, width: 1.4),
                      textStyle: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: const Text('أوقف صوت القارئ'),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// رسالة الاستماع الصادقة وزر إيقاف الصوت وإعدادات النطق
/// عند غياب صوت عربي، تظهر حيث ضغط المستخدم الاستماع.
class _TtsNote extends StatelessWidget {
  const _TtsNote({required this.controller});

  final AdhkarTtsController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? child) {
        final String? message = controller.message;
        if (message == null && !controller.isSpeaking) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (message != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14.5,
                      height: 1.7,
                      fontWeight: FontWeight.w800,
                      color: AppColors.clay,
                    ),
                  ),
                ),
              if (controller.arabicVoiceMissing) ...[
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: OutlinedButton(
                    onPressed: () => unawaited(controller.openTtsSettings()),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.mosqueDark,
                      side: BorderSide(color: AppColors.mosque, width: 1.4),
                      textStyle: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: const Text('فتح إعدادات النطق في النظام'),
                  ),
                ),
              ],
              if (controller.isSpeaking) ...[
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: OutlinedButton.icon(
                    onPressed: () => unawaited(controller.stop()),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.clay,
                      side: BorderSide(color: AppColors.clay, width: 1.4),
                      textStyle: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: const Text('أوقف الصوت'),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// لوح ذكر من الأسفل كلوح القارئ والسور: دائرة رمزه واسمه،
/// ونصه كاملاً كبيراً ومصدره ودرجته وتكراره، وعدّاده كاملاً
/// (عدّ وتراجع وتصفير آمن وإلى السبحة) متزامناً مع الشبكة
/// خلفه ومع السبحة.
class _DhikrSheet extends StatefulWidget {
  const _DhikrSheet({
    required this.item,
    required this.initialCount,
    required this.inTasbih,
    required this.onCountChanged,
    required this.onSendToTasbih,
    required this.tts,
    required this.reciters,
  });

  final Dhikr item;
  final int initialCount;
  final bool inTasbih;
  final void Function(int count) onCountChanged;
  final VoidCallback onSendToTasbih;

  /// متحكم الاستماع المشترك مع الشاشة.
  final AdhkarTtsController tts;

  /// متحكم قراء الأذكار المشترك مع الشاشة.
  final AdhkarReciterController reciters;

  @override
  State<_DhikrSheet> createState() => _DhikrSheetState();
}

class _DhikrSheetState extends State<_DhikrSheet> {
  late int _count = widget.initialCount;

  Dhikr get item => widget.item;

  int get _target => item.repeat < 1 ? 1 : item.repeat;

  bool get _done => _count >= _target;

  void _setCount(int count) {
    setState(() => _count = count);
    widget.onCountChanged(count);
  }

  Future<void> _confirmReset() async {
    final bool? confirmed = await showHamishDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.paper,
        title: Text(
          'تصفير عدّ هذا الذكر؟',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        content: Text(
          'عددك الآن ${adhkarDigits(_count)}، وسيعود إلى صفر. هل أنت متأكد؟',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            height: 1.6,
            color: AppColors.ink,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(
              minimumSize: const Size(96, 56),
              foregroundColor: AppColors.mosque,
              textStyle: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: const Text('إبقاء العدد'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              minimumSize: const Size(96, 56),
              backgroundColor: AppColors.clay,
              foregroundColor: AppColors.paper,
              textStyle: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: const Text('نعم، صفّر'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      _setCount(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String sourceLine = dhikrSourceLine(item);
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.88;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SheetHandle(),
              const SizedBox(height: 14),
              Center(
                child: _DhikrMedallion(
                  icon: _dhikrIcon(item),
                  gradient: _categoryGradient(item.category),
                  size: 132,
                  ringColor: _done ? AppColors.mosque : AppColors.gold,
                  ringWidth: _done ? 3.2 : 2.4,
                ),
              ),
              const SizedBox(height: 14),
              Semantics(
                header: true,
                child: Text(
                  dhikrShortName(item.text),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 22,
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosqueDark,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                item.text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 29,
                  height: 1.9,
                  color: AppColors.mosqueDark,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'يكرر ${repeatLabel(item.repeat)}'
                '${sourceLine.isEmpty ? '' : ' · $sourceLine'}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 18),
              Semantics(
                liveRegion: true,
                label: _done
                    ? 'أتممت هذا الذكر، عددك ${adhkarDigits(_count)} من ${adhkarDigits(_target)}'
                    : 'عددك ${adhkarDigits(_count)} من ${adhkarDigits(_target)}',
                child: ExcludeSemantics(
                  child: Text(
                    _done
                        ? 'أتممت هذا الذكر، تقبّل الله · عددك ${adhkarDigits(_count)} من ${adhkarDigits(_target)}'
                        : 'عددك ${adhkarDigits(_count)} من ${adhkarDigits(_target)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  begin: 0,
                  end: (_count / _target).clamp(0.0, 1.0),
                ),
                duration:
                    HamishMotion.durationFor(context, HamishMotion.progress),
                curve: HamishMotion.curve,
                builder: (BuildContext context, double value, Widget? child) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: value,
                      minHeight: 12,
                      backgroundColor: AppColors.mist,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _done ? AppColors.goldDark : AppColors.mosque,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 64),
                child: FilledButton(
                  onPressed: () => _setCount(_count + 1),
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        _done ? AppColors.mosqueDark : AppColors.mosque,
                    foregroundColor: AppColors.paper,
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: Text(_done ? 'زد مرة أخرى' : 'عدّ مرة'),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: OutlinedButton(
                        onPressed:
                            _count == 0 ? null : () => _setCount(_count - 1),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.mosqueDark,
                          side: BorderSide(color: AppColors.goldDark),
                          textStyle: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: const Text('تراجع مرة'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: OutlinedButton(
                        onPressed: _count == 0
                            ? null
                            : () => unawaited(_confirmReset()),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.clay,
                          side: BorderSide(color: AppColors.clay),
                          textStyle: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: const Text('صفّر عدّ هذا الذكر'),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _DhikrListenShareRow(
                  item: item, tts: widget.tts, reciters: widget.reciters),
              _TtsNote(controller: widget.tts),
              _ReciterNote(controller: widget.reciters),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onSendToTasbih();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.mosque,
                    backgroundColor: widget.inTasbih ? AppColors.mist : null,
                    side: BorderSide(
                      color: AppColors.mosque,
                      width: 1.4,
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: Text(
                    widget.inTasbih ? 'في السبحة الآن' : 'إلى السبحة',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.mosqueDark,
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('إغلاق'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// أيقونة مدالية الفئة.
HamishIcon _categoryIcon(AdhkarCategory category) => switch (category) {
      AdhkarCategory.morning => HamishIcon.today,
      AdhkarCategory.evening => HamishIcon.lantern,
      AdhkarCategory.afterPrayer => HamishIcon.minaret,
      AdhkarCategory.sleep => HamishIcon.star,
      AdhkarCategory.istighfar => HamishIcon.tasbih,
      AdhkarCategory.ruqyah => HamishIcon.mushaf,
    };

/// تدرج مدالية كل مجموعة مميزاً لها: صباح ذهبي ومساء
/// ليلي وبعد صلاة أخضر ونوم عميق واستغفار هادئ ورقية
/// طيني، فتميز المجموعات بلونها قبل قراءة اسمها.
List<Color> _categoryGradient(AdhkarCategory category) => switch (category) {
      AdhkarCategory.morning => const <Color>[
          Color(0xFFC9A44C),
          Color(0xFF7A5A16),
        ],
      AdhkarCategory.evening => const <Color>[
          Color(0xFF31556B),
          Color(0xFF122A3A),
        ],
      AdhkarCategory.afterPrayer => const <Color>[
          Color(0xFF2E7D5B),
          Color(0xFF0E3B2A),
        ],
      AdhkarCategory.sleep => const <Color>[
          Color(0xFF4A4E7A),
          Color(0xFF23244A),
        ],
      AdhkarCategory.istighfar => const <Color>[
          Color(0xFF5B7A8C),
          Color(0xFF2C4552),
        ],
      AdhkarCategory.ruqyah => const <Color>[
          Color(0xFFB4664A),
          Color(0xFF6E3520),
        ],
    };

/// أيقونة مدالية الذكر بحسب فئته.
HamishIcon _dhikrIcon(Dhikr item) => _categoryIcon(item.category);

/// اسم الذكر المختصر في رأس بطاقته بلوح مجموعته:
/// أول خمس كلمات من نصه بلا تشكيل ولا علامات وقف، والنص
/// المشكول كاملاً تحت الاسم في البطاقة نفسها.
String dhikrShortName(String text) {
  final StringBuffer plain = StringBuffer();
  for (final int rune in text.runes) {
    if (rune >= 0x064B && rune <= 0x065F ||
        rune == 0x0670 ||
        rune >= 0x06D6 && rune <= 0x06ED ||
        rune == 0x0640) {
      continue;
    }
    plain.writeCharCode(rune);
  }
  final List<String> words = plain
      .toString()
      .replaceAll(RegExp(r'[ۚۖۗۘۙۜ۝،؛:.!?؟«»()\[\]{}"﴿﴾]'), ' ')
      .split(RegExp(r'\s+'))
      .where((String word) => word.trim().isNotEmpty)
      .toList();
  if (words.isEmpty) {
    return text.trim();
  }
  return words.take(5).join(' ');
}
