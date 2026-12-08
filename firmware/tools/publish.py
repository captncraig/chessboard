#!/usr/bin/env python3
"""Copy firmware/app into an output folder with a manifest.json for the update page.

    python3 firmware/tools/publish.py app/dist/firmware

manifest.json: {"version": "...", "commit": "...", "files": [{"path", "size", "sha256"}]}
"""
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
APP = os.path.join(HERE, "..", "app")


def main(out):
    files = []
    for root, dirs, names in os.walk(APP):
        dirs[:] = sorted(d for d in dirs if d != "__pycache__")
        for name in sorted(names):
            full = os.path.join(root, name)
            rel = os.path.relpath(full, APP).replace(os.sep, "/")
            data = open(full, "rb").read()
            files.append({"path": rel, "size": len(data), "sha256": hashlib.sha256(data).hexdigest()})
            dst = os.path.join(out, "app", rel)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copyfile(full, dst)

    m = re.search(r'^VERSION\s*=\s*"([^"]+)"', open(os.path.join(APP, "app.py")).read(), re.M)
    try:
        commit = subprocess.check_output(["git", "rev-parse", "--short", "HEAD"], cwd=HERE, text=True).strip()
    except Exception:
        commit = ""
    manifest = {"version": m.group(1) if m else "?", "commit": commit, "files": files}
    with open(os.path.join(out, "manifest.json"), "w") as f:
        json.dump(manifest, f, indent=1)
    print(json.dumps(manifest, indent=1))


if __name__ == "__main__":
    main(sys.argv[1])
