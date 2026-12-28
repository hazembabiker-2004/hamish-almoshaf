#!/usr/bin/env python3
"""توليد أيقونة «هامش المصحف» الرسمية من صورة حازم (2026-12-28).

المصدر: ~/workspace/user/files/1000546849_0_7azl.jpg (1024x1024)
الطريقة: إزالة الأبيض المتصل بالحواف فقط بقناع ألفا ناعم وإزالة تلوث
الحافة، دون أي تعديل على رسم النجمة/الإطار/القلم نفسه.
إن غاب المصدر يُستخدم القص المحفوظ icon_artwork_824.webp.
"""
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageEnhance
import numpy as np, os, math, hashlib

ROOT = os.path.expanduser('~/workspace/quran-app')
ICON = os.path.join(ROOT, 'app/assets/icon')
RES = os.path.join(ROOT, 'app/android/app/src/main/res')
PREV = os.path.join(ROOT, 'icon-previews')
SRC = os.path.expanduser('~/workspace/user/files/1000546849_0_7azl.jpg')
os.makedirs(PREV, exist_ok=True)

# ---------- 1) قص الخلفية البيضاء ----------
def cutout():
    if not os.path.exists(SRC):
        return Image.open(os.path.join(ICON, 'icon_artwork_824.webp')).convert('RGBA')
    from scipy import ndimage
    im = np.asarray(Image.open(SRC).convert('RGB')).astype(np.int16)
    cand = (im.min(axis=2) > 185) & ((im.max(axis=2) - im.min(axis=2)) < 28)
    lab, _ = ndimage.label(cand)
    border = set(np.unique(np.concatenate([lab[0, :], lab[-1, :], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border))               # الأبيض المتصل بالحواف فقط
    dist = ndimage.distance_transform_edt(~bg)
    mn = im.min(axis=2).astype(float)
    alpha = np.full(mn.shape, 255.0); alpha[bg] = 0
    band = (~bg) & (dist <= 3.5)                  # شريط الحافة المموه فقط
    a = np.clip((255 - mn) / 245.0, 0, 1)         # فك مزج الأبيض
    alpha[band] = a[band] * 255
    out = np.asarray(Image.open(SRC).convert('RGB')).astype(float)
    aa = alpha / 255.0; mask = band & (aa > 0.08)
    for c in range(3):                            # إزالة الهالة البيضاء
        out[:, :, c] = np.where(mask, (out[:, :, c] - (1 - aa) * 255) / np.maximum(aa, 0.08), out[:, :, c])
    img = Image.fromarray(np.dstack([np.clip(out, 0, 255).astype(np.uint8),
                                     alpha.astype(np.uint8)]), 'RGBA')
    bbox = img.getchannel('A').point(lambda v: 255 if v > 8 else 0).getbbox()
    return img.crop(bbox)                          # 824x824

ART = cutout()
print('artwork', ART.size)
ART.save(os.path.join(ICON, 'icon_artwork_824.webp'), quality=95, method=6)

# ---------- 2) خلفية خضراء عميقة من لون الصورة ----------
def background(w, h):
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    d = np.sqrt(((xx - w/2) / (w*0.72))**2 + ((yy - h/2) / (h*0.72))**2)
    d = np.clip(d, 0, 1)
    center = np.array([16, 74, 50.]); edge = np.array([5, 34, 22.])
    arr = center[None, None, :] * (1 - d[:, :, None]) + edge[None, None, :] * d[:, :, None]
    img = Image.fromarray(arr.astype(np.uint8), 'RGB').convert('RGBA')
    # نقش نجمي خافت جداً
    ov = Image.new('RGBA', (w, h), (0, 0, 0, 0)); dr = ImageDraw.Draw(ov)
    step = max(90, w // 6)
    for cy in range(-step, h + step, step):
        for cx in range(-step, w + step, step):
            r = step * 0.34; pts = []
            for i in range(16):
                ang = math.pi * i / 8 - math.pi / 2
                rr = r if i % 2 == 0 else r * 0.72
                pts.append((cx + rr * math.cos(ang), cy + rr * math.sin(ang)))
            dr.polygon(pts, outline=(212, 175, 95, 20), width=max(1, w // 512))
    return Image.alpha_composite(img, ov)

def placed(size, art_px, bg=True):
    canvas = background(size, size) if bg else Image.new('RGBA', (size, size), (0, 0, 0, 0))
    art = ART.resize((art_px, art_px), Image.LANCZOS)
    canvas.alpha_composite(art, ((size - art_px)//2, (size - art_px)//2))
    return canvas

# نسب منطقة الأمان:
# - master/legacy/play: مربع الرسم 700/1024 => أركانه داخل دائرة القص كاملة
# - adaptive foreground: الرسم 440/1024 من لوحة 108dp = 46.4dp،
#   أركانه على دائرة الأمان 66dp (46.4*sqrt2=65.6<66) فلا يقص أي شكل شيئاً
MASTER = placed(1024, 716, bg=False)
FG = placed(1024, 440, bg=False)
BG = background(1024, 1024)
PLAY = placed(512, 358, bg=True).convert('RGB')

def save_png(img, path):
    img.save(path, optimize=True); print(path, img.size, os.path.getsize(path))

save_png(MASTER, os.path.join(ICON, 'icon_master_1024.png'))
save_png(FG, os.path.join(ICON, 'icon_foreground_1024.png'))
save_png(BG.convert('RGB'), os.path.join(ICON, 'icon_background_1024.png'))
save_png(PLAY, os.path.join(ICON, 'play_icon_512.png'))

# ---------- 3) غلاف Play ----------
def feature():
    img = background(1024, 500)
    art = ART.resize((372, 372), Image.LANCZOS)
    shadow = Image.new('RGBA', (1024, 500), (0, 0, 0, 0))
    sh = Image.new('RGBA', (372, 372), (0, 0, 0, 120))
    sh.putalpha(art.getchannel('A').point(lambda v: v * 120 // 255))
    shadow.alpha_composite(sh, (58, 74)); shadow = shadow.filter(ImageFilter.GaussianBlur(10))
    img = Image.alpha_composite(img, shadow)
    img.alpha_composite(art, (52, 64))
    dr = ImageDraw.Draw(img)
    ruqaa = ImageFont.truetype(os.path.join(ROOT, 'app/assets/fonts/ArefRuqaa-Bold.ttf'), 104)
    plex = ImageFont.truetype(os.path.join(ROOT, 'app/assets/fonts/IBMPlexSansArabic-Medium.ttf'), 32)
    dr.text((962, 128), 'هامش المصحف', font=ruqaa, fill=(246, 238, 214, 255),
            anchor='ra', direction='rtl', language='ar')
    dr.line([(560, 282), (958, 282)], fill=(212, 175, 95, 255), width=3)
    # نجمة صغيرة على الخط
    cx, cy, r = 530, 282, 13; pts = []
    for i in range(16):
        ang = math.pi * i / 8; rr = r if i % 2 == 0 else r * 0.62
        pts.append((cx + rr * math.cos(ang), cy + rr * math.sin(ang)))
    dr.polygon(pts, fill=(212, 175, 95, 255))
    dr.text((962, 318), 'مصحف وتلاوة وأذكار ومواقيت دون اتصال', font=plex,
            fill=(226, 238, 228, 255), anchor='ra', direction='rtl', language='ar')
    return img.convert('RGB')
FEAT = feature()
save_png(FEAT, os.path.join(ICON, 'play_feature_graphic_1024x500.png'))

# ---------- 4) أيقونة إشعارات / أحادية: نجمة ثمانية نظيفة ----------
def star_alpha(size, frac=0.92):
    S = size * 8
    m = Image.new('L', (S, S), 0); dr = ImageDraw.Draw(m)
    def star(r, rot=-math.pi/2):
        return [(S/2 + r * math.cos(rot + math.pi*i/8), S/2 + r * math.sin(rot + math.pi*i/8))
                if i % 2 == 0 else
                (S/2 + r*0.70 * math.cos(rot + math.pi*i/8), S/2 + r*0.70 * math.sin(rot + math.pi*i/8))
                for i in range(16)]
    dr.polygon(star(S/2 * frac), fill=255)
    dr.polygon(star(S/2 * frac * 0.52), fill=0)       # قلب مفرغ
    dr.ellipse([S/2 - S*0.075, S/2 - S*0.075, S/2 + S*0.075, S/2 + S*0.075], fill=255)
    return m.resize((size, size), Image.LANCZOS)

def mono(size, frac=0.92):
    img = Image.new('RGBA', (size, size), (255, 255, 255, 0))
    img.putalpha(star_alpha(size, frac)); return img

# ---------- 5) Android: تقليدي + تكيفي + إشعارات بكل الكثافات ----------
DENS = [('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2), ('xxhdpi', 3), ('xxxhdpi', 4)]
legacy_src = placed(768, 537, bg=True)   # 716/1024
for name, f in DENS:
    mip = os.path.join(RES, f'mipmap-{name}'); drw = os.path.join(RES, f'drawable-{name}')
    os.makedirs(mip, exist_ok=True); os.makedirs(drw, exist_ok=True)
    s = int(48 * f)
    small = legacy_src.resize((s, s), Image.LANCZOS)
    if s <= 144:  # وضوح الإطار الذهبي في المقاسات الصغيرة
        small = ImageEnhance.Color(small).enhance(1.12).filter(
            ImageFilter.UnsharpMask(radius=1.2, percent=85, threshold=2))
    small.convert('RGB').save(os.path.join(mip, 'ic_launcher.webp'), quality=90, method=6)
    s = int(108 * f)
    fg_s = FG.resize((s, s), Image.LANCZOS)
    if s <= 216:
        fg_s = ImageEnhance.Color(fg_s).enhance(1.12).filter(
            ImageFilter.UnsharpMask(radius=1.2, percent=85, threshold=2))
    fg_s.save(os.path.join(drw, 'ic_launcher_foreground.webp'), quality=90, method=6)
    BG.resize((s, s), Image.LANCZOS).convert('RGB').save(
        os.path.join(drw, 'ic_launcher_background.webp'), quality=88, method=6)
    mono(s, frac=0.40).save(os.path.join(drw, 'ic_launcher_monochrome.webp'),
                            quality=95, method=6)   # داخل دائرة الأمان
    s = int(24 * f)
    mono(s).save(os.path.join(drw, 'ic_stat_hamish.png'), optimize=True)

# أيقونة تكيفية + أحادية (Android 13+)
os.makedirs(os.path.join(RES, 'mipmap-anydpi-v33'), exist_ok=True)
with open(os.path.join(RES, 'mipmap-anydpi-v33/ic_launcher.xml'), 'w', encoding='utf-8') as fh:
    fh.write('<?xml version="1.0" encoding="utf-8"?>\n'
             '<!-- أيقونة تكيفية «هامش المصحف» الرسمية (صورة حازم 2026-12-28):\n'
             '     الرسم كامل داخل دائرة الأمان 66dp، وطبقة أحادية لثيم Android 13+. -->\n'
             '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
             '    <background android:drawable="@drawable/ic_launcher_background" />\n'
             '    <foreground android:drawable="@drawable/ic_launcher_foreground" />\n'
             '    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />\n'
             '</adaptive-icon>\n')

# ---------- 6) لقطات الإثبات ----------
def mask_shape(size, shape):
    S = size * 4; m = Image.new('L', (S, S), 0); dr = ImageDraw.Draw(m)
    if shape == 'circle':
        dr.ellipse([0, 0, S, S], fill=255)
    elif shape == 'rounded':
        dr.rounded_rectangle([0, 0, S, S], radius=S*0.22, fill=255)
    elif shape == 'squircle':
        pts = []
        for i in range(360):
            t = math.radians(i); c, s = math.cos(t), math.sin(t); n = 4
            x = math.copysign(abs(c)**(2/n), c); y = math.copysign(abs(s)**(2/n), s)
            pts.append((S/2 + x*S/2, S/2 + y*S/2))
        dr.polygon(pts, fill=255)
    elif shape == 'teardrop':
        # قطرة Android: دائرة + ربع سفلي أيمن بزاوية حادة مدوّرة قليلاً
        pts = []
        for i in range(181):  # من الأعلى عكس عقارب الساعة إلى الأسفل
            t = math.radians(-90 - i)
            pts.append((S/2 + S/2*math.cos(t), S/2 + S/2*math.sin(t)))
        r = S*0.09
        pts.append((S-r, S))
        for i in range(91):   # زاوية سفلية يمنى
            t = math.radians(90 - i)
            pts.append((S-r + r*math.cos(t), S-r + r*math.sin(t)))
        pts.append((S, S/2))
        for i in range(91):   # من اليمين إلى الأعلى
            t = math.radians(-i)
            pts.append((S/2 + S/2*math.cos(t), S/2 + S/2*math.sin(t)))
        dr.polygon(pts, fill=255)
    return m.resize((size, size), Image.LANCZOS)

def adaptive_render(size, shape):
    comp = Image.alpha_composite(BG, FG)                 # لوحة 108dp
    view = comp.crop((170, 170, 854, 854))               # نافذة العرض 72dp
    view = view.resize((size, size), Image.LANCZOS)
    view.putalpha(mask_shape(size, shape)); return view

plex_path = os.path.join(ROOT, 'app/assets/fonts/IBMPlexSansArabic-SemiBold.ttf')
def label(dr, xy, text, size=30, fill=(30, 40, 34)):
    f = ImageFont.truetype(plex_path, size)
    dr.text(xy, text, font=f, fill=fill, anchor='ma', direction='rtl', language='ar')

# ورقة 1: القص + الأشكال على فاتح وداكن
W, H = 1600, 1180
sheet = Image.new('RGB', (W, H), (247, 244, 237)); dr = ImageDraw.Draw(sheet)
label(dr, (W//2, 18), 'الأيقونة الرسمية — القص والأشكال', 40)
for i, (bgc, name) in enumerate([((247, 244, 237), 'على فاتح'), ((22, 26, 24), 'على داكن')]):
    x0 = 60 + i * 780
    dr.rounded_rectangle([x0, 90, x0+720, 470], radius=24, fill=bgc, outline=(180,175,160), width=2)
    art = ART.resize((318, 318), Image.LANCZOS)
    sheet.paste(art, (x0+201, 94), art)
    label(dr, (x0+360, 416), name, 26, (30,40,34) if i==0 else (235,240,235))
shapes = [('circle', 'دائرة'), ('rounded', 'مربع مدوّر'), ('squircle', 'سكويركل'), ('teardrop', 'قطرة')]
for row, bgc in enumerate([(247, 244, 237), (22, 26, 24)]):
    y = 510 + row * 330
    dr.rounded_rectangle([60, y, W-60, y+300], radius=24, fill=bgc)
    for i, (shape, name) in enumerate(shapes):
        icon = adaptive_render(220, shape)
        x = W - 300 - i * 370
        sheet.paste(icon, (x, y+28), icon)
        label(dr, (x+110, y+256), name, 28, (30, 40, 34) if row == 0 else (235, 240, 235))
sheet.save(os.path.join(PREV, 'icon_shapes_light_dark.png'), optimize=True)

# ورقة 2: منطقة الأمان + المقاسات حتى 48 + الإشعارات
W2, H2 = 1600, 1120
s2 = Image.new('RGB', (W2, H2), (247, 244, 237)); d2 = ImageDraw.Draw(s2)
label(d2, (W2//2, 18), 'منطقة الأمان والمقاسات الصغيرة والإشعارات', 40)
# مخطط الأمان: لوحة 108 كاملة
comp = Image.alpha_composite(BG, FG).resize((460, 460), Image.LANCZOS)
s2.paste(comp, (70, 110))
ov = Image.new('RGBA', (460, 460), (0, 0, 0, 0)); od = ImageDraw.Draw(ov)
c = 230; vp = 460*72/108; safe = 460*66/108; artb = 460*440/1024
od.rectangle([c-vp/2, c-vp/2, c+vp/2, c+vp/2], outline=(255, 90, 60, 255), width=3)
od.ellipse([c-safe/2, c-safe/2, c+safe/2, c+safe/2], outline=(255, 210, 60, 255), width=3)
od.rectangle([c-artb/2, c-artb/2, c+artb/2, c+artb/2], outline=(90, 220, 255, 255), width=3)
s2.paste(Image.alpha_composite(comp.convert('RGBA'), ov), (70, 110))
label(d2, (300, 582), 'أحمر: نافذة العرض 72dp — أصفر: دائرة الأمان 66dp', 23)
label(d2, (300, 618), 'سماوي: حد الرسم كاملاً داخل دائرة الأمان', 23)
# مقاسات فعلية + 48 مكبرة
x = 620
for s, dens in [(192,'xxxhdpi'),(144,'xxhdpi'),(96,'xhdpi'),(72,'hdpi'),(48,'mdpi')]:
    icon = Image.open(os.path.join(RES, f'mipmap-{dens}/ic_launcher.webp')).convert('RGB')
    s2.paste(icon, (x, 150 + (192-s)//2))
    label(d2, (x+s//2, 355), f'{s}px', 24)
    x += s + 34
big48 = Image.open(os.path.join(RES,'mipmap-mdpi/ic_launcher.webp')).convert('RGB').resize((288,288), Image.NEAREST)
s2.paste(big48, (1240, 470))
label(d2, (1384, 768), '48px مكبرة ×6 دون تنعيم', 25)
# 48 على فاتح وداكن بشكل دائرة
for i, bgc in enumerate([(247, 244, 237), (22, 26, 24)]):
    d2.rounded_rectangle([620+i*300, 470, 620+i*300+270, 740], radius=20, fill=bgc)
    _bg = Image.open(os.path.join(RES,'drawable-mdpi/ic_launcher_background.webp')).convert('RGBA')
    _fg = Image.open(os.path.join(RES,'drawable-mdpi/ic_launcher_foreground.webp')).convert('RGBA')
    _view = Image.alpha_composite(_bg, _fg).crop((18,18,90,90)).resize((48,48), Image.LANCZOS)
    _view.putalpha(mask_shape(48, 'circle'))
    icon = _view.resize((192, 192), Image.NEAREST)
    s2.paste(icon, (659+i*300, 495), icon)
    label(d2, (755+i*300, 700), '48px دائرة', 24,
          (30, 40, 34) if i == 0 else (235, 240, 235))
# إشعارات أحادية
d2.rounded_rectangle([70, 850, W2-70, 1070], radius=20, fill=(22, 26, 24))
x = 140
for s in [96, 72, 48, 36, 24]:
    m = mono(s); big = m.resize((s*2, s*2), Image.NEAREST) if s <= 48 else m
    s2.paste(big, (x, 880 + (96-big.height)//2), big)
    label(d2, (x+big.width//2, 995), f'إشعار {s}px', 22, (235, 240, 235))
    x += big.width + 90
s2.save(os.path.join(PREV, 'icon_safezone_sizes.png'), optimize=True)

PLAY.save(os.path.join(PREV, 'icon_512.png'), optimize=True)
FEAT.save(os.path.join(PREV, 'feature_graphic_1024x500.png'), optimize=True)
# ورقة معاينة عامة (تحديث القديمة): الأشكال + الغلاف مصغراً
prev = Image.new('RGB', (1600, 900), (247, 244, 237))
prev.paste(sheet.resize((1100, 811), Image.LANCZOS), (20, 60))
prev.paste(FEAT.resize((440, 215), Image.LANCZOS), (1140, 90))
prev.paste(PLAY.resize((300, 300), Image.LANCZOS), (1210, 360))
prev.save(os.path.join(PREV, 'icon_preview_sheet.png'), optimize=True)
print('source sha256', hashlib.sha256(open(SRC,'rb').read()).hexdigest() if os.path.exists(SRC) else '-')
print('done')
