#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""续传：读取本地缓存 token，补齐/更新全部文件，确保仓库为私有。"""
import os, json, base64, subprocess
import urllib.request, urllib.error

API = "https://api.github.com"
REPO_NAME = "xingdongpai"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOKEN = open(os.path.join(ROOT, "Store", "private", "gh_token.txt"), encoding="utf-8").read().strip()


def api(method, path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(API + path, data=data, method=method)
    req.add_header("Authorization", "Bearer " + TOKEN)
    req.add_header("Accept", "application/vnd.github+json")
    req.add_header("X-GitHub-Api-Version", "2022-11-28")
    req.add_header("User-Agent", "xd-push")
    if data is not None:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            raw = r.read().decode()
            return r.status, json.loads(raw) if raw else None
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", "ignore")
        try:
            p = json.loads(raw)
        except Exception:
            p = {"message": raw[:300]}
        return e.code, p


def main():
    code, me = api("GET", "/user")
    owner = me["login"]
    print("USER:", owner, flush=True)

    code, repo = api("GET", "/repos/%s/%s" % (owner, REPO_NAME))
    if code == 200 and repo.get("private") is not True:
        _, r = api("PATCH", "/repos/%s/%s" % (owner, REPO_NAME), {"private": True})
        print("SET_PRIVATE:", r.get("private"), flush=True)
    else:
        print("PRIVATE_OK:", repo.get("private"), flush=True)

    out = subprocess.check_output(
        ["git", "-c", "core.quotepath=false", "ls-files"], cwd=ROOT).decode("utf-8")
    files = [f.strip() for f in out.splitlines()
             if f.strip() and "__pycache__" not in f and not f.endswith(".pyc")]
    print("FILES:", len(files), flush=True)

    ok = 0
    fail = []
    for i, rel in enumerate(files, 1):
        full = os.path.join(ROOT, rel.replace("/", os.sep))
        with open(full, "rb") as f:
            b64 = base64.b64encode(f.read()).decode("ascii")
        c, ex = api("GET", "/repos/%s/%s/contents/%s" % (owner, REPO_NAME, rel))
        sha = ex.get("sha") if c == 200 and isinstance(ex, dict) else None
        payload = {"message": "Add %s" % rel, "content": b64}
        if sha:
            payload["sha"] = sha
        c, res = api("PUT", "/repos/%s/%s/contents/%s" % (owner, REPO_NAME, rel), payload)
        if c in (200, 201):
            ok += 1
        else:
            fail.append((rel, c, res.get("message")))
        print("  [%2d/%d] %s %s" % (i, len(files), "OK" if c in (200, 201) else "FAIL " + str(c), rel), flush=True)

    print("RESULT ok=%d fail=%d" % (ok, len(fail)), flush=True)
    for rel, c, m in fail:
        print("  FAIL:", rel, c, m, flush=True)
    print("REPO_URL https://github.com/%s/%s" % (owner, REPO_NAME), flush=True)


if __name__ == "__main__":
    main()
