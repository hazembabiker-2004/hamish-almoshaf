#!/usr/bin/env python3
"""تجهيز مرآة ملفات «آية آية» للبث المفرد في «هامش المصحف».

يجلب حزم إصدار v1.0 الثلاث من مشروع «تلاوات سودانية آية بآية»
(Dafa-Alla/sudanese-reciters-ayah-by-ayah)، يتحقق من بصمة
SHA-256 لكل حزمة مقابل SHA256SUMS في مستودع المصدر، ثم يفكها
حرفياً بلا أي تعديل في الصوت إلى شجرة:

    audio/ayah/<id>/SSSAAA.mp3     (البسملة SSS000.mp3)

جاهزة لرفعها كما هي إلى مستودع التطبيق العام
hazembabiker-2004/hamish-almoshaf فرع main، فتبثّ منها روابط
raw.githubusercontent.com وبديل jsDelivr في ayah_mirror.dart.

الترخيص CC BY-NC-ND 4.0 وقفاً: استعمال مجاني غير تجاري مع
ذكر القارئ والمصدر وبلا تعديل في التلاوة؛ لذلك لا يعيد هذا
السكربت ترميز أي ملف ولا يغير بايتاً واحداً منه.

هذا السكربت لا يرفع شيئاً ولا يدفع GitHub؛ الرفع خطوة حازم
الموثقة في docs/AYAH_MIRROR.md.

أمثلة:
    python3 tool/mirror_ayah_audio.py --dry-run
    python3 tool/mirror_ayah_audio.py --output audio/ayah
    python3 tool/mirror_ayah_audio.py --verify-tree audio/ayah
    python3 tool/mirror_ayah_audio.py --self-test
"""

from __future__ import annotations

import argparse
import hashlib
import shutil
import sys
import tempfile
import urllib.request
import zipfile
from pathlib import Path

SOURCE_REPO = "Dafa-Alla/sudanese-reciters-ayah-by-ayah"
SOURCE_RELEASE = "v1.0"
RELEASE_BASE = (
    f"https://github.com/{SOURCE_REPO}/releases/download/{SOURCE_RELEASE}"
)
SUMS_URL = f"https://raw.githubusercontent.com/{SOURCE_REPO}/main/SHA256SUMS"
LICENSE_NAME = "CC BY-NC-ND 4.0"
LICENSE_URL = "https://creativecommons.org/licenses/by-nc-nd/4.0/deed.ar"

TEACHERS: dict[str, str] = {
    "hajali": "محمد عثمان حاج علي",
    "taher": "أحمد محمد طاهر",
    "halim": "عبد الحليم حسين",
}

# بصمات SHA256SUMS كما قرئت من مستودع المصدر 2026-12-28؛
# تستعمل احتياطاً فقط إن تعذر جلب الملف، والجلب الحي أولى.
KNOWN_SHA256: dict[str, str] = {
    "hajali-ayah-mp3.zip":
        "4697f291f21750ba597cfc28aa24e9ed99d06898bb4e2ee31f2fa0180417d7fd",
    "taher-ayah-mp3.zip":
        "f395b38982749d7b32123eeb14cbc8beba32a65372eda53c824cb9566126a4b8",
    "halim-ayah-mp3.zip":
        "194910382179cc627c299b13d9c1f4417d1d1dfe28b06993260915d6d1fa0d98",
}

# عدد آيات كل سورة بترتيب المصحف؛ المجموع 6236.
AYAH_COUNTS = [
    7, 286, 200, 176, 120, 165, 206, 75, 129, 109,
    123, 111, 43, 52, 99, 128, 111, 110, 98, 135,
    112, 78, 118, 64, 77, 227, 93, 88, 69, 60,
    34, 30, 73, 54, 45, 83, 182, 88, 75, 85,
    54, 53, 89, 59, 37, 35, 38, 29, 18, 45,
    60, 49, 62, 55, 78, 96, 29, 22, 24, 13,
    14, 11, 11, 18, 12, 12, 30, 52, 52, 44,
    28, 28, 20, 56, 40, 31, 50, 40, 46, 42,
    29, 19, 36, 25, 22, 17, 19, 26, 30, 20,
    15, 21, 11, 8, 8, 19, 5, 8, 8, 11,
    11, 8, 3, 9, 5, 4, 7, 3, 6, 3,
    5, 4, 5, 6,
]
assert len(AYAH_COUNTS) == 114 and sum(AYAH_COUNTS) == 6236

FILES_PER_TEACHER = 6348  # 6236 آية + 112 بسملة


def expected_file_names() -> set[str]:
    """كل أسماء ملفات القارئ الواحد: آياته وبسملاته الـ112."""
    names: set[str] = set()
    for surah, count in enumerate(AYAH_COUNTS, start=1):
        if surah not in (1, 9):  # الفاتحة بسملتها آيتها، والتوبة بلا بسملة
            names.add(f"{surah:03d}000.mp3")
        for ayah in range(1, count + 1):
            names.add(f"{surah:03d}{ayah:03d}.mp3")
    assert len(names) == FILES_PER_TEACHER
    return names


def sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def fetch_text(url: str) -> str:
    request = urllib.request.Request(
        url, headers={"User-Agent": "hamish-almushaf-mirror-tool"}
    )
    with urllib.request.urlopen(request) as response:  # noqa: S310
        return response.read().decode("utf-8")


def load_expected_hashes(sums_url: str) -> dict[str, str]:
    """بصمات الحزم من SHA256SUMS الحي، أو الموثقة احتياطاً."""
    try:
        hashes: dict[str, str] = {}
        for line in fetch_text(sums_url).splitlines():
            parts = line.split()
            if len(parts) == 2 and len(parts[0]) == 64:
                hashes[Path(parts[1]).name] = parts[0].lower()
        missing = [f"{t}-ayah-mp3.zip" for t in TEACHERS
                   if f"{t}-ayah-mp3.zip" not in hashes]
        if missing:
            raise ValueError(f"SHA256SUMS بلا بصمات: {missing}")
        return hashes
    except Exception as error:  # شبكة أو صيغة: لا نتوقف، عندنا الموثقة
        print(f"تنبيه: تعذر جلب SHA256SUMS الحي ({error})؛ "
              "تستعمل البصمات الموثقة 2026-12-28.", file=sys.stderr)
        return dict(KNOWN_SHA256)


def download(url: str, destination: Path) -> None:
    """تنزيل إلى ملف مؤقت ثم تسمية، فلا تبقى حزمة ناقصة باسمها."""
    destination.parent.mkdir(parents=True, exist_ok=True)
    partial = destination.with_suffix(destination.suffix + ".part")
    request = urllib.request.Request(
        url, headers={"User-Agent": "hamish-almushaf-mirror-tool"}
    )
    with urllib.request.urlopen(request) as response, \
            partial.open("wb") as handle:  # noqa: S310
        shutil.copyfileobj(response, handle, length=1024 * 1024)
    partial.replace(destination)


def extract_teacher(zip_path: Path, out_dir: Path) -> int:
    """فك حزمة قارئ حرفياً إلى out_dir بعد تحقق المجموعة كاملة.

    يقبل ملفات في جذر الحزمة أو تحت مجلد واحد، ويرفض أي مسار
    هارب أو اسم مكرر أو ملف زائد أو ناقص؛ لا يكتب شيئاً قبل
    اكتمال التحقق من قائمة الأسماء.
    """
    expected = expected_file_names()
    with zipfile.ZipFile(zip_path) as archive:
        members: dict[str, zipfile.ZipInfo] = {}
        for info in archive.infolist():
            if info.is_dir():
                continue
            name = Path(info.filename).name
            if name != info.filename.strip("/").split("/")[-1] or \
                    ".." in Path(info.filename).parts:
                raise ValueError(f"مسار غير آمن في الحزمة: {info.filename}")
            if not name.lower().endswith(".mp3"):
                continue  # ملفات وصفية داخل الحزمة لا تدخل المرآة
            if name in members:
                raise ValueError(f"ملف مكرر في الحزمة: {name}")
            members[name] = info
        found = set(members)
        if found != expected:
            missing = sorted(expected - found)[:5]
            extra = sorted(found - expected)[:5]
            raise ValueError(
                f"مجموعة ملفات غير مطابقة: وجد {len(found)} من "
                f"{FILES_PER_TEACHER}؛ ناقص مثل {missing} وزائد مثل {extra}"
            )
        out_dir.mkdir(parents=True, exist_ok=True)
        for name in sorted(members):
            target = out_dir / name
            with archive.open(members[name]) as source, \
                    target.open("wb") as handle:
                shutil.copyfileobj(source, handle, length=1024 * 1024)
    return len(members)


def verify_tree(root: Path, teachers: list[str]) -> bool:
    """تحقق شجرة مرآة موجودة: كل قارئ 6348 ملفاً بالأسماء تماماً."""
    expected = expected_file_names()
    ok = True
    for teacher in teachers:
        directory = root / teacher
        found = {p.name for p in directory.glob("*.mp3")} \
            if directory.is_dir() else set()
        status = "سليمة" if found == expected else "ناقصة أو زائدة"
        if found != expected:
            ok = False
        print(f"{teacher} ({TEACHERS[teacher]}): {len(found)} ملفاً "
              f"من {FILES_PER_TEACHER} — {status}")
    return ok


def mirror_readme() -> str:
    teachers = "\n".join(
        f"- `{teacher}/` — {name} ({FILES_PER_TEACHER} ملفاً)"
        for teacher, name in TEACHERS.items()
    )
    return f"""# مرآة تلاوات آية بآية — «هامش المصحف»

ملفات mp3 مفردة لكل آية لبث «تعلّم التلاوة» آية آية، نسخة
حرفية بلا أي تعديل من إصدار {SOURCE_RELEASE} لمشروع
«تلاوات سودانية آية بآية» ({SOURCE_REPO}):
https://github.com/{SOURCE_REPO}

{teachers}

التسمية `SSSAAA.mp3` (سورة وآية بثلاث خانات)، والبسملة
`SSS000.mp3`، 64kbps. لكل قارئ 6,236 آية + 112 بسملة =
{FILES_PER_TEACHER} ملفاً. جهزتها أداة
`tool/mirror_ayah_audio.py` بعد تحقق بصمات SHA256SUMS من
مستودع المصدر.

## الترخيص والنسبة

وقف لوجه الله، مرخص {LICENSE_NAME}: استعمال مجاني غير
تجاري فقط، مع ذكر القارئ والمصدر، وبلا أي تعديل في
التلاوة، ولا بيع ولا تطبيق مدفوع.
{LICENSE_URL}

## خطوة الرفع

ترفع هذه الشجرة كما هي إلى مستودع التطبيق العام
hazembabiker-2004/hamish-almoshaf فرع main تحت
`audio/ayah/`، فيعمل البث من:
https://raw.githubusercontent.com/hazembabiker-2004/hamish-almoshaf/main/audio/ayah/<id>/SSSAAA.mp3
وبديله jsDelivr على المستودع نفسه. التفصيل في
docs/AYAH_MIRROR.md داخل مستودع التطبيق.
"""


def prepare(args: argparse.Namespace) -> int:
    teachers = args.teachers or list(TEACHERS)
    output: Path = args.output
    cache: Path = args.cache_dir
    hashes = None if args.dry_run else load_expected_hashes(args.sums_url)
    for teacher in teachers:
        zip_name = f"{teacher}-ayah-mp3.zip"
        url = f"{args.release_base.rstrip('/')}/{zip_name}"
        print(f"{teacher} ({TEACHERS[teacher]}): {url}")
        print(f"  -> {output / teacher}/ ({FILES_PER_TEACHER} ملفاً)")
        if args.dry_run:
            continue
        zip_path = cache / zip_name
        expected_hash = hashes[zip_name].lower()
        if zip_path.is_file() and sha256_of(zip_path) == expected_hash:
            print("  الحزمة موجودة وبصمتها مطابقة؛ لا تنزيل.")
        else:
            print("  تنزيل الحزمة...")
            download(url, zip_path)
            actual = sha256_of(zip_path)
            if actual != expected_hash:
                zip_path.unlink(missing_ok=True)
                print(f"خطأ: بصمة {zip_name} لا تطابق SHA256SUMS؛ "
                      "حذفت الحزمة ولم يفك شيء.", file=sys.stderr)
                return 1
            print("  البصمة مطابقة SHA256SUMS.")
        count = extract_teacher(zip_path, output / teacher)
        print(f"  فك {count} ملفاً حرفياً بلا تعديل.")
    if args.dry_run:
        print("وضع --dry-run: لا تنزيل ولا كتابة ولا رفع.")
        return 0
    output.mkdir(parents=True, exist_ok=True)
    (output / "README.md").write_text(mirror_readme(), encoding="utf-8")
    if not verify_tree(output, teachers):
        return 1
    print("الشجرة جاهزة للرفع كما هي؛ هذا السكربت لم يرفع شيئاً. "
          "خطوة الرفع في docs/AYAH_MIRROR.md.")
    return 0


def self_test() -> int:
    """اختبار ذاتي بحزمة مصغرة: فك حرفي ورفض مجموعة ناقصة."""
    expected = expected_file_names()
    assert "001001.mp3" in expected and "001000.mp3" not in expected
    assert "009000.mp3" not in expected and "002000.mp3" in expected
    assert "114006.mp3" in expected and "002286.mp3" in expected
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        good = root / "good.zip"
        with zipfile.ZipFile(good, "w") as archive:
            for name in sorted(expected):
                archive.writestr(f"hajali/{name}", b"ID3-fixture-" + name.encode())
            archive.writestr("hajali/README.txt", b"metadata ignored")
        out = root / "ayah" / "hajali"
        assert extract_teacher(good, out) == FILES_PER_TEACHER
        assert (out / "001001.mp3").read_bytes() == b"ID3-fixture-001001.mp3"
        assert verify_tree(root / "ayah", ["hajali"])
        bad = root / "bad.zip"
        with zipfile.ZipFile(bad, "w") as archive:
            archive.writestr("001001.mp3", b"only one")
        try:
            extract_teacher(bad, root / "bad-out")
        except ValueError:
            pass
        else:
            raise AssertionError("حزمة ناقصة لم ترفض")
    print("self-test: ناجح (6348 اسماً، بسملات 112، فك حرفي، رفض الناقص).")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="تجهيز مرآة آية بآية من حزم إصدار المصدر "
                    "بعد تحقق SHA256، بلا رفع وبلا تعديل صوت."
    )
    parser.add_argument("--output", type=Path, default=Path("audio/ayah"),
                        help="جذر شجرة المرآة (الافتراضي audio/ayah)")
    parser.add_argument("--cache-dir", type=Path,
                        default=Path(".ayah-mirror-cache"),
                        help="مجلد حزم zip المنزلة")
    parser.add_argument("--teachers", nargs="+", choices=list(TEACHERS),
                        help="مشايخ بعينهم بدل الثلاثة")
    parser.add_argument("--release-base", default=RELEASE_BASE,
                        help="قاعدة روابط أصول الإصدار")
    parser.add_argument("--sums-url", default=SUMS_URL,
                        help="رابط SHA256SUMS في مستودع المصدر")
    parser.add_argument("--dry-run", action="store_true",
                        help="عرض الخطة فقط: لا تنزيل ولا كتابة")
    parser.add_argument("--verify-tree", type=Path, metavar="DIR",
                        help="تحقق شجرة مرآة موجودة ثم الخروج")
    parser.add_argument("--self-test", action="store_true",
                        help="اختبار ذاتي محلي بحزمة مصغرة")
    args = parser.parse_args(argv)
    if args.self_test:
        return self_test()
    if args.verify_tree is not None:
        teachers = args.teachers or list(TEACHERS)
        return 0 if verify_tree(args.verify_tree, teachers) else 1
    return prepare(args)


if __name__ == "__main__":
    raise SystemExit(main())
