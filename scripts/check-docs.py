#!/usr/bin/env python3
"""Keep the docs current-state, within budget, and the source files a readable size. Runs in CI.

Usage: check-docs.py [repo root, default: the folder above this script]

Fails when a standard doc holds history or outgrows its budget: version-by-version sections, CI
run IDs or numbers, "fixed in build N" notes, release-by-release lists, a ticked TODO item (a
finished item is deleted), a Status past 2 lines, or dates in CLAUDE.md, features.md and
architecture.md. setup.md's paragraph starting "Current:" is its one build line and may name the
build. Warns (GitHub annotation, no failure) when a doc passes 95% of its budget or a Swift file
passes SOURCE_LINES lines. Fails too when a filled button sets no text colour: the system's is too
pale to read on the light accent. The patterns match the workspace's budget hook, so any agent's edit is
caught here, whatever tool made it.
"""
import re
import sys
from pathlib import Path

KB = 1024
BUDGETS = {"CLAUDE.md": 8 * KB, "todo.md": 15 * KB, "setup.md": 15 * KB,
           "architecture.md": 25 * KB, "features.md": 20 * KB}
NEAR_BUDGET = 0.95
DATED_DOCS = {"CLAUDE.md", "features.md", "architecture.md"}
RELEASE_DOCS = {"CLAUDE.md", "features.md", "architecture.md"}   # todo's open items may name their build
SOURCE_DIRS = ("FlowState", "Tests")
SOURCE_LINES = 500
STATUS_LINES = 2
MONTHS = "January|February|March|April|May|June|July|August|September|October|November|December"
HISTORY = [
    (re.compile(r"^#{1,6}\s.*\bv?\d+\.\d+(\.\d+)?\b.*\b(additions?|changes|release|round|build)\b", re.I),
     "version-by-version heading"),
    (re.compile(r"^#{1,6}\s+v?\d+\.\d+\.\d+\b"), "version-by-version heading"),
    (re.compile(r"\brun\s+`?\d{8,}`?", re.I), "CI run ID"),
    (re.compile(r"\b(fixed|added|introduced|shipped|crashed|broke|failed)\s+in\s+build\s+\d+", re.I),
     "build history"),
    (re.compile(r"\bbuilds?\s+\d+\s+(crashed|broke|failed|fixed|was never|were never)", re.I), "build history"),
    (re.compile(r"\brun\s+\d{2,5}(?=\s*[:,;)]|\s+(passed|green|failed)\b)", re.I), "CI run number"),
]
RELEASE_LIST = re.compile(r"\bv?\d+\.\d+(\.\d+|\.x)?\s+\(builds?\s+\d+")
DONE_ITEM = re.compile(r"^\s*[-*+]\s+\[[xX]\]\s")
STATUS = re.compile(r"^\*\*Status:?\*\*")
DATED = re.compile(rf"\b(on|since|as of)\s+(\d{{1,2}}\s+({MONTHS})|({MONTHS})\s+\d{{1,2}})\b|\b20\d\d-\d\d-\d\d\b")
PROMINENT = re.compile(r"\.buttonStyle\(\.borderedProminent\)")
FENCE = re.compile(r"^\s*(```|~~~)")


def history_flags(name, text):
    flags, fenced, in_current, status = [], False, False, 0
    for number, line in enumerate(text.splitlines(), 1):
        if FENCE.match(line):
            fenced = not fenced
        if fenced:
            continue
        if name == "setup.md":
            in_current = line.startswith("Current:") or (in_current and line.strip() != "")
            if in_current:
                continue
        status = 1 if STATUS.match(line) else (status + 1 if status and line.strip() else 0)
        reason = next((why for rx, why in HISTORY if rx.search(line)), None)
        if reason is None and name == "todo.md" and DONE_ITEM.match(line):
            reason = "finished TODO item: delete it once its result is in the owning doc"
        if reason is None and name in RELEASE_DOCS and RELEASE_LIST.search(line):
            reason = "release-by-release list"
        if reason is None and name == "CLAUDE.md" and status == STATUS_LINES + 1:
            reason = f"Status over {STATUS_LINES} lines: stage and next transition only"
        if reason is None and name in DATED_DOCS and DATED.search(line):
            reason = "date in a current-state doc"
        if reason:
            flags.append((number, reason, line.strip()[:100]))
    return flags


def main():
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
    failures = 0
    for name, budget in BUDGETS.items():
        path = root / name
        if not path.is_file():
            continue
        size = path.stat().st_size
        if size > budget:
            failures += 1
            print(f"::error file={name}::{size} bytes, over its {budget}-byte budget: move text to its owning doc")
        elif size > NEAR_BUDGET * budget:
            print(f"::warning file={name}::{size} of {budget} bytes: make room before it grows")
        for number, reason, line in history_flags(name, path.read_text(encoding="utf-8")):
            failures += 1
            print(f"::error file={name},line={number}::{reason}: {line}")
    for folder in SOURCE_DIRS:
        for path in sorted((root / folder).rglob("*.swift")):
            source = path.read_text(encoding="utf-8").splitlines()
            lines = len(source)
            rel = path.relative_to(root).as_posix()
            for index, line in enumerate(source):
                if PROMINENT.search(line) and ".foregroundStyle(" not in "".join(source[index:index + 3]):
                    failures += 1
                    print(f"::error file={rel},line={index + 1}::filled button without a text colour: add .foregroundStyle(Theme.page)")
            if lines > SOURCE_LINES:
                print(f"::warning file={rel}::{lines} lines (over {SOURCE_LINES}): split it by subject when next changed")
    print(f"check-docs: {'FAIL' if failures else 'OK'}, {failures} problem(s)")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
