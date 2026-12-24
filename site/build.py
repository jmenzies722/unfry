#!/usr/bin/env python3
"""Fill src/ with the values in config.json and write the site to dist/.

    python3 build.py          preview, with a "not released yet" note
    python3 build.py --live   the real site, with GitHub links

If the name changes, retake src/og.png: it is the picture shown when the link
is shared, and the name is drawn in it.
"""
import json, re, shutil, sys
from pathlib import Path

here = Path(__file__).resolve().parent
cfg = json.loads((here / "config.json").read_text())
dist = here / "dist"
shutil.rmtree(dist, ignore_errors=True)
shutil.copytree(here / "src", dist)
keep, drop = ("live", "soon") if "--live" in sys.argv else ("soon", "live")
for f in [*dist.glob("*.html"), *dist.glob("*.js")]:
    text = f.read_text(encoding="utf-8")
    text = re.sub(rf"\s*<!--{drop}-->.*?<!--/{drop}-->", "", text, flags=re.S)
    text = text.replace(f"<!--{keep}-->", "").replace(f"<!--/{keep}-->", "")
    text = re.sub(r"\{\{(\w+)\}\}", lambda m: str(cfg[m[1]]), text)
    f.write_text(text, encoding="utf-8")
print("built", dist)
