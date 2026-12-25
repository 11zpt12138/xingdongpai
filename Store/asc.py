"""App Store Connect API helper for 型动派.

All listing work that does not need a compiled binary is done here, from Windows:
  - register both bundle IDs
  - create the App record (if the API allows it)
  - push name / subtitle / description / keywords / URLs
  - create the ¥2 non-consumable IAP, its Chinese localization and price

Usage:
  python Store/asc.py whoami
  python Store/asc.py register-bundles
  python Store/asc.py create-app
  python Store/asc.py push-metadata
  python Store/asc.py create-iap
  python Store/asc.py status
"""

import datetime as _dt
import json
import os
import re
import sys
import time
import uuid
from pathlib import Path

import jwt
import requests

KEY_ID = os.environ.get("ASC_KEY_ID", "")
ISSUER_ID = os.environ.get("ASC_ISSUER_ID", "")
KEY_PATH = Path(os.environ.get(
    "ASC_KEY_PATH",
    str(Path.home() / "Downloads" / (f"AuthKey_{KEY_ID}.p8" if KEY_ID else "AuthKey.p8")),
))

BUNDLE_ID = "com.fitduo.xingdongpai"
WATCH_BUNDLE_ID = "com.fitduo.xingdongpai.watch"
APP_NAME = "型动派"
SKU = "XDP001"
PRIMARY_LOCALE = "zh-Hans"
BASE = "https://api.appstoreconnect.apple.com"

IAP_PRODUCT_ID = "com.fitduo.xingdongpai.pro"
IAP_NAME = "FR 健身记录 专业版永久解锁"
IAP_DISPLAY_NAME = "专业版（永久）"
IAP_DESCRIPTION = "一次解锁进阶功能，永久使用，无需续费。"
IAP_REVIEW_NOTE = "非消耗型一次性购买，永久解锁；App 无账号；已提供恢复购买入口。"

META = Path(__file__).resolve().parent.parent / "fastlane" / "metadata" / PRIMARY_LOCALE


def token() -> str:
    if not KEY_PATH.exists():
        sys.exit(f"private key not found at {KEY_PATH}")
    if not KEY_ID or not ISSUER_ID:
        sys.exit("set ASC_KEY_ID and ASC_ISSUER_ID first")
    now = int(time.time())
    return jwt.encode(
        {"iss": ISSUER_ID, "iat": now - 60, "exp": now + 20 * 60, "aud": "appstoreconnect-v1"},
        KEY_PATH.read_text(),
        algorithm="ES256",
        headers={"kid": KEY_ID, "typ": "JWT"},
    )


def call(method: str, path: str, body=None, params=None, quiet=False):
    url = path if path.startswith("http") else BASE + path
    headers = {"Authorization": f"Bearer {token()}", "Content-Type": "application/json"}
    for attempt in range(3):
        response = requests.request(method, url, headers=headers, json=body, params=params, timeout=60)
        if response.status_code != 401:
            break
        time.sleep(2)
        headers["Authorization"] = f"Bearer {token()}"
    if response.status_code >= 400:
        if not quiet:
            print(f" ! {method} {path} -> {response.status_code}")
            try:
                for err in response.json().get("errors", []):
                    print(f"   {err.get('title')}: {err.get('detail')}")
            except Exception:
                print("   " + response.text[:400])
        return None
    return response.json() if response.content else {}


def read_meta(name: str, default: str = "") -> str:
    p = META / name
    return p.read_text(encoding="utf-8").strip() if p.exists() else default


# ---------------------------------------------------------------- helpers

def whoami():
    apps = call("GET", "/v1/apps", params={"limit": 200})
    if apps is None:
        sys.exit("authentication failed")
    print(f"authenticated. {len(apps['data'])} app(s):")
    for app in apps["data"]:
        a = app["attributes"]
        print(f"  {a.get('name')!r} {a.get('bundleId')} id={app['id']}")
    return apps


def find_app():
    apps = call("GET", "/v1/apps", params={"limit": 200, "filter[bundleId]": BUNDLE_ID})
    if apps and apps.get("data"):
        return apps["data"][0]
    return None


def register_bundle(identifier: str, name: str):
    existing = call("GET", "/v1/bundleIds", params={"limit": 200, "filter[identifier]": identifier})
    if existing and existing.get("data"):
        found = existing["data"][0]
        print(f"bundle id already registered: {identifier} (id={found['id']})")
        return found
    made = call("POST", "/v1/bundleIds", {"data": {
        "type": "bundleIds",
        "attributes": {"identifier": identifier, "name": name, "platform": "IOS"},
    }})
    if made:
        print(f"registered bundle id {identifier} (id={made['data']['id']})")
        return made["data"]
    return None


def register_bundles():
    register_bundle(BUNDLE_ID, "XingDongPai")
    register_bundle(WATCH_BUNDLE_ID, "XingDongPai Watch")
    print("注意：请到 Developer 后台为这两个 App ID 勾选 HealthKit capability（一次性）。")


def create_app():
    existing = find_app()
    if existing:
        print(f"app record already exists: id={existing['id']}")
        return existing
    bundle = register_bundle(BUNDLE_ID, "XingDongPai")
    if not bundle:
        sys.exit("cannot create app without bundle id")
    made = call("POST", "/v1/apps", {"data": {
        "type": "apps",
        "attributes": {"bundleId": BUNDLE_ID, "name": APP_NAME, "primaryLocale": PRIMARY_LOCALE, "sku": SKU},
        "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bundle["id"]}}},
    }})
    if made:
        print(f"created app {APP_NAME!r} id={made['data']['id']}")
        return made["data"]
    print("API 无法创建 App 记录（常见 403）：请到 App Store Connect 网页手动 New App。")
    return None


def ensure_version(app_id: str, version="1.0"):
    versions = call("GET", f"/v1/apps/{app_id}/appStoreVersions",
                    params={"limit": 10, "filter[platform]": "IOS"})
    if versions:
        for v in versions["data"]:
            if v["attributes"].get("versionString") == version:
                return v
    made = call("POST", "/v1/appStoreVersions", {"data": {
        "type": "appStoreVersions",
        "attributes": {"platform": "IOS", "versionString": version},
        "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
    }})
    return made["data"] if made else None


def push_metadata():
    app = find_app()
    if not app:
        sys.exit("no app record yet, run create-app or create it in App Store Connect")
    app_id = app["id"]

    infos = call("GET", f"/v1/apps/{app_id}/appInfos", params={"limit": 10})
    if infos and infos.get("data"):
        info_id = infos["data"][0]["id"]
        locs = call("GET", f"/v1/appInfos/{info_id}/appInfoLocalizations", params={"limit": 50}) or {}
        target = next((l for l in locs.get("data", [])
                       if l["attributes"].get("locale") == PRIMARY_LOCALE), None)
        payload = {
            "name": read_meta("name.txt", APP_NAME),
            "subtitle": read_meta("subtitle.txt"),
            "privacyPolicyUrl": read_meta("privacy_url.txt"),
        }
        payload = {k: v for k, v in payload.items() if v}
        if target:
            call("PATCH", f"/v1/appInfoLocalizations/{target['id']}", {"data": {
                "type": "appInfoLocalizations", "id": target["id"], "attributes": payload}})
        else:
            call("POST", "/v1/appInfoLocalizations", {"data": {
                "type": "appInfoLocalizations", "attributes": {"locale": PRIMARY_LOCALE, **payload},
                "relationships": {"appInfo": {"data": {"type": "appInfos", "id": info_id}}}}})

    version = ensure_version(app_id)
    if not version:
        sys.exit("could not find or create version 1.0")
    locs = call("GET", f"/v1/appStoreVersions/{version['id']}/appStoreVersionLocalizations",
                params={"limit": 50}) or {}
    target = next((l for l in locs.get("data", [])
                   if l["attributes"].get("locale") == PRIMARY_LOCALE), None)
    payload = {
        "description": read_meta("description.txt"),
        "keywords": read_meta("keywords.txt"),
        "supportUrl": read_meta("support_url.txt"),
    }
    payload = {k: v for k, v in payload.items() if v}
    if target:
        call("PATCH", f"/v1/appStoreVersionLocalizations/{target['id']}", {"data": {
            "type": "appStoreVersionLocalizations", "id": target["id"], "attributes": payload}})
    else:
        call("POST", "/v1/appStoreVersionLocalizations", {"data": {
            "type": "appStoreVersionLocalizations",
            "attributes": {"locale": PRIMARY_LOCALE, **payload},
            "relationships": {"appStoreVersion": {"data": {
                "type": "appStoreVersions", "id": version["id"]}}}}})
    print("metadata pushed.")


def create_iap():
    app = find_app()
    if not app:
        sys.exit("no app record yet")
    existing = call("GET", f"/v1/apps/{app['id']}/inAppPurchasesV2", params={"limit": 50}) or {}
    iap = next((x for x in existing.get("data", [])
                if x["attributes"].get("productId") == IAP_PRODUCT_ID), None)
    if not iap:
        made = call("POST", "/v2/inAppPurchases", {"data": {
            "type": "inAppPurchases",
            "attributes": {
                "name": IAP_NAME,
                "productId": IAP_PRODUCT_ID,
                "inAppPurchaseType": "NON_CONSUMABLE",
                "reviewNote": IAP_REVIEW_NOTE,
                "familySharable": False,
            },
            "relationships": {"app": {"data": {"type": "apps", "id": app["id"]}}},
        }})
        if not made:
            sys.exit("could not create IAP")
        iap = made["data"]
        print(f"created IAP id={iap['id']}")
    else:
        print(f"IAP already exists id={iap['id']}")

    iap_id = iap["id"]
    versions = call("GET", f"/v2/inAppPurchases/{iap_id}/versions", params={"limit": 20}) or {}
    vdata = versions.get("data") or []
    version = vdata[0] if vdata else None
    if not version:
        made = call("POST", "/v1/inAppPurchaseVersions", {"data": {
            "type": "inAppPurchaseVersions",
            "relationships": {"inAppPurchase": {"data": {"type": "inAppPurchases", "id": iap_id}}},
        }})
        version = made["data"] if made else None
    if version:
        locs = call("GET", f"/v1/inAppPurchaseVersions/{version['id']}/localizations",
                    params={"limit": 50}) or {}
        if not any(l["attributes"].get("locale") == PRIMARY_LOCALE for l in locs.get("data", [])):
            call("POST", "/v2/inAppPurchaseLocalizations", {"data": {
                "type": "inAppPurchaseLocalizations",
                "attributes": {"locale": PRIMARY_LOCALE, "name": IAP_DISPLAY_NAME,
                               "description": IAP_DESCRIPTION},
                "relationships": {"version": {"data": {
                    "type": "inAppPurchaseVersions", "id": version["id"]}}},
            }})

    points = call("GET", f"/v2/inAppPurchases/{iap_id}/pricePoints",
                  params={"filter[territory]": "CHN", "limit": 200}) or {}
    point = next((p for p in points.get("data", [])
                  if str(p["attributes"].get("customerPrice")) in ("2", "2.0", "2.00")), None)
    if point:
        fake_id = "${price1}"
        price_body = {
            "data": {
                "type": "inAppPurchasePriceSchedules",
                "relationships": {
                    "inAppPurchase": {"data": {"type": "inAppPurchases", "id": iap_id}},
                    "baseTerritory": {"data": {"type": "territories", "id": "CHN"}},
                    "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": fake_id}]},
                },
            },
            "included": [{
                "type": "inAppPurchasePrices", "id": fake_id,
                "attributes": {"startDate": None, "endDate": None},
                "relationships": {
                    "inAppPurchaseV2": {"data": {"type": "inAppPurchases", "id": iap_id}},
                    "inAppPurchasePricePoint": {"data": {
                        "type": "inAppPurchasePricePoints", "id": point["id"]}},
                },
            }],
        }
        made = call("POST", "/v1/inAppPurchasePriceSchedules", price_body)
        if made is not None:
            print("price CN¥2.00 applied.")
        else:
            print("price schedule failed; set CN¥2.00 manually in App Store Connect.")
    else:
        print("未找到 CN¥2.00 价格点，请在 App Store Connect 手动设置价格。")


def status():
    app = find_app()
    if not app:
        print("no app record for", BUNDLE_ID)
        return
    print(f"{app['attributes']['name']} ({BUNDLE_ID}) id={app['id']}")
    versions = call("GET", f"/v1/apps/{app['id']}/appStoreVersions", params={"limit": 5}) or {}
    for v in versions.get("data", []):
        a = v["attributes"]
        print(f" version {a.get('versionString')}: {a.get('appStoreState')}")
    builds = call("GET", f"/v1/apps/{app['id']}/builds", params={"limit": 5}) or {}
    print(f" builds uploaded: {len(builds.get('data', []))}")


def iap_status():
    """诊断内购是否已与 App 版本一起提交并获批、价格与地区是否正确。"""
    app = find_app()
    if not app:
        sys.exit("no app record for " + BUNDLE_ID)
    aid = app["id"]
    print(f"App {app['attributes']['name']} ({BUNDLE_ID}) id={aid}")
    versions = call("GET", f"/v1/apps/{aid}/appStoreVersions", params={"limit": 20}) or {}
    for v in versions.get("data", []):
        a = v["attributes"]
        print(f"  version {a.get('versionString')}: appStoreState={a.get('appStoreState')} appVersionState={a.get('appVersionState')}")
    iaps = call("GET", f"/v1/apps/{aid}/inAppPurchasesV2", params={"limit": 50}) or {}
    for iap in iaps.get("data", []):
        a = iap["attributes"]
        iid = iap["id"]
        print(f"  IAP {a.get('productId')}: type={a.get('inAppPurchaseType')} state={a.get('state')} id={iid}")
        vs = call("GET", f"/v2/inAppPurchases/{iid}/versions", params={"limit": 20}) or {}
        for v in vs.get("data", []):
            print(f"    version {v['attributes'].get('version')}: state={v['attributes'].get('state')}")
        locs = call("GET", f"/v2/inAppPurchases/{iid}/inAppPurchaseLocalizations", params={"limit": 50}) or {}
        for l in locs.get("data", []):
            la = l["attributes"]
            print(f"    localization {la.get('locale')}: name={la.get('name')!r} state={la.get('state')}")
        pts = call("GET", f"/v2/inAppPurchases/{iid}/pricePoints",
                   params={"filter[territory]": "CHN", "limit": 200}) or {}
        manual = call("GET", f"/v1/inAppPurchasePriceSchedules/{iid}/manualPrices") or {}
        prices = {p["id"]: p["attributes"]["customerPrice"] for p in pts.get("data", [])}
        for mp in manual.get("data", []):
            # manual price id 形如 base64({"s":...,"t":"CHN","p":"10004",...})
            import base64
            pid = mp["id"]
            try:
                raw = base64.urlsafe_b64decode(pid + "=" * (-len(pid) % 4)).decode()
                tier = json.loads(raw).get("p")
                matched = next((k for k in prices if f'"p":"{tier}"' in
                                base64.urlsafe_b64decode(k + "=" * (-len(k) % 4)).decode()), None)
                print(f"    manual price CHN: tier={tier} = ¥{prices.get(matched, '?')}")
            except Exception:
                print("    manual price CHN: (无法解析)")
        av = call("GET", f"/v2/inAppPurchases/{iid}/inAppPurchaseAvailability") or {}
        terr = call("GET", f"/v1/inAppPurchaseAvailabilities/{iid}/availableTerritories") or {}
        print(f"    availability: availableInNewTerritories={av.get('data', {}).get('attributes', {}).get('availableInNewTerritories')} territories={[t['id'] for t in terr.get('data', [])]}")
    print("注：付费应用协议（Paid Apps Agreement）状态无法经 ASC API 读取，需在 App Store Connect > 业务 > 协议、税务和银行业务中确认「有效」。")


COMMANDS = {
    "whoami": whoami, "register-bundles": register_bundles, "create-app": create_app,
    "push-metadata": push_metadata, "create-iap": create_iap, "status": status,
    "iap-status": iap_status,
}

if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in COMMANDS:
        sys.exit(f"usage: python Store/asc.py [{'|'.join(COMMANDS)}]")
    COMMANDS[sys.argv[1]]()
