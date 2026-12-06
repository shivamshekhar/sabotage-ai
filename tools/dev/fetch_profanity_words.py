"""Fetches the word lists the name filter (scripts/core/profanity_filter.gd) uses from open-source projects, so they are not our own:
  - the `better_profanity` package (MIT licence): English words;
  - the LDNOOBW "List of Dirty, Naughty, Obscene, and Otherwise Bad Words" (CC BY 4.0): its Hindi list `hi`, in the Latin letters Hindi is typed in (Hinglish), which is what a name can contain.

Usage (needs pip and network; from the repo root):  python tools/dev/fetch_profanity_words.py

Downloads them into tmp/ (git-ignored) and writes the words (merged, as wordlist.json: a .json file goes into every export, a .txt would not) and the licences into assets/data/profanity/.
Nothing is called when the game runs: the lists are files in the game, read from the disk. The lists are pinned (a package version, a commit), so what the game ships does not change by itself.
"""
import glob
import json
import os
import shutil
import subprocess
import sys
import urllib.request
import zipfile

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SCRATCH = os.path.join(ROOT, "tmp", "profanity_download")
OUT = os.path.join(ROOT, "assets", "data", "profanity")

# PACKAGE: the English list's library and the version it is taken from (change the pin to update the list).
PACKAGE = "better-profanity==0.7.0"
WORDLIST_IN_WHEEL = "better_profanity/profanity_wordlist.txt"
LICENSE_SUFFIX = ".dist-info/LICENSE"

# LDNOOBW_COMMIT: the commit of the LDNOOBW repository the Hindi list is taken from. LDNOOBW_LISTS: the lists used: file name (a language code) -> what it is.
LDNOOBW_COMMIT = "5faf2ba42d7b1c0977169ec3611df25a3c08eb13"
LDNOOBW_RAW = "https://raw.githubusercontent.com/LDNOOBW/List-of-Dirty-Naughty-Obscene-and-Otherwise-Bad-Words/%s/%s"
LDNOOBW_LISTS = {"hi": "Hindi (Hinglish)"}

NOTICE = """The word lists in this folder (wordlist.json) come from two open-source projects.

1. better_profanity (https://github.com/snguyenthanh/better_profanity), version 0.7.0: English words. MIT licence, text below.

2. List of Dirty, Naughty, Obscene, and Otherwise Bad Words (https://github.com/LDNOOBW/List-of-Dirty-Naughty-Obscene-and-Otherwise-Bad-Words), commit %s:
   the Hindi list `hi` (Hinglish). Licensed under the Creative Commons Attribution 4.0 International License (https://creativecommons.org/licenses/by/4.0/).
   The words are used unchanged, merged with the English ones. Their licence text is in LICENSE-CC-BY-4.0.txt.

The MIT licence of better_profanity follows.

"""


def main():
    shutil.rmtree(SCRATCH, ignore_errors=True)
    os.makedirs(SCRATCH)
    os.makedirs(OUT, exist_ok=True)
    subprocess.run([sys.executable, "-m", "pip", "download", PACKAGE, "--no-deps", "-d", SCRATCH], check=True)
    wheel = zipfile.ZipFile(glob.glob(os.path.join(SCRATCH, "*.whl"))[0])
    words = [w.strip() for w in wheel.read(WORDLIST_IN_WHEEL).decode("utf8").splitlines() if w.strip()]
    sources = ["better_profanity 0.7.0 (MIT): English"]
    for code, what in LDNOOBW_LISTS.items():
        text = urllib.request.urlopen(LDNOOBW_RAW % (LDNOOBW_COMMIT, code)).read().decode("utf8")
        added = [w.strip() for w in text.splitlines() if w.strip() and w.strip() not in words]
        words += added
        sources.append("LDNOOBW %s (CC BY 4.0): %s, %d words" % (LDNOOBW_COMMIT[:7], what, len(added)))
    licence_text = urllib.request.urlopen(LDNOOBW_RAW % (LDNOOBW_COMMIT, "LICENSE")).read()
    with open(os.path.join(OUT, "wordlist.json"), "w", encoding="utf8", newline="\n") as f:
        json.dump({"sources": sources, "words": words}, f, indent=1, ensure_ascii=False)
        f.write("\n")
    with open(os.path.join(OUT, "LICENSE-CC-BY-4.0.txt"), "wb") as f:
        f.write(licence_text.replace(b"\r\n", b"\n"))
    mit = [n for n in wheel.namelist() if n.endswith(LICENSE_SUFFIX)][0]
    with open(os.path.join(OUT, "LICENSE.txt"), "wb") as f:
        f.write((NOTICE % LDNOOBW_COMMIT).encode("utf8") + wheel.read(mit).replace(b"\r\n", b"\n"))
    print("wrote", os.path.relpath(OUT, ROOT), "-", len(words), "words from", "; ".join(sources))


if __name__ == "__main__":
    main()
