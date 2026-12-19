#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""设备码授权 + 自动推送：等待用户在浏览器授权后，用拿到的 token 通过 API 推送全部文件。"""
import os, sys, json, base64, subprocess, time
import urllib.request, urllib.error, urllib.parse

DEVICE_CODE = "1190ad6271d247143725af0c93e1ba85a411719d"
CLIENT_ID = "178c6fc778ccc68e1d6a"
API = "https://api.github.com"
REPO_NAME = "xingdongpai"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
token = None


def poll():
    global token
    interval = 5
    deadline = time.time() + 880
    while time.time() < deadline:
        data = urllib.parse.urlencode({
            "client_id": CLIENT_ID, "device_code": DEVICE_CODE,
            "grant_type": "urn:ietf:params:oauth:grant-type:device_code",
        }).encode()
        req = urllib.request.Request(
            "https://github.com/login/oauth/access_token", data=data, method="POST",
            headers={"Accept": "application/json", "User-Agent": "xd-push"})
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                resp = json.loads(r.read().decode())
        except Exception as e:
            print("poll net error:", e, flush=True)
            time.sleep(interval)
            continue
        if "access_token" in resp:
            token = resp["access_token"]
            print("TOKEN_RECEIVED", flush=True)
            return True
        err = resp.get("error")
        if err == "authorization_pending":
            print("waiting for authorization...", flush=True)
            time.sleep(interval)
        elif err == "slow_down":
            interval += 5
            time.sleep(interval)
        elif err in ("expired_token", "access_denied"):
            print("FAILED:", err, flush=True)
            return False
        else:
            print("poll resp:", resp, flush=True)
            time.sleep(interval)
    return False


def api(method, path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(API + path, data=data, method=method)
    req.add_header("Authorization", "Bearer " + token)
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
    if not poll():
        sys.exit(1)
    code, me = api("GET", "/user")
    if code != 200:
        print("USER_FETCH_FAILED", code, me, flush=True)
        sys.exit(1)
    owner = me["login"]
    print("LOGGED_IN_AS:", owner, flush=True)

    code, repo = api("GET", "/repos/%s/%s" % (owner, REPO_NAME))
    if code == 200:
        print("REPO_EXISTS, ensuring PRIVATE...", flush=True)
        if repo.get("private") is not True:
            pcode, pres = api("PATCH", "/repos/%s/%s" % (owner, REPO_NAME), {"private": True})
            if pcode == 200:
                print("REPO_SET_PRIVATE OK", flush=True)
            else:
                print("REPRIVATE_FAILED", pcode, pres, flush=True)
                sys.exit(1)
        else:
            print("ALREADY_PRIVATE", flush=True)
    elif code == 404:
        code, repo = api("POST", "/user/repos", {
            "name": REPO_NAME,
            "description": "型动派 - 手机手表双端训练记录（iOS + watchOS 原生工程）",
            "private": True, "auto_init": False})
        if code not in (200, 201):
            print("REPO_CREATE_FAILED", code, repo, flush=True)
            sys.exit(1)
        print("REPO_CREATED_PRIVATE:", repo.get("html_url"), flush=True)
    else:
        print("REPO_CHECK_FAILED", code, repo, flush=True)
        sys.exit(1)

    out = subprocess.check_output(["git", "ls-files"], cwd=ROOT).decode("utf-8")
    files = [f.strip() for f in out.splitlines() if f.strip()]
    print("UPLOADING %d files" % len(files), flush=True)
    ok = 0
    fail = []
    for i, rel in enumerate(files, 1):
        full = os.path.join(ROOT, rel.replace("/", os.sep))
        try:
            with open(full, "rb") as f:
                b64 = base64.b64encode(f.read()).decode("ascii")
        except Exception as e:
            fail.append((rel, str(e)))
            continue
        code, ex = api("GET", "/repos/%s/%s/contents/%s" % (owner, REPO_NAME, rel))
        sha = ex.get("sha") if code == 200 and isinstance(ex, dict) else None
        payload = {"message": "Add %s" % rel, "content": b64}
        if sha:
            payload["sha"] = sha
        code, res = api("PUT", "/repos/%s/%s/contents/%s" % (owner, REPO_NAME, rel), payload)
        if code in (200, 201):
            ok += 1
        else:
            fail.append((rel, "HTTP %s %s" % (code, res.get("message"))))
        print("  [%2d/%d] %s" % (i, len(files), "OK" if code in (200, 201) else "FAIL " + str(code)), flush=True)
    print("DONE_PUSHED %d/%d" % (ok, len(files)), flush=True)
    if fail:
        for rel, why in fail:
            print("  FAIL:", rel, why, flush=True)
    print("REPO_URL https://github.com/%s/%s" % (owner, REPO_NAME), flush=True)


if __name__ == "__main__":
    main()
