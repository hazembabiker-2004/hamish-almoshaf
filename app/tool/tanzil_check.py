#!/usr/bin/env python3
"""تحقق وتحليل بيانات Tanzil لتطبيق «هامش المصحف» — بلا نص داخل المستودع.

يقرأ الملفات المنزلة من المصدر الرسمي في مجلد staging محلي (لا يدفع
ولا يثبت في Git)، ويتحقق من: الترخيص وإشعار الحقوق، عدد السور
والآيات والأجزاء والصفحات، تطابق النصين العثماني والبسيط النظيف مع
البيانات الوصفية آية آية، والأحجام خاماً ومضغوطاً مقابل ميزانية
1.3MB، ويبني قواعد SQLite تجريبية في staging لقياس مخططات البحث.

المصادر الرسمية (تنزيل يدوي أو بخطوة بناء، لا من هذا السكربت):
  النص العثماني 1.1:
    https://tanzil.net/pub/download/index.php?quranType=uthmani
      &outType=txt-2&agree=true&marks=true&sajdah=true
  النص البسيط النظيف 1.1 (للبحث فقط، لا يعرض):
    https://tanzil.net/pub/download/index.php?quranType=simple-clean
      &outType=txt-2&agree=true
  البيانات الوصفية 1.0:
    https://tanzil.net/res/text/metadata/quran-data.xml

الترخيص: Creative Commons Attribution 3.0 مع شروط Tanzil — نسخ حرفي
فقط دون تغيير النص، ذكر Tanzil Project، رابط tanzil.net، وإبقاء
إشعار الحقوق. النص المعروض يخزن حرفياً كما نزل؛ التطبيع العربي هنا
لاستعلام البحث وفهرسه فقط ولا يعرض للمستخدم بدل النص.

الاستعمال:
    python3 tool/tanzil_check.py                 # staging الافتراضي
    python3 tool/tanzil_check.py --staging DIR --json out.json
    python3 tool/tanzil_check.py --no-prototypes # تحقق وأحجام فقط

رمز الخروج: 0 كل الفحوص ناجحة، 1 فشل فحص، 2 خطأ استعمال/ملفات.
"""

from __future__ import annotations

import argparse
import bisect
import gzip
import hashlib
import json
import lzma
import re
import sqlite3
import sys
import time
import unicodedata
import xml.etree.ElementTree as ET
from pathlib import Path

BUDGET_BYTES = 1_300_000  # بند نص المصحف وبياناته وفهرس بحثه
EXPECTED = {"surahs": 114, "ayahs": 6236, "juzs": 30, "hizb_quarters": 240,
            "manzils": 7, "rukus": 556, "pages": 604, "sajdas": 15}

# ---------------------------------------------------------------- تطبيع بحث
_DIACRITICS = re.compile(
    "[ً-ٰٟۖ-ۭـ]")  # تشكيل، ألف خنجرية، علامات وقف/سجدة، تطويل
_UNIFY = str.maketrans({
    "إ": "ا", "أ": "ا", "آ": "ا", "ٱ": "ا", "ٰ": "",
    "ؤ": "و", "ئ": "ي", "ى": "ي", "ة": "ه",
})
_PUNCT = re.compile(r"[^\w\s]", re.UNICODE)


def normalize_arabic(text: str) -> str:
    """تطبيع لبحث بلا تشكيل: حذف التشكيل وتوحيد الألف والياء والتاء.

    يطبق على استعلام المستخدم وعلى فهرس البحث المشتق من النص البسيط
    النظيف فقط. لا يطبق أبداً على النص العثماني المعروض ولا يخزن بدله.
    """
    text = unicodedata.normalize("NFC", text)
    text = _DIACRITICS.sub("", text).translate(_UNIFY)
    text = _PUNCT.sub(" ", text)
    return " ".join(text.split())


# ---------------------------------------------------------------- قراءة مدخلات
def sha256_of(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def compressed_sizes(data: bytes) -> dict[str, int]:
    return {"raw": len(data), "gzip6": len(gzip.compress(data, 6)),
            "gzip9": len(gzip.compress(data, 9)),
            "xz9": len(lzma.compress(data, preset=9))}


def parse_txt2(path: Path) -> tuple[list[tuple[int, int, str]], str]:
    """يعيد (آيات [(سورة، آية، نص)]، كتلة إشعار الحقوق)."""
    rows: list[tuple[int, int, str]] = []
    notice: list[str] = []
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("#"):
            notice.append(line.lstrip("# ").rstrip())
        elif line.strip():
            surah, ayah, text = line.split("|", 2)
            rows.append((int(surah), int(ayah), text))
    return rows, "\n".join(notice)


def parse_metadata(path: Path) -> dict:
    root = ET.parse(path).getroot()
    meta: dict = {"attrs": dict(root.attrib)}
    for section in root:
        meta[section.tag] = [dict(el.attrib) for el in section]
    return meta


# ---------------------------------------------------------------- فحوص
class Checks:
    def __init__(self) -> None:
        self.results: list[dict] = []

    def add(self, name: str, ok: bool, detail: str = "") -> bool:
        self.results.append({"name": name, "ok": bool(ok), "detail": detail})
        return bool(ok)

    @property
    def failed(self) -> list[dict]:
        return [r for r in self.results if not r["ok"]]


def check_all(uthmani, simple, notice_u, notice_s, meta, checks: Checks) -> dict:
    stats: dict = {}
    for label, notice in (("uthmani", notice_u), ("simple-clean", notice_s)):
        checks.add(f"notice:{label}:version-1.1", "Version 1.1" in notice)
        checks.add(f"notice:{label}:cc-by-3.0",
                   "Creative Commons Attribution 3.0" in notice)
        checks.add(f"notice:{label}:verbatim-only",
                   "CHANGING IT IS NOT ALLOWED" in notice)
        checks.add(f"notice:{label}:attribution-link", "tanzil.net" in notice)
    checks.add("metadata:version-1.0", meta["attrs"].get("version") == "1.0",
               str(meta["attrs"]))
    checks.add("metadata:license-cc-by", meta["attrs"].get("license") == "cc-by")

    suras = meta["suras"]
    counts = {"surahs": len(suras), "ayahs": len(uthmani),
              "juzs": len(meta["juzs"]), "hizb_quarters": len(meta["hizbs"]),
              "manzils": len(meta["manzils"]), "rukus": len(meta["rukus"]),
              "pages": len(meta["pages"]), "sajdas": len(meta["sajdas"])}
    for key, expected in EXPECTED.items():
        checks.add(f"count:{key}", counts[key] == expected,
                   f"{counts[key]} (متوقع {expected})")
    stats["counts"] = counts
    stats["meccan"] = sum(s["type"] == "Meccan" for s in suras)
    stats["medinan"] = sum(s["type"] == "Medinan" for s in suras)
    stats["sajda_types"] = {
        t: sum(s["type"] == t for s in meta["sajdas"])
        for t in ("recommended", "obligatory")}
    checks.add("metadata:ayas-sum", sum(int(s["ayas"]) for s in suras) == 6236)
    checks.add("metadata:rukus-sum",
               sum(int(s["rukus"]) for s in suras) == EXPECTED["rukus"])
    checks.add("metadata:revelation-order-permutation",
               sorted(int(s["order"]) for s in suras) == list(range(1, 115)))

    # تسلسل الآيات وتطابق النصين والبيانات الوصفية آية آية
    coords = [(s, a) for s, a, _ in uthmani]
    checks.add("coords:uthmani==simple-clean",
               coords == [(s, a) for s, a, _ in simple])
    expected_coords, start_ok = [], True
    for sura in suras:
        if int(sura["start"]) != len(expected_coords):
            start_ok = False
        expected_coords += [(int(sura["index"]), a)
                            for a in range(1, int(sura["ayas"]) + 1)]
    checks.add("coords:contiguous-vs-metadata", coords == expected_coords)
    checks.add("metadata:start-offsets", start_ok)

    index_of = {coord: i + 1 for i, coord in enumerate(coords)}  # معرف شامل 1..
    for section in ("juzs", "hizbs", "manzils", "rukus", "pages"):
        starts = [index_of[(int(e["sura"]), int(e["aya"]))]
                  for e in meta[section]]
        checks.add(f"divisions:{section}:monotonic-in-range",
                   starts == sorted(starts) and starts[0] == 1
                   and starts[-1] <= 6236, f"أول {starts[0]} آخر {starts[-1]}")
        stats[f"{section}_last_start_ayah_id"] = starts[-1]
    for sajda in meta["sajdas"]:
        assert (int(sajda["sura"]), int(sajda["aya"])) in index_of

    # البسملة مدمجة في الآية الأولى عدا الفاتحة (هي آيتها) والتوبة (لا بسملة)
    basmala_u, basmala_s = uthmani[0][2], simple[0][2]
    firsts = {s: t for s, a, t in uthmani if a == 1}
    firsts_s = {s: t for s, a, t in simple if a == 1}
    stats["basmala_prefix_uthmani"] = sum(
        t.startswith(basmala_u + " ") for s, t in firsts.items() if s != 1)
    # سورتا التين والقدر: بسملة بإدغام (بِّسْمِ) — صورة حرفية لا تصحح
    stats["basmala_variant_uthmani"] = sorted(
        s for s, t in firsts.items()
        if s not in (1, 9) and not t.startswith(basmala_u + " ")
        and normalize_arabic(" ".join(t.split()[:4]))
        == normalize_arabic(basmala_u))
    stats["basmala_prefix_simple_clean"] = sum(
        t.startswith(basmala_s + " ") for s, t in firsts_s.items() if s != 1)
    checks.add("basmala:112-surahs-prefixed",
               stats["basmala_prefix_uthmani"]
               + len(stats["basmala_variant_uthmani"]) == 112
               and stats["basmala_prefix_simple_clean"] == 112
               and not firsts[9].startswith(basmala_u),
               "تخزن حرفياً كما نزلت؛ أي فصل للعرض قرار واجهة لاحق "
               "باختبار مساواة الربط، لا حذف من القاعدة")

    for label, rows in (("uthmani", uthmani), ("simple_clean", simple)):
        texts = [t for _, _, t in rows]
        stats[label] = {
            "chars": sum(len(t) for t in texts),
            "words": sum(len(t.split()) for t in texts),
            "text_bytes": len("".join(texts).encode()),
            # بصمة النص وحده: ثابتة عبر تغير سنة إشعار الحقوق في الملف
            "text_sha256": hashlib.sha256(
                "\n".join(texts).encode()).hexdigest(),
            "joined_sizes": compressed_sizes("\n".join(texts).encode()),
            "pause_marks": sum(t.count(c) for t in texts for c in "ۖۗۘۙۚۛۜ"),
            "sajdah_signs": sum(t.count("۩") for t in texts),
            "tatweel": sum(t.count("ـ") for t in texts),
        }
    return stats


# ---------------------------------------------------------------- مخطط SQLite
# قاعدة محتوى بذرية للقراءة فقط + قاعدة مستخدم منفصلة (علامات/آخر موضع)
# حتى لا تمس تحديثات المحتوى بيانات المستخدم ولا العكس.
SEED_SCHEMA = """
CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL) WITHOUT ROWID;
CREATE TABLE surahs (
  id INTEGER PRIMARY KEY, ayah_count INTEGER NOT NULL,
  start_ayah_id INTEGER NOT NULL, name_ar TEXT NOT NULL,
  name_translit TEXT NOT NULL, name_en TEXT NOT NULL,
  revelation_type TEXT NOT NULL CHECK (revelation_type IN ('Meccan','Medinan')),
  revelation_order INTEGER NOT NULL, ruku_count INTEGER NOT NULL);
CREATE TABLE ayahs (
  id INTEGER PRIMARY KEY,               -- معرف شامل 1..6236 بترتيب المصحف
  surah_id INTEGER NOT NULL REFERENCES surahs(id),
  ayah_no INTEGER NOT NULL,
  text_uthmani TEXT NOT NULL,           -- حرفي كما نزل، يعرض للمستخدم
  {search_column}
  juz INTEGER NOT NULL, hizb_quarter INTEGER NOT NULL,
  manzil INTEGER NOT NULL, ruku INTEGER NOT NULL, page INTEGER NOT NULL,
  sajdah_type TEXT CHECK (sajdah_type IN ('recommended','obligatory'))
  {unique});
CREATE TABLE divisions (
  kind TEXT NOT NULL, idx INTEGER NOT NULL, start_ayah_id INTEGER NOT NULL,
  PRIMARY KEY (kind, idx)) WITHOUT ROWID;
{indexes}
"""
USER_SCHEMA = """
CREATE TABLE bookmarks (
  ayah_id INTEGER PRIMARY KEY, note TEXT,
  created_at INTEGER NOT NULL);
CREATE TABLE last_position (
  id INTEGER PRIMARY KEY CHECK (id = 1), ayah_id INTEGER NOT NULL,
  page INTEGER, updated_at INTEGER NOT NULL);
CREATE TABLE reading_progress (
  day TEXT PRIMARY KEY, ayah_id INTEGER NOT NULL,
  ayahs_read INTEGER NOT NULL DEFAULT 0);
"""
FTS_SCHEMA = """
CREATE VIRTUAL TABLE ayah_search USING fts5(
  search_norm, content='', tokenize="unicode61 remove_diacritics 2");
"""


def division_of(starts: list[int], ayah_id: int) -> int:
    return bisect.bisect_right(starts, ayah_id)


def build_prototype(path: Path, variant: str, uthmani, simple, meta,
                    hashes: dict[str, str]) -> dict:
    if path.exists():
        path.unlink()
    search_column = {
        "uthmani_only": "",
        "plus_simple_clean": "search_text TEXT NOT NULL,",
        "plus_search_norm": "search_norm TEXT NOT NULL,",
        "plus_simple_clean_fts": "search_text TEXT NOT NULL,",
        "fts_only": "",
        "plus_simple_clean_lean": "search_text TEXT NOT NULL,",
    }[variant]
    lean = variant.endswith("_lean")
    conn = sqlite3.connect(path)
    try:
        conn.executescript(
            "PRAGMA page_size=4096; PRAGMA journal_mode=DELETE;"
            "PRAGMA synchronous=OFF; PRAGMA foreign_keys=ON;")
        conn.executescript(SEED_SCHEMA.format(
            search_column=search_column,
            unique="" if lean else ", UNIQUE (surah_id, ayah_no)",
            indexes="" if lean else
            "CREATE INDEX ayahs_page ON ayahs(page);"
            "CREATE INDEX ayahs_juz ON ayahs(juz);"))
        if variant.endswith("fts") or variant == "fts_only":
            conn.executescript(FTS_SCHEMA)
        meta_rows = [
            ("schema_version", "1"), ("source", "Tanzil Project"),
            ("source_url", "https://tanzil.net"),
            ("text_version", "Uthmani 1.1"), ("metadata_version", "1.0"),
            ("license", "Creative Commons Attribution 3.0"),
            ("terms", "verbatim copies only; attribution and link required"),
        ] + [(f"sha256:{name}", digest) for name, digest in hashes.items()]
        conn.executemany("INSERT INTO meta VALUES (?,?)", meta_rows)
        conn.executemany(
            "INSERT INTO surahs VALUES (?,?,?,?,?,?,?,?,?)",
            [(int(s["index"]), int(s["ayas"]), int(s["start"]) + 1, s["name"],
              s["tname"], s["ename"], s["type"], int(s["order"]),
              int(s["rukus"])) for s in meta["suras"]])
        index_of = {(s, a): i + 1 for i, (s, a, _) in enumerate(uthmani)}
        starts: dict[str, list[int]] = {}
        for kind, section in (("juz", "juzs"), ("hizb_quarter", "hizbs"),
                              ("manzil", "manzils"), ("ruku", "rukus"),
                              ("page", "pages")):
            starts[kind] = [index_of[(int(e["sura"]), int(e["aya"]))]
                            for e in meta[section]]
            conn.executemany(
                "INSERT INTO divisions VALUES (?,?,?)",
                [(kind, i + 1, start) for i, start in enumerate(starts[kind])])
        sajdah = {(int(s["sura"]), int(s["aya"])): s["type"]
                  for s in meta["sajdas"]}
        simple_text = {(s, a): t for s, a, t in simple}
        rows, fts_rows = [], []
        for ayah_id, (surah, ayah, text) in enumerate(uthmani, start=1):
            clean = simple_text[(surah, ayah)]
            extra: tuple = ()
            if variant.startswith("plus_simple_clean"):
                extra = (clean,)
            elif variant == "plus_search_norm":
                extra = (normalize_arabic(clean),)
            rows.append((ayah_id, surah, ayah, text) + extra + (
                division_of(starts["juz"], ayah_id),
                division_of(starts["hizb_quarter"], ayah_id),
                division_of(starts["manzil"], ayah_id),
                division_of(starts["ruku"], ayah_id),
                division_of(starts["page"], ayah_id),
                sajdah.get((surah, ayah))))
            fts_rows.append((ayah_id, normalize_arabic(clean)))
        placeholders = ",".join("?" * len(rows[0]))
        conn.executemany(f"INSERT INTO ayahs VALUES ({placeholders})", rows)
        if variant.endswith("fts") or variant == "fts_only":
            conn.executemany(
                "INSERT INTO ayah_search(rowid, search_norm) VALUES (?,?)",
                fts_rows)
        conn.execute("PRAGMA application_id=1212498248")  # 'HMSH'
        conn.execute("PRAGMA user_version=1")
        conn.commit()
        conn.execute("VACUUM")
        conn.commit()

        # اختبارات بحث حقيقية على النموذج (عبارة بلا تشكيل/همزة/تاء مربوطة)
        queries = ["الحمد لله رب العالمين", "اياك نعبد واياك نستعين",
                   "ذلك الكتاب لا ريب فيه", "اقيموا الصلاه"]
        hits: dict[str, list] = {}
        started = time.perf_counter()
        for query in queries:
            norm = normalize_arabic(query)
            if variant == "plus_search_norm":
                found = conn.execute(
                    "SELECT surah_id, ayah_no FROM ayahs "
                    "WHERE search_norm LIKE ? ORDER BY id LIMIT 5",
                    (f"%{norm}%",)).fetchall()
            elif variant.endswith("fts") or variant == "fts_only":
                match = '"' + norm.replace('"', " ") + '"'
                found = conn.execute(
                    "SELECT a.surah_id, a.ayah_no FROM ayah_search f "
                    "JOIN ayahs a ON a.id=f.rowid WHERE ayah_search MATCH ? "
                    "ORDER BY a.id LIMIT 5", (match,)).fetchall()
            else:
                found = []
            hits[query] = [list(row) for row in found]
        search_ms = (time.perf_counter() - started) * 1000
        integrity = conn.execute("PRAGMA integrity_check").fetchone()[0]
        fk = conn.execute("PRAGMA foreign_key_check").fetchall()
    finally:
        conn.close()
    sizes = compressed_sizes(path.read_bytes())
    return {"variant": variant, "sizes": sizes,
            "gzip_vs_budget_pct": round(100 * sizes["gzip9"] / BUDGET_BYTES, 1),
            "integrity": integrity, "foreign_key_violations": len(fk),
            "search_hits": hits, "search_4_queries_ms": round(search_ms, 2)}


# ---------------------------------------------------------------- تشغيل
def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    default_staging = Path(__file__).resolve().parents[2] / "data-staging"
    parser.add_argument("--staging", type=Path, default=default_staging)
    parser.add_argument("--json", type=Path, help="كتابة التقرير JSON هنا")
    parser.add_argument("--no-prototypes", action="store_true")
    args = parser.parse_args(argv)

    files = {"quran-uthmani.txt": args.staging / "quran-uthmani.txt",
             "quran-simple-clean.txt": args.staging / "quran-simple-clean.txt",
             "quran-data.xml": args.staging / "quran-data.xml"}
    missing = [name for name, path in files.items() if not path.is_file()]
    if missing:
        print(f"ملفات ناقصة في {args.staging}: {missing}\n"
              "نزلها من الروابط الرسمية في رأس هذا السكربت.", file=sys.stderr)
        return 2

    uthmani, notice_u = parse_txt2(files["quran-uthmani.txt"])
    simple, notice_s = parse_txt2(files["quran-simple-clean.txt"])
    meta = parse_metadata(files["quran-data.xml"])
    hashes = {name: sha256_of(path) for name, path in files.items()}

    checks = Checks()
    report: dict = {
        "staging": str(args.staging),
        "files": {name: {"sha256": hashes[name],
                         **compressed_sizes(path.read_bytes())}
                  for name, path in files.items()},
        "budget_bytes": BUDGET_BYTES,
        "stats": check_all(uthmani, simple, notice_u, notice_s, meta, checks),
        "copyright_notice_uthmani": notice_u,
        "prototypes": [],
    }
    if not args.no_prototypes:
        for variant in ("uthmani_only", "plus_simple_clean",
                        "plus_search_norm", "plus_simple_clean_fts",
                        "fts_only", "plus_simple_clean_lean"):
            result = build_prototype(
                args.staging / f"prototype-{variant}.db", variant,
                uthmani, simple, meta, hashes)
            checks.add(f"prototype:{variant}:integrity",
                       result["integrity"] == "ok"
                       and result["foreign_key_violations"] == 0)
            checks.add(f"prototype:{variant}:gzip-under-budget",
                       result["sizes"]["gzip9"] < BUDGET_BYTES,
                       f"gzip {result['sizes']['gzip9']} بايت")
            report["prototypes"].append(result)
    started = time.perf_counter()
    normalized = [normalize_arabic(text) for _, _, text in simple]
    normalize_ms = (time.perf_counter() - started) * 1000
    bench = {}
    for query in ("الحمد لله رب العالمين", "اقيموا الصلاه", "الرحمن"):
        needle = normalize_arabic(query)
        started = time.perf_counter()
        found = [(simple[i][0], simple[i][1])
                 for i, text in enumerate(normalized) if needle in text]
        bench[query] = {"hits": len(found), "first": found[:5],
                        "ms": round((time.perf_counter() - started) * 1000, 2)}
    report["in_memory_search"] = {
        "normalize_all_ms": round(normalize_ms, 1), "queries": bench,
        "note": "فهرس مطبع يبنى على الجهاز عند أول بحث من search_text "
                "الحرفي، فلا يشحن نص معدل ولا فهرس FTS"}
    report["checks"] = checks.results
    report["checks_passed"] = len(checks.results) - len(checks.failed)
    report["checks_total"] = len(checks.results)

    print(json.dumps(report, ensure_ascii=False, indent=2))
    if args.json:
        args.json.write_text(json.dumps(report, ensure_ascii=False, indent=2),
                             encoding="utf-8")
    for failure in checks.failed:
        print(f"فشل: {failure['name']} {failure['detail']}", file=sys.stderr)
    print(f"الفحوص: {report['checks_passed']}/{report['checks_total']}",
          file=sys.stderr)
    return 1 if checks.failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
