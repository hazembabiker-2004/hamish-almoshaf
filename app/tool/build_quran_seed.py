#!/usr/bin/env python3
"""مولّد قاعدة بذرة المصحف «هامش المصحف» من Tanzil الرسمي — خطوة بناء فقط.

ينزّل الملفات الثلاثة الرسمية أو يقرؤها من data-staging، يتحقق من
البصمات المثبتة والبنية آية آية، يبني SQLite بالمخطط الموثق في
TANZIL_SLICE.md (meta/surahs/ayahs/divisions) مع نسبة Tanzil وإشعاري
الحقوق كاملين في meta، يضغط gzip-9 حتمياً، ويقيس مقابل بند 1.3MB.
أي اختلاف في النص أو البنية أو البصمات أو الحجم يوقف البناء بخروج 1
ولا يستبدل مخرجاً سابقاً سليماً (بناء في ملفات مؤقتة ثم استبدال ذري).

لا نص قرآني في هذا الملف ولا في المستودع: النص يدخل وقت البناء فقط
من Tanzil ويسكن القاعدة المولدة. القاعدة المولدة أصل بناء لا يدفع
إلى Git؛ خطوة البناء تولدها إلى assets/ قبل بناء التطبيق.

المصادر الرسمية المثبتة:
  النص العثماني 1.1 (علامات وقف وسجدة):
    https://tanzil.net/pub/download/index.php?quranType=uthmani
      &outType=txt-2&agree=true&marks=true&sajdah=true
  النص البسيط النظيف 1.1 (بحث فقط، لا يعرض بدل العثماني):
    https://tanzil.net/pub/download/index.php?quranType=simple-clean
      &outType=txt-2&agree=true
  البيانات الوصفية 1.0:
    https://tanzil.net/res/text/metadata/quran-data.xml

الترخيص: Creative Commons Attribution 3.0 مع شروط Tanzil — نسخ حرفي
فقط دون تغيير النص، ذكر Tanzil Project، رابط tanzil.net، وإبقاء
إشعار الحقوق كاملاً (يستخرج من الملفين المصدرين إلى meta حرفياً).

الاستعمال:
    python3 tool/build_quran_seed.py                  # staging إن وجد، وإلا تنزيل
    python3 tool/build_quran_seed.py --source download
    python3 tool/build_quran_seed.py --source staging --staging DIR
    python3 tool/build_quran_seed.py --out assets/quran_seed.db.gz
    python3 tool/build_quran_seed.py --json report.json

المخرجان: <out> مضغوطاً و<out بلا .gz> قاعدة خاماً للفحص، وتقرير JSON
على stdout. رمز الخروج: 0 نجاح كل البوابات، 1 اختلاف/فشل بوابة،
2 خطأ استعمال أو ملفات ناقصة أو شبكة.
"""

from __future__ import annotations

import argparse
import bisect
import gzip
import hashlib
import json
import os
import re
import sqlite3
import sys
import tempfile
import unicodedata
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

BUDGET_BYTES = 1_300_000  # بند نص المصحف وبياناته وفهرس بحثه (SIZE_BUDGET.md)
SCHEMA_VERSION = 1
APPLICATION_ID = 1212498248  # 'HMSH'

SOURCES = {
    "quran-uthmani.txt": (
        "https://tanzil.net/pub/download/index.php?quranType=uthmani"
        "&outType=txt-2&agree=true&marks=true&sajdah=true"),
    "quran-simple-clean.txt": (
        "https://tanzil.net/pub/download/index.php?quranType=simple-clean"
        "&outType=txt-2&agree=true"),
    "quran-data.xml": "https://tanzil.net/res/text/metadata/quran-data.xml",
}

# بصمات مثبتة من جلب 2026-12-28 وقياس TANZIL_SLICE.md §1. بصمة النص
# وحده مرساة صلبة؛ بصمة الملف الكاملة قد تتغير بتغير سنة إشعار الحقوق
# وحده، فتُقبل عندها فقط إن تطابقت بصمة النص وبصمة الإشعار بعد تطبيع
# السنة، وتسجل تحذيراً في التقرير (--strict-file-hash يجعلها فشلاً).
PINNED_FILE_SHA256 = {
    "quran-uthmani.txt":
        "18c719bb3ba26d32ef457f40dad77cd28c4c5a34156833e26a8e5fcfdd246fb1",
    "quran-simple-clean.txt":
        "228df2a717671aeb9d2ff573002bd28d6b3f973f4bc7153554e3a81663d67610",
    "quran-data.xml":
        "8867c1d88191472adec9db694b3cd9f135b1a2ef580574d32cf888dcb22c5c7a",
}
PINNED_TEXT_SHA256 = {
    "quran-uthmani.txt":
        "47559e856366de0870640764d97b0d0a50d34238f12a1da73cf737b29983834e",
    "quran-simple-clean.txt":
        "375934722ccbfab0d97754df464deac0dcffe962dc0632cc1ce5c6ca25dcea67",
}
PINNED_NOTICE_SHA256_YEAR_NORMALIZED = {
    "quran-uthmani.txt":
        "d91801c1126c85136faeedfe2e5b0d39fd51cd09318f6f66cb8f440fc198fc3a",
    "quran-simple-clean.txt":
        "423f5c0a2a2db5d1b3f24025a3de462c06c46566fa6ad73327cf7e31f104b9be",
}
EXPECTED = {"surahs": 114, "ayahs": 6236, "juzs": 30, "hizb_quarters": 240,
            "manzils": 7, "rukus": 556, "pages": 604, "sajdas": 15,
            "meccan": 86, "medinan": 28, "divisions_rows": 1437}
# مواضع بحث مثبتة من البيانات نفسها (عبارة جزئية على مطبّع البسيط النظيف).
EXPECTED_SEARCH = {
    "اياك نعبد": ["1:5"],
    "اقيموا الصلاه": ["2:43", "2:83", "2:110", "4:77", "4:103", "6:72",
                      "10:87", "22:78", "24:56", "30:31", "58:13", "73:20"],
}

# ------------------------------------------------------------ تطبيع البحث
# الخوارزمية نفسها الموثقة في TANZIL_SLICE.md §5 والمطلوب تطابقها في
# Dart: تطبق على استعلام المستخدم ونسخة ذاكرة من search_text فقط،
# ولا تطبق أبداً على النص العثماني المعروض ولا تخزن بدله.
_DIACRITICS = re.compile("[ً-ٰٟۖ-ۭـ]")
_UNIFY = str.maketrans({
    "إ": "ا", "أ": "ا", "آ": "ا", "ٱ": "ا", "ٰ": "",
    "ؤ": "و", "ئ": "ي", "ى": "ي", "ة": "ه",
})
_PUNCT = re.compile(r"[^\w\s]", re.UNICODE)


def normalize_arabic(text: str) -> str:
    text = unicodedata.normalize("NFC", text)
    text = _DIACRITICS.sub("", text).translate(_UNIFY)
    text = _PUNCT.sub(" ", text)
    return " ".join(text.split())


# ------------------------------------------------------------ أدوات وبوابات
class GateFailure(Exception):
    """اختلاف يوقف البناء: لا مخرج جديد يستبدل السابق."""


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def require(condition: bool, message: str) -> None:
    if not condition:
        raise GateFailure(message)


def parse_txt2(data: bytes, name: str) -> tuple[list[tuple[int, int, str]], str]:
    try:
        text = data.decode("utf-8")
    except UnicodeDecodeError as exc:
        raise GateFailure(f"{name}: ليس UTF-8 صالحاً ({exc})") from exc
    rows: list[tuple[int, int, str]] = []
    notice: list[str] = []
    for line in text.splitlines():
        if line.startswith("#"):
            notice.append(line.lstrip("# ").rstrip())
        elif line.strip():
            parts = line.split("|", 2)
            require(len(parts) == 3 and parts[2] != "",
                    f"{name}: سطر آية مشوه: {line[:40]!r}")
            rows.append((int(parts[0]), int(parts[1]), parts[2]))
    require(bool(notice), f"{name}: إشعار الحقوق غائب")
    return rows, "\n".join(notice)


def parse_metadata(data: bytes) -> dict:
    try:
        root = ET.fromstring(data)
    except ET.ParseError as exc:
        raise GateFailure(f"quran-data.xml: XML مشوه ({exc})") from exc
    meta: dict = {"attrs": dict(root.attrib)}
    for section in root:
        meta[section.tag] = [dict(el.attrib) for el in section]
    return meta


def download(url: str) -> bytes:
    request = urllib.request.Request(
        url, headers={"User-Agent": "hamish-almushaf-seed-builder/1"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read()


def obtain_sources(source: str, staging: Path,
                   strict_file_hash: bool) -> tuple[dict[str, bytes], list[str]]:
    """يعيد بايتات الملفات الثلاثة بعد بوابة البصمات، وتحذيرات مسجلة."""
    warnings: list[str] = []
    present = {name: (staging / name).is_file() for name in SOURCES}
    use_download = source == "download" or (
        source == "auto" and not all(present.values()))
    raw: dict[str, bytes] = {}
    for name, url in SOURCES.items():
        if use_download:
            try:
                raw[name] = download(url)
            except OSError as exc:
                raise GateFailure(f"تنزيل {name} من المصدر الرسمي فشل: {exc}") \
                    from exc
        else:
            path = staging / name
            if not path.is_file():
                print(f"ملف ناقص في staging: {path}\n"
                      "استعمل --source download للتنزيل الرسمي.",
                      file=sys.stderr)
                raise SystemExit(2)
            raw[name] = path.read_bytes()

    # بوابة البصمات قبل أي استعمال، وقبل كتابة المنزّل إلى staging.
    for name, data in raw.items():
        digest = sha256_bytes(data)
        if digest == PINNED_FILE_SHA256[name]:
            continue
        if name in PINNED_TEXT_SHA256:  # ملفا النص: استثناء سنة الإشعار فقط
            rows, notice = parse_txt2(data, name)
            text_digest = sha256_bytes(
                "\n".join(t for _, _, t in rows).encode())
            notice_digest = sha256_bytes(
                re.sub(r"2007-\d{4}", "2007-YYYY", notice).encode())
            year_only = (
                text_digest == PINNED_TEXT_SHA256[name]
                and notice_digest
                == PINNED_NOTICE_SHA256_YEAR_NORMALIZED[name])
            if year_only and not strict_file_hash:
                warnings.append(
                    f"{name}: بصمة الملف {digest} تختلف عن المثبتة بسنة "
                    "إشعار الحقوق فقط؛ بصمتا النص والإشعار المطبّع مطابقتان")
                continue
        raise GateFailure(
            f"{name}: بصمة SHA-256 {digest} لا تطابق المثبتة "
            f"{PINNED_FILE_SHA256[name]} — توقف، لا تحديث صامت للنص")

    if use_download:  # لا يكتب إلى staging إلا ما اجتاز البصمات
        staging.mkdir(parents=True, exist_ok=True)
        for name, data in raw.items():
            tmp = staging / f".{name}.tmp"
            tmp.write_bytes(data)
            os.replace(tmp, staging / name)
    return raw, warnings


def verify_structure(uthmani, simple, notice_u, notice_s, meta) -> dict:
    """كل فحوص البنية الموثقة؛ أي اختلاف GateFailure."""
    for label, notice in (("uthmani", notice_u), ("simple-clean", notice_s)):
        for needle in ("Version 1.1", "Creative Commons Attribution 3.0",
                       "CHANGING IT IS NOT ALLOWED", "Tanzil Project",
                       "tanzil.net"):
            require(needle in notice, f"إشعار {label}: غائب «{needle}»")
    require(meta["attrs"].get("version") == "1.0",
            f"إصدار البيانات الوصفية ليس 1.0: {meta['attrs']}")
    require(meta["attrs"].get("license") == "cc-by",
            f"ترخيص البيانات الوصفية ليس cc-by: {meta['attrs']}")

    suras = meta["suras"]
    counts = {"surahs": len(suras), "ayahs": len(uthmani),
              "juzs": len(meta["juzs"]), "hizb_quarters": len(meta["hizbs"]),
              "manzils": len(meta["manzils"]), "rukus": len(meta["rukus"]),
              "pages": len(meta["pages"]), "sajdas": len(meta["sajdas"]),
              "meccan": sum(s["type"] == "Meccan" for s in suras),
              "medinan": sum(s["type"] == "Medinan" for s in suras)}
    for key, expected in EXPECTED.items():
        if key in counts:
            require(counts[key] == expected,
                    f"عدد {key}: {counts[key]} لا {expected}")
    require(len(simple) == EXPECTED["ayahs"],
            f"آيات البسيط النظيف {len(simple)} لا {EXPECTED['ayahs']}")
    require(sum(int(s["ayas"]) for s in suras) == EXPECTED["ayahs"],
            "مجموع آيات السور في البيانات الوصفية لا يساوي 6236")
    require(sum(int(s["rukus"]) for s in suras) == EXPECTED["rukus"],
            "مجموع ركوع السور لا يساوي 556")
    require(sorted(int(s["order"]) for s in suras) == list(range(1, 115)),
            "ترتيب النزول ليس تبديلاً كاملاً 1..114")
    sajda_types = {t: sum(s["type"] == t for s in meta["sajdas"])
                   for t in ("recommended", "obligatory")}
    require(sajda_types == {"recommended": 11, "obligatory": 4},
            f"أنواع السجدات {sajda_types} لا مستحبة 11 وواجبة 4")

    coords = [(s, a) for s, a, _ in uthmani]
    require(coords == [(s, a) for s, a, _ in simple],
            "تسلسل إحداثيات العثماني والبسيط النظيف مختلف")
    expected_coords: list[tuple[int, int]] = []
    for sura in suras:
        require(int(sura["start"]) == len(expected_coords),
                f"إزاحة بداية السورة {sura['index']} لا تطابق التسلسل")
        expected_coords += [(int(sura["index"]), a)
                            for a in range(1, int(sura["ayas"]) + 1)]
    require(coords == expected_coords,
            "تسلسل الآيات لا يطابق البيانات الوصفية آية آية")

    index_of = {coord: i + 1 for i, coord in enumerate(coords)}
    starts: dict[str, list[int]] = {}
    for kind, section in (("juz", "juzs"), ("hizb_quarter", "hizbs"),
                          ("manzil", "manzils"), ("ruku", "rukus"),
                          ("page", "pages")):
        starts[kind] = [index_of[(int(e["sura"]), int(e["aya"]))]
                        for e in meta[section]]
        require(starts[kind] == sorted(starts[kind])
                and starts[kind][0] == 1
                and starts[kind][-1] <= EXPECTED["ayahs"],
                f"تقسيم {kind} غير رتيب أو خارج النطاق")
    for sajda in meta["sajdas"]:
        require((int(sajda["sura"]), int(sajda["aya"])) in index_of,
                f"سجدة عند إحداثية غير موجودة: {sajda}")

    # البسملة مدمجة في الآية الأولى كما نزلت (112 سورة؛ التوبة بلا،
    # والفاتحة بسملتها آيتها الأولى، والتين والقدر بصورة إدغام حرفية).
    basmala_u, basmala_s = uthmani[0][2], simple[0][2]
    firsts = {s: t for s, a, t in uthmani if a == 1}
    firsts_s = {s: t for s, a, t in simple if a == 1}
    prefixed = sum(t.startswith(basmala_u + " ")
                   for s, t in firsts.items() if s != 1)
    variant = sorted(
        s for s, t in firsts.items()
        if s not in (1, 9) and not t.startswith(basmala_u + " ")
        and normalize_arabic(" ".join(t.split()[:4]))
        == normalize_arabic(basmala_u))
    require(prefixed + len(variant) == 112 and variant == [95, 97]
            and sum(t.startswith(basmala_s + " ")
                    for s, t in firsts_s.items() if s != 1) == 112
            and not firsts[9].startswith(basmala_u),
            "بنية البسملة المدمجة مختلفة عن الموثق (112، إدغام 95 و97)")

    for name, rows in (("quran-uthmani.txt", uthmani),
                       ("quran-simple-clean.txt", simple)):
        digest = sha256_bytes("\n".join(t for _, _, t in rows).encode())
        require(digest == PINNED_TEXT_SHA256[name],
                f"{name}: بصمة النص وحده {digest} لا تطابق المثبتة")
    return {"counts": counts, "sajda_types": sajda_types,
            "basmala_variant_surahs": variant, "starts": starts,
            "index_of": index_of}


# ------------------------------------------------------------ بناء القاعدة
SEED_SCHEMA = """
CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL) WITHOUT ROWID;
CREATE TABLE surahs (
  id INTEGER PRIMARY KEY, ayah_count INTEGER NOT NULL,
  start_ayah_id INTEGER NOT NULL,
  name_ar TEXT NOT NULL, name_translit TEXT NOT NULL, name_en TEXT NOT NULL,
  revelation_type TEXT NOT NULL CHECK (revelation_type IN ('Meccan','Medinan')),
  revelation_order INTEGER NOT NULL, ruku_count INTEGER NOT NULL);
CREATE TABLE ayahs (
  id INTEGER PRIMARY KEY,
  surah_id INTEGER NOT NULL REFERENCES surahs(id),
  ayah_no INTEGER NOT NULL,
  text_uthmani TEXT NOT NULL,
  search_text TEXT NOT NULL,
  juz INTEGER NOT NULL, hizb_quarter INTEGER NOT NULL,
  manzil INTEGER NOT NULL, ruku INTEGER NOT NULL, page INTEGER NOT NULL,
  sajdah_type TEXT CHECK (sajdah_type IN ('recommended','obligatory')));
CREATE TABLE divisions (
  kind TEXT NOT NULL, idx INTEGER NOT NULL, start_ayah_id INTEGER NOT NULL,
  PRIMARY KEY (kind, idx)) WITHOUT ROWID;
"""


def division_of(starts: list[int], ayah_id: int) -> int:
    return bisect.bisect_right(starts, ayah_id)


def build_database(path: Path, uthmani, simple, notice_u, notice_s,
                   meta, structure: dict, file_hashes: dict[str, str]) -> None:
    starts = structure["starts"]
    conn = sqlite3.connect(path)
    try:
        conn.executescript(
            "PRAGMA page_size=4096; PRAGMA journal_mode=DELETE;"
            "PRAGMA synchronous=OFF; PRAGMA foreign_keys=ON;")
        conn.executescript(SEED_SCHEMA)
        meta_rows = [
            ("schema_version", str(SCHEMA_VERSION)),
            ("source", "Tanzil Project"),
            ("source_url", "https://tanzil.net"),
            ("updates_url", "http://tanzil.net/updates/"),
            ("text_version", "Uthmani 1.1; Simple Clean 1.1 (search only)"),
            ("metadata_version", "1.0"),
            ("license", "Creative Commons Attribution 3.0"),
            ("metadata_license",
             "cc-by (version not stated in quran-data.xml 1.0)"),
            ("metadata_copyright", meta["attrs"].get("copyright", "")),
            ("terms", "verbatim copies only; changing the text is not "
                      "allowed; attribution to Tanzil Project and a link "
                      "to tanzil.net are required; the copyright notice "
                      "shall be included in all verbatim copies and "
                      "reproduced appropriately in derived files"),
            ("attribution_ar",
             "نص القرآن الكريم: مشروع Tanzil — النص العثماني، الإصدار "
             "1.1، منسوخ حرفياً دون أي تغيير. المصدر: https://tanzil.net "
             "— الترخيص: Creative Commons Attribution 3.0. بيانات بنية "
             "المصحف (السور والأجزاء والصفحات والسجدات): Tanzil، "
             "الإصدار 1.0، CC BY."),
            ("attribution_en",
             "Quran text: Tanzil Project — Uthmani text, version 1.1, "
             "copied verbatim without any change. Source: "
             "https://tanzil.net — License: Creative Commons "
             "Attribution 3.0. Mushaf structure metadata: Tanzil, "
             "version 1.0, CC BY."),
            # إشعارا الحقوق كاملين حرفياً من الملفين المصدرين.
            ("copyright_notice_uthmani", notice_u),
            ("copyright_notice_simple_clean", notice_s),
        ]
        for name in SOURCES:
            meta_rows.append((f"sha256_file:{name}", file_hashes[name]))
            meta_rows.append((f"source_url:{name}", SOURCES[name]))
        for name, digest in PINNED_TEXT_SHA256.items():
            meta_rows.append((f"sha256_text:{name}", digest))
        conn.executemany("INSERT INTO meta VALUES (?,?)", meta_rows)
        conn.executemany(
            "INSERT INTO surahs VALUES (?,?,?,?,?,?,?,?,?)",
            [(int(s["index"]), int(s["ayas"]), int(s["start"]) + 1,
              s["name"], s["tname"], s["ename"], s["type"],
              int(s["order"]), int(s["rukus"])) for s in meta["suras"]])
        for kind in ("juz", "hizb_quarter", "manzil", "ruku", "page"):
            conn.executemany(
                "INSERT INTO divisions VALUES (?,?,?)",
                [(kind, i + 1, start)
                 for i, start in enumerate(starts[kind])])
        sajdah = {(int(s["sura"]), int(s["aya"])): s["type"]
                  for s in meta["sajdas"]}
        simple_text = {(s, a): t for s, a, t in simple}
        conn.executemany(
            "INSERT INTO ayahs VALUES (?,?,?,?,?,?,?,?,?,?,?)",
            [(ayah_id, surah, ayah, text, simple_text[(surah, ayah)],
              division_of(starts["juz"], ayah_id),
              division_of(starts["hizb_quarter"], ayah_id),
              division_of(starts["manzil"], ayah_id),
              division_of(starts["ruku"], ayah_id),
              division_of(starts["page"], ayah_id),
              sajdah.get((surah, ayah)))
             for ayah_id, (surah, ayah, text) in enumerate(uthmani, start=1)])
        conn.execute(f"PRAGMA application_id={APPLICATION_ID}")
        conn.execute(f"PRAGMA user_version={SCHEMA_VERSION}")
        conn.commit()
        conn.execute("VACUUM")
        conn.commit()
    finally:
        conn.close()


def verify_database(path: Path, uthmani, simple, notice_u, notice_s,
                    meta, structure: dict) -> dict:
    """إعادة فتح للقراءة فقط وفحص كل صف مقابل المصدر حرفاً حرفاً."""
    conn = sqlite3.connect(f"file:{path}?mode=ro", uri=True)
    try:
        integrity = conn.execute("PRAGMA integrity_check").fetchone()[0]
        require(integrity == "ok", f"integrity_check: {integrity}")
        fk = conn.execute("PRAGMA foreign_key_check").fetchall()
        require(not fk, f"foreign_key_check: {len(fk)} مخالفة")
        require(conn.execute("PRAGMA user_version").fetchone()[0]
                == SCHEMA_VERSION, "user_version مختلف")
        require(conn.execute("PRAGMA application_id").fetchone()[0]
                == APPLICATION_ID, "application_id مختلف")
        require(conn.execute("PRAGMA page_size").fetchone()[0] == 4096,
                "page_size مختلف")
        rows = {table: conn.execute(
            f"SELECT COUNT(*) FROM {table}").fetchone()[0]
            for table in ("meta", "surahs", "ayahs", "divisions")}
        require(rows["surahs"] == EXPECTED["surahs"]
                and rows["ayahs"] == EXPECTED["ayahs"]
                and rows["divisions"] == EXPECTED["divisions_rows"],
                f"أعداد صفوف القاعدة مختلفة: {rows}")
        stored = conn.execute(
            "SELECT id, surah_id, ayah_no, text_uthmani, search_text, "
            "juz, hizb_quarter, manzil, ruku, page, sajdah_type "
            "FROM ayahs ORDER BY id").fetchall()
        starts = structure["starts"]
        sajdah = {(int(s["sura"]), int(s["aya"])): s["type"]
                  for s in meta["sajdas"]}
        simple_text = {(s, a): t for s, a, t in simple}
        for ayah_id, (surah, ayah, text) in enumerate(uthmani, start=1):
            expected = (ayah_id, surah, ayah, text,
                        simple_text[(surah, ayah)],
                        division_of(starts["juz"], ayah_id),
                        division_of(starts["hizb_quarter"], ayah_id),
                        division_of(starts["manzil"], ayah_id),
                        division_of(starts["ruku"], ayah_id),
                        division_of(starts["page"], ayah_id),
                        sajdah.get((surah, ayah)))
            require(stored[ayah_id - 1] == expected,
                    f"صف الآية {surah}:{ayah} في القاعدة يختلف عن المصدر")
        stored_surahs = conn.execute(
            "SELECT * FROM surahs ORDER BY id").fetchall()
        for row, sura in zip(stored_surahs, meta["suras"]):
            require(row == (int(sura["index"]), int(sura["ayas"]),
                            int(sura["start"]) + 1, sura["name"],
                            sura["tname"], sura["ename"], sura["type"],
                            int(sura["order"]), int(sura["rukus"])),
                    f"صف السورة {sura['index']} يختلف عن البيانات الوصفية")
        stored_divisions = conn.execute(
            "SELECT kind, idx, start_ayah_id FROM divisions").fetchall()
        expected_divisions = {
            (kind, i + 1, start)
            for kind, kind_starts in starts.items()
            for i, start in enumerate(kind_starts)}
        require(set(stored_divisions) == expected_divisions,
                "صفوف divisions تختلف عن البيانات الوصفية")
        meta_map = dict(conn.execute("SELECT key, value FROM meta"))
        require(meta_map.get("copyright_notice_uthmani") == notice_u
                and meta_map.get("copyright_notice_simple_clean") == notice_s,
                "إشعارا الحقوق في meta لا يطابقان المصدر حرفياً")
        for needle in ("Tanzil", "https://tanzil.net",
                       "Creative Commons Attribution 3.0"):
            require(needle in meta_map.get("attribution_ar", "")
                    and needle in meta_map.get("attribution_en", ""),
                    f"النسبة في meta ناقصة: {needle}")
        # بحث العبارة الجزئية على مطبّع search_text المخزن نفسه.
        normalized = [normalize_arabic(row[4]) for row in stored]
        search: dict[str, list[str]] = {}
        for query, expected_hits in EXPECTED_SEARCH.items():
            needle = normalize_arabic(query)
            hits = [f"{stored[i][1]}:{stored[i][2]}"
                    for i, text in enumerate(normalized) if needle in text]
            require(hits == expected_hits,
                    f"بحث «{query}»: {hits} لا الموثق {expected_hits}")
            search[query] = hits
        return {"integrity_check": integrity,
                "foreign_key_violations": len(fk), "row_counts": rows,
                "search": search}
    finally:
        conn.close()


# ------------------------------------------------------------ تشغيل
def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    app_root = Path(__file__).resolve().parent.parent
    parser.add_argument("--source", choices=("auto", "staging", "download"),
                        default="auto",
                        help="auto: staging إن اكتمل وإلا تنزيل رسمي")
    parser.add_argument("--staging", type=Path,
                        default=app_root.parent / "data-staging")
    parser.add_argument("--out", type=Path,
                        default=app_root.parent / "data-staging"
                        / "quran_seed.db.gz",
                        help="مسار الأصل المضغوط؛ القاعدة الخام بجواره")
    parser.add_argument("--strict-file-hash", action="store_true",
                        help="فشل عند اختلاف بصمة الملف ولو بسنة الإشعار")
    parser.add_argument("--json", type=Path, help="كتابة التقرير JSON هنا")
    args = parser.parse_args(argv)

    out_gz = args.out if args.out.suffix == ".gz" \
        else args.out.with_suffix(args.out.suffix + ".gz")
    out_db = out_gz.with_suffix("")  # quran_seed.db
    try:
        raw, warnings = obtain_sources(args.source, args.staging,
                                       args.strict_file_hash)
        uthmani, notice_u = parse_txt2(raw["quran-uthmani.txt"],
                                       "quran-uthmani.txt")
        simple, notice_s = parse_txt2(raw["quran-simple-clean.txt"],
                                      "quran-simple-clean.txt")
        meta = parse_metadata(raw["quran-data.xml"])
        structure = verify_structure(uthmani, simple, notice_u, notice_s,
                                     meta)
        file_hashes = {name: sha256_bytes(data)
                       for name, data in raw.items()}

        out_gz.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=out_gz.parent) as tmp_dir:
            tmp_db = Path(tmp_dir) / "quran_seed.db"
            build_database(tmp_db, uthmani, simple, notice_u, notice_s,
                           meta, structure, file_hashes)
            verification = verify_database(tmp_db, uthmani, simple,
                                           notice_u, notice_s, meta,
                                           structure)
            # تطبيع رقم إصدار SQLite في الترويسة (بايتات 96-99) حتى
            # تكون البصمة ثابتة عبر إصدارات SQLite في CI والمحلي.
            raw_db = bytearray(tmp_db.read_bytes())
            raw_db[96:100] = b"\x00\x00\x00\x00"
            tmp_db.write_bytes(bytes(raw_db))
            db_bytes = tmp_db.read_bytes()
            # gzip حتمي: mtime=0 وبلا اسم ملف، فالبصمة ثابتة عبر البناءات.
            gz_bytes = gzip.compress(db_bytes, compresslevel=9, mtime=0)
            require(len(gz_bytes) <= BUDGET_BYTES,
                    f"الأصل المضغوط {len(gz_bytes)} بايت يتجاوز بند "
                    f"{BUDGET_BYTES} — فشل البناء")
            require(gzip.decompress(gz_bytes) == db_bytes,
                    "فك ضغط الأصل لا يعيد القاعدة حرفياً")
            # استبدال ذري بعد نجاح كل البوابات فقط.
            staged_db = out_db.with_suffix(".db.tmp")
            staged_gz = out_gz.with_suffix(".gz.tmp")
            staged_db.write_bytes(db_bytes)
            staged_gz.write_bytes(gz_bytes)
            os.replace(staged_db, out_db)
            os.replace(staged_gz, out_gz)
    except GateFailure as exc:
        print(f"فشل بوابة قاعدة البذرة: {exc}", file=sys.stderr)
        return 1

    report = {
        "source": args.source,
        "staging": str(args.staging),
        "warnings": warnings,
        "files": {name: {"bytes": len(raw[name]),
                         "sha256": file_hashes[name],
                         "url": SOURCES[name]} for name in SOURCES},
        "counts": structure["counts"],
        "sajda_types": structure["sajda_types"],
        "basmala_variant_surahs": structure["basmala_variant_surahs"],
        "database": {"path": str(out_db), "bytes": len(db_bytes),
                     "sha256": sha256_bytes(db_bytes)},
        "asset_gzip9": {"path": str(out_gz), "bytes": len(gz_bytes),
                        "sha256": sha256_bytes(gz_bytes),
                        "budget_bytes": BUDGET_BYTES,
                        "budget_pct": round(
                            100 * len(gz_bytes) / BUDGET_BYTES, 2),
                        "margin_bytes": BUDGET_BYTES - len(gz_bytes)},
        "verification": verification,
    }
    print(json.dumps(report, ensure_ascii=False, indent=2))
    if args.json:
        args.json.write_text(json.dumps(report, ensure_ascii=False,
                                        indent=2), encoding="utf-8")
    print(f"قاعدة البذرة: {verification['row_counts']}، مضغوطة "
          f"{len(gz_bytes)} بايت من {BUDGET_BYTES} "
          f"({report['asset_gzip9']['budget_pct']}%)، كل البوابات ناجحة.",
          file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
