/// وضعية السبحة الكاملة كما يختارها المستخدم ويحفظها: شكل الحلقة
/// وموضع الشاهد وشرابته يتغيران معاً، والانتقال بين وضعيتين
/// تموّج ناعم لا قفزة. السبحة ثابتة في مكانها لا تتبع ميلان
/// الجهاز، فلا قناة حساسات ولا حركة إلا من لمس المستخدم.
enum TasbihPosture {
  /// متدلّية: حلقة بيضاوية طويلة والشاهد أسفلها، الوضع المعتمد.
  hanging,

  /// دائرية: حلقة مستديرة والشاهد أسفلها.
  round,

  /// أفقية واسعة: حلقة عريضة منخفضة والشاهد أسفل وسطها.
  wide,

  /// معلّقة من الأعلى: الشاهد وشرابته فوق الحلقة كأنها بيد صاحبها.
  suspended,

  /// مائلة: الحلقة مائلة على جنبها والشرابة تتدلى عمودياً منها.
  tilted,

  /// قلبية: الحلقة على هيئة قلب، فصّاه في الأعلى وطرفه في
  /// الأسفل يتدلى منه الشاهد.
  heart,

  /// لانهائية: الحلقة على هيئة علامة اللانهاية بحلقتين
  /// متقاطعتين في الوسط والشاهد يتدلى بينهما.
  infinity,

  /// شاهد جانبي: حلقة مستديرة والشاهد بجانبها يميناً وشرابته
  /// تتدلى منه عمودياً كما في اليد.
  sideShahid,
}

/// أسماء الوضعيات المكتوبة بجانب أزرار اختيارها.
extension TasbihPostureLabel on TasbihPosture {
  String get label => switch (this) {
        TasbihPosture.hanging => 'متدلّية',
        TasbihPosture.round => 'دائرية',
        TasbihPosture.wide => 'أفقية واسعة',
        TasbihPosture.suspended => 'معلّقة من الأعلى',
        TasbihPosture.tilted => 'مائلة',
        TasbihPosture.heart => 'قلبية',
        TasbihPosture.infinity => 'لانهائية',
        TasbihPosture.sideShahid => 'شاهد جانبي',
      };
}

/// شكل الخرزة الواحدة، يختاره المستخدم ويحفظه.
enum TasbihBeadShape {
  /// كروية مجسّمة، الشكل المعتمد.
  round,

  /// بيضاوية ممتدة على اتجاه الخيط.
  oval,

  /// مضلّعة بوجوه مقطوعة تلمع مع الدوران.
  faceted,

  /// مسطّحة كقرص عريض بحافة واضحة.
  disc,
}

/// أسماء أشكال الخرز المكتوبة بجانب أزرار اختيارها.
extension TasbihBeadShapeLabel on TasbihBeadShape {
  String get label => switch (this) {
        TasbihBeadShape.round => 'كروي',
        TasbihBeadShape.oval => 'بيضاوي',
        TasbihBeadShape.faceted => 'مضلّع',
        TasbihBeadShape.disc => 'مسطّح',
      };
}

/// اتجاه دوران السبحة عند النقر وزر العدّ: الخرزة التالية تأتي
/// من اليمين أو من اليسار كما يرتاح المستخدم. السحب بإصبعه
/// يبقى طبيعياً في الاتجاهين ويعدّ ما يتجاوزه.
enum TasbihDirection {
  /// الخرز يتقدم يميناً.
  right,

  /// الخرز يتقدم يساراً.
  left,
}

/// أسماء اتجاهي الدوران وإشارة كل منهما في زاوية الدوران.
extension TasbihDirectionStyle on TasbihDirection {
  String get label => switch (this) {
        TasbihDirection.right => 'يميناً',
        TasbihDirection.left => 'يساراً',
      };

  /// إشارة خطوة العدّ الواحدة في زاوية دوران الحلقة.
  double get sign => this == TasbihDirection.right ? 1 : -1;
}
