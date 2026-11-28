#!/usr/bin/env python3
"""Check the file:line trace tags of docs/METHODS.md against the working tree.

For every tag (`[File.mc:12-15]`, `source/ui/X.mc:3,8-9`, ...) the script
asserts that the cited file exists and that every cited line lies inside it.
Tags that start with `main:` cite the legacy filter on the `main` branch and
are only counted. It then

  * prints the number of tags per file,
  * writes a review table (doc line, tag, claim context, first cited code
    line) to a text file, so each tag can be read against the claim,
  * lists the tags whose claim names code identifiers (words in backticks)
    that do not occur in the cited lines. This is a heuristic to guide the
    reader, not a failure: a tag can be right although the claim paraphrases.

A range inside the file proves only that the line exists. Whether it supports
the claim is a human judgement, which the table is for.

Usage (from the repository root, no bytecode):

    python3 -B research/methods-trace/check_trace_tags.py
    python3 -B research/methods-trace/check_trace_tags.py --table out.txt

Exit status 1 when a tag cites a missing file or a line outside the file.
Standard library only.
"""
import argparse
import re
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
DOC = REPO / "docs" / "METHODS.md"
DEFAULT_TABLE = Path(__file__).resolve().parent / "results" / "tag_table.txt"

TAG_RE = re.compile(
    r"(?P<main>main:)?"
    r"(?P<path>(?:[A-Za-z0-9_.-]+/)*[A-Za-z0-9_-]+\.(?:mc|xml|py|ts|jungle))"
    r":(?P<spec>\d+(?:-\d+)?(?:,\d+(?:-\d+)?)*)"
)
IDENT_RE = re.compile(r"`([A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)*"
                      r"(?:\(\))?)`")


def tracked_files():
    out = subprocess.run(["git", "ls-files"], cwd=REPO, capture_output=True,
                         text=True, check=True).stdout
    index = {}
    for p in out.split("\n"):
        if p.endswith((".mc", ".xml", ".py", ".ts", ".jungle")):
            index.setdefault(p.rsplit("/", 1)[-1], []).append(p)
    return index


def resolve(path, index):
    cands = [c for c in index.get(path.rsplit("/", 1)[-1], [])
             if c == path or c.endswith("/" + path)]
    if len(cands) > 1:
        cands = [c for c in cands
                 if not c.startswith(("research/", "web/", "resources-"))]
    return cands[0] if len(cands) == 1 else None


def parse_spec(spec):
    parts = []
    for item in spec.split(","):
        a, _, b = item.partition("-")
        parts.append((int(a), int(b or a)))
    return parts


def claim_before(text, start):
    """The words of the claim that precede the tag, without other tags."""
    chunk = text[max(0, start - 220):start]
    chunk = chunk.replace("\n", " ")
    # keep only what follows the previous tag bracket or sentence end
    for sep in ("] ", "`; ", ". ", ": ", "| "):
        i = chunk.rfind(sep)
        if i != -1 and len(chunk) - i > 25:
            chunk = chunk[i + len(sep):]
    return chunk.strip()


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--table", default=str(DEFAULT_TABLE),
                    help="where to write the review table")
    args = ap.parse_args()

    text = DOC.read_text(encoding="utf-8")
    index = tracked_files()
    cache = {}
    per_file = {}
    errors = []
    rows = []
    weak = []
    n_main = 0
    n_tags = 0

    for m in TAG_RE.finditer(text):
        docline = text.count("\n", 0, m.start()) + 1
        if m.group("main"):
            n_main += 1
            continue
        n_tags += 1
        path = resolve(m.group("path"), index)
        label = "%s:%s" % (m.group("path"), m.group("spec"))
        if path is None or not (REPO / path).is_file():
            errors.append("METHODS.md:%d  %s  file not found" % (docline,
                                                                 label))
            continue
        per_file[path] = per_file.get(path, 0) + 1
        if path not in cache:
            body = (REPO / path).read_text(encoding="utf-8").split("\n")
            if body and body[-1] == "":
                body.pop()
            cache[path] = body
        lines = cache[path]
        parts = parse_spec(m.group("spec"))
        bad = [(a, b) for a, b in parts if a < 1 or b < a or b > len(lines)]
        if bad:
            errors.append("METHODS.md:%d  %s  outside %s (%d lines)"
                          % (docline, label, path, len(lines)))
            continue
        first = lines[parts[0][0] - 1].strip()
        claim = claim_before(text, m.start())
        cited = "\n".join("\n".join(lines[a - 1:b]) for a, b in parts)
        idents = []
        for token in IDENT_RE.findall(claim):
            word = token[:-2] if token.endswith("()") else token
            word = word.split(".")[-1]
            if len(word) >= 4 and word not in idents:
                idents.append(word)
        missing = [w for w in idents if w not in cited]
        flag = ""
        if idents and len(missing) == len(idents):
            flag = "  [no claim identifier in cited lines: %s]" % \
                ", ".join(missing[:4])
            weak.append("METHODS.md:%d  %s%s" % (docline, label, flag))
        rows.append("METHODS.md:%-4d | %s | %s | %d: %s%s" % (
            docline, path + ":" + m.group("spec"), claim[-110:],
            parts[0][0], first[:90], flag))

    print("tags checked (without main: ones): %d   main: tags (not checked, "
          "legacy filter): %d" % (n_tags, n_main))
    for path in sorted(per_file):
        print("  %-42s %4d" % (path, per_file[path]))

    table = Path(args.table)
    table.parent.mkdir(parents=True, exist_ok=True)
    table.write_text(
        "# doc line | tag | claim context | first cited line\n"
        + "\n".join(rows) + "\n", encoding="utf-8")
    print("review table: %s (%d rows)" % (table.relative_to(REPO), len(rows)))

    print("\nclaims whose backticked identifiers are all absent from the "
          "cited lines (read these first): %d" % len(weak))
    for w in weak:
        print("  " + w)
    if errors:
        print("\nERRORS:")
        for e in errors:
            print("  " + e)
        return 1
    print("\nall tags point to an existing file and to lines inside it")
    return 0


if __name__ == "__main__":
    sys.exit(main())
