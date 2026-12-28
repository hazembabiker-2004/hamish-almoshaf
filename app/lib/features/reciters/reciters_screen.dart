import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/qurancom_reciters.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/reciter_card.dart';
import 'package:hamish_almushaf/features/reciters/widgets/reciter_sheet.dart';
import 'package:hamish_almushaf/features/reciters/widgets/teacher_sheet.dart';

enum _ReciterFilter { all, learn, sudanese, general }

/// شاشة القراء: بحث وشرائح خيارات، «تعلّم التلاوة» بارز يظهر المشايخ
/// الثلاثة فقط، وقراء السودان الأربعة عشر أولاً ثم الأساسيون الثمانية
/// وعفيف محمد تاج تحت إثيوبيا. شريط مشغل واحد ظاهر أسفل الشاشة يتبع
/// حالة بوابة الصوت وحدها.
class RecitersScreen extends StatefulWidget {
  const RecitersScreen({super.key, this.audioGateway, this.repository});

  /// بوابة الصوت؛ يمررها الهيكل محوّلاً حقيقياً إلى محرك الصوت،
  /// وغيابها ينشئ المحوّل الحقيقي نفسه هنا.
  final ReciterAudioGateway? audioGateway;

  /// مستودع المصحف المشترك؛ يمرره الهيكل نفسه الذي يشاركه
  /// المصحف والورد والإعدادات إلى لوح المعلّم، وغيابه ينشئ
  /// مستودع بذرة Tanzil الحقيقي في اللوح عند فتحه.
  final QuranRepository? repository;

  @override
  State<RecitersScreen> createState() => _RecitersScreenState();
}

class _RecitersScreenState extends State<RecitersScreen> {
  _ReciterFilter _filter = _ReciterFilter.all;
  String _query = '';
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _favorites = <String>{};
  late final ReciterAudioGateway _gateway;
  CoreReciterAudioGateway? _ownedGateway;
  List<Reciter> _quranCom = const <Reciter>[];

  @override
  void initState() {
    super.initState();
    _gateway =
        widget.audioGateway ?? (_ownedGateway = CoreReciterAudioGateway());
    unawaited(
      loadQuranComReciters().then((List<Reciter> reciters) {
        if (mounted) {
          setState(() => _quranCom = reciters);
        }
      }),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _ownedGateway?.dispose();
    super.dispose();
  }

  bool _matches(Reciter reciter) =>
      _query.isEmpty || reciter.name.contains(_query.trim());

  void _openReciter(Reciter reciter) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.paper,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ReciterSheet(reciter: reciter, audioGateway: _gateway),
    );
  }

  void _openTeacher(Reciter teacher) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.paper,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => TeacherSheet(
        teacher: teacher,
        audioGateway: _gateway,
        repository: widget.repository,
      ),
    );
  }

  void _toggleFavorite(Reciter reciter) {
    setState(() {
      if (_favorites.contains(reciter.id)) {
        _favorites.remove(reciter.id);
      } else {
        _favorites.add(reciter.id);
      }
    });
  }

  Widget _grid(List<Reciter> reciters, {required bool teacher}) {
    if (reciters.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Text(
          'لا قارئ بهذا الاسم في القائمة، جرّب كلمة أقصر.',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 15,
            color: AppColors.goldDark,
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1024
            ? 4
            : constraints.maxWidth >= 700
                ? 3
                : constraints.maxWidth >= 340
                    ? 2
                    : 1;
        const gap = 16.0;
        final cardWidth =
            (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final reciter in reciters)
              SizedBox(
                width: cardWidth,
                child: ReciterCard(
                  reciter: reciter,
                  favorite: _favorites.contains(reciter.id),
                  actionLabel: teacher ? 'تعلّم معه' : 'افتح صفحته',
                  onOpen: () =>
                      teacher ? _openTeacher(reciter) : _openReciter(reciter),
                  onToggleFavorite: () => _toggleFavorite(reciter),
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final teachers = kTeachers.where(_matches).toList();
    final sudanese = kSudaneseReciters.where(_matches).toList();
    final general = kGeneralReciters.where(_matches).toList();
    final quranCom = _quranCom.where(_matches).toList();

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: const Text(
                        'القراء',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'قراء السودان الأربعة عشر في المقدمة دائماً، '
                      'ثم الأساسيون الثمانية وعفيف محمد تاج من إثيوبيا.',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        height: 1.6,
                        color: AppColors.goldDark,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _searchController,
                      onChanged: (value) => setState(() => _query = value),
                      style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        color: AppColors.ink,
                      ),
                      decoration: InputDecoration(
                        labelText: 'بحث في القراء',
                        hintText: 'ابحث باسم القارئ',
                        hintStyle: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          color: AppColors.goldDark,
                        ),
                        prefixIcon: const Padding(
                          padding: EdgeInsets.all(12),
                          child: HamishIconView(
                            icon: HamishIcon.search,
                            size: 24,
                            color: AppColors.mosque,
                          ),
                        ),
                        filled: true,
                        fillColor: AppColors.paperWarm,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.gold),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.gold),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                              color: AppColors.mosque, width: 2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: OutlinedButton(
                        onPressed: _query.trim().isEmpty
                            ? null
                            : () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.mosqueDark,
                          side: const BorderSide(
                            color: AppColors.goldDark,
                            width: 1.4,
                          ),
                          textStyle: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: const Text('امسح بحث القراء'),
                      ),
                    ),
                    if (_query.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          'وجدنا ${teachers.length + sudanese.length + general.length + quranCom.length} '
                          'قارئاً بهذا البحث.',
                          style: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.goldDark,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _FilterChip(
                          label: 'الكل',
                          selected: _filter == _ReciterFilter.all,
                          prominent: false,
                          onTap: () =>
                              setState(() => _filter = _ReciterFilter.all),
                        ),
                        _FilterChip(
                          label: 'تعلّم التلاوة',
                          selected: _filter == _ReciterFilter.learn,
                          prominent: true,
                          onTap: () =>
                              setState(() => _filter = _ReciterFilter.learn),
                        ),
                        _FilterChip(
                          label: 'قراء السودان',
                          selected: _filter == _ReciterFilter.sudanese,
                          prominent: false,
                          onTap: () =>
                              setState(() => _filter = _ReciterFilter.sudanese),
                        ),
                        _FilterChip(
                          label: 'قراء عامون',
                          selected: _filter == _ReciterFilter.general,
                          prominent: false,
                          onTap: () =>
                              setState(() => _filter = _ReciterFilter.general),
                        ),
                      ],
                    ),
                    if (_filter == _ReciterFilter.learn) ...[
                      const SectionTitle(
                        title: 'تعلّم التلاوة آية آية',
                        subtitle:
                            'المشايخ الثلاثة فقط، مصحف كل واحد كامل 114 سورة مقطعاً آية آية. '
                            'اختر شيخاً فتظهر الآيات من الأسفل.',
                      ),
                      _grid(teachers, teacher: true),
                    ],
                    if (_filter == _ReciterFilter.all ||
                        _filter == _ReciterFilter.sudanese) ...[
                      const SectionTitle(
                        title: 'قراء السودان',
                        subtitle:
                            'أربعة عشر قارئاً في المقدمة كما يليق بأهل البلد.',
                      ),
                      _grid(sudanese, teacher: false),
                    ],
                    if (_filter == _ReciterFilter.all ||
                        _filter == _ReciterFilter.general) ...[
                      const SectionTitle(
                        title: 'قراء عامون',
                        subtitle:
                            'الأساسيون الثمانية، وعفيف محمد تاج من إثيوبيا.',
                      ),
                      _grid(general, teacher: false),
                      const SectionTitle(
                        title: 'قراء Quran.com',
                        subtitle: 'أصواتهم وصورهم من Quran.com. '
                            'الاستماع مباشرة، والتنزيل ينتظر إذن صاحب الحق.',
                      ),
                      if (quranCom.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'جارٍ تجهيز قراء Quran.com، لحظة هادئة…',
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.goldDark,
                            ),
                          ),
                        )
                      else
                        _grid(quranCom, teacher: false),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        _PlayerBar(gateway: _gateway),
      ],
    );
  }
}

/// شريط المشغل الواحد الظاهر: ما يُشغَّل الآن وحالته وأزراره،
/// يختفي عند الخمول التام ولا حالة له غير حالة البوابة.
class _PlayerBar extends StatelessWidget {
  const _PlayerBar({required this.gateway});

  final ReciterAudioGateway gateway;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AudioPlaybackState>(
      valueListenable: gateway.playbackState,
      builder: (context, state, _) {
        final request = state.request;
        if (request == null || state.status == AudioPlaybackStatus.idle) {
          return const SizedBox.shrink();
        }
        final statusText = switch (state.status) {
          AudioPlaybackStatus.playing => 'يُشغَّل الآن',
          AudioPlaybackStatus.paused => 'متوقف مؤقتاً',
          AudioPlaybackStatus.loading => 'جارٍ التجهيز',
          AudioPlaybackStatus.unavailable ||
          AudioPlaybackStatus.error =>
            state.message ?? 'تعذر التشغيل الآن',
          AudioPlaybackStatus.idle => '',
        };
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.paperWarm,
            border: Border(
              top: BorderSide(color: AppColors.gold, width: 1.4),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      request.label,
                      style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      statusText,
                      style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.goldDark,
                      ),
                    ),
                  ],
                ),
              ),
              if (state.isPlaying || state.isPaused) ...[
                Semantics(
                  button: true,
                  label: state.isPlaying
                      ? 'إيقاف التشغيل مؤقتاً'
                      : 'استئناف التشغيل',
                  onTap: state.isPlaying ? gateway.pause : gateway.resume,
                  child: ExcludeSemantics(
                    child: InkWell(
                      key: const ValueKey<String>('player-toggle'),
                      onTap: state.isPlaying ? gateway.pause : gateway.resume,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 96,
                          minHeight: 56,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.goldDark),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            HamishIconView(
                              icon: state.isPlaying
                                  ? HamishIcon.pause
                                  : HamishIcon.play,
                              size: 26,
                              color: AppColors.mosque,
                            ),
                            Text(
                              state.isPlaying ? 'إيقاف مؤقت' : 'استئناف',
                              style: const TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.mosqueDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: OutlinedButton(
                  onPressed: gateway.stop,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.mosque,
                    side: const BorderSide(
                      color: AppColors.mosque,
                      width: 1.4,
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('إيقاف'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.prominent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool prominent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final background = selected
        ? AppColors.mosque
        : prominent
            ? AppColors.mist
            : AppColors.paperWarm;
    final foreground = selected ? AppColors.paper : AppColors.ink;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: BoxConstraints(
              minHeight: 56,
              minWidth: prominent ? 168 : 104,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: background,
              border: Border.all(
                color: prominent ? AppColors.goldDark : AppColors.gold,
                width: prominent ? 2 : 1.2,
              ),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (prominent) ...[
                  HamishIconView(
                    icon: HamishIcon.reciter,
                    size: 24,
                    color: selected ? AppColors.paper : AppColors.mosque,
                  ),
                  const SizedBox(width: 8),
                ],
                if (selected) ...[
                  HamishIconView(
                    icon: HamishIcon.check,
                    size: 20,
                    color: foreground,
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: prominent ? 18 : 16,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
