"""Build player/index.html from sounds/catalog.json.

Usage: python tools/build_player.py [--repo-url URL]

The page embeds the catalog, so it also works when opened straight from disk.
It loads clips from ../sounds/, which is how GitHub Pages serves this repo.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_REPO = "https://github.com/codehaks/agent-chatter"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--repo-url", default=DEFAULT_REPO)
    args = parser.parse_args()

    catalog = json.loads((ROOT / "sounds" / "catalog.json").read_text(encoding="utf-8"))
    for profile in catalog["profiles"].values():  # the page does not need the hashes
        for clip in profile["clips"]:
            clip.pop("hash", None)
    template = (Path(__file__).with_name("player_template.html")).read_text(encoding="utf-8")
    data = json.dumps(catalog, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    html = template.replace("__DATA__", data).replace("__REPO_URL__", args.repo_url)
    out = ROOT / "player" / "index.html"
    out.parent.mkdir(exist_ok=True)
    out.write_text(html, encoding="utf-8", newline="\n")
    clips = sum(len(p["clips"]) for p in catalog["profiles"].values())
    print(f"player/index.html: {len(catalog['profiles'])} profiles, {clips} clips")


if __name__ == "__main__":
    main()
