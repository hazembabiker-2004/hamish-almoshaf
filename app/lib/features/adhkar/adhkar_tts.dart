/// استماع الأذكار صوتياً بمحرك نطق أندرويد الأصلي على
/// الهاتف نفسه: لا ملفات صوت تثقل التطبيق ولا إنترنت ولا
/// خدمة خارجية. النص المشكول يقرأ بالعربية إن كان على
/// الهاتف صوت عربي مثبّت؛ وإن غاب قال التطبيق ذلك بصدق
/// وفتح إعدادات النطق بضغط المستخدم، ولم يدّع سماعاً لم
/// يحدث. الإيقاف فوري، ونطق ذكر جديد يوقف الجاري أولاً.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_binding.dart';

/// متحدثو الأذكار: ملفات صوتية اخترناها لنطق الهاتف
/// العربي نفسه بدرجة وسرعة مختلفتين، فلا ملفات ولا
/// إنترنت ولا ادعاء أصوات بشرية مسجلة؛ الصوت صوت هاتفك
/// مضبوطاً على ذوقك، والمعاينة تسمعك الفرق فوراً.
enum AdhkarVoice {
  /// الافتراضي المتوازن.
  calm(
    id: 'calm',
    name: 'الهادئ',
    description: 'متوازن لمعظم الأذكار',
    pitch: 1,
    rate: 0.92,
  ),

  /// أعمق وأبطأ للتدبر.
  solemn(
    id: 'solemn',
    name: 'الوقور',
    description: 'أعمق وأبطأ للتدبر',
    pitch: 0.82,
    rate: 0.8,
  ),

  /// أوضح مخارجاً وأبطأ قليلاً للتعلم.
  clear(
    id: 'clear',
    name: 'الواضح',
    description: 'مخارج أوضح للتعلم والحفظ',
    pitch: 1.05,
    rate: 0.84,
  ),

  /// أرقّ وأعلى قليلاً.
  gentle(
    id: 'gentle',
    name: 'اللطيف',
    description: 'أرقّ لقراءة المساء',
    pitch: 1.18,
    rate: 0.88,
  ),

  /// أسرع لمن يراجع أذكاره في طريقه.
  brisk(
    id: 'brisk',
    name: 'النشيط',
    description: 'أسرع لمراجعة الطريق',
    pitch: 1.08,
    rate: 1.12,
  );

  const AdhkarVoice({
    required this.id,
    required this.name,
    required this.description,
    required this.pitch,
    required this.rate,
  });

  /// معرف ثابت للحفظ على الهاتف.
  final String id;
  final String name;
  final String description;

  /// درجة الصوت وسرعته لمحرك نطق النظام.
  final double pitch;
  final double rate;

  static AdhkarVoice byId(String? id) => values.firstWhere(
        (AdhkarVoice voice) => voice.id == id,
        orElse: () => AdhkarVoice.calm,
      );
}

/// قناة نطق الأذكار حرفياً كما في Kotlin.
abstract final class AdhkarTtsChannel {
  static const String name = 'app.hamishalmushaf.quran/adhkar_tts';
}

/// نتيجة محاولة نطق واحدة كما حدثت فعلاً.
enum AdhkarTtsResult {
  /// قرئ الذكر كاملاً حتى نهايته.
  spoken,

  /// أوقفه المستخدم أو بدأ ذكر آخر قبل نهايته.
  stopped,

  /// لا صوت عربي على هذا الهاتف؛ يحتاج تثبيته من إعدادات
  /// النطق في النظام.
  arabicVoiceMissing,

  /// تعذر النطق على هذا الجهاز أو في هذا البناء.
  unavailable,
}

/// ما تحتاجه واجهة الأذكار من محرك النطق؛ وهمي في الاختبارات.
abstract interface class AdhkarTtsPlatform {
  /// ينطق [text] بالعربية ويكمل عند نهايته أو إيقافه.
  Future<AdhkarTtsResult> speak(
    String text, {
    AdhkarVoice voice = AdhkarVoice.calm,
  });

  /// يوقف النطق الجاري فوراً.
  Future<void> stop();

  /// يفتح إعدادات النطق في النظام لتثبيت صوت عربي.
  Future<bool> openTtsSettings();
}

/// تنفيذ العقد عبر MethodChannel الأصلي.
final class MethodChannelAdhkarTtsPlatform implements AdhkarTtsPlatform {
  MethodChannelAdhkarTtsPlatform({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(AdhkarTtsChannel.name);

  final MethodChannel _channel;

  @override
  Future<AdhkarTtsResult> speak(
    String text, {
    AdhkarVoice voice = AdhkarVoice.calm,
  }) async {
    try {
      final String? outcome = await _channel.invokeMethod<String>(
        'speak',
        <String, Object?>{
          'text': text,
          'pitch': voice.pitch,
          'rate': voice.rate,
        },
      );
      return switch (outcome) {
        'spoken' => AdhkarTtsResult.spoken,
        'stopped' => AdhkarTtsResult.stopped,
        'arabic_voice_missing' => AdhkarTtsResult.arabicVoiceMissing,
        _ => AdhkarTtsResult.unavailable,
      };
    } on PlatformException catch (error) {
      return error.code == 'arabic_voice_missing'
          ? AdhkarTtsResult.arabicVoiceMissing
          : AdhkarTtsResult.unavailable;
    } on Object {
      return AdhkarTtsResult.unavailable;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on Object {
      // لا قناة في هذا البناء: لا نطق جارٍ أصلاً ليوقف.
    }
  }

  @override
  Future<bool> openTtsSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openTtsSettings') ?? false;
    } on Object {
      return false;
    }
  }
}

/// حالة الاستماع المشتركة بين شاشة الأذكار وألواحها: ذكر
/// واحد ينطق في كل مرة، أو مجموعة كاملة بالترتيب، وزر
/// الإيقاف يوقف الجاري ولا يكمل ما بعده.
final class AdhkarTtsController extends ChangeNotifier {
  AdhkarTtsController({AdhkarTtsPlatform? platform})
      : _platform = platform ?? MethodChannelAdhkarTtsPlatform();

  final AdhkarTtsPlatform _platform;

  /// المتحدث المختار الآن؛ يبدل من منتقي المتحدثين
  /// ويحفظ على الهاتف من واجهته.
  AdhkarVoice voice = AdhkarVoice.calm;

  /// تبديل المتحدث بلا نطق؛ المعاينة في [previewVoice].
  void selectVoice(AdhkarVoice next) {
    if (voice == next) {
      return;
    }
    voice = next;
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// معاينة متحدث بذكر قصير حتى تسمع الفرق قبل اعتماده.
  Future<void> previewVoice(AdhkarVoice next) async {
    selectVoice(next);
    final int generation = ++_generation;
    await _platform.stop();
    if (generation != _generation) {
      return;
    }
    _set(speakingId: -1, category: false);
    final AdhkarTtsResult result =
        await _platform.speak('سُبْحَانَ اللهِ وَبِحَمْدِهِ', voice: next);
    if (generation != _generation) {
      return;
    }
    _set(
      speakingId: null,
      category: false,
      note:
          result == AdhkarTtsResult.spoken || result == AdhkarTtsResult.stopped
              ? null
              : _noteFor(result),
      voiceMissing: result == AdhkarTtsResult.arabicVoiceMissing,
    );
  }

  /// معرف الذكر الجاري نطقه الآن، أو null عند الصمت.
  int? speakingDhikrId;

  /// هل تنطق مجموعة كاملة بالترتيب الآن؟
  bool speakingCategory = false;

  /// رسالة صادقة للمستخدم عند تعذر النطق، أو null.
  String? message;

  /// هل الرسالة عن غياب صوت عربي فيعرض زر إعدادات النطق؟
  bool arabicVoiceMissing = false;

  int _generation = 0;
  bool _disposed = false;

  bool get isSpeaking => speakingDhikrId != null;

  void _set({
    required int? speakingId,
    required bool category,
    String? note,
    bool voiceMissing = false,
  }) {
    speakingDhikrId = speakingId;
    speakingCategory = category;
    message = note;
    arabicVoiceMissing = voiceMissing;
    if (!_disposed) {
      notifyListeners();
    }
  }

  String _noteFor(AdhkarTtsResult result) => switch (result) {
        AdhkarTtsResult.arabicVoiceMissing =>
          'لا صوت عربي مثبّت على هاتفك بعد، فلا نستطيع قراءة '
              'الذكر صوتياً. ثبّت الصوت العربي من إعدادات النطق '
              'في النظام ثم عد واستمع.',
        _ => 'تعذر تشغيل الصوت على هاتفك الآن، حاول مرة أخرى.',
      };

  /// استماع ذكر واحد، أو إيقافه إن كان هو الجاري.
  Future<void> toggleDhikr(Dhikr dhikr) async {
    if (speakingDhikrId == dhikr.id && !speakingCategory) {
      await stop();
      return;
    }
    final int generation = ++_generation;
    await _platform.stop();
    if (generation != _generation) {
      return;
    }
    _set(speakingId: dhikr.id, category: false);
    final AdhkarTtsResult result =
        await _platform.speak(dhikr.text, voice: voice);
    if (generation != _generation) {
      return;
    }
    _set(
      speakingId: null,
      category: false,
      note:
          result == AdhkarTtsResult.spoken || result == AdhkarTtsResult.stopped
              ? null
              : _noteFor(result),
      voiceMissing: result == AdhkarTtsResult.arabicVoiceMissing,
    );
  }

  /// استماع أذكار مجموعة كاملة بالترتيب، ذكراً بعد ذكر،
  /// ويقف عند أول تعذر أو عند إيقاف المستخدم.
  Future<void> speakCategory(List<Dhikr> items) async {
    if (speakingCategory) {
      await stop();
      return;
    }
    if (items.isEmpty) {
      return;
    }
    final int generation = ++_generation;
    await _platform.stop();
    for (final Dhikr dhikr in items) {
      if (generation != _generation) {
        return;
      }
      _set(speakingId: dhikr.id, category: true);
      final AdhkarTtsResult result =
          await _platform.speak(dhikr.text, voice: voice);
      if (generation != _generation) {
        return;
      }
      if (result != AdhkarTtsResult.spoken) {
        _set(
          speakingId: null,
          category: false,
          note: result == AdhkarTtsResult.stopped ? null : _noteFor(result),
          voiceMissing: result == AdhkarTtsResult.arabicVoiceMissing,
        );
        return;
      }
    }
    if (generation == _generation) {
      _set(speakingId: null, category: false);
    }
  }

  /// إيقاف فوري للنطق الجاري، فرداً كان أو مجموعة.
  Future<void> stop() async {
    _generation++;
    await _platform.stop();
    _set(speakingId: null, category: false);
  }

  /// فتح إعدادات النطق في النظام بضغط المستخدم.
  Future<bool> openTtsSettings() => _platform.openTtsSettings();

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    // إغلاق الشاشة يوقف الصوت؛ لا نطق يتيماً بعدها.
    _platform.stop().ignore();
    super.dispose();
  }
}
