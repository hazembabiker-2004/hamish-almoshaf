/// قسم فتح التطبيق من نقر ودجت الشاشة الرئيسية: قيمة extra
/// باسم hamish_section في Intent، يقرؤها MainActivity ويمررها
/// عبر قناة الودجتات، فيوجهها الهيكل إلى بابها. القيم حرفياً
/// كما في مقدمي الودجتات السبعة في Kotlin.
library;

import 'package:flutter/services.dart';

/// أبواب الفتح من الودجتات السبعة.
enum AppSection {
  prayer('prayer'),
  mushaf('mushaf'),
  adhkar('adhkar'),
  reciters('reciters'),
  ayah('ayah'),
  qibla('qibla'),
  ramadan('ramadan'),
  lectures('lectures'),

  /// قسم تحديث التطبيق من إشعار إصدار أحدث: يفتح لوح
  /// التحديث داخل التطبيق مباشرة للتنزيل والتثبيت.
  update('update');

  const AppSection(this.id);

  /// القيمة حرفياً في extra ‏hamish_section.
  final String id;

  /// القسم من قيمته، وفارغ إن لم تعرف فلا توجيه خاطئ.
  static AppSection? fromId(Object? id) {
    for (final AppSection section in values) {
      if (section.id == id) {
        return section;
      }
    }
    return null;
  }

  /// باب الهيكل السفلي الذي يفتحه القسم: اليوم 0، المصحف 1،
  /// القراء 2، الأذكار 3، المواقيت والقبلة 4. آية اليوم تفتح
  /// باب المصحف عند موضعها، والورد يفتح المصحف عند آخر موضع،
  /// ورمضان يفتح باب اليوم حيث بطاقة وضع رمضان وشاشته.
  int get doorIndex => switch (this) {
        AppSection.ramadan => 0,
        AppSection.mushaf || AppSection.ayah => 1,
        AppSection.reciters => 2,
        AppSection.adhkar => 3,
        AppSection.prayer || AppSection.qibla => 4,
        // المحاضرات تفتح فوق باب اليوم من الهيكل نفسه.
        AppSection.lectures => 0,
        // التحديث لوح فوق باب اليوم من الهيكل نفسه.
        AppSection.update => 0,
      };
}

/// هدف إشعار محاضرة جديدة بعينها: يفتح داخل التطبيق
/// مباشرة مكان المحاضرة نفسها، لا قسم المحاضرات وحده.
///
/// يبنيه فحص المحاضرات الخلفي الأصلي عند إشعار جديد
/// فعلي (LectureFeedSync) ويمرره MainActivity هنا:
/// مصدر المحاضرة في الكتالوج وشيخها ونوعها، ومعرف
/// الحلقة أو الفيديو الجديد وعنوانه، ورابط صوت حلقة
/// البودكاست أو معرف فيديو يوتيوب لفتحه بمشغله داخل
/// التطبيق فوراً. أي نقص يرجع بالفتح إلى لوح المصدر
/// أو قسم المحاضرات، بلا فتح خارجي أبداً.
final class LectureNotificationTarget {
  const LectureNotificationTarget({
    required this.sourceId,
    this.sheikhId = '',
    this.kind = '',
    this.episodeId = '',
    this.episodeTitle = '',
    this.audioUrl = '',
    this.videoId = '',
  });

  /// من خريطة القناة الأصلية؛ `null` بلا مصدر معروف.
  static LectureNotificationTarget? fromMap(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    String value(String key) =>
        raw[key] is String ? (raw[key] as String).trim() : '';
    final String sourceId = value('sourceId');
    if (sourceId.isEmpty) {
      return null;
    }
    return LectureNotificationTarget(
      sourceId: sourceId,
      sheikhId: value('sheikhId'),
      kind: value('kind'),
      episodeId: value('episodeId'),
      episodeTitle: value('episodeTitle'),
      audioUrl: value('audioUrl'),
      videoId: value('videoId'),
    );
  }

  /// معرف المحاضرة/المصدر في كتالوج المحاضرات.
  final String sourceId;

  /// معرف الشيخ صاحب المصدر إن عرف.
  final String sheikhId;

  /// podcast أو youtube أو playlist كما في الفحص الخلفي.
  final String kind;

  /// معرف الحلقة أو الفيديو الجديد نفسه.
  final String episodeId;

  /// عنوان الحلقة أو الفيديو الجديد كما نشره مصدره.
  final String episodeTitle;

  /// رابط صوت حلقة البودكاست المباشر لتشغيلها داخلاً.
  final String audioUrl;

  /// معرف فيديو يوتيوب الجديد لعرضه مضمناً داخلاً.
  final String videoId;

  bool get isPodcastEpisode => kind == 'podcast' && audioUrl.isNotEmpty;
  bool get isYoutubeEpisode => videoId.isNotEmpty;
}

/// قناة الودجتات الأصلية في MainActivity: كتابة بيانات الودجتات
/// وبث تحديثها، وقسم الفتح الابتدائي ومن نقر لاحق والتطبيق حي.
abstract final class HomeWidgetsChannel {
  static const String name = 'app.hamishalmushaf.quran/widgets';
}

/// مستقبل قسم الفتح في Dart: يقرأ القسم الابتدائي مرة، ويستمع
/// لنقر ودجت لاحق والتطبيق حي عبر onSection فيعيد true عند
/// استلامه فيمسحه الأصلي من عنده.
final class AppSectionReceiver {
  AppSectionReceiver({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(HomeWidgetsChannel.name);

  final MethodChannel _channel;

  /// القسم الذي فتح به التطبيق من ودجت، وفارغ عند الفتح العادي
  /// أو غياب القناة في هذا البناء؛ يستهلك مرة واحدة في الأصلي.
  Future<AppSection?> initialSection() async {
    try {
      final String? id =
          await _channel.invokeMethod<String>('getInitialSection');
      return AppSection.fromId(id);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// هدف إشعار المحاضرة الذي فتح به التطبيق وهو مغلق،
  /// وفارغ عند الفتح العادي؛ يستهلك مرة واحدة في الأصلي.
  Future<LectureNotificationTarget?> initialLectureTarget() async {
    try {
      final Object? raw =
          await _channel.invokeMethod<Object?>('getInitialLectureTarget');
      return LectureNotificationTarget.fromMap(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// الاستماع لنقر ودجت أو إشعار والتطبيق حي؛ [onSection]
  /// يعيد هل عولج القسم فعلاً، و[onLectureTarget] إن مرر
  /// يستلم هدف محاضرة بعينها فيفتح مكانها مباشرة ويعيد
  /// هل عولج. إلغاء الاستماع بـ[stopListening].
  void listen(
    bool Function(AppSection section) onSection, {
    bool Function(LectureNotificationTarget target)? onLectureTarget,
  }) {
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onLectureTarget') {
        final LectureNotificationTarget? target =
            LectureNotificationTarget.fromMap(call.arguments);
        if (target == null || onLectureTarget == null) {
          return false;
        }
        return onLectureTarget(target);
      }
      if (call.method != 'onSection') {
        return null;
      }
      final AppSection? section = AppSection.fromId(call.arguments);
      if (section == null) {
        return false;
      }
      return onSection(section);
    });
  }

  void stopListening() {
    _channel.setMethodCallHandler(null);
  }
}
