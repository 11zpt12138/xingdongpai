#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
型动派 - 纯 GitHub API 推送脚本（绕开 git 协议和网页，只走 api.github.com）

用法（三选一，优先级从高到低）：
  1) 设置环境变量 GITHUB_TOKEN 后运行：  python scripts/push_via_api.py
  2) 命令行传 token：                    python scripts/push_via_api.py ghp_xxxx
  3) 直接运行，脚本会交互式提示输入 token

token 需要 repo 权限（Fine-grained token 勾 Contents=read/write + Metadata=read，
或 Classic token 勾 repo）。token 只在本机内存中使用，不会写入任何文件。
"""
import os
import sys
import json
import base64
import subprocess
import urllib.request
import urllib.error

API = "https://api.github.com"
REPO_NAME = "xingdongpai"
OWNER = None          # 运行时从 /user 获取
TOKEN = None

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def get_token():
    if len(sys.argv) > 1 and sys.argv[1].strip():
        return sys.argv[1].strip()
    if os.environ.get("GITHUB_TOKEN"):
        return os.environ["GITHUB_TOKEN"].strip()
    print("请粘贴 GitHub Personal Access Token（输入时不显示，直接粘贴回车）：")
    return sys.stdin.readline().strip()


def api(method, path, body=None):
    data = json.dumps(body).encode("utf-8") if body is not None else None
    req = urllib.request.Request(API + path, data=data, method=method)
    req.add_header("Authorization", "Bearer " + TOKEN)
    req.add_header("Accept", "application/vnd.github+json")
    req.add_header("X-GitHub-Api-Version", "2022-11-28")
    req.add_header("User-Agent", "xingdongpai-push")
    if data is not None:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            raw = r.read().decode("utf-8")
            return r.status, json.loads(raw) if raw else None
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", "ignore")
        try:
            parsed = json.loads(raw)
        except Exception:
            parsed = {"message": raw[:400]}
        return e.code, parsed


def tracked_files():
    out = subprocess.check_output(["git", "ls-files"], cwd=ROOT).decode("utf-8")
    return [line.strip() for line in out.splitlines() if line.strip()]


def main():
    global TOKEN, OWNER
    TOKEN = get_token()
    if not TOKEN:
        print("[错误] 没有 token，退出。")
        sys.exit(1)

    print("== 验证 token ==")
    code, me = api("GET", "/user")
    if code != 200:
        print("[错误] token 无效或过期：HTTP %s - %s" % (code, me.get("message")))
        sys.exit(1)
    OWNER = me["login"]
    print("已登录：%s" % OWNER)

    print("\n== 确保仓库存在：%s/%s ==" % (OWNER, REPO_NAME))
    code, repo = api("GET", "/repos/%s/%s" % (OWNER, REPO_NAME))
    if code == 200:
        print("仓库已存在，直接上传文件。")
    elif code == 404:
        payload = {
            "name": REPO_NAME,
            "description": "型动派 - 手机手表双端训练记录（iOS + watchOS 原生工程）",
            "private": False,
            "auto_init": False,
        }
        code, repo = api("POST", "/user/repos", payload)
        if code not in (200, 201):
            print("[错误] 创建仓库失败：HTTP %s - %s" % (code, repo.get("message")))
            sys.exit(1)
        print("仓库已创建：%s" % repo.get("html_url"))
    else:
        print("[错误] 检查仓库时出错：HTTP %s - %s" % (code, repo.get("message")))
        sys.exit(1)

    files = tracked_files()
    print("\n== 上传 %d 个文件 ==" % len(files))
    ok = 0
    fail = []
    for i, rel in enumerate(files, 1):
        full = os.path.join(ROOT, rel.replace("/", os.sep))
        try:
            with open(full, "rb") as f:
                content_b64 = base64.b64encode(f.read()).decode("ascii")
        except Exception as e:
            fail.append((rel, "读文件失败 %s" % e))
            continue
        # 先查是否已存在（拿到 sha 以便更新），不存在则创建
        code, existing = api("GET", "/repos/%s/%s/contents/%s" % (OWNER, REPO_NAME, rel))
        sha = existing.get("sha") if code == 200 and isinstance(existing, dict) else None
        payload = {
            "message": "Add %s" % rel,
            "content": content_b64,
            "branch": "main",
        }
        if sha:
            payload["sha"] = sha
        code, result = api("PUT", "/repos/%s/%s/contents/%s" % (OWNER, REPO_NAME, rel), payload)
        if code in (200, 201):
            ok += 1
            print("  [%2d/%d] OK  %s" % (i, len(files), rel))
        else:
            fail.append((rel, "HTTP %s %s" % (code, result.get("message"))))
            print("  [%2d/%d] FAIL %s  %s" % (i, len(files), rel, result.get("message")))

    print("\n== 完成：成功 %d，失败 %d ==" % (ok, len(fail)))
    if fail:
        print("失败明细：")
        for rel, why in fail:
            print("  - %s : %s" % (rel, why))
    print("\n仓库地址：https://github.com/%s/%s" % (OWNER, REPO_NAME))
    print("下一步：在此仓库 Settings → Secrets and variables → Actions 添加所需 Secret，")
    print("        然后运行 scripts\\setup_signing.bat 并推送代码。")


if __name__ == "__main__":
    main()
