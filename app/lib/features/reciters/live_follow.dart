/// متابعة التلاوة الحية كلمة وآية بسلاسة، بلا ادعاء توقيتات
/// لا توجد.
///
/// التوقيتات الموثقة المتاحة هي توقيتات آية بآية للمشايخ
/// الثلاثة وحدهم (انظر ayah_mirror.dart): بداية كل آية
/// ونهايتها داخل ملف سورتها، ومقاطعها متصلة بلا فجوات
/// (فحص 2026-12-29 على توقيتات الثلاثة: فجوة صفر بين كل
/// آيتين، ووسيط مدة الآية 11.4–13.7 ثانية) فوقف ما بين
/// الآيتين داخل مدة الآية نفسها لا خارجها. داخل الآية لا
/// توقيت كلمة موثق، فتوزع مدتها على وقف قبل أول كلمة
/// وكلماتها بوزن حروفها ومدودها وشداتها ووقف بعد آخر
/// كلمة توزيعاً متناسباً يتحرك مع موضع الصوت الفعلي
/// متأخراً عنه بهامش معاير ([SmoothPosition.lagMs]) فلا
/// يسبق التظليل الصوت أبداً، ويقف بوقوفه ويستأنف معه،
/// ويقف عند آخر كلمة حتى تكتمل الآية فعلاً. لمن لا
/// توقيتات له تقدير متناسب بوزن الآيات يعرض تقريبياً.
library;

/// كلمات آية للعرض والمتابعة: تقسيم على المسافات وحده،
/// فلا يمس النص العثماني حرفاً، وإعادة وصلها بمسافة واحدة
/// هي النص نفسه كما في بذرة المصحف.
List<String> ayahWords(String text) =>
    text.split(' ').where((String word) => word.isNotEmpty).toList();

/// وزن كلمة في توزيع مدة الآية، بوحدة نصف حرف: الحرف
/// الأساسي 2، وحرف المد الصريح (ا آ ى والألف الخنجرية)
/// +2 لأنه ينطق ضعف الحرف تقريباً، والواو والياء +1
/// لأنهما مدّان غالباً، والشدة +2 لأن الحرف المشدد
/// حرفان، والتنوين +1 لغنة الوقف والوصل، وعلامات
/// الضبط والوقف وحدها صفر. حد أدنى 4 فلا تختفي كلمة
/// قصيرة من المتابعة ولا تقفز قفزة. بلا وزن المد والشدة
/// كانت الكلمات الممدودة تنتهي في التظليل قبل نطقها
/// فيسبق التتبع القارئ، وهو شكوى حازم 2026-12-29.
int wordWeight(String word) {
  int weight = 0;
  for (final int rune in word.runes) {
    if (rune == 0x0651) {
      weight += 2; // الشدة: الحرف حرفان.
    } else if (rune >= 0x064B && rune <= 0x064D) {
      weight += 1; // التنوين.
    } else if (rune == 0x0670) {
      weight += 2; // الألف الخنجرية مدّ صريح.
    } else if ((rune >= 0x0621 && rune <= 0x064A) ||
        (rune >= 0x066E && rune <= 0x06D3)) {
      weight += 2;
      if (rune == 0x0627 || rune == 0x0622 || rune == 0x0649) {
        weight += 2; // ا آ ى: مدّ لا يقل عن حرفين.
      } else if (rune == 0x0648 || rune == 0x064A) {
        weight += 1; // و ي: مدّ غالباً.
      }
    }
  }
  return weight < 4 ? 4 : weight;
}

/// وزن وقف ما قبل أول كلمة في الآية ووقف ما بعد آخرها،
/// بوحدة [wordWeight] نفسها: مقاطع التوقيتات الموثقة
/// متصلة بلا فجوة، فتنفس القارئ ووقفه بين الآيتين داخل
/// مدة الآية، وبلا هذين الوزنين يبدأ التظليل وينتهي قبل
/// النطق الفعلي. الوقف الأخير أطول من الأول، وآخر كلمة
/// تطال عند الوقف عليها فتضرب في مرة ونصف.
const int leadPauseWeight = 8;
const int tailPauseWeight = 12;

/// حدود كل كلمة ككسر 0..1 من مدة الآية، بترتيب الكلمات:
/// قبل الكلمة الأولى وقف [leadPauseWeight] وبعد الأخيرة
/// وقف [tailPauseWeight] وآخر كلمة مطالة مرة ونصفاً
/// للوقف عليها، فبداية الأولى بعد الصفر ونهاية الأخيرة
/// قبل الواحد، والحدود متزايدة لا ترجع للخلف، فيتحرك
/// التظليل أبطأ من توزيع الحروف وحده ولا يبلغ آخر كلمة
/// قبل نطقها.
List<(double, double)> wordSpans(List<String> words) {
  if (words.isEmpty) {
    return const <(double, double)>[];
  }
  final List<int> weights = <int>[
    for (int i = 0; i < words.length; i++)
      i == words.length - 1
          ? (wordWeight(words[i]) * 3 + 1) ~/ 2
          : wordWeight(words[i]),
  ];
  final int total = leadPauseWeight +
      tailPauseWeight +
      weights.fold<int>(0, (int sum, int w) => sum + w);
  final List<(double, double)> spans = <(double, double)>[];
  int done = leadPauseWeight;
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
/// كلماتها بوزن الحروف والمدود نفسه المستعمل داخل
/// الآية، مضافاً إليه وقفا ما قبلها وما بعدها فلا يقدر
/// حدها قبل وقف القارئ عليها.
int ayahWeight(String text) {
  int total = leadPauseWeight + tailPauseWeight;
  for (final String word in ayahWords(text)) {
    total += wordWeight(word);
  }
  return total;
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

/// موضع التتبع المعاير من موضع الصوت المبلغ: التظليل
/// متزامن مع القارئ لا أسرع منه (أمر حازم 2026-12-29).
///
/// كان الاستكمال القديم يضيف حتى ٣٠٠ms فوق آخر موضع
/// مبلغ فيسبق التظليل الصوت المسموع فعلاً، لأن الموضع
/// المبلغ نفسه متقدم على ما يخرج من السماعة بزمن
/// المخرج والتخزين. المعايرة الآن هامش تأخير ثابت
/// [lagMs] مللي ثانية جدارية: التقدير هو المبلغ ناقص
/// الهامش مضافاً إليه ما مضى منذ بلاغه بسرعة التشغيل،
/// مقيداً ألا يتجاوز المبلغ ناقص [headroomMs] أبداً،
/// فلا يسبق آخر موضع حقيقي مبلغ فضلاً عن الصوت
/// المسموع، وإن توقفت تحديثات المشغل وقف عند سقفه
/// بدل أن يجري لنهاية الآية وحده. يقف بوقوف القارئ
/// عند موضع تظليله نفسه بلا قفزة للأمام، ويستأنف معه
/// من حيث وقف، ولا يرتد للخلف أثناء التشغيل، ونقل
/// صريح أو مقطع جديد وحده يعيد ضبطه. بلوغ المبلغ
/// نهاية المدة فعلاً يكمل التقدير إليها فلا تبقى آخر
/// حرفة ناقصة بعد انتهاء الآية.
class SmoothPosition {
  /// هامش تأخير التظليل عن الموضع المبلغ، مللي ثانية
  /// جدارية تضرب في سرعة التشغيل موضعاً: يغطي نبض
  /// الأصلي (١٠٠ms) واستطلاعه الاحتياطي (٢٥٠ms) وزمن
  /// خروج الصوت، فيبقى التظليل خلف المسموع لا أمامه.
  static const int lagMs = 320;

  /// أدنى بقاء تحت آخر موضع مبلغ مهما طال الاستكمال.
  static const int headroomMs = 20;

  /// سقف استكمال ما مضى منذ آخر بلاغ، مللي ثانية جدارية.
  static const int maxAdvanceMs = 300;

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

  int get _lagPositionMs => (lagMs * _speed).round();

  /// موضع التظليل لبلاغ [position] بلا استكمال: خلفه
  /// بالهامش، إلا عند صفره أو بلوغه نهاية المدة فعلاً.
  Duration _calibrated(Duration position) {
    if (position <= Duration.zero) {
      return Duration.zero;
    }
    if (_duration > Duration.zero &&
        position >= _duration - const Duration(milliseconds: 50)) {
      return _duration;
    }
    final Duration value = position - Duration(milliseconds: _lagPositionMs);
    return _clamped(value);
  }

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
    if (jumped || !playing) {
      // قفزة النقل أو المقطع الجديد تبدأ من موضعها
      // المعاير لا من قبلها، ووقف القارئ يستقر
      // التظليل خلف موضع وقوفه بالهامش نفسه على الكلمة
      // التي وقف عندها، بلا قفزة إلى عداد المشغل ولا
      // جري بعده، ويستأنف من وقفته عند التشغيل.
      _floor = _calibrated(position);
    }
  }

  /// الموضع المقدر الآن: المبلغ خلفه الهامش مضافاً إليه
  /// ما مضى بسرعة التشغيل إن كان الصوت يعمل، مقيداً
  /// بحدود المقطع وبسقف تحت المبلغ، ولا يرجع للخلف عن
  /// آخر موضع عرض في المقطع نفسه.
  Duration estimate({DateTime? at}) {
    if (!_playing) {
      return _clamped(_floor);
    }
    if (_duration > Duration.zero &&
        _reported >= _duration - const Duration(milliseconds: 50)) {
      _floor = _duration;
      return _duration;
    }
    final Duration elapsed = (at ?? DateTime.now()).difference(_reportedAt);
    Duration value = _calibrated(_reported);
    if (elapsed > Duration.zero) {
      final int cappedMs = elapsed.inMilliseconds > maxAdvanceMs
          ? maxAdvanceMs
          : elapsed.inMilliseconds;
      value += Duration(milliseconds: (cappedMs * _speed).round());
    }
    // سقف صلب: لا يتجاوز التقدير آخر موضع مبلغ ناقص
    // هامش الأمان أبداً، بأي سرعة ومهما تأخر البلاغ.
    final Duration cap =
        _reported - Duration(milliseconds: (headroomMs * _speed).round());
    if (value > cap) {
      value = cap;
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
