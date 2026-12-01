"""Tests for the ``targets`` switch: the config says which targets a sync writes."""

from __future__ import annotations

import json
from pathlib import Path

import pytest

from mcp_sync.capture import run_capture
from mcp_sync.drift import drift_report, run_check
from mcp_sync.sync import (
    load_merged_master,
    run_sync,
    sync_destinations,
    target_enabled,
)

REPO_MCP_DIR = Path(__file__).resolve().parents[2] / "home" / ".config" / "mcp"


def _write_master(home: Path, master_config: dict, targets: object) -> Path:
    path = home / ".config" / "mcp" / "mcp-master.json"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps({**master_config, "targets": targets}), encoding="utf-8")
    return path


def _written(home: Path) -> set[str]:
    return {dest.name for dest in sync_destinations(home) if dest.path.is_file()}


def _all_but(home: Path, *names: str) -> set[str]:
    return {dest.name for dest in sync_destinations(home)} - set(names)


def test_no_targets_key_writes_every_target(
    temp_home, monkeypatch_home, master_config_file
):
    """A config with no ``targets`` object leaves every target on."""
    assert run_sync(home=temp_home) == 0

    # ~/.claude.json is patched in place and does not exist in the fixture home.
    assert _written(temp_home) == _all_but(temp_home, "claude")


def test_target_set_to_false_is_not_written(temp_home, monkeypatch_home, master_config):
    """``"<name>": false`` stops the write; the other targets are not affected."""
    _write_master(temp_home, master_config, {"cursor": False, "junie": False})

    assert run_sync(home=temp_home) == 0

    assert _written(temp_home) == _all_but(temp_home, "claude", "cursor", "junie")


def test_patched_targets_can_be_turned_off(temp_home, monkeypatch_home, master_config):
    """The switch covers the Codex TOML patch and the co-owned JSON targets."""
    claude_path = temp_home / ".claude.json"
    claude_before = '{"mcpServers": {"hand": {"command": "echo"}}}'
    claude_path.write_text(claude_before, encoding="utf-8")
    _write_master(temp_home, master_config, {"codex": False, "claude": False})

    assert run_sync(home=temp_home) == 0

    assert not (temp_home / ".codex" / "config.toml").exists()
    assert claude_path.read_text(encoding="utf-8") == claude_before
    assert (temp_home / ".cursor" / "mcp.json").is_file()


def test_machine_overlay_sets_the_opposite_value(
    temp_home, monkeypatch_home, master_config
):
    """An identity overlay turns a target back on, or turns another one off."""
    master_path = _write_master(temp_home, master_config, {"cursor": False})
    overlay_path = temp_home / "machine.json"
    overlay_path.write_text(
        json.dumps({"targets": {"cursor": True, "vscode": False}}), encoding="utf-8"
    )

    exit_code = run_sync(
        master_path=master_path, home=temp_home, machine_config_path=overlay_path
    )

    assert exit_code == 0
    assert _written(temp_home) == _all_but(temp_home, "claude", "vscode")


@pytest.mark.parametrize(
    ("targets", "message"),
    [
        ({"cursr": False}, "Unknown name in 'targets': cursr"),
        ({"cursor": "off"}, "must be true or false: cursor"),
        (["cursor"], "must be an object"),
    ],
)
def test_invalid_targets_stop_the_sync_before_any_write(
    temp_home, monkeypatch_home, master_config, capsys, targets, message
):
    """A misspelled name must not leave its target on without a message."""
    _write_master(temp_home, master_config, targets)

    assert run_sync(home=temp_home) == 1

    assert _written(temp_home) == set()
    assert message in capsys.readouterr().out


def test_targets_object_does_not_reach_a_tool_config(
    temp_home, monkeypatch_home, master_config
):
    """The identity transform copies the master; ``targets`` must not go with it."""
    _write_master(temp_home, master_config, {"cursor": False})

    assert run_sync(home=temp_home) == 0

    for relative in (
        "Library/Application Support/Code/User/mcp.json",
        ".config/github-copilot/mcp.json",
    ):
        config = json.loads((temp_home / relative).read_text(encoding="utf-8"))
        assert "targets" not in config
        assert set(config["servers"]) == set(master_config["servers"])


def test_off_target_is_not_drift(temp_home, monkeypatch_home, master_config_file):
    """A file that an earlier sync wrote for an off target is not compared."""
    assert run_sync(home=temp_home) == 0
    junie_path = temp_home / ".junie" / "mcp" / "mcp.json"
    junie_path.write_text("{}", encoding="utf-8")
    (temp_home / ".cursor" / "mcp.json").unlink()
    assert run_check(master_path=master_config_file, home=temp_home) == 1

    master = json.loads(master_config_file.read_text(encoding="utf-8"))
    master_path = _write_master(temp_home, master, {"cursor": False, "junie": False})

    assert run_check(master_path=master_path, home=temp_home) == 0
    merged = load_merged_master(master_path, temp_home, None)
    statuses = {entry.name: entry.status for entry in drift_report(merged, temp_home)}
    assert statuses["cursor"] == "disabled"
    assert statuses["junie"] == "disabled"
    assert statuses["opencode"] == "clean"
    assert junie_path.read_text(encoding="utf-8") == "{}"


def test_capture_of_an_off_target_is_refused(
    temp_home, monkeypatch_home, master_config, capsys
):
    """Capture writes an override that no sync would read for an off target."""
    master_path = _write_master(temp_home, master_config, {})
    assert run_sync(master_path=master_path, home=temp_home) == 0
    cursor_path = temp_home / ".cursor" / "mcp.json"
    config = json.loads(cursor_path.read_text(encoding="utf-8"))
    config["mcpServers"]["hand-added"] = {"command": "echo"}
    cursor_path.write_text(json.dumps(config), encoding="utf-8")
    _write_master(temp_home, master_config, {"cursor": False})
    capsys.readouterr()

    assert run_capture("cursor", master_path=master_path, home=temp_home) == 1

    assert "cursor is off in 'targets'" in capsys.readouterr().out
    assert not (temp_home / ".config" / "mcp" / "overrides" / "cursor.json").exists()


def test_target_enabled_defaults_to_on():
    """No entry, no object and a malformed object all leave a target on."""
    assert target_enabled("cursor", {})
    assert target_enabled("cursor", {"targets": {"junie": False}})
    assert target_enabled("cursor", {"targets": ["cursor"]})
    assert not target_enabled("cursor", {"targets": {"cursor": False}})


def test_repository_configs_name_only_known_targets(tmp_path):
    """The master config and each overlay in this repository pass validation."""
    master_path = REPO_MCP_DIR / "mcp-master.json"
    overlays = [None, *sorted((REPO_MCP_DIR / "machine").glob("*.json"))]

    for overlay in overlays:
        assert load_merged_master(master_path, tmp_path, overlay) is not None
