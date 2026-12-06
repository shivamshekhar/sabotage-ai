"""Claude Code hook (see .claude/settings.json): after an AI agent edits a file that the level editor depends on, bring the editor up to date at once and say what is still missing.

What happens, for a file that matters to the editor (see WATCHED):
  1. `python tools/checks/sync_editor.py` adds a registry entry for every tile picture the editor does not offer yet.
  2. the editor's parity tests (EDITOR_TESTS in tools/tests/) run headless: they fail when the game knows something the editor cannot show or edit (a tile kind without a picture, a minigame
     or level key missing from the catalog, ...).
  3. what was added, and what still fails, goes back to the agent as the hook's feedback, so it fixes the editor in the same turn instead of leaving it behind.

A file that does not matter to the editor costs nothing (the hook returns at once). Exit code 2 = something failed and the agent must act; 0 = fine (any extra note goes in "additionalContext").
"""
import json
import os
import re
import subprocess
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))

# WATCHED: the paths (regular expressions on the path from the project root, with "/") whose change can make the editor fall behind the game: tile pictures, the tile registry, the
# constants, the level file format, the minigames, the sprite library, the level code, and the editor itself.
WATCHED = [
    r"^assets/(tiles|machines|hazards|enemies|powerups|doors|levels)/",
    r"^assets/data/tile_registry\.json$",
    r"^scripts/(level|hazards|enemies|powerups|pickups)/",
    r"^scripts/common/constants/",
    r"^scripts/ui/minigames/",
    r"^tools/level_editor/",
]

# EDITOR_TESTS: the headless tests that check the editor against the game. TEST_SECONDS: how long one may take before it counts as failed.
EDITOR_TESTS = ["editor_sync_test", "editor_test", "tile_registry_test"]
TEST_SECONDS = 120


def godot_path():
    """The Godot console program: GODOT in the environment, the winget install on Windows, or `godot` on the PATH."""
    if os.environ.get("GODOT"):
        return os.environ["GODOT"]
    winget = os.path.join(os.environ.get("LOCALAPPDATA", ""), "Microsoft", "WinGet", "Packages", "GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe",
                          "Godot_v4.7.2-stable_win64_console.exe")
    return winget if os.path.exists(winget) else "godot"


def changed_path():
    """The path of the file the agent just edited, from the project root with "/", or "" if it is not known or is outside the project."""
    try:
        data = json.load(sys.stdin)
    except ValueError:
        return ""
    path = (data.get("tool_input") or {}).get("file_path", "")
    if not path:
        return ""
    relative = os.path.relpath(os.path.abspath(path), ROOT).replace(os.sep, "/")
    return "" if relative.startswith("..") else relative


def test_path(name):
    """The path (from the project root, with "/") of the test called `name`: tests are grouped in folders by area (tools/tests/<area>/<name>.gd)."""
    for dirpath, _, files in os.walk(os.path.join(ROOT, "tools", "tests")):
        if name + ".gd" in files:
            return os.path.relpath(os.path.join(dirpath, name + ".gd"), ROOT).replace(os.sep, "/")
    return "tools/tests/%s.gd" % name


def run_test(name):
    """Run one test headless. Returns (passed, the lines that say what failed)."""
    command = [godot_path(), "--headless", "--fixed-fps", "60", "--path", ROOT, "--script", "res://" + test_path(name)]
    try:
        out = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, timeout=TEST_SECONDS).stdout
    except (OSError, subprocess.TimeoutExpired) as problem:
        return False, ["%s could not run: %s" % (name, problem)]
    failed = [line for line in out.splitlines() if line.startswith("FAIL") or "SCRIPT ERROR" in line]
    return ("ALL PASS" in out and not failed), failed


def main():
    path = changed_path()
    if not path or not any(re.search(pattern, path) for pattern in WATCHED):
        return 0
    notes = []
    sync = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "checks", "sync_editor.py")], cwd=ROOT, capture_output=True, text=True)
    if "Added" in sync.stdout:                   # (not the usual "the editor offers every tile picture")
        notes.append("tools/checks/sync_editor.py (run after editing %s):\n%s" % (path, sync.stdout.strip()))
    problems = []
    for name in EDITOR_TESTS:
        passed, lines = run_test(name)
        if not passed:
            problems.append("%s fails:\n  %s" % (name, "\n  ".join(lines) if lines else "(see tmp/test_logs, or run it by hand)"))
    if problems:
        sys.stderr.write("The level editor is out of step with the game after editing %s. Fix the editor (catalog.json, the registry, or tools/level_editor/) so it shows and edits what the game now has:\n%s\n"
                         % (path, "\n".join(notes + problems)))
        return 2
    if notes:
        print(json.dumps({"hookSpecificOutput": {"hookEventName": "PostToolUse", "additionalContext": "\n".join(notes)}}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
