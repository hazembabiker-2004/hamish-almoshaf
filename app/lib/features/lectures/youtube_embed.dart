/// فيديو يوتيوب مضمن داخل التطبيق بمشغل يوتيوب الرسمي.
///
/// على أندرويد يعرض WebView أصلي صغير رابط التضمين
/// الرسمي مباشرة، بهوية التطبيق في ترويسة Referer كما
/// تشترط وثائق يوتيوب، وبلا صفحة HTML مصنعة وبلا أصل
/// مزيف وبلا استخراج روابط بث. خارج أندرويد، وفي
/// الاختبارات، بطاقة صادقة تفتح الحلقة في تطبيق يوتيوب
/// بحساب المستخدم المرتبط هناك. لا يطلب هذا التطبيق
/// تسجيل دخول يوتيوب داخله أبداً: إن فرض يوتيوب تحققاً
/// على فيديو بعينه فالزر الواضح تحت المشغل يفتحه في
/// تطبيق يوتيوب حيث الحساب ظاهر أصلاً.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// نوع العرض الأصلي المسجل في MainActivity.
const String youtubeEmbedViewType = 'app.hamishalmushaf.quran/youtube_embed';

/// مفتاح حفظ وضعية الفيديو المختارة على الهاتف نفسه.
const String youtubeVideoModeStorageKey = 'hamish.youtube_video_mode.v1';

/// قناة فتح الروابط الأصلية القائمة في التطبيق.
const MethodChannel _linksChannel =
    MethodChannel('app.hamishalmushaf.quran/links');

/// نمط معرف فيديو يوتيوب الصارم: أحد عشر حرفاً لا غير.
final RegExp _videoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

/// نمط معرف قائمة يوتيوب الصارم كما في كتالوج المحاضرات.
final RegExp _playlistIdPattern = RegExp(r'^[A-Za-z0-9_-]{10,64}$');

/// هل معرف الفيديو سليم بنمط يوتيوب الصارم؟
bool isValidYoutubeVideoId(String? youtubeId) =>
    youtubeId != null && _videoIdPattern.hasMatch(youtubeId);

/// هل معرف القائمة سليم بنمط يوتيوب الصارم؟
bool isValidYoutubePlaylistId(String? playlistId) =>
    playlistId != null && _playlistIdPattern.hasMatch(playlistId);

/// رابط المشاهدة الرسمي في تطبيق يوتيوب، أو لا شيء إن
/// كان المعرف غير سليم فلا يفتح رابط مصنوع من نص غريب.
String? youtubeWatchUrl({String? youtubeId, String? playlistId}) {
  if (isValidYoutubeVideoId(youtubeId)) {
    return 'https://www.youtube.com/watch?v=$youtubeId';
  }
  if (isValidYoutubePlaylistId(playlistId)) {
    return 'https://www.youtube.com/playlist?list=$playlistId';
  }
  return null;
}

/// يفتح رابطاً عند مصدره، ويعيد هل فتح فعلاً.
///
/// رابط يوتيوب الرسمي يفتحه أندرويد في تطبيق يوتيوب
/// متى وجد، فيظهر حساب المستخدم المرتبط هناك مباشرة،
/// وإلا في المتصفح؛ ولا دخول داخل هذا التطبيق أبداً.
Future<bool> openLectureSource(String url) async {
  try {
    final bool? opened = await _linksChannel.invokeMethod<bool>('openUrl',
        <String, Object?>{'url': url}).timeout(const Duration(seconds: 3));
    return opened ?? false;
  } on Object {
    return false;
  }
}

/// وضعيات عرض الفيديو التي يختارها المستخدم بنفسه.
enum YoutubeVideoMode {
  /// مضمن داخل الصفحة بنسبة عريضة.
  embedded(
    storageValue: 'embedded',
    labelAr: 'مضمن',
    descriptionAr: 'داخل الصفحة بنسبة عريضة',
  ),

  /// أكبر داخل الصفحة نفسها بلا خروج منها.
  enlarged(
    storageValue: 'enlarged',
    labelAr: 'تكبير داخل الصفحة',
    descriptionAr: 'أكبر داخل الصفحة نفسها',
  ),

  /// ملء الشاشة والهاتف أفقي.
  fullscreenLandscape(
    storageValue: 'fullscreen_landscape',
    labelAr: 'ملء الشاشة أفقياً',
    descriptionAr: 'الشاشة كلها والهاتف أفقي',
  ),

  /// ملء الشاشة والهاتف عمودي، للشورتس والعمودي.
  fullscreenPortrait(
    storageValue: 'fullscreen_portrait',
    labelAr: 'ملء الشاشة عمودياً',
    descriptionAr: 'الشاشة كلها والهاتف عمودي للشورتس',
  );

  const YoutubeVideoMode({
    required this.storageValue,
    required this.labelAr,
    required this.descriptionAr,
  });

  /// قيمة الحفظ المحلي الثابتة.
  final String storageValue;

  /// اسم الوضعية بالعربية كما يظهر على زرها.
  final String labelAr;

  /// شرح قصير بالعربية لمعنى الوضعية.
  final String descriptionAr;

  /// هل هذه الوضعية ملء شاشة باتجاه مفروض وغمر كامل؟
  bool get isFullscreen =>
      this == YoutubeVideoMode.fullscreenLandscape ||
      this == YoutubeVideoMode.fullscreenPortrait;

  /// قراءة قيمة محفوظة؛ أي قيمة غريبة أو غائبة تعني
  /// «مضمن» فلا ينكسر المشغل بخيار تالف.
  static YoutubeVideoMode fromStorage(String? value) => switch (value) {
        'enlarged' => YoutubeVideoMode.enlarged,
        'fullscreen_landscape' => YoutubeVideoMode.fullscreenLandscape,
        'fullscreen_portrait' => YoutubeVideoMode.fullscreenPortrait,
        _ => YoutubeVideoMode.embedded,
      };
}

/// مشغل فيديو أو قائمة يوتيوب مضمن بوضعيات قابلة
/// للتغيير: مضمن، ومكبر داخل الصفحة، وملء شاشة أفقياً
/// أو عمودياً، مع زر واضح للمشاهدة بحساب المستخدم في
/// تطبيق يوتيوب متى فرض يوتيوب تحققاً على فيديو بعينه.
class YoutubeEmbed extends StatefulWidget {
  const YoutubeEmbed({
    super.key,
    required this.title,
    this.youtubeId,
    this.playlistId,
  }) : assert(youtubeId != null || playlistId != null);

  final String title;
  final String? youtubeId;
  final String? playlistId;

  @override
  State<YoutubeEmbed> createState() => _YoutubeEmbedState();
}

class _YoutubeEmbedState extends State<YoutubeEmbed> {
  /// مفتاح سطح المشغل نفسه حتى ينتقل العرض الأصلي بين
  /// الصفحة وملء الشاشة بلا إعادة تحميل ولا انقطاع.
  final GlobalKey _playerKey = GlobalKey();

  YoutubeVideoMode _mode = YoutubeVideoMode.embedded;
  YoutubeVideoMode _lastInPageMode = YoutubeVideoMode.embedded;
  bool _userChoseMode = false;
  bool _systemChromeOverridden = false;
  OverlayEntry? _fullscreenEntry;

  String? get _watchUrl => youtubeWatchUrl(
        youtubeId: widget.youtubeId,
        playlistId: widget.playlistId,
      );

  bool get _hasValidId => _watchUrl != null;

  @override
  void initState() {
    super.initState();
    unawaited(_restoreSavedMode());
  }

  @override
  void dispose() {
    // إغلاق اللوح وهو بملء الشاشة لا يترك الهاتف مقيد
    // الاتجاه ولا مخفي الحواف: الاستعادة حتمية هنا أيضاً.
    _fullscreenEntry?.remove();
    _fullscreenEntry = null;
    if (_systemChromeOverridden) {
      _systemChromeOverridden = false;
      unawaited(_restoreSystemChrome());
    }
    super.dispose();
  }

  /// الوضعية المحفوظة تطبق داخل الصفحة فقط؛ ملء الشاشة
  /// المحفوظ لا يفرض دوران الهاتف عند فتح محاضرة جديدة،
  /// بل يختاره المستخدم بلمسة صريحة كل مرة.
  Future<void> _restoreSavedMode() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (!mounted || _userChoseMode) {
        return;
      }
      final YoutubeVideoMode saved = YoutubeVideoMode.fromStorage(
        prefs.getString(youtubeVideoModeStorageKey),
      );
      if (saved.isFullscreen || saved == _mode) {
        return;
      }
      setState(() {
        _mode = saved;
        _lastInPageMode = saved;
      });
    } on Object {
      // تعذر الحفظ المحلي لا يمنع المشاهدة بالوضع المضمن.
    }
  }

  Future<void> _saveMode(YoutubeVideoMode mode) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(youtubeVideoModeStorageKey, mode.storageValue);
    } on Object {
      // الحفظ راحة إضافية؛ فشله لا يكسر المشغل ولا الوضعية.
    }
  }

  void _selectMode(YoutubeVideoMode mode) {
    _userChoseMode = true;
    unawaited(_saveMode(mode));
    if (mode.isFullscreen) {
      _enterFullscreen(mode);
    } else if (_mode.isFullscreen) {
      _exitFullscreen(to: mode);
    } else if (mode != _mode) {
      setState(() {
        _mode = mode;
        _lastInPageMode = mode;
      });
    }
  }

  void _enterFullscreen(YoutubeVideoMode mode) {
    if (_fullscreenEntry == null) {
      final OverlayEntry entry = OverlayEntry(
        builder: (BuildContext overlayContext) => _buildFullscreen(),
      );
      _fullscreenEntry = entry;
      Overlay.of(context, rootOverlay: true).insert(entry);
    }
    // الإدراج وتغيير الوضعية في الإطار نفسه حتى ينتقل
    // سطح المشغل بمفتاحه العالمي إلى ملء الشاشة حياً.
    setState(() => _mode = mode);
    _fullscreenEntry?.markNeedsBuild();
    unawaited(_applyFullscreenChrome(mode));
  }

  void _exitFullscreen({YoutubeVideoMode? to}) {
    final YoutubeVideoMode target = to ?? _lastInPageMode;
    // الإزالة وتغيير الوضعية في الإطار نفسه حتى يعود
    // سطح المشغل بمفتاحه العالمي إلى الصفحة حياً.
    _fullscreenEntry?.remove();
    _fullscreenEntry = null;
    if (mounted) {
      setState(() {
        _mode = target;
        _lastInPageMode = target;
      });
    }
    unawaited(_saveMode(target));
    unawaited(_restoreSystemChrome());
  }

  Future<void> _applyFullscreenChrome(YoutubeVideoMode mode) async {
    _systemChromeOverridden = true;
    try {
      await SystemChrome.setPreferredOrientations(
        mode == YoutubeVideoMode.fullscreenLandscape
            ? const <DeviceOrientation>[
                DeviceOrientation.landscapeLeft,
                DeviceOrientation.landscapeRight,
              ]
            : const <DeviceOrientation>[DeviceOrientation.portraitUp],
      );
      await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.immersiveSticky,
      );
    } on Object {
      // تعذر ضبط النظام لا يمنع ملء الشاشة داخل التطبيق.
    }
  }

  /// إعادة الاتجاه حراً وحواف النظام ظاهرة كما كانت قبل
  /// ملء الشاشة، حتماً عند كل خروج أو إغلاق.
  Future<void> _restoreSystemChrome() async {
    _systemChromeOverridden = false;
    try {
      await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } on Object {
      // الاستعادة محاولة حتمية؛ تعذرها لا يكسر الصفحة.
    }
  }

  Future<void> _openInYoutubeApp() async {
    final String? url = _watchUrl;
    if (url == null) {
      return;
    }
    final bool opened = await openLectureSource(url);
    if (!mounted || opened) {
      return;
    }
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text(
          'تعذر فتح يوتيوب على هذا الهاتف',
          style: TextStyle(fontFamily: 'IBMPlexSansArabic', height: 1.7),
        ),
      ),
    );
  }

  double _inPageHeight(double width, double screenHeight) {
    final double embeddedHeight = width * 9 / 16;
    if (_lastInPageMode != YoutubeVideoMode.enlarged &&
        _mode != YoutubeVideoMode.enlarged) {
      return embeddedHeight;
    }
    return math.min(
      screenHeight * 0.72,
      math.max(embeddedHeight * 1.6, width * 0.95),
    );
  }

  Widget _buildPlayerSurface({required bool fullscreen}) {
    final bool android =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return ColoredBox(
      key: _playerKey,
      color: const Color(0xFF000000),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(fullscreen ? 0 : 16),
        child: android && _hasValidId
            ? AndroidView(
                key: ValueKey<String>(
                  'youtube-${widget.youtubeId ?? widget.playlistId}',
                ),
                viewType: youtubeEmbedViewType,
                creationParams: <String, Object?>{
                  'youtubeId': widget.youtubeId,
                  'playlistId': widget.playlistId,
                },
                creationParamsCodec: const StandardMessageCodec(),
              )
            : _SourceFallback(
                title: widget.title,
                onTap: _watchUrl == null
                    ? null
                    : () => unawaited(_openInYoutubeApp()),
              ),
      ),
    );
  }

  Widget _buildFullscreen() {
    final YoutubeVideoMode mode = _mode;
    final YoutubeVideoMode other = mode == YoutubeVideoMode.fullscreenLandscape
        ? YoutubeVideoMode.fullscreenPortrait
        : YoutubeVideoMode.fullscreenLandscape;
    return Material(
      color: const Color(0xFF000000),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // شريط التحكم فوق المشغل لا فوقه، فلا يغطي
            // شيئاً من مشغل يوتيوب ولا من أزراره أبداً.
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    _FullscreenButton(
                      label: 'إغلاق ملء الشاشة',
                      icon: Icons.fullscreen_exit,
                      onPressed: () => _exitFullscreen(),
                    ),
                    _FullscreenButton(
                      label: other.labelAr,
                      icon: other == YoutubeVideoMode.fullscreenLandscape
                          ? Icons.stay_current_landscape
                          : Icons.stay_current_portrait,
                      onPressed: () => _selectMode(other),
                    ),
                    _FullscreenButton(
                      label: 'المشاهدة بحسابك في يوتيوب',
                      icon: Icons.open_in_new,
                      onPressed: _watchUrl == null
                          ? null
                          : () => unawaited(_openInYoutubeApp()),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final Size target = _fullscreenPlayerSize(
                    mode,
                    constraints.biggest,
                  );
                  return Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 420),
                      curve: Curves.easeInOutCubic,
                      width: target.width,
                      height: target.height,
                      child: _buildPlayerSurface(fullscreen: true),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Size _fullscreenPlayerSize(YoutubeVideoMode mode, Size available) {
    if (mode == YoutubeVideoMode.fullscreenLandscape) {
      return available;
    }
    // عمودي بنسبة الشورتس نفسها، يملأ ما أمكن من الشاشة.
    final double width = math.min(available.width, available.height * 9 / 16);
    return Size(width, width * 16 / 9);
  }

  @override
  Widget build(BuildContext context) {
    final double screenHeight = MediaQuery.sizeOf(context).height;
    return PopScope<void>(
      canPop: !_mode.isFullscreen,
      onPopInvokedWithResult: (bool didPop, void result) {
        if (!didPop && _mode.isFullscreen) {
          _exitFullscreen();
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double width = constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : MediaQuery.sizeOf(context).width;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeInOutCubic,
                width: width,
                height: _inPageHeight(width, screenHeight),
                child: _mode.isFullscreen
                    ? _FullscreenPlaceholder(
                        onClose: () => _exitFullscreen(),
                      )
                    : _buildPlayerSurface(fullscreen: false),
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            'وضعية الفيديو',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              height: 1.7,
              fontWeight: FontWeight.w800,
              color: AppColors.mosqueDark,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final YoutubeVideoMode mode in YoutubeVideoMode.values)
                _ModeButton(
                  mode: mode,
                  selected: _mode == mode,
                  onPressed: () => _selectMode(mode),
                ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed:
                _watchUrl == null ? null : () => unawaited(_openInYoutubeApp()),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              backgroundColor: AppColors.mosque,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                HamishIconView(
                  icon: HamishIcon.play,
                  size: 18,
                  color: AppColors.paper,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'المشاهدة بحسابك في يوتيوب',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      height: 1.6,
                      fontWeight: FontWeight.w800,
                      color: AppColors.paper,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'إن طلب يوتيوب تأكيداً أو تحققاً من العمر لبعض '
            'الفيديوهات، فشاهدها من الزر أعلاه في تطبيق '
            'يوتيوب بحسابك المرتبط هناك، ولا تسجل دخولك '
            'داخل هذا التطبيق أبداً.',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 13.5,
              height: 1.8,
              color: AppColors.ink.withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
    );
  }
}

/// زر وضعية واحد باسمه العربي الواضح وعلامة اختياره.
class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.mode,
    required this.selected,
    required this.onPressed,
  });

  final YoutubeVideoMode mode;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: mode.labelAr,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeInOutCubic,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.mosque : AppColors.mist,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? AppColors.mosque : AppColors.gold,
                width: 1.2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (selected) ...<Widget>[
                  HamishIconView(
                    icon: HamishIcon.check,
                    size: 15,
                    color: AppColors.paper,
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  mode.labelAr,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14.5,
                    height: 1.5,
                    fontWeight: FontWeight.w800,
                    color: selected ? AppColors.paper : AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// زر في شريط ملء الشاشة، فوق المشغل لا فوقه.
class _FullscreenButton extends StatelessWidget {
  const _FullscreenButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 20, color: AppColors.paper),
      label: Text(
        label,
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 14.5,
          height: 1.5,
          fontWeight: FontWeight.w800,
          color: AppColors.paper,
        ),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        side: BorderSide(color: AppColors.gold, width: 1.2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}

/// ما يبقى في الصفحة والمشغل يعمل بملء الشاشة.
class _FullscreenPlaceholder extends StatelessWidget {
  const _FullscreenPlaceholder({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.mist,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'الفيديو يعمل الآن بملء الشاشة',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  height: 1.7,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: onClose,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  side: BorderSide(color: AppColors.gold, width: 1.2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: Text(
                  'إغلاق ملء الشاشة',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14.5,
                    height: 1.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mosqueDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// بديل صادق حيث لا عرض أصلي: الحلقة تفتح في تطبيق
/// يوتيوب بحساب المستخدم المرتبط هناك.
class _SourceFallback extends StatelessWidget {
  const _SourceFallback({required this.title, required this.onTap});

  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.mist,
      child: InkWell(
        onTap: onTap,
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
                'اضغط للمشاهدة في تطبيق يوتيوب بحسابك المرتبط',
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
