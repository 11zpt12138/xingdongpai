"""TestFlight distribution helper for 型动派 (App Store Connect API).

Run inside GitHub Actions (secrets ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_CONTENT),
or locally with ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_PATH set.

Usage:
  python3 Store/tf.py inspect
  python3 Store/tf.py distribute --build 21 --group 内部测试
  python3 Store/tf.py prep --build 21
  python3 Store/tf.py submit --build 21
  python3 Store/tf.py status --build 21
  python3 Store/tf.py group-create --name 外部测试

Empty --build means: newest non-expired build of the newest version (prefers 1.2).
"""

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import asc  # noqa: E402


def j(obj):
    print(json.dumps(obj, ensure_ascii=False, indent=2))


# ------------------------------------------------------------------ lookup

def app_id() -> str:
    app = asc.find_app()
    if not app:
        sys.exit("no app record for " + asc.BUNDLE_ID)
    return app["id"]


def list_builds(app: str, limit: int = 12):
    r = asc.call(
        "GET",
        "/v1/builds",
        params={
            "filter[app]": app,
            "limit": limit,
            "sort": "-uploadedDate",
            "include": "preReleaseVersion,buildBetaDetail",
        },
    )
    out = []
    if not r:
        return out
    inc = {(x["type"], x["id"]): x for x in r.get("included", [])}
    for b in r.get("data", []):
        a = b["attributes"]
        rel = b.get("relationships", {})
        pv = (rel.get("preReleaseVersion") or {}).get("data") or {}
        bd = (rel.get("buildBetaDetail") or {}).get("data") or {}
        pv_obj = inc.get(("preReleaseVersion", pv.get("id"))) or {}
        bd_obj = inc.get(("buildBetaDetail", bd.get("id"))) or {}
        out.append({
            "id": b["id"],
            "version": a.get("version"),
            "short": pv_obj.get("attributes", {}).get("version"),
            "uploadedDate": a.get("uploadedDate"),
            "expired": a.get("expired"),
            "processingState": a.get("processingState"),
            "usesNonExemptEncryption": a.get("usesNonExemptEncryption"),
            "minOsVersion": a.get("minOsVersion"),
            "betaDetail": bd_obj.get("attributes"),
        })
    return out


def pick_build(app: str, number: str = ""):
    builds = list_builds(app)
    alive = [b for b in builds if not b.get("expired")]
    if number:
        hits = [b for b in alive if str(b.get("version")) == str(number)]
    else:
        v12 = [b for b in alive if b.get("short") == "1.2"]
        hits = v12 or alive
    if not hits:
        sys.exit(f"build not found (number={number!r}); available: "
                 + ", ".join(f"{b['short']}({b['version']})" for b in builds))
    hits.sort(key=lambda b: b.get("uploadedDate") or "", reverse=True)
    return hits[0]


def list_groups(app: str):
    r = asc.call("GET", f"/v1/apps/{app}/betaGroups", params={"limit": 100})
    return r.get("data", []) if r else []


def build_groups(bid: str, groups=None):
    """betaGroups that currently contain this build (walk groups, since
    GET /v1/builds/{id}/betaGroups is not allowed)."""
    if groups is None:
        groups = list_groups(app_id())
    out = []
    for g in groups:
        r = asc.call("GET", f"/v1/betaGroups/{g['id']}/builds",
                     params={"limit": 200, "fields[builds]": "version"})
        if r and any(b["id"] == bid for b in r.get("data", [])):
            out.append(g)
    return out


def show_build_extras(b: dict, groups=None):
    bid = b["id"]
    print(f"--- build {b.get('short')} ({b.get('version')}) id={bid} ---")
    groups = build_groups(bid, groups)
    print("build groups:", [g["attributes"].get("name") for g in groups] or "none")
    sub = asc.call("GET", f"/v1/builds/{bid}/betaAppReviewSubmission")
    if sub and sub.get("data"):
        print("beta review submission:",
              json.dumps(sub["data"]["attributes"], ensure_ascii=False),
              "id=" + sub["data"]["id"])
    else:
        print("beta review submission: none")
    loc = asc.call("GET", f"/v1/builds/{bid}/betaBuildLocalizations")
    if loc:
        for x in loc.get("data", []):
            a = x["attributes"]
            print("build loc:", a.get("locale"), "whatsNew=",
                  (a.get("whatsNew") or "")[:80], "id=" + x["id"])
    detail = asc.call("GET", f"/v1/builds/{bid}/buildBetaDetail")
    if detail and detail.get("data"):
        print("buildBetaDetail:", json.dumps(detail["data"]["attributes"], ensure_ascii=False))


# ------------------------------------------------------------------ commands

def cmd_inspect(args):
    app = app_id()
    a = asc.find_app()["attributes"]
    print(f"APP id={app} name={a.get('name')} bundle={a.get('bundleId')}")
    builds = list_builds(app)
    print(f"BUILDS ({len(builds)}):")
    for b in builds:
        print(" ", json.dumps(b, ensure_ascii=False))
    all_groups = list_groups(app)
    print("GROUPS:")
    for g in all_groups:
        ga = {**g["attributes"], "id": g["id"]}
        print(" ", json.dumps(ga, ensure_ascii=False))
        t = asc.call("GET", f"/v1/betaGroups/{g['id']}/betaTesters", params={"limit": 200})
        for x in (t or {}).get("data", []):
            ta = x["attributes"]
            print("    tester:", ta.get("email"), ta.get("firstName"), ta.get("lastName"),
                  "invite=", ta.get("inviteType"), "state=", ta.get("state"), "id=" + x["id"])
    loc = asc.call("GET", f"/v1/apps/{app}/betaAppLocalizations", params={"limit": 30})
    print("BETA APP LOCALIZATIONS:")
    for x in (loc or {}).get("data", []):
        print(" ", json.dumps({**x["attributes"], "id": x["id"]}, ensure_ascii=False))
    det = asc.call("GET", f"/v1/apps/{app}/betaAppReviewDetail")
    if det and det.get("data"):
        print("BETA APP REVIEW DETAIL:")
        print(" ", json.dumps({**det["data"]["attributes"], "id": det["data"]["id"]}, ensure_ascii=False))
    users = asc.call("GET", "/v1/users", params={"limit": 50})
    print("TEAM USERS:")
    for u in (users or {}).get("data", []):
        ua = u["attributes"]
        print(" ", u["id"], ua.get("firstName"), ua.get("lastName"), ua.get("username"), ua.get("roles"))
    if builds:
        target = pick_build(app, args.build)
        show_build_extras(target, all_groups)


def cmd_status(args):
    app = app_id()
    b = pick_build(app, args.build)
    print(json.dumps(b, ensure_ascii=False, indent=2))
    show_build_extras(b)


def cmd_distribute(args):
    app = app_id()
    b = pick_build(app, args.build)
    bid = b["id"]
    print(f"target build {b.get('short')} ({b.get('version')}) id={bid} state={b.get('processingState')}")
    groups = list_groups(app)
    if not groups:
        sys.exit("no beta groups; run group-create first")
    if args.group:
        targets = [g for g in groups if g["attributes"].get("name") == args.group]
        if not targets:
            sys.exit(f"group not found: {args.group}; available: "
                     + ", ".join(g["attributes"].get("name") or "?" for g in groups))
    else:
        targets = [g for g in groups if g["attributes"].get("isInternalGroup")] or groups
    for g in targets:
        cur = {x["id"] for x in build_groups(bid, [g])}
        if g["id"] in cur:
            print("already in group", g["attributes"].get("name"))
            continue
        res = asc.call("POST", f"/v1/betaGroups/{g['id']}/relationships/builds",
                       {"data": [{"type": "builds", "id": bid}]})
        print("add to group", g["attributes"].get("name"), "->", "ok" if res is not None else "FAILED")


def cmd_group_create(args):
    app = app_id()
    existing = [g for g in list_groups(app) if g["attributes"].get("name") == args.name]
    if existing:
        print("group already exists id=" + existing[0]["id"])
        return
    body = {
        "data": {
            "type": "betaGroups",
            "attributes": {"name": args.name},
            "relationships": {"app": {"data": {"type": "apps", "id": app}}},
        }
    }
    res = asc.call("POST", "/v1/betaGroups", body)
    print("create group:", json.dumps(res["data"], ensure_ascii=False) if res else "FAILED")


def cmd_prep(args):
    """Fill Test Information (beta app localization / review detail / what's new)."""
    app = app_id()
    b = pick_build(app, args.build)
    bid = b["id"]

    # beta app localization
    loc = asc.call("GET", f"/v1/apps/{app}/betaAppLocalizations", params={"limit": 30})
    items = (loc or {}).get("data", [])
    zh = [x for x in items if x["attributes"].get("locale") in ("zh-Hans", "zh_CN")]
    if zh and zh[0]["attributes"].get("feedbackEmail") and zh[0]["attributes"].get("description"):
        print("beta app localization ok:", zh[0]["attributes"].get("locale"))
    else:
        print("beta app localization missing fields, existing:", len(items))
        for x in items:
            print("  ", json.dumps({**x["attributes"], "id": x["id"]}, ensure_ascii=False))
        if not zh:
            body = {
                "data": {
                    "type": "betaAppLocalizations",
                    "attributes": {
                        "locale": "zh-Hans",
                        "description": args.description,
                        "feedbackEmail": args.email,
                    },
                    "relationships": {"app": {"data": {"type": "apps", "id": app}}},
                }
            }
            res = asc.call("POST", "/v1/betaAppLocalizations", body)
            print("create beta app localization:", bool(res))
        else:
            body = {
                "data": {
                    "type": "betaAppLocalizations",
                    "id": zh[0]["id"],
                    "attributes": {
                        "description": args.description,
                        "feedbackEmail": args.email,
                    },
                }
            }
            res = asc.call("PATCH", f"/v1/betaAppLocalizations/{zh[0]['id']}", body)
            print("patch beta app localization:", bool(res))

    # beta app review detail
    det = asc.call("GET", f"/v1/apps/{app}/betaAppReviewDetail")
    have = det and det.get("data") and det["data"]["attributes"]
    if have and have.get("contactEmail") and have.get("contactPhone") and have.get("contactFirstName"):
        print("beta review detail ok:", have.get("contactFirstName"), have.get("contactEmail"))
    else:
        body = {"data": {"type": "betaAppReviewDetails", "attributes": {
            "contactFirstName": args.first,
            "contactLastName": args.last,
            "contactPhone": args.phone,
            "contactEmail": args.email,
            "demoAccountRequired": False,
            "notes": args.notes,
        }}}
        if have and det.get("data", {}).get("id"):
            body["data"]["id"] = det["data"]["id"]
            res = asc.call("PATCH", f"/v1/betaAppReviewDetails/{det['data']['id']}", body)
            print("patch beta review detail:", bool(res))
        else:
            body["data"]["relationships"] = {"app": {"data": {"type": "apps", "id": app}}}
            res = asc.call("POST", "/v1/betaAppReviewDetails", body)
            print("create beta review detail:", bool(res))
        if res:
            print("  detail id=" + res["data"]["id"])

    # what's new (beta build localization)
    loc = asc.call("GET", f"/v1/builds/{bid}/betaBuildLocalizations")
    exist = (loc or {}).get("data", [])
    zh = [x for x in exist if x["attributes"].get("locale") in ("zh-Hans", "zh_CN")]
    if zh and (zh[0]["attributes"].get("whatsNew") or "").strip():
        print("what's new ok:", zh[0]["attributes"]["whatsNew"][:60])
    else:
        if zh:
            body = {"data": {"type": "betaBuildLocalizations", "id": zh[0]["id"],
                             "attributes": {"whatsNew": args.whats_new}}}
            res = asc.call("PATCH", f"/v1/betaBuildLocalizations/{zh[0]['id']}", body)
            print("patch what's new:", bool(res))
        else:
            body = {"data": {"type": "betaBuildLocalizations",
                             "attributes": {"locale": "zh-Hans", "whatsNew": args.whats_new},
                             "relationships": {"build": {"data": {"type": "builds", "id": bid}}}}}
            res = asc.call("POST", "/v1/betaBuildLocalizations", body)
            print("create what's new:", bool(res))


def cmd_add_tester(args):
    app = app_id()
    groups = list_groups(app)
    g = next((x for x in groups if x["attributes"].get("name") == args.group), None)
    if not g:
        sys.exit("group not found: " + args.group)
    cur = asc.call("GET", f"/v1/betaGroups/{g['id']}/betaTesters", params={"limit": 200})
    for x in (cur or {}).get("data", []):
        if (x["attributes"].get("email") or "").lower() == args.email.lower():
            print("tester already in group:", args.email, "id=" + x["id"])
            return
    body = {"data": {
        "type": "betaTesters",
        "attributes": {"email": args.email,
                       "firstName": args.first or "Tester",
                       "lastName": args.last or "Beta"},
        "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": g["id"]}]}},
    }}
    res = asc.call("POST", "/v1/betaTesters", body)
    print("add tester:", json.dumps(res["data"], ensure_ascii=False) if res else "FAILED")


def cmd_submit(args):
    app = app_id()
    b = pick_build(app, args.build)
    bid = b["id"]
    cur = asc.call("GET", f"/v1/builds/{bid}/betaAppReviewSubmission")
    if cur and cur.get("data"):
        print("already submitted:", json.dumps(cur["data"]["attributes"], ensure_ascii=False))
        return
    res = asc.call("POST", "/v1/betaAppReviewSubmissions", {"data": {
        "type": "betaAppReviewSubmissions",
        "relationships": {"build": {"data": {"type": "builds", "id": bid}}},
    }})
    print("submit for beta review:", json.dumps(res["data"], ensure_ascii=False) if res else "FAILED")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=[
        "inspect", "status", "distribute", "group-create", "prep", "submit", "add-tester"])
    ap.add_argument("--build", default="")
    ap.add_argument("--group", default="")
    ap.add_argument("--name", default="外部测试")
    ap.add_argument("--email", default="")
    ap.add_argument("--first", default="")
    ap.add_argument("--last", default="")
    ap.add_argument("--phone", default="+86 13800000000")
    ap.add_argument("--description", default="FR 健身记录 TestFlight 测试版")
    ap.add_argument("--whats-new", dest="whats_new", default="测试版")
    ap.add_argument("--notes", default="App 无账号，无需登录。测试动作记录、组间恢复自动加组与 Apple Watch 联动。")
    args = ap.parse_args()
    {"inspect": cmd_inspect, "status": cmd_status, "distribute": cmd_distribute,
     "group-create": cmd_group_create, "prep": cmd_prep, "submit": cmd_submit,
     "add-tester": cmd_add_tester}[args.mode](args)


if __name__ == "__main__":
    main()
