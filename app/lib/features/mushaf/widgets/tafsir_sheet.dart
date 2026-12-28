import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/tafsir_service.dart';
import 'package:hamish_almushaf/features/reciters/qurancom_data.dart';

/// لوح تفسير سفلي: تفسير الآية آية آية من Quran.com عند
/// فتحه بطلب المستخدم، باختيار من التفاسير العربية السبعة،
/// ونسبة المصدر مكتوبة. بلا إنترنت رسالة بسيطة وزر إعادة،
/// والمصحف نفسه يعمل كاملاً دون هذا اللوح.
class TafsirSheet extends StatefulWidget {
  const TafsirSheet({
    super.key,
    required this.surah,
    required this.ayah,
    this.service,
  });

  final Surah surah;
  final Ayah ayah;

  /// خدمة التفسير؛ تمرر وهمية في الاختبارات.
  final TafsirService? service;

  @override
  State<TafsirSheet> createState() => _TafsirSheetState();
}

class _TafsirSheetState extends State<TafsirSheet> {
  late final TafsirService _service = widget.service ?? TafsirService();
  TafsirChoice _choice = kArabicTafsirs.first;
  String? _text;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final String text = await _service.ayahTafsir(
        _choice.id,
        widget.surah.id,
        widget.ayah.ayahNo,
      );
      if (mounted) {
        setState(() {
          _text = text;
          _loading = false;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
              Semantics(
                header: true,
                child: Text(
                  'تفسير الآية ${widget.ayah.ayahNo} من سورة ${widget.surah.nameAr}',
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.mist,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.gold),
                ),
                child: Text(
                  widget.ayah.textUthmani,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 26,
                    height: 1.9,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final TafsirChoice choice in kArabicTafsirs)
                    Semantics(
                      button: true,
                      selected: _choice.id == choice.id,
                      label: '${choice.nameAr}، ${choice.authorAr}'
                          '${_choice.id == choice.id ? '، مختار' : ''}',
                      onTap: () {
                        setState(() => _choice = choice);
                        unawaited(_load());
                      },
                      child: ExcludeSemantics(
                        child: InkWell(
                          onTap: () {
                            setState(() => _choice = choice);
                            unawaited(_load());
                          },
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 56),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: _choice.id == choice.id
                                  ? AppColors.mosque
                                  : AppColors.paperWarm,
                              border: Border.all(
                                color: _choice.id == choice.id
                                    ? AppColors.mosqueDark
                                    : AppColors.goldDark,
                                width: 1.2,
                              ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_choice.id == choice.id) ...[
                                  const HamishIconView(
                                    icon: HamishIcon.check,
                                    size: 20,
                                    color: AppColors.paper,
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Flexible(
                                  child: Text(
                                    choice.nameAr,
                                    style: TextStyle(
                                      fontFamily: 'IBMPlexSansArabic',
                                      fontSize: 15,
                                      fontWeight: _choice.id == choice.id
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: _choice.id == choice.id
                                          ? AppColors.paper
                                          : AppColors.ink,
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
              const SizedBox(height: 16),
              if (_loading)
                const Text(
                  'جارٍ جلب التفسير، لحظة هادئة…',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.goldDark,
                  ),
                )
              else if (_failed) ...[
                const Text(
                  'تعذر جلب التفسير الآن. '
                  'تحقق من اتصالك وحاول مرة أخرى.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    height: 1.7,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: OutlinedButton(
                    onPressed: () => unawaited(_load()),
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
                    child: const Text('حاول جلب التفسير مرة أخرى'),
                  ),
                ),
              ] else
                Text(
                  _text ?? '',
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 17,
                    height: 1.8,
                    color: AppColors.ink,
                  ),
                ),
              const SizedBox(height: 14),
              Text(
                '${_choice.nameAr} · ${_choice.authorAr} · من Quran.com\n'
                '$kQuranComAttribution',
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.mosque,
                    foregroundColor: AppColors.paper,
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('إغلاق التفسير'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
