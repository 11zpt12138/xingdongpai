import io
import json
import os
import time
import zipfile
import requests

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
OUT = os.path.join(os.path.dirname(ROOT), 'mannequin_ci_results')
os.makedirs(OUT, exist_ok=True)
TOK = open(os.path.join(ROOT, 'Store', 'private', 'gh_token.txt')).read().strip()
H = {'Authorization': f'Bearer {TOK}', 'Accept': 'application/vnd.github+json', 'User-Agent': 'wb-mon'}
API = 'https://api.github.com/repos/11zpt12138/xingdongpai'


def get(path, **kw):
    r = requests.get(API + path, headers=H, timeout=120, **kw)
    if r.status_code >= 400:
        raise RuntimeError(f'{path} -> {r.status_code} {r.text[:200]}')
    return r


start = time.time()
last_line = ''
while time.time() - start < 65 * 60:
    runs = get('/actions/runs', params={'branch': 'feat/mannequin-detail', 'per_page': 10}).json().get('workflow_runs', [])
    runs = [r for r in runs if r['name'] == 'Mannequin Simulator Check']
    active = [r for r in runs if r['status'] != 'completed']
    target = active[0] if active else (runs[0] if runs else None)
    if target:
        rid = target['id']
        jobs = get(f'/actions/runs/{rid}/jobs').json().get('jobs', [])
        j = jobs[0] if jobs else {}
        steps = j.get('steps', [])
        cur_step = next((s['name'] for s in steps if s['status'] == 'in_progress'), '-')
        line = f"[{int(time.time()-start)}s] run={rid} status={target['status']} concl={target['conclusion']} step={cur_step} done_steps={sum(1 for s in steps if s['status']=='completed')}/{len(steps)}"
        if line != last_line:
            print(line, flush=True)
            last_line = line
        if target['status'] == 'completed':
            for s in steps:
                print(f"  step: {s['name']} -> {s['status']} {s['conclusion']}", flush=True)
            # download logs
            try:
                lr = get(f'/actions/runs/{rid}/logs')
                open(os.path.join(OUT, 'run_logs.zip'), 'wb').write(lr.content)
                with zipfile.ZipFile(io.BytesIO(lr.content)) as z:
                    z.extractall(os.path.join(OUT, 'logs'))
                print('saved run logs', flush=True)
            except Exception as e:
                print('log download err:', e, flush=True)
            # download artifacts
            arts = get(f'/actions/runs/{rid}/artifacts').json().get('artifacts', [])
            for a in arts:
                if a['name'] == 'mannequin-sim-results':
                    ar = get(f"/actions/artifacts/{a['id']}/zip")
                    zp = os.path.join(OUT, 'mannequin-sim-results.zip')
                    open(zp, 'wb').write(ar.content)
                    with zipfile.ZipFile(zp) as z:
                        z.extractall(os.path.join(OUT, 'results'))
                    print('extracted artifacts:', z.namelist(), flush=True)
            raise SystemExit(0 if target['conclusion'] == 'success' else 1)
    time.sleep(30)
print('TIMEOUT waiting for CI run', flush=True)
raise SystemExit(2)
