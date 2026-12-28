/// محرك الصوت والتنزيل في «هامش المصحف» — نقطة الاستيراد الواحدة.
///
/// استعمال الشاشات:
/// - التشغيل: `AudioPlayerService.instance.playTrack(track,
///   nextTrackProvider: ...)` ومراقبة `stateStream` و`positionStream`.
/// - التنزيل: `DownloadService.instance.download(url: ..., fileName:
///   ...)` ومراقبة بث التقدم، و`findDownloaded` و`deleteDownloaded`
///   لملفات Music/هامش المصحف الباقية بعد حذف التطبيق.
///
/// التنفيذ أصلي بالكامل (MediaPlayer وMediaStore عبر قنوات) بلا
/// أي تبعية خارجية، حماية لسقف 25MB وبناء APK اليدوي.
library;

export 'package:hamish_almushaf/core/audio/audio_models.dart';
export 'package:hamish_almushaf/core/audio/audio_platform.dart';
export 'package:hamish_almushaf/core/audio/audio_player_service.dart';
export 'package:hamish_almushaf/core/audio/download_service.dart';
export 'package:hamish_almushaf/core/audio/method_channel_audio_platform.dart';
