import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// الأذونات مشروحة بمفاتيح مكتوبة الحالة، هيكل نموذج لا يطلب إذناً
/// حقيقياً بعد، وكل إذن يشرح فائدته قبل أي طلب.
class PermissionsSection extends StatefulWidget {
  const PermissionsSection({super.key});

  @override
  State<PermissionsSection> createState() => _PermissionsSectionState();
}

class _PermissionsSectionState extends State<PermissionsSection> {
  final Map<String, bool> _values = <String, bool>{
    'notifications': true,
    'location': false,
    'storage': false,
    'alarms': true,
  };

  static const List<(String, HamishIcon, String, String)> _items = [
    (
      'notifications',
      HamishIcon.lantern,
      'الإشعارات',
      'لتنبيهك عند دخول وقت الصلاة ووقت وردك اليومي، ولا إشعارات غيرها.',
    ),
    (
      'location',
      HamishIcon.compass,
      'الموقع',
      'لحساب مواقيت مدينتك واتجاه القبلة على هاتفك، ولا يغادر موقعك هاتفك.',
    ),
    (
      'storage',
      HamishIcon.download,
      'التخزين',
      'لحفظ التلاوات التي تنزّلها في تخزين هاتفك العام، فتبقى لك ولو حذفت التطبيق.',
    ),
    (
      'alarms',
      HamishIcon.minaret,
      'المنبهات الدقيقة',
      'حتى يصلك تنبيه الأذان في وقته تماماً لا بعده بدقائق.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(
          title: 'الأذونات',
          subtitle: 'هيكل نموذج: المفاتيح تتحرك ولا يطلب إذن حقيقي بعد، '
              'وكل إذن مشروح قبل أن يطلب منك.',
        ),
        for (final (key, icon, title, explanation) in _items)
          Semantics(
            button: true,
            toggled: _values[key],
            label: '$title، ${_values[key]! ? 'مفعّل' : 'متوقف'}، '
                'اضغط الصف كله للتبديل',
            child: InkWell(
              onTap: () => setState(() => _values[key] = !_values[key]!),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.paper,
                  border: Border.all(color: AppColors.gold),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HamishIconView(
                        icon: icon, size: 30, color: AppColors.mosque),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            explanation,
                            style: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 14,
                              height: 1.6,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _values[key]!
                                ? 'الحالة: مفعّل في هذا الهيكل'
                                : 'الحالة: متوقف في هذا الهيكل',
                            style: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.goldDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 64,
                      height: 56,
                      child: Switch(
                        value: _values[key]!,
                        activeThumbColor: AppColors.paper,
                        activeTrackColor: AppColors.mosque,
                        inactiveThumbColor: AppColors.paper,
                        inactiveTrackColor: AppColors.gold,
                        onChanged: (value) =>
                            setState(() => _values[key] = value),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
