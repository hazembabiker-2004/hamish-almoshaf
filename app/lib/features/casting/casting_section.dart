/// قسم الأجهزة والمزامنة في إعدادات «هامش المصحف»: الواجهة
/// الحية على شبكة الواي فاي لتلفاز أو هاتف آخر، واكتشاف
/// أجهزة الشبكة، والسماعات وأزرار تحكمها.
///
/// بصدق في الواجهة نفسها لا في التوثيق وحده: البث واجهة
/// متصفح حية كاملة على الشبكة نفسها مع بث صوت المقطع
/// إليها ودفع DLNA لمن يعلنه، وليس Chromecast ولا
/// AirPlay ولا مرآة شاشة. الاقتران بالسماعات وتبديلها
/// من إعدادات بلوتوث النظام. أزرار المشغل هنا حقيقية على
/// المشغل الواحد، وهي نفسها ما تفعله أزرار السماعة عبر
/// جلسة وسائط أندرويد.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/casting/casting_controller.dart';
import 'package:hamish_almushaf/core/casting/casting_models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/casting/live_content.dart';

/// قسم الأجهزة والمزامنة داخل الإعدادات، يبنى كسولاً عند
/// أول فتحه كسائر أقسامها فلا خادم ولا اكتشاف قبل طلبه.
class CastingSection extends StatefulWidget {
  const CastingSection({super.key, this.controller});

  /// متحكم الأجهزة؛ بلا تمرير نسخة التطبيق الوحيدة،
  /// ويمرر في الاختبارات ببدائل محاكاة.
  final CastingController? controller;

  @override
  State<CastingSection> createState() => _CastingSectionState();
}

class _CastingSectionState extends State<CastingSection> {
  late final CastingController _controller =
      widget.controller ?? CastingController.instance;

  /// محتوى الواجهة الحية من مصادر التطبيق الحقيقية؛
  /// ينشأ مرة ويعيش مع نسخة المتحكم الوحيدة.
  static CastingLiveContent? _liveContent;

  Timer? _headphonesTimer;
  final Map<String, double> _dlnaVolumes = <String, double>{};

  /// رابط الفتح لا يعرض عنوان الشبكة أبداً افتراضياً؛
  /// رمز الاقتران والاسم البسيط وحدهما، والرابط يظهر
  /// فقط إن طلب المستخدم كتابته على تلفاز لا نسخ له.
  bool _showLink = false;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      final CastingLiveContent content = _liveContent ??= CastingLiveContent();
      _controller.attachContent(
        provider: content.build,
        catalogControl: content.handleCommand,
      );
    }
    _controller.addListener(_onChanged);
    _controller.ensureListening();
    unawaited(_controller.refreshHeadphones());
    // حالة السماعة ومخرج الصوت تتجدد ما دام القسم مفتوحاً،
    // فاتصال سماعة أو فصلها يظهر بلا ضغط تحديث.
    _headphonesTimer = Timer.periodic(
      const Duration(seconds: 5),
      (Timer _) => unawaited(_controller.refreshHeadphones()),
    );
  }

  @override
  void dispose() {
    _headphonesTimer?.cancel();
    _controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _copyUrl(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('نسخ رابط الواجهة الحية')),
    );
  }

  String _formatDuration(Duration value) {
    final int totalSeconds = value.inSeconds;
    final int minutes = totalSeconds ~/ 60;
    final int seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _intro(),
        const SizedBox(height: 12),
        _broadcastCard(),
        const SizedBox(height: 12),
        _devicesCard(),
        const SizedBox(height: 12),
        _headphonesCard(),
        const SizedBox(height: 12),
        _limitsCard(),
      ],
    );
  }

  Widget _intro() {
    return Text(
      'اعرض هامش المصحف كاملاً حياً على تلفاز بيتك أو هاتف '
      'آخر على شبكة الواي فاي نفسها بكل صفحاته وهويته: '
      'اليوم والمصحف والقراء والأذكار وحصن المسلم والمواقيت '
      'والقبلة والمحاضرات وأسماء الله والورد والختمة '
      'والإعدادات عرضاً، بصوت يصل الشاشة وتحكم راجع منها، '
      'واكتشف أجهزة شبكتك وسماعاتك.',
      style: TextStyle(
        fontFamily: 'IBMPlexSansArabic',
        fontSize: 15,
        height: 1.7,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
    );
  }

  Widget _card({required String title, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.mosqueDark,
              ),
            ),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  Widget _bodyText(String text) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: 'IBMPlexSansArabic',
        fontSize: 15,
        height: 1.7,
        color: AppColors.ink,
      ),
    );
  }

  Widget _primaryButton({
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.mosque,
          foregroundColor: AppColors.paper,
          textStyle: const TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        icon: Icon(icon),
        label: Text(label),
      ),
    );
  }

  Widget _secondaryButton({
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.mosqueDark,
          side: BorderSide(color: AppColors.goldDark),
          textStyle: const TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        icon: Icon(icon),
        label: Text(label),
      ),
    );
  }

  Widget _broadcastCard() {
    final CastingLiveState live = _controller.liveState;
    final bool broadcasting = _controller.isBroadcasting;
    return _card(
      title: 'الواجهة الحية الكاملة على التلفاز وهاتف آخر',
      children: <Widget>[
        _bodyText(
          broadcasting
              ? 'الواجهة الحية تعمل الآن على شبكتك. اكتب رمز '
                  'الاقتران في متصفح التلفاز أو هاتف آخر على الواي فاي '
                  'نفسه، فتظهر الصفحات كلها كبيرة بأبوابها '
                  'السفلية وتتزامن لحظة بلحظة، واضغط «الصوت على '
                  'هذه الشاشة» هناك '
                  'ليصلها صوت التلاوة أو المحاضرة، وأزرارها '
                  'تتحكم بالهاتف من هناك.'
              : 'شغل الواجهة الحية، ثم اكتب رمز اقترانها في متصفح '
                  'التلفاز أو هاتف آخر على شبكة الواي فاي نفسها، '
                  'فتظهر كل صفحات التطبيق كبيرة متزامنة بهوية '
                  'الهامش وأبوابه، مع صوت '
                  'يصل الشاشة وتحكم راجع منها.',
        ),
        const SizedBox(height: 10),
        _bodyText(
          'الآن: ${live.surahAyahLabel}'
          '${live.reciterName.isEmpty ? '' : ' بصوت ${live.reciterName}'}'
          ' — ${live.statusLabel}'
          '${live.duration > Duration.zero ? ' — ${_formatDuration(live.position)} من ${_formatDuration(live.duration)}' : ''}',
        ),
        if (_controller.serverError != null) ...<Widget>[
          const SizedBox(height: 8),
          _bodyText(_controller.serverError!),
        ],
        const SizedBox(height: 12),
        if (!broadcasting)
          _primaryButton(
            label: _controller.isStarting
                ? 'جارٍ بدء الواجهة الحية…'
                : 'شغل الواجهة الحية',
            icon: Icons.cast_outlined,
            onPressed: _controller.isStarting
                ? null
                : () => unawaited(_controller.startBroadcast()),
          )
        else ...<Widget>[
          // البطل هنا رمز الاقتران وحده باسم بسيط، بلا
          // عنوان شبكة ظاهر؛ الرابط ينسخ بلا عرضه.
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            decoration: BoxDecoration(
              color: AppColors.paperWarm,
              border: Border.all(color: AppColors.gold, width: 2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: <Widget>[
                _bodyText('شاشة هامش المصحف في بيتك'),
                const SizedBox(height: 4),
                Semantics(
                  label: 'رمز الاقتران ${_controller.pairingCode}',
                  child: Text(
                    _controller.pairingCode,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 34,
                      letterSpacing: 6,
                      fontWeight: FontWeight.w800,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                ),
                _bodyText(
                  'اكتب هذا الرمز في متصفح التلفاز أو هاتف آخر '
                  'على الواي فاي نفسه، أو انسخ رابط الفتح '
                  'وأرسله للجهاز الآخر.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _bodyText(
            _controller.viewers == 0
                ? 'لا شاشة تعرض الواجهة الحية بعد.'
                : 'شاشات تعرض الواجهة الحية الآن: '
                    '${_controller.viewers}',
          ),
          if (live.repeatTrack || live.sleepEndsAtMs > 0) ...<Widget>[
            const SizedBox(height: 4),
            _bodyText(
              <String>[
                if (live.repeatTrack) 'تكرار المقطع الحالي مضبوط',
                if (live.sleepEndsAtMs > 0) 'مؤقت النوم مضبوط',
              ].join(' · '),
            ),
          ],
          const SizedBox(height: 10),
          if (_controller.urls.isNotEmpty)
            _primaryButton(
              label: 'انسخ رابط الفتح',
              icon: Icons.copy_outlined,
              onPressed: () => unawaited(_copyUrl(_controller.urls.first)),
            ),
          const SizedBox(height: 8),
          _secondaryButton(
            label: _showLink
                ? 'أخف رابط الفتح'
                : 'أحتاج كتابة الرابط على التلفاز بنفسي',
            icon: Icons.tv_outlined,
            onPressed: () => setState(() => _showLink = !_showLink),
          ),
          if (_showLink) ...<Widget>[
            const SizedBox(height: 8),
            _bodyText(
              'اكتب هذا الرابط مرة واحدة في متصفح التلفاز، '
              'ثم احفظه في مفضلاته فلا تعيد كتابته:',
            ),
            const SizedBox(height: 6),
            for (final String url in _controller.urls) ...<Widget>[
              SelectableText(
                url,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mosqueDark,
                ),
              ),
              const SizedBox(height: 6),
            ],
          ],
          const SizedBox(height: 12),
          _bodyText('القسم المعروض على الشاشات الآن: '
              '${_controller.sharedState.section.labelAr} — بدله '
              'من هنا أو من الشاشة نفسها فيتزامن الجميع.'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final CastingSectionKind section
                  in CastingSectionKind.values)
                ChoiceChip(
                  label: Text(section.labelAr),
                  selected: _controller.sharedState.section == section,
                  onSelected: (bool _) => _controller.openSection(section),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _secondaryButton(
            label: 'أوقف الواجهة الحية',
            icon: Icons.cast_connected_outlined,
            onPressed: () => unawaited(_controller.stopBroadcast()),
          ),
        ],
      ],
    );
  }

  Widget _devicesCard() {
    final List<DiscoveredDevice> devices = _controller.devices;
    return _card(
      title: 'أجهزة شبكتك',
      children: <Widget>[
        _bodyText(
          'ابحث عن التلفازات والسماعات والأجهزة المعلنة على '
          'شبكة الواي فاي نفسها الآن.',
        ),
        const SizedBox(height: 12),
        _primaryButton(
          label: _controller.isDiscovering
              ? 'جارٍ البحث في شبكتك…'
              : 'ابحث عن أجهزة شبكتي',
          icon: Icons.wifi_find_outlined,
          onPressed: _controller.isDiscovering
              ? null
              : () => unawaited(_controller.discoverDevices()),
        ),
        if (_controller.discoveryNote != null) ...<Widget>[
          const SizedBox(height: 10),
          _bodyText(_controller.discoveryNote!),
        ],
        if (_controller.dlnaMessage != null) ...<Widget>[
          const SizedBox(height: 10),
          _bodyText(_controller.dlnaMessage!),
        ],
        for (final DiscoveredDevice device in devices) ...<Widget>[
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                _deviceIcon(device.kind),
                size: 30,
                color: AppColors.mosque,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      device.name,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    // اسم الجهاز ونوعه وحدهما؛ عنوان الشبكة
                    // لا يعرض للمستخدم.
                    _bodyText(
                      '${device.kind.label}'
                      '${device.supportsDlna ? ' — يقبل DLNA' : ''}',
                    ),
                    if (device.supportsDlna) ...<Widget>[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          _primaryButton(
                            label: _controller.isDlnaBusy
                                ? 'جارٍ الدفع…'
                                : 'ادفع الصوت إليه DLNA',
                            icon: Icons.speaker_outlined,
                            onPressed: _controller.isDlnaBusy
                                ? null
                                : () => unawaited(
                                      _controller.pushToDlna(device),
                                    ),
                          ),
                          _secondaryButton(
                            label: 'إيقاف مؤقت عنده',
                            icon: Icons.pause_outlined,
                            onPressed: _controller.isDlnaBusy
                                ? null
                                : () => unawaited(_controller.dlnaControl(
                                      device,
                                      'pause',
                                    )),
                          ),
                          _secondaryButton(
                            label: 'تشغيل عنده',
                            icon: Icons.play_arrow_outlined,
                            onPressed: _controller.isDlnaBusy
                                ? null
                                : () => unawaited(_controller.dlnaControl(
                                      device,
                                      'play',
                                    )),
                          ),
                          _secondaryButton(
                            label: 'زامن موضعه مع الهاتف',
                            icon: Icons.sync_outlined,
                            onPressed: _controller.isDlnaBusy
                                ? null
                                : () => unawaited(_controller.dlnaControl(
                                      device,
                                      'seek',
                                    )),
                          ),
                          _secondaryButton(
                            label: 'أوقف الصوت عنده',
                            icon: Icons.stop_outlined,
                            onPressed: _controller.isDlnaBusy
                                ? null
                                : () => unawaited(_controller.dlnaControl(
                                      device,
                                      'stop',
                                    )),
                          ),
                        ],
                      ),
                      if (device.renderingControlUrl != null) ...<Widget>[
                        const SizedBox(height: 6),
                        _bodyText('حجم صوت هذا الجهاز عبر DLNA:'),
                        Semantics(
                          label: 'حجم صوت جهاز DLNA',
                          child: Slider(
                            activeColor: AppColors.mosque,
                            thumbColor: AppColors.goldDark,
                            inactiveColor: AppColors.mist,
                            value: _dlnaVolumes[device.address] ?? 0.5,
                            onChanged: (double value) => setState(
                              () => _dlnaVolumes[device.address] = value,
                            ),
                            onChangeEnd: (double value) => unawaited(
                              _controller.dlnaControl(
                                device,
                                'volume',
                                volume: value,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  IconData _deviceIcon(DiscoveredDeviceKind kind) {
    return switch (kind) {
      DiscoveredDeviceKind.television => Icons.tv_outlined,
      DiscoveredDeviceKind.speaker => Icons.speaker_outlined,
      DiscoveredDeviceKind.webDevice => Icons.language_outlined,
      DiscoveredDeviceKind.unknown => Icons.devices_outlined,
    };
  }

  Widget _headphonesCard() {
    final HeadphoneStatus? status = _controller.headphoneStatus;
    final CastingLiveState live = _controller.liveState;
    return _card(
      title: 'السماعات والتحكم بالتلاوة',
      children: <Widget>[
        if (status == null)
          _bodyText('جارٍ قراءة حالة السماعات…')
        else ...<Widget>[
          _bodyText(
            status.headline +
                (status.kindLabel.isEmpty ? '' : ' — ${status.kindLabel}') +
                (status.batteryPercent == null
                    ? ''
                    : ' — البطارية ${status.batteryPercent}٪'),
          ),
          if (status.note.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            _bodyText(status.note),
          ],
          if (status.bridgeAvailable &&
              status.volumeFraction != null) ...<Widget>[
            const SizedBox(height: 8),
            _bodyText(
              'حجم صوت الوسائط الآن: '
              '${(status.volumeFraction! * 100).round()}٪'
              '${status.muted ? ' — مكتوم' : ''}',
            ),
            Semantics(
              label: 'حجم صوت الوسائط',
              child: Slider(
                activeColor: AppColors.mosque,
                thumbColor: AppColors.goldDark,
                inactiveColor: AppColors.mist,
                value: status.volumeFraction!,
                onChanged: (double value) =>
                    unawaited(_controller.setVolume(value)),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _secondaryButton(
                  label: 'اخفض الصوت',
                  icon: Icons.volume_down_outlined,
                  onPressed: () => unawaited(_controller.adjustVolume(-1)),
                ),
                _secondaryButton(
                  label: 'ارفع الصوت',
                  icon: Icons.volume_up_outlined,
                  onPressed: () => unawaited(_controller.adjustVolume(1)),
                ),
              ],
            ),
          ],
          if (status.bridgeAvailable) ...<Widget>[
            const SizedBox(height: 10),
            _secondaryButton(
              label: 'إعدادات بلوتوث للاقتران والتبديل',
              icon: Icons.bluetooth_outlined,
              onPressed: () => unawaited(_controller.openBluetoothSettings()),
            ),
          ],
        ],
        const SizedBox(height: 12),
        _bodyText(
          'أزرار التلاوة هنا تعمل على المشغل نفسه الذي تسمعه '
          'في سماعتك، وأزرار سماعتك نفسها (كضغطة إيربودز) '
          'تصل إلى التلاوة عبر أندرويد أصلاً.',
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            _secondaryButton(
              label: 'السابق',
              icon: Icons.skip_previous_outlined,
              onPressed: () =>
                  unawaited(_controller.control(CastingAction.previous)),
            ),
            _secondaryButton(
              label: 'رجوع ١٠ ثوانٍ',
              icon: Icons.replay_10_outlined,
              onPressed: () =>
                  unawaited(_controller.control(CastingAction.seekBack)),
            ),
            _primaryButton(
              label: live.isPlaying ? 'إيقاف مؤقت' : 'تشغيل',
              icon: live.isPlaying
                  ? Icons.pause_outlined
                  : Icons.play_arrow_outlined,
              onPressed: () => unawaited(
                _controller.control(CastingAction.togglePlayPause),
              ),
            ),
            _secondaryButton(
              label: 'تقدم ١٠ ثوانٍ',
              icon: Icons.forward_10_outlined,
              onPressed: () =>
                  unawaited(_controller.control(CastingAction.seekForward)),
            ),
            _secondaryButton(
              label: 'التالي',
              icon: Icons.skip_next_outlined,
              onPressed: () =>
                  unawaited(_controller.control(CastingAction.next)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _secondaryButton(
          label: 'حدث حالة السماعات',
          icon: Icons.headphones_outlined,
          onPressed: _controller.isHeadphonesLoading
              ? null
              : () => unawaited(_controller.refreshHeadphones()),
        ),
      ],
    );
  }

  Widget _limitsCard() {
    return _card(
      title: 'حدود صادقة تعرفها قبل أن تبدأ',
      children: <Widget>[
        _bodyText(
          'الواجهة الحية صفحة متصفح كاملة على شبكة الواي فاي '
          'نفسها يبث الهاتف صوت مقطعها إليها، وجهاز DLNA '
          'يعلن استقبال الوسائط يدفع الصوت إليه مباشرة. '
          'ليست Chromecast ولا AirPlay ولا مرآة لشاشة '
          'الهاتف؛ فتلك تحتاج حزم أصحابها ولا يدعيها '
          'التطبيق، وجهاز لا متصفح له ولا DLNA لا تصله '
          'الواجهة. صوت الشاشة يحتاج ضغطة عليها أول مرة '
          'بسبب منع المتصفحات الصوت التلقائي، وقد تسمعه من '
          'الهاتف والشاشة معاً فاخفض صوت أحدهما. فيديو '
          'المحاضرات يعرض بمشغل يوتيوب الرسمي من الشاشة '
          'نفسها عند ضغطه، لا يبث من الهاتف. تقف الواجهة '
          'بإيقافها هنا أو بإغلاق التطبيق، وابق التطبيق '
          'مفتوحاً أو التلاوة عاملة حتى لا يقتله أندرويد في '
          'الخلفية. اقتران السماعات وتبديلها وبطارية '
          'إيربودز بيد إعدادات بلوتوث النظام، لا بيد '
          'التطبيق.',
        ),
      ],
    );
  }
}
