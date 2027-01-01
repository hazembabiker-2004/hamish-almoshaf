/// بطاقة «ذكر كل ٣ دقائق» في شاشة الأذكار: إشعار ذكر بلا
/// وقت ثابت يأتي كل ٣ دقائق بذكر جديد، يعمل افتراضياً
/// ويوقف من هنا فوراً، وهدوؤه الليلي يعمل افتراضياً فلا
/// يزعج من ١١ ليلاً إلى ٥ فجراً. الإشعار يستبدل نفسه
/// بمعرفه الواحد فلا يكدس في الدرج.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widgets.dart'
    show arabicDigits;
import 'package:hamish_almushaf/core/notifications/notifications.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/prayer/clock_format.dart';

class FrequentDhikrCard extends StatefulWidget {
  const FrequentDhikrCard({super.key, this.service});

  /// خدمة الإشعارات؛ بلا تمرير تنشأ هنا، وتحقن في الاختبارات.
  final NotificationsService? service;

  @override
  State<FrequentDhikrCard> createState() => _FrequentDhikrCardState();
}

class _FrequentDhikrCardState extends State<FrequentDhikrCard> {
  late final NotificationsService _service =
      widget.service ?? NotificationsService();

  NotificationSettings? _settings;
  bool _busy = false;
  String? _note;
  bool _permissionDenied = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    NotificationSettings settings = const NotificationSettings();
    try {
      settings = await _service.loadSettings();
    } on Object {
      // الافتراضي: يعمل وهدوؤه الليلي يعمل.
    }
    if (mounted) {
      setState(() => _settings = settings);
    }
  }

  Future<void> _apply({required bool enabled, required bool quiet}) async {
    final NotificationSettings? previous = _settings;
    setState(() {
      _busy = true;
      _note = null;
      _permissionDenied = false;
      if (previous != null) {
        _settings = previous.copyWith(
          frequentDhikrEnabled: enabled,
          frequentDhikrQuietNightEnabled: quiet,
        );
      }
    });
    try {
      final ({
        NotificationSettings settings,
        bool notificationsGranted
      }) result = await _service.applyFrequentDhikr(
        enabled: enabled,
        quietNightEnabled: quiet,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _settings = result.settings;
        _busy = false;
        _permissionDenied = enabled && !result.notificationsGranted;
        _note = !enabled
            ? 'أوقفنا الذكر المتكرر.'
            : result.notificationsGranted
                ? 'ذكر جديد كل ٣ دقائق'
                    '${quiet ? '، ويصمت ليلاً' : ''}.'
                : 'شغّلناه، لكن إذن الإشعارات غير ممنوح على هاتفك.';
      });
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _settings = previous;
        _busy = false;
        _note = 'تعذر تغيير هذا الإعداد على هاتفك الآن، حاول مرة أخرى.';
      });
    }
  }

  /// صف مفتاح واحد: العنوان والمفتاح بجانبه مباشرة في
  /// السطر نفسه، وسطر شرح قصير تحتهما، فلا يبحث المستخدم
  /// عن المفتاح ولا يقرأ فقرة ليفهمه.
  Widget _switchRow({
    required String title,
    required String explanation,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16.5,
                  height: 1.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Semantics(
              label: '$title، ${value ? 'مفعّل' : 'متوقف'}. $explanation',
              child: SizedBox(
                width: 64,
                height: 56,
                child: Center(
                  child: Switch(
                    value: value,
                    onChanged: onChanged,
                    activeTrackColor: AppColors.mosque,
                  ),
                ),
              ),
            ),
          ],
        ),
        Text(
          explanation,
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 14,
            height: 1.65,
            fontWeight: FontWeight.w600,
            color: AppColors.goldDark,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final NotificationSettings? settings = _settings;
    final bool enabled = settings?.frequentDhikrEnabled ?? true;
    final bool quiet = settings?.frequentDhikrQuietNightEnabled ?? true;
    final int interval = settings?.frequentDhikrIntervalMinutes ?? 3;
    final DayTime quietStart =
        settings?.frequentDhikrQuietStart ?? const DayTime(23, 0);
    final DayTime quietEnd =
        settings?.frequentDhikrQuietEnd ?? const DayTime(5, 0);
    String clock(DayTime time) => formatClock12ArParts(time.hour, time.minute);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.gold, width: 1.2),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              HamishIconView(
                icon: HamishIcon.tasbih,
                size: 28,
                color: AppColors.mosque,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'ذكر يرافق يومك',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mosqueDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _switchRow(
            title: 'ذكر متكرر كل ${arabicDigits(interval)} دقائق',
            explanation: 'إشعار بذكر جديد بمصدره، يستبدل نفسه '
                'فلا يكدس في درج هاتفك.',
            value: enabled,
            onChanged: _busy || settings == null
                ? null
                : (bool value) =>
                    unawaited(_apply(enabled: value, quiet: quiet)),
          ),
          if (enabled) ...<Widget>[
            const SizedBox(height: 8),
            Divider(color: AppColors.gold.withValues(alpha: 0.45), height: 1),
            const SizedBox(height: 4),
            _switchRow(
              title: 'هدوء ليلي',
              explanation: 'يصمت من ${clock(quietStart)} إلى '
                  '${clock(quietEnd)} ويستأنف وحده بعدها.',
              value: quiet,
              onChanged: _busy || settings == null
                  ? null
                  : (bool value) =>
                      unawaited(_apply(enabled: true, quiet: value)),
            ),
          ],
          if (_note != null) ...<Widget>[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                _note!,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14.5,
                  height: 1.7,
                  fontWeight: FontWeight.w800,
                  color: _permissionDenied ? AppColors.clay : AppColors.mosque,
                ),
              ),
            ),
          ],
          if (_permissionDenied) ...<Widget>[
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: OutlinedButton(
                onPressed: () => unawaited(_service.openNotificationSettings()),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.mosqueDark,
                  side: BorderSide(color: AppColors.mosque, width: 1.4),
                  textStyle: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: const Text('فتح إعدادات إشعارات التطبيق'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
