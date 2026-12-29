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

/// مسح التظليل داخل الآية عند كسر [fraction] من مدتها:
/// الكلمة الجارية وكسر تقدمها هي وحدها 0..1، فيمسح
/// التظليل الكلمة من أول حرفها إلى آخره بلا قفز كلمة
/// كاملة دفعة واحدة، ويقف عند نهاية آخر كلمة تماماً مع
/// نهاية الآية فلا يتجاوزها ولا يتأخر عنها.
({int wordIndex, double wordFraction}) wordSweepAt(
  List<String> words,
  double fraction,
) {
  if (words.isEmpty) {
    return (wordIndex: -1, wordFraction: 0);
  }
  final double clamped = fraction.clamp(0, 1).toDouble();
  final List<(double, double)> spans = wordSpans(words);
  for (int i = 0; i < spans.length; i++) {
    final (double start, double end) = spans[i];
    if (clamped < end || i == spans.length - 1) {
      final double within =
          end <= start ? 1 : ((clamped - start) / (end - start));
      return (
        wordIndex: i,
        wordFraction: within.clamp(0, 1).toDouble(),
      );
    }
  }
  return (wordIndex: words.length - 1, wordFraction: 1);
}

/// حروف كلمة عناقيد: كل حرف أساسي بعلامات ضبطه ووقفه
/// معه، فلا تنفصل علامة عن حرفها. به يعرف مسح التظليل
/// حدود كل حرف داخل الكلمة فيبدأ من بداية الحرف وينتهي
/// عند نهايته، والنص نفسه لا يمس ولا يعاد تشكيله.
List<String> letterClusters(String word) {
  final List<String> clusters = <String>[];
  for (final int rune in word.runes) {
    final bool mark = (rune >= 0x064B && rune <= 0x065F) ||
        rune == 0x0670 ||
        (rune >= 0x06D6 && rune <= 0x06ED) ||
        rune == 0x0640;
    if (mark && clusters.isNotEmpty) {
      clusters[clusters.length - 1] += String.fromCharCode(rune);
    } else {
      clusters.add(String.fromCharCode(rune));
    }
  }
  return clusters;
}

/// تقدم كل حرف في كلمة عند كسر [wordFraction] من مدتها:
/// حروف اكتمل مسحها 1، وحرف جارٍ كسره بين صفر وواحد
/// بمقدار ما نطق منه، وحروف لم تبلغ صفر. أوزان الحروف
/// متساوية داخل الكلمة لأن توقيت الحرف لا يوجد موثقاً،
/// فالمسح تقدير متناسب صادق داخل كلمة موقوتة الآية.
List<double> letterSweep(String word, double wordFraction) {
  final List<String> clusters = letterClusters(word);
  if (clusters.isEmpty) {
    return const <double>[];
  }
  final double clamped = wordFraction.clamp(0, 1).toDouble();
  final double swept = clamped * clusters.length;
  return <double>[
    for (int i = 0; i < clusters.length; i++)
      (swept - i).clamp(0, 1).toDouble(),
  ];
}

/// تقدير الآية الجارية داخل سورة كاملة لمن لا توقيتات
/// موثقة له: توزع مدة السورة على آياتها بوزن حروف كل
/// آية [ayahWeights] توزيعاً متناسباً، فيعاد رقم الآية
/// (فهرسها) وكسر تقدمها. تقدير صادق لا توقيت مصدر،
/// يعرض على أنه تقريبي حيث يظهر رقماً للمستخدم.
({int index, double ayahFraction}) estimateAyahAt(
  List<int> ayahWeights,
  double fraction,
) {
  if (ayahWeights.isEmpty) {
    return (index: -1, ayahFraction: 0);
  }
  final int total = ayahWeights.fold<int>(0, (int sum, int w) => sum + w);
  if (total <= 0) {
    return (index: 0, ayahFraction: 0);
  }
  final double clamped = fraction.clamp(0, 1).toDouble();
  int done = 0;
  for (int i = 0; i < ayahWeights.length; i++) {
    final double start = done / total;
    done += ayahWeights[i];
    final double end = done / total;
    if (clamped < end || i == ayahWeights.length - 1) {
      final double within =
          end <= start ? 1 : ((clamped - start) / (end - start));
      return (index: i, ayahFraction: within.clamp(0, 1).toDouble());
    }
  }
  return (index: ayahWeights.length - 1, ayahFraction: 1);
}

/// وزن آية كاملة لتقدير موضعها داخل سورتها: مجموع أوزان
/// كلماتها بوزن الحروف نفسه المستعمل داخل الآية.
int ayahWeight(String text) {
  int total = 0;
  for (final String word in ayahWords(text)) {
    total += wordWeight(word);
  }
  return total < 2 ? 2 : total;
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
/// يستكمل أكثر من ٣٠٠ms بعد آخر موضع مبلغ (نبض الأصلي
/// ١٠٠ms والاستطلاع الاحتياطي ٢٥٠ms، فهذا يكفي سلاسة
/// الإطار ولا يسبق الصوت المبلغ إلا بهذا الحد وحده)؛ إن
/// توقفت تحديثات المشغل أو بياناته وقف التظليل عند آخر
/// موضع حقيقي تقريباً بدل أن يجري لنهاية الآية وحده.
class SmoothPosition {
  Duration _reported = Duration.zero;
  Duration _duration = Duration.zero;
  double _speed = 1;
  bool _playing = false;
  DateTime _reportedAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// أعلى موضع عرض فعلاً في هذا المقطع: التقدير لا يرجع
  /// للخلف أبداً أثناء التشغيل، فلا يرتد التظليل حرفاً
  /// كلما وصل موضع مبلغ متأخر قليلاً عن المستكمل. نقل
  /// صريح أو مقطع جديد (قفزة كبيرة) يعيد ضبطه وحده.
  Duration _floor = Duration.zero;

  /// موضع جديد مبلغ من المشغل الفعلي.
  void report({
    required Duration position,
    required Duration duration,
    required double speed,
    required bool playing,
    DateTime? at,
  }) {
    final bool jumped =
        (position - _floor).abs() > const Duration(milliseconds: 1500) ||
            duration != _duration ||
            // رجوع الموضع المبلغ نفسه للخلف لا يحدث في نبض
            // تشغيل طبيعي؛ هو نقل للخلف أو مقطع جديد بدأ من
            // أوله (آية قصيرة بعد آية)، فيبدأ التظليل معه.
            position < _reported - const Duration(milliseconds: 250);
    _reported = position;
    _duration = duration;
    _speed = speed <= 0 ? 1 : speed;
    _playing = playing;
    _reportedAt = at ?? DateTime.now();
    if (!playing || jumped) {
      // توقف القارئ يقف التظليل عند موضعه بالضبط، وقفزة
      // النقل أو المقطع الجديد تبدأ من موضعها لا من قبله.
      _floor = position;
    }
  }

  /// الموضع المقدر الآن: المبلغ مضافاً إليه ما مضى بسرعة
  /// التشغيل إن كان الصوت يعمل، مقيداً بحدود المقطع،
  /// ولا يرجع للخلف عن آخر موضع عرض في المقطع نفسه.
  Duration estimate({DateTime? at}) {
    if (!_playing) {
      return _clamped(_reported);
    }
    final Duration elapsed = (at ?? DateTime.now()).difference(_reportedAt);
    Duration value = _reported;
    if (elapsed > Duration.zero) {
      final int cappedMs =
          elapsed.inMilliseconds > 300 ? 300 : elapsed.inMilliseconds;
      final int advancedMs = (cappedMs * _speed).round();
      value = _reported + Duration(milliseconds: advancedMs);
    }
    value = _clamped(value);
    if (value < _floor) {
      return _clamped(_floor);
    }
    _floor = value;
    return value;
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
