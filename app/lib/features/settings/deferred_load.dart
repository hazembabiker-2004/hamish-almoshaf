import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';

/// تأجيل تحميل قسم إعدادات حتى تستقر حركة فتحه: القسم يبنى
/// عند أول فتحه فقط، وتحميله (قنوات أصلية وحالة جهاز وقراءة
/// محفوظات) ينتظر انتهاء انكشافه الهادئ فلا ينافس الحركة
/// ولا يجمدها، ثم يسير وحده. الإلغاء عند التخلص من القسم
/// قبل أن يبدأ التحميل، فلا عمل لشاشة غادرها المستخدم.
final class DeferredSectionLoad {
  Timer? _timer;

  /// جدولة [load] بعد حركة فتح القسم؛ [mounted] حارس الشاشة.
  void schedule(bool Function() mounted, Future<void> Function() load) {
    _timer?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted()) {
        return;
      }
      _timer = Timer(HamishMotion.afterSection, () {
        if (mounted()) {
          unawaited(load());
        }
      });
    });
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}
