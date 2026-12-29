import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/basmala.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/reciters/live_follow.dart';

/// صفحة مصحف بهامش حيّ افتراضية كسولة: آيات السورة بالنص
/// العثماني الحرفي من بيانات Tanzil كما هو دون أي تغيير،
/// ولا يبنى منها إلا ما حول الشاشة مهما كبرت السورة، ففتح
/// البقرة بآياتها الـ286 فوري كفتح سورة قصيرة. كل آية في
/// حدود رسم معزولة فلا يعاد رسم جاراتها مع التظليل.
/// مميزات الآية المختارة شريط متحرك أسفل الصفحة لا ثابت:
/// يظهر عند اختيار آية أو فتحها من البحث، وينسحب بسلاسة
/// عند التمرير للقراءة، ويعود بالتمرير عكساً أو بضغط
/// «مميزات الآية» أو بسحبه، فلا يزاحم النص أبداً: السابق
/// والتالي، استمع وتابع مع شيخ، تفسير، كلمة كلمة، علامة،
/// مشاركة. كل ميزة تحتاج مساحة تظهر من الأسفل بأنيميشن
/// إسلامي سلس (انظر ayah_feature_sheet.dart).
///
/// متابعة التلاوة الحية: الآية الجارية تظلَّل ويمسح
/// التظليل كلمتها الحالية من أول حرفها إلى آخره مسحاً
/// متدرجاً يقطع الحرف نفسه بنسبة ما نطق منه، متزامناً
/// مع موضع الصوت إطاراً بإطار، ويقف حيث يقف القارئ.
/// الصفحة تمرر إلى الآية الجارية بهدوء كلما تقدمت.
/// البسملة المدمجة في الآية الأولى تعرض عنواناً بفصل عرض
/// فقط (انظر splitBasmalaForDisplay)، والفاتحة بسملتها
/// آيتها الأولى فتبقى آية مرقمة كما هي.
class AyahPage extends StatefulWidget {
  const AyahPage({
    super.key,
    required this.surah,
    required this.ayahs,
    required this.basmalaText,
    required this.selectedAyahId,
    required this.bookmarkedAyahIds,
    required this.onSelectAyah,
    required this.onTafsir,
    required this.onWordByWord,
    required this.onToggleBookmark,
    required this.onShare,
    required this.onListen,
    this.followAyahId,
    this.followWordIndex = -1,
    this.followFraction = 0,
    this.followFractionListenable,
    this.isListening = false,
    this.revealSelectedToken = 0,
  });

  final Surah surah;
  final List<Ayah> ayahs;

  /// نص البسملة الحرفي (الآية 1:1) لفصل العرض فقط.
  final String basmalaText;
  final int selectedAyahId;
  final Set<int> bookmarkedAyahIds;
  final ValueChanged<Ayah> onSelectAyah;
  final VoidCallback onTafsir;
  final VoidCallback onWordByWord;
  final VoidCallback onToggleBookmark;
  final VoidCallback onShare;

  /// فتح لوح الاستماع والمتابعة من الأسفل لاختيار الشيخ،
  /// أو إيقاف المتابعة إن كانت جارية (يقرره المصحف).
  final VoidCallback onListen;

  /// آية التلاوة الجارية الآن في هذه السورة إن وجدت، تظلَّل
  /// وتضاء كلمتها ويمرر إليها؛ `null` بلا متابعة جارية.
  final int? followAyahId;

  /// كلمة الآية الجارية الحالية، و-1 بلا كلمة مضاءة بعد.
  final int followWordIndex;

  /// كسر تقدم الآية الجارية 0..1 لشريط تقدمها الرفيع.
  final double followFraction;

  /// كسر تقدم الآية الجارية حياً إطاراً بإطار أثناء
  /// التشغيل: به يتحرك مسح التظليل داخل الكلمة والحرف
  /// بسلاسة كاملة، ويعاد بناء سطر الآية الجارية وحده
  /// لا الصفحة كلها. غيابه يستعمل [followFraction].
  final ValueListenable<double>? followFractionListenable;

  /// هل المتابعة جارية الآن (تشغيل أو توقف مؤقت)؟
  final bool isListening;

  /// عدّاد طلب إظهار الآية المختارة: يزيده المصحف عند فتح
  /// سورة أو آية من البحث أو آخر موضع، فتمرر الصفحة إلى
  /// الآية نفسها ولو كانت عميقة في سورة كبيرة، ويظهر شريط
  /// مميزاتها. اختيار آية بالضغط لا يحتاجه.
  final int revealSelectedToken;

  @override
  State<AyahPage> createState() => _AyahPageState();
}

class _AyahPageState extends State<AyahPage> {
  final Map<int, GlobalKey> _ayahKeys = <int, GlobalKey>{};

  late final ScrollController _scrollController;
  bool _controllerReady = false;

  /// شريط المميزات ظاهر الآن؟ يظهر عند الفتح والاختيار،
  /// وينسحب عند التمرير للقراءة، ويعود متى سمحت الفرصة:
  /// تمرير عكسي، أو ضغط آية، أو زر «مميزات الآية».
  bool _featuresVisible = true;
  double _downDistance = 0;
  double _upDistance = 0;
  bool _programmaticReveal = false;

  /// مهلة بقاء الشريط بعد طلبه صراحة، فلا يخفيه زخم
  /// تمرير ما زال يجري لحظة ضغط زر إظهاره.
  bool _holdFeatures = false;
  Timer? _holdTimer;
  final GlobalKey _listKey = GlobalKey();
  double _pageWidth = 390;

  // فهارس مخزنة لقائمة الآيات الحالية: موضع كل آية وطولها
  // الفعّال، تبنى مرة واحدة لكل قائمة لا مع كل إطار، فلا
  // بحث خطي في 286 آية عند كل بناء أو اختيار.
  List<Ayah>? _indexedAyahs;
  Map<int, int> _indexByAyahId = const <int, int>{};
  List<int> _effectiveLengths = const <int>[];

  // مواضع تمرير مقدّرة لكل آية عند عرض وخط بعينهما، مخزنة
  // حتى يقفز الفتح إلى آية عميقة فوراً ثم يصحح موضعها
  // بدقة بعد بنائها، بلا بناء ما قبلها من آيات.
  List<Ayah>? _offsetAyahs;
  double _offsetWidth = 0;
  double _offsetTextScale = 0;
  List<double> _offsets = const <double>[];

  void _ensureIndex() {
    if (identical(_indexedAyahs, widget.ayahs)) {
      return;
    }
    _indexedAyahs = widget.ayahs;
    _indexByAyahId = <int, int>{
      for (int i = 0; i < widget.ayahs.length; i++) widget.ayahs[i].id: i,
    };
    _effectiveLengths = <int>[
      for (final Ayah ayah in widget.ayahs) _effectiveLength(ayah.textUthmani),
    ];
    _offsetAyahs = null;
  }

  /// طول النص بلا تشكيل ولا علامات وقف، لتقدير عدد أسطره.
  static int _effectiveLength(String text) {
    int length = 0;
    for (final int rune in text.runes) {
      if (rune >= 0x064B && rune <= 0x065F ||
          rune == 0x0670 ||
          rune >= 0x06D6 && rune <= 0x06ED ||
          rune == 0x0640) {
        continue;
      }
      length++;
    }
    return length;
  }

  int get _selectedIndex {
    _ensureIndex();
    return _indexByAyahId[widget.selectedAyahId] ??
        (widget.ayahs.isEmpty ? -1 : 0);
  }

  Ayah? get _selected {
    final int index = _selectedIndex;
    return index < 0 ? null : widget.ayahs[index];
  }

  /// موضع تمرير بداية كل آية تقديراً من طولها وعرض الصفحة
  /// وخط النظام، مخزناً فلا يحسب إلا عند تغير أحدها.
  List<double> _offsetsFor(double width, double textScale) {
    _ensureIndex();
    if (identical(_offsetAyahs, widget.ayahs) &&
        (_offsetWidth - width).abs() < 1 &&
        _offsetTextScale == textScale) {
      return _offsets;
    }
    final double stripWidth = width < 340 ? 26 : 36;
    final double textWidth =
        (width - stripWidth - 1 - 32 - 24).clamp(110, 980).toDouble();
    final double charsPerLine =
        (textWidth / (9.0 * textScale)).clamp(12, 130).toDouble();
    final double lineHeight = 27 * 1.9 * textScale;
    final List<double> offsets = <double>[];
    // رأس السورة داخل التمرير: العنوان وموضعها وخطها الذهبي.
    double cursor = 128 * textScale.clamp(1, 1.6).toDouble();
    for (int i = 0; i < widget.ayahs.length; i++) {
      offsets.add(cursor);
      final int lines =
          (_effectiveLengths[i] / charsPerLine).ceil().clamp(1, 80);
      double height = lines * lineHeight + 20;
      if (height < 56) {
        height = 56;
      }
      final Ayah ayah = widget.ayahs[i];
      if (ayah.ayahNo == 1 && widget.surah.id != 1) {
        // عنوان البسملة فوق الآية الأولى.
        height += 28 * 1.9 * textScale + 10;
      }
      cursor += height + 6;
    }
    _offsetAyahs = widget.ayahs;
    _offsetWidth = width;
    _offsetTextScale = textScale;
    _offsets = offsets;
    return offsets;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controllerReady) {
      return;
    }
    _controllerReady = true;
    // فتح عند آية عميقة (آخر موضع أو بحث أو ورد): يبدأ
    // التمرير قربها من أول إطار بتقدير موضعها، ثم يصحح
    // بعد الإطار الأول إلى موضعها الدقيق، فلا ومضة عند
    // أول السورة ولا بناء لما قبلها.
    final Size size = MediaQuery.sizeOf(context);
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    final double contentWidth = (size.width - 32).clamp(240, 1180).toDouble();
    final double pageWidth =
        size.width >= 900 ? (contentWidth - 24) * 5 / 9 : contentWidth;
    _pageWidth = pageWidth;
    double initialOffset = 0;
    final int index = _selectedIndex;
    if (index > 0) {
      final List<double> offsets = _offsetsFor(pageWidth, textScale);
      if (index < offsets.length) {
        initialOffset = (offsets[index] - size.height * 0.22)
            .clamp(0, double.infinity)
            .toDouble();
      }
    }
    _scrollController = ScrollController(initialScrollOffset: initialOffset);
    if (index > 0 || widget.followAyahId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _revealIndex(
          widget.followAyahId == null
              ? _selectedIndex
              : _indexByAyahId[widget.followAyahId] ?? _selectedIndex,
          animate: false,
        );
      });
    }
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    if (_controllerReady) {
      _scrollController.dispose();
    }
    super.dispose();
  }

  /// إظهار آية بموضعها: إن كانت مبنية مرر إليها بدقة،
  /// وإلا اقفز بتقدير موضعها فتبنى حول الشاشة وحدها ثم
  /// صحح، فلا تبنى آيات السورة كلها للوصول إلى آخرها.
  void _revealIndex(int index, {required bool animate, int attempts = 7}) {
    if (!mounted ||
        index < 0 ||
        index >= widget.ayahs.length ||
        !_controllerReady ||
        !_scrollController.hasClients) {
      return;
    }
    final Ayah ayah = widget.ayahs[index];
    final BuildContext? ayahContext = _ayahKeys[ayah.id]?.currentContext;
    if (ayahContext != null) {
      _programmaticReveal = true;
      unawaited(
        Scrollable.ensureVisible(
          ayahContext,
          alignment: 0.22,
          duration: animate && !MediaQuery.disableAnimationsOf(context)
              ? const Duration(milliseconds: 520)
              : Duration.zero,
          curve: Curves.easeOutCubic,
        ).whenComplete(() {
          _programmaticReveal = false;
          _downDistance = 0;
          _upDistance = 0;
        }),
      );
      return;
    }
    if (attempts <= 0) {
      return;
    }
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    final List<double> offsets = _offsetsFor(_pageWidth, textScale);
    final ScrollPosition position = _scrollController.position;
    double target = offsets[index] - position.viewportDimension * 0.22;
    // تصحيح من أقرب آية مبنية فعلاً: موضعها الحقيقي ومتوسط
    // ارتفاع ما قبلها يقدران موضع الهدف أدق من تقدير النص
    // وحده، ويتقارب القفز في محاولات قليلة مهما اختلف
    // الخط الفعلي عن التقدير.
    final ({int index, double offset, double height})? built =
        _nearestBuiltAyah(index);
    if (built != null && built.index != index) {
      final double averageHeight = built.index >= 8
          ? (built.offset - offsets.first) / built.index
          : built.height;
      if (averageHeight > 0) {
        target = built.offset +
            (index - built.index) * averageHeight -
            position.viewportDimension * 0.22;
      }
    }
    target = target.clamp(0, position.maxScrollExtent).toDouble();
    _programmaticReveal = true;
    if (animate && !MediaQuery.disableAnimationsOf(context)) {
      unawaited(
        _scrollController
            .animateTo(
          target,
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
        )
            .whenComplete(() {
          _programmaticReveal = false;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _revealIndex(index, animate: false, attempts: attempts - 1);
          });
        }),
      );
    } else {
      _scrollController.jumpTo(target);
      _programmaticReveal = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _revealIndex(index, animate: false, attempts: attempts - 1);
      });
    }
  }

  /// أقرب آية مبنية الآن إلى الهدف وموضع تمريرها الحقيقي
  /// وارتفاعها، لتصحيح قفزة الإظهار من الواقع لا التقدير.
  ({int index, double offset, double height})? _nearestBuiltAyah(int target) {
    final BuildContext? listContext = _listKey.currentContext;
    final RenderObject? listRender = listContext?.findRenderObject();
    if (listRender is! RenderBox || !_scrollController.hasClients) {
      return null;
    }
    final double listTop = listRender.localToGlobal(Offset.zero).dy;
    ({int index, double offset, double height})? best;
    for (final MapEntry<int, GlobalKey> entry in _ayahKeys.entries) {
      final int? index = _indexByAyahId[entry.key];
      final BuildContext? ayahContext = entry.value.currentContext;
      if (index == null || ayahContext == null) {
        continue;
      }
      final RenderObject? render = ayahContext.findRenderObject();
      if (render is! RenderBox || !render.hasSize) {
        continue;
      }
      final double offset = _scrollController.position.pixels +
          render.localToGlobal(Offset.zero).dy -
          listTop;
      if (best == null ||
          (index - target).abs() < (best.index - target).abs()) {
        best = (index: index, offset: offset, height: render.size.height);
      }
    }
    return best;
  }

  /// هل الآية ظاهرة في الشاشة الآن ولو جزئياً؟ اختيار آية
  /// بالضغط لا يحرك الصفحة، وزر التالي يحركها إن خرجت.
  bool _isIndexVisible(int index) {
    if (index < 0 || index >= widget.ayahs.length) {
      return true;
    }
    final BuildContext? ayahContext =
        _ayahKeys[widget.ayahs[index].id]?.currentContext;
    if (ayahContext == null) {
      return false;
    }
    final RenderObject? render = ayahContext.findRenderObject();
    if (render is! RenderBox || !render.hasSize) {
      return false;
    }
    final Offset topLeft = render.localToGlobal(Offset.zero);
    final double viewportHeight = MediaQuery.sizeOf(context).height;
    return topLeft.dy + render.size.height > 0 && topLeft.dy < viewportHeight;
  }

  /// هل الآية ظاهرة كاملة تقريباً داخل منطقة مريحة من
  /// الشاشة؟ بها لا تحرك المتابعة الصفحة بلا حاجة.
  bool _isIndexComfortablyVisible(int index) {
    if (index < 0 || index >= widget.ayahs.length) {
      return false;
    }
    final BuildContext? ayahContext =
        _ayahKeys[widget.ayahs[index].id]?.currentContext;
    if (ayahContext == null) {
      return false;
    }
    final RenderObject? render = ayahContext.findRenderObject();
    if (render is! RenderBox || !render.hasSize) {
      return false;
    }
    final double top = render.localToGlobal(Offset.zero).dy;
    final double bottom = top + render.size.height;
    final double height = MediaQuery.sizeOf(context).height;
    return top >= height * 0.08 && bottom <= height * 0.82;
  }

  @override
  void didUpdateWidget(AyahPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool surahChanged = widget.surah.id != oldWidget.surah.id;
    final bool revealRequested =
        widget.revealSelectedToken != oldWidget.revealSelectedToken;
    final bool ayahsGrew = !identical(widget.ayahs, oldWidget.ayahs) &&
        widget.ayahs.length > oldWidget.ayahs.length;
    if (surahChanged) {
      _ayahKeys.clear();
    }
    if (surahChanged || revealRequested || ayahsGrew) {
      // فتح جديد: المميزات ظاهرة والآية المطلوبة في الشاشة.
      _featuresVisible = true;
      _downDistance = 0;
      _upDistance = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _revealIndex(_selectedIndex, animate: false);
      });
      return;
    }
    final int? follow = widget.followAyahId;
    if (follow != null && follow != oldWidget.followAyahId) {
      // آية جارية ظاهرة براحة في الشاشة لا تحرك الصفحة
      // أصلاً، فلا تقفز الصفحة مع كل آية أثناء المتابعة؛
      // التمرير عند خروجها عن منطقة الرؤية وحدها.
      _ensureIndex();
      final int followIndex = _indexByAyahId[follow] ?? -1;
      if (followIndex >= 0 && _isIndexComfortablyVisible(followIndex)) {
        return;
      }
      // تمرير هادئ إلى الآية الجارية كلما تقدمت التلاوة،
      // فلا تضيع العين بين الآيات ولا يقفز النص قفزاً،
      // وشريط المميزات يبقى على حاله فلا يزاحم المتابعة.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _ensureIndex();
        _revealIndex(_indexByAyahId[follow] ?? -1, animate: true);
      });
      return;
    }
    if (widget.selectedAyahId != oldWidget.selectedAyahId) {
      // اختيار بالضغط أو السابق/التالي: المميزات تظهر،
      // والصفحة تتحرك فقط إن كانت الآية خارج الشاشة.
      // تقدم المتابعة وحدها لا يخرج الشريط من انسحابه.
      if (widget.selectedAyahId != widget.followAyahId) {
        _featuresVisible = true;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final int index = _selectedIndex;
        if (!_isIndexVisible(index)) {
          _revealIndex(index, animate: true);
        }
      });
    }
  }

  void _showFeatures() {
    if (!_featuresVisible && mounted) {
      setState(() => _featuresVisible = true);
    }
    _downDistance = 0;
    _upDistance = 0;
    _holdFeatures = true;
    _holdTimer?.cancel();
    _holdTimer = Timer(const Duration(milliseconds: 900), () {
      _holdFeatures = false;
      _downDistance = 0;
      _upDistance = 0;
    });
  }

  void _hideFeatures() {
    if (_featuresVisible && mounted) {
      setState(() => _featuresVisible = false);
    }
    _downDistance = 0;
    _upDistance = 0;
  }

  /// انسحاب المميزات عند التمرير للقراءة وعودتها عند
  /// التمرير عكساً أو بلوغ أول الصفحة، بمسافات مقصودة
  /// فلا تومض مع كل حركة صغيرة.
  bool _onScrollNotification(ScrollNotification notification) {
    if (_programmaticReveal ||
        _holdFeatures ||
        notification is! ScrollUpdateNotification ||
        notification.metrics.axis != Axis.vertical) {
      return false;
    }
    final double delta = notification.scrollDelta ?? 0;
    if (notification.metrics.pixels <= 24) {
      _showFeatures();
      return false;
    }
    if (delta > 0) {
      _downDistance += delta;
      _upDistance = 0;
      if (_downDistance > 90) {
        _hideFeatures();
      }
    } else if (delta < 0) {
      _upDistance += -delta;
      _downDistance = 0;
      if (_upDistance > 45) {
        _showFeatures();
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    _ensureIndex();
    final Ayah? selected = _selected;
    if (widget.ayahs.isEmpty || selected == null) {
      return MarginFrame(
        marginLabel: 'سورة ${widget.surah.nameAr}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'لا آيات معروضة في هذه الصفحة بعد.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.mosqueDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'اختر سورة من الفهرس، أو ابحث عن عبارة في الآيات، '
              'فتفتح صفحتها هنا بآياتها كاملة.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                height: 1.7,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      );
    }
    final bool bookmarked = widget.bookmarkedAyahIds.contains(selected.id);
    final int selectedIndex = _selectedIndex;
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final Duration dockDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 440);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        _pageWidth = constraints.maxWidth;
        final bool bounded = constraints.hasBoundedHeight;
        final bool narrow = constraints.maxWidth < 340;
        final Widget list = NotificationListener<ScrollNotification>(
          onNotification: _onScrollNotification,
          child: CustomScrollView(
            key: _listKey,
            controller: _scrollController,
            // داخل المصحف ارتفاعها محدود فافتراضية كسولة
            // كاملة؛ وتضمينها في تمرير خارجي يبقيها تعمل.
            shrinkWrap: !bounded,
            cacheExtent: 900,
            slivers: [
              SliverToBoxAdapter(child: _header(selected)),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                // سورة قصيرة تبنى كاملة فهي خفيفة أصلاً،
                // والكبيرة افتراضية كسولة فلا يبنى منها إلا
                // ما حول الشاشة مهما بلغت آياتها.
                sliver: widget.ayahs.length <= 16
                    ? SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            for (final Ayah ayah in widget.ayahs)
                              RepaintBoundary(
                                key: ValueKey<int>(ayah.id),
                                child: _ayahLine(ayah),
                              ),
                          ],
                        ),
                      )
                    : SliverList.builder(
                        itemCount: widget.ayahs.length,
                        findChildIndexCallback: (Key key) {
                          if (key is ValueKey<int>) {
                            return _indexByAyahId[key.value];
                          }
                          return null;
                        },
                        itemBuilder: (BuildContext context, int index) {
                          final Ayah ayah = widget.ayahs[index];
                          return RepaintBoundary(
                            key: ValueKey<int>(ayah.id),
                            child: _ayahLine(ayah),
                          );
                        },
                      ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  // فراغ أخير حتى تصعد آخر آية فوق شريط
                  // المميزات أو زر إظهاره ولا تختبئ خلفهما.
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 196),
                  child: Text(
                    'اضغط أي آية لاختيارها، فتظهر مميزاتها أسفل الصفحة.',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.goldDark,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
        final Widget frame = DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.paper,
            border: Border.all(color: AppColors.mosque, width: 1.4),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Container(
            margin: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.gold, width: 1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: bounded
                  ? CrossAxisAlignment.stretch
                  : CrossAxisAlignment.start,
              children: [
                HamishMarginStrip(
                  label: 'سورة ${widget.surah.nameAr}',
                  width: narrow ? 26 : 36,
                ),
                Container(width: 1, color: AppColors.gold),
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(child: list),
                      // شريط المميزات المتحرك أسفل الصفحة:
                      // ينسحب منزلقاً ومتلاشياً عند القراءة،
                      // ويعود بالحركة نفسها متى طلبته.
                      PositionedDirectional(
                        start: 12,
                        end: 12,
                        bottom: 12,
                        child: IgnorePointer(
                          ignoring: !_featuresVisible,
                          child: ExcludeSemantics(
                            excluding: !_featuresVisible,
                            child: AnimatedSlide(
                              offset: _featuresVisible
                                  ? Offset.zero
                                  : const Offset(0, 1.3),
                              duration: dockDuration,
                              curve: Curves.easeOutCubic,
                              child: AnimatedOpacity(
                                opacity: _featuresVisible ? 1 : 0,
                                duration: dockDuration,
                                curve: Curves.easeOutCubic,
                                child: RepaintBoundary(
                                  child: GestureDetector(
                                    onVerticalDragEnd:
                                        (DragEndDetails details) {
                                      if ((details.primaryVelocity ?? 0) >
                                          260) {
                                        _hideFeatures();
                                      }
                                    },
                                    child: _SelectedAyahFeatures(
                                      surah: widget.surah,
                                      selected: selected,
                                      bookmarked: bookmarked,
                                      isListening: widget.isListening,
                                      hasPrevious: selectedIndex > 0,
                                      hasNext: selectedIndex >= 0 &&
                                          selectedIndex <
                                              widget.ayahs.length - 1,
                                      onPrevious: selectedIndex > 0
                                          ? () => widget.onSelectAyah(
                                                widget.ayahs[selectedIndex - 1],
                                              )
                                          : null,
                                      onNext: selectedIndex >= 0 &&
                                              selectedIndex <
                                                  widget.ayahs.length - 1
                                          ? () => widget.onSelectAyah(
                                                widget.ayahs[selectedIndex + 1],
                                              )
                                          : null,
                                      onListen: widget.onListen,
                                      onTafsir: widget.onTafsir,
                                      onWordByWord: widget.onWordByWord,
                                      onToggleBookmark: widget.onToggleBookmark,
                                      onShare: widget.onShare,
                                      onHide: _hideFeatures,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // زر إظهار المميزات: يصعد مكان الشريط
                      // المنسحب بسلاسة، فالفرصة دائماً قريبة.
                      PositionedDirectional(
                        start: 0,
                        end: 0,
                        bottom: 12,
                        child: Center(
                          child: IgnorePointer(
                            ignoring: _featuresVisible,
                            child: ExcludeSemantics(
                              excluding: _featuresVisible,
                              child: AnimatedSlide(
                                offset: _featuresVisible
                                    ? const Offset(0, 1.8)
                                    : Offset.zero,
                                duration: dockDuration,
                                curve: Curves.easeOutCubic,
                                child: AnimatedOpacity(
                                  opacity: _featuresVisible ? 0 : 1,
                                  duration: dockDuration,
                                  curve: Curves.easeOutCubic,
                                  child: _ShowFeaturesButton(
                                    onTap: _showFeatures,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
        // تضمين الصفحة في تمرير خارجي بارتفاع غير محدود:
        // تأخذ ارتفاع صفحة ثابتاً فتبقى افتراضية وشريطها
        // المتحرك فوقها كما في المصحف نفسه.
        return bounded ? frame : SizedBox(height: 640, child: frame);
      },
    );
  }

  Widget _header(Ayah selected) {
    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Text(
                'سورة ${widget.surah.nameAr}',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 30,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mosqueDark,
                ),
              ),
            ),
            Center(
              child: Text(
                '${widget.surah.ayahCount} آية · '
                '${revelationLabel(widget.surah.revelationType)}'
                ' · صفحة ${selected.page} · الجزء ${selected.juz}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                  color: AppColors.goldDark,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(height: 1, color: AppColors.gold),
          ],
        ),
      ),
    );
  }

  Widget _ayahLine(Ayah ayah) {
    final bool isFirst = ayah.ayahNo == 1 && widget.surah.id != 1;
    final ({String? heading, String rest}) split = isFirst
        ? splitBasmalaForDisplay(ayah.textUthmani, widget.basmalaText)
        : (heading: null, rest: ayah.textUthmani);
    final bool following = ayah.id == widget.followAyahId;
    return Column(
      key: _ayahKeys.putIfAbsent(ayah.id, () => GlobalKey()),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (split.heading != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              split.heading!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 28,
                height: 1.9,
                fontWeight: FontWeight.w700,
                color: AppColors.mosqueDark,
              ),
            ),
          ),
        AyahLine(
          text: split.rest,
          number: ayah.ayahNo,
          selected: ayah.id == widget.selectedAyahId,
          bookmarked: widget.bookmarkedAyahIds.contains(ayah.id),
          isSajdah: ayah.sajdahType != null,
          following: following,
          followWordIndex: following ? widget.followWordIndex : -1,
          followFraction: following ? widget.followFraction : 0,
          followFractionListenable:
              following ? widget.followFractionListenable : null,
          onTap: () {
            _showFeatures();
            widget.onSelectAyah(ayah);
          },
        ),
      ],
    );
  }
}

/// زر إظهار مميزات الآية بعد انسحاب شريطها، يصعد من
/// الأسفل بالحركة نفسها ويختفي عند عودة الشريط.
class _ShowFeaturesButton extends StatelessWidget {
  const _ShowFeaturesButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'إظهار مميزات الآية',
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: AppColors.mosque,
          elevation: 6,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56, minWidth: 168),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Transform.rotate(
                    angle: 1.5708,
                    child: HamishIconView(
                      icon: HamishIcon.chevron,
                      size: 20,
                      color: AppColors.paper,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'مميزات الآية',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.paper,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// سطر آية واحد: نصها العثماني حرفياً، وتظليل اختيارها
/// ينتقل بسلاسة، وإن كانت تُتلى الآن مسح التظليل كلمتها
/// الجارية من أول حرفها إلى آخره متدرجاً يقطع الحرف
/// نفسه، وما قبلها بلون مذهب هادئ، وشريط تقدمها تحتها.
/// يستعمل في صفحة السورة وفي صفحة المصحف الكامل على
/// السواء، فتتبع القارئ واحد في المكانين حرفاً بحرف.
class AyahLine extends StatelessWidget {
  const AyahLine({
    super.key,
    required this.text,
    required this.number,
    required this.selected,
    required this.bookmarked,
    required this.isSajdah,
    required this.following,
    required this.followWordIndex,
    required this.followFraction,
    required this.followFractionListenable,
    required this.onTap,
    this.fontSize = 27,
  });

  final String text;
  final int number;
  final bool selected;
  final bool bookmarked;
  final bool isSajdah;
  final bool following;
  final int followWordIndex;
  final double followFraction;
  final ValueListenable<double>? followFractionListenable;
  final VoidCallback onTap;

  /// حجم خط الآية؛ صفحة المصحف الكامل تكبّره على الشاشة
  /// الواسعة وتصغّره قليلاً على الضيقة فتبقى الصفحة
  /// متجاوبة، ومسح الكلمة الجارية يتبعه بالحجم نفسه.
  final double fontSize;

  /// كلمات الآية بمسحها عند كسر [fraction] من مدتها:
  /// ما نطق مذهب، والجارية يمسحها التظليل داخلها حرفاً
  /// حرفاً، وما لم يبلغ بحبره. وزن الخط واحد للكل فلا
  /// يعاد تشكيل السطر ولا يقفز النص مع كل كلمة.
  List<InlineSpan> _wordSpans(double fraction) {
    final List<String> words = ayahWords(text);
    final ({int wordIndex, double wordFraction}) sweep =
        wordSweepAt(words, fraction);
    final List<InlineSpan> spans = <InlineSpan>[];
    for (int i = 0; i < words.length; i++) {
      final bool last = i == words.length - 1;
      if (i == sweep.wordIndex) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: SweepWord(
              word: words[i],
              fraction: sweep.wordFraction,
              fontSize: fontSize,
            ),
          ),
        );
        if (!last) {
          spans.add(const TextSpan(text: ' '));
        }
      } else {
        spans.add(
          TextSpan(
            text: last ? words[i] : '${words[i]} ',
            style: TextStyle(
              color: i < sweep.wordIndex ? AppColors.goldDark : AppColors.ink,
            ),
          ),
        );
      }
    }
    return spans;
  }

  Widget _content(double fraction) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RichText(
          textDirection: TextDirection.rtl,
          text: TextSpan(
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: fontSize,
              height: 1.9,
              color: AppColors.ink,
            ),
            children: [
              if (following) ..._wordSpans(fraction) else TextSpan(text: text),
              TextSpan(
                text: '  \uFD3F$number\uFD3E',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 20,
                  color: AppColors.goldDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (following)
                TextSpan(
                  text: '  تُتلى الآن',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mosque,
                  ),
                ),
              if (isSajdah)
                TextSpan(
                  text: '  موضع سجدة',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosque,
                  ),
                ),
              if (bookmarked)
                TextSpan(
                  text: '  عليها علامة',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosque,
                  ),
                ),
              if (selected && !following)
                TextSpan(
                  text: '  مختارة',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosque,
                  ),
                ),
            ],
          ),
        ),
        if (following) ...[
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: fraction.clamp(0, 1).toDouble(),
            minHeight: 3,
            backgroundColor: AppColors.paperWarm,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.mosque),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final ValueListenable<double>? listenable =
        following ? followFractionListenable : null;
    // سطر الآية الجارية وحده يعاد بناؤه كل إطار من كسر
    // تقدمها الحي، فالمسح سلس كاملاً بلا إعادة بناء
    // الصفحة وآياتها كلها ستين مرة في الثانية.
    final Widget content = listenable == null
        ? _content(followFraction)
        : ValueListenableBuilder<double>(
            valueListenable: listenable,
            builder: (BuildContext context, double fraction, _) =>
                _content(fraction),
          );
    final BoxDecoration decoration = BoxDecoration(
      color: following || selected ? AppColors.mist : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(
        color: following
            ? AppColors.mosque
            : selected
                ? AppColors.goldDark
                : Colors.transparent,
        width: following ? 1.6 : 1.2,
      ),
    );
    // الحاوية المتحركة للمختارة والجارية وحدهما حيث ينتقل
    // التظليل بسلاسة؛ بقية الآيات بلا محركات حركة أصلاً،
    // فسورة كبيرة لا تحمل مئات الحاويات المتحركة.
    final Widget line = following || selected
        ? AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 380),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            margin: const EdgeInsets.only(bottom: 6),
            decoration: decoration,
            child: content,
          )
        : Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            margin: const EdgeInsets.only(bottom: 6),
            decoration: decoration,
            child: content,
          );
    return Semantics(
      button: true,
      selected: selected,
      // نص الآية نفسه في الاسم الدلالي حتى يصل لقارئ
      // الشاشة كاملاً، وعقدته بارتفاع سطرها كله لا حبره.
      label: 'الآية $number\n$text${selected ? '، مختارة' : ''}'
          '${following ? '، تُتلى الآن' : ''}'
          '${bookmarked ? '، عليها علامة' : ''}'
          '${isSajdah ? '، موضع سجدة' : ''}',
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: line,
        ),
      ),
    );
  }
}

/// كلمة جارية يمسحها التظليل من أولها إلى آخرها: خلفية
/// وحبر يتدرجان من اليمين (بداية الكلمة العربية) بنسبة
/// ما نطق منها، فيقطع حد المسح الحرف الجاري نفسه ولا
/// يضاء حرف كامل قبل نطقه ولا يتأخر عنه. الكلمة تبقى
/// نصاً واحداً مشكلاً كما هو، فلا تنكسر حروفها المتصلة.
class SweepWord extends StatelessWidget {
  const SweepWord({
    super.key,
    required this.word,
    required this.fraction,
    this.fontSize = 27,
  });

  final String word;

  /// كسر ما نطق من الكلمة 0..1.
  final double fraction;

  /// حجم خط الكلمة، يتبع حجم سطر آيتها.
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final double swept = fraction.clamp(0, 1).toDouble();
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              gradient: LinearGradient(
                begin: Alignment.centerRight,
                end: Alignment.centerLeft,
                colors: <Color>[AppColors.mist, Colors.transparent],
                stops: <double>[swept, swept],
              ),
            ),
          ),
        ),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (Rect bounds) => LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            colors: <Color>[AppColors.mosqueDark, AppColors.ink],
            stops: <double>[swept, swept],
          ).createShader(bounds),
          child: Text(
            word,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: fontSize,
              height: 1.9,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

/// زر أداة آية مكتوب الاسم بأيقونة هامش، يستعمل في شريط
/// مميزات صفحة السورة وفي لوح مميزات المصحف الكامل.
class AyahToolButton extends StatelessWidget {
  const AyahToolButton({
    super.key,
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
    this.flipIcon = false,
    this.compact = false,
    this.disabledNote = 'غير متاحة عند حدّ السورة',
  });

  final String label;
  final HamishIcon icon;
  final bool active;

  /// null يعني معطّلاً عند حدّ السورة، ويبقى مكتوباً مقروءاً.
  final VoidCallback? onTap;
  final bool flipIcon;

  /// على الشاشة الصغيرة: خط وحشو أضيق حتى لا ينكسر اسم الزر.
  final bool compact;

  /// سبب التعطيل مقروءاً لقارئ الشاشة، بحسب موضع الزر.
  final String disabledNote;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    return Semantics(
      button: true,
      selected: active,
      enabled: enabled,
      label: enabled ? label : '$label، $disabledNote',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints:
              BoxConstraints(minHeight: 56, minWidth: compact ? 0 : 118),
          padding: EdgeInsets.symmetric(
              horizontal: compact ? 6 : 14, vertical: compact ? 6 : 10),
          decoration: BoxDecoration(
            color: active
                ? AppColors.mosque
                : enabled
                    ? AppColors.paperWarm
                    : AppColors.paper,
            border: Border.all(
              color: active
                  ? AppColors.mosqueDark
                  : enabled
                      ? AppColors.goldDark
                      : AppColors.gold,
              width: 1.2,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              HamishIconView(
                icon: icon,
                size: compact ? 18 : 24,
                flipHorizontal: flipIcon,
                color: active
                    ? AppColors.paper
                    : enabled
                        ? AppColors.mosque
                        : AppColors.goldDark,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: compact ? 13.5 : 16,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                  color: active
                      ? AppColors.paper
                      : enabled
                          ? AppColors.ink
                          : AppColors.goldDark,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// شريط مميزات الآية المختارة المتحرك أسفل الصفحة: موضعها
/// مكتوب وأدواتها كلها في صف واحد ينزلق على الهاتف وشبكة
/// على الشاشة الواسعة، وحدّا أول السورة وآخرها مكتوبان لا
/// صامتان، وزر إخفاء يعيده منزلقاً متى أردت القراءة وحدها.
/// نص الآية نفسه مظلَّل في الصفحة فوقه فلا يكرر هنا فيثقل
/// الشريط ويحجب النص.
class _SelectedAyahFeatures extends StatelessWidget {
  const _SelectedAyahFeatures({
    required this.surah,
    required this.selected,
    required this.bookmarked,
    required this.isListening,
    required this.hasPrevious,
    required this.hasNext,
    required this.onPrevious,
    required this.onNext,
    required this.onListen,
    required this.onTafsir,
    required this.onWordByWord,
    required this.onToggleBookmark,
    required this.onShare,
    required this.onHide,
  });

  final Surah surah;
  final Ayah selected;
  final bool bookmarked;
  final bool isListening;
  final bool hasPrevious;
  final bool hasNext;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onListen;
  final VoidCallback onTafsir;
  final VoidCallback onWordByWord;
  final VoidCallback onToggleBookmark;
  final VoidCallback onShare;

  /// إخفاء الشريط منزلقاً إلى الأسفل؛ يعود بزر
  /// «مميزات الآية» أو التمرير عكساً أو ضغط آية.
  final VoidCallback onHide;

  List<Widget> _tools({required bool compact}) {
    return <Widget>[
      AyahToolButton(
        compact: compact,
        label: 'الآية السابقة',
        icon: HamishIcon.chevron,
        active: false,
        onTap: onPrevious,
        flipIcon: true,
      ),
      AyahToolButton(
        compact: compact,
        label: 'الآية التالية',
        icon: HamishIcon.chevron,
        active: false,
        onTap: onNext,
      ),
      AyahToolButton(
        compact: compact,
        label: isListening ? 'إيقاف المتابعة' : 'استمع وتابع',
        icon: isListening ? HamishIcon.pause : HamishIcon.play,
        active: isListening,
        onTap: onListen,
      ),
      AyahToolButton(
        compact: compact,
        label: 'تفسير',
        icon: HamishIcon.mushaf,
        active: false,
        onTap: onTafsir,
      ),
      AyahToolButton(
        compact: compact,
        label: 'كلمة كلمة',
        icon: HamishIcon.star,
        active: false,
        onTap: onWordByWord,
      ),
      AyahToolButton(
        compact: compact,
        label: bookmarked ? 'العلامة محفوظة' : 'علامة',
        icon: HamishIcon.bookmark,
        active: bookmarked,
        onTap: onToggleBookmark,
      ),
      AyahToolButton(
        compact: compact,
        label: 'مشاركة',
        icon: HamishIcon.lantern,
        active: false,
        onTap: onShare,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.goldDark, width: 1.2),
        borderRadius: BorderRadius.circular(16),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.mosqueDark.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: AnimatedSwitcher(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 320),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder:
                      (Widget child, Animation<double> animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.25),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: Semantics(
                    key: ValueKey<int>(selected.id),
                    liveRegion: true,
                    label: 'الآية المختارة: ${selected.ayahNo} من سورة '
                        '${surah.nameAr}، صفحة ${selected.page}، '
                        'الجزء ${selected.juz}',
                    child: Text(
                      'الآية المختارة: ${selected.ayahNo} من ${surah.nameAr}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.mosqueDark,
                      ),
                    ),
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: 'إخفاء مميزات الآية',
                onTap: onHide,
                child: ExcludeSemantics(
                  child: InkWell(
                    onTap: onHide,
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      width: textScale >= 1.6 ? 96 : 76,
                      constraints: const BoxConstraints(minHeight: 56),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Transform.rotate(
                            angle: -1.5708,
                            child: HamishIconView(
                              icon: HamishIcon.chevron,
                              size: 18,
                              color: AppColors.mosque,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'إخفاء',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 15,
                                height: 1.2,
                                fontWeight: FontWeight.w800,
                                color: AppColors.mosque,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (!hasPrevious || !hasNext)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                !hasPrevious
                    ? 'أنت عند أول آية في السورة.'
                    : 'أنت عند آخر آية في السورة.',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
            ),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              if (constraints.maxWidth >= 260) {
                // الهاتف شبكة ثلاثية والواسعة صف واحد: كل
                // المميزات ظاهرة عند إظهار الشريط، لا تختبئ
                // ميزة خلف تمرير أفقي، والشريط نفسه ينسحب
                // كله عند القراءة فلا يحجب النص.
                final int columns = constraints.maxWidth >= 620 ? 7 : 3;
                final double toolWidth =
                    (constraints.maxWidth - 8 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final Widget tool in _tools(compact: toolWidth < 110))
                      SizedBox(width: toolWidth, child: tool),
                  ],
                );
              }
              // أضيق الشاشات صف أفقي واحد ينزلق، فالشريط
              // قصير لا يحجب الآيات، وكل أداة على بعد إصبع.
              final List<Widget> tools = _tools(compact: true);
              final double toolWidth = 108 * textScale.clamp(1, 2).toDouble();
              return SizedBox(
                height: (74 + 22 * textScale).clamp(94, 134).toDouble(),
                // سبع أدوات فقط تبنى كلها داخل تمرير أفقي،
                // فكلها موجودة لقارئ الشاشة والوصول المباشر
                // ولو خرج آخرها عن عرض الهاتف.
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (int i = 0; i < tools.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        SizedBox(width: toolWidth, child: tools[i]),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
