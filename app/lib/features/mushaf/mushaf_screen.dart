import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/data/user_repository.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_page.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_search.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/surah_index.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/tafsir_sheet.dart';

/// شاشة المصحف مربوطة ببيانات Tanzil الحقيقية عبر عقد
/// TANZIL_SLICE.md §9: فهرس السور كاملاً، آيات السورة بالنص العثماني
/// الحرفي، بحث الآيات بلا تشكيل بنتائجه ومواضعها، علامات وآخر موضع
/// من قاعدة المستخدم المنفصلة. على الشاشات الواسعة عمودان، وعلى
/// الضيقة مفتاح مكتوب بين الصفحة والفهرس، والتصميم المعتمد كما هو.
///
/// الربط على واجهتي QuranRepository وUserRepository في
/// core/data كما صممتا في §9.4 و§9.6 حرفياً. الهيكل يمرر
/// المستودعين الحقيقيين؛ بلا تمرير تظهر حالة تجهيز صادقة
/// ولا تعرض بيانات نموذج على أنها المصحف.
class MushafScreen extends StatefulWidget {
  const MushafScreen({
    super.key,
    this.repository,
    this.userRepository,
    this.initialAyahId,
    this.initialAyahToken = 0,
  });

  final QuranRepository? repository;
  final UserRepository? userRepository;

  /// آية يفتح عندها المصحف بطلب صريح من الهيكل: موضع الورد أو
  /// الختمة من شاشة الورد، أو آية اليوم من ودجتها. بلا تمرير
  /// يفتح آخر موضع كما كان.
  final int? initialAyahId;

  /// عدّاد طلب الفتح؛ تغيّره وحده يعيد الفتح عند [initialAyahId]
  /// ولو كانت الآية نفسها، لأن الصفحة حية في ذاكرة الهيكل.
  final int initialAyahToken;

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

enum _PanelTab { surahs, search }

class _MushafScreenState extends State<MushafScreen>
    with WidgetsBindingObserver {
  bool _loading = true;
  bool _failed = false;
  List<Surah> _surahs = const [];
  Surah? _surah;
  List<Ayah> _ayahs = const [];
  String _basmalaText = '';
  int _selectedAyahId = 1;
  Set<int> _bookmarkedAyahIds = <int>{};
  bool _showPageOnNarrow = true;
  bool _showWordByWord = false;
  _PanelTab _panelTab = _PanelTab.surahs;
  String? _restoredNote;
  Timer? _saveDebounce;

  QuranRepository? get _repository => widget.repository;
  UserRepository? get _userRepository => widget.userRepository;

  Ayah? get _selectedAyah {
    for (final ayah in _ayahs) {
      if (ayah.id == _selectedAyahId) return ayah;
    }
    return _ayahs.isEmpty ? null : _ayahs.first;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void didUpdateWidget(MushafScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final int? ayahId = widget.initialAyahId;
    if (ayahId != null &&
        widget.initialAyahToken != oldWidget.initialAyahToken &&
        !_loading) {
      unawaited(_openAyahById(ayahId));
    }
  }

  /// فتح المصحف عند آية بمعرفها الشامل بطلب من الهيكل.
  Future<void> _openAyahById(int ayahId) async {
    final repository = _repository;
    if (repository == null) return;
    try {
      final ayah = await repository.ayahById(ayahId);
      final surah = _surahs.firstWhere(
        (item) => item.id == ayah.surahId,
        orElse: () => _surahs.first,
      );
      await _openSurah(surah, ayahId: ayah.id);
    } on Object {
      if (!mounted) return;
      _showMessage('تعذر فتح الآية المطلوبة، حاول مرة أخرى.');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveDebounce?.cancel();
    _saveLastPositionNow();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _saveDebounce?.cancel();
      _saveLastPositionNow();
    }
  }

  Future<void> _load() async {
    final repository = _repository;
    if (repository == null) {
      setState(() {
        _loading = false;
        _failed = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final surahs = await repository.surahs();
      final basmala = await repository.ayahByRef(1, 1);
      final bookmarks = _userRepository == null
          ? const <Bookmark>[]
          : await _userRepository!.bookmarks();
      final last = _userRepository == null
          ? null
          : await _userRepository!.lastPosition();

      var surah = surahs.first;
      var selectedAyahId = surah.startAyahId;
      String? restoredNote;
      // طلب فتح صريح عند آية (ورد أو آية اليوم) يتقدم آخر موضع.
      final int? requestedAyahId = widget.initialAyahId;
      if (requestedAyahId != null) {
        final ayah = await repository.ayahById(requestedAyahId);
        surah = surahs.firstWhere(
          (item) => item.id == ayah.surahId,
          orElse: () => surahs.first,
        );
        selectedAyahId = ayah.id;
      } else if (last != null) {
        final ayah = await repository.ayahById(last.ayahId);
        surah = surahs.firstWhere(
          (item) => item.id == ayah.surahId,
          orElse: () => surahs.first,
        );
        selectedAyahId = ayah.id;
        restoredNote = 'فتحنا لك آخر موضع: سورة ${surah.nameAr}، '
            'الآية ${ayah.ayahNo}.';
      }
      final ayahs = await repository.ayahsInSurah(surah.id);
      if (!mounted) return;
      setState(() {
        _surahs = surahs;
        _basmalaText = basmala.textUthmani;
        _bookmarkedAyahIds = bookmarks.map((item) => item.ayahId).toSet();
        _surah = surah;
        _ayahs = ayahs;
        _selectedAyahId = selectedAyahId;
        _restoredNote = restoredNote;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _openSurah(Surah surah, {int? ayahId}) async {
    final repository = _repository;
    if (repository == null) return;
    try {
      final ayahs = await repository.ayahsInSurah(surah.id);
      if (!mounted) return;
      setState(() {
        _surah = surah;
        _ayahs = ayahs;
        _selectedAyahId = ayahId ?? surah.startAyahId;
        _showPageOnNarrow = true;
        _restoredNote = null;
      });
      _scheduleSaveLastPosition();
    } on Object {
      if (!mounted) return;
      _showMessage('تعذر فتح سورة ${surah.nameAr}، حاول مرة أخرى.');
    }
  }

  void _selectAyah(Ayah ayah) {
    setState(() {
      _selectedAyahId = ayah.id;
      _restoredNote = null;
    });
    _scheduleSaveLastPosition();
  }

  void _scheduleSaveLastPosition() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(
      const Duration(milliseconds: 600),
      _saveLastPositionNow,
    );
  }

  void _saveLastPositionNow() {
    final userRepository = _userRepository;
    final selected = _selectedAyah;
    if (userRepository == null || selected == null || _surah == null) return;
    unawaited(
      userRepository
          .saveLastPosition(ayahId: selected.id, page: selected.page)
          .catchError((Object _) {}),
    );
  }

  Future<void> _toggleBookmark() async {
    final selected = _selectedAyah;
    final surah = _surah;
    if (selected == null || surah == null) return;
    final userRepository = _userRepository;
    if (userRepository == null) {
      _showMessage('العلامات تحفظ على هاتفك بعد تجهيز بيانات المصحف.');
      return;
    }
    try {
      final saved = await userRepository.toggleBookmark(selected.id);
      if (!mounted) return;
      setState(() {
        if (saved) {
          _bookmarkedAyahIds.add(selected.id);
        } else {
          _bookmarkedAyahIds.remove(selected.id);
        }
      });
      _showMessage(
        saved
            ? 'حفظت علامة عند الآية ${selected.ayahNo} من سورة '
                '${surah.nameAr} على هاتفك.'
            : 'أزيلت العلامة عن الآية ${selected.ayahNo} من سورة '
                '${surah.nameAr}.',
      );
    } on Object {
      if (!mounted) return;
      _showMessage('تعذر حفظ العلامة، حاول مرة أخرى.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontFamily: 'IBMPlexSansArabic'),
        ),
      ),
    );
  }

  void _openTafsir() {
    final surah = _surah;
    final selected = _selectedAyah;
    if (surah == null || selected == null) return;
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppColors.paper,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => TafsirSheet(surah: surah, ayah: selected),
      ),
    );
  }

  void _share() {
    final surah = _surah;
    final selected = _selectedAyah;
    if (surah == null || selected == null) return;
    unawaited(
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppColors.paper,
          title: const Text(
            'مشاركة الآية',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                selected.textUthmani,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 24,
                  height: 1.9,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'سورة ${surah.nameAr}، الآية ${selected.ayahNo}، '
                'صفحة ${selected.page}. '
                'نص القرآن الكريم: مشروع Tanzil، https://tanzil.net',
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.6,
                  color: AppColors.goldDark,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(
                    text: '${selected.textUthmani}\n'
                        'سورة ${surah.nameAr}، الآية ${selected.ayahNo}. '
                        'نص القرآن الكريم: مشروع Tanzil، https://tanzil.net',
                  ),
                );
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
                _showMessage('نسخت الآية وموضعها، الصقها حيث تشاء.');
              },
              style: TextButton.styleFrom(
                minimumSize: const Size(120, 56),
                foregroundColor: AppColors.paper,
                backgroundColor: AppColors.mosque,
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: const Text('انسخ الآية'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: TextButton.styleFrom(
                minimumSize: const Size(88, 56),
                foregroundColor: AppColors.mosque,
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
    );
  }

  String _surahNameOf(int surahId) {
    for (final surah in _surahs) {
      if (surah.id == surahId) return surah.nameAr;
    }
    return '$surahId';
  }

  void _openHit(SearchHit hit) {
    for (final surah in _surahs) {
      if (surah.id == hit.ayah.surahId) {
        unawaited(_openSurah(surah, ayahId: hit.ayah.id));
        return;
      }
    }
  }

  Widget _page() {
    final surah = _surah!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_restoredNote != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.mist,
              border: Border.all(color: AppColors.gold),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _restoredNote!,
                      style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.mosqueDark,
                      ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _restoredNote = null),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(72, 56),
                    foregroundColor: AppColors.mosqueDark,
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('حسناً'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        AyahPage(
          surah: surah,
          ayahs: _ayahs,
          basmalaText: _basmalaText,
          selectedAyahId: _selectedAyahId,
          bookmarkedAyahIds: _bookmarkedAyahIds,
          showWordByWord: _showWordByWord,
          onSelectAyah: _selectAyah,
          onTafsir: _openTafsir,
          onToggleWordByWord: () =>
              setState(() => _showWordByWord = !_showWordByWord),
          onToggleBookmark: () => unawaited(_toggleBookmark()),
          onShare: _share,
        ),
      ],
    );
  }

  Widget _panel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PanelSwitch(
          tab: _panelTab,
          onChanged: (tab) => setState(() => _panelTab = tab),
        ),
        const SizedBox(height: 14),
        if (_panelTab == _PanelTab.surahs)
          SurahIndex(
            surahs: _surahs,
            selectedId: _surah?.id ?? 1,
            onSelect: (surah) => unawaited(_openSurah(surah)),
          )
        else
          AyahSearch(
            repository: _repository!,
            surahNameOf: _surahNameOf,
            onOpenHit: _openHit,
          ),
      ],
    );
  }

  Widget _stateCard({required String title, required String body}) {
    return MarginFrame(
      marginLabel: 'المصحف',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.mosqueDark,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 16,
              height: 1.7,
              color: AppColors.ink,
            ),
          ),
          if (_failed) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 56,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (_loading) {
      content = _stateCard(
        title: 'جارٍ تجهيز المصحف',
        body: 'لحظة هادئة… نفتح لك صفحته وفهرس سوره وبحث آياته '
            'من بيانات محفوظة على هاتفك.',
      );
    } else if (_failed) {
      content = _stateCard(
        title: 'تعذر فتح المصحف',
        body: 'لم نستطع تجهيز المصحف على هاتفك هذه المرة، '
            'ولم يضع موضعك المحفوظ. حاول مرة أخرى.',
      );
    } else if (_repository == null || _surah == null) {
      content = _stateCard(
        title: 'المصحف يجهز على هاتفك',
        body: 'جارٍ تجهيز المصحف على هاتفك، وستفتح صفحته هنا '
            'بفهرس السور والبحث والعلامات وآخر موضع وقفت عنده.',
      );
    } else {
      content = LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          if (wide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: _page()),
                const SizedBox(width: 24),
                Expanded(flex: 4, child: _panel()),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _NarrowSwitch(
                showPage: _showPageOnNarrow,
                onChanged: (showPage) =>
                    setState(() => _showPageOnNarrow = showPage),
              ),
              const SizedBox(height: 14),
              if (_showPageOnNarrow) _page() else _panel(),
            ],
          );
        },
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'المصحف',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _surah == null
                    ? 'صفحتك وفهرس السور وبحث الآيات في مكان واحد هادئ.'
                    : 'سورة ${_surah!.nameAr} مفتوحة، وآخر موضع محفوظ '
                        'على هاتفك.',
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 16),
              content,
            ],
          ),
        ),
      ),
    );
  }
}

class _PanelSwitch extends StatelessWidget {
  const _PanelSwitch({required this.tab, required this.onChanged});

  final _PanelTab tab;
  final ValueChanged<_PanelTab> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _SwitchHalf(
            label: 'فهرس السور',
            selected: tab == _PanelTab.surahs,
            onTap: () => onChanged(_PanelTab.surahs),
          ),
          _SwitchHalf(
            label: 'بحث في الآيات',
            selected: tab == _PanelTab.search,
            onTap: () => onChanged(_PanelTab.search),
          ),
        ],
      ),
    );
  }
}

class _NarrowSwitch extends StatelessWidget {
  const _NarrowSwitch({required this.showPage, required this.onChanged});

  final bool showPage;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _SwitchHalf(
            label: 'الصفحة',
            selected: showPage,
            onTap: () => onChanged(true),
          ),
          _SwitchHalf(
            label: 'فهرس السور',
            selected: !showPage,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }
}

class _SwitchHalf extends StatelessWidget {
  const _SwitchHalf({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.mosque : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: selected ? AppColors.paper : AppColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
