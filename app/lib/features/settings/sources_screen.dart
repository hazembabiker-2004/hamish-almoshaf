import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';

/// صفحة «المصادر والحقوق والتفاصيل»، تفتح من قسم «عن
/// التطبيق» في الإعدادات وحده: نسبة نص المصحف وبيانات بنيته
/// إلى مشروع Tanzil وإشعارا حقوقه كاملين كما يشترط ترخيصه
/// (TANZIL_SLICE.md §2)، ومصادر تلاوات القراء وحقوق تنزيلها
/// ونسبة صورهم المرخصة السبع كما وثّقت في RECITERS_CATALOG.md،
/// والأذكار والأسماء والأدعية، والخطوط وتراخيصها، والمدن
/// والمواقيت والتقويم، وحقوق التطبيق وبيانات المستخدم. نصوص
/// Tanzil تأتي من meta داخل قاعدة المصحف نفسها؛ وإن لم تمرر
/// المستودع بعد تعرض النسبة الجاهزة الموثقة في §2 حرفياً.
class SourcesScreen extends StatefulWidget {
  const SourcesScreen({super.key, required this.onBack, this.repository});

  final VoidCallback onBack;
  final QuranRepository? repository;

  @override
  State<SourcesScreen> createState() => _SourcesScreenState();
}

/// النسبة الجاهزة من TANZIL_SLICE.md §2، تعرض حتى تصل meta.
const String kTanzilAttributionFallback =
    'نص القرآن الكريم: مشروع Tanzil — النص العثماني، الإصدار 1.1، '
    'منسوخ حرفياً دون أي تغيير. المصدر: https://tanzil.net — '
    'الترخيص: Creative Commons Attribution 3.0. '
    'بيانات بنية المصحف (السور والأجزاء والصفحات والسجدات): '
    'Tanzil، الإصدار 1.0، CC BY.';

class _SourcesScreenState extends State<SourcesScreen> {
  Map<String, String>? _meta;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadMeta());
  }

  Future<void> _loadMeta() async {
    final repository = widget.repository;
    if (repository == null) return;
    try {
      final meta = await repository.meta();
      if (!mounted) return;
      setState(() => _meta = meta);
    } on Object {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  String _value(String key, String fallback) {
    final value = _meta?[key];
    return (value == null || value.isEmpty) ? fallback : value;
  }

  @override
  Widget build(BuildContext context) {
    final attribution = _value('attribution_ar', kTanzilAttributionFallback);
    final uthmaniNotice = _meta?['copyright_notice_uthmani'];
    final simpleNotice = _meta?['copyright_notice_simple_clean'];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'رجوع',
                    onTap: widget.onBack,
                    child: ExcludeSemantics(
                      child: InkWell(
                        onTap: widget.onBack,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: 56,
                            minWidth: 116,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.paperWarm,
                            border: Border.all(color: AppColors.goldDark),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              HamishIconView(
                                icon: HamishIcon.chevron,
                                flipHorizontal: true,
                                size: 24,
                                color: AppColors.mosque,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'رجوع',
                                style: TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        'المصادر والحقوق',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              MarginFrame(
                marginLabel: 'المصادر والحقوق',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        HamishIconView(
                          icon: HamishIcon.mushaf,
                          size: 30,
                          color: AppColors.mosque,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'نص المصحف وبياناته',
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      attribution,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        height: 1.8,
                        color: AppColors.ink,
                      ),
                    ),
                    if (_failed) ...[
                      const SizedBox(height: 10),
                      Text(
                        'تعذر قراءة بيانات المصدر من المصحف، '
                        'والنسبة المعروضة هي الموثقة للمصدر نفسه.',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.clay,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SectionTitle(title: 'تلاوات القراء وحقوقها'),
              const _SourceRow(
                label: 'mp3quran',
                value: 'مصدر مصاحف نورين والزين والفاتح ومحمد عبد '
                    'الكريم والأساسيين الثمانية. سياسته المنشورة: '
                    '«جميع الحقوق متاحة للجميع ويحق لأي زائر أو '
                    'مطور استخدام أي مادة أو رابط من الموقع»، '
                    'فالتنزيل مسموح مع نسبة التلاوة لقارئها.',
              ),
              const _SourceRow(
                label: 'Islamic Network',
                value: 'تلاواته مرخصة له من القراء أو ورثتهم '
                    'لإعادة التوزيع المجاني غير التجاري، والحق '
                    'يبقى للقارئ ويحذف التسجيل عند طلبه. هذا '
                    'التطبيق مجاني بالكامل فيدخل في الشرط.',
              ),
              const _SourceRow(
                label: 'archive.org وAssabile وIslamWeb',
                value: 'مصدر مصاحف صالح وطاهر وحاج علي وعبد '
                    'الحليم ومختارات حمدون وهمام وحسام وعفيف '
                    'ووضاح. عناصرها بلا ترخيص منشور، فهي بث فقط '
                    'الآن وزر تنزيلها معطّل حتى إذن القارئ أو '
                    'ورثته أو الجهة المنتجة.',
              ),
              const _SourceRow(
                label: 'Way2Quran',
                value: 'مصدر مختارات محمد نور الإسلام وكامل '
                    'البيلي وأحمد نور الإسلام بسورها العاملة '
                    'المفحوصة. منصة مجانية غير ربحية بلا ترخيص '
                    'إعادة استعمال منشور، فهي بث فقط الآن وزر '
                    'تنزيلها معطّل حتى إذن القارئ أو ورثته أو '
                    'الجهة المنتجة.',
              ),
              const _SourceRow(
                label: 'مشروع تلاوات سودانية آية بآية',
                value: 'مصدر مشايخ تعلّم التلاوة الثلاثة، مرخص '
                    'CC BY-NC-ND 4.0 وقفاً: نشر واستعمال في أي '
                    'تطبيق مجاني مع ذكر القارئ والمصدر، بلا بيع '
                    'وبلا تغيير في التلاوة.',
              ),
              const SectionTitle(title: 'التفسير'),
              const _SourceRow(
                label: 'التفسير',
                value: 'يجهز عبر خادم التطبيق الخاص من مصدره '
                    'المرخص وبنسبته الصحيحة، ولا تفسير مضمن '
                    'في التطبيق الآن.',
              ),
              const SectionTitle(title: 'الأذكار والأسماء والأدعية'),
              const _SourceRow(
                label: 'الأذكار من القرآن والسنة',
                value: 'أذكار الصباح والمساء وبعد الصلاة والنوم '
                    'والاستغفار والرقية الشرعية: نصوصها من '
                    'القرآن الكريم وكتب السنة، وكل ذكر منسوب '
                    'عنده إلى مصدره ودرجته وتكراره، والدرجة '
                    'تذكر حيث ثبتت بيقين وإلا اكتفي بنسبة النص '
                    'إلى مصدره. اختيار المجموعة وتصنيفها '
                    'وترتيبها من عمل التطبيق وحده، وليست نسخاً '
                    'لكتاب «حصن المسلم من أذكار الكتاب والسنة» '
                    'للشيخ سعيد بن علي بن وهف القحطاني رحمه '
                    'الله بترتيبه ولا باختياره؛ فالكتاب مرجع '
                    'مقارنة محترم وحقوق جمعه وترتيبه لمؤلفه '
                    'وورثته، ولا يدعي التطبيق إذناً بنسخه.',
              ),
              const _SourceRow(
                label: 'أسماء الله الحسنى والأدعية والرقية',
                value: 'الأسماء التسعة والتسعون بشرحها والأدعية '
                    'المأثورة والرقية الشرعية من مصادرها '
                    'الموثقة، وكل نص منسوب إلى مصدره داخل '
                    'التطبيق، ولا نص بلا مصدر.',
              ),
              const SectionTitle(title: 'الخطوط'),
              const _SourceRow(
                label: 'أميري وIBM Plex Sans Arabic وعارف رقعة',
                value: 'خط المصحف والعناوين أميري، وخط الواجهة '
                    'IBM Plex Sans Arabic، واسم التطبيق بخط '
                    'عارف رقعة، وكلها بترخيص SIL Open Font '
                    'License 1.1، ونصوص تراخيصها محفوظة داخل '
                    'التطبيق مع الخطوط.',
              ),
              const SectionTitle(title: 'المدن والمواقيت والتقويم'),
              const _SourceRow(
                label: 'المدن والإحداثيات',
                value: 'إحداثيات المدن من قاعدة GeoNames '
                    'المفتوحة بترخيص CC BY 4.0 مع ذكر المصدر، '
                    'وفارق التوقيت عن UTC هو القياسي دون '
                    'توقيت صيفي.',
              ),
              const _SourceRow(
                label: 'مواقيت الصلاة والقبلة',
                value: 'حساب فلكي محلي داخل جهازك بخوارزميات '
                    'معروفة وطرق حساب تختارها، واتجاه القبلة '
                    'يحسب من إحداثيات مدينتك، فلا تؤخذ '
                    'المواقيت من موقع ولا ترسل مدينتك لأحد.',
              ),
              const _SourceRow(
                label: 'التقويم الهجري والمناسبات',
                value: 'تاريخ هجري حسابي يحسب محلياً داخل '
                    'جهازك، مع إمكان تعديل يوم واحد لاختلاف '
                    'الرؤية، وقائمة مناسبات ثابتة معروفة.',
              ),
              const SectionTitle(title: 'حقوق التطبيق وبياناتك'),
              const _SourceRow(
                label: 'التطبيق نفسه',
                value: '«هامش المصحف» مجاني كلياً: بلا اشتراك '
                    'وبلا إعلانات وبلا مزايا مدفوعة. حقوق كل '
                    'محتوى فيه لأصحابه كما في هذه الصفحة، '
                    'وأي طلب حذف من صاحب حق ينفذ ويسجل.',
              ),
              const _SourceRow(
                label: 'بياناتك',
                value: 'علاماتك ووردك وموضعك وإعداداتك محفوظة '
                    'على جهازك، والتلاوات التي تنزلها تحفظ في '
                    'تخزين هاتفك العام بمجلد باسم التطبيق '
                    'وتبقى بعد حذفه إن شئت.',
              ),
              const SectionTitle(title: 'صور القراء المرخصة'),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'صور مرخصة من Wikimedia Commons بتراخيصها '
                  'تحت. من عداهم حرف أو بورتريه مرسوم حتى إذن '
                  'مكتوب، ولا صورة مولدة تقدم كحقيقية.',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    height: 1.7,
                    color: AppColors.ink,
                  ),
                ),
              ),
              for (final credit in kReciterPhotoCredits)
                _SourceRow(
                  label: credit.reciterName,
                  value: '${credit.commonsFile} · '
                      'الترخيص: ${credit.license} · '
                      'المصور: ${credit.photographer}',
                ),
              const SectionTitle(title: 'بيانات المصدر'),
              _SourceRow(
                label: 'المصدر',
                value: _value('source', 'Tanzil Project'),
              ),
              _SourceRow(
                label: 'رابط المصدر',
                value: _value('source_url', 'https://tanzil.net'),
                selectable: true,
              ),
              _SourceRow(
                label: 'إصدار النص',
                value: _value(
                  'text_version',
                  'Uthmani 1.1; Simple Clean 1.1 (search only)',
                ),
              ),
              _SourceRow(
                label: 'إصدار بيانات البنية',
                value: _value('metadata_version', '1.0'),
              ),
              _SourceRow(
                label: 'الترخيص',
                value: _value(
                  'license',
                  'Creative Commons Attribution 3.0',
                ),
              ),
              _SourceRow(
                label: 'ترخيص بيانات البنية',
                value: _value(
                  'metadata_license',
                  'cc-by (version not stated in quran-data.xml 1.0)',
                ),
              ),
              _SourceRow(
                label: 'متابعة تحديثات المصدر',
                value: _value('updates_url', 'http://tanzil.net/updates/'),
                selectable: true,
              ),
              if (uthmaniNotice != null && uthmaniNotice.isNotEmpty)
                _NoticeCard(
                  title: 'إشعار حقوق النص العثماني كاملاً',
                  notice: uthmaniNotice,
                ),
              if (simpleNotice != null && simpleNotice.isNotEmpty)
                _NoticeCard(
                  title: 'إشعار حقوق نص البحث كاملاً',
                  notice: simpleNotice,
                ),
              const SizedBox(height: 22),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: FilledButton(
                  onPressed: widget.onBack,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.mosque,
                    foregroundColor: AppColors.paper,
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('رجوع إلى الإعدادات'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({
    required this.label,
    required this.value,
    this.selectable = false,
  });

  final String label;
  final String value;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final valueStyle = TextStyle(
      fontFamily: 'IBMPlexSansArabic',
      fontSize: 15,
      height: 1.6,
      color: AppColors.ink,
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.goldDark,
            ),
          ),
          const SizedBox(height: 4),
          if (selectable)
            SelectableText(
              value,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              style: valueStyle,
            )
          else
            Text(value, style: valueStyle),
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.title, required this.notice});

  final String title;
  final String notice;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: ExpansionTile(
          title: Text(
            title,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            SelectableText(
              notice,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              style: TextStyle(
                fontSize: 14,
                height: 1.6,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
