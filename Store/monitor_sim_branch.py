import io
import os
import sys
import time
import zipfile
import requests

branch = sys.argv[1]
outdir = sys.argv[2]
os.makedirs(outdir, exist_ok=True)
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
TOK = open(os.path.join(ROOT, 'Store', 'private', 'gh_token.txt')).read().strip()
H = {'Authorization': f'Bearer {TOK}', 'Accept': 'application/vnd.github+json', 'User-Agent': 'wb-mon'}
API = 'https://api.github.com/repos/11zpt12138/xingdongpai'


def get(path, **kw):
    r = requests.get(API + path, headers=H, timeout=120, **kw)
    if r.status_code >= 400:
        raise RuntimeError(f'{path} -> {r.status_code} {r.text[:200]}')
    return r


start = time.time()
last = ''
while time.time() - start < 70 * 60:
    runs = get('/actions/runs', params={'branch': branch, 'per_page': 10}).json().get('workflow_runs', [])
    wname = sys.argv[3] if len(sys.argv) > 3 else 'Mannequin Simulator Check'
    runs = [r for r in runs if r['name'] == wname]
    # prefer a non-cancelled active run, else latest non-cancelled run
    good = [r for r in runs if r['status'] != 'completed' or r['conclusion'] != 'cancelled']
    target = good[0] if good else None
    if target:
        rid = target['id']
        jobs = get(f'/actions/runs/{rid}/jobs').json().get('jobs', [])
        j = jobs[0] if jobs else {}
        steps = j.get('steps', [])
        cur = next((s['name'] for s in steps if s['status'] == 'in_progress'), '-')
        line = f"[{branch} {int(time.time()-start)}s] run={rid} status={target['status']} concl={target['conclusion']} runner={j.get('runner_name')} cur={cur} done={sum(1 for s in steps if s['status']=='completed')}/{len(steps)}"
        if line != last:
            print(line, flush=True)
            last = line
        if target['status'] == 'completed':
            for s in steps:
                print(f"  step: {s['name']} -> {s['conclusion']}", flush=True)
            try:
                lr = get(f'/actions/runs/{rid}/logs')
                open(os.path.join(outdir, 'run_logs.zip'), 'wb').write(lr.content)
                with zipfile.ZipFile(io.BytesIO(lr.content)) as z:
                    z.extractall(os.path.join(outdir, 'logs'))
            except Exception as e:
                print('logs err:', e, flush=True)
            arts = get(f'/actions/runs/{rid}/artifacts').json().get('artifacts', [])
            for a in arts:
                if a['name'].startswith('mannequin-sim-results'):
                    ar = get(f"/actions/artifacts/{a['id']}/zip")
                    zp = os.path.join(outdir, 'results.zip')
                    open(zp, 'wb').write(ar.content)
                    with zipfile.ZipFile(zp) as z:
                        z.extractall(os.path.join(outdir, 'results'))
                    print('extracted:', z.namelist(), flush=True)
            raise SystemExit(0 if target['conclusion'] == 'success' else 1)
    time.sleep(25)
raise SystemExit(2)
