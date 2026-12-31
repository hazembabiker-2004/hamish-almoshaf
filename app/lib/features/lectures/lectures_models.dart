/// نماذج شريحة المحاضرات الدينية في «هامش المصحف».
///
/// كل محاضرة تحمل مصدرها وحقوقها صراحة: صوت مباشر يشغّل
/// بمشغل التطبيق وينزّل، أو فيديو يوتيوب مضمن بمشغل يوتيوب
/// الرسمي، أو بودكاست يجلب من رابطه الرسمي وقت الفتح فلا
/// روابط حلقات قديمة ميتة، أو صفحة مصدر تفتح عند صاحبها
/// حين لا يوجد تشغيل مباشر موثق. لا ادعاء رسمية لمصدر
/// غير رسمي أبداً.
library;

/// نوع المحاضرة وطريقة تشغيلها داخل التطبيق.
enum LectureKind {
  /// ملف صوتي مباشر: مشغلنا والتنزيل إلى الذاكرة العامة.
  audio,

  /// فيديو يوتيوب واحد مضمن بالمشغل الرسمي.
  video,

  /// قائمة تشغيل يوتيوب مضمنة بالمشغل الرسمي.
  playlist,

  /// بودكاست RSS رسمي: حلقاته تجلب حية وقت الفتح.
  podcastFeed,

  /// جديد قناة يوتيوب رسمية: أحدث فيديوهاتها تجلب حية
  /// من RSS القناة وقت الفتح، فكل فيديو جديد يظهر
  /// تلقائياً بلا تحديث للتطبيق، ويعرض بمشغل يوتيوب
  /// الرسمي ولا ينزّل أبداً.
  youtubeFeed,

  /// صفحة استماع عند المصدر، تفتح خارج التطبيق بصدق.
  sourcePage,
}

/// محاضرة واحدة موثقة المصدر والحقوق.
final class Lecture {
  const Lecture({
    required this.id,
    required this.title,
    required this.kind,
    required this.sourceLabel,
    required this.rightsNote,
    this.url,
    this.youtubeId,
    this.playlistId,
    this.surahNumber,
    this.seriesLabel,
    this.downloadAllowed = false,
    this.episodeFilter,
    this.channelId,
  });

  /// معرف ثابت فريد في الكتالوج كله.
  final String id;

  /// عنوان المحاضرة كما نشره مصدرها.
  final String title;

  final LectureKind kind;

  /// اسم المصدر كما يعرض: «قناة طيبة الفضائية» مثلاً.
  final String sourceLabel;

  /// نسبة الحقوق وحدود الاستعمال بجملة صادقة قصيرة.
  final String rightsNote;

  /// رابط الصوت المباشر أو البودكاست أو صفحة المصدر،
  /// ولـ[LectureKind.youtubeFeed] رابط القناة نفسه
  /// (مقبض `@...` أو `/channel/UC...`) الذي يحل وقت
  /// الفتح إلى RSS القناة الرسمي.
  final String? url;

  /// معرف فيديو يوتيوب عند [LectureKind.video].
  final String? youtubeId;

  /// معرف قائمة يوتيوب عند [LectureKind.playlist].
  final String? playlistId;

  /// رقم السورة إن كانت المحاضرة تفسيراً أو تدبراً لسورة،
  /// به يربط المصحف بالمحاضرة والمحاضرة بالمصحف.
  final int? surahNumber;

  /// اسم السلسلة إن وجدت، مثل «اهدنا | تدبر سورة الفاتحة».
  final String? seriesLabel;

  /// هل يجوز تنزيل صوتها إلى ذاكرة الهاتف العامة بحقوق
  /// مصدرها؟ الصوت والبودكاست المنشور للاستماع والتنزيل
  /// الشخصي وحدهما `true`؛ يوتيوب وصفحة المصدر `false`
  /// دائماً فلا تنزيل من يوتيوب ولا إعادة رفع لمحمي.
  final bool downloadAllowed;

  /// نص يصفّي حلقات بودكاست مشترك أو فيديوهات قناة
  /// عامة إلى حلقات هذا الشيخ وحده (مثل حلقاته ضيفاً
  /// في «فاهم» أو حلقاته في قناة طيبة)، بمطابقة عربية
  /// متسامحة مع الهمزات والتشكيل، و`null` لكل الحلقات
  /// كما نشرها صاحبها.
  final String? episodeFilter;

  /// معرف قناة يوتيوب `UC...` الموثق حياً من صفحتها
  /// الرسمية (og:url) عند [LectureKind.youtubeFeed]، به
  /// تجلب قائمة «كل المحمّلات» UU وقوائم تشغيل القناة
  /// مباشرة بلا حل مقبض من صفحة ضخمة كل مرة قد يلتقط
  /// معرف قناة مقترحة. `null` يحل من [url] احتياطاً.
  final String? channelId;

  /// قائمة «كل فيديوهات القناة» (المحمّلات UU) إن عرف
  /// معرف القناة: مشغلها المضمن يشغل كل فيديوهاتها
  /// تباعاً وكل جديد يدخلها تلقائياً.
  String? get uploadsPlaylistId => channelId != null &&
          channelId!.startsWith('UC') &&
          channelId!.length == 24
      ? 'UU${channelId!.substring(2)}'
      : null;

  /// رابط المشاهدة عند المصدر للفيديو والقائمة.
  String? get watchUrl {
    if (youtubeId != null) {
      return 'https://www.youtube.com/watch?v=$youtubeId';
    }
    if (playlistId != null) {
      return 'https://www.youtube.com/playlist?list=$playlistId';
    }
    return url;
  }
}

/// شيخ في دوائر المحاضرات، بمصدره الرسمي ومحاضراته الموثقة.
final class LectureSheikh {
  const LectureSheikh({
    required this.id,
    required this.name,
    required this.sudanese,
    required this.tagline,
    required this.sourceLabel,
    required this.sourceUrl,
    required this.lectures,
  });

  final String id;

  /// الاسم كما يعرض في الدائرة.
  final String name;

  /// سوداني يقدم أولاً في الدوائر بأمر حازم.
  final bool sudanese;

  /// سطر تعريفي قصير صادق.
  final String tagline;

  /// مصدره الرسمي أو أوثق مصدر متاح باسمه الصريح.
  final String sourceLabel;
  final String sourceUrl;

  final List<Lecture> lectures;
}
