#!/usr/bin/env python3
"""Poolr security lint.

Fast static checks that run on every pull request, with no database needed:

  SQL migrations (supabase/migrations/*.sql)
    RLS001  a table in the public schema is created without row level security
    SEC001  a SECURITY DEFINER function has no fixed search_path
    META001 a policy or function trusts user_metadata (users can edit it)
    GRANT001 a privilege is granted to anon (needs a reviewed marker)
    POL001  a policy allows everything: using (true) / with check (true)

  App code (apps/, packages/)
    KEY001  a server-only secret appears in code that ships to users

A finding can be accepted by putting this on the same line or the line above:
    -- security-reviewed: <why this is safe>        (SQL)
    // security-reviewed: <why this is safe>        (Dart and others)

Exit code 1 when there are findings.
"""

from __future__ import annotations

import argparse
import re
import sys
from dataclasses import dataclass
from pathlib import Path

REVIEWED = re.compile(r"(--|//|#)\s*security-reviewed:\s*\S")

CLIENT_SECRET_PATTERNS = [
    (re.compile(r"service_role", re.I), "Supabase service role key or name"),
    (re.compile(r"SUPABASE_SERVICE_ROLE"), "Supabase service role key"),
    (re.compile(r"\bsb_secret_[A-Za-z0-9_\-]+"), "Supabase secret key"),
    (re.compile(r"\b[sr]k_(live|test)_[A-Za-z0-9]{8,}"), "Stripe secret or restricted key"),
    (re.compile(r"\bwhsec_[A-Za-z0-9]{8,}"), "Stripe webhook signing secret"),
    (re.compile(r"\bsk-ant-[A-Za-z0-9_\-]{8,}"), "Anthropic API key"),
    (re.compile(r"\bre_[A-Za-z0-9]{16,}"), "Resend API key"),
]
CLIENT_DIRS = ("apps", "packages")
CLIENT_SUFFIXES = {".dart", ".js", ".ts", ".json", ".yaml", ".yml", ".html", ".env", ".plist", ".xml", ".gradle", ".kts"}


@dataclass(frozen=True)
class Finding:
    rule: str
    path: str
    line: int
    message: str

    def __str__(self) -> str:
        return f"{self.path}:{self.line}: {self.rule} {self.message}"


def _reviewed(lines: list[str], idx: int) -> bool:
    if REVIEWED.search(lines[idx]):
        return True
    return idx > 0 and bool(REVIEWED.search(lines[idx - 1]))


def _strip_sql_comments(text: str) -> str:
    """Blank out comments but keep line numbers and offsets stable."""
    text = re.sub(r"/\*.*?\*/", lambda m: re.sub(r"[^\n]", " ", m.group(0)), text, flags=re.S)
    return re.sub(r"--[^\n]*", lambda m: " " * len(m.group(0)), text)


def _line_of(text: str, offset: int) -> int:
    return text.count("\n", 0, offset) + 1


IDENT = r'(?:"[^"]+"|[A-Za-z_][A-Za-z0-9_$]*)'
QUALIFIED = rf"(?:(?P<schema>{IDENT})\s*\.\s*)?(?P<name>{IDENT})"
CREATE_TABLE = re.compile(
    rf"\bcreate\s+(?:(?:global\s+|local\s+)?(?:temp|temporary|unlogged)\s+)?table\s+(?:if\s+not\s+exists\s+)?{QUALIFIED}",
    re.I,
)
ENABLE_RLS = re.compile(
    rf"\balter\s+table\s+(?:if\s+exists\s+)?(?:only\s+)?{QUALIFIED}\s+enable\s+row\s+level\s+security", re.I
)
FUNCTION = re.compile(
    r"\bcreate\s+(?:or\s+replace\s+)?function\b(?P<body>.*?)(?:\$(?P<tag>[A-Za-z0-9_]*)\$.*?\$(?P=tag)\$)(?P<tail>[^;]*);",
    re.I | re.S,
)
GRANT_ANON = re.compile(r"\bgrant\b[^;]*?\bto\b[^;]*\banon\b[^;]*;", re.I | re.S)
POLICY = re.compile(r"\bcreate\s+policy\b[^;]*;", re.I | re.S)
OPEN_POLICY = re.compile(r"\b(using|with\s+check)\s*\(\s*true\s*\)", re.I)
USER_METADATA = re.compile(r"\b(raw_)?user_meta(_)?data\b", re.I)


def _norm(ident: str | None) -> str | None:
    if ident is None:
        return None
    return ident.strip('"') if ident.startswith('"') else ident.lower()


def lint_sql(files: list[Path], root: Path) -> list[Finding]:
    findings: list[Finding] = []
    created: dict[tuple[str, str], tuple[str, int, bool]] = {}
    rls: set[tuple[str, str]] = set()

    for path in files:
        raw = path.read_text(encoding="utf-8")
        raw_lines = raw.splitlines() or [""]
        text = _strip_sql_comments(raw)
        rel = str(path.relative_to(root))

        def add(rule: str, offset: int, msg: str) -> None:
            ln = _line_of(text, offset)
            if not _reviewed(raw_lines, min(ln - 1, len(raw_lines) - 1)):
                findings.append(Finding(rule, rel, ln, msg))

        for m in CREATE_TABLE.finditer(text):
            schema = _norm(m.group("schema")) or "public"
            if schema != "public":
                continue
            key = (schema, _norm(m.group("name")))
            ln = _line_of(text, m.start())
            reviewed = _reviewed(raw_lines, min(ln - 1, len(raw_lines) - 1))
            created.setdefault(key, (rel, ln, reviewed))
        for m in ENABLE_RLS.finditer(text):
            rls.add((_norm(m.group("schema")) or "public", _norm(m.group("name"))))

        for m in FUNCTION.finditer(text):
            header = (m.group("body") + " " + m.group("tail")).lower()
            whole = m.group(0)
            if re.search(r"\bsecurity\s+definer\b", header) and not re.search(r"\bset\s+search_path\b", header):
                add("SEC001", m.start(), "SECURITY DEFINER function without `set search_path = ''`")
            if USER_METADATA.search(whole):
                add("META001", m.start() + USER_METADATA.search(whole).start(),
                    "function reads user_metadata, which the user can edit; read roles from a server-written table")

        for m in POLICY.finditer(text):
            stmt = m.group(0)
            if USER_METADATA.search(stmt):
                add("META001", m.start(), "policy trusts user_metadata, which the user can edit")
            o = OPEN_POLICY.search(stmt)
            if o:
                add("POL001", m.start() + o.start(), "policy allows every row; scope it or mark it security-reviewed")

        for m in GRANT_ANON.finditer(text):
            add("GRANT001", m.start(), "privilege granted to anon (signed-out visitors); mark it security-reviewed")

    for key, (rel, ln, reviewed) in sorted(created.items()):
        if key not in rls and not reviewed:
            findings.append(Finding("RLS001", rel, ln, f"table {key[0]}.{key[1]} has no `enable row level security`"))
    return findings


def lint_client(root: Path) -> list[Finding]:
    findings: list[Finding] = []
    for d in CLIENT_DIRS:
        base = root / d
        if not base.is_dir():
            continue
        for path in base.rglob("*"):
            if not path.is_file() or path.suffix.lower() not in CLIENT_SUFFIXES and path.name != ".env":
                continue
            if any(part in {"build", ".dart_tool", "node_modules"} for part in path.parts):
                continue
            try:
                lines = path.read_text(encoding="utf-8").splitlines()
            except (UnicodeDecodeError, OSError):
                continue
            for i, line in enumerate(lines):
                for pattern, label in CLIENT_SECRET_PATTERNS:
                    if pattern.search(line) and not _reviewed(lines, i):
                        findings.append(Finding("KEY001", str(path.relative_to(root)), i + 1,
                                                f"{label} in app code; server-only secrets belong in Edge Function secrets"))
                        break
    return findings


def run(root: Path) -> list[Finding]:
    migrations = sorted((root / "supabase" / "migrations").glob("*.sql"))
    return lint_sql(migrations, root) + lint_client(root)


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("root", nargs="?", default=".", help="repository root")
    args = ap.parse_args(argv)
    findings = run(Path(args.root).resolve())
    for f in findings:
        print(f)
    if findings:
        print(f"\n{len(findings)} security finding(s). See docs/security/README.md.", file=sys.stderr)
        return 1
    print("Security lint: no findings.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
