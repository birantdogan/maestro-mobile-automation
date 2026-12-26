#!/usr/bin/env python3
"""Build the coverage table from Maestro flows, using the Git index at commit time."""
import argparse
import html
import os
from pathlib import Path
import re
import subprocess
import sys
from urllib.parse import quote

README = Path("README.md")
FLOWS = Path(".maestro")
START = "<!-- maestro-coverage:start -->"
END = "<!-- maestro-coverage:end -->"


def git(*args):
    return subprocess.check_output(["git", *args]).decode("utf-8")


def flow_paths(staged):
    if staged:
        entries = git("ls-files", "--stage", "-z", "--", ".maestro/").split("\0")
        files = (Path(e.split("\t", 1)[1]) for e in entries if e.startswith("100"))
    else:
        files = (p for p in FLOWS.iterdir() if p.is_file() and not p.is_symlink())
    return sorted(
        p for p in files
        if p.parent == FLOWS and p.suffix in (".yaml", ".yml")
        and p.stem != "config" and not p.name.startswith(".")
    )


def read(path, staged):
    if staged:
        return git("show", ":" + path.as_posix()).replace("\r\n", "\n")
    return path.read_text(encoding="utf-8")


def plain(text):
    return re.sub(r"([\\|`*_\[\]])", r"\\\1", html.escape(text, quote=False))


def scenario(path, contents):
    # A plain YAML comment keeps the description next to the test.
    prefix = "# Covers:"
    for line in contents.splitlines():
        if line.strip() == "---":
            break
        if line.startswith(prefix):
            note = line[len(prefix):].strip()
            if note:
                return note.replace("|", r"\|")
    title = re.sub(r"[-_ ]+", " ", re.sub(r"^settings[-_]", "", path.stem)).strip()
    return plain(title[:1].upper() + title[1:] or path.stem)


def render(doc, staged):
    if doc.count(START) != 1 or doc.count(END) != 1 or doc.index(START) > doc.index(END):
        sys.exit("README.md must contain one ordered pair of maestro-coverage markers.")
    paths = flow_paths(staged)
    noun = "flow" if len(paths) == 1 else "flows"
    rows = [START, "", f"**{len(paths)} YAML {noun}**", "",
            "| Flow file | Scenario |", "|---|---|"]
    for path in paths:
        link = f"[{plain(path.name)}]({quote(path.as_posix())})"
        rows.append(f"| {link} | {scenario(path, read(path, staged))} |")
    block = "\n".join(rows + ["", END])
    if block.count(START) != 1 or block.count(END) != 1:
        sys.exit("Reserved coverage marker in a flow description.")
    return doc.partition(START)[0] + block + doc.partition(END)[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true", help="Fail on stale coverage without editing files")
    mode.add_argument("--staged", action="store_true", help="Sync coverage from staged flows for pre-commit")
    args = parser.parse_args()
    os.chdir(Path(__file__).resolve().parents[1])
    if README.is_symlink():
        sys.exit("Expected a regular README.md file.")
    original = read(README, args.staged)
    updated = render(original, args.staged)
    if updated == original:
        return
    if args.check:
        sys.exit("Coverage is out of date. Run python3 scripts/update-readme.py and stage README.md.")
    if args.staged and (not README.is_file() or read(README, False) != original):
        sys.exit("README.md has unstaged edits. Stage or stash those edits before retrying.")
    README.write_text(updated, encoding="utf-8")
    if args.staged:
        git("add", "--", "README.md")
    print("Updated README.md test coverage.")


if __name__ == "__main__":
    main()
