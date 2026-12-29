"""Trigger the App Store GitHub Actions workflow from Windows and inspect / download it.

Usage:
  python scripts/gh_dispatch.py screenshots --wait
  python scripts/gh_dispatch.py compile --wait
  python scripts/gh_dispatch.py dry_run --wait
  python scripts/gh_dispatch.py screenshots --wait --download screenshots_dl

Token is read from Store/private/gh_token.txt (classic PAT with repo + workflow scope).
"""

import argparse
import io
import os
import sys
import time
import zipfile
from pathlib import Path

import requests
import urllib3

urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)

ROOT = Path(__file__).resolve().parent.parent
TOKEN = (ROOT / "Store" / "private" / "gh_token.txt").read_text().strip()
REPO = os.environ.get("GH_REPO", "11zpt12138/xingdongpai")
API = "https://api.github.com"
HEADERS = {
    "Authorization": f"Bearer {TOKEN}",
    "Accept": "application/vnd.github+json",
    "X-GitHub-Api-Version": "2022-11-28",
}


def api(method, path, **kw):
    # Windows 下 schannel 吊销检查常失败，这里跳过证书校验（只访问 api.github.com）
    r = requests.request(method, API + path, headers=HEADERS, timeout=60, verify=False, **kw)
    if r.status_code >= 400:
        sys.exit(f"GitHub API {method} {path} -> {r.status_code}: {r.text[:400]}")
    return r


def runs():
    r = api("GET", f"/repos/{REPO}/actions/workflows/appstore.yml/runs", params={"per_page": 10})
    return r.json().get("workflow_runs", [])


def dispatch(action, ref="main"):
    before = max((r["id"] for r in runs()), default=0)
    api("POST", f"/repos/{REPO}/actions/workflows/appstore.yml/dispatches",
        json={"ref": ref, "inputs": {"action": action}})
    print(f"dispatched action={action} ref={ref}, waiting for run id > {before} ...")
    for _ in range(120):
        time.sleep(5)
        for r in runs():
            if r["id"] > before:
                return r
    sys.exit("no new workflow run appeared within 10 minutes")


def summary(run_id, show_steps=True):
    r = api("GET", f"/repos/{REPO}/actions/runs/{run_id}").json()
    print(f"run {run_id}: {r['display_title']} | status={r['status']} conclusion={r['conclusion']} head={r['head_sha'][:7]}")
    if show_steps:
        jobs = api("GET", f"/repos/{REPO}/actions/runs/{run_id}/jobs").json().get("jobs", [])
        for j in jobs:
            print(f" job {j['name']}: {j['status']} {j['conclusion']}")
            for s in j.get("steps", []):
                print(f"   - [{s['conclusion'] or s['status']}] {s['name']}")
    return r


def wait(run_id, timeout_min=75):
    deadline = time.time() + timeout_min * 60
    while time.time() < deadline:
        r = api("GET", f"/repos/{REPO}/actions/runs/{run_id}").json()
        print(f"  ... {r['status']} {r['conclusion'] or ''}")
        if r["status"] == "completed":
            return r
        time.sleep(20)
    sys.exit("timed out waiting for run")


def download(run_id, dest):
    arts = api("GET", f"/repos/{REPO}/actions/runs/{run_id}/artifacts").json().get("artifacts", [])
    if not arts:
        print("no artifacts")
        return
    dest = Path(dest)
    dest.mkdir(parents=True, exist_ok=True)
    for a in arts:
        r = api("GET", f"/repos/{REPO}/actions/artifacts/{a['id']}/zip")
        z = zipfile.ZipFile(io.BytesIO(r.content))
        z.extractall(dest)
        print(f"downloaded artifact {a['name']} ({a['size_in_bytes']} bytes) -> {dest}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("action", nargs="?", choices=["compile", "screenshots", "dry_run", "release"])
    ap.add_argument("--wait", action="store_true")
    ap.add_argument("--download", default="")
    ap.add_argument("--run", type=int, default=0, help="inspect an existing run id instead of dispatching")
    ap.add_argument("--ref", default="main", help="branch ref for workflow_dispatch")
    ap.add_argument("--log", default="", help="with --log, print the tail of the failed step log")
    args = ap.parse_args()

    if args.run:
        run_id = args.run
    else:
        run = dispatch(args.action, args.ref)
        run_id = run["id"]
        print(f"run id = {run_id}\n{run['html_url']}")
        if not args.wait and not args.download:
            return
    if args.wait or args.download:
        if not args.run:
            wait(run_id)
        summary(run_id)
    if args.log:
        jobs = api("GET", f"/repos/{REPO}/actions/runs/{run_id}/jobs").json().get("jobs", [])
        for j in jobs:
            for s in j.get("steps", []):
                if s["conclusion"] == "failure":
                    r = api("GET", f"/repos/{REPO}/actions/jobs/{j['id']}/logs")
                    lines = r.text.splitlines()
                    print(f"--- log tail of {s['name']} ---")
                    print("\n".join(lines[-120:]))
    if args.download:
        download(run_id, args.download)


if __name__ == "__main__":
    main()
