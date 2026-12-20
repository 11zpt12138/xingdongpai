"""Upload App Store screenshots and the IAP review screenshot through the App Store Connect API.

Usage:
  python Store/screenshots_push.py <dir> [--display-type APP_IPHONE_67] [--replace]
  python Store/screenshots_push.py <dir> --iap /path/to/paywall.png

<dir> should contain 6.9-inch iPhone PNGs named in display order (01-xxx.png ...).
Requires ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_PATH (same as Store/asc.py).
"""

import argparse
import hashlib
import sys
import time
from pathlib import Path

import requests

sys.path.insert(0, str(Path(__file__).resolve().parent))
import asc  # noqa: E402

VERSION = "1.0"
LOCALE = "zh-Hans"
IAP_ID = "6849761122"


def md5(path: Path) -> str:
    return hashlib.md5(path.read_bytes()).hexdigest()


def version_loc_id() -> str:
    app = asc.find_app()
    versions = asc.call("GET", f"/v1/apps/{app['id']}/appStoreVersions",
                        params={"limit": 20, "filter[platform]": "IOS"})
    v = next(x for x in versions["data"] if x["attributes"].get("versionString") == VERSION)
    locs = asc.call("GET", f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations",
                    params={"limit": 50})
    return next(x["id"] for x in locs["data"]
                if x["attributes"].get("locale") == LOCALE)


def put_operations(ops, data: bytes):
    for op in ops:
        chunk = data[op["offset"]: op["offset"] + op["length"]]
        headers = {h["name"]: h["value"] for h in op.get("requestHeaders", [])}
        r = requests.request(op["method"], op["url"], data=chunk, headers=headers, timeout=180)
        if r.status_code >= 400:
            sys.exit(f"upload part failed: {r.status_code} {r.text[:300]}")


def wait_delivered(kind: str, sid: str):
    for _ in range(60):
        r = asc.call("GET", f"/v1/{kind}s/{sid}", quiet=True) or {}
        state = (r.get("data", {}).get("attributes", {}).get("assetDeliveryState") or {})
        s = state.get("state")
        if s == "COMPLETE":
            return True
        if s in ("FAILED", "AWAITING_UPLOAD") and state.get("errors"):
            print("  ! delivery failed:", state["errors"])
            return False
        if s == "FAILED":
            print("  ! delivery failed")
            return False
        time.sleep(5)
    print("  ! delivery timeout")
    return False


def upload_one(kind: str, rel_key: str, parent_type: str, parent_id: str, path: Path):
    checksum = md5(path)
    body = {"data": {
        "type": f"{kind}s",
        "attributes": {"fileSize": path.stat().st_size, "fileName": path.name,
                       "sourceFileChecksum": checksum},
        "relationships": {rel_key: {"data": {"type": parent_type, "id": parent_id}}},
    }}
    r = asc.call("POST", f"/v1/{kind}s", body, quiet=True)
    if r is None:
        print(f" ! create {kind} failed for {path.name}; retrying without checksum")
        body["data"]["attributes"].pop("sourceFileChecksum")
        r = asc.call("POST", f"/v1/{kind}s", body, quiet=False)
        if r is None:
            return None
    sid = r["data"]["id"]
    ops = r["data"]["attributes"].get("uploadOperations") or []
    print(f"  uploading {path.name} ({path.stat().st_size // 1024} KB, {len(ops)} parts) ...")
    put_operations(ops, path.read_bytes())
    commit = {"data": {"type": f"{kind}s", "id": sid,
                       "attributes": {"uploaded": True, "sourceFileChecksum": checksum}}}
    if asc.call("PATCH", f"/v1/{kind}s/{sid}", commit) is None:
        commit["data"]["attributes"].pop("sourceFileChecksum")
        asc.call("PATCH", f"/v1/{kind}s/{sid}", commit)
    ok = wait_delivered(kind, sid)
    print(f"  {path.name}: {'OK' if ok else 'FAILED'} ({sid})")
    return sid if ok else None


def push_iphone(folder: Path, display_type: str, replace: bool):
    loc_id = version_loc_id()
    sets = asc.call("GET", f"/v1/appStoreVersionLocalizations/{loc_id}/appScreenshotSets",
                    params={"limit": 50}) or {}
    target = next((s for s in sets.get("data", [])
                   if s["attributes"].get("screenshotDisplayType") == display_type), None)
    if target is None:
        made = asc.call("POST", "/v1/appScreenshotSets", {"data": {
            "type": "appScreenshotSets",
            "attributes": {"screenshotDisplayType": display_type},
            "relationships": {"appStoreVersionLocalization": {"data": {
                "type": "appStoreVersionLocalizations", "id": loc_id}}},
        }})
        if not made:
            sys.exit("could not create screenshot set")
        target = made["data"]
    set_id = target["id"]
    existing = asc.call("GET", f"/v1/appScreenshotSets/{set_id}/appScreenshots",
                        params={"limit": 50}) or {}
    shots = sorted(folder.glob("*.png"))
    print(f"target set {set_id} ({display_type}); {len(shots)} file(s), existing {len(existing.get('data', []))}")
    if replace:
        for s in existing.get("data", []):
            asc.call("DELETE", f"/v1/appScreenshots/{s['id']}")
            print(f"  deleted old screenshot {s['id']} ({s['attributes'].get('fileName')})")
        existing = {"data": []}
    have = {s["attributes"].get("fileName") for s in existing.get("data", [])}
    done = 0
    for p in shots:
        if p.name in have:
            print(f"  skip existing {p.name}")
            done += 1
            continue
        if upload_one("appScreenshot", "appScreenshotSet", "appScreenshotSets", set_id, p):
            done += 1
    print(f"done: {done}/{len(shots)} screenshots uploaded to {display_type}")


def push_iap_review(png: Path):
    ok = upload_one("inAppPurchaseAppStoreReviewScreenshot", "inAppPurchaseV2",
                    "inAppPurchases", IAP_ID, png)
    if not ok:
        print("IAP review screenshot upload failed")
        return 1
    chk = asc.call("GET", f"/v2/inAppPurchases/{IAP_ID}/appStoreReviewScreenshot", quiet=True)
    print("iap review screenshot now:", (chk or {}).get("data") and chk["data"]["id"])
    return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("folder", nargs="?", default="")
    ap.add_argument("--display-type", default="APP_IPHONE_67")
    ap.add_argument("--replace", action="store_true")
    ap.add_argument("--iap", default="", help="upload this PNG as the IAP review screenshot instead")
    args = ap.parse_args()
    if args.iap:
        return push_iap_review(Path(args.iap))
    if not args.folder:
        ap.error("folder is required")
    push_iphone(Path(args.folder), args.display_type, args.replace)
    return 0


if __name__ == "__main__":
    sys.exit(main() or 0)
