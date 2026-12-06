#!/usr/bin/env python3
"""Create or update the workflow labels in .github/labels.yml with the gh CLI.

Dry run by default; pass --apply to write. Never deletes labels.
Needs an authenticated gh with issue write access (Issues: write).
"""
import json, re, subprocess, sys, urllib.parse
from pathlib import Path

REPO = "nezirether/Keepers-War-Command"
LINE = re.compile(r'^- \{name: "([^"]+)", color: "([0-9a-f]{6})", description: "([^"]*)"\}$')

def parse(text):
    out = []
    for line in text.splitlines():
        m = LINE.match(line)
        if m: out.append(m.groups())
        elif line.strip() and not line.startswith("#"):
            raise SystemExit("Unparseable label line: " + line)
    return out

def gh(*args):
    return subprocess.run(["gh", *args], check=True, capture_output=True, text=True).stdout

def main():
    apply = "--apply" in sys.argv
    wanted = parse((Path(__file__).resolve().parent.parent / ".github" / "labels.yml").read_text())
    have = {l["name"]: l for l in json.loads(gh("api", "--paginate", f"repos/{REPO}/labels?per_page=100"))}
    c = u = s = 0
    for name, color, desc in wanted:
        cur = have.get(name)
        if cur is None:
            c += 1; print(("create: " if apply else "would create: ") + name)
            if apply: gh("api", "-X", "POST", f"repos/{REPO}/labels", "-f", f"name={name}", "-f", f"color={color}", "-f", f"description={desc}")
        elif cur["color"] != color or (cur.get("description") or "") != desc:
            u += 1; print(("update: " if apply else "would update: ") + name)
            if apply: gh("api", "-X", "PATCH", f"repos/{REPO}/labels/{urllib.parse.quote(name, safe='')}", "-f", f"color={color}", "-f", f"description={desc}")
        else: s += 1
    print(f"{'Applied' if apply else 'Dry run'}: {c} to create, {u} to update, {s} unchanged. No labels deleted.")

if __name__ == "__main__":
    main()
