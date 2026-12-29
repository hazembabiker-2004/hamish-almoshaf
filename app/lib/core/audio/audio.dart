/// محرك الصوت والتنزيل في «هامش المصحف» — نقطة الاستيراد الواحدة.
///
/// استعمال الشاشات:
/// - التشغيل: `AudioPlayerService.instance.playTrack(track,
///   nextTrackProvider: ..., previousTrackProvider: ...)` أو
///   بقائمة كاملة `queue: [...]`، ومراقبة `stateStream`
///   و`positionStream`. المشغل واحد في خدمة أمامية بإشعار
///   تحكم: يعمل داخل التطبيق وفي الخلفية وبعد الخروج منه،
///   والتالي والسابق من الإشعار يتبنيان في الحالة نفسها،
///   و`next()` و`previous()` و`hasNext` و`hasPrevious` في
///   اللقطة لأزرار الواجهة.
/// - التنزيل: `DownloadService.instance.download(url: ..., fileName:
///   ...)` ومراقبة بث التقدم، و`findDownloaded` و`deleteDownloaded`
///   لملفات Music/هامش المصحف الباقية بعد حذف التطبيق.
///
/// التنفيذ أصلي بالكامل (MediaPlayer وMediaStore عبر قنوات) بلا
/// أي تبعية خارجية، حماية لسقف 25MB وبناء APK اليدوي.
library;

export 'package:hamish_almushaf/core/audio/archive_fallback.dart';
export 'package:hamish_almushaf/core/audio/audio_models.dart';
export 'package:hamish_almushaf/core/audio/audio_platform.dart';
export 'package:hamish_almushaf/core/audio/audio_player_service.dart';
export 'package:hamish_almushaf/core/audio/download_service.dart';
export 'package:hamish_almushaf/core/audio/method_channel_audio_platform.dart';
