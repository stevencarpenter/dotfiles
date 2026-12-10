#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = []
# ///
"""Checks that AeroSpace, JankyBorders and SketchyBar agree on shared values."""

from __future__ import annotations

import re
import tomllib
import unittest
from pathlib import Path

CONFIG = Path(__file__).resolve().parents[1] / "home/.config"
BORDERSRC = CONFIG / "borders/bordersrc"
SKETCHYBARRC = CONFIG / "sketchybar/sketchybarrc"
SKETCHYBAR_PERSONAL_ENV = CONFIG / "sketchybar/machine.personal.env"
AEROSPACE_PERSONAL = CONFIG / "aerospace/aerospace.personal.toml"
AEROSPACE_WORK = CONFIG / "aerospace/aerospace.work.toml"
AEROSPACE_TOP_GAP_RESERVES_SKETCHYBAR = {
    AEROSPACE_PERSONAL: True,
    AEROSPACE_WORK: False,
}
BORDER_GAPS = (
    ("inner", "horizontal"),
    ("inner", "vertical"),
    ("outer", "left"),
    ("outer", "right"),
    ("outer", "bottom"),
)


def capture(path: Path, pattern: str) -> str:
    """Return the first group of the only line in ``path`` that matches ``pattern``.

    Args:
        path: File to search.
        pattern: Regular expression with one group, matched per line.

    Returns:
        The captured text.

    Raises:
        AssertionError: No line, or more than one line, matches.
    """
    matches = re.findall(pattern, path.read_text(encoding="utf-8"), re.MULTILINE)
    if len(matches) != 1:
        raise AssertionError(
            f"{path}: expected one match for {pattern!r}, found {matches}"
        )
    return matches[0]


def border_width() -> float:
    """Return the JankyBorders width that bordersrc starts with.

    Returns:
        Border width in points.
    """
    return float(capture(BORDERSRC, r"^\s*width=([0-9.]+)\s*$"))


def sketchybar_height() -> int:
    """Return the SketchyBar bar height that sketchybarrc exports.

    Returns:
        Bar height in points.
    """
    return int(capture(SKETCHYBARRC, r"^export SKETCHYBAR_BAR_HEIGHT=(\d+)$"))


def load_toml(path: Path) -> dict:
    """Parse a TOML file.

    Args:
        path: TOML file.

    Returns:
        The parsed document.
    """
    with path.open("rb") as handle:
        return tomllib.load(handle)


class TilingConfigConsistencyTest(unittest.TestCase):
    """Values that one tool's config repeats from another's."""

    def test_focus_hook_restores_bordersrc_width(self) -> None:
        """Each AeroSpace focus hook toggles between no border and the bordersrc width."""
        for path in AEROSPACE_TOP_GAP_RESERVES_SKETCHYBAR:
            (hook,) = load_toml(path)["on-focus-changed"]
            widths = [float(w) for w in re.findall(r"borders width=([0-9.]+)", hook)]
            self.assertEqual(widths, [0.0, border_width()], path)

    def test_gaps_equal_border_width(self) -> None:
        """Each AeroSpace gap leaves one border width between windows and screen edges."""
        for path in AEROSPACE_TOP_GAP_RESERVES_SKETCHYBAR:
            gaps = load_toml(path)["gaps"]
            for side, edge in BORDER_GAPS:
                self.assertEqual(
                    float(gaps[side][edge]), border_width(), f"{path} {side}.{edge}"
                )

    def test_top_gap_reserves_sketchybar_height(self) -> None:
        """The top gap adds the SketchyBar height where macOS does not reserve the top strip."""
        for path, reserves_bar in AEROSPACE_TOP_GAP_RESERVES_SKETCHYBAR.items():
            expected = border_width() + (sketchybar_height() if reserves_bar else 0)
            self.assertEqual(
                float(load_toml(path)["gaps"]["outer"]["top"]), expected, path
            )

    def test_sketchybar_workspaces_match_persistent_workspaces(self) -> None:
        """SketchyBar draws exactly the workspaces AeroSpace keeps."""
        workspaces = capture(
            SKETCHYBAR_PERSONAL_ENV, r'^SKETCHYBAR_WORKSPACES="([^"]*)"$'
        ).split()
        self.assertEqual(
            workspaces, load_toml(AEROSPACE_PERSONAL)["persistent-workspaces"]
        )


if __name__ == "__main__":
    unittest.main()
