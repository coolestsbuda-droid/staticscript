#!/usr/bin/env python3
"""Check that relative links in the repository's Markdown files resolve.

Fenced code blocks and inline code are ignored. http(s)/mailto links and pure
#anchors are not checked.  Usage: python scripts/check_links.py
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LINK = re.compile(r"(?<!\!)\[[^\]]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")
FENCE = re.compile(r"^(```|~~~).*?^\1\s*$", re.S | re.M)
INLINE = re.compile(r"`[^`\n]*`")


def main():
    bad = 0
    files = [p for p in ROOT.rglob("*.md") if ".git" not in p.parts]
    for md in sorted(files):
        text = INLINE.sub("", FENCE.sub("", md.read_text(encoding="utf-8")))
        for target in LINK.findall(text):
            if re.match(r"^(https?:|mailto:|#)", target):
                continue
            path = target.split("#", 1)[0]
            if path and not (md.parent / path).exists():
                bad += 1
                print(f"{md.relative_to(ROOT)}: broken link -> {target}")
    print(f"Checked {len(files)} Markdown files: {bad} broken link(s)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
