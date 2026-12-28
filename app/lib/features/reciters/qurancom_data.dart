/// طبقة بيانات Quran.com (Quran Foundation) في «هامش المصحف»:
/// كتالوج قراء وتلاوات سور وتفسير آية آية، بلا واجهة وبلا مفاتيح.
///
/// المصدر والحقوق بصدق (التفصيل في `QURANCOM_SOURCES.md` و
/// `SOURCES.md`): أمر حازم بجلب قراء Quran.com بأصواتهم وقراءات
/// السور وأحدث صورهم والتفسير آية آية بإذنه. شروط Quran Foundation
/// للمطورين (آخر تحديث معلن 2026-12-28) تجيز عرض محتواهم داخل
/// تجربة التطبيق مع نسبة «Quran data provided by Quran Foundation»
/// ونسبة كل تلاوة لقارئها وكل تفسير لمصدره، لكنها تعدّ وضع محتواهم
/// أو بيانات API الخام في مستودع عام أو حزمة بيانات إعادة توزيع،
/// وتمنع تخزينه أكثر من أسبوع إلا عبر Content Sync بمزامنة كل
/// 7 أيام، وتشترط لتنزيل الصوت بطلب المستخدم بقاءه في تخزين
/// التطبيق الخاص لا التخزين العام. لذلك:
///
/// - لا مفتاح API ولا سر عميل في التطبيق أو المستودع أبداً؛ واجهة
///   المحتوى الحالية تتطلب OAuth2 من خادم فقط.
/// - مسارات التخزين العام في الكتالوج وجهة مقصودة بأمر حازم، ولا
///   تُفعَّل إلا بإذن مكتوب من Quran Foundation يستثنيها.
/// - نص التفسير لا يُجمَّع في المستودع؛ يجلب آية آية أو سورة سورة
///   عند الاتصال، ويخزن مؤقتاً أسبوعاً كحد أقصى أو عبر Content
///   Sync، وحزمة اختيارية فقط بعد اجتياز بوابة الحقوق.
/// - أساسيات التطبيق دون إنترنت (نص Tanzil والأذكار والمواقيت
///   والقبلة) لا تعتمد على هذه الطبقة أبداً؛ هي طبقة إثراء فقط.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// نسبة المصدر الواجبة حيثما ظهر محتوى Quran.com.
const String kQuranComAttribution = 'Quran data provided by Quran Foundation';

/// النسبة بالعربية لصفحة المصادر داخل التطبيق.
const String kQuranComAttributionAr =
    'بيانات القرآن مقدمة من Quran Foundation عبر Quran.com، '
    'وكل تلاوة منسوبة لقارئها وكل تفسير لمصدره ومؤلفه';

/// رابط شروط المطورين الرسمية.
const String kQuranComDeveloperTermsUrl =
    'https://api-docs.quran.com/legal/developer-terms/';

/// التفسير الأساسي آية آية: التفسير الميسر، مورد Quran.com رقم 16.
const int kQuranComPrimaryTafsirId = 16;

/// رابط تفسير آية واحدة من مورد تفسير في Quran.com، مثل `2:255`.
String quranComTafsirAyahUrl(int tafsirId, String verseKey) =>
    'https://api.quran.com/api/v4/tafsirs/$tafsirId/by_ayah/$verseKey';

/// رابط تفسير سورة كاملة آية آية من مورد تفسير في Quran.com.
String quranComTafsirChapterUrl(int tafsirId, int surah) =>
    'https://api.quran.com/api/v4/tafsirs/$tafsirId/by_chapter/$surah';

/// سورة واحدة بصوت تلاوة سور من Quran.com.
class QuranComSurahAudio {
  const QuranComSurahAudio({
    required this.surah,
    required this.streamUrl,
    required this.downloadUrl,
    required this.fileSizeBytes,
    required this.format,
    required this.publicStoragePath,
  });

  factory QuranComSurahAudio.fromJson(Map<String, dynamic> json) {
    return QuranComSurahAudio(
      surah: json['surah'] as int,
      streamUrl: json['streamUrl'] as String,
      downloadUrl: json['downloadUrl'] as String,
      fileSizeBytes: json['fileSizeBytes'] as int?,
      format: json['format'] as String? ?? 'mp3',
      publicStoragePath: json['publicStoragePath'] as String,
    );
  }

  /// رقم السورة 1..114.
  final int surah;

  /// رابط البث المباشر من مضيف صوت Quran Foundation.
  final String streamUrl;

  /// رابط التنزيل المباشر نفسه؛ وجهته المقصودة [publicStoragePath]
  /// بأمر حازم، ولا يفعَّل التنزيل إلى التخزين العام إلا بإذن
  /// مكتوب من Quran Foundation لأن شروطهم تشترط تخزين التطبيق
  /// الخاص (انظر ترويسة الملف).
  final String downloadUrl;

  /// حجم الملف كما أعلنه API، أو `null` إن لم يعلنه بثقة.
  final int? fileSizeBytes;

  final String format;

  /// المسار المقصود في ذاكرة الهاتف العامة عند التنزيل، مثل
  /// `Music/HamishAlMushaf/QuranCom/<slug>-murattal/001.mp3`.
  final String publicStoragePath;
}

/// تلاوة سور كاملة لقارئ في Quran.com (مرتل/مجود/معلم/تكرار أطفال).
class QuranComChapterRecitation {
  const QuranComChapterRecitation({
    required this.chapterRecitationId,
    required this.styleEn,
    required this.styleAr,
    required this.qirat,
    required this.beta,
    required this.pageUrl,
    required this.audioStatus,
    required this.surahs,
  });

  factory QuranComChapterRecitation.fromJson(Map<String, dynamic> json) {
    return QuranComChapterRecitation(
      chapterRecitationId: json['chapterRecitationId'] as int,
      styleEn: json['styleEn'] as String,
      styleAr: json['styleAr'] as String,
      qirat: json['qirat'] as String,
      beta: json['beta'] as bool? ?? false,
      pageUrl: json['pageUrl'] as String,
      audioStatus: json['audioStatus'] as String,
      surahs: (json['surahs'] as List<dynamic>? ?? const <dynamic>[])
          .map(
            (dynamic e) =>
                QuranComSurahAudio.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  /// معرّف تلاوة السور في Quran.com.
  final int chapterRecitationId;
  final String styleEn;
  final String styleAr;
  final String qirat;

  /// وسم beta كما يعرضه Quran.com نفسه لهذه التلاوة.
  final bool beta;

  /// صفحة التلاوة في Quran.com لنسبة المصدر.
  final String pageUrl;

  /// حالة روابط الصوت: موثقة حية، أو مدرجة في الموقع بلا روابط
  /// في API القديم فلا رابط مخمّن لها.
  final String audioStatus;

  /// سور التلاوة المتاحة فعلاً بروابط موثقة، وغالباً 114 كلها.
  final List<QuranComSurahAudio> surahs;

  bool get hasVerifiedSurahUrls => surahs.isNotEmpty;

  QuranComSurahAudio? surahAudio(int surah) {
    for (final QuranComSurahAudio entry in surahs) {
      if (entry.surah == surah) {
        return entry;
      }
    }
    return null;
  }
}

/// قارئ في Quran.com بصورته الأحدث وتلاواته.
class QuranComReciter {
  const QuranComReciter({
    required this.reciterId,
    required this.slug,
    required this.nameEn,
    required this.nameAr,
    required this.photoAsset,
    required this.photoSourceUrl,
    required this.recitations,
  });

  factory QuranComReciter.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> photo = json['photo'] as Map<String, dynamic>;
    return QuranComReciter(
      reciterId: json['reciterId'] as int,
      slug: json['slug'] as String,
      nameEn: json['nameEn'] as String,
      nameAr: json['nameAr'] as String,
      photoAsset: photo['asset'] as String,
      photoSourceUrl: photo['sourceUrl'] as String,
      recitations: (json['recitations'] as List<dynamic>)
          .map(
            (dynamic e) =>
                QuranComChapterRecitation.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  final int reciterId;
  final String slug;
  final String nameEn;
  final String nameAr;

  /// أحدث صورة للقارئ في Quran.com، WebP مربعة 400×400 محلية.
  /// بلا ترخيص علني للصورة؛ بوابة إذن مكتوب قبل النشر، وتحذف
  /// فوراً عند طلب صاحب الحق (انظر ترويسة الملف).
  final String photoAsset;

  /// رابط مصدر الصورة الأصلي في Quran.com CDN لنسبة المصدر.
  final String photoSourceUrl;

  final List<QuranComChapterRecitation> recitations;
}

/// مورد تفسير آية آية في Quran.com بطبقته ومصدره.
class QuranComTafsirResource {
  const QuranComTafsirResource({
    required this.tafsirId,
    required this.name,
    required this.authorName,
    required this.slug,
    required this.language,
    required this.layer,
  });

  factory QuranComTafsirResource.fromJson(Map<String, dynamic> json) {
    return QuranComTafsirResource(
      tafsirId: json['tafsirId'] as int,
      name: json['name'] as String,
      authorName: json['authorName'] as String,
      slug: json['slug'] as String,
      language: json['language'] as String,
      layer: json['layer'] as String,
    );
  }

  final int tafsirId;
  final String name;
  final String authorName;
  final String slug;
  final String language;

  /// طبقة التفسير: مختصر أساسي، أو شامل عربي، أو لغة أخرى.
  final String layer;

  String ayahUrl(String verseKey) => quranComTafsirAyahUrl(tafsirId, verseKey);

  String chapterUrl(int surah) => quranComTafsirChapterUrl(tafsirId, surah);
}

/// كتالوج Quran.com المحلي كاملاً كما في الأصل المجمّع.
class QuranComCatalog {
  const QuranComCatalog({
    required this.reciters,
    required this.tafsirResources,
    required this.downloadToPublicStorageAllowedByTerms,
  });

  /// مسار أصل الكتالوج داخل مجلد `assets/data/` المعلن في pubspec.
  static const String assetPath = 'assets/data/qurancom_catalog.json';

  final List<QuranComReciter> reciters;
  final List<QuranComTafsirResource> tafsirResources;

  /// دائماً `false` حتى يصل إذن مكتوب من Quran Foundation
  /// يستثني التخزين العام؛ شروطهم تشترط تخزين التطبيق الخاص.
  final bool downloadToPublicStorageAllowedByTerms;

  int get chapterRecitationCount => reciters.fold<int>(
        0,
        (int sum, QuranComReciter r) => sum + r.recitations.length,
      );

  int get surahAudioEntryCount => reciters.fold<int>(
        0,
        (int sum, QuranComReciter r) =>
            sum +
            r.recitations.fold<int>(
              0,
              (int inner, QuranComChapterRecitation recitation) =>
                  inner + recitation.surahs.length,
            ),
      );

  QuranComChapterRecitation? chapterRecitationById(int id) {
    for (final QuranComReciter reciter in reciters) {
      for (final QuranComChapterRecitation recitation in reciter.recitations) {
        if (recitation.chapterRecitationId == id) {
          return recitation;
        }
      }
    }
    return null;
  }

  /// يحمّل الكتالوج من الأصل المحلي مرة واحدة؛ لا شبكة ولا مفتاح.
  static Future<QuranComCatalog> load() async {
    final String raw = await rootBundle.loadString(assetPath);
    final Map<String, dynamic> json = jsonDecode(raw) as Map<String, dynamic>;
    final Map<String, dynamic> source = json['source'] as Map<String, dynamic>;
    final Map<String, dynamic> rights =
        source['rights'] as Map<String, dynamic>;
    final Map<String, dynamic> tafsirs =
        json['tafsirs'] as Map<String, dynamic>;
    return QuranComCatalog(
      reciters: (json['reciters'] as List<dynamic>)
          .map(
            (dynamic e) => QuranComReciter.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      tafsirResources: (tafsirs['resources'] as List<dynamic>)
          .map(
            (dynamic e) =>
                QuranComTafsirResource.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      downloadToPublicStorageAllowedByTerms:
          rights['downloadToPublicStorageAllowedByTerms'] as bool? ?? false,
    );
  }
}
