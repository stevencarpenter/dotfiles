"""Tests for Codex ``developer_instructions`` enforcement."""

from __future__ import annotations

import subprocess
from pathlib import Path

import pytest
import tomllib

from mcp_sync import load_master_config, sync_codex_mcp
from mcp_sync.codex_developer import apply_developer_instructions, output_style_body
from mcp_sync.codex_tui import toml_string
from mcp_sync.drift import drift_report
from mcp_sync.sync import run_sync

POINTER = 'Apply the "STE" policy.\nCheck it before you send.\n'
STYLE_FILE = "---\nname: STE\nkeep-coding-instructions: true\n---\n\n" + POINTER


def _write(path: Path, text: str) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")
    return path


def test_toml_string_escapes_control_characters_and_round_trips():
    """Newlines, tabs, quotes, backslashes and other controls survive TOML."""
    value = 'a "b" \\ c\nd\te\x01\x7f'
    assert tomllib.loads(f"k = {toml_string(value)}")["k"] == value


def test_output_style_body_drops_front_matter():
    """Only the body of the output style reaches Codex."""
    assert output_style_body(STYLE_FILE) == POINTER.strip()
    assert output_style_body("\ufeff" + STYLE_FILE) == POINTER.strip()
    assert output_style_body("\n  plain text\n\n") == "  plain text"
    assert output_style_body("---\nunclosed\n") == "---\nunclosed"


AWK = Path(__file__).resolve().parents[2] / "scripts" / "output-style-body.awk"
PARITY_CASES = [
    STYLE_FILE,
    "\ufeff" + STYLE_FILE,
    STYLE_FILE.replace("\n", "\r\n"),
    "--- \nname: x\n---\t\n\n  indented first\nnext\n\n\n",
    "---\nunclosed\nbody\n",
    "no front matter\n",
    "\n\n",
]


@pytest.mark.parametrize("text", PARITY_CASES)
def test_awk_and_python_give_the_same_body(tmp_path, text):
    """Pi (awk) and Codex (Python) get the same output-style body."""
    style = tmp_path / "STE.md"
    style.write_bytes(text.encode("utf-8"))
    out = subprocess.run(
        ["awk", "-f", str(AWK), str(style)],
        check=True,
        capture_output=True,
        env={"LC_ALL": "C", "PATH": "/usr/bin:/bin"},
    ).stdout.decode("utf-8")
    assert out.removesuffix("\n") == output_style_body(text)


def test_inserts_key_at_top_of_file():
    """A new key goes on the first line, which is always top-level."""
    base = 'model = "m"\n\n[tui]\nx = 1\n'
    result = apply_developer_instructions(base, POINTER)
    parsed = tomllib.loads(result)
    assert parsed["developer_instructions"] == POINTER.strip()
    assert parsed["model"] == "m"
    assert parsed["tui"] == {"x": 1}
    assert result.startswith("developer_instructions = ")


def test_adds_key_when_there_is_no_table():
    """A config with only top-level keys gets the key."""
    result = apply_developer_instructions('model = "m"\n', POINTER)
    assert tomllib.loads(result) == {
        "model": "m",
        "developer_instructions": POINTER.strip(),
    }


def test_replaces_single_line_value_in_place():
    """An old one-line value is replaced at its own position."""
    base = 'developer_instructions = "old"\nmodel = "m"\n[a]\nb = 1\n'
    result = apply_developer_instructions(base, POINTER)
    assert result.splitlines()[1] == 'model = "m"'
    assert tomllib.loads(result)["developer_instructions"] == POINTER.strip()


def test_replaces_multi_line_value():
    """A multi-line string value is removed completely before the rewrite."""
    base = 'developer_instructions = """\nold\n[not-a-table]\n"""\nmodel = "m"\n[a]\nb = 1\n'
    result = apply_developer_instructions(base, POINTER)
    parsed = tomllib.loads(result)
    assert parsed == {
        "developer_instructions": POINTER.strip(),
        "model": "m",
        "a": {"b": 1},
    }
    assert "old" not in result


def test_table_key_with_same_name_is_not_touched():
    """Only the top-level key is managed, not one inside a table."""
    base = '[agents.x]\ndeveloper_instructions = "role"\n'
    parsed = tomllib.loads(apply_developer_instructions(base, POINTER))
    assert parsed["agents"]["x"]["developer_instructions"] == "role"
    assert parsed["developer_instructions"] == POINTER.strip()


def test_current_value_and_blank_pointer_are_noops():
    """A matching value or an empty pointer leaves the text byte-identical."""
    base = f"developer_instructions = {toml_string(POINTER.strip())}\n# keep\n"
    assert apply_developer_instructions(base, POINTER) == base
    assert apply_developer_instructions('model = "m"\n', "  \n") == 'model = "m"\n'


def test_array_line_that_looks_like_a_table_is_not_a_header():
    """An array element line that starts with "[" does not move the insert point."""
    base = "m = [\n[1, 2],\n]\n[t]\nx = 1\n"
    parsed = tomllib.loads(apply_developer_instructions(base, POINTER))
    assert parsed == {
        "developer_instructions": POINTER.strip(),
        "m": [[1, 2]],
        "t": {"x": 1},
    }


def test_existing_value_after_multi_line_array_is_replaced():
    """The old key is found even after an array that spans lines."""
    base = 'm = [\n[1, 2],\n]\ndeveloper_instructions = "old"\n[t]\nx = 1\n'
    parsed = tomllib.loads(apply_developer_instructions(base, POINTER))
    assert parsed["developer_instructions"] == POINTER.strip()
    assert parsed["m"] == [[1, 2]]


def test_quoted_existing_key_is_replaced():
    """A quoted key is the same key and is replaced, not duplicated."""
    base = '"developer_instructions" = "old"\n[t]\nx = 1\n'
    parsed = tomllib.loads(apply_developer_instructions(base, POINTER))
    assert parsed == {"developer_instructions": POINTER.strip(), "t": {"x": 1}}


def test_crlf_line_endings_are_kept():
    """A CRLF config stays CRLF after the rewrite."""
    base = 'model = "m"\r\n[t]\r\nx = 1\r\n'
    result = apply_developer_instructions(base, POINTER)
    assert result.count("\r\n") == 4
    assert "\n" not in result.replace("\r\n", "")


def test_invalid_toml_is_skipped_and_logged():
    """A config that does not parse is not changed."""
    logged: list[str] = []
    base = "model =\n"
    assert apply_developer_instructions(base, POINTER, log_info=logged.append) == base
    assert any("not valid TOML" in line for line in logged)


def test_sync_sets_key_from_pointer_file(temp_home, monkeypatch_home, master_config):
    """sync_codex_mcp copies the STE output-style body into config.toml."""
    _write(temp_home / ".claude" / "output-styles" / "STE.md", STYLE_FILE)
    codex_path = _write(
        temp_home / ".codex" / "config.toml", 'model = "m"\n\n[desktop]\nx = 1\n'
    )

    sync_codex_mcp(master_config)
    first = codex_path.read_text(encoding="utf-8")
    sync_codex_mcp(master_config)

    parsed = tomllib.loads(first)
    assert parsed["developer_instructions"] == POINTER.strip()
    assert "keep-coding-instructions" not in first
    assert parsed["desktop"] == {"x": 1}
    assert codex_path.read_text(encoding="utf-8") == first


def test_sync_without_pointer_file_leaves_key_absent(
    temp_home, monkeypatch_home, master_config
):
    """Without the output-style file the key is neither added nor removed."""
    codex_path = _write(
        temp_home / ".codex" / "config.toml", 'developer_instructions = "own"\n'
    )
    sync_codex_mcp(master_config)
    parsed = tomllib.loads(codex_path.read_text(encoding="utf-8"))
    assert parsed["developer_instructions"] == "own"


def test_drift_is_clean_after_sync_and_reports_a_stale_value(
    temp_home, monkeypatch_home, master_config_file
):
    """The drift check sees an edited developer_instructions value."""
    _write(temp_home / ".claude" / "output-styles" / "STE.md", STYLE_FILE)
    run_sync(home=temp_home)
    master = load_master_config(master_config_file)
    entries = {e.name: e for e in drift_report(master, temp_home)}
    assert entries["codex"].status == "clean"

    codex_path = temp_home / ".codex" / "config.toml"
    text = codex_path.read_text(encoding="utf-8")
    codex_path.write_text(text.replace("Check it", "Skip it"), encoding="utf-8")
    entries = {e.name: e for e in drift_report(master, temp_home)}
    assert entries["codex"].status == "drift"
