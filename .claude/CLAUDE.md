# sabotage.ai: rules for AI agents

A 2D side-scrolling anti-AI platformer in Godot 4.7 (GDScript), for Android, web and desktop. Read the rule files below before changing anything; they are short.

| File                                     | What it covers                                                            |
| ---------------------------------------- | ------------------------------------------------------------------------- |
| [rules/code.md](rules/code.md)           | how code is written: object-oriented, reusable, no magic values, comments |
| [rules/structure.md](rules/structure.md) | where files go: folders by type, what belongs in `common/`                |
| [rules/testing.md](rules/testing.md)     | tests, the `tmp/` scratch folder, flakiness, how to run everything        |
| [rules/assets.md](rules/assets.md)       | pictures and sounds: generators, no dead assets, effects                  |
| [rules/levels.md](rules/levels.md)       | levels, the level editor, keeping the editor up to date                   |

Work habits:

- Use `tmp/` (git-ignored) for every scratch script, screenshot and log. Never leave temporary files anywhere else.
- **Ask before creating a branch, and say when you switch.** Never create a new branch (or a worktree) on your own, not even for a "major feature": ask first, and until the answer is yes keep working on the branch that is checked out
  (follow-up work on an open pull request belongs on its branch). The checkout is the user's own folder: never `git switch` away from the branch they are on without telling them, and switch back afterwards.
- Do not commit or push unless asked. Never commit something nothing uses.
- Never add Claude (or any AI) as a co-author: no `Co-Authored-By` trailer and no "Generated with" line in commit messages or pull request descriptions.
- Run `tools/install_hooks.sh` once: the pre-commit hook runs lint, prettier and the web, desktop and phone builds, not the tests (see [docs/testing.md](../docs/testing.md)). Never skip it with `--no-verify`, and never commit build output.
- The level editor follows the game automatically (a hook runs after your edits and reports what the editor lacks: fix it at once); read [rules/levels.md](rules/levels.md) before touching the editor or anything it shows.
- Debug options exist only in debug builds (`DebugMode`); release workflows must stay production builds: never set `DEBUG_BUILD` in a workflow (see [docs/testing.md](../docs/testing.md)).
- Run `tools/run_tests.sh` before you say something is done; a change is done when every test passes, every time.
- Project docs live in [docs/](../docs/); keep them in step with the code you change.
