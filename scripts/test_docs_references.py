#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = []
# ///
"""Fails when a doc names a repository path or symbol that no longer exists.

A reference is an inline code span whose first word is a path whose first segment
is a top-level entry of the repository. A span that follows a path span with only
whitespace between them is a symbol, and the file must contain it literally.
Spans with ~, $, %, a URL, a glob, a <placeholder> or a dfm adapter ID
(skills/v1) are not checked. Home targets such as .config/foo are not checked,
because an external bundle can supply them.
"""

from __future__ import annotations

import re
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DOC_GLOBS = ("docs/*.md", "docs/ai-tools/*.md")
EXCLUDED_DOCS = {
    "docs/m5-cutover.md": "historical record of the nix cutover; it names removed paths",
    "docs/package-mapping.md": "historical record of the nix to Homebrew mapping",
}
UNCHECKED_PREFIXES = ("~", "/", "$", "%", "-")
UNCHECKED_CHARACTERS = frozenset("*?[]{}<>$%")
FENCE = re.compile(r"^\s*(```|~~~)")
CODE_SPAN = re.compile(r"`([^`]+)`")
ADAPTER_ID = re.compile(r"[\w.-]+/v\d+")


@dataclass(frozen=True)
class Finding:
    """One reference that does not resolve.

    Attributes:
        doc: Repository-relative doc path.
        line: 1-based line number in the doc.
        message: What is missing.
    """

    doc: str
    line: int
    message: str


def repository_paths() -> set[str]:
    """Return every tracked or unignored file that exists, plus its parent directories.

    Returns:
        Repository-relative paths without a trailing slash.
    """
    listed = subprocess.run(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
        cwd=ROOT,
        check=True,
        capture_output=True,
        text=True,
    ).stdout.split("\0")
    paths: set[str] = set()
    for name in filter(None, listed):
        if not (ROOT / name).exists():
            continue
        parts = name.split("/")
        paths.update("/".join(parts[:end]) for end in range(1, len(parts) + 1))
    return paths


def resolve(token: str, top_level: set[str]) -> str | None:
    """Map a code-span word to the repository path it names.

    Args:
        token: First whitespace-separated word of a code span.
        top_level: First path segments of ``paths``.

    Returns:
        The repository-relative candidate path, or None when the word is not a
        checked reference. The candidate may not exist.
    """
    token = token.rstrip("/")
    if not token or token.startswith(UNCHECKED_PREFIXES) or "://" in token:
        return None
    if UNCHECKED_CHARACTERS.intersection(token) or ADAPTER_ID.fullmatch(token):
        return None
    if "/" not in token:
        return token if token in top_level else None
    return token if token.split("/", 1)[0] in top_level else None


def check_doc(doc: str, paths: set[str], top_level: set[str]) -> list[Finding]:
    """Check every inline code span outside fenced blocks in one doc.

    Args:
        doc: Repository-relative doc path.
        paths: Output of ``repository_paths``.
        top_level: First path segments of ``paths``.

    Returns:
        One finding per missing path or symbol.
    """
    findings: list[Finding] = []
    in_fence = False
    for number, line in enumerate((ROOT / doc).read_text().splitlines(), start=1):
        if FENCE.match(line):
            in_fence = not in_fence
            continue
        if in_fence:
            continue
        spans = list(CODE_SPAN.finditer(line))
        for index, span in enumerate(spans):
            words = span.group(1).split()
            path = resolve(words[0], top_level) if words else None
            if path is None:
                continue
            if path not in paths:
                findings.append(Finding(doc, number, f"missing path `{words[0]}`"))
                continue
            following = spans[index + 1] if index + 1 < len(spans) else None
            if following is None or line[span.end() : following.start()].strip():
                continue
            if not (ROOT / path).is_file():
                continue
            symbol = following.group(1)
            if symbol not in (ROOT / path).read_text(errors="replace"):
                findings.append(
                    Finding(doc, number, f"missing symbol `{symbol}` in `{path}`")
                )
    return findings


def main() -> int:
    """Check every doc and print each finding as doc:line.

    Returns:
        Process exit status: 1 when any reference is missing.
    """
    paths = repository_paths()
    top_level = {path.split("/", 1)[0] for path in paths}
    docs = sorted(
        str(path.relative_to(ROOT))
        for pattern in DOC_GLOBS
        for path in ROOT.glob(pattern)
    )
    checked = [doc for doc in docs if doc not in EXCLUDED_DOCS]
    findings = [
        finding for doc in checked for finding in check_doc(doc, paths, top_level)
    ]
    for finding in findings:
        print(f"{finding.doc}:{finding.line}: {finding.message}", file=sys.stderr)
    if findings:
        print(f"FAIL: {len(findings)} stale doc references", file=sys.stderr)
        return 1
    print(f"ok: doc references resolve in {len(checked)} docs")
    return 0


if __name__ == "__main__":
    sys.exit(main())
