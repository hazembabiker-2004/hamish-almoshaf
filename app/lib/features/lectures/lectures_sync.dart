/// تسجيل مصادر المحاضرات للفحص الخلفي الدوري الأصلي.
///
/// عند فتح التطبيق (بعد استقرار «اليوم») ترسل قائمة
/// المصادر الحية كلها — بودكاست كل شيخ وقنواته وقوائم
/// تشغيله — إلى الأصلي فيحفظها ويجدول فحصاً دورياً
/// بشبكة متاحة، فيصل إشعار محلي غني عند حلقة أو فيديو
/// جديد فعلياً ولو كان التطبيق مغلقاً، بلا تكرار وبلا
/// إشعار عن قديم عند أول فحص. تعذر التسجيل صامت تماماً
/// فلا يعطل إقلاعاً ولا يظهر للمستخدم.
library;

import 'package:flutter/services.dart';
import 'package:hamish_almushaf/features/lectures/lectures_data.dart';
import 'package:hamish_almushaf/features/lectures/lectures_models.dart';

/// قناة مزامنة المحاضرات الأصلية، حرفياً كما في Kotlin.
const MethodChannel lecturesSyncChannel =
    MethodChannel('app.hamishalmushaf.quran/lectures_sync');

/// مصدر حي واحد يفحص في الخلفية.
final class LectureSyncSource {
  const LectureSyncSource({
    required this.id,
    required this.kind,
    required this.sheikhId,
    required this.sheikhName,
    required this.title,
    this.url,
    this.channelId,
    this.playlistId,
    this.episodeFilter,
  });

  /// معرف المحاضرة في الكتالوج، مفتاح المشاهد والإشعار.
  final String id;

  /// podcast أو youtube أو playlist.
  final String kind;

  /// معرف الشيخ في الكتالوج، لفتح إشعار الجديد عند
  /// شيخه ومحاضرته بعينهما داخل التطبيق.
  final String sheikhId;
  final String sheikhName;
  final String title;
  final String? url;
  final String? channelId;
  final String? playlistId;
  final String? episodeFilter;

  Map<String, Object?> toChannelMap() => <String, Object?>{
        'id': id,
        'kind': kind,
        'sheikhId': sheikhId,
        'sheikhName': sheikhName,
        'title': title,
        'url': url,
        'channelId': channelId,
        'playlistId': playlistId,
        'episodeFilter': episodeFilter,
      };
}

/// كل المصادر الحية في الكتالوج: بودكاست وقنوات
/// وقوائم، بلا تكرار قائمة واحدة عند أكثر من شيخ
/// (إيه المشكلة؟) فيفحص مرة وينسب لأولهم.
List<LectureSyncSource> lectureSyncSources() {
  final List<LectureSyncSource> sources = <LectureSyncSource>[];
  final Set<String> seenPlaylists = <String>{};
  for (final LectureSheikh sheikh in lectureSheikhs) {
    for (final Lecture lecture in orderedLecturesForSheikh(sheikh)) {
      switch (lecture.kind) {
        case LectureKind.podcastFeed:
          sources.add(
            LectureSyncSource(
              id: lecture.id,
              kind: 'podcast',
              sheikhId: sheikh.id,
              sheikhName: sheikh.name,
              title: lecture.title,
              url: lecture.url,
              episodeFilter: lecture.episodeFilter,
            ),
          );
        case LectureKind.youtubeFeed:
          sources.add(
            LectureSyncSource(
              id: lecture.id,
              kind: 'youtube',
              sheikhId: sheikh.id,
              sheikhName: sheikh.name,
              title: lecture.title,
              url: lecture.url,
              channelId: lecture.channelId,
              episodeFilter: lecture.episodeFilter,
            ),
          );
        case LectureKind.playlist:
          if (lecture.playlistId != null &&
              seenPlaylists.add(lecture.playlistId!)) {
            sources.add(
              LectureSyncSource(
                id: lecture.id,
                kind: 'playlist',
                sheikhId: sheikh.id,
                sheikhName: sheikh.name,
                title: lecture.title,
                playlistId: lecture.playlistId,
              ),
            );
          }
        case LectureKind.audio:
        case LectureKind.video:
        case LectureKind.sourcePage:
          break;
      }
    }
  }
  return sources;
}

/// يسجل المصادر ويجدول الفحص الدوري في الأصلي.
/// يعيد هل سجل فعلاً؛ الفشل صامت عند المستدعي.
Future<bool> registerLectureSync() async {
  try {
    final bool? ok = await lecturesSyncChannel.invokeMethod<bool>(
      'registerSources',
      <String, Object?>{
        'sources': <Map<String, Object?>>[
          for (final LectureSyncSource source in lectureSyncSources())
            source.toChannelMap(),
        ],
      },
    ).timeout(const Duration(seconds: 5));
    return ok ?? false;
  } on Object {
    return false;
  }
}
