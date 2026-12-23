"""Tests for the TOML rendering helpers in ``codex_tui``."""

from __future__ import annotations

import tomllib

from mcp_sync.codex_tui import toml_string


def test_toml_string_escapes_control_characters_and_round_trips():
    """Newlines, tabs, quotes, backslashes and other controls survive TOML."""
    value = 'a "b" \\ c\nd\te\x01\x7f'
    assert tomllib.loads(f"k = {toml_string(value)}")["k"] == value
