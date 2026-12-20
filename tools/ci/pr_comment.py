"""Writes (or updates) the one comment on a pull request that says what the label-triggered builds made: the web preview's address, the downloads of the other builds, and what failed.

Run by .github/workflows/pr-builds.yml (needs the `gh` command and GH_TOKEN). It reads the results from the environment, so it can also be tried by hand with DRY_RUN=1, which prints the comment
instead of posting it:
    PR_NUMBER=2 REPO=owner/repo RUN_URL=https://example SHA=0123456789 RESULT_WEB=success RESULT_APK=failure WEB_URL=https://pr-2--x.netlify.app DRY_RUN=1 python tools/ci/pr_comment.py
    RESULT_WEB, RESULT_APK, RESULT_WINDOWS, RESULT_LINUX: the result of each build job (success, failure, cancelled, skipped); one that is missing counts as skipped (not asked for).
With CLOSED=1 the comment says the preview has ended.
"""
import json
import os
import subprocess
import sys

# MARKER: hidden in the comment, so that the next run finds it and edits it instead of adding another.
MARKER = "<!-- pr-builds -->"

# BUILDS: the builds a label can ask for: (result key, label, what it makes). Keep in step with the plan job of pr-builds.yml and docs/ci.md.
BUILDS = [
    ("web", "preview-web", "Web preview"),
    ("apk", "build-apk", "Android APK"),
    ("windows", "build-windows", "Windows build"),
    ("linux", "build-linux", "Linux build"),
]
ARTIFACT_DAYS = 7           # how long the downloads stay (retention-days in pr-builds.yml)
ICONS = {"success": "✅", "failure": "❌", "cancelled": "⚪"}


def body(env):
    sha = env["SHA"][:7]
    results = {key: env.get("RESULT_" + key.upper(), "skipped") for key, _, _ in BUILDS}
    run_url = env["RUN_URL"]
    if env.get("CLOSED") == "1":
        return "%s\n### Builds of this pull request\nThe pull request is closed: its web preview is taken down and no more builds are made.\n" % MARKER
    lines = [MARKER, "### Builds of this pull request, at `%s`" % sha, "", "They are made again on every push while the label stays on the pull request.", "",
             "| Label | Build | Result |", "| --- | --- | --- |"]
    asked = 0
    for key, label, title in BUILDS:
        result = results.get(key, "skipped")
        if result == "skipped":
            continue
        asked += 1
        icon = ICONS.get(result, "❔")
        if key == "web":
            where = env.get("WEB_URL", "")
            detail = "[%s](%s)" % (where, where) if where else "built (no Netlify address: the secrets are not set, see docs/ci.md) - download it from the [run](%s)" % run_url
        else:
            detail = "[download](%s) (for %d days, under *Artifacts*)" % (run_url, ARTIFACT_DAYS)
        lines.append("| `%s` | %s | %s %s |" % (label, title, icon, detail if result == "success" else result))
    if not asked:
        lines.append("| | nothing asked for | |")
    lines += ["", "Labels: `preview-web` (a web address for this pull request), `build-apk`, `build-windows`, `build-linux`, `build-all`. Details: docs/ci.md."]
    return "\n".join(lines) + "\n"


def gh(*args, input_text=None):
    return subprocess.run(["gh", *args], capture_output=True, text=True, input=input_text, check=True).stdout


def main():
    env = os.environ
    text = body(env)
    if env.get("DRY_RUN") == "1":
        sys.stdout.reconfigure(encoding="utf-8")
        print(text)
        return 0
    repo, number = env["REPO"], env["PR_NUMBER"]
    comments = json.loads(gh("api", "--paginate", "repos/%s/issues/%s/comments" % (repo, number)) or "[]")
    mine = [c for c in comments if MARKER in c["body"]]
    if mine:
        gh("api", "--method", "PATCH", "repos/%s/issues/comments/%s" % (repo, mine[0]["id"]), "-f", "body=" + text)
    else:
        gh("api", "--method", "POST", "repos/%s/issues/%s/comments" % (repo, number), "-f", "body=" + text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
