#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""接管豆包客户端 CDP，自动打开 GitHub 设备码授权页并填入验证码 + 点授权。"""
import os, sys, time, subprocess, json
from playwright.sync_api import sync_playwright

PORT = 9333
CODE = "59E1-0694"
HOME = os.path.expanduser("~")
CLIENT_CANDIDATES = [
    os.path.join(HOME, r"AppData\Local\Doubao\Application\Doubao.exe"),
    os.path.join(HOME, r"AppData\Local\DoubaoWork\Application\DoubaoWork.exe"),
    r"D:\SunApp\Program\Doubao\Doubao.exe",
    r"C:\Program Files\Doubao\Doubao.exe",
]
LAUNCH_FLAGS = [
    f"--remote-debugging-port={PORT}",
    "--remote-allow-origins=*",
    "--no-sandbox",
    "--disable-backgrounding-occluded-windows",
    "--disable-renderer-backgrounding",
    "--disable-background-timer-throttling",
]


def log(*a):
    print("[AUTH]", *a, flush=True)


def port_alive():
    import urllib.request
    try:
        with urllib.request.urlopen("http://127.0.0.1:%d/json/version" % PORT, timeout=2) as r:
            return r.status == 200
    except Exception:
        return False


def find_client():
    return next((p for p in CLIENT_CANDIDATES if os.path.isfile(p)), "")


def kill_clients():
    log("关闭豆包客户端（准备带调试端口重启）")
    for name in ("Doubao.exe", "DoubaoWork.exe"):
        try:
            subprocess.run(["taskkill", "/F", "/IM", name, "/T"], capture_output=True, timeout=30)
        except Exception:
            pass
    time.sleep(3)


def launch_client():
    exe = find_client()
    if not exe:
        log("找不到豆包客户端路径")
        return False
    log("启动豆包客户端：" + exe)
    subprocess.Popen([exe] + LAUNCH_FLAGS, cwd=os.path.dirname(exe))
    for _ in range(30):
        time.sleep(2)
        if port_alive():
            log("CDP 端口就绪")
            return True
    return False


def main():
    if not port_alive():
        kill_clients()
        if not launch_client():
            log("CDP 启动失败")
            sys.exit(1)

    with sync_playwright() as p:
        browser = p.chromium.connect_over_cdp("http://127.0.0.1:%d" % PORT)
        ctx = browser.contexts[0] if browser.contexts else browser.new_context()
        page = ctx.pages[0] if ctx.pages else ctx.new_page()
        log("导航到 GitHub 设备码授权页")
        try:
            page.goto("https://github.com/login/device", wait_until="domcontentloaded", timeout=60000)
        except Exception as e:
            log("导航异常（可能仍在加载）:", str(e)[:120])
        time.sleep(3)

        # 抓取页面文本判断是否已登录 GitHub
        txt = ""
        try:
            txt = page.locator("body").inner_text(timeout=10000)
        except Exception:
            pass
        log("页面文本片段:", txt[:200].replace("\n", " "))

        # 情况1：未登录 GitHub -> 报告需登录
        if any(k in txt for k in ["Sign in to GitHub", "登录", "Email", "Password", "客户"]):
            log("NEED_GITHUB_LOGIN")
            # 不强行登录，交给用户扫码
            sys.exit(2)

        # 情况2：设备码输入页 -> 填入验证码
        try:
            inp = page.locator("input").first
            inp.fill(CODE, timeout=8000)
            log("已填入验证码:", CODE)
        except Exception as e:
            log("填码失败:", str(e)[:120])
            sys.exit(3)

        # 点 Continue
        clicked = False
        for label in ["Continue", "继续", "Verify", "Submit"]:
            try:
                btn = page.get_by_role("button", name=label)
                if btn.count() > 0:
                    btn.first.click(timeout=8000)
                    log("已点击:", label)
                    clicked = True
                    break
            except Exception:
                pass
        if not clicked:
            try:
                page.locator("input[type=submit], button[type=submit]").first.click(timeout=8000)
                log("已点击提交按钮")
                clicked = True
            except Exception as e:
                log("点 Continue 失败:", str(e)[:120])
        time.sleep(3)

        # 情况3：授权确认页 -> 点 Authorize
        txt2 = ""
        try:
            txt2 = page.locator("body").inner_text(timeout=10000)
        except Exception:
            pass
        log("授权页文本片段:", txt2[:200].replace("\n", " "))
        for label in ["Authorize github", "Authorize", "授权", "Approve"]:
            try:
                btn = page.get_by_role("button", name=label)
                if btn.count() > 0:
                    btn.first.click(timeout=8000)
                    log("已点击授权:", label)
                    break
            except Exception:
                pass
        else:
            try:
                b = page.get_by_text("Authorize", exact=False)
                if b.count() > 0:
                    b.first.click(timeout=8000)
                    log("已点击授权（文本匹配）")
            except Exception as e:
                log("授权点击兜底失败:", str(e)[:120])

        time.sleep(3)
        final = ""
        try:
            final = page.locator("body").inner_text(timeout=10000)
        except Exception:
            pass
        log("最终页面文本:", final[:200].replace("\n", " "))
        if "device" in final.lower() or "code" in final.lower() or "authorized" in final.lower():
            log("AUTH_DONE")
        log("完成")


if __name__ == "__main__":
    main()
