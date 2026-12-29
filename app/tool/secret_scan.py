#!/usr/bin/env python3
"""فحص الأسرار والبيانات الشخصية لمشروع «هامش المصحف».

المستودع عام، فهذا الفحص بوابة قبل أي دفع:
يفحص كل ملفات المشروع النصية عن مفاتيح وأسرار ورموز وبريد وهواتف
وملفات توقيع، ويخرج بصفر عند النظافة، وبقائمة مواضع (ملف:سطر:نوع)
عند وجود شيء — بلا طباعة قيم الأسرار نفسها أبداً.

الاستعمال:
    python3 tool/secret_scan.py            # يفحص جذر المشروع (أب tool/)
    python3 tool/secret_scan.py <path>...  # يفحص مسارات محددة

رمز الخروج: 0 نظيف، 1 وُجد شيء، 2 خطأ استعمال.

استثناء مقصود لسطر بعينه: أضف التعليق secret_scan:allow في السطر نفسه
(لأمثلة توثيقية وهمية فقط، ولا يستعمل لإخفاء سر حقيقي).
"""

from __future__ import annotations

import os
import re
import sys
from pathlib import Path

# مجلدات لا تُفحص (مخرجات بناء وتبعيات وأدوات).
SKIP_DIRS = {
    ".git", ".dart_tool", "build", ".pub-cache", "node_modules",
    ".gradle", ".idea", "__pycache__", "Pods", ".symlinks",
}

# امتدادات ثنائية لا تُقرأ كنص (لكن ملفات التوقيع تُرصد بالاسم أدناه).
BINARY_EXTS = {
    ".png", ".jpg", ".jpeg", ".gif", ".webp", ".ico", ".ttf", ".otf",
    ".woff", ".woff2", ".mp3", ".wav", ".ogg", ".mp4", ".zip", ".jar",
    ".aab", ".apk", ".so", ".dylib", ".dll", ".class", ".bin", ".pdf",
}

# ملفات توقيع/اعتماد وجودها نفسه في المستودع العام ممنوع.
SIGNING_SUFFIXES = (".jks", ".keystore", ".p12", ".pfx", ".pem", ".key")
SIGNING_NAMES = {
    "key.properties", "google-services.json", "GoogleService-Info.plist",
    "service-account.json", "firebase-adminsdk.json",
}

MAX_TEXT_BYTES = 2_000_000
ALLOW_MARKER = "secret_scan:allow"

# (اسم النوع، نمط) — الأنماط لا تطبع القيمة، فقط الموضع والنوع.
PATTERNS: list[tuple[str, re.Pattern[str]]] = [
    ("private-key", re.compile(
        r"-----BEGIN (?:RSA |EC |OPENSSH |PGP )?PRIVATE KEY-----")),
    ("aws-access-key", re.compile(r"\b(?:AKIA|ASIA)[0-9A-Z]{16}\b")),
    ("github-token", re.compile(
        r"\b(?:ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{20,}\b"
        r"|\bgithub_pat_[A-Za-z0-9_]{20,}\b")),
    ("google-api-key", re.compile(r"\bAIza[0-9A-Za-z_\-]{30,}\b")),
    ("supabase-secret", re.compile(
        r"\bsbp_[A-Za-z0-9]{20,}\b|service_role")),
    ("jwt", re.compile(
        r"\beyJ[A-Za-z0-9_\-]{10,}\.[A-Za-z0-9_\-]{10,}"
        r"\.[A-Za-z0-9_\-]{10,}\b")),
    ("bearer-token", re.compile(
        r"(?i)\bBearer\s+[A-Za-z0-9_\-\.]{20,}")),
    ("slack-token", re.compile(r"\bxox[baprs]-[A-Za-z0-9\-]{10,}\b")),
    ("stripe-key", re.compile(r"\b[sr]k_(?:live|test)_[A-Za-z0-9]{16,}\b")),
    ("url-credentials", re.compile(
        r"[a-zA-Z][a-zA-Z0-9+.\-]*://[^\s/:@]+:[^\s/@]+@")),
    ("service-account-json", re.compile(r'"private_key"\s*:')),
]

# إسناد عام: api_key/secret/password/token = "قيمة"
GENERIC_ASSIGN = re.compile(
    r"(?i)\b(?:api[_-]?key|secret|password|passwd|access[_-]?token|"
    r"auth[_-]?token|private[_-]?key|client[_-]?secret)\b"
    r"\s*[:=]\s*['\"]([^'\"]{8,})['\"]"
)

# قيم وهمية مسموحة في الأمثلة والاختبارات.
PLACEHOLDER = re.compile(
    r"(?i)example|placeholder|your[_-]|xxx+|<[^>]+>|\$\{|"
    r"changeme|dummy|fake|sample|test[_-]?key|redacted|"
    r"من_|ضع_|هنا"
)

EMAIL = re.compile(r"\b[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}\b")
# البريد الوحيد المسموح غير الأمثلة: بريد المطور العام المعلن
# قصداً في قسم «عن المطور» داخل التطبيق للتواصل، لا سر ولا
# بيان خاص. أي بريد آخر يبقى موضعاً يمنع الدفع.
EMAIL_ALLOW = re.compile(
    r"(?i)^hazembabiker2004@gmail\.com$"
    r"|@(?:example\.(?:com|org|net)|domain\.tld)$")

# هواتف: دولي بصيغة +، أو سوداني محلي 09/01 + 8 أرقام، أو روابط واتساب.
PHONE_INTL = re.compile(
    r"(?<![\w.])\+\d{1,3}(?:[\s\-]?\d{2,4}){2,4}(?![\w])")
PHONE_SD = re.compile(r"(?<![\w.])0[19]\d{8}(?![\w])")
PHONE_WA = re.compile(r"(?i)wa\.me/\d{9,15}\b|api\.whatsapp\.com/send\?phone=\d{9,15}")


def is_signing_file(path: Path) -> bool:
    name = path.name
    if name in SIGNING_NAMES:
        return True
    if name.lower().endswith(SIGNING_SUFFIXES):
        return True
    # ملفات بيئة حقيقية ممنوعة؛ المثال الموثق مسموح.
    if name == ".env" or (name.startswith(".env.") and name != ".env.example"):
        return True
    return False


def scan_file(path: Path, root: Path, findings: list[str]) -> None:
    rel = path.relative_to(root) if path.is_relative_to(root) else path

    if is_signing_file(path):
        findings.append(f"{rel}:0:signing-or-env-file")
        return

    if path.suffix.lower() in BINARY_EXTS:
        return
    try:
        if path.stat().st_size > MAX_TEXT_BYTES:
            return
        text = path.read_text(encoding="utf-8", errors="strict")
    except (OSError, UnicodeDecodeError):
        return  # ثنائي أو غير مقروء: ليس نصاً يُفحص

    for lineno, line in enumerate(text.splitlines(), start=1):
        if ALLOW_MARKER in line:
            continue

        for kind, pattern in PATTERNS:
            if pattern.search(line):
                findings.append(f"{rel}:{lineno}:{kind}")

        match = GENERIC_ASSIGN.search(line)
        if match and not PLACEHOLDER.search(match.group(1)):
            findings.append(f"{rel}:{lineno}:generic-secret-assignment")

        for email in EMAIL.findall(line):
            if not EMAIL_ALLOW.search(email):
                findings.append(f"{rel}:{lineno}:email-address")
                break

        if PHONE_WA.search(line):
            findings.append(f"{rel}:{lineno}:phone-whatsapp-link")
        elif PHONE_SD.search(line):
            findings.append(f"{rel}:{lineno}:phone-number")
        else:
            intl = PHONE_INTL.search(line)
            if intl and sum(c.isdigit() for c in intl.group(0)) >= 9:
                findings.append(f"{rel}:{lineno}:phone-number")


def iter_files(target: Path):
    if target.is_file():
        yield target
        return
    for dirpath, dirnames, filenames in os.walk(target):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for name in sorted(filenames):
            yield Path(dirpath) / name


def main(argv: list[str]) -> int:
    script = Path(__file__).resolve()
    project_root = script.parent.parent  # app/ (أب tool/)

    args = argv[1:]
    if args and args[0] in ("-h", "--help"):
        print(__doc__)
        return 0

    targets = [Path(a).resolve() for a in args] or [project_root]
    for target in targets:
        if not target.exists():
            print(f"secret_scan: مسار غير موجود: {target}", file=sys.stderr)
            return 2

    findings: list[str] = []
    scanned = 0
    for target in targets:
        root = target if target.is_dir() else target.parent
        for path in iter_files(target):
            if path.resolve() == script:
                continue  # الفاحص نفسه يحوي الأنماط لا أسراراً
            scanned += 1
            scan_file(path, root, findings)

    if findings:
        print(f"secret_scan: وُجد {len(findings)} موضعاً يجب إزالته "
              f"قبل أي دفع (القيم لا تُطبع):")
        for finding in sorted(set(findings)):
            print(f"  {finding}")
        return 1

    print(f"secret_scan: نظيف — فُحص {scanned} ملفاً، صفر أسرار "
          f"وبيانات شخصية وملفات توقيع.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
