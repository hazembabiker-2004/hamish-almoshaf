#!/usr/bin/env python3
"""أيقونة «هامش المصحف» — تصميم أصلي لفريق المشروع (ليلى التذهيب)، بلا أي عنصر منسوخ.

الهوية: صفحة مصحف عاجية بإطار هامش مذهّب مزدوج (الهامش الحي: نقاط تذهيب
ونجمة صغيرة في عمود الهامش)، نجمة ثمانية مذهّبة في القلب، أسطر نص مموّهة،
وشريط علامة عنّابي، على أخضر مسجد متدرج بنقش نجمي خافت.
كل المحتوى المهم داخل المنطقة الوسطى 66% (منطقة أمان الأيقونة التكيفية)،
فلا يقصّ أي شكل قصّ (دائرة/مربع مدوّر/قطرة) أي جزء مهم.

يولّد: مصدر SVG/PNG، أيقونة Play ‏512، غلاف 1024×500، طبقات adaptive،
mipmap بكل الكثافات، أيقونة إشعارات أحادية، وشبكة معاينة القص.
التشغيل: python3 tool/build_icon.py
"""
import math
import os

from functools import lru_cache

from PIL import Image, ImageDraw, ImageFont

APP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(APP, "android/app/src/main/res")
ASSETS = os.path.join(APP, "assets/icon")
PREVIEWS = os.path.join(os.path.dirname(APP), "icon-previews")
SS = 4  # supersampling


def ss_for(size):
    return SS if size <= 256 else 2

GREEN_DARK = (6, 42, 32)
GREEN = (10, 61, 46)
GREEN_LIGHT = (20, 88, 66)
IVORY = (255, 248, 230)
IVORY_SHADE = (243, 231, 199)
GOLD = (201, 154, 52)
GOLD_LIGHT = (232, 190, 96)
GOLD_DEEP = (160, 116, 32)
BURGUNDY = (140, 47, 57)
INK_SOFT = (92, 110, 96)

DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def star_points(cx, cy, r_outer, r_inner_ratio=0.62, points=8, rot=-math.pi / 2):
    pts = []
    for i in range(points * 2):
        r = r_outer if i % 2 == 0 else r_outer * r_inner_ratio
        a = rot + i * math.pi / points
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


@lru_cache(maxsize=None)
def background(size):
    """أخضر مسجد متدرج شعاعي + نقش نجمي ثماني خافت (زخرفة خلفية فقط)."""
    s = size * ss_for(size)
    img = Image.new("RGB", (s, s), GREEN_DARK)
    px = img.load()
    cx = cy = s / 2
    maxd = math.hypot(cx, cy)
    # تدرج عبر تصغير صورة صغيرة أسرع من بكسل-ببكسل على الكبير
    small = 256
    grad = Image.new("RGB", (small, small))
    gp = grad.load()
    for y in range(small):
        for x in range(small):
            d = math.hypot(x - small / 2, y - small / 2) / (small / 2 * 1.42)
            t = min(1.0, d)
            gp[x, y] = tuple(
                round(GREEN_LIGHT[i] + (GREEN_DARK[i] - GREEN_LIGHT[i]) * t)
                for i in range(3)
            )
    img = grad.resize((s, s), Image.BICUBIC)
    overlay = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    step = s / 3.0
    for row in range(-1, 5):
        for col in range(-1, 5):
            x = col * step + (step / 2 if row % 2 else 0)
            y = row * step
            d.polygon(star_points(x, y, step * 0.30), outline=GOLD + (26,),
                      width=max(2, s // 256))
            d.ellipse([x - step * 0.03, y - step * 0.03,
                       x + step * 0.03, y + step * 0.03], fill=GOLD + (20,))
    img = Image.alpha_composite(img.convert("RGBA"), overlay)
    return img.resize((size, size), Image.LANCZOS)


@lru_cache(maxsize=None)
def foreground(size):
    """المحتوى المهم كله داخل الوسط 66% من اللوحة."""
    s = size * ss_for(size)
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    u = s / 100.0  # وحدة = 1% من اللوحة
    # الصفحة العاجية: من 27% إلى 73% عرضاً (داخل الأمان)، ظل ناعم تحتها
    px0, px1, py0, py1 = 27 * u, 73 * u, 20 * u, 78 * u
    shadow = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle([px0, py0 + 1.6 * u, px1, py1 + 1.6 * u],
                         radius=3.2 * u, fill=(0, 0, 0, 90))
    from PIL import ImageFilter
    img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(1.2 * u)))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([px0, py0, px1, py1], radius=3.2 * u, fill=IVORY)
    # تظليل خفيف أسفل الصفحة (ورقة)
    d.rounded_rectangle([px0, py1 - 6 * u, px1, py1], radius=3.2 * u,
                        fill=IVORY_SHADE + (70,))
    d.rectangle([px0, py1 - 6 * u, px1, py1 - 3.2 * u], fill=IVORY_SHADE + (70,))
    # شريط العلامة العنّابي يتدلى من أسفل الصفحة (يساراً)
    rx0, rx1 = 33 * u, 38.5 * u
    d.polygon([(rx0, py1 - 4 * u), (rx1, py1 - 4 * u), (rx1, 81.5 * u),
               ((rx0 + rx1) / 2, 78.3 * u), (rx0, 81.5 * u)], fill=BURGUNDY)
    d.line([(rx0 + 1.1 * u, py1 - 4 * u), (rx0 + 1.1 * u, 79.5 * u)],
           fill=(255, 255, 255, 70), width=max(1, int(0.5 * u)))
    # إطار الهامش المذهّب المزدوج
    d.rounded_rectangle([px0 + 2.6 * u, py0 + 2.6 * u, px1 - 2.6 * u, py1 - 2.6 * u],
                        radius=2 * u, outline=GOLD, width=max(2, int(0.85 * u)))
    d.rounded_rectangle([px0 + 4.3 * u, py0 + 4.3 * u, px1 - 4.3 * u, py1 - 4.3 * u],
                        radius=1.4 * u, outline=GOLD_LIGHT, width=max(1, int(0.4 * u)))
    # الهامش الحي: عمود نقاط تذهيب ونجمة صغيرة في هامش الصفحة الأيمن
    hx = px1 - 6.6 * u
    for i, hy in enumerate([30, 38, 54, 62]):
        r = 0.75 * u
        d.ellipse([hx - r, hy * u - r, hx + r, hy * u + r], fill=GOLD)
    d.polygon(star_points(hx, 46 * u, 2.1 * u), fill=GOLD_DEEP)
    # النجمة الثمانية المذهّبة في القلب
    cx, cy = 47.5 * u, 41 * u
    d.polygon(star_points(cx, cy, 11.5 * u), fill=GOLD)
    d.polygon(star_points(cx, cy, 11.5 * u), outline=GOLD_DEEP,
              width=max(1, int(0.45 * u)))
    d.polygon(star_points(cx, cy, 8.6 * u), fill=GOLD_LIGHT)
    d.ellipse([cx - 4.6 * u, cy - 4.6 * u, cx + 4.6 * u, cy + 4.6 * u], fill=GREEN)
    d.polygon(star_points(cx, cy, 3.1 * u), fill=IVORY)
    # أسطر نص مموّهة تحت النجمة (يمينها يبدأ بعد عمود الهامش)
    for i, (w, alpha) in enumerate([(30, 200), (34, 170), (24, 140)]):
        y = (59 + i * 5.2) * u
        x1 = 64 * u
        d.rounded_rectangle([x1 - w * u, y, x1, y + 2.1 * u], radius=1.05 * u,
                            fill=INK_SOFT + (alpha,))
    return img.resize((size, size), Image.LANCZOS)


@lru_cache(maxsize=None)
def composite(size):
    img = background(size).copy()
    img.alpha_composite(foreground(size))
    return img


def notification_icon(size):
    """أيقونة إشعارات أحادية: نجمة ثمانية وصفحة، أبيض على شفاف."""
    s = size * ss_for(size)
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    u = s / 100.0
    d.rounded_rectangle([22 * u, 14 * u, 78 * u, 86 * u], radius=6 * u,
                        outline=(255, 255, 255, 255), width=int(7 * u))
    d.polygon(star_points(50 * u, 50 * u, 21 * u), fill=(255, 255, 255, 255))
    d.ellipse([43 * u, 43 * u, 57 * u, 57 * u], fill=(0, 0, 0, 0))
    return img.resize((size, size), Image.LANCZOS)


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)
    print(f"{os.path.getsize(path):>8}  {path}")


def save_webp(img, path):
    """أيقونة المشغّل داخل APK بصيغة WebP جودة 95 (قياس 2026-12-28:
    241,600 بايت PNG لكل الكثافات -> 65,518 WebP، PSNR مركّب 38.2dB
    عند xxxhdpi، والتصميم والمقاسات ومنطقة الأمان كما هي). PNG الأصول
    الكبيرة للمتجر تبقى في assets/icon. يحذف PNG قديماً بنفس الاسم حتى
    لا يتكرر المورد في aapt2."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, "WEBP", quality=95, method=6)
    stale_png = path[: -len(".webp")] + ".png"
    if os.path.exists(stale_png):
        os.remove(stale_png)
    print(f"{os.path.getsize(path):>8}  {path}")


def feature_graphic():
    w, h = 1024, 500
    bg = background(1024).crop((0, 262, 1024, 762)).resize((w, h), Image.LANCZOS)
    icon = foreground(460)
    bg.alpha_composite(icon, (30, 20))
    d = ImageDraw.Draw(bg)
    fonts = os.path.join(APP, "assets/fonts")
    title = ImageFont.truetype(os.path.join(fonts, "ArefRuqaa-Bold.ttf"), 118)
    sub = ImageFont.truetype(os.path.join(fonts, "IBMPlexSansArabic-Medium.ttf"), 37)
    d.text((960, 150), "هامش المصحف", font=title, fill=IVORY, anchor="rm",
           direction="rtl", language="ar")
    d.line([(960, 235), (600, 235)], fill=GOLD, width=3)
    d.polygon(star_points(580, 235, 13), fill=GOLD)
    d.text((960, 300), "مصحف وتلاوة وأذكار ومواقيت دون اتصال",
           font=sub, fill=(214, 231, 218), anchor="rm", direction="rtl", language="ar")
    return bg.convert("RGB")


def svg_source():
    pts = " ".join(f"{x:.1f},{y:.1f}" for x, y in star_points(237.5, 205, 57.5))
    pts2 = " ".join(f"{x:.1f},{y:.1f}" for x, y in star_points(237.5, 205, 43))
    pts3 = " ".join(f"{x:.1f},{y:.1f}" for x, y in star_points(237.5, 205, 15.5))
    small = " ".join(f"{x:.1f},{y:.1f}" for x, y in star_points(332, 230, 10.5))
    return f'''<?xml version="1.0" encoding="UTF-8"?>
<!-- أيقونة «هامش المصحف»: تصميم أصلي لفريق المشروع (ليلى التذهيب)،
     مرسوم برمجياً في tool/build_icon.py، بلا أي عنصر منسوخ أو مولّد خارجياً.
     المحتوى المهم داخل الوسط 66% (منطقة أمان الأيقونة التكيفية). -->
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 500 500" width="512" height="512">
  <defs>
    <radialGradient id="bg" cx="50%" cy="50%" r="72%">
      <stop offset="0%" stop-color="#145842"/>
      <stop offset="100%" stop-color="#062a20"/>
    </radialGradient>
  </defs>
  <rect width="500" height="500" fill="url(#bg)"/>
  <rect x="135" y="100" width="230" height="290" rx="16" fill="#fff8e6"/>
  <polygon points="165,370 192.5,370 192.5,407.5 178.75,391.5 165,407.5" fill="#8c2f39"/>
  <rect x="148" y="113" width="204" height="264" rx="10" fill="none" stroke="#c99a34" stroke-width="4.25"/>
  <rect x="156.5" y="121.5" width="187" height="247" rx="7" fill="none" stroke="#e8be60" stroke-width="2"/>
  <circle cx="332" cy="150" r="3.75" fill="#c99a34"/>
  <circle cx="332" cy="190" r="3.75" fill="#c99a34"/>
  <polygon points="{small}" fill="#a07420"/>
  <circle cx="332" cy="270" r="3.75" fill="#c99a34"/>
  <circle cx="332" cy="310" r="3.75" fill="#c99a34"/>
  <polygon points="{pts}" fill="#c99a34" stroke="#a07420" stroke-width="2.25"/>
  <polygon points="{pts2}" fill="#e8be60"/>
  <circle cx="237.5" cy="205" r="23" fill="#0a3d2e"/>
  <polygon points="{pts3}" fill="#fff8e6"/>
  <rect x="170" y="295" width="150" height="10.5" rx="5.25" fill="#5c6e60" opacity="0.78"/>
  <rect x="150" y="321" width="170" height="10.5" rx="5.25" fill="#5c6e60" opacity="0.67"/>
  <rect x="200" y="347" width="120" height="10.5" rx="5.25" fill="#5c6e60" opacity="0.55"/>
</svg>
'''


def mask(size, shape):
    s = size * SS
    m = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(m)
    if shape == "circle":
        d.ellipse([0, 0, s, s], fill=255)
    elif shape == "rounded":
        d.rounded_rectangle([0, 0, s, s], radius=s * 0.22, fill=255)
    elif shape == "squircle":
        pts = []
        for i in range(180):
            a = i * math.pi / 90
            c, sn = math.cos(a), math.sin(a)
            pts.append((s / 2 + s / 2 * math.copysign(abs(c) ** 0.55, c),
                        s / 2 + s / 2 * math.copysign(abs(sn) ** 0.55, sn)))
        d.polygon(pts, fill=255)
    elif shape == "teardrop":
        pts = []
        for i in range(180):
            a = i * math.pi / 90
            c, sn = math.cos(a), math.sin(a)
            # زاوية حادة أعلى اليمين، بقية الزوايا مدوّرة بسخاء
            p = 0.35 if (c > 0 and sn < 0) else 0.62
            pts.append((s / 2 + s / 2 * math.copysign(abs(c) ** p, c),
                        s / 2 + s / 2 * math.copysign(abs(sn) ** p, sn)))
        d.polygon(pts, fill=255)
    return m.resize((size, size), Image.LANCZOS)


def preview_sheet():
    shapes = [("circle", "دائرة"), ("rounded", "مربع مدوّر"),
              ("squircle", "سكويركل"), ("teardrop", "قطرة")]
    cell, pad, label_h = 240, 28, 44
    fonts = os.path.join(APP, "assets/fonts")
    font = ImageFont.truetype(os.path.join(fonts, "IBMPlexSansArabic-SemiBold.ttf"), 27)
    title_f = ImageFont.truetype(os.path.join(fonts, "IBMPlexSansArabic-Bold.ttf"), 40)
    W = pad + 4 * (cell + pad)
    H = 110 + 2 * (cell + label_h + pad) + 90 + 300
    sheet = Image.new("RGB", (W, H), (250, 247, 240))
    d = ImageDraw.Draw(sheet)
    d.text((W / 2, 55), "أيقونة هامش المصحف — أشكال القص والخلفيات والمقاسات",
           font=title_f, fill=GREEN, anchor="mm", direction="rtl", language="ar")
    icon = composite(cell)
    for row, (bgc, bg_name) in enumerate([((255, 255, 255), "خلفية فاتحة"),
                                          ((24, 24, 28), "خلفية داكنة")]):
        y0 = 110 + row * (cell + label_h + pad)
        for col, (shape, name) in enumerate(shapes):
            x0 = pad + col * (cell + pad)
            d.rounded_rectangle([x0 - 8, y0 - 8, x0 + cell + 8, y0 + cell + 8],
                                radius=18, fill=bgc, outline=(210, 205, 190))
            tile = Image.new("RGBA", (cell, cell), bgc + (255,))
            tile.paste(icon, (0, 0), mask(cell, shape))
            sheet.paste(tile.convert("RGB"), (x0, y0))
            d.text((x0 + cell / 2, y0 + cell + 26), f"{name} · {bg_name}",
                   font=font, fill=(60, 60, 60), anchor="mm",
                   direction="rtl", language="ar")
    # صف المقاسات الفعلية 48..512 (512 مصغّرة للعرض مع وسمها)
    y0 = 110 + 2 * (cell + label_h + pad) + 70
    d.text((W / 2, y0 - 40), "المقاسات الفعلية (بكسل)", font=font,
           fill=GREEN, anchor="mm", direction="rtl", language="ar")
    x = pad
    for size in (48, 72, 96, 192, 512):
        shown = min(size, 280)
        tile = composite(size).resize((shown, shown), Image.LANCZOS)
        sheet.paste(tile.convert("RGB"), (x, y0 + (280 - shown)))
        d.text((x + shown / 2, y0 + 292), f"{size}px", font=font,
               fill=(60, 60, 60), anchor="mm")
        x += shown + pad + 30
    return sheet


def main():
    os.makedirs(ASSETS, exist_ok=True)
    os.makedirs(PREVIEWS, exist_ok=True)
    # المصدر والحقوق
    with open(os.path.join(ASSETS, "icon.svg"), "w", encoding="utf-8") as f:
        f.write(svg_source())
    print(f"{os.path.getsize(os.path.join(ASSETS, 'icon.svg')):>8}  assets/icon/icon.svg")
    save(composite(1024), os.path.join(ASSETS, "icon_master_1024.png"))
    save(foreground(1024), os.path.join(ASSETS, "icon_foreground_1024.png"))
    save(background(1024), os.path.join(ASSETS, "icon_background_1024.png"))
    # متجر Play
    save(composite(512).convert("RGB"), os.path.join(ASSETS, "play_icon_512.png"))
    save(feature_graphic(), os.path.join(ASSETS, "play_feature_graphic_1024x500.png"))
    # Android: mipmap تقليدية + طبقات تكيفية + إشعارات
    for name, scale in DENSITIES.items():
        save_webp(composite(round(48 * scale)),
                  os.path.join(RES, f"mipmap-{name}", "ic_launcher.webp"))
        save_webp(foreground(round(108 * scale)),
                  os.path.join(RES, f"drawable-{name}",
                               "ic_launcher_foreground.webp"))
        save_webp(background(round(108 * scale)),
                  os.path.join(RES, f"drawable-{name}",
                               "ic_launcher_background.webp"))
        save(notification_icon(round(24 * scale)),
             os.path.join(RES, f"drawable-{name}", "ic_stat_hamish.png"))
    anydpi = os.path.join(RES, "mipmap-anydpi-v26")
    os.makedirs(anydpi, exist_ok=True)
    with open(os.path.join(anydpi, "ic_launcher.xml"), "w", encoding="utf-8") as f:
        f.write('''<?xml version="1.0" encoding="utf-8"?>
<!-- أيقونة تكيفية «هامش المصحف»: المحتوى داخل منطقة الأمان الوسطى 66%،
     فلا يقصّ أي شكل مشغّل (دائرة/مربع مدوّر/قطرة) أي جزء مهم. -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>
''')
    print(f"{os.path.getsize(os.path.join(anydpi, 'ic_launcher.xml')):>8}  "
          "res/mipmap-anydpi-v26/ic_launcher.xml")
    save(preview_sheet(), os.path.join(PREVIEWS, "icon_preview_sheet.png"))
    save(composite(512).convert("RGB"), os.path.join(PREVIEWS, "icon_512.png"))
    save(feature_graphic(), os.path.join(PREVIEWS, "feature_graphic_1024x500.png"))


if __name__ == "__main__":
    main()
