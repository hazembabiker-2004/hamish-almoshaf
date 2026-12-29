import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';

/// روابط المطور المباشرة في «عن المطور»: كل رابط يفتح وجهته
/// فعلاً بلمسة واحدة عبر قناة أصلية صغيرة، وإن تعذر الفتح في
/// بناء ما نسخ الرابط وعُلم المستخدم فلا لمسة بلا أثر أبداً.
///
/// عقد القناة الأصلية (يسجّلها الجانب الأصلي في MainActivity):
/// قناة `app.hamishalmushaf.quran/links`، طريقة `openUrl`
/// بوسيط `{url: String}` تفتح `Intent.ACTION_VIEW` على الرابط
/// وتعيد هل فتح. لا يقبل الأصلي إلا روابط https وmailto
/// المعلنة هنا، فلا تتحول القناة إلى فاتح روابط عام.
abstract final class DeveloperLinksChannel {
  static const String name = 'app.hamishalmushaf.quran/links';
}

/// رابط تواصل واحد مع المطور: اسمه وقيمته كما تعرض مكتوبة،
/// ووجهته المباشرة التي تفتح عند اللمس.
final class DeveloperLink {
  const DeveloperLink({
    required this.id,
    required this.label,
    required this.display,
    required this.url,
    required this.icon,
  });

  /// معرف ثابت للاختبارات والدلالات.
  final String id;

  /// اسم الرابط كما يعرض: «فيسبوك» و«واتساب» وهكذا.
  final String label;

  /// القيمة مكتوبة كما تقرأ: اسم الحساب أو الرقم بصيغته
  /// الرسمية الدولية.
  final String display;

  /// الوجهة المباشرة التي تفتح عند اللمس.
  final String url;

  /// أيقونة الرابط المرسومة بلون التصميم وخلفيته.
  final DeveloperLinkIcon icon;
}

/// أيقونات روابط المطور، ترسم كلها بخط واحد هادئ بلون
/// التطبيق على خلفيته، لا بألوان العلامات الصارخة، فتنسجم
/// مع تصميم «الهامش» وخلفيته في الفاتح والليلي وكل لون مختار.
enum DeveloperLinkIcon {
  facebook,
  instagram,
  whatsapp,
  github,
  website,
  linkedin,
  email,
}

/// روابط حازم بابكر المعلنة، بترتيب عرضها في «عن المطور».
/// واتساب بصيغته الرسمية الدولية مكتوباً، ووجهته wa.me
/// المباشرة؛ وفيسبوك باسمه المعلن ووجهته ملفه نفسه.
const List<DeveloperLink> kDeveloperLinks = <DeveloperLink>[
  DeveloperLink(
    id: 'facebook',
    label: 'فيسبوك',
    display: 'Hazem Babiker Algiely',
    url: 'https://www.facebook.com/profile.php?id=100079613217318',
    icon: DeveloperLinkIcon.facebook,
  ),
  DeveloperLink(
    id: 'instagram',
    label: 'إنستغرام',
    display: '@hazem_babiker_algiely',
    url: 'https://www.instagram.com/hazem_babiker_algiely/',
    icon: DeveloperLinkIcon.instagram,
  ),
  DeveloperLink(
    id: 'whatsapp',
    label: 'واتساب',
    display:
        '+249 925 385 818', // secret_scan:allow رقم واتساب عام بأمر حازم في عن المطور
    url:
        'https://wa.me/249925385818', // secret_scan:allow رقم واتساب عام بأمر حازم في عن المطور
    icon: DeveloperLinkIcon.whatsapp,
  ),
  DeveloperLink(
    id: 'website',
    label: 'الموقع',
    display: 'hazem-babiker.vercel.app',
    url: 'https://hazem-babiker.vercel.app',
    icon: DeveloperLinkIcon.website,
  ),
  DeveloperLink(
    id: 'github',
    label: 'GitHub',
    display: '@hazembabiker-2004',
    url: 'https://github.com/hazembabiker-2004',
    icon: DeveloperLinkIcon.github,
  ),
  DeveloperLink(
    id: 'linkedin',
    label: 'LinkedIn',
    display: 'hazem-babiker',
    url: 'https://www.linkedin.com/in/hazem-babiker/',
    icon: DeveloperLinkIcon.linkedin,
  ),
  DeveloperLink(
    id: 'email',
    label: 'البريد',
    display: 'hazembabiker2004@gmail.com',
    url: 'mailto:hazembabiker2004@gmail.com',
    icon: DeveloperLinkIcon.email,
  ),
];

/// فتح رابط مطور مباشرة، محروساً بمهلة قصيرة حتى لا تعلق
/// اللمسة أبداً. يعيد هل فتحت الوجهة فعلاً؛ عند false ينسخ
/// الرابط ويعلم المستخدم في الواجهة.
Future<bool> openDeveloperLink(
  DeveloperLink link, {
  MethodChannel channel = const MethodChannel(DeveloperLinksChannel.name),
}) async {
  try {
    final bool? opened = await channel.invokeMethod<bool>('openUrl',
        <String, Object?>{'url': link.url}).timeout(const Duration(seconds: 3));
    return opened ?? false;
  } on Object {
    return false;
  }
}

/// أيقونة رابط مطور داخل قرص من خلفية التطبيق نفسها: ضباب
/// اللوحة الحالية قرصاً، وحبرها الرئيسي خطاً، وذهبها الهادئ
/// إطاراً رقيقاً، فتتبدل مع الثيم ولون التطبيق لحظة تبدلهما.
class DeveloperLinkIconView extends StatelessWidget {
  const DeveloperLinkIconView({
    super.key,
    required this.icon,
    this.size = 48,
  });

  final DeveloperLinkIcon icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final HamishPalette c = context.hamish;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.mist,
        shape: BoxShape.circle,
        border: Border.all(color: c.gold, width: 1.1),
      ),
      child: CustomPaint(
        painter: _DeveloperLinkIconPainter(
          icon: icon,
          ink: c.primary,
          accent: c.goldText,
          paper: c.mist,
        ),
      ),
    );
  }
}

/// رسم الأيقونات خطوطاً بسيطة مقروءة في حجم صغير: حرف فيسبوك،
/// وعدسة إنستغرام داخل مربعها المستدير، وفقاعة واتساب وسماعتها،
/// وقطة GitHub بملامحها، وكرة الموقع، وحرفا LinkedIn، وظرف البريد.
class _DeveloperLinkIconPainter extends CustomPainter {
  const _DeveloperLinkIconPainter({
    required this.icon,
    required this.ink,
    required this.accent,
    required this.paper,
  });

  final DeveloperLinkIcon icon;
  final Color ink;
  final Color accent;
  final Color paper;

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;
    final Offset center = Offset(size.width / 2, size.height / 2);
    final Paint stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.055
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Paint fill = Paint()..color = ink;
    final Paint accentFill = Paint()..color = accent;

    switch (icon) {
      case DeveloperLinkIcon.facebook:
        // حرف f: ساق عمودية وقوس علوي وخط عرضي.
        final Path f = Path()
          ..moveTo(center.dx + s * 0.10, center.dy - s * 0.24)
          ..quadraticBezierTo(
            center.dx - s * 0.10,
            center.dy - s * 0.26,
            center.dx - s * 0.10,
            center.dy - s * 0.08,
          )
          ..lineTo(center.dx - s * 0.10, center.dy + s * 0.26);
        canvas.drawPath(f, stroke);
        canvas.drawLine(
          Offset(center.dx - s * 0.20, center.dy - s * 0.02),
          Offset(center.dx + s * 0.08, center.dy - s * 0.02),
          stroke,
        );
      case DeveloperLinkIcon.instagram:
        // مربع مستدير وعدسة ونقطة ومضة.
        final Rect box = Rect.fromCenter(
          center: center,
          width: s * 0.52,
          height: s * 0.52,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(box, Radius.circular(s * 0.16)),
          stroke,
        );
        canvas.drawCircle(center, s * 0.135, stroke);
        canvas.drawCircle(
          Offset(center.dx + s * 0.17, center.dy - s * 0.17),
          s * 0.035,
          accentFill,
        );
      case DeveloperLinkIcon.whatsapp:
        // فقاعة كلام بذيلها وسماعة داخلها.
        canvas.drawCircle(center, s * 0.25, stroke);
        final Path tail = Path()
          ..moveTo(center.dx - s * 0.16, center.dy + s * 0.18)
          ..lineTo(center.dx - s * 0.27, center.dy + s * 0.30)
          ..lineTo(center.dx - s * 0.05, center.dy + s * 0.24);
        canvas.drawPath(tail, stroke);
        final Path handset = Path()
          ..moveTo(center.dx - s * 0.11, center.dy - s * 0.12)
          ..quadraticBezierTo(
            center.dx - s * 0.13,
            center.dy + s * 0.06,
            center.dx + s * 0.05,
            center.dy + s * 0.13,
          )
          ..lineTo(center.dx + s * 0.12, center.dy + s * 0.06)
          ..lineTo(center.dx + s * 0.04, center.dy - s * 0.01)
          ..quadraticBezierTo(
            center.dx - s * 0.03,
            center.dy - s * 0.05,
            center.dx - s * 0.05,
            center.dy - s * 0.12,
          )
          ..close();
        canvas.drawPath(handset, fill);
      case DeveloperLinkIcon.github:
        // رأس القطة: دائرة وأذنان ونقطتا عينين من ورق الخلفية.
        canvas.drawCircle(center, s * 0.24, fill);
        for (final double side in <double>[-1, 1]) {
          final Path ear = Path()
            ..moveTo(center.dx + side * s * 0.20, center.dy - s * 0.12)
            ..lineTo(center.dx + side * s * 0.24, center.dy - s * 0.30)
            ..lineTo(center.dx + side * s * 0.05, center.dy - s * 0.22)
            ..close();
          canvas.drawPath(ear, fill);
          canvas.drawCircle(
            Offset(center.dx + side * s * 0.09, center.dy - s * 0.02),
            s * 0.032,
            Paint()..color = paper,
          );
        }
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(center.dx, center.dy + s * 0.05),
            width: s * 0.20,
            height: s * 0.16,
          ),
          0.25 * math.pi,
          0.5 * math.pi,
          false,
          Paint()
            ..color = paper
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.04
            ..strokeCap = StrokeCap.round,
        );
      case DeveloperLinkIcon.website:
        canvas.drawCircle(center, s * 0.26, stroke);
        canvas.drawOval(
          Rect.fromCenter(
            center: center,
            width: s * 0.26,
            height: s * 0.52,
          ),
          stroke,
        );
        canvas.drawLine(
          Offset(center.dx - s * 0.26, center.dy),
          Offset(center.dx + s * 0.26, center.dy),
          stroke,
        );
      case DeveloperLinkIcon.linkedin:
        canvas.drawCircle(
          Offset(center.dx - s * 0.16, center.dy - s * 0.18),
          s * 0.055,
          accentFill,
        );
        canvas.drawLine(
          Offset(center.dx - s * 0.16, center.dy - s * 0.05),
          Offset(center.dx - s * 0.16, center.dy + s * 0.24),
          stroke,
        );
        final Path n = Path()
          ..moveTo(center.dx - s * 0.02, center.dy + s * 0.24)
          ..lineTo(center.dx - s * 0.02, center.dy - s * 0.05)
          ..quadraticBezierTo(
            center.dx + s * 0.20,
            center.dy - s * 0.10,
            center.dx + s * 0.20,
            center.dy + s * 0.10,
          )
          ..lineTo(center.dx + s * 0.20, center.dy + s * 0.24);
        canvas.drawPath(n, stroke);
      case DeveloperLinkIcon.email:
        final Rect box = Rect.fromCenter(
          center: center,
          width: s * 0.54,
          height: s * 0.40,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(box, Radius.circular(s * 0.06)),
          stroke,
        );
        final Path flap = Path()
          ..moveTo(box.left, box.top + s * 0.04)
          ..lineTo(center.dx, center.dy + s * 0.06)
          ..lineTo(box.right, box.top + s * 0.04);
        canvas.drawPath(flap, stroke);
    }
  }

  @override
  bool shouldRepaint(_DeveloperLinkIconPainter oldDelegate) =>
      oldDelegate.icon != icon ||
      oldDelegate.ink != ink ||
      oldDelegate.accent != accent ||
      oldDelegate.paper != paper;
}
