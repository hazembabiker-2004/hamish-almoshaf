/// متابعة التلاوة الحية كلمة وآية بسلاسة، بلا ادعاء توقيتات
/// لا توجد.
///
/// التوقيتات الموثقة المتاحة هي توقيتات آية بآية للمشايخ
/// الثلاثة وحدهم (انظر ayah_mirror.dart): بداية كل آية
/// ونهايتها داخل ملف سورتها. داخل الآية لا توقيت كلمة
/// موثق، فتوزع مدة الآية على كلماتها بوزن حروف كل كلمة
/// توزيعاً متناسباً يتحرك مع موضع الصوت الفعلي، فلا يسبق
/// التظليل الصوت ولا يتأخر عنه إلا بمقدار تفاوت نطق
/// الكلمات، ويقف عند آخر كلمة حتى تكتمل الآية فعلاً.
/// لمن لا توقيتات له لا متابعة مدّعاة: تعرض السورة وحدها.
library;

/// كلمات آية للعرض والمتابعة: تقسيم على المسافات وحده،
/// فلا يمس النص العثماني حرفاً، وإعادة وصلها بمسافة واحدة
/// هي النص نفسه كما في بذرة المصحف.
List<String> ayahWords(String text) =>
    text.split(' ').where((String word) => word.isNotEmpty).toList();

/// وزن كلمة في توزيع مدة الآية: حروفها بلا علامات ضبط
/// ولا رموز وقف، وحد أدنى حرفان فلا تختفي كلمة قصيرة من
/// المتابعة ولا تقفز قفزة.
int wordWeight(String word) {
  int letters = 0;
  for (final int rune in word.runes) {
    // الحروف العربية الأساسية والألفات الممدودة، دون
    // التشكيل وعلامات الوقف والتطويل.
    if ((rune >= 0x0621 && rune <= 0x064A) ||
        (rune >= 0x066E && rune <= 0x06D3)) {
      letters++;
    }
  }
  return letters < 2 ? 2 : letters;
}

/// حدود كل كلمة ككسر 0..1 من مدة الآية، بترتيب الكلمات:
/// بداية الكلمة الأولى صفر ونهاية الأخيرة واحد دائماً،
/// والحدود متزايدة لا ترجع للخلف.
List<(double, double)> wordSpans(List<String> words) {
  if (words.isEmpty) {
    return const <(double, double)>[];
  }
  final List<int> weights = <int>[for (final String w in words) wordWeight(w)];
  final int total = weights.fold<int>(0, (int sum, int w) => sum + w);
  final List<(double, double)> spans = <(double, double)>[];
  int done = 0;
  for (final int weight in weights) {
    final double start = done / total;
    done += weight;
    spans.add((start, done / total));
  }
  return spans;
}

/// رقم الكلمة الجارية عند كسر [fraction] من مدة الآية:
/// قبل البداية الأولى، وبعد النهاية الأخيرة، فلا يخرج
/// التظليل عن الآية ولا يقفز فوق كلمة.
int wordIndexAt(List<String> words, double fraction) {
  if (words.isEmpty) {
    return -1;
  }
  if (fraction <= 0) {
    return 0;
  }
  if (fraction >= 1) {
    return words.length - 1;
  }
  final List<(double, double)> spans = wordSpans(words);
  for (int i = 0; i < spans.length; i++) {
    if (fraction < spans[i].$2) {
      return i;
    }
  }
  return words.length - 1;
}

/// كسر تقدم موضع داخل مدة، مقيداً 0..1، وصفر إن لم تعرف
/// المدة بعد فلا تقدم مدّعى.
double progressFraction(Duration position, Duration duration) {
  if (duration <= Duration.zero) {
    return 0;
  }
  final double value = position.inMilliseconds / duration.inMilliseconds;
  return value.clamp(0, 1).toDouble();
}

/// استكمال موضع الصوت بين تحديثات المشغل (كل 250ms من
/// الأصلي) حتى تتحرك الكلمة وشريط التقدم بسلاسة لا
/// قفزاً: آخر موضع مبلغ وسرعته ووقت وصوله، والتقدير
/// لا يتجاوز نهاية المقطع أبداً ولا يرجع للخلف، ولا
/// يستكمل أكثر من ثانية واحدة بعد آخر موضع مبلغ؛ إن
/// توقفت تحديثات المشغل أو بياناته وقف التظليل قريباً
/// من آخر موضع حقيقي بدل أن يجري لنهاية الآية وحده.
class SmoothPosition {
  Duration _reported = Duration.zero;
  Duration _duration = Duration.zero;
  double _speed = 1;
  bool _playing = false;
  DateTime _reportedAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// موضع جديد مبلغ من المشغل الفعلي.
  void report({
    required Duration position,
    required Duration duration,
    required double speed,
    required bool playing,
    DateTime? at,
  }) {
    _reported = position;
    _duration = duration;
    _speed = speed <= 0 ? 1 : speed;
    _playing = playing;
    _reportedAt = at ?? DateTime.now();
  }

  /// الموضع المقدر الآن: المبلغ مضافاً إليه ما مضى بسرعة
  /// التشغيل إن كان الصوت يعمل، مقيداً بحدود المقطع.
  Duration estimate({DateTime? at}) {
    if (!_playing) {
      return _clamped(_reported);
    }
    final Duration elapsed = (at ?? DateTime.now()).difference(_reportedAt);
    if (elapsed <= Duration.zero) {
      return _clamped(_reported);
    }
    final int cappedMs =
        elapsed.inMilliseconds > 1000 ? 1000 : elapsed.inMilliseconds;
    final int advancedMs = (cappedMs * _speed).round();
    return _clamped(_reported + Duration(milliseconds: advancedMs));
  }

  Duration _clamped(Duration value) {
    if (value < Duration.zero) {
      return Duration.zero;
    }
    if (_duration > Duration.zero && value > _duration) {
      return _duration;
    }
    return value;
  }

  /// كسر التقدم المقدر الآن 0..1.
  double fraction({DateTime? at}) =>
      progressFraction(estimate(at: at), _duration);
}
