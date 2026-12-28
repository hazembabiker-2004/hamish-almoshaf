import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_data.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/drawn_portrait.dart';

/// درس «تعلّم التلاوة» يفتح من الأسفل: آيات السورة كلها، آية كبيرة بهامش
/// مذهب، تظليل كلمة كلمة مع بث ملف الآية المفردة من مرآة
/// آية بآية العامة عبر بوابة الصوت وحالة مشغلها الواحدة،
/// تكرار وسرعة وإخفاء واكشف وإتقان، وتنزيل اختياري للآية أو
/// آيات السورة إلى ذاكرة الهاتف العامة، ونسبة المصدر وترخيصه.
class TeacherSheet extends StatefulWidget {
  const TeacherSheet({
    super.key,
    required this.teacher,
    required this.audioGateway,
  });

  final Reciter teacher;
  final ReciterAudioGateway audioGateway;

  @override
  State<TeacherSheet> createState() => _TeacherSheetState();
}

class _TeacherSheetState extends State<TeacherSheet> {
  static const List<(int, String)> _surahChoices = [
    (1, 'الفاتحة'),
    (112, 'الإخلاص'),
    (113, 'الفلق'),
    (114, 'الناس'),
  ];

  int _surahNumber = 1;
  int _ayahIndex = 0;
  int _repeatTarget = 3;
  int _repeatDone = 0;
  String _speed = 'متوسطة';
  bool _hidden = false;
  bool _playing = false;
  bool _downloadingSurah = false;
  String? _gatewayMessage;
  int _wordIndex = -1;
  final Set<String> _mastered = <String>{};
  Timer? _timer;

  List<String> get _ayahs => kAyahsSample[_surahNumber] ?? const [];
  String get _ayahText => _ayahs[_ayahIndex];
  List<String> get _words => _ayahText.split(' ');
  String get _masteryKey => '$_surahNumber:${_ayahIndex + 1}';

  /// طلب الآية الحالية: ملفها المفرد من مرآة آية بآية وبديله،
  /// لا رابط سورة كاملة ولا رابط فارغ.
  AudioTrackRequest get _currentRequest => _requestFor(_ayahIndex + 1);

  AudioTrackRequest _requestFor(int ayahNumber) =>
      AudioTrackRequest.forTeacherAyah(
        widget.teacher,
        _surahNumber,
        ayahNumber,
      );

  @override
  void initState() {
    super.initState();
    widget.audioGateway.playbackState.addListener(_onPlaybackChanged);
    widget.audioGateway.downloadStates.addListener(_onDownloadsChanged);
  }

  void _onDownloadsChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  /// التظليل كلمة كلمة يتبع حالة المشغل الواحدة، فلا يتحرك بلا صوت
  /// ولا يبقى مشتغلاً إذا أُوقف من موضع آخر.
  void _onPlaybackChanged() {
    if (!mounted) {
      return;
    }
    final state = widget.audioGateway.playbackState.value;
    final mine = state.isCurrent(_currentRequest);
    if (mine && state.isPlaying && !_playing) {
      _startHighlight();
    } else if ((!mine || !state.isPlaying) && _playing) {
      _timer?.cancel();
      _timer = null;
      setState(() {
        _playing = false;
        _wordIndex = -1;
      });
    }
    final message = mine &&
            (state.status == AudioPlaybackStatus.unavailable ||
                state.status == AudioPlaybackStatus.error)
        ? state.message
        : null;
    if (message != _gatewayMessage) {
      setState(() => _gatewayMessage = message);
    }
  }

  Duration get _wordStep => switch (_speed) {
        'بطيئة' => const Duration(milliseconds: 1100),
        'عادية' => const Duration(milliseconds: 450),
        _ => const Duration(milliseconds: 750),
      };

  @override
  void dispose() {
    widget.audioGateway.playbackState.removeListener(_onPlaybackChanged);
    widget.audioGateway.downloadStates.removeListener(_onDownloadsChanged);
    _timer?.cancel();
    super.dispose();
  }

  void _stopPlayback() {
    _timer?.cancel();
    _timer = null;
    final state = widget.audioGateway.playbackState.value;
    if (state.request?.reciterId == widget.teacher.id &&
        state.status != AudioPlaybackStatus.idle) {
      unawaited(widget.audioGateway.stop());
    }
    if (mounted) {
      setState(() {
        _playing = false;
        _wordIndex = -1;
      });
    }
  }

  void _togglePlay() {
    final state = widget.audioGateway.playbackState.value;
    if (_playing || (state.isCurrent(_currentRequest) && state.isPlaying)) {
      unawaited(widget.audioGateway.pause());
      return;
    }
    if (state.isCurrent(_currentRequest) && state.isPaused) {
      unawaited(widget.audioGateway.resume());
      return;
    }
    setState(() {
      _repeatDone = 0;
      _gatewayMessage = null;
    });
    unawaited(widget.audioGateway.play(_currentRequest));
  }

  void _startHighlight() {
    setState(() {
      _playing = true;
      _wordIndex = 0;
      _gatewayMessage = null;
    });
    _timer?.cancel();
    _timer = Timer.periodic(_wordStep, (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_wordIndex < _words.length - 1) {
          _wordIndex++;
        } else if (_repeatDone + 1 < _repeatTarget) {
          _repeatDone++;
          _wordIndex = 0;
          unawaited(widget.audioGateway.play(_currentRequest));
        } else {
          _repeatDone = _repeatTarget;
          timer.cancel();
          _timer = null;
          _playing = false;
          _wordIndex = -1;
          unawaited(widget.audioGateway.stop());
        }
      });
    });
  }

  /// تنزيل اختياري لملف الآية الحالية وحده إلى ذاكرة الهاتف
  /// العامة عبر خدمة التنزيل الموجودة، بترخيص المصدر.
  void _downloadCurrentAyah() {
    unawaited(widget.audioGateway.download(_currentRequest));
  }

  /// تنزيل اختياري لآيات السورة الحالية آية آية (والبسملة حيث
  /// توجد) إلى ذاكرة الهاتف العامة، بالتتابع عبر البوابة نفسها
  /// فلا حزمة كبيرة ولا كسر لخدمة التنزيل.
  Future<void> _downloadSurahAyahs() async {
    if (_downloadingSurah) {
      return;
    }
    setState(() => _downloadingSurah = true);
    try {
      final int count = kSurahAyahCounts[_surahNumber - 1];
      if (AyahAudioMirror.hasBasmala(_surahNumber)) {
        await widget.audioGateway.download(_requestFor(0));
      }
      for (int ayah = 1; ayah <= count; ayah++) {
        await widget.audioGateway.download(_requestFor(ayah));
      }
    } finally {
      if (mounted) {
        setState(() => _downloadingSurah = false);
      }
    }
  }

  /// حالة تنزيل آيات السورة الحالية كما في بوابة الصوت.
  String get _downloadStatus {
    final Map<String, AudioDownloadState> states =
        widget.audioGateway.downloadStates.value;
    final int count = kSurahAyahCounts[_surahNumber - 1];
    final int total =
        count + (AyahAudioMirror.hasBasmala(_surahNumber) ? 1 : 0);
    int downloaded = 0;
    bool anyDownloading = _downloadingSurah;
    bool anyError = false;
    final List<int> ayahs = <int>[
      if (AyahAudioMirror.hasBasmala(_surahNumber)) 0,
      for (int ayah = 1; ayah <= count; ayah++) ayah,
    ];
    for (final int ayah in ayahs) {
      final AudioDownloadState? state = states[_requestFor(ayah).key];
      if (state?.status == AudioDownloadStatus.downloaded) {
        downloaded++;
      } else if (state?.status == AudioDownloadStatus.downloading) {
        anyDownloading = true;
      } else if (state?.status == AudioDownloadStatus.error ||
          state?.status == AudioDownloadStatus.unavailable) {
        anyError = true;
      }
    }
    if (anyDownloading) {
      return 'يُنزَّل إلى ذاكرة هاتفك العامة: $downloaded من $total ملفاً.';
    }
    if (downloaded == total) {
      return 'آيات السورة كلها على هاتفك في Music/هامش المصحف '
          '($downloaded من $total)، وتشغَّل منها بلا بث.';
    }
    if (anyError) {
      return 'تعذر تنزيل بعض الملفات ($downloaded من $total على '
          'هاتفك)؛ البث يعمل، وحاول التنزيل مرة أخرى.';
    }
    if (downloaded > 0) {
      return 'على هاتفك $downloaded من $total ملفاً من هذه السورة.';
    }
    return 'التنزيل اختياري إلى Music/هامش المصحف في ذاكرة '
        'هاتفك العامة، والبث يعمل بلا تنزيل.';
  }

  void _goToAyah(int index) {
    _stopPlayback();
    setState(() {
      _ayahIndex = index < 0
          ? 0
          : index > _ayahs.length - 1
              ? _ayahs.length - 1
              : index;
      _repeatDone = 0;
      _hidden = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.92;
    final masteredHere = _mastered.contains(_masteryKey);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 52,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: 92,
                      child: DrawnPortrait(
                        seed: widget.teacher.portraitSeed,
                        photoAsset: widget.teacher.photoAsset,
                        height: 92,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.teacher.name,
                          style: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        const Text(
                          'تعلّم التلاوة · مصحف كامل 114 سورة · آية آية',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.goldDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SectionTitle(
                title: 'اختر السورة',
                subtitle: 'آيات السورة كلها أمامك، اختر آية للبدء منها.',
              ),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final (number, name) in _surahChoices)
                    _ChoiceChip(
                      label: name,
                      selected: _surahNumber == number,
                      onTap: () {
                        _stopPlayback();
                        setState(() {
                          _surahNumber = number;
                          _ayahIndex = 0;
                          _repeatDone = 0;
                          _hidden = false;
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < _ayahs.length; i++)
                    _ChoiceChip(
                      label: 'آية ${i + 1}',
                      selected: _ayahIndex == i,
                      onTap: () => _goToAyah(i),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              MarginFrame(
                marginLabel: 'الآية ${_ayahIndex + 1}',
                child: _hidden
                    ? Column(
                        children: [
                          const Text(
                            'الآية مخفية لتسمع وتردد من حفظك.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 17,
                              height: 1.7,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 52,
                            child: FilledButton(
                              onPressed: () => setState(() => _hidden = false),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.mosque,
                                foregroundColor: AppColors.paper,
                                textStyle: const TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              child: const Text('اكشف الآية'),
                            ),
                          ),
                        ],
                      )
                    : RichText(
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                        text: TextSpan(
                          style: const TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 32,
                            height: 2,
                            color: AppColors.ink,
                          ),
                          children: [
                            for (var i = 0; i < _words.length; i++)
                              TextSpan(
                                text: i == _words.length - 1
                                    ? _words[i]
                                    : '${_words[i]} ',
                                style: TextStyle(
                                  backgroundColor:
                                      i == _wordIndex ? AppColors.mist : null,
                                  color: i == _wordIndex
                                      ? AppColors.mosqueDark
                                      : AppColors.ink,
                                  fontWeight: i == _wordIndex
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                ),
                              ),
                            TextSpan(
                              text: '  ﴿${_ayahIndex + 1}﴾',
                              style: const TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 22,
                                color: AppColors.goldDark,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: 14),
              Text(
                'تقدم الدرس: الآية ${_ayahIndex + 1} من ${_ayahs.length}، '
                'التكرار $_repeatDone من $_repeatTarget، '
                'أتقنت ${_mastered.length} آية في هذا الدرس.',
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 56,
                      child: FilledButton.icon(
                        onPressed: _togglePlay,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.mosque,
                          foregroundColor: AppColors.paper,
                          textStyle: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        icon: HamishIconView(
                          icon: _playing ? HamishIcon.pause : HamishIcon.play,
                          size: 24,
                          color: AppColors.paper,
                        ),
                        label: Text(
                          _playing ? 'إيقاف الترديد' : 'شغّل وردد مع الشيخ',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_gatewayMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  _gatewayMessage!,
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mosque,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _ActionButton(
                    label: 'نزّل هذه الآية',
                    icon: HamishIcon.download,
                    active: false,
                    onTap: _downloadingSurah ? null : _downloadCurrentAyah,
                  ),
                  _ActionButton(
                    label: 'نزّل آيات السورة',
                    icon: HamishIcon.download,
                    active: _downloadingSurah,
                    onTap: _downloadingSurah
                        ? null
                        : () => unawaited(_downloadSurahAyahs()),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _downloadStatus,
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                  color: AppColors.goldDark,
                ),
              ),
              const SectionTitle(title: 'عدد مرات التكرار'),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final count in [1, 3, 5, 10])
                    _ChoiceChip(
                      label: '$count مرات',
                      selected: _repeatTarget == count,
                      onTap: () => setState(() {
                        _repeatTarget = count;
                        _repeatDone = 0;
                      }),
                    ),
                ],
              ),
              const SectionTitle(title: 'سرعة الترديد'),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final speed in ['بطيئة', 'متوسطة', 'عادية'])
                    _ChoiceChip(
                      label: speed,
                      selected: _speed == speed,
                      onTap: () => setState(() => _speed = speed),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _ActionButton(
                    label: _hidden ? 'الآية مخفية' : 'إخفاء الآية',
                    icon: HamishIcon.star,
                    active: _hidden,
                    onTap: () => setState(() => _hidden = !_hidden),
                  ),
                  _ActionButton(
                    label: 'السابق',
                    icon: HamishIcon.chevron,
                    flipIcon: true,
                    active: false,
                    onTap:
                        _ayahIndex > 0 ? () => _goToAyah(_ayahIndex - 1) : null,
                  ),
                  _ActionButton(
                    label: 'التالي',
                    icon: HamishIcon.chevron,
                    active: false,
                    onTap: _ayahIndex < _ayahs.length - 1
                        ? () => _goToAyah(_ayahIndex + 1)
                        : null,
                  ),
                  _ActionButton(
                    label: masteredHere
                        ? 'أتقنت هذه الآية'
                        : 'أتقنت هذه الآية؟ علّمها',
                    icon: HamishIcon.check,
                    active: masteredHere,
                    onTap: () => setState(() {
                      if (masteredHere) {
                        _mastered.remove(_masteryKey);
                      } else {
                        _mastered.add(_masteryKey);
                      }
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                AyahMirrorAttribution.notice,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 13,
                  height: 1.7,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 6),
              const SelectableText(
                '${AyahMirrorAttribution.sourceUrl} · '
                'الترخيص ${AyahMirrorAttribution.licenseName}: '
                '${AyahMirrorAttribution.licenseUrl}',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 12,
                  height: 1.6,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 52,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.mosque,
                    side: const BorderSide(color: AppColors.mosque, width: 1.4),
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('إنهاء الدرس وإغلاقه'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52, minWidth: 76),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.mosque : AppColors.paperWarm,
            border: Border.all(
              color: selected ? AppColors.mosqueDark : AppColors.goldDark,
              width: 1.2,
            ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: selected ? AppColors.paper : AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
    this.flipIcon = false,
  });

  final String label;
  final HamishIcon icon;
  final bool active;
  final bool flipIcon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      button: true,
      selected: active,
      label: enabled ? label : '$label، غير متاح الآن',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52, minWidth: 118),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: active ? AppColors.mist : AppColors.paperWarm,
            border: Border.all(
              color: enabled ? AppColors.goldDark : AppColors.gold,
              width: 1.2,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              HamishIconView(
                icon: icon,
                flipHorizontal: flipIcon,
                size: 24,
                color: enabled ? AppColors.mosque : AppColors.goldDark,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: enabled ? AppColors.ink : AppColors.goldDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
