#!/usr/bin/env python3
"""تجهيز أصول هامش المصحف الثنائية من مصادرها الرسمية.

الخطوط لا تدخل المستودع العام كملفات ثنائية عبر دفع اللقطات النصي،
فيجلبها هذا السكربت من مستودع google/fonts الرسمي (ترخيص OFL 1.1،
ونصوصه في assets/licenses) ويقصّها على النطاقات العربية اللازمة
داخل ميزانية الحجم، ثم يرسم أيقونات المشغّل (نجمة الهامش الثمانية).

الاستعمال:  python3 tool/bootstrap_assets.py
يتطلب:     pip install fonttools pillow
"""

from __future__ import annotations

import io
import math
import sys
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FONTS_DIR = ROOT / "assets" / "fonts"
RES_DIR = ROOT / "android" / "app" / "src" / "main" / "res"

BASE = "https://raw.githubusercontent.com/google/fonts/main/ofl"
# (اسم الملف المحلي، المسار في مستودع google/fonts، نطاقات القص)
# ملاحظة حجم 2026-12-28: جُرّب قصّ أضيق (0600-06FF فقط) فوفّر نحو
# 61.5KB مضغوطاً، لكنه غيّر تشكيل بعض النصوص ففشلت 7 لقطات ذهبية
# بفروق 0.02-0.8%، فأُبقي القصّ الأصلي كما هو؛ هدف 24.0MB تحقق
# بتقليص R8 وأيقونة WebP دون مساس بالخطوط المعتمدة بصرياً.
ARABIC = "U+0600-06FF,U+0750-077F,U+08A0-08FF,U+FB50-FDFF,U+FE70-FEFF"
DIGITS = "U+0030-0039,U+0660-0669,U+06F0-06F9"
PUNCT = "U+0020-002F,U+003A-0040,U+00AB,U+00BB,U+060C,U+061B,U+061F,U+0640"
FONTS = [
    ("Amiri-Regular.ttf", "amiri/Amiri-Regular.ttf", f"{ARABIC},{DIGITS},{PUNCT}"),
    ("Amiri-Bold.ttf", "amiri/Amiri-Bold.ttf", f"{ARABIC},{DIGITS},{PUNCT}"),
    (
        "IBMPlexSansArabic-Regular.ttf",
        "ibmplexsansarabic/IBMPlexSansArabic-Regular.ttf",
        f"{ARABIC},{DIGITS},{PUNCT}",
    ),
    (
        "IBMPlexSansArabic-Medium.ttf",
        "ibmplexsansarabic/IBMPlexSansArabic-Medium.ttf",
        f"{ARABIC},{DIGITS},{PUNCT}",
    ),
    (
        "IBMPlexSansArabic-SemiBold.ttf",
        "ibmplexsansarabic/IBMPlexSansArabic-SemiBold.ttf",
        f"{ARABIC},{DIGITS},{PUNCT}",
    ),
    (
        "IBMPlexSansArabic-Bold.ttf",
        "ibmplexsansarabic/IBMPlexSansArabic-Bold.ttf",
        f"{ARABIC},{DIGITS},{PUNCT}",
    ),
    ("ArefRuqaa-Bold.ttf", "arefruqaa/ArefRuqaa-Bold.ttf", f"{ARABIC},{DIGITS}"),
    # خطا الودجتات مثل صور حازم (OFL): تجوال يجلب هنا،
    # والقاهرة العريض ملف ثابت مثبّت في المستودع
    # (assets/fonts/Cairo-ExtraBold.ttf) لأنه خط متغير
    # الأصل ثبّت وزنه 800 مرة واحدة.
    ("Tajawal-Bold.ttf", "tajawal/Tajawal-Bold.ttf", f"{ARABIC},{DIGITS},{PUNCT}"),
]

# أيقونات المشغّل: الحجم لكل كثافة شاشة.
ICON_SIZES = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}
PAPER = (255, 253, 244, 255)
MOSQUE = (23, 87, 58, 255)
GOLD = (176, 138, 60, 255)


def fetch_fonts() -> None:
    try:
        from fontTools import subset
        from fontTools.ttLib import TTFont
    except ImportError:
        sys.exit("ثبّت fonttools أولاً: pip install fonttools pillow")
    FONTS_DIR.mkdir(parents=True, exist_ok=True)
    total = 0
    for local_name, remote_path, unicodes in FONTS:
        url = f"{BASE}/{remote_path}"
        print(f"جلب {local_name} من {url}")
        for attempt in range(5):
            try:
                with urllib.request.urlopen(url, timeout=60) as response:
                    data = response.read()
                break
            except Exception:
                if attempt == 4:
                    raise
                time.sleep(5 * (attempt + 1))
        font = TTFont(io.BytesIO(data))
        options = subset.Options(
            flavor=None,
            layout_features="*",
            name_IDs="*",
            notdef_outline=True,
            recalc_bounds=True,
            drop_tables=["DSIG"],
        )
        subsetter = subset.Subsetter(options=options)
        subsetter.populate(unicodes=subset.parse_unicodes(unicodes))
        subsetter.subset(font)
        out = FONTS_DIR / local_name
        font.save(out)
        size = out.stat().st_size
        total += size
        print(f"  -> {out.relative_to(ROOT)} ({size} بايت)")
    print(f"مجموع الخطوط المقصوصة: {total} بايت (الميزانية 900000)")


def star_points(cx: float, cy: float, outer: float, inner: float) -> list:
    points = []
    for i in range(16):
        radius = outer if i % 2 == 0 else inner
        angle = math.pi / 8 * i - math.pi / 2
        points.append((cx + radius * math.cos(angle), cy + radius * math.sin(angle)))
    return points


def make_icons() -> None:
    try:
        from PIL import Image, ImageDraw
    except ImportError:
        sys.exit("ثبّت pillow أولاً: pip install fonttools pillow")
    for folder, size in ICON_SIZES.items():
        scale = 4  # رسم مكبّر ثم تصغير لحواف ناعمة
        big = size * scale
        image = Image.new("RGBA", (big, big), PAPER)
        draw = ImageDraw.Draw(image)
        cx = cy = big / 2
        draw.polygon(star_points(cx, cy, big * 0.42, big * 0.30), fill=MOSQUE)
        draw.polygon(star_points(cx, cy, big * 0.30, big * 0.21), fill=GOLD)
        r = big * 0.10
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=PAPER)
        image = image.resize((size, size), Image.LANCZOS)
        out_dir = RES_DIR / folder
        out_dir.mkdir(parents=True, exist_ok=True)
        # WebP كما في tool/build_icon.py (الأيقونة المعتمدة) حتى لا
        # يتكرر مورد ic_launcher بصيغتين؛ build_icon.py هو مولّد
        # الأيقونة الرسمي وهذه أيقونة احتياطية عند غيابه فقط.
        out = out_dir / "ic_launcher.webp"
        if out.exists():
            print(f"أيقونة رسمية موجودة تبقى كما هي {out.relative_to(ROOT)}")
            continue
        image.save(out, "WEBP", quality=95, method=6)
        stale_png = out_dir / "ic_launcher.png"
        if stale_png.exists():
            stale_png.unlink()
        print(f"أيقونة {out.relative_to(ROOT)} ({size}x{size})")


def main() -> None:
    fetch_fonts()
    make_icons()
    print("اكتمل تجهيز الأصول. غلاف Gradle يولّد بـ: flutter create --platforms=android .")
    print("صور الاختبارات الذهبية تولّد بـ: flutter test --update-goldens")


if __name__ == "__main__":
    main()
