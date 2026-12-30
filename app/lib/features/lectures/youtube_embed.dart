/// فيديو يوتيوب مضمن داخل التطبيق بمشغل يوتيوب الرسمي.
///
/// على أندرويد يعرض WebView أصلي صغير صفحة تضمين
/// youtube-nocookie الرسمية وحدها، بلا تبعية خارجية
/// ثقيلة وبلا استخراج روابط بث. خارج أندرويد، وفي
/// الاختبارات، بطاقة صادقة تفتح الحلقة عند مصدرها
/// بلمسة واحدة عبر قناة الروابط الأصلية نفسها.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';

/// نوع العرض الأصلي المسجل في MainActivity.
const String youtubeEmbedViewType = 'app.hamishalmushaf.quran/youtube_embed';

/// قناة فتح الروابط الأصلية القائمة في التطبيق.
const MethodChannel _linksChannel =
    MethodChannel('app.hamishalmushaf.quran/links');

/// يفتح رابطاً عند مصدره، ويعيد هل فتح فعلاً.
Future<bool> openLectureSource(String url) async {
  try {
    final bool? opened = await _linksChannel.invokeMethod<bool>('openUrl',
        <String, Object?>{'url': url}).timeout(const Duration(seconds: 3));
    return opened ?? false;
  } on Object {
    return false;
  }
}

/// مشغل فيديو أو قائمة يوتيوب مضمن بنسبة 16:9.
class YoutubeEmbed extends StatelessWidget {
  const YoutubeEmbed({
    super.key,
    required this.title,
    this.youtubeId,
    this.playlistId,
  }) : assert(youtubeId != null || playlistId != null);

  final String title;
  final String? youtubeId;
  final String? playlistId;

  String get _watchUrl => youtubeId != null
      ? 'https://www.youtube.com/watch?v=$youtubeId'
      : 'https://www.youtube.com/playlist?list=$playlistId';

  @override
  Widget build(BuildContext context) {
    final bool android =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: android
            ? AndroidView(
                viewType: youtubeEmbedViewType,
                creationParams: <String, Object?>{
                  'youtubeId': youtubeId,
                  'playlistId': playlistId,
                },
                creationParamsCodec: const StandardMessageCodec(),
              )
            : _SourceFallback(title: title, watchUrl: _watchUrl),
      ),
    );
  }
}

/// بديل صادق حيث لا عرض أصلي: الحلقة تفتح عند مصدرها.
class _SourceFallback extends StatelessWidget {
  const _SourceFallback({required this.title, required this.watchUrl});

  final String title;
  final String watchUrl;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.mist,
      child: InkWell(
        onTap: () => unawaited(openLectureSource(watchUrl)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              HamishIconView(
                icon: HamishIcon.play,
                size: 44,
                color: AppColors.mosque,
              ),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  height: 1.6,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'اضغط للمشاهدة بمشغل يوتيوب عند مصدرها',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.6,
                  color: AppColors.ink.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
