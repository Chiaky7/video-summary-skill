#!/usr/bin/env python3
"""Install the video-summary skill into Claude Code's skills directory.

Copies SKILL.md, scripts/ and references/ into ~/.claude/skills/video-summary/
so Claude Code can invoke the skill in any session.

Usage:
    python install.py [--target DIR]
"""

import argparse
import os
import shutil
import sys

SKILL_DIR_NAME = "video-summary"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target", default="", help="destination skill directory")
    args = parser.parse_args()

    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    if not os.path.isfile(os.path.join(repo_root, "SKILL.md")):
        sys.exit("SKILL.md not found. Run this script from within the repository.")

    target = args.target or os.path.join(
        os.path.expanduser("~"), ".claude", "skills", SKILL_DIR_NAME)
    os.makedirs(target, exist_ok=True)

    shutil.copy2(os.path.join(repo_root, "SKILL.md"), target)
    for name in ("scripts", "references"):
        src = os.path.join(repo_root, name)
        if os.path.isdir(src):
            shutil.copytree(src, os.path.join(target, name), dirs_exist_ok=True)

    print(f"Installed video-summary skill to {target}")
    print("Make sure YTDLP / FFMPEG / WHISPER_CLI / WHISPER_MODEL are set "
          "(see references/setup.md).")


if __name__ == "__main__":
    main()
