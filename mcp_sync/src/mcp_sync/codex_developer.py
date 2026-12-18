"""Enforce Codex's top-level ``developer_instructions`` key in ``config.toml``.

The value is the body of the Claude Code output style
``~/.claude/output-styles/STE.md``, without its front matter. Codex sends it as a
developer message, which is the Codex equivalent of an output style. So one file
sets the output style for Claude Code, Codex and Pi.
"""

from __future__ import annotations

import re
import tomllib
from collections.abc import Callable

from mcp_sync.codex_tui import toml_string

type LogFn = Callable[[str], None]

KEY = "developer_instructions"
_ASSIGNMENT = re.compile(rf"""^\s*(?:{KEY}|"{KEY}"|'{KEY}')\s*=""")
_MAX_VALUE_LINES = 400


def output_style_body(text: str) -> str:
    """Return a Claude Code output-style file without its YAML front matter.

    ``scripts/output-style-body.awk`` implements the same rules for Pi.

    Args:
        text: The output-style file text.

    Returns:
        The body: a BOM and CR line ends removed, a front matter block dropped
        only when it has a closing fence, leading and trailing blank lines
        dropped, and indentation kept.
    """
    lines = text.removeprefix("\ufeff").splitlines()
    start = 0
    if lines and lines[0].strip(" \t") == "---":
        start = next(
            (i + 1 for i in range(1, len(lines)) if lines[i].strip(" \t") == "---"), 0
        )
    body = lines[start:]
    while body and not body[0].strip(" \t"):
        body.pop(0)
    while body and not body[-1].strip(" \t"):
        body.pop()
    return "\n".join(body)


def _without_key(lines: list[str], start: int, expected: dict) -> int | None:
    """Return the end index of the assignment that starts at ``start``.

    The assignment can span lines (a multi-line string). The end is the
    smallest index whose removal leaves valid TOML equal to ``expected``.
    """
    for end in range(start + 1, min(len(lines), start + _MAX_VALUE_LINES) + 1):
        candidate = "\n".join(lines[:start] + lines[end:])
        try:
            parsed = tomllib.loads(candidate)
        except tomllib.TOMLDecodeError:
            continue
        if parsed == expected:
            return end
    return None


def apply_developer_instructions(
    base_text: str,
    instructions: str,
    *,
    log_info: LogFn | None = None,
) -> str:
    """Set the top-level ``developer_instructions`` key to ``instructions``.

    Args:
        base_text: Existing ``config.toml`` contents.
        instructions: The value to enforce. Leading and trailing whitespace is removed.
        log_info: Optional info logger.

    Returns:
        The config text with the key set, or the original text when the key
        already has the value or the existing text is not valid TOML.
    """
    value = instructions.strip()
    if not value:
        return base_text
    try:
        parsed = tomllib.loads(base_text)
    except tomllib.TOMLDecodeError:
        if log_info is not None:
            log_info(f"Skipping codex {KEY} (existing config is not valid TOML)")
        return base_text
    if parsed.get(KEY) == value:
        return base_text

    newline = "\r\n" if "\r\n" in base_text else "\n"
    lines = base_text.splitlines()
    rendered = f"{KEY} = {toml_string(value)}"
    expected = {k: v for k, v in parsed.items() if k != KEY}

    if KEY in parsed:
        # Replace the existing top-level assignment in place. A line that
        # only looks like one (inside a table or a multi-line string) fails
        # the removal check in _without_key and is skipped.
        for start, line in enumerate(lines):
            if not _ASSIGNMENT.match(line):
                continue
            end = _without_key(lines, start, expected)
            if end is not None:
                new_lines = [*lines[:start], rendered, *lines[end:]]
                break
        else:
            if log_info is not None:
                log_info(f"Skipping codex {KEY} (cannot locate the existing value)")
            return base_text
    else:
        # The first line of a TOML document is always top-level.
        new_lines = [rendered, *lines]

    result = newline.join(new_lines) + newline
    try:
        rewritten = tomllib.loads(result)
    except tomllib.TOMLDecodeError:
        rewritten = None
    if rewritten != {**expected, KEY: value}:
        if log_info is not None:
            log_info(f"Skipping codex {KEY} (rewrite changed other keys)")
        return base_text
    return result
