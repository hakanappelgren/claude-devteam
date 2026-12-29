#!/usr/bin/env python3
"""Build the software board's data from GitHub: one project per repo, read-only.

Usage: board.py --owner OWNER --out board.json "repo-name=Display name" ...

Reads docs/ROADMAP.md, pull requests and branches through `gh api`, and writes
one JSON object. Dates are stored, never ages, so the page stays right when a
refresh is late. A repo that cannot be read is written with "error" and makes
the exit code 2; the rest of the board is still usable. No dependencies.
"""
import argparse
import base64
import json
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone

DONE_DAYS = 30
YOUR_TEST = re.compile(r"manual test|waiting for Håkan|väntar på Håkan|Håkan testar", re.I)
COMMIT = re.compile(r"^(\w+)(?:\(([^)]*)\))?!?:\s*(.+)")


class ApiError(Exception):
    pass


def api(path, missing_ok=False):
    r = subprocess.run(["gh", "api", path], capture_output=True, text=True, timeout=60)
    if r.returncode == 0:
        return json.loads(r.stdout)
    if missing_ok and "HTTP 404" in r.stderr:
        return None
    raise ApiError(f"{path}: {(r.stderr.strip().splitlines() or ['failed'])[-1][:200]}")


def pages(path):
    out, n = [], 1
    while True:
        batch = api(f"{path}{'&' if '?' in path else '?'}per_page=100&page={n}")
        out += batch
        if len(batch) < 100 or n == 10:
            return out
        n += 1


# ---------------------------------------------------------------- roadmap

def clean(s):
    s = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", s)
    s = re.sub(r"(?<!\w)_|_(?!\w)", "", s)
    return re.sub(r"\s+", " ", re.sub(r"\*\*|`|~~", "", s)).strip()


def title(raw):
    """A short card title: the bold lead, or the text up to its first break."""
    bold = re.match(r"\*\*(.+?)\*\*", raw)
    t = clean(bold.group(1) if bold else raw).rstrip(":")
    if bold:
        rest = clean(raw[bold.end():]).lstrip(":—– ")
        if len(t) < 24 and rest:
            t = t.rstrip(".") + ": " + re.split(r"\. |; | \(", rest)[0]
    else:
        head = re.split(r" — |: | – | \(|; |\. ", t)[0]
        if len(head) >= 24:
            t = head
    return t if len(t) <= 88 else t[:86].rsplit(" ", 1)[0] + "…"


def parse_roadmap(md):
    """NOW / NEXT / LATER items, from bullets or `| Item | Status | Notes |` tables."""
    out = {"now": [], "next": [], "later": []}
    section = last = None
    for line in md.split("\n"):
        h = re.match(r"^##\s+(\w+)", line)
        if h:
            key = h.group(1).lower()
            section, last = (key if key in out else None), None
            continue
        if not section:
            continue
        b = re.match(r"^[-*]\s+(\[[ xX]\]\s*)?(.+)", line)
        if b:
            done = bool(b.group(1)) and "x" in b.group(1).lower()
            last = {"raw": b.group(2), "status": "done" if done else ""}
            out[section].append(last)
        elif re.match(r"^\|\s*(:?-+|Item\b)", line):
            last = None
        elif line.startswith("|"):
            c = [x.strip() for x in line.strip().strip("|").split("|")]
            last = None
            out[section].append({"raw": f"**{c[0]}** {c[2] if len(c) > 2 else ''}",
                                 "status": c[1] if len(c) > 1 else ""})
        elif last and re.match(r"^\s+\S", line):
            last["raw"] += " " + line.strip()
    return out


def item_card(item, chip=""):
    t = title(item["raw"])
    full = clean(re.sub(r"^\*\*(.+?)\*\*:?", r"\1.", item["raw"]))
    card = {"title": t}
    if len(full) > len(t) + 2:
        card["full"] = full
    if chip:
        card["chip"] = chip
    return card


def now_lane(item):
    """Which lane a NOW item belongs in, and its card."""
    status = item["status"]
    if status == "done" or re.search(r"\blive\b", status, re.I):
        return "done", item_card(item, "live" if status != "done" else "")
    if YOUR_TEST.search(item["raw"] + " " + status):
        raw = re.sub(r"^Håkan's manual test:\s*", "", item["raw"])
        return "test", item_card({"raw": raw[:1].upper() + raw[1:]})
    return "now", item_card(item, "not started" if "not started" in status.lower() else "")


# ----------------------------------------------------------- pull requests

def is_dependency(pr):
    m = COMMIT.match(pr["title"])
    return (pr["user"]["login"].startswith("dependabot")
            or "npm audit" in pr["title"].lower()
            or bool(m and (m.group(2) or "").startswith("deps")))


def pr_title(pr):
    m = COMMIT.match(pr["title"])
    t = m.group(3) if m else pr["title"]
    return t[:1].upper() + t[1:]


def build(roadmap, open_prs, merged_prs, loose_branches, now):
    lanes = {k: [] for k in ("idea", "next", "now", "pr", "test", "done")}
    road = parse_roadmap(roadmap or "")
    lanes["idea"] = [item_card(i) for i in road["later"] if i["status"] != "done"]
    lanes["next"] = [item_card(i) for i in road["next"] if i["status"] != "done"]
    for item in road["now"]:
        lane, card = now_lane(item)
        lanes[lane].append(card)
    for b in loose_branches:
        lanes["now"].append({"title": b["name"], "full": "Last commit: " + b["message"],
                             "chip": "branch, no PR", "since": b["date"]})
    deps = []
    for p in sorted(open_prs, key=lambda p: p["created_at"]):
        if is_dependency(p):
            deps.append(p["created_at"])
        else:
            lanes["pr"].append({"title": pr_title(p), "chip": "draft" if p["draft"] else "ready",
                                "since": p["created_at"], "number": p["number"], "url": p["html_url"]})
    cutoff = (now - timedelta(days=DONE_DAYS)).strftime("%Y-%m-%dT%H:%M:%SZ")
    merged = sorted((p for p in merged_prs if p["merged_at"]), key=lambda p: p["merged_at"], reverse=True)
    for p in merged:
        m = COMMIT.match(p["title"])
        if p["merged_at"] >= cutoff and m and m.group(1) in ("feat", "fix") and not is_dependency(p):
            lanes["done"].append({"title": pr_title(p), "chip": m.group(1), "merged": p["merged_at"],
                                  "number": p["number"], "url": p["html_url"]})
    return {"lanes": lanes, "roadmap": roadmap is not None,
            "deps": {"count": len(deps), "oldest": deps[0] if deps else None},
            "lastMerge": merged[0]["merged_at"] if merged else None}


# ------------------------------------------------------------------ GitHub

def loose_branches(base, default, open_prs):
    """Branches with commits of their own that never had a pull request."""
    open_heads = {p["head"]["ref"] for p in open_prs}
    owner, out = base.split("/")[1], []
    for b in pages(f"{base}/branches"):
        name = b["name"]
        if name == default or name in open_heads or name.startswith("dependabot/"):
            continue
        if api(f"{base}/pulls?state=all&head={owner}:{name}&per_page=1"):
            continue
        diff = api(f"{base}/compare/{default}...{name}")
        if diff["ahead_by"]:
            commit = diff["commits"][-1]["commit"]
            out.append({"name": name, "message": commit["message"].split("\n")[0],
                        "date": commit["committer"]["date"]})
    return out


def project(owner, repo, name, now):
    base = f"repos/{owner}/{repo}"
    try:
        default = api(base)["default_branch"]
        f = api(f"{base}/contents/docs/ROADMAP.md", missing_ok=True)
        roadmap = base64.b64decode(f["content"]).decode("utf-8") if f else None
        open_prs = pages(f"{base}/pulls?state=open")
        closed = api(f"{base}/pulls?state=closed&sort=updated&direction=desc&per_page=100")
        data = build(roadmap, open_prs, closed, loose_branches(base, default, open_prs), now)
    except (ApiError, KeyError, ValueError, subprocess.SubprocessError) as e:
        print(f"{repo}: {e}", file=sys.stderr)
        data = {"error": True}
    return {"id": repo, "name": name, **data}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--owner", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("projects", nargs="+", metavar="repo=Name")
    a = ap.parse_args()
    now = datetime.now(timezone.utc)
    pairs = [p.partition("=")[::2] for p in a.projects]
    with ThreadPoolExecutor(4) as ex:
        projects = list(ex.map(lambda p: project(a.owner, p[0], p[1] or p[0], now), pairs))
    failed = [p["id"] for p in projects if p.get("error")]
    if len(failed) == len(projects):
        sys.exit("no repo could be read; nothing written")
    with open(a.out, "w", encoding="utf-8") as f:
        json.dump({"generatedAt": now.strftime("%Y-%m-%dT%H:%M:%SZ"), "projects": projects}, f, ensure_ascii=False)
    print(f"{len(projects) - len(failed)} of {len(projects)} projects read -> {a.out}"
          + (f"; failed: {', '.join(failed)}" if failed else ""))
    sys.exit(2 if failed else 0)


if __name__ == "__main__":
    main()
