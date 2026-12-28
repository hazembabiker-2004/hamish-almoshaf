/// تفسير آية آية من Quran.com عند طلب المستخدم فقط: بلا
/// مفاتيح، وبلا اعتماد لأساسيات المصحف دون إنترنت عليه.
///
/// يجلب نص مورد التفسير المختار للآية وحدها من واجهة
/// Quran.com العامة، ويحفظه على الهاتف أسبوعاً واحداً كحد
/// أقصى التزاماً بشروط Quran Foundation، ثم يجدد عند
/// الاتصال. تعذر الجلب بلا إنترنت رسالة بسيطة وزر إعادة،
/// ولا نص نموذج يدّعى أنه تفسير.
library;

import 'dart:convert';
import 'dart:io';

import 'package:hamish_almushaf/features/reciters/qurancom_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مورد تفسير عربي يعرض في لوح التفسير باسمه البسيط.
class TafsirChoice {
  const TafsirChoice(this.id, this.nameAr, this.authorAr);

  final int id;
  final String nameAr;
  final String authorAr;
}

/// التفاسير العربية السبعة في كتالوج Quran.com، الميسر أولاً.
const List<TafsirChoice> kArabicTafsirs = <TafsirChoice>[
  TafsirChoice(kQuranComPrimaryTafsirId, 'التفسير الميسر', 'نخبة من العلماء'),
  TafsirChoice(91, 'تفسير السعدي', 'عبد الرحمن السعدي'),
  TafsirChoice(14, 'تفسير ابن كثير', 'ابن كثير'),
  TafsirChoice(15, 'تفسير الطبري', 'ابن جرير الطبري'),
  TafsirChoice(90, 'تفسير القرطبي', 'القرطبي'),
  TafsirChoice(94, 'تفسير البغوي', 'البغوي'),
  TafsirChoice(93, 'التفسير الوسيط', 'محمد سيد طنطاوي'),
];

/// يجلب نص رابط؛ يمرر وهمياً في الاختبارات.
typedef TafsirFetcher = Future<String> Function(Uri url);

Future<String> _fetchText(Uri url) async {
  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 12);
  try {
    final HttpClientRequest request = await client.getUrl(url);
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final HttpClientResponse response = await request.close();
    if (response.statusCode != 200) {
      throw const HttpException('tafsir fetch failed');
    }
    return await response.transform(utf8.decoder).join();
  } finally {
    client.close(force: true);
  }
}

/// خدمة تفسير آية واحدة بمورد مختار، بذاكرة أسبوع على الهاتف.
class TafsirService {
  TafsirService({TafsirFetcher? fetcher}) : _fetcher = fetcher ?? _fetchText;

  final TafsirFetcher _fetcher;

  static const Duration _maxCacheAge = Duration(days: 7);

  String _key(int tafsirId, String verseKey) =>
      'hamish_tafsir_${tafsirId}_$verseKey';

  /// نص تفسير الآية؛ من ذاكرة الأسبوع إن وجد، وإلا من
  /// Quran.com الآن. يرمي عند تعذر الجلب لتعرض الواجهة
  /// رسالة بسيطة وزر إعادة.
  Future<String> ayahTafsir(int tafsirId, int surah, int ayah) async {
    final String verseKey = '$surah:$ayah';
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? cached = prefs.getString(_key(tafsirId, verseKey));
    final int? cachedAt = prefs.getInt('${_key(tafsirId, verseKey)}_at');
    if (cached != null &&
        cachedAt != null &&
        DateTime.now().millisecondsSinceEpoch - cachedAt <
            _maxCacheAge.inMilliseconds) {
      return cached;
    }
    final String raw = await _fetcher(
      Uri.parse(quranComTafsirAyahUrl(tafsirId, verseKey)),
    );
    final Map<String, dynamic> json = jsonDecode(raw) as Map<String, dynamic>;
    final Map<String, dynamic>? tafsir =
        json['tafsir'] as Map<String, dynamic>?;
    final String text = stripTafsirHtml(tafsir?['text'] as String? ?? '');
    if (text.isEmpty) {
      throw const FormatException('empty tafsir');
    }
    await prefs.setString(_key(tafsirId, verseKey), text);
    await prefs.setInt(
      '${_key(tafsirId, verseKey)}_at',
      DateTime.now().millisecondsSinceEpoch,
    );
    return text;
  }
}

/// ينقي نص التفسير من وسوم HTML إلى نص عربي مقروء بفقراته.
String stripTafsirHtml(String html) {
  String text = html
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp('</p>', caseSensitive: false), '\n\n')
      .replaceAll(RegExp('<[^>]+>'), '');
  text = text
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'");
  return text.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}
