import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/app_version.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/settings/developer_links.dart';
import 'package:hamish_almushaf/features/update/update_section.dart';

/// قسم «عن التطبيق» في الإعدادات، وهو المكان الواحد لتفاصيل
/// التطبيق ومصادره وحقوقه وعن مطوره: الاسم بالرقعة والإصدار
/// ووصف التطبيق ومجانيته، والإهداء الوقور حرفياً، ومدخل
/// «المصادر والحقوق» الكامل (نص المصحف والتلاوات والأذكار
/// والخطوط والمدن ونسبها وتراخيصها)، ثم عن المطور ببياناته
/// الكاملة المعلنة: اسمه وتخصصه وأعماله وروابط تواصله
/// العامة، بلا أي بيان شخصي مخترع أو خاص.
///
/// لا تكرر هذه التفاصيل في شاشات أخرى بلا فائدة؛ من يحتاجها
/// يجدها هنا، وزر [onOpenSources] يفتح صفحة المصادر الكاملة
/// من داخل هذا القسم وحده.
class AboutCard extends StatelessWidget {
  const AboutCard({super.key, this.onOpenSources});

  /// فتح صفحة المصادر والحقوق الكاملة، يمرره هيكل الإعدادات؛
  /// بلا تمرير يبقى ملخص المصادر والحقوق ظاهراً هنا.
  final VoidCallback? onOpenSources;

  @override
  Widget build(BuildContext context) {
    final HamishPalette c = context.hamish;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        MarginFrame(
          marginLabel: 'عن التطبيق',
          child: Column(
            children: <Widget>[
              HamishIconView(
                icon: HamishIcon.mushaf,
                size: 52,
                color: c.primary,
              ),
              const SizedBox(height: 8),
              // الاسم يلتف عند خط النظام المكبر ولا يصغّر قسراً.
              Semantics(
                header: true,
                child: Padding(
                  padding: AppFonts.ruqaaNamePadding(44),
                  child: Text(
                    'هامش المصحف',
                    textAlign: TextAlign.center,
                    style: AppFonts.ruqaaNameStyle(
                      fontSize: 44,
                      color: c.heading,
                    ),
                    strutStyle: AppFonts.ruqaaNameStrut(44),
                  ),
                ),
              ),
              Text(
                'كل ما يعينك في كتاب الله في هامش واحد',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: c.goldText,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'الإصدار $kAppVersion',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: c.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'مصحف وتلاوة وتعلّم للتلاوة آية آية، وأذكار وورد '
                'ومواقيت وقبلة وتقويم هجري، كلها محفوظة على '
                'هاتفك وتعمل بهدوء في أي مكان، بواجهة عربية '
                'مريحة لكل الأعمار.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  height: 1.7,
                  color: c.ink,
                ),
              ),
              const SizedBox(height: 14),
              const _DetailRow(
                icon: HamishIcon.star,
                title: 'مجاني كلياً',
                value: 'بلا اشتراك وبلا إعلانات وبلا مزايا مدفوعة، '
                    'وكل ما فيه متاح للجميع.',
              ),
              const _DetailRow(
                icon: HamishIcon.bookmark,
                title: 'بياناتك على جهازك',
                value: 'علاماتك ووردك وموضعك وإعداداتك محفوظة '
                    'على هاتفك، والقلب الأساسي يعمل دون إنترنت.',
              ),
              const _DetailRow(
                icon: HamishIcon.lantern,
                title: 'مصادر مرخصة ومنسوبة',
                value: 'نص المصحف والتلاوات والأذكار والخطوط '
                    'من مصادرها المرخصة، ونسبتها وتراخيصها '
                    'كاملة في «المصادر والحقوق» تحت.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // تحديث التطبيق من داخل التطبيق نفسه: فحص وتنزيل
        // بتقدم وتثبيت بمثبت النظام، بلا GitHub ولا Play.
        const AppUpdateSection(),
        const SizedBox(height: 14),
        MarginFrame(
          marginLabel: 'إهداء',
          child: Column(
            children: <Widget>[
              HamishIconView(
                icon: HamishIcon.star,
                size: 34,
                color: c.goldText,
              ),
              const SizedBox(height: 10),
              Text(
                'صدقة جارية لروح شهداء الجزيرة إسلانج',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 28,
                  height: 1.8,
                  fontWeight: FontWeight.w700,
                  color: c.heading,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'تقبلهم الله في الشهداء وجعل هذا العمل نوراً لهم',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 20,
                  height: 1.8,
                  color: c.goldText,
                ),
              ),
            ],
          ),
        ),
        const SectionTitle(title: 'المصادر والحقوق'),
        _SourcesEntry(onOpenSources: onOpenSources),
        const SectionTitle(title: 'عن المطور'),
        const _DeveloperCard(),
      ],
    );
  }
}

/// سطر تفصيل في «عن التطبيق»: أيقونة وعنوان وشرح مكتوب.
class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.title,
    required this.value,
  });

  final HamishIcon icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final HamishPalette c = context.hamish;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          HamishIconView(icon: icon, size: 26, color: c.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: c.ink,
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    height: 1.65,
                    color: c.inkMuted,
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

/// مدخل المصادر والحقوق داخل «عن التطبيق»: ملخص مكتوب بما
/// فيها، وزر يفتح الصفحة الكاملة بنسب كل مصدر وترخيصه
/// وإشعارات حقوقه حرفياً.
class _SourcesEntry extends StatelessWidget {
  const _SourcesEntry({required this.onOpenSources});

  final VoidCallback? onOpenSources;

  @override
  Widget build(BuildContext context) {
    final HamishPalette c = context.hamish;
    final Widget content = Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.card,
        border: Border.all(color: c.gold),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          HamishIconView(icon: HamishIcon.mushaf, size: 30, color: c.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'المصادر والحقوق والتفاصيل',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'نص المصحف وبياناته من مشروع تنزيل بنسبته '
                  'وإشعاري حقوقه كاملين، ومصادر تلاوات القراء '
                  'وحقوق تنزيلها وصورهم المرخصة، والأذكار من '
                  'القرآن الكريم وكتب السنة بمصدر كل ذكر '
                  'ودرجته، والخطوط وتراخيصها، والمدن '
                  'والمواقيت والتقويم، وحقوق التطبيق نفسه.',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    height: 1.7,
                    color: c.ink,
                  ),
                ),
              ],
            ),
          ),
          if (onOpenSources != null)
            HamishIconView(
              icon: HamishIcon.chevron,
              size: 24,
              color: c.goldText,
            ),
        ],
      ),
    );
    if (onOpenSources == null) {
      return content;
    }
    return Semantics(
      button: true,
      label: 'افتح المصادر والحقوق والتفاصيل كاملة',
      onTap: onOpenSources,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onOpenSources,
          borderRadius: BorderRadius.circular(14),
          child: content,
        ),
      ),
    );
  }
}

/// عن المطور ببياناته المعلنة كاملة: الاسم والتخصص والبلد
/// ومجالات عمله وأعماله الأخرى وروابط تواصله المباشرة، كما
/// أعلنها هو في موقعه وحساباته، وواتسابه بصيغته الرسمية
/// الدولية كما أمر بإظهاره. كل رابط يفتح وجهته بلمسة واحدة،
/// وإن تعذر الفتح نسخ وعُلم المستخدم فلا لمسة بلا أثر.
class _DeveloperCard extends StatelessWidget {
  const _DeveloperCard();

  @override
  Widget build(BuildContext context) {
    final HamishPalette c = context.hamish;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.card,
        border: Border.all(color: c.gold),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: c.mist,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.gold, width: 1.2),
                ),
                child: Center(
                  child: HamishIconView(
                    icon: HamishIcon.star,
                    size: 30,
                    color: c.goldText,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Semantics(
                      header: true,
                      child: Text(
                        'حازم بابكر',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: c.ink,
                        ),
                      ),
                    ),
                    Text(
                      'مطور برمجيات متكامل · تطوير الويب الكامل · '
                      'مهندس برمجيات، من السودان',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 15,
                        height: 1.6,
                        fontWeight: FontWeight.w700,
                        color: c.goldText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'يصمم ويبني أنظمة وتطبيقات ويب وموبايل، وحلولاً '
            'عربية عملية للتعليم والصحة والأعمال، بواجهات عربية '
            'مريحة لكل الأعمار تخدم الناس في السودان وخارجه. '
            '«هامش المصحف» عمله صدقة جارية، مجانياً كلياً كما '
            'أراده من أول يوم.',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              height: 1.75,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 14),
          const _DetailRow(
            icon: HamishIcon.settings,
            title: 'مجالاته وتقنياته',
            value: 'تطوير الويب برياكت ونكست، والخادم '
                'وقواعد البيانات بنود وسوبابيس، وتطبيقات '
                'الهاتف بفلاتر، وأنظمة تعمل دون إنترنت '
                'وتزامن عند عودة الاتصال.',
          ),
          const _DetailRow(
            icon: HamishIcon.bookmark,
            title: 'من أعماله الأخرى',
            value: '«مدرستي» لإدارة المدارس، و«تطبيق صيدليتي» '
                'لإدارة الصيدليات، و«كير فلو» للعيادات، إلى جانب '
                '«هامش المصحف» هذا.',
          ),
          const SizedBox(height: 4),
          Text(
            'تواصل مع المطور — المس الرابط لفتحه مباشرة',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 8),
          for (final DeveloperLink link in kDeveloperLinks)
            _ContactRow(link: link),
        ],
      ),
    );
  }
}

/// سطر تواصل مباشر مع المطور: أيقونته بلون التصميم وخلفيته،
/// واسمه وقيمته مكتوبين، ولمسه يفتح وجهته فوراً. إن تعذر
/// الفتح في هذا البناء نسخ الرابط وعُلم المستخدم بذلك بصدق.
class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.link});

  final DeveloperLink link;

  Future<void> _open(BuildContext context) async {
    final bool opened = await openDeveloperLink(link);
    if (opened || !context.mounted) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: link.url));
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تعذر فتح ${link.label} هنا، فنسخ رابطه: ${link.url}'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final HamishPalette c = context.hamish;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        link: true,
        label: '${link.label}: ${link.display}، المس لفتحه مباشرة',
        onTap: () => unawaited(_open(context)),
        child: ExcludeSemantics(
          child: InkWell(
            onTap: () => unawaited(_open(context)),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: c.scaffold,
                border: Border.all(color: c.divider),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: <Widget>[
                  DeveloperLinkIconView(icon: link.icon),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          link.label,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: c.goldText,
                          ),
                        ),
                        SelectableText(
                          link.display,
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  HamishIconView(
                    icon: HamishIcon.chevron,
                    size: 22,
                    color: c.goldText,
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
