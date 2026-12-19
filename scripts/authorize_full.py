#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""完整授权流程：导航 -> 选账号 -> 逐格填码(跳过只读横线框) -> 真实鼠标点击 Authorize。"""
import time
from playwright.sync_api import sync_playwright

CODE = "488B6D6C"


def txt(pg):
    try:
        return pg.locator("body").first.inner_text()
    except Exception:
        return ""


def activate(ctx, pg):
    try:
        s = ctx.new_cdp_session(pg)
        s.send("Page.enable")
        s.send("Page.setWebLifecycleState", {"state": "active"})
        s.send("Emulation.setFocusEmulationEnabled", {"enabled": True})
    except Exception:
        pass


def js_click_first_submit(pg):
    return pg.locator("input[type=submit]").first.evaluate("(el)=>el.click()")


def real_click(pg, locator):
    """滚动到视口 + 真实鼠标坐标点击（可信点击）。"""
    locator.scroll_into_view_if_needed(timeout=8000)
    time.sleep(0.5)
    box = locator.bounding_box(timeout=8000)
    if not box:
        raise RuntimeError("no bounding box")
    x = box["x"] + box["width"] / 2
    y = box["y"] + box["height"] / 2
    print("  真实点击坐标: (%.0f, %.0f)" % (x, y), flush=True)
    pg.mouse.click(x, y)


def main():
    with sync_playwright() as p:
        b = p.chromium.connect_over_cdp("http://127.0.0.1:9333")
        ctx = b.contexts[0]
        # 找一个可操作的 GitHub 设备码页
        pg = [x for x in ctx.pages if "github.com" in x.url][0]
        activate(ctx, pg)

        # 1) 导航到设备码页（清掉之前的 deny/confirmation 状态）
        pg.goto("https://github.com/login/device", wait_until="domcontentloaded")
        time.sleep(3)
        activate(ctx, pg)
        print("[1] url=", pg.url, flush=True)

        # 2) 若出现"选择账号"页，点 Continue
        for _ in range(3):
            if "select_account" in pg.url:
                js_click_first_submit(pg)
                print("[2] 点了 Continue(账号)", flush=True)
                time.sleep(3)
                activate(ctx, pg)
            else:
                break

        # 3) 填码（JS 跳过只读框）
        pg.wait_for_selector("input[name^=user-code]", timeout=20000)
        res = pg.evaluate("""(code) => {
            const boxes=[...document.querySelectorAll('input[name^=user-code]')];
            let ci=0;
            for(const b of boxes){ if(b.readOnly) continue; if(ci<code.length){b.value=code[ci];b.dispatchEvent(new Event('input',{bubbles:true}));ci++;} }
            return boxes.map(b=>({id:b.id,ro:b.readOnly,v:b.value}));
        }""", CODE)
        print("[3] 填码结果:", res, flush=True)
        js_click_first_submit(pg)
        print("[3] 已提交验证码", flush=True)
        time.sleep(5)
        activate(ctx, pg)
        print("[3] url=", pg.url, "title=", pg.title(), flush=True)
        print("[3] body:", txt(pg)[:300].replace("\n", " | "), flush=True)

        # 4) 授权确认页：精确点 Authorize github（真实鼠标点击）
        for attempt in range(6):
            body = txt(pg)
            if "Authorize github" in body or "confirmation" in pg.url:
                print("[4] 到达授权确认页", flush=True)
                btn = pg.locator("button:has-text('Authorize github')").first
                if btn.count() > 0:
                    try:
                        real_click(pg, btn)
                        print("[4] 真实点击 Authorize 完成", flush=True)
                    except Exception as e:
                        print("[4] 真实点击失败, JS兜底:", str(e)[:120], flush=True)
                        # JS 点击（仅点这一个按钮，不碰 form）
                        pg.evaluate("""() => {
                            const bs=[...document.querySelectorAll('button')];
                            const b=bs.find(x=>(x.textContent||'').includes('Authorize github'));
                            if(b) b.click();
                        }""")
                time.sleep(6)
                break
            time.sleep(2)

        print("[END] url=", pg.url, flush=True)
        print("[END] title=", pg.title(), flush=True)
        print("[END] body:", txt(pg)[:400].replace("\n", " | "), flush=True)


if __name__ == "__main__":
    main()
