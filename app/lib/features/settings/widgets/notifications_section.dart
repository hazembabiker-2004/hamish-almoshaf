import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widgets.dart'
    show arabicDigits;
import 'package:hamish_almushaf/core/notifications/notifications.dart';
import 'package:hamish_almushaf/core/push/push_service.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/prayer/clock_format.dart';
import 'package:hamish_almushaf/features/prayer/prayer_binding.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_repository.dart';
import 'package:hamish_almushaf/features/settings/deferred_load.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// إعدادات الإشعارات المحلية: مفاتيح مواقيت وأذكار وذكر اليوم
/// وذكر كل ٣ دقائق وهدوئه الليلي وورد وآية اليوم ورمضان
/// (قبل الإفطار وعنده وقبل الإمساك وعنده) وأوقاتها ودقائق
/// التذكير قبلها، تستعمل [NotificationsService]
/// باختيار المواقيت المحفوظ نفسه. إذن الإشعارات يطلب عند تفعيل
/// فئة أو ضغط زر تجربتها فقط، لا عند فتح الإعدادات ولا عند
/// تغيير وقت، وتحذيرا
/// رفض الإذن والمنبهات غير الدقيقة يعرضان بصدق مع طريقهما
/// المباشر إلى إعدادات النظام بضغط المستخدم وحده.
class NotificationsSection extends StatefulWidget {
  const NotificationsSection({
    super.key,
    this.service,
    this.citiesRepository,
    this.pushService,
    this.deferLoad = false,
  });

  /// خدمة الإشعارات يمررها الهيكل؛ بلا تمرير تنشأ هنا.
  final NotificationsService? service;

  /// خدمة دفع Firebase؛ بلا تمرير تنشأ هنا.
  final PushService? pushService;

  /// مستودع المدن لقراءة اختيار المواقيت المحفوظ؛ يمرره الهيكل.
  final CitiesRepository? citiesRepository;

  /// تأجيل التحميل حتى تستقر حركة فتح القسم المطوي في
  /// الإعدادات؛ بلا تأجيل عند عرض القسم وحده مباشرة.
  final bool deferLoad;

  @override
  State<NotificationsSection> createState() => _NotificationsSectionState();
}

class _NotificationsSectionState extends State<NotificationsSection>
    with WidgetsBindingObserver {
  late final NotificationsService _service =
      widget.service ?? NotificationsService();
  late final CitiesRepository _citiesRepository =
      widget.citiesRepository ?? createCitiesRepository();

  NotificationSettings? _settings;
  NotificationPermissionStatus? _status;
  ScheduleResult? _scheduleResult;
  SavedPrayerChoice? _choice;
  bool _ramadanManualTrial = false;
  bool _pushEnabled = false;
  PushState? _pushState;
  bool _busy = false;
  String? _note;

  final DeferredSectionLoad _deferred = DeferredSectionLoad();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // تحميل الإعدادات والحالات بعد استقرار حركة فتح القسم.
    if (widget.deferLoad) {
      _deferred.schedule(() => mounted, _load);
    } else {
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _deferred.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // عودة من إعدادات النظام: تحديث حالة الإذنين فقط، بلا طلب.
    if (state == AppLifecycleState.resumed) {
      unawaited(_reloadStatus());
    }
  }

  Future<void> _load() async {
    NotificationSettings settings = const NotificationSettings();
    SavedPrayerChoice? choice;
    try {
      settings = await _service.loadSettings();
    } on Object {
      // الافتراضي المغلق هو الصادق عند تعذر القراءة.
    }
    try {
      choice = await loadSavedPrayerChoice(_citiesRepository);
    } on Object {
      choice = null;
    }
    bool ramadanManualTrial = false;
    try {
      ramadanManualTrial =
          (await const SharedPreferencesRamadanRepository().load()).manualTrial;
    } on Object {
      ramadanManualTrial = false;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _settings = settings;
      _choice = choice;
      _ramadanManualTrial = ramadanManualTrial;
    });
    unawaited(_loadPush());
    await _reloadStatus();
  }

  Future<void> _loadPush() async {
    bool pushEnabled = false;
    PushState pushState = PushState.unavailable;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      pushEnabled = prefs.getBool('push_enabled') ?? false;
      pushState = await (widget.pushService ?? PushService()).state();
    } on Object {
      pushEnabled = false;
      pushState = PushState.unavailable;
    }
    if (mounted) {
      setState(() {
        _pushEnabled = pushEnabled;
        _pushState = pushState;
      });
    }
  }

  Future<void> _reloadStatus() async {
    try {
      final NotificationPermissionStatus status =
          await _service.permissionStatus();
      if (mounted) {
        setState(() => _status = status);
      }
    } on Object {
      // غياب القناة في هذا البناء: لا ادعاء حالة إذن.
      if (mounted) {
        setState(() => _status = null);
      }
    }
  }

  /// تطبيق إعدادات جديدة؛ [enabling] وحده يجيز طلب الإذن.
  Future<void> _apply(
    NotificationSettings next, {
    required bool enabling,
  }) async {
    final NotificationSettings? previous = _settings;
    final SavedPrayerChoice? choice = _choice;
    setState(() {
      _settings = next;
      _busy = true;
      _note = null;
    });
    if (choice == null) {
      setState(() {
        _busy = false;
        _note = 'تعذر قراءة مدينة المواقيت، افتح المواقيت مرة ثم عد هنا.';
      });
      return;
    }
    try {
      final NotificationsApplyResult result = await _service.applySettings(
        next,
        city: choice.city,
        method: choice.method,
        asrFactor: choice.asrFactor,
        requestPermissionIfNeeded: enabling,
        ramadanManualTrial: _ramadanManualTrial,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _settings = result.settings;
        _status = result.permissionStatus;
        _scheduleResult = result.scheduleResult;
        _busy = false;
      });
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _settings = previous;
        _busy = false;
        _note = 'تعذر تطبيق الإشعارات على هذا الجهاز الآن، حاول مرة أخرى.';
      });
    }
  }

  /// اهتزاز الإشعارات وحده: حفظ فوري بلا إعادة جدولة
  /// ولا حاجة لمدينة مواقيت.
  Future<void> _applyVibration(bool value) async {
    final NotificationSettings? previous = _settings;
    if (previous == null) {
      return;
    }
    setState(() {
      _settings = previous.copyWith(vibrationEnabled: value);
      _note = value
          ? 'سيهتز هاتفك مع كل إشعار من التطبيق.'
          : 'أوقفنا اهتزاز إشعارات التطبيق، وتبقى الإشعارات '
              'تظهر بصوتها كما هي.';
    });
    try {
      final NotificationSettings saved = await _service.applyVibration(value);
      if (mounted) {
        setState(() => _settings = saved);
      }
    } on Object {
      if (mounted) {
        setState(() {
          _settings = previous;
          _note = 'تعذر حفظ اختيار الاهتزاز الآن، حاول مرة أخرى.';
        });
      }
    }
  }

  /// تفعيل دفع Firebase أو إيقافه: الإذن يطلب عند التفعيل
  /// فقط، والاشتراك في مواضيع المناسبات والتحديثات.
  Future<void> _applyPush(bool value) async {
    setState(() {
      _busy = true;
      _note = null;
    });
    final PushService push = widget.pushService ?? PushService();
    bool ok = false;
    try {
      ok = value ? await push.enable() : await push.disable();
      if (ok) {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setBool('push_enabled', value);
      }
    } on Object {
      ok = false;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      if (ok) {
        _pushEnabled = value;
        _note = value
            ? 'فعّلنا إشعارات المناسبات والتحديثات.'
            : 'أوقفنا إشعارات المناسبات والتحديثات.';
      } else {
        _note = value
            ? 'تعذر تفعيل إشعارات المناسبات والتحديثات الآن؛ '
                'تأكد من إذن الإشعارات وحاول مرة أخرى.'
            : 'تعذر إيقاف إشعارات المناسبات والتحديثات الآن، '
                'حاول مرة أخرى.';
      }
    });
    await _reloadStatus();
  }

  Future<void> _pickTime(
    DayTime current,
    NotificationSettings Function(DayTime picked) update,
  ) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
      // منتقي الوقت بنظام ١٢ دائماً كساعات التطبيق كلها،
      // لا يتبع إعداد ٢٤ في نظام الهاتف.
      builder: (BuildContext context, Widget? child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (picked == null || !mounted) {
      return;
    }
    await _apply(
      update(DayTime(picked.hour, picked.minute)),
      enabling: false,
    );
  }

  Future<void> _showTest(NotificationCategory category) async {
    setState(() {
      _busy = true;
      _note = null;
    });
    bool shown = false;
    try {
      shown = await _service.showTest(
        category,
        cityNameAr: _choice?.city.nameAr,
      );
    } on Object {
      shown = false;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _note = shown
          ? 'أرسلنا إشعار تجربة ${category.nameAr} الآن، '
              'وهكذا سيظهر عند وصوله فعلاً.'
          : 'لم يعرض النظام إشعار التجربة؛ تأكد من إذن '
              'الإشعارات ومن أن قناة ${category.nameAr} غير '
              'محظورة في إعدادات إشعارات التطبيق.';
    });
    await _reloadStatus();
  }

  /// تجربة فورية لذكر اليوم أو آية اليوم بمحتواهما الحقيقي.
  Future<void> _showDailyTest({required bool dhikr}) async {
    setState(() {
      _busy = true;
      _note = null;
    });
    bool shown = false;
    try {
      shown =
          dhikr ? await _service.showDhikrNow() : await _service.showAyahNow();
    } on Object {
      shown = false;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _note = shown
          ? 'أرسلنا إشعار تجربة ${dhikr ? 'ذكر اليوم' : 'آية اليوم'} '
              'الآن، وهكذا سيظهر عند وصوله فعلاً.'
          : 'لم يعرض النظام إشعار التجربة؛ تأكد من إذن '
              'الإشعارات ومن أن قناة '
              '${dhikr ? 'الأذكار' : 'الورد اليومي'} غير محظورة '
              'في إعدادات إشعارات التطبيق.';
    });
    await _reloadStatus();
  }

  String _timeLabel(DayTime time) =>
      formatClock12ArParts(time.hour, time.minute);

  @override
  Widget build(BuildContext context) {
    final NotificationSettings? settings = _settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SectionTitle(
          title: 'الإشعارات',
          subtitle: 'تنبيهات محلية على هاتفك وحده لمواقيتك وأذكارك '
              'وذكر يومك ووردك وآية يومك وإفطار رمضان وإمساكه، '
              'ولا يطلب إذنها إلا عند تفعيلك لها.',
        ),
        MarginFrame(
          marginLabel: 'الإشعارات',
          child: settings == null
              ? Text(
                  'لحظة هادئة… جارٍ قراءة إعدادات إشعاراتك.',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.7,
                    color: AppColors.ink,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (_choice != null)
                      Text(
                        'بمدينة ${_choice!.city.nameAr} وطريقة '
                        '${_choice!.method.nameAr} كما اخترتهما في المواقيت.',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.7,
                          color: AppColors.goldDark,
                        ),
                      ),
                    _categoryRow(
                      icon: HamishIcon.minaret,
                      title: 'مواقيت الصلاة',
                      explanation: 'تنبيه عند دخول وقت كل صلاة من '
                          'الصلوات الخمس، أو قبلها بدقائق تختارها.',
                      enabled: settings.prayerEnabled,
                      onChanged: (bool value) => unawaited(_apply(
                        settings.copyWith(prayerEnabled: value),
                        enabling: value,
                      )),
                    ),
                    if (settings.prayerEnabled) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        'التذكير قبل الصلاة',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final int minutes in <int>[0, 5, 10, 15, 30])
                            _choiceChip(
                              label: minutes == 0
                                  ? 'عند الوقت'
                                  : 'قبل ${arabicDigits(minutes)} دقيقة',
                              selected: settings.prayerReminderMinutesBefore ==
                                  minutes,
                              onTap: _busy
                                  ? null
                                  : () => unawaited(_apply(
                                        settings.copyWith(
                                          prayerReminderMinutesBefore: minutes,
                                        ),
                                        enabling: false,
                                      )),
                            ),
                        ],
                      ),
                      _testButton(NotificationCategory.prayer),
                    ],
                    Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 2),
                      child: Text(
                        'إشعارات الذكر',
                        style: TextStyle(
                          fontFamily: 'ArefRuqaa',
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mosque,
                        ),
                      ),
                    ),
                    Text(
                      'كل إشعارات الذكر هنا: أذكار الصباح والمساء '
                      'وذكر اليوم والذكر المتكرر، ووقت ظهور كل '
                      'منها يعدّل بضغطة واحدة.',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 13.5,
                        height: 1.6,
                        color: AppColors.goldDark,
                      ),
                    ),
                    _categoryRow(
                      icon: HamishIcon.tasbih,
                      title: 'الأذكار',
                      explanation: 'تنبيه أذكار الصباح وأذكار المساء '
                          'في وقتين تختارهما على ساعة هاتفك.',
                      enabled: settings.adhkarEnabled,
                      onChanged: (bool value) => unawaited(_apply(
                        settings.copyWith(adhkarEnabled: value),
                        enabling: value,
                      )),
                    ),
                    if (settings.adhkarEnabled) ...<Widget>[
                      _timeRow(
                        label: 'أذكار الصباح',
                        time: settings.morningAdhkarTime,
                        onTap: _busy
                            ? null
                            : () => unawaited(_pickTime(
                                  settings.morningAdhkarTime,
                                  (DayTime picked) => settings.copyWith(
                                    morningAdhkarTime: picked,
                                  ),
                                )),
                      ),
                      _timeRow(
                        label: 'أذكار المساء',
                        time: settings.eveningAdhkarTime,
                        onTap: _busy
                            ? null
                            : () => unawaited(_pickTime(
                                  settings.eveningAdhkarTime,
                                  (DayTime picked) => settings.copyWith(
                                    eveningAdhkarTime: picked,
                                  ),
                                )),
                      ),
                      _testButton(NotificationCategory.adhkar),
                    ],
                    _categoryRow(
                      icon: HamishIcon.tasbih,
                      title: 'ذكر اليوم',
                      explanation: 'ذكر كامل من القرآن الكريم '
                          'وكتب السنة بمصدره '
                          'وعدد تكراره يصلك كل يوم في وقت تختاره، '
                          'مستقلاً عن أذكار الصباح والمساء.',
                      enabled: settings.dailyDhikrEnabled,
                      onChanged: (bool value) => unawaited(_apply(
                        settings.copyWith(dailyDhikrEnabled: value),
                        enabling: value,
                      )),
                    ),
                    if (settings.dailyDhikrEnabled) ...<Widget>[
                      _timeRow(
                        label: 'وقت ذكر اليوم',
                        time: settings.dailyDhikrTime,
                        onTap: _busy
                            ? null
                            : () => unawaited(_pickTime(
                                  settings.dailyDhikrTime,
                                  (DayTime picked) => settings.copyWith(
                                    dailyDhikrTime: picked,
                                  ),
                                )),
                      ),
                      _dailyTestButton(dhikr: true),
                    ],
                    _categoryRow(
                      icon: HamishIcon.tasbih,
                      title: 'ذكر متكرر كل '
                          '${arabicDigits(settings.frequentDhikrIntervalMinutes)} '
                          'دقائق',
                      explanation: 'إشعار بلا وقت ثابت يأتيك كل '
                          '${arabicDigits(settings.frequentDhikrIntervalMinutes)} '
                          'دقائق بذكر جديد من القرآن والسنة '
                          'بمصدره، ويستبدل نفسه فلا تكدس في '
                          'الدرج. عدّل فاصله ووقت هدوئه من '
                          'هنا بسهولة، وأوقفه متى شئت من هنا '
                          'أو من شاشة الأذكار.',
                      enabled: settings.frequentDhikrEnabled,
                      onChanged: (bool value) => unawaited(_apply(
                        settings.copyWith(frequentDhikrEnabled: value),
                        enabling: value,
                      )),
                    ),
                    if (settings.frequentDhikrEnabled) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        'كل كم دقيقة يأتي الذكر؟',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final int minutes in <int>[
                            1,
                            3,
                            5,
                            10,
                            15,
                            30,
                            60,
                          ])
                            _choiceChip(
                              label: 'كل ${arabicDigits(minutes)} '
                                  '${minutes == 1 ? 'دقيقة' : 'دقائق'}',
                              selected: settings.frequentDhikrIntervalMinutes ==
                                  minutes,
                              onTap: _busy
                                  ? null
                                  : () => unawaited(_apply(
                                        settings.copyWith(
                                          frequentDhikrIntervalMinutes: minutes,
                                        ),
                                        enabling: false,
                                      )),
                            ),
                        ],
                      ),
                      _categoryRow(
                        icon: HamishIcon.star,
                        title: 'الهدوء الليلي للذكر المتكرر',
                        explanation: 'لا ذكر بين وقتي الهدوء '
                            'على ساعة هاتفك، ويستأنف وحده '
                            'بعدها. عدّل وقتيه من هنا، أو '
                            'أوقفه إن أردت الذكر ليلاً أيضاً.',
                        enabled: settings.frequentDhikrQuietNightEnabled,
                        onChanged: (bool value) => unawaited(_apply(
                          settings.copyWith(
                            frequentDhikrQuietNightEnabled: value,
                          ),
                          enabling: false,
                        )),
                      ),
                      if (settings.frequentDhikrQuietNightEnabled) ...<Widget>[
                        _timeRow(
                          label: 'بداية الهدوء',
                          time: settings.frequentDhikrQuietStart,
                          onTap: _busy
                              ? null
                              : () => unawaited(_pickTime(
                                    settings.frequentDhikrQuietStart,
                                    (DayTime picked) => settings.copyWith(
                                      frequentDhikrQuietStart: picked,
                                    ),
                                  )),
                        ),
                        _timeRow(
                          label: 'نهاية الهدوء واستئناف الذكر',
                          time: settings.frequentDhikrQuietEnd,
                          onTap: _busy
                              ? null
                              : () => unawaited(_pickTime(
                                    settings.frequentDhikrQuietEnd,
                                    (DayTime picked) => settings.copyWith(
                                      frequentDhikrQuietEnd: picked,
                                    ),
                                  )),
                        ),
                      ],
                    ],
                    _categoryRow(
                      icon: HamishIcon.bookmark,
                      title: 'الورد اليومي',
                      explanation: 'تذكير لطيف بوردك اليومي في وقت '
                          'تختاره، بلا عقاب على فوات يوم.',
                      enabled: settings.wirdEnabled,
                      onChanged: (bool value) => unawaited(_apply(
                        settings.copyWith(wirdEnabled: value),
                        enabling: value,
                      )),
                    ),
                    if (settings.wirdEnabled) ...<Widget>[
                      _timeRow(
                        label: 'وقت الورد',
                        time: settings.wirdTime,
                        onTap: _busy
                            ? null
                            : () => unawaited(_pickTime(
                                  settings.wirdTime,
                                  (DayTime picked) =>
                                      settings.copyWith(wirdTime: picked),
                                )),
                      ),
                      _testButton(NotificationCategory.wird),
                    ],
                    _categoryRow(
                      icon: HamishIcon.mushaf,
                      title: 'آية اليوم',
                      explanation: 'آية كاملة من المصحف بسورةها '
                          'ورقمها تصلك كل يوم في وقت تختاره، '
                          'مستقلة عن تذكير الورد اليومي.',
                      enabled: settings.dailyAyahEnabled,
                      onChanged: (bool value) => unawaited(_apply(
                        settings.copyWith(dailyAyahEnabled: value),
                        enabling: value,
                      )),
                    ),
                    if (settings.dailyAyahEnabled) ...<Widget>[
                      _timeRow(
                        label: 'وقت آية اليوم',
                        time: settings.dailyAyahTime,
                        onTap: _busy
                            ? null
                            : () => unawaited(_pickTime(
                                  settings.dailyAyahTime,
                                  (DayTime picked) => settings.copyWith(
                                    dailyAyahTime: picked,
                                  ),
                                )),
                      ),
                      _dailyTestButton(dhikr: false),
                    ],
                    _categoryRow(
                      icon: HamishIcon.lantern,
                      title: 'رمضان: الإفطار والإمساك',
                      explanation: 'تنبيه قبل إفطار المغرب وعنده وقبل '
                          'إمساك الفجر وعنده في أيام رمضان بالتقويم '
                          'الهجري الحسابي، وفي تجربة وضع رمضان إن '
                          'فعّلتها. إعلان بلدك للصيام هو المعتمد، '
                          'وإن فعّلت مواقيت الصلاة عند الوقت نفسه '
                          'لم يتكرر التنبيه في اللحظة نفسها.',
                      enabled: settings.ramadanEnabled,
                      onChanged: (bool value) => unawaited(_apply(
                        settings.copyWith(ramadanEnabled: value),
                        enabling: value,
                      )),
                    ),
                    if (settings.ramadanEnabled) ...<Widget>[
                      _minutesChips(
                        label: 'التنبيه قبل الإفطار',
                        zeroLabel: 'عند المغرب فقط',
                        selectedMinutes: settings.iftarMinutesBefore,
                        onPick: (int minutes) => settings.copyWith(
                          iftarMinutesBefore: minutes,
                        ),
                      ),
                      _minutesChips(
                        label: 'التنبيه قبل الإمساك',
                        zeroLabel: 'عند الفجر فقط',
                        selectedMinutes: settings.imsakMinutesBefore,
                        onPick: (int minutes) => settings.copyWith(
                          imsakMinutesBefore: minutes,
                        ),
                      ),
                      _testButton(NotificationCategory.ramadan),
                    ],
                    _categoryRow(
                      icon: HamishIcon.tasbih,
                      title: 'اهتزاز الإشعارات',
                      explanation: 'يهتز هاتفك اهتزازاً قصيراً '
                          'مع كل إشعار من التطبيق: المواقيت '
                          'والأذكار وذكر كل ٣ دقائق والورد '
                          'ورمضان والمناسبات وانتهاء التركيز. '
                          'أوقفه من هنا متى شئت وتبقى '
                          'الإشعارات تظهر كما هي.',
                      enabled: settings.vibrationEnabled,
                      onChanged: (bool value) =>
                          unawaited(_applyVibration(value)),
                    ),
                    _categoryRow(
                      icon: HamishIcon.star,
                      title: 'المناسبات والتحديثات',
                      explanation: _pushState == PushState.ready
                          ? 'إشعارات تصل هاتفك في المناسبات '
                              'الإسلامية وعند صدور تحديث مهم '
                              'للتطبيق، ولا يطلب إذنها إلا عند '
                              'تفعيلك لها.'
                          : 'إشعارات المناسبات الإسلامية وتحديثات '
                              'التطبيق غير مهيأة في هذه النسخة بعد، '
                              'وتنبيهاتك المحلية تعمل كما هي.',
                      enabled: _pushEnabled,
                      onChanged: _pushState == PushState.ready
                          ? (bool value) => unawaited(_applyPush(value))
                          : null,
                    ),
                    if (_pushState == PushState.ready && _pushEnabled)
                      _testButton(NotificationCategory.occasions),
                    ..._warnings(settings),
                    if (_note != null) ...<Widget>[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _note!,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 1.7,
                            color: AppColors.goldDark,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  /// شرائح دقائق التنبيه قبل موعد رمضاني: صفر يعني عند
  /// الموعد فقط، وتنبيه عند الموعد نفسه دائماً.
  Widget _minutesChips({
    required String label,
    required String zeroLabel,
    required int selectedMinutes,
    required NotificationSettings Function(int minutes) onPick,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final int minutes in <int>[0, 5, 10, 15, 30])
              _choiceChip(
                label: minutes == 0
                    ? zeroLabel
                    : 'قبل ${arabicDigits(minutes)} دقيقة',
                selected: selectedMinutes == minutes,
                onTap: _busy
                    ? null
                    : () => unawaited(_apply(
                          onPick(minutes),
                          enabling: false,
                        )),
              ),
          ],
        ),
      ],
    );
  }

  List<Widget> _warnings(NotificationSettings settings) {
    final NotificationPermissionStatus? status = _status;
    if ((!settings.anyEnabled && !_pushEnabled) || status == null) {
      return const <Widget>[];
    }
    final List<Widget> warnings = <Widget>[];
    if (!status.notificationsGranted) {
      warnings.addAll(<Widget>[
        const SizedBox(height: 12),
        Text(
          'إعداداتك محفوظة ومجدولة، لكن النظام لن يعرض الإشعارات '
          'حتى تسمح بها لهامش المصحف.',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            height: 1.7,
            color: AppColors.clay,
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => unawaited(_service.openNotificationSettings()),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(56, 56),
            foregroundColor: AppColors.mosque,
            side: BorderSide(color: AppColors.mosque, width: 1.4),
            textStyle: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          child: const Text('فتح إعدادات إشعارات التطبيق'),
        ),
      ]);
    }
    final int inexact = _scheduleResult?.inexact ?? 0;
    if (settings.anyEnabled && (!status.exactAlarmsAllowed || inexact > 0)) {
      warnings.addAll(<Widget>[
        const SizedBox(height: 12),
        Text(
          inexact > 0
              ? 'المنبهات الدقيقة غير ممنوحة، فجدولنا '
                  '${arabicDigits(inexact)} تنبيهاً بمنبهات غير دقيقة '
                  'قد يؤخرها النظام دقائق.'
              : 'المنبهات الدقيقة غير ممنوحة، فقد يؤخر النظام '
                  'التنبيهات دقائق عن وقتها.',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            height: 1.7,
            color: AppColors.clay,
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => unawaited(_service.openExactAlarmSettings()),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(56, 56),
            foregroundColor: AppColors.mosque,
            side: BorderSide(color: AppColors.mosque, width: 1.4),
            textStyle: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          child: const Text('فتح إعدادات المنبهات الدقيقة'),
        ),
      ]);
    }
    return warnings;
  }

  Widget _categoryRow({
    required HamishIcon icon,
    required String title,
    required String explanation,
    required bool enabled,
    required ValueChanged<bool>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          HamishIconView(icon: icon, size: 30, color: AppColors.mosque),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  explanation,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    height: 1.6,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  enabled ? 'الحالة: مفعّلة' : 'الحالة: متوقفة',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.goldDark,
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            label: '$title، ${enabled ? 'مفعّلة' : 'متوقفة'}',
            child: SizedBox(
              width: 64,
              height: 56,
              child: Center(
                child: Switch(
                  value: enabled,
                  onChanged: _busy ? null : onChanged,
                  activeThumbColor: AppColors.paper,
                  activeTrackColor: AppColors.mosque,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeRow({
    required String label,
    required DayTime time,
    required VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: '$label، الوقت ${_timeLabel(time)}'
            '${onTap == null ? '، غير متاح الآن' : '، اضغط لتغييره'}',
        onTap: onTap,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.paperWarm,
                border: Border.all(color: AppColors.gold, width: 1.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  Text(
                    _timeLabel(time),
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                  const SizedBox(width: 8),
                  HamishIconView(
                    icon: HamishIcon.chevron,
                    size: 20,
                    color: AppColors.goldDark,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _choiceChip({
    required String label,
    required bool selected,
    required VoidCallback? onTap,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56, minWidth: 88),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.mosque : AppColors.paperWarm,
              border: Border.all(
                color: selected ? AppColors.mosqueDark : AppColors.goldDark,
                width: 1.2,
              ),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (selected) ...<Widget>[
                  HamishIconView(
                    icon: HamishIcon.check,
                    size: 20,
                    color: AppColors.paper,
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? AppColors.paper : AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _testButton(NotificationCategory category) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton(
          onPressed: _busy ? null : () => unawaited(_showTest(category)),
          style: TextButton.styleFrom(
            minimumSize: const Size(56, 56),
            foregroundColor: AppColors.mosque,
            textStyle: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          child: Text('تجربة تنبيه ${category.nameAr}'),
        ),
      ),
    );
  }

  Widget _dailyTestButton({required bool dhikr}) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton(
          onPressed:
              _busy ? null : () => unawaited(_showDailyTest(dhikr: dhikr)),
          style: TextButton.styleFrom(
            minimumSize: const Size(56, 56),
            foregroundColor: AppColors.mosque,
            textStyle: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          child: Text('تجربة تنبيه ${dhikr ? 'ذكر اليوم' : 'آية اليوم'}'),
        ),
      ),
    );
  }
}
