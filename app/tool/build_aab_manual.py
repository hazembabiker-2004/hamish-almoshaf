#!/usr/bin/env python3
"""بناء AAB يدوي للقياس فقط من وسائط بناء APK اليدوي، وقياس تنزيله.

هذا ليس بناء Gradle ولا AAB نشر: يجمع وحدة base من نفس وسائط آخر
بناء APK يدوي موثق (موارد proto مقلّصة بـR8 من aapt2، وdex،
ومكتبات arm64، وأصول Flutter) ثم يبني الحزمة بـbundletool الرسمي
ويوقّعها بمفتاح debug المحلي إن وجد، ويسمي الناتج صراحة
measurement-only. الغرض الوحيد إثبات شكل AAB وقياس حجم التنزيل
لكل جهاز بـbundletool مقابل هدف 24,000,000 وسقف 25,000,000 بايت
(SIZE_BUDGET.md) قبل وجود مفتاح رفع حازم. AAB النشر الحقيقي يبنى
بـtool/build_aab.sh (flutter build appbundle) موقّعاً بمفتاح الرفع
من key.properties خارج Git، ويعاد قياسه بهذا السكربت نفسه.

الاستعمال:
    python3 tool/build_aab_manual.py            # بناء يدوي + قياس
    python3 tool/build_aab_manual.py --measure <file.aab>  # قياس فقط

bundletool: من متغير BUNDLETOOL_JAR، أو
~/workspace/toolchains/bundletool/bundletool-all-*.jar، أو أمر
bundletool على PATH. لا مفتاح ولا سر في هذا السكربت: عند وجود مفتاح
الإصدار الثابت في ~/workspace/quran-app/private-signing (مخزن وكلمة
مرور في ملفين منفصلين خارج Git) يوقّع به AAB باسم release-signed
وكلمة المرور تمر عبر متغير بيئة لعملية jarsigner فقط ولا تطبع؛
وبدونه يوقّع بمفتاح debug المحلي للقياس فقط (متغيرات
HAMISH_DEBUG_KEYSTORE وHAMISH_DEBUG_ALIAS وHAMISH_DEBUG_PASS).
محتوى FCM يدخل AAB من وسائط بناء APK اليدوي نفسها متى بني بوجود
google-services.json محلياً.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

APP = Path(__file__).resolve().parent.parent
MANUAL = APP / "build" / "manual"
WORK = MANUAL / "work"
OUT_DIR = MANUAL / "aab"
TARGET_BYTES = 24_000_000
CEILING_BYTES = 25_000_000

# إعداد الحزمة كما يولده AGP تقريباً: تقسيم بالمعمارية وكثافة
# الشاشة واللغة، مكتبات أصلية غير مضغوطة في حزم الأجهزة (كما في
# APK اليدوي المقاس، محاذاة ومحملة مباشرة)، وبذرة المصحف .gz
# مخزنة بلا إعادة ضغط لأنها مضغوطة أصلاً.
BUNDLE_CONFIG = {
    "optimizations": {
        "splitsConfig": {
            "splitDimension": [
                {"value": "ABI", "negate": False},
                {"value": "SCREEN_DENSITY", "negate": False},
                {"value": "LANGUAGE", "negate": False},
            ]
        },
        "uncompressNativeLibraries": {"enabled": True},
        "uncompressDexFiles": {"enabled": False},
    },
    "compression": {"uncompressedGlob": ["**.gz"]},
}


def run(cmd: list[str], quiet: bool = False) -> str:
    print("+", " ".join(cmd))
    done = subprocess.run(cmd, capture_output=True, text=True)
    if done.stdout and not quiet:
        print(done.stdout, end="")
    if done.returncode != 0:
        if done.stderr:
            print(done.stderr, end="", file=sys.stderr)
        raise SystemExit(f"فشل الأمر ({done.returncode}): {cmd[0]}")
    return done.stdout


def bundletool_cmd() -> list[str]:
    jar = os.environ.get("BUNDLETOOL_JAR")
    if not jar:
        candidates = sorted(
            (Path.home() / "workspace/toolchains/bundletool").glob(
                "bundletool-all-*.jar"
            )
        )
        jar = str(candidates[-1]) if candidates else ""
    if jar and Path(jar).exists():
        java = shutil.which("java") or str(
            Path.home() / "workspace/toolchains/jdk/bin/java"
        )
        return [java, "-jar", jar]
    found = shutil.which("bundletool")
    if found:
        return [found]
    raise SystemExit(
        "bundletool غير موجود: ضع bundletool-all-*.jar الرسمي في "
        "~/workspace/toolchains/bundletool/ أو اضبط BUNDLETOOL_JAR"
    )


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def compression_for(name: str) -> int:
    # مكتبات أصلية وبذرة .gz مخزنة كما في APK المقاس؛ الباقي مضغوط.
    if name.endswith((".so", ".gz")):
        return zipfile.ZIP_STORED
    return zipfile.ZIP_DEFLATED


def build_base_module(base_zip: Path) -> None:
    proto_apk = WORK / "shrunk-resources-proto.ap_"
    unsigned_apk = WORK / "unsigned.apk"
    for needed in (proto_apk, unsigned_apk):
        if not needed.exists():
            raise SystemExit(
                f"وسيط بناء يدوي مفقود: {needed} — ابن APK اليدوي أولاً"
            )
    written: set[str] = set()
    with zipfile.ZipFile(base_zip, "w", compresslevel=9) as out:
        # موارد proto المقلّصة: مانيفست proto وresources.pb وres.
        with zipfile.ZipFile(proto_apk) as proto:
            for item in proto.infolist():
                if item.filename == "AndroidManifest.xml":
                    arc = "manifest/AndroidManifest.xml"
                elif item.filename == "resources.pb":
                    arc = "resources.pb"
                elif item.filename.startswith("res/"):
                    arc = item.filename
                else:
                    continue
                out.writestr(
                    zipfile.ZipInfo(arc),
                    proto.read(item.filename),
                    compress_type=compression_for(arc),
                )
                written.add(arc)
        # من APK اليدوي غير الموقّع نفسه: dex ومكتبات وأصول وخدمات.
        with zipfile.ZipFile(unsigned_apk) as apk:
            for item in apk.infolist():
                name = item.filename
                if name == "classes.dex":
                    arc = "dex/classes.dex"
                elif name.startswith(("lib/", "assets/")):
                    arc = name
                elif name.startswith("META-INF/services/"):
                    arc = "root/" + name
                else:
                    continue  # المانيفست والموارد من proto أعلاه
                out.writestr(
                    zipfile.ZipInfo(arc),
                    apk.read(name),
                    compress_type=compression_for(arc),
                )
                written.add(arc)
    required = {
        "manifest/AndroidManifest.xml",
        "resources.pb",
        "dex/classes.dex",
        "lib/arm64-v8a/libflutter.so",
        "lib/arm64-v8a/libapp.so",
    }
    missing = sorted(required - written)
    if missing:
        raise SystemExit(f"وحدة base ناقصة: {missing}")
    print(f"base.zip: {len(written)} مدخلاً، {base_zip.stat().st_size} بايت")


PRIVATE_SIGNING = Path.home() / "workspace/quran-app/private-signing"


def sign_release(aab: Path) -> str | None:
    """توقيع JAR بمفتاح الإصدار الثابت إن وجد؛ None عند غيابه.

    كلمة المرور تقرأ من ملفها المنفصل وتمر لعمليتي keytool وjarsigner
    عبر متغير بيئة فقط: لا تطبع ولا تدخل argv ولا أي ملف في الشجرة.
    """
    keystore = PRIVATE_SIGNING / "hamish-release.keystore"
    password_file = PRIVATE_SIGNING / "key-password.txt"
    if not (keystore.exists() and password_file.exists()):
        return None
    env = dict(os.environ)
    env["HAMISH_KS_PASS"] = password_file.read_text(encoding="utf-8").strip()
    keytool = shutil.which("keytool") or str(
        Path.home() / "workspace/toolchains/jdk/bin/keytool"
    )
    listed = subprocess.run(
        [keytool, "-list", "-keystore", str(keystore),
         "-storepass:env", "HAMISH_KS_PASS"],
        capture_output=True, text=True, env=env,
    )
    alias = None
    for line in listed.stdout.splitlines():
        if "PrivateKeyEntry" in line:
            alias = line.split(",")[0].strip()
            break
    if listed.returncode != 0 or not alias:
        raise SystemExit("تعذر اكتشاف اسم مفتاح الإصدار في المخزن الثابت")
    jarsigner = shutil.which("jarsigner") or str(
        Path.home() / "workspace/toolchains/jdk/bin/jarsigner"
    )
    print("+", jarsigner, "-keystore", keystore,
          "-storepass:env HAMISH_KS_PASS -keypass:env HAMISH_KS_PASS",
          aab, alias)
    done = subprocess.run(
        [jarsigner, "-keystore", str(keystore),
         "-storepass:env", "HAMISH_KS_PASS",
         "-keypass:env", "HAMISH_KS_PASS", str(aab), alias],
        capture_output=True, text=True, env=env,
    )
    if done.returncode != 0:
        print(done.stderr, end="", file=sys.stderr)
        raise SystemExit(f"فشل توقيع AAB بمفتاح الإصدار ({done.returncode})")
    return f"موقّع بمفتاح الإصدار الثابت (alias {alias})"


def sign_debug(aab: Path) -> str:
    """توقيع JAR بمفتاح debug المحلي للقياس فقط؛ يعيد وصف التوقيع."""
    keystore = Path(
        os.environ.get(
            "HAMISH_DEBUG_KEYSTORE", str(WORK / "debug.keystore")
        )
    )
    if not keystore.exists():
        return "غير موقّع (لا مفتاح debug محلي) — للقياس فقط"
    jarsigner = shutil.which("jarsigner") or str(
        Path.home() / "workspace/toolchains/jdk/bin/jarsigner"
    )
    alias = os.environ.get("HAMISH_DEBUG_ALIAS", "androiddebugkey")
    # كلمة مفتاح debug العامة الافتراضية، ليست سراً ولا مفتاح نشر.
    debug_pass = os.environ.get("HAMISH_DEBUG_PASS", "android")
    run(
        [
            jarsigner,
            "-keystore", str(keystore),
            "-storepass", debug_pass,
            "-keypass", debug_pass,
            str(aab),
            alias,
        ]
    )
    return "موقّع بمفتاح debug المحلي — للقياس فقط، لا يصلح للنشر"


def measure(aab: Path) -> int:
    """قياس حجم تنزيل كل جهاز بـbundletool مقابل الهدف والسقف."""
    bt = bundletool_cmd()
    run(bt + ["validate", f"--bundle={aab}"], quiet=True)
    print("bundletool validate: ناجح")
    apks = aab.with_suffix(".apks")
    run(
        bt
        + [
            "build-apks",
            f"--bundle={aab}",
            f"--output={apks}",
            "--overwrite",
        ]
    )
    table = run(
        bt
        + [
            "get-size",
            "total",
            f"--apks={apks}",
            "--dimensions=ABI,SCREEN_DENSITY,LANGUAGE",
        ],
        quiet=True,
    )
    # أعمدة الجدول: ABI,SCREEN_DENSITY,LANGUAGE,MIN,MAX وحجم
    # التنزيل المضغوط كما يقدره bundletool لتسليم Play. يلخص
    # الجدول كله (مئات التركيبات) بأكبر وأصغر قيمة وسطر الأكبر.
    rows: list[tuple[int, str]] = []
    for line in table.splitlines():
        parts = [part.strip() for part in line.split(",")]
        if parts and parts[-1].isdigit():
            rows.append((int(parts[-1]), line.strip()))
    sizes = [size for size, _ in rows]
    if rows:
        print("أكبر تركيبة:", max(rows)[1])
        print("أصغر تركيبة:", min(rows)[1])
    if not sizes:
        raise SystemExit("لم يقرأ أي حجم من مخرجات bundletool get-size")
    biggest = max(sizes)
    print(f"AAB: {aab} ({aab.stat().st_size} بايت)")
    print(f"SHA-256: {sha256(aab)}")
    print(
        f"حجم التنزيل لكل جهاز: أكبر قيمة {biggest} بايت من "
        f"{len(sizes)} تركيبة (معمارية/كثافة/لغة)؛ "
        f"الهدف {TARGET_BYTES} والسقف {CEILING_BYTES}"
    )
    if biggest > CEILING_BYTES:
        print("بوابة الحجم: فشل — تجاوز سقف 25,000,000 بايت")
        return 1
    if biggest > TARGET_BYTES:
        print("بوابة الحجم: فوق هدف 24,000,000 وتحت السقف — إنذار")
    else:
        print(
            f"بوابة الحجم: ناجح — تحت الهدف بهامش "
            f"{TARGET_BYTES - biggest} بايت وتحت السقف بهامش "
            f"{CEILING_BYTES - biggest} بايت"
        )
    return 0


def build_manual_aab() -> Path:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    base_zip = OUT_DIR / "base.zip"
    config = OUT_DIR / "BundleConfig.json"
    release = (PRIVATE_SIGNING / "hamish-release.keystore").exists() and (
        PRIVATE_SIGNING / "key-password.txt"
    ).exists()
    aab = OUT_DIR / (
        "hamish-almushaf-0.1.1-release-signed.aab"
        if release
        else "hamish-almushaf-0.1.1-debug-signed-measurement-only.aab"
    )
    build_base_module(base_zip)
    config.write_text(json.dumps(BUNDLE_CONFIG, indent=2), encoding="utf-8")
    if aab.exists():
        aab.unlink()
    run(
        bundletool_cmd()
        + [
            "build-bundle",
            f"--modules={base_zip}",
            f"--output={aab}",
            f"--config={config}",
        ]
    )
    print("التوقيع:", sign_release(aab) or sign_debug(aab))
    return aab


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--measure",
        type=Path,
        help="قياس AAB موجود فقط (مثلاً ناتج flutter build appbundle)",
    )
    args = parser.parse_args()
    aab = args.measure if args.measure else build_manual_aab()
    if not aab.exists():
        raise SystemExit(f"ملف AAB غير موجود: {aab}")
    return measure(aab)


if __name__ == "__main__":
    raise SystemExit(main())
