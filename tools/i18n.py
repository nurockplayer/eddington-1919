#!/usr/bin/env python3
"""Localization helper for Eddington 1919.

A small GDScript tokenizer (strings and ``#`` comments, no regex-only parsing)
drives four subcommands:

  wrap     rewrite each player-facing CJK string literal as ``L.t("...")``
  extract  write locale/messages.pot and merge entries into the PO catalogues
  check    fail on an unwrapped CJK literal; --require-translated adds the
           translation and placeholder/BBCode gates (--locales narrows it)
  apply    write a JSON batch [{msgid, msgstr}] into locale/<locale>.po
  pseudo   write an ASCII pseudo catalogue (EDD_PSEUDO_JSON) so any CJK left
           on screen is a real leak

Stdlib only. Legacy msgids are zh-TW text. Stable v2 msgids take their
editorial source from zh_TW.po.
"""

from __future__ import annotations

import argparse
import bisect
import hashlib
import json
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = ROOT / "scripts"
LOCALES = ("en", "ja", "ko")
PO_DIR = ROOT / "locale"

CJK_RE = re.compile("[\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af\uff00-\uffef\u3000-\u303f]")
# Named keys, excluding the title's numeric version label (v2.0).
V2_MSGID_RE = re.compile(r"v2\.[A-Za-z_][\w-]*(?:\.[\w-]+)*")

# Files and class-level spans whose CJK is not a translatable msgid.
ALLOWLIST_FILES = {"scripts/lookdev.gd"}
NAMES_CONST_RE = re.compile(r"(?m)^[ \t]*const[ \t]+NAMES\b")

WRAPPERS = ("t", "tn", "tc")
WRAPPER_TAIL_RE = re.compile(r"(?:^|[^A-Za-z0-9_.])L\.(t|tn|tc)\(\s*$")

# Plural forms each catalogue carries. en inflects, ja and ko do not.
PLURAL_FORMS = {"en": "nplurals=2; plural=(n != 1);", "ja": "nplurals=1; plural=0;",
                "ko": "nplurals=1; plural=0;", "zh_TW": "nplurals=1; plural=0;"}

CONST_RE = re.compile(r"(?m)^[ \t]*const\b")
FUNC_SIG_RE = re.compile(r"\bfunc\b[ \t]*[A-Za-z0-9_]*[ \t]*\(")
ANNOTATION_RE = re.compile(r"(?m)(?:^|[\s(,])@[A-Za-z_][A-Za-z0-9_]*[ \t]*\(")

IDENT_CHARS = set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_")


class Token:
    __slots__ = ("start", "end", "content_start", "content_end", "quote",
                 "triple", "raw", "line")

    def __init__(self, start, end, content_start, content_end, quote, triple, raw, line):
        self.start = start
        self.end = end
        self.content_start = content_start
        self.content_end = content_end
        self.quote = quote
        self.triple = triple
        self.raw = raw
        self.line = line

    def text(self, source: str) -> str:
        return source[self.start:self.end]


def _read_string(source: str, i: int) -> Token:
    """Read the literal starting at ``i`` (a quote). Mirrors GDScript escapes."""
    n = len(source)
    prefix = ""
    start = i
    if i > 0 and source[i - 1] in "rR&^":
        before = source[i - 2] if i > 1 else ""
        if source[i - 1] in "&^" or before not in IDENT_CHARS:
            prefix = source[i - 1]
            start = i - 1
    quote = source[i]
    triple = source[i:i + 3] == quote * 3
    opener = quote * 3 if triple else quote
    raw = prefix in ("r", "R")
    j = i + len(opener)
    content_end = n
    while j < n:
        ch = source[j]
        if not raw and ch == "\\":
            j += 2
            continue
        if triple:
            if source.startswith(opener, j):
                content_end = j
                j += len(opener)
                break
            j += 1
        else:
            if ch == quote:
                content_end = j
                j += 1
                break
            if ch == "\n":
                content_end = j
                break
            j += 1
    return Token(start, min(j, n), i + len(opener), content_end, quote, triple, raw, 0)


def tokenize(source: str) -> list[Token]:
    tokens: list[Token] = []
    i, n = 0, len(source)
    while i < n:
        c = source[i]
        if c == "#":
            j = source.find("\n", i)
            if j < 0:
                break
            i = j
            continue
        if c in "\"'":
            token = _read_string(source, i)
            tokens.append(token)
            i = max(token.end, i + 1)
            continue
        i += 1
    line_starts = [0]
    for match in re.finditer("\n", source):
        line_starts.append(match.end())
    for token in tokens:
        token.line = bisect.bisect_right(line_starts, token.start)
    return tokens


def decode_escapes(text: str, raw: bool = False) -> str:
    """GDScript escape forms -> the string the game sees at runtime."""
    if raw:
        return text
    out: list[str] = []
    i = 0
    n = len(text)
    simple = {"n": "\n", "t": "\t", "r": "\r", "a": "\a", "b": "\b",
              "f": "\f", "v": "\v", "\\": "\\", '"': '"', "'": "'"}
    while i < n:
        ch = text[i]
        if ch != "\\" or i + 1 >= n:
            out.append(ch)
            i += 1
            continue
        nxt = text[i + 1]
        if nxt == "\n":
            i += 2
        elif nxt == "\r" and i + 2 < n and text[i + 2] == "\n":
            i += 3
        elif nxt in simple:
            out.append(simple[nxt])
            i += 2
        elif nxt == "u" and i + 6 <= n:
            try:
                out.append(chr(int(text[i + 2:i + 6], 16)))
            except ValueError:
                out.append(nxt)
            i += 6
        elif nxt == "U" and i + 10 <= n:
            try:
                out.append(chr(int(text[i + 2:i + 10], 16)))
            except ValueError:
                out.append(nxt)
            i += 10
        else:
            out.append(nxt)
            i += 2
    return "".join(out)


def has_cjk(text: str) -> bool:
    return bool(CJK_RE.search(text))


def statement_end(source: str, i: int) -> int:
    """End of the statement starting at ``i`` (bracket depth 0 at a newline)."""
    depth = 0
    n = len(source)
    while i < n:
        c = source[i]
        if c == "#":
            j = source.find("\n", i)
            if j < 0:
                return n
            i = j
            continue
        if c in "\"'":
            i = max(_read_string(source, i).end, i + 1)
            continue
        if c in "([{":
            depth += 1
            i += 1
        elif c in ")]}":
            depth = max(0, depth - 1)
            i += 1
        elif c == "\n":
            if depth == 0:
                prev = source[:i].rstrip()[-1:]
                if prev == "\\" or prev in "=,+-*/%<>|&^~":
                    i += 1
                    continue
                return i
            i += 1
        else:
            i += 1
    return n


def _paren_span(source: str, open_paren: int) -> int:
    """Index just past the closing paren matching ``open_paren``."""
    depth = 0
    i = open_paren
    n = len(source)
    while i < n:
        c = source[i]
        if c == "#":
            j = source.find("\n", i)
            if j < 0:
                return n
            i = j
            continue
        if c in "\"'":
            i = max(_read_string(source, i).end, i + 1)
            continue
        if c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
            if depth == 0:
                return i + 1
        i += 1
    return n


def masked_source(source: str, tokens: list[Token]) -> str:
    """Source with string bodies and comments blanked, same length and newlines."""
    chars = list(source)
    for token in tokens:
        for k in range(token.start, token.end):
            if chars[k] != "\n":
                chars[k] = " "
    string_spans = [(token.start, token.end) for token in tokens]
    i, n = 0, len(source)
    while i < n:
        if _inside(i, string_spans):
            i += 1
            continue
        if source[i] == "#":
            j = source.find("\n", i)
            if j < 0:
                j = n
            for k in range(i, j):
                chars[k] = " "
            i = j
        else:
            i += 1
    return "".join(chars)


def const_spans(source: str, masked: str) -> list[tuple[int, int]]:
    return [(match.start(), statement_end(source, match.end()))
            for match in CONST_RE.finditer(masked)]


def signature_spans(source: str, masked: str) -> list[tuple[int, int]]:
    spans = []
    for match in FUNC_SIG_RE.finditer(masked):
        open_paren = match.end() - 1
        spans.append((match.start(), _paren_span(source, open_paren)))
    return spans


def annotation_spans(source: str, masked: str) -> list[tuple[int, int]]:
    spans = []
    for match in ANNOTATION_RE.finditer(masked):
        open_paren = match.end() - 1
        spans.append((match.start(), _paren_span(source, open_paren)))
    return spans


def _inside(position: int, spans: list[tuple[int, int]]) -> bool:
    return any(start <= position < end for start, end in spans)


def wrapper_kind(source: str, position: int) -> str | None:
    """``t``, ``tn`` or ``tc`` when the literal at ``position`` is an argument of one."""
    match = WRAPPER_TAIL_RE.search(source[:position])
    return match.group(1) if match else None


def plural_forms(locale: str) -> int:
    return 2 if PLURAL_FORMS[locale].startswith("nplurals=2") else 1


def script_paths() -> list[Path]:
    return sorted(SCRIPTS.rglob("*.gd"))


def rel(path: Path) -> str:
    return path.relative_to(ROOT).as_posix()


def analysis(source: str, path: Path):
    """Classify every CJK literal in one script.

    Returns (editable, skipped) where editable is a list of tokens to wrap and
    skipped is a list of (token, reason).
    """
    tokens = tokenize(source)
    masked = masked_source(source, tokens)
    consts = const_spans(source, masked)
    names = []
    if rel(path) == "scripts/l10n.gd":
        for match in NAMES_CONST_RE.finditer(masked):
            names.append((match.start(), statement_end(source, match.end())))
    signatures = signature_spans(source, masked)
    annotations = annotation_spans(source, masked)
    allowlisted = rel(path) in ALLOWLIST_FILES

    editable: list[Token] = []
    skipped: list[tuple[Token, str]] = []
    for token in tokens:
        value = decode_escapes(source[token.content_start:token.content_end], token.raw)
        if not has_cjk(value):
            continue
        if allowlisted or _inside(token.start, names):
            continue
        if _inside(token.start, consts):
            skipped.append((token, "const"))
            continue
        if _inside(token.start, signatures):
            skipped.append((token, "default parameter"))
            continue
        if _inside(token.start, annotations):
            skipped.append((token, "annotation"))
            continue
        if WRAPPER_TAIL_RE.search(source[:token.start]):
            continue
        following = source[token.end:]
        if re.match(r"[ \t]*:", following):
            skipped.append((token, "dictionary key or match pattern"))
            continue
        if source[token.start] in "&^":
            skipped.append((token, "StringName or NodePath literal"))
            continue
        editable.append(token)
    return editable, skipped


def command_wrap(args: argparse.Namespace) -> int:
    total = 0
    reports = 0
    for path in script_paths():
        source = path.read_text(encoding="utf-8")
        editable, skipped = analysis(source, path)
        for token, reason in skipped:
            value = decode_escapes(source[token.content_start:token.content_end], token.raw).replace("\n", "\\n")
            print("%s:%d: %s: %s" % (rel(path), token.line, reason, value))
            reports += 1
        if not editable:
            continue
        edits = [(token.start, token.end,
                  "L.t(" + source[token.start:token.end] + ")") for token in editable]
        for start, end, replacement in sorted(edits, reverse=True):
            source = source[:start] + replacement + source[end:]
        path.write_text(source, encoding="utf-8")
        total += len(edits)
        print("%s: wrapped %d" % (rel(path), len(edits)))
    print("wrap: %d wrapped, %d reported" % (total, reports))
    return 0


# --- gettext --------------------------------------------------------------

PO_STRING = r'"(?:[^"\\]|\\.)*"'


def po_encode(text: str) -> str:
    escaped = (text.replace("\\", "\\\\").replace('"', '\\"')
               .replace("\n", "\\n").replace("\t", "\\t").replace("\r", "\\r"))
    return '"%s"' % escaped


def po_decode(text: str) -> str:
    out: list[str] = []
    i = 0
    simple = {"n": "\n", "t": "\t", "r": "\r", '"': '"', "\\": "\\"}
    while i < len(text):
        if text[i] == "\\" and i + 1 < len(text):
            out.append(simple.get(text[i + 1], text[i + 1]))
            i += 2
        else:
            out.append(text[i])
            i += 1
    return "".join(out)


def _po_field(block: str, name: str) -> str | None:
    # A value may continue over quoted lines, as PO editors write long entries.
    match = re.search(r"(?m)^%s[ \t]+((?:%s\s*)+)" % (re.escape(name), PO_STRING), block)
    if not match:
        return None
    parts = re.findall(PO_STRING, match.group(1))
    return "".join(po_decode(part[1:-1]) for part in parts)


def parse_po(path: Path, *, fuzzy: set[str] | None = None) -> tuple[str, dict[str, object]]:
    """Return (header block, {msgid: msgstr or [msgstr forms]}); keeps every entry.

    A plural entry's value is the list of ``msgstr[0]`` … in index order.
    When supplied, fuzzy receives the msgids flagged for translation review.
    """
    if not path.exists():
        return "", {}
    text = path.read_text(encoding="utf-8").strip("\n")
    header = ""
    entries: dict[str, object] = {}
    for block in re.split(r"\n\s*\n", text):
        msgid = _po_field(block, "msgid")
        if msgid is None:
            continue
        if msgid == "" and not header:
            header = block
            continue
        if fuzzy is not None and clear_fuzzy(block) != block:
            fuzzy.add(msgid)
        if _po_field(block, "msgid_plural") is not None:
            forms: list[str] = []
            while True:
                form = _po_field(block, "msgstr[%d]" % len(forms))
                if form is None:
                    break
                forms.append(form)
            entries[msgid] = forms
            continue
        entries[msgid] = _po_field(block, "msgstr") or ""
    return header, entries


def _pot_header() -> str:
    return (
        'msgid ""\n'
        'msgstr ""\n'
        '"Project-Id-Version: Eddington 1919\\n"\n'
        '"MIME-Version: 1.0\\n"\n'
        '"Content-Type: text/plain; charset=UTF-8\\n"\n'
        '"Content-Transfer-Encoding: 8bit\\n"\n'
        '"Plural-Forms: nplurals=2; plural=(n != 1);\\n"'
    )


def _po_header(locale: str) -> str:
    return (
        'msgid ""\n'
        'msgstr ""\n'
        '"Project-Id-Version: Eddington 1919\\n"\n'
        '"Language: %s\\n"\n'
        '"MIME-Version: 1.0\\n"\n'
        '"Content-Type: text/plain; charset=UTF-8\\n"\n'
        '"Content-Transfer-Encoding: 8bit\\n"\n'
        '"Plural-Forms: %s\\n"' % (locale, PLURAL_FORMS[locale])
    )


def with_plural_forms(header: str, locale: str) -> str:
    """The header block with this catalogue's ``Plural-Forms`` line in place."""
    line = '"Plural-Forms: %s\\n"' % PLURAL_FORMS[locale]
    if re.search(r'(?m)^"Plural-Forms:', header):
        return re.sub(r'(?m)^"Plural-Forms:.*$', lambda _match: line, header)
    return header.rstrip("\n") + "\n" + line


def write_po(path: Path, header: str, entries: dict[str, object],
             refs: dict[str, list[str]] | None = None,
             plurals: set[str] | None = None) -> None:
    """Write the file; a list value or a msgid in ``plurals`` is a plural entry."""
    plurals = plurals or set()
    blocks = [header.rstrip("\n")]
    for msgid in sorted(entries):
        lines = []
        if refs and refs.get(msgid):
            lines.append("#: " + " ".join(refs[msgid]))
        lines.append("msgid " + po_encode(msgid))
        value = entries[msgid]
        if isinstance(value, list) or msgid in plurals:
            forms = value if isinstance(value, list) else [value]
            lines.append("msgid_plural " + po_encode(msgid))
            for index, form in enumerate(forms):
                lines.append("msgstr[%d] %s" % (index, po_encode(form)))
        else:
            lines.append("msgstr " + po_encode(str(value)))
        blocks.append("\n".join(lines))
    path.write_text("\n\n".join(blocks) + "\n", encoding="utf-8")


def replace_msgstr(block: str, value: object) -> str:
    """The block with its msgstr section replaced; every other line stays as it was."""
    lines = block.split("\n")
    start = next((i for i, line in enumerate(lines) if line.startswith("msgstr")), None)
    if start is None:
        raise ValueError("block has no msgstr")
    end = start
    while end < len(lines) and (lines[end].startswith("msgstr") or lines[end].startswith('"')):
        end += 1
    if isinstance(value, list):
        new = ["msgstr[%d] %s" % (index, po_encode(str(form))) for index, form in enumerate(value)]
    else:
        new = ["msgstr " + po_encode(str(value))]
    return "\n".join(lines[:start] + new + lines[end:])


def clear_fuzzy(block: str) -> str:
    """Drop only the fuzzy flag: gettext loaders ignore a fuzzy entry, so an updated
    entry that kept it would pass ``apply`` and still show the source string."""
    lines = []
    for line in block.split("\n"):
        if line.startswith("#,"):
            flags = [flag.strip() for flag in line[2:].split(",")]
            if "fuzzy" in flags:
                flags.remove("fuzzy")
                if not flags:
                    continue
                line = "#, " + ", ".join(flags)
        lines.append(line)
    return "\n".join(lines)


def apply_entries(path: Path, updates: dict[str, object]) -> int:
    """Rewrite only the updated entries in place.

    Comments, source references and ``#~`` obsolete entries stay exactly as a PO
    editor left them; a msgid that is not unique in the file (two msgctxt entries)
    is refused rather than collapsed into one contextless translation.
    """
    blocks = re.split(r"\n\s*\n", path.read_text(encoding="utf-8").strip("\n"))
    table: dict[str, list[int]] = {}
    for index, block in enumerate(blocks):
        msgid = _po_field(block, "msgid")
        if msgid is None or msgid == "":
            continue
        table.setdefault(msgid, []).append(index)
    problems = 0
    for msgid in updates:
        indexes = table.get(msgid, [])
        if not indexes:
            print("apply: unknown msgid: %s" % msgid.replace("\n", "\\n"))
            problems += 1
        elif len(indexes) > 1 or _po_field(blocks[indexes[0]], "msgctxt") is not None:
            print("apply: msgid has a context or repeats, refusing: %s" % msgid.replace("\n", "\\n"))
            problems += 1
    if problems:
        return problems
    for msgid, value in updates.items():
        index = table[msgid][0]
        blocks[index] = replace_msgstr(clear_fuzzy(blocks[index]), value)
    path.write_text("\n\n".join(blocks) + "\n", encoding="utf-8")
    return 0


def collect_msgids() -> dict[str, dict]:
    """Every msgid with its refs and the wrappers it is used through.

    A const string is collected as ``const``: it is still a msgid, but it gains
    its wrapper where it is used.
    """
    found: dict[str, dict] = {}
    paths = script_paths() + sorted((ROOT / "scenes").rglob("*.tscn"))
    for path in paths:
        source = path.read_text(encoding="utf-8")
        tokens = tokenize(source)
        legacy_script = path.suffix == ".gd" and rel(path) not in ALLOWLIST_FILES
        masked = masked_source(source, tokens) if legacy_script else ""
        consts = const_spans(source, masked)
        names = []
        if rel(path) == "scripts/l10n.gd":
            for match in NAMES_CONST_RE.finditer(masked):
                names.append((match.start(), statement_end(source, match.end())))
        for token in tokens:
            if _inside(token.start, names):
                continue
            value = decode_escapes(source[token.content_start:token.content_end], token.raw)
            if V2_MSGID_RE.fullmatch(value):
                kind = wrapper_kind(source, token.start) or "const"
            elif legacy_script and (has_cjk(value) or (
                    value in ("Eddington", "Cottingham") and wrapper_kind(source, token.start))):
                kind = "const" if _inside(token.start, consts) else wrapper_kind(source, token.start)
            else:
                continue
            if kind is None:
                continue
            entry = found.setdefault(value, {"refs": set(), "kinds": set()})
            entry["refs"].add("%s:%d" % (rel(path), token.line))
            entry["kinds"].add(kind)
    return found


def command_extract(args: argparse.Namespace) -> int:
    found = collect_msgids()
    conflicts = sorted(msgid for msgid, entry in found.items()
                       if "tn" in entry["kinds"] and "t" in entry["kinds"])
    if conflicts:
        for msgid in conflicts:
            print("CONFLICT: used through both L.t and L.tn: " + msgid.replace("\n", "\\n"))
        print("extract: %d conflicting msgid(s), nothing written" % len(conflicts))
        return 1
    plurals = {msgid for msgid, entry in found.items() if "tn" in entry["kinds"]}
    refs = {msgid: sorted(entry["refs"]) for msgid, entry in found.items()}
    msgids = sorted(refs)
    write_po(PO_DIR / "messages.pot", _pot_header(),
             {msgid: [""] * plural_forms("en") if msgid in plurals else "" for msgid in msgids},
             refs, plurals)
    print("extract: %d msgids -> locale/messages.pot" % len(msgids))
    v2_msgids = [msgid for msgid in msgids if V2_MSGID_RE.fullmatch(msgid)]
    for locale in (*LOCALES, "zh_TW"):
        locale_msgids = v2_msgids if locale == "zh_TW" else msgids
        if locale == "zh_TW" and not locale_msgids:
            continue
        path = PO_DIR / ("%s.po" % locale)
        header, entries = parse_po(path)
        header = with_plural_forms(header or _po_header(locale), locale)
        count = plural_forms(locale)
        before = len(entries)
        for msgid in locale_msgids:
            current = entries.get(msgid)
            if msgid in plurals:
                forms = current if isinstance(current, list) else [""] if not current else [str(current)]
                entries[msgid] = list(forms[:count]) + [""] * max(0, count - len(forms))
            elif isinstance(current, list):
                entries[msgid] = current[0] if current else ""
            elif current is None:
                entries[msgid] = ""
        write_po(path, header, entries, plurals=plurals)
        print("extract: %s.po %d -> %d entries" % (locale, before, len(entries)))
    return 0


# --- check ----------------------------------------------------------------

SPEC_RE = re.compile(r"%(?:%|[-+ 0#]*\d*(?:\.\d+)?[a-zA-Z])")
TAG_RE = re.compile(r"\[(/?)([A-Za-z][A-Za-z0-9]*)(?:=[^\]]*)?\]")
IGNORED_TAGS = {"lb", "rb"}


def placeholders(text: str) -> list[str]:
    """In order: callers pass their arguments in the msgid's order, and GDScript's
    ``%`` has no positional form, so a translation cannot move them."""
    return [match.group(0) for match in SPEC_RE.finditer(text)]


def tag_problems(msgid: str, msgstr: str) -> list[str]:
    problems = []

    def tags(text: str) -> list[tuple[bool, str]]:
        return [(match.group(1) == "/", match.group(2).lower())
                for match in TAG_RE.finditer(text) if match.group(2).lower() not in IGNORED_TAGS]

    source_tags = tags(msgid)
    translated_tags = tags(msgstr)
    if Counter(name for _, name in source_tags) != Counter(name for _, name in translated_tags):
        problems.append("BBCode tags differ")
    stack: list[str] = []
    balanced = True
    for closing, name in translated_tags:
        if closing:
            if not stack or stack.pop() != name:
                balanced = False
                break
        else:
            stack.append(name)
    if not balanced or stack:
        problems.append("BBCode tags unbalanced")
    return problems


def _translated_problems(locale: str, msgid: str, msgstr: str) -> int:
    """Placeholder and BBCode problems in one translated string."""
    problems = 0
    if placeholders(msgid) != placeholders(msgstr):
        print("PLACEHOLDERS %s: %s" % (locale, msgid.replace("\n", "\\n")))
        problems += 1
    for problem in tag_problems(msgid, msgstr):
        print("%s %s: %s" % (problem.upper().replace(" ", "-"), locale, msgid.replace("\n", "\\n")))
        problems += 1
    return problems


def _bbcode(text: str) -> list[str]:
    return [match.group() for match in TAG_RE.finditer(text)]


def check_v2_catalogs(found: dict[str, dict], locales: tuple[str, ...] = LOCALES) -> int:
    """Report stable v2 translation problems against the zh_TW source."""
    used = {msgid: entry for msgid, entry in found.items()
            if V2_MSGID_RE.fullmatch(msgid)}
    catalogs = {}
    for locale in ("zh_TW", *locales):
        fuzzy: set[str] = set()
        _, entries = parse_po(PO_DIR / f"{locale}.po", fuzzy=fuzzy)
        catalogs[locale] = entries, fuzzy

    failures = 0
    for msgid, entry in sorted(used.items()):
        source = catalogs["zh_TW"][0].get(msgid)
        kinds = entry["kinds"]
        plural = "tn" in kinds or ("t" not in kinds and isinstance(source, list))
        reference = source[0] if isinstance(source, list) and source else source

        for locale, (entries, fuzzy) in catalogs.items():
            value = entries.get(msgid)
            forms = value if isinstance(value, list) else [value]
            problems = []
            if value is None:
                problems.append("missing entry")
            else:
                if msgid in fuzzy:
                    problems.append("fuzzy entry")
                expected_count = plural_forms(locale) if plural else 1
                if plural != isinstance(value, list) or len(forms) != expected_count:
                    problems.append("incorrect plural forms")
                if any(not form.strip() for form in forms):
                    problems.append("empty translation")
                if isinstance(reference, str) and reference.strip():
                    for form in forms:
                        if placeholders(reference) != placeholders(form):
                            problems.append("placeholders differ from zh_TW")
                        if _bbcode(reference) != _bbcode(form):
                            problems.append("BBCode differs from zh_TW")
            for problem in problems:
                print(f"{locale}: {msgid}: {problem}")
                failures += 1

    print(f"v2 catalogs: {len(used)} IDs across {len(catalogs)} catalogs, {failures} problems")
    return failures

# --- pseudo ---------------------------------------------------------------

# Full-width ASCII (U+FF01–U+FF5E) folds to its ASCII counterpart.
PSEUDO_PUNCT: dict[str, str] = {chr(cp): chr(cp - 0xFEE0) for cp in range(0xFF01, 0xFF5F)}
PSEUDO_PUNCT.update({
    "　": " ", "、": ",", "。": ".", "〃": '"',
    "〈": "<", "〉": ">", "《": '"', "》": '"',
    "「": '"', "」": '"', "『": "'", "』": "'",
    "【": "[", "】": "]", "〔": "[", "〕": "]",
    "〖": "[", "〗": "]", "〘": "[", "〙": "]",
    "〚": "[", "〛": "]", "〜": "~", "〝": '"',
    "〞": '"', "〟": '"', "・": " ",
    "｟": "(", "｠": ")", "｡": ".", "｢": '"',
    "｣": '"', "､": ",", "･": " ",
})


def _cjk_punctuation(ch: str) -> bool:
    """CJK punctuation and full-width forms, as opposed to letters and ideographs."""
    cp = ord(ch)
    return (0x3000 <= cp <= 0x303F or cp in (0x30A0, 0x30FB)
            or 0xFF00 <= cp <= 0xFFEF)


def pseudo_hashes(msgids: list[str]) -> dict[str, str]:
    """A stable 4-hex hash per msgid, salted until no two msgids share one."""
    used: dict[str, str] = {}
    out: dict[str, str] = {}
    for msgid in sorted(msgids):
        salt = 0
        while True:
            seed = msgid if salt == 0 else "%s\x00%d" % (msgid, salt)
            candidate = hashlib.sha1(seed.encode("utf-8")).hexdigest()[:4]
            if candidate not in used:
                break
            salt += 1
        used[candidate] = msgid
        out[msgid] = candidate
    return out


def _pseudo_words(length: int) -> str:
    """``length`` characters broken into words, so text wraps as English does."""
    return ("xxxxx " * (length // 6 + 1))[:length]


def pseudo_text(msgid: str, tag: str) -> str:
    """The msgid with each CJK run as ``x`` per character plus a hash, tags and specs kept."""
    protected = sorted([(match.start(), match.end()) for match in SPEC_RE.finditer(msgid)]
                       + [(match.start(), match.end()) for match in TAG_RE.finditer(msgid)])
    out: list[str] = []
    run = 0
    hashed = False
    i, n = 0, len(msgid)
    span = 0

    def flush() -> None:
        nonlocal run, hashed
        if run:
            out.append(_pseudo_words(3 * run) + tag)
            hashed = True
            run = 0

    while i < n:
        while span < len(protected) and protected[span][1] <= i:
            span += 1
        if span < len(protected) and protected[span][0] == i:
            flush()
            out.append(msgid[i:protected[span][1]])
            i = protected[span][1]
            span += 1
            continue
        ch = msgid[i]
        if ch == "\n" or not CJK_RE.match(ch):
            flush()
            out.append(ch)
        elif ch in PSEUDO_PUNCT:
            flush()
            out.append(PSEUDO_PUNCT[ch])
        elif _cjk_punctuation(ch):
            flush()
            out.append(" ")
        else:
            run += 1
        i += 1
    flush()
    text = "".join(out)
    if not hashed:
        text += tag
    return text


def command_pseudo(args: argparse.Namespace) -> int:
    found = collect_msgids()
    hashes = pseudo_hashes(list(found))
    _, source_entries = parse_po(PO_DIR / "zh_TW.po")
    data = {}
    for msgid in sorted(found):
        source = source_entries[msgid] if V2_MSGID_RE.fullmatch(msgid) else msgid
        if isinstance(source, list):
            source = source[0]
        data[msgid] = pseudo_text(source, hashes[msgid])
    problems = sorted(msgid for msgid, value in data.items() if has_cjk(value))
    if problems:
        for msgid in problems:
            print("PSEUDO CJK LEFT: " + msgid.replace("\n", "\\n"))
        print("pseudo: %d msgid(s) still carry CJK, nothing written" % len(problems))
        return 1
    path = Path(args.out)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=0, sort_keys=True) + "\n",
                    encoding="utf-8")
    print("pseudo: %d msgids -> %s" % (len(data), args.out))
    return 0


# --- apply ----------------------------------------------------------------


def command_apply(args: argparse.Namespace) -> int:
    """Write translations from a JSON batch into one catalogue, atomically."""
    locale = args.locale
    if locale not in LOCALES:
        print("apply: unknown locale %s" % locale)
        return 1
    path = PO_DIR / ("%s.po" % locale)
    if not path.exists():
        print("apply: no catalogue at locale/%s.po" % locale)
        return 1
    try:
        data = json.loads(Path(args.file).read_text(encoding="utf-8"))
    except (OSError, ValueError) as error:
        print("apply: cannot read %s: %s" % (args.file, error))
        return 1
    if not isinstance(data, list):
        print("apply: %s is not a JSON array" % args.file)
        return 1
    _, entries = parse_po(path)
    count = plural_forms(locale)
    problems = 0
    updates: dict[str, object] = {}
    for item in data:
        if not isinstance(item, dict) or "msgid" not in item:
            print("apply: entry without msgid: %r" % (item,))
            problems += 1
            continue
        msgid = item["msgid"]
        if msgid not in entries:
            print("apply: unknown msgid: %s" % str(msgid).replace("\n", "\\n"))
            problems += 1
            continue
        plural_entry = isinstance(entries[msgid], list)
        if ("msgstr_plural" in item) != plural_entry:
            print("apply: %s entry given %s: %s"
                  % ("plural" if plural_entry else "singular",
                     "msgstr_plural" if "msgstr_plural" in item else "msgstr",
                     str(msgid).replace("\n", "\\n")))
            problems += 1
            continue
        if "msgstr_plural" in item:
            forms = item["msgstr_plural"]
            if not isinstance(forms, list) or len(forms) != count or not all(
                    isinstance(form, str) for form in forms):
                print("apply: plural forms must be %d strings: %s"
                      % (count, str(msgid).replace("\n", "\\n")))
                problems += 1
                continue
            value: object = list(forms)
            checked = forms
        elif "msgstr" in item:
            if not isinstance(item["msgstr"], str):
                print("apply: msgstr is not a string: %s" % str(msgid).replace("\n", "\\n"))
                problems += 1
                continue
            value = item["msgstr"]
            checked = [value]
        else:
            print("apply: entry has no msgstr: %s" % str(msgid).replace("\n", "\\n"))
            problems += 1
            continue
        for form in checked:
            if placeholders(msgid) != placeholders(form):
                print("apply: placeholders differ: %s" % str(msgid).replace("\n", "\\n"))
                problems += 1
            for problem in tag_problems(msgid, form):
                print("apply: %s: %s" % (problem, str(msgid).replace("\n", "\\n")))
                problems += 1
        updates[msgid] = value
    if not problems and apply_entries(path, updates):
        problems += 1
    if problems:
        print("apply: %d problem(s), nothing written" % problems)
        return 1
    print("apply: %d entries -> locale/%s.po" % (len(updates), locale))
    return 0


def command_check(args: argparse.Namespace) -> int:
    failures = 0
    for path in script_paths():
        source = path.read_text(encoding="utf-8")
        editable, _ = analysis(source, path)
        for token in editable:
            value = decode_escapes(source[token.content_start:token.content_end], token.raw)
            print("UNWRAPPED %s:%d: %s" % (rel(path), token.line, value.replace("\n", "\\n")))
            failures += 1

    if args.require_translated:
        locales = LOCALES
        if args.locales:
            locales = tuple(name.strip() for name in args.locales.split(",") if name.strip())
            unknown = [name for name in locales if name not in LOCALES]
            if unknown:
                print("UNKNOWN LOCALE: %s" % ", ".join(unknown))
                return 1
        found = collect_msgids()
        failures += check_v2_catalogs(found, locales)
        found = {msgid: entry for msgid, entry in found.items()
                 if not V2_MSGID_RE.fullmatch(msgid)}
        plurals = {msgid for msgid, entry in found.items() if "tn" in entry["kinds"]}
        for locale in locales:
            path = PO_DIR / ("%s.po" % locale)
            if not path.exists():
                print("MISSING %s" % rel(path))
                failures += 1
                continue
            _, entries = parse_po(path)
            count = plural_forms(locale)
            for msgid in sorted(found):
                current = entries.get(msgid)
                if msgid in plurals:
                    forms = current if isinstance(current, list) else []
                    for index in range(count):
                        form = forms[index] if index < len(forms) else ""
                        if not form:
                            print("UNTRANSLATED %s: %s [%d]" % (locale, msgid.replace("\n", "\\n"), index))
                            failures += 1
                            continue
                        failures += _translated_problems(locale, msgid, form)
                else:
                    msgstr = current if isinstance(current, str) else ""
                    if not msgstr:
                        print("UNTRANSLATED %s: %s" % (locale, msgid.replace("\n", "\\n")))
                        failures += 1
                        continue
                    failures += _translated_problems(locale, msgid, msgstr)

    print("check: %d problem(s)" % failures)
    return 1 if failures else 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("wrap", help="wrap CJK literals in L.t(...)")
    sub.add_parser("extract", help="write messages.pot and merge the .po files")
    check = sub.add_parser("check", help="gate unwrapped literals and translations")
    check.add_argument("--require-translated", action="store_true",
                       help="also check translations, including stable v2 IDs")
    check.add_argument("--locales", default=None,
                       help="comma-separated en, ja and ko catalogues (default all, v2 also checks zh_TW)")
    apply = sub.add_parser("apply", help="write a JSON batch into one catalogue")
    apply.add_argument("locale")
    apply.add_argument("file")
    pseudo = sub.add_parser("pseudo", help="write an ASCII pseudo catalogue")
    pseudo.add_argument("out")
    args = parser.parse_args(argv)
    if args.command == "wrap":
        return command_wrap(args)
    if args.command == "extract":
        return command_extract(args)
    if args.command == "apply":
        return command_apply(args)
    if args.command == "pseudo":
        return command_pseudo(args)
    return command_check(args)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
