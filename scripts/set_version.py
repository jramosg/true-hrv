#!/usr/bin/env python3
"""Set the app version in every file that declares it.

    python3 scripts/set_version.py 1.0.0

The files and the exact text each one must contain are listed once, in
`release_files()`; tests/verify_project.py checks the same list, so the two can
not drift apart. Release-note files are renamed with the version. Mentions of the
old version that are not part of that list (prose such as "v1.1.0 or later") are
printed so they can be reviewed by hand.
"""
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MANIFEST = "manifest.xml"


def release_files(v):
    """(path, text that must be in the file) for a given version."""
    return (
        ("store/STORE_LISTING_EN.md", f"Version: {v} ·"),
        ("store/STORE_LISTING_EN.md", f"## What's New in v{v}"),
        ("store/STORE_LISTING_ES.md", f"Versión: {v} ·"),
        ("store/STORE_LISTING_ES.md", f"## Novedades de la v{v}"),
        (f"store/RELEASE_NOTES_{v}_EN.md", f"What's new in {v}"),
        (f"store/RELEASE_NOTES_{v}_ES.md", f"Novedades de la {v}"),
        ("PRIVACY.md", f"**App version / Versión:** {v}"),
        ("docs/index.html", f"Garmin Connect IQ · v{v}"),
        ("docs/index.html", f"App version {v}"),
        ("docs/index.html", f"Versión de la app {v}"),
        ("docs/USER_GUIDE.md", f"# TrueHRV v{v} "),
        ("web/src/config/site.ts", f"version: 'v{v}'"),
        ("CHANGELOG.md", f"## [{v}] - "),
    )


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return f.read()


def write(rel, text):
    with open(os.path.join(ROOT, rel), "w", encoding="utf-8") as f:
        f.write(text)


def current_version():
    m = re.search(r'<iq:application[^>]*\sversion="([^"]+)"', read(MANIFEST))
    return m.group(1) if m else None


def move(old, new):
    if not os.path.exists(os.path.join(ROOT, old)) or old == new:
        return
    tracked = subprocess.run(["git", "ls-files", "--error-unmatch", old],
                             cwd=ROOT, capture_output=True).returncode == 0
    cmd = ["git", "mv", old, new] if tracked else ["mv", old, new]
    subprocess.run(cmd, cwd=ROOT, check=True)


def main(argv):
    if len(argv) != 2 or not re.fullmatch(r"\d+\.\d+\.\d+", argv[1]):
        print(__doc__)
        return 2
    new, old = argv[1], current_version()
    if old is None:
        print("manifest.xml has no application version")
        return 1
    if old == new:
        print(f"already at {new}")
        return 0
    for (o_path, _), (n_path, _) in zip(release_files(old), release_files(new)):
        move(o_path, n_path)
    for (o_path, o_text), (n_path, n_text) in zip(release_files(old),
                                                  release_files(new)):
        if os.path.exists(os.path.join(ROOT, n_path)):
            text = read(n_path)
            if o_text in text:
                write(n_path, text.replace(o_text, n_text))
    write(MANIFEST, re.sub(r'(<iq:application[^>]*\sversion=")[^"]+"',
                           lambda m: m.group(1) + new + '"', read(MANIFEST),
                           count=1))
    print(f"version {old} -> {new}. Other mentions of {old} to review by hand:")
    out = subprocess.run(
        ["git", "grep", "-n", "-F", old, "--", ".", ":!web/pnpm-lock.yaml",
         ":!docs/BETA_HISTORY.md", ":!research", ":!docs/METHODS.md"],
        cwd=ROOT, capture_output=True, text=True).stdout.strip()
    print(out or "  none")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
