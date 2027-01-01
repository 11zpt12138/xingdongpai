"""监控指定 GitHub Actions run（可多个），完成后下载日志与产物。"""
import io
import json
import os
import sys
import time
import zipfile
import requests

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
TOK = open(os.path.join(ROOT, 'Store', 'private', 'gh_token.txt'), encoding='utf-8').read().strip()
API = 'https://api.github.com/repos/11zpt12138/xingdongpai'
H = {'Authorization': f'Bearer {TOK}', 'Accept': 'application/vnd.github+json', 'User-Agent': 'wb-grip'}

OUT = os.path.join(os.path.dirname(ROOT), 'mannequin_ci_results', 'grip_round')
os.makedirs(OUT, exist_ok=True)


def get(path, **kw):
    r = requests.get(API + path, headers=H, timeout=180, **kw)
    if r.status_code >= 400:
        raise RuntimeError(f'GET {path} -> {r.status_code} {r.text[:200]}')
    return r


runs = sys.argv[1:]
pending = {int(x): None for x in runs}
last = {}
t0 = time.time()
while pending and time.time() - t0 < 95 * 60:
    for rid in list(pending):
        if pending[rid] == 'done':
            continue
        try:
            r = get(f'/actions/runs/{rid}').json()
            jobs = get(f'/actions/runs/{rid}/jobs').json().get('jobs', [])
        except Exception as e:
            print('ERR', rid, e, flush=True)
            continue
        j = jobs[0] if jobs else {}
        steps = j.get('steps', [])
        cur = next((s['name'] for s in steps if s['status'] == 'in_progress'), '-')
        line = f'[{rid} {r["head_branch"]}] {int(time.time()-t0)}s status={r["status"]} concl={r["conclusion"]} runner={j.get("runner_name")} step={cur} done={sum(1 for s in steps if s["status"]=="completed")}/{len(steps)}'
        if last.get(rid) != line:
            print(line, flush=True)
            last[rid] = line
        if r['status'] == 'completed':
            d = os.path.join(OUT, f'r_{rid}')
            os.makedirs(d, exist_ok=True)
            for s in steps:
                print(f'   step: {s["name"]} -> {s["conclusion"]}', flush=True)
            try:
                lr = get(f'/actions/runs/{rid}/logs')
                with zipfile.ZipFile(io.BytesIO(lr.content)) as z:
                    z.extractall(os.path.join(d, 'logs'))
                print(f'   logs extracted ({len(z.namelist())} files)', flush=True)
            except Exception as e:
                print('   logs err:', e, flush=True)
            try:
                arts = get(f'/actions/runs/{rid}/artifacts').json().get('artifacts', [])
                for a in arts:
                    if a['name'].startswith('mannequin-sim-results'):
                        ar = get(f"/actions/artifacts/{a['id']}/zip")
                        zp = os.path.join(d, 'results.zip')
                        open(zp, 'wb').write(ar.content)
                        with zipfile.ZipFile(zp) as z:
                            z.extractall(os.path.join(d, 'results'))
                        print(f'   artifact {a["name"]}:', sorted(os.path.basename(n) for n in z.namelist()), flush=True)
            except Exception as e:
                print('   artifact err:', e, flush=True)
            pending[rid] = 'done'
    time.sleep(20)
left = [k for k, v in pending.items() if v != 'done']
print('MONITOR_DONE left=', left, flush=True)
sys.exit(0 if not left else 2)
