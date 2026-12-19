#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""状态机：在已接管的豆包 CDT 页面完成 GitHub 设备码授权。"""
import time
from playwright.sync_api import sync_playwright

CODE = "59E10694"  # 8 字符


def body_text(pg):
    try:
        return pg.locator("body").first.inner_text()
    except Exception:
        return ""


def js_click(pg, selector):
    try:
        pg.locator(selector).first.evaluate("(el)=>el.click()")
        return True
    except Exception:
        return False


def activate(ctx, pg):
    try:
        s = ctx.new_cdp_session(pg)
        s.send("Page.enable")
        s.send("Page.setWebLifecycleState", {"state": "active"})
        s.send("Emulation.setFocusEmulationEnabled", {"enabled": True})
    except Exception:
        pass


def main():
    with sync_playwright() as p:
        b = p.chromium.connect_over_cdp("http://127.0.0.1:9333")
        ctx = b.contexts[0]
        pg = [x for x in ctx.pages if "login/device" in x.url][0]
        activate(ctx, pg)

        # 阶段1：确保到达输入码页面
        for attempt in range(6):
            url = pg.url
            txt = body_text(pg)
            if "Enter the code" in txt or "user-code" in (pg.content() or ""):
                print("[1] 到达输入码页", flush=True)
                break
            if "select_account" in url:
                # 点 Continue as 账号
                js_click(pg, "input[type=submit]")
                print("[1] 点 Continue -> 输入页", flush=True)
                time.sleep(3)
            elif "failure" in url:
                print("[1] 之前码错误，重新导航", flush=True)
                pg.goto("https://github.com/login/device", wait_until="domcontentloaded")
                time.sleep(3)
            else:
                pg.goto("https://github.com/login/device", wait_until="domcontentloaded")
                time.sleep(3)
            activate(ctx, pg)

        # 阶段2：逐格填码
        try:
            pg.wait_for_selector("input[name^=user-code]", timeout=20000)
        except Exception:
            print("[2] 无码框, url=%s title=%s" % (pg.url, pg.title()), flush=True)
            print("[2] body:", body_text(pg)[:300], flush=True)
            raise SystemExit(1)
        boxes = pg.locator("input[name^=user-code]")
        n = boxes.count()
        print("[2] 码框数:", n, flush=True)
        # 只填可编辑的框（跳过 readonly 的横线占位框）
        editable = []
        for i in range(n):
            el = boxes.nth(i)
            try:
                if not el.get_attribute("readonly"):
                    editable.append(i)
            except Exception:
                editable.append(i)
        print("[2] 可编辑框索引:", editable, flush=True)
        for idx, ch in zip(editable, CODE):
            boxes.nth(idx).fill(ch)
        print("[2] 填入值:", [boxes.nth(i).input_value() for i in range(n)], flush=True)
        js_click(pg, "input[type=submit], button[type=submit]")
        print("[2] 已提交验证码", flush=True)
        time.sleep(5)
        print("[2] URL:", pg.url, flush=True)
        print("[2] body:", body_text(pg)[:400].replace("\n", " | "), flush=True)

        # 阶段3：授权确认页 -> 点 Authorize
        for attempt in range(5):
            url = pg.url
            txt = body_text(pg)
            if "Authorize" in txt or "authorize" in url.lower():
                print("[3] 到达授权页, url=%s" % url, flush=True)
                # 找授权按钮
                done = False
                for sel in ["button:has-text('Authorize')", "input[type=submit]",
                            "button[type=submit]"]:
                    if js_click(pg, sel):
                        print("[3] 点击授权:", sel, flush=True)
                        done = True
                        break
                time.sleep(5)
                break
            if "select_account" in url:
                js_click(pg, "input[type=submit]")
                print("[3] 点 Continue", flush=True)
                time.sleep(3)
            else:
                time.sleep(2)

        print("[END] URL:", pg.url, flush=True)
        print("[END] TITLE:", pg.title(), flush=True)
        print("[END] body:", body_text(pg)[:400].replace("\n", " | "), flush=True)


if __name__ == "__main__":
    main()
