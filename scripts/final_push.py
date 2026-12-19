#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""轮询设备码授权 -> 拿到带 workflow 权限的 token -> 存缓存 -> git push 全部文件。"""
import os, sys, json, time, subprocess
import urllib.request, urllib.error, urllib.parse

DEVICE_CODE = "4b0a4c3f72bc301ddc0ea1de24cd3305ed917409"
CLIENT_ID = "178c6fc778ccc68e1d6a"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOKEN_FILE = os.path.join(ROOT, "Store", "private", "gh_token.txt")


def poll_token():
    deadline = time.time() + 880
    interval = 5
    while time.time() < deadline:
        data = urllib.parse.urlencode({
            "client_id": CLIENT_ID, "device_code": DEVICE_CODE,
            "grant_type": "urn:ietf:params:oauth:grant-type:device_code"}).encode()
        req = urllib.request.Request(
            "https://github.com/login/oauth/access_token", data=data, method="POST",
            headers={"Accept": "application/json", "User-Agent": "xd-push"})
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                resp = json.loads(r.read().decode())
        except Exception as e:
            print("poll net err:", e, flush=True)
            time.sleep(interval); continue
        if "access_token" in resp:
            return resp["access_token"]
        err = resp.get("error")
        if err == "authorization_pending":
            print("waiting auth...", flush=True); time.sleep(interval)
        elif err == "slow_down":
            interval += 5; time.sleep(interval)
        elif err in ("expired_token", "access_denied"):
            print("AUTH_FAILED:", err, flush=True); return None
        else:
            print("poll resp:", resp, flush=True); time.sleep(interval)
    return None


def main():
    token = poll_token()
    if not token:
        sys.exit(1)
    print("TOKEN_RECEIVED len=%d" % len(token), flush=True)
    os.makedirs(os.path.dirname(TOKEN_FILE), exist_ok=True)
    with open(TOKEN_FILE, "w", encoding="utf-8") as f:
        f.write(token)
    print("TOKEN_SAVED", flush=True)

    remote = "https://x-access-token:%s@github.com/11zpt12138/xingdongpai.git" % token
    subprocess.run(["git", "remote", "set-url", "origin", remote], cwd=ROOT)
    print("PUSHING...", flush=True)
    r = subprocess.run(
        ["git", "-c", "http.sslVerify=false", "push", "-u", "origin", "main", "--force"],
        cwd=ROOT, capture_output=True, text=True, timeout=180)
    if r.stdout.strip():
        print("STDOUT:", r.stdout[-1500:], flush=True)
    if r.stderr.strip():
        print("STDERR:", r.stderr[-1500:], flush=True)
    print("PUSH_EXIT:", r.returncode, flush=True)
    if r.returncode == 0:
        print("SUCCESS https://github.com/11zpt12138/xingdongpai", flush=True)


if __name__ == "__main__":
    main()
