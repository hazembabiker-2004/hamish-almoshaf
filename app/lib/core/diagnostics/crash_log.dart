/// سجل انهيار محلي بسيط وفتات مراحل الإقلاع — 0.1.4.
///
/// بعد انهيار إقلاع 0.1.3 على جهاز حازم (يفتح وقبل ثانية يخرج،
/// مع R8 مطفأ وFirebase خارج الحزمة والمكتبات مستخرجة) صار
/// لازماً أن يقول التطبيق نفسه في الفتح التالي أين توقف وما
/// الخطأ إن كان خطأ Dart، بدل التخمين من الخارج.
///
/// الكتابة ملف عادي في مجلد التخزين المؤقت للنظام بلا أي
/// إضافة (لا shared_preferences ولا path_provider) حتى لا
/// يعتمد السجل نفسه على طبقة قد تكون هي المنهارة. كل عملية
/// محروسة: تعذر السجل لا يعطل التطبيق أبداً، ولا يرسل شيء
/// إلى أي خادم، ويبقى على الجهاز وحده.
library;

import 'dart:io';

/// مرحلة إقلاع وصلها التشغيل الحالي؛ تكتب فوراً عند بلوغها
/// فإذا ماتت العملية فجأة (انهيار أصلي لا يمسكه Dart) بقيت
/// آخر مرحلة مكتوبة دليلاً في الفتح التالي.
enum StartupStage {
  mainStarted('بدء التطبيق'),
  firstFrame('أول شاشة'),
  introShown('الإنترو'),
  todayShown('شاشة اليوم'),
  backgroundRefresh('تجهيز الإشعارات والودجتات في الخلفية'),
  stable('استقر التطبيق');

  const StartupStage(this.labelAr);

  /// وصف عربي بسيط يظهر للمستخدم كما هو.
  final String labelAr;
}

/// آخر خطأ محفوظ من تشغيل سابق لم يستقر.
final class PreviousCrash {
  const PreviousCrash({required this.stageLabel, this.errorText});

  /// آخر مرحلة إقلاع بلغها التشغيل السابق قبل أن يخرج.
  final String stageLabel;

  /// نص الخطأ المحفوظ إن كان خطأ Dart مسكته الحراس، وإلا
  /// فارغ فيعني خروجاً مفاجئاً بلا رسالة (انهيار أصلي غالباً).
  final String? errorText;

  /// جملة بسيطة واحدة تعرض للمستخدم في الفتح التالي.
  String get messageAr {
    final String? error = errorText;
    if (error == null || error.isEmpty) {
      return 'في المرة الماضية خرج التطبيق فجأة عند: $stageLabel. '
          'إن تكرر ذلك أرسل لقطة من هذه الرسالة للمطور.';
    }
    return 'في المرة الماضية توقف التطبيق عند: $stageLabel. '
        'سبب الخطأ: $error';
  }
}

/// سجل الانهيار وفتات الإقلاع، ملف واحد صغير على الجهاز.
final class CrashLog {
  CrashLog({Directory? directory})
      : _directory = directory ?? Directory.systemTemp;

  /// النسخة الحية التي يستعملها التطبيق.
  static final CrashLog shared = CrashLog();

  static const String _fileName = 'hamish_startup_log.txt';
  static const int _maxErrorChars = 600;

  final Directory _directory;

  File get _file => File('${_directory.path}/$_fileName');

  String? _readRaw() {
    try {
      final File file = _file;
      if (!file.existsSync()) {
        return null;
      }
      return file.readAsStringSync();
    } on Object {
      return null;
    }
  }

  void _writeRaw(String content) {
    try {
      _file.writeAsStringSync(content, flush: true);
    } on Object {
      // السجل عون تشخيص فقط؛ تعذره لا يعطل شيئاً.
    }
  }

  /// يقرأ سجل التشغيل السابق قبل أن يبدأ الحالي الكتابة فوقه:
  /// إن لم يبلغ السابق الاستقرار أعاد وصفه، وإلا فارغاً.
  /// ينادى مرة واحدة في أول `main`.
  PreviousCrash? readPreviousCrash() {
    final String? raw = _readRaw();
    if (raw == null || raw.isEmpty) {
      return null;
    }
    String stage = '';
    String? error;
    for (final String line in raw.split('\n')) {
      if (line.startsWith('stage=')) {
        stage = line.substring('stage='.length);
      } else if (line.startsWith('error=')) {
        error = line.substring('error='.length);
      }
    }
    if (stage.isEmpty || stage == StartupStage.stable.name) {
      return null;
    }
    StartupStage? known;
    for (final StartupStage s in StartupStage.values) {
      if (s.name == stage) {
        known = s;
        break;
      }
    }
    return PreviousCrash(
      stageLabel: known?.labelAr ?? stage,
      errorText: (error == null || error.isEmpty) ? null : error,
    );
  }

  /// يعلّم بلوغ مرحلة إقلاع، محتفظاً بخطأ التشغيل الحالي إن
  /// سجل قبلها.
  void markStage(StartupStage stage) {
    final String? error = _currentError;
    _writeRaw(
      'stage=${stage.name}\n'
      'at=${DateTime.now().toIso8601String()}\n'
      '${error == null ? '' : 'error=$error\n'}',
    );
  }

  String? _currentError;

  /// يحفظ خطأ مسكه أحد حراس الإقلاع، مقصوصاً بسطر واحد بسيط
  /// يقرأه المستخدم والمطور معاً، بلا أي بيانات شخصية.
  void recordError(String source, Object error) {
    String text = '$source: $error'.replaceAll('\n', ' ');
    if (text.length > _maxErrorChars) {
      text = text.substring(0, _maxErrorChars);
    }
    _currentError = text;
    final String? raw = _readRaw();
    String stage = StartupStage.mainStarted.name;
    if (raw != null) {
      for (final String line in raw.split('\n')) {
        if (line.startsWith('stage=')) {
          stage = line.substring('stage='.length);
        }
      }
    }
    _writeRaw(
      'stage=$stage\n'
      'at=${DateTime.now().toIso8601String()}\n'
      'error=$text\n',
    );
  }

  /// مسح السجل بعد أن رأى المستخدم الرسالة وأغلقها.
  void clear() {
    _currentError = null;
    try {
      final File file = _file;
      if (file.existsSync()) {
        file.deleteSync();
      }
    } on Object {
      // يبقى للفتح التالي؛ لا ضرر.
    }
  }
}
