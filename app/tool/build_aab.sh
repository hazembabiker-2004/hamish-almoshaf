#!/usr/bin/env bash
# بناء AAB الإصدار الرسمي «هامش المصحف» وقياس حجم تنزيل كل جهاز.
#
#   tool/build_aab.sh            # بناء + قياس (debug إن غاب المفتاح)
#   HAMISH_REQUIRE_RELEASE_SIGNING=1 tool/build_aab.sh
#                                # بناء النشر: يفشل مغلقاً بلا مفتاح رفع
#
# التوقيع من key.properties خارج Git (HAMISH_KEY_PROPERTIES أو
# android/key.properties المستثنى؛ المثال android/key.properties.example
# والشرح play/12-aab-signing-and-size.md). بلا مفتاح يوقّع Gradle
# بمفتاح debug مع تحذير، والناتج للقياس والتجربة فقط لا للنشر.
# بعد البناء يقاس حجم التنزيل لكل جهاز بـbundletool
# (tool/build_aab_manual.py --measure) مقابل هدف 24,000,000
# وسقف 25,000,000 بايت، ويفشل السكربت إن تجاوز السقف.
set -euo pipefail

cd "$(dirname "$0")/.."
# بيئة البناء الرسمية المحلية إن وجدت (Flutter/JDK/Android SDK).
# shellcheck disable=SC1091
[ -f tool/env.sh ] && . tool/env.sh

if [ "${HAMISH_REQUIRE_RELEASE_SIGNING:-}" = "1" ] \
    && [ -z "${HAMISH_KEY_PROPERTIES:-}" ] \
    && [ ! -f android/key.properties ]; then
    echo "HAMISH_REQUIRE_RELEASE_SIGNING=1 ولا يوجد key.properties؛ أوقف قبل البناء" >&2
    exit 1
fi

flutter build appbundle --release "$@"

AAB="build/app/outputs/bundle/release/app-release.aab"
[ -f "$AAB" ] || { echo "لم يوجد ناتج AAB المتوقع: $AAB" >&2; exit 1; }

python3 tool/build_aab_manual.py --measure "$AAB"
