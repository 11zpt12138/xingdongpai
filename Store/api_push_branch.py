"""通过 GitHub git data API 把本地分支推到远端（代理仅对 api.github.com 可用时使用）。
变更集 = <BASE_REF>..HEAD 的 A/M/D；blob 并发上传 + 断点续传缓存；单次 tree + commit + ref 更新。
用法: python Store/api_push_branch.py [BRANCH] [BASE_REF]
"""
import base64
import concurrent.futures as cf
import json
import os
import subprocess
import sys
import threading
import time

import requests

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
TOK_FILE = os.path.join(ROOT, 'Store', 'private', 'gh_token.txt')
# 优先文件 token，退回 remote URL 里的 token
if os.path.exists(TOK_FILE):
    TOK = open(TOK_FILE, encoding='utf-8').read().strip()
else:
    remote = subprocess.run(['git', '-C', ROOT, 'remote', 'get-url', 'origin'],
                            capture_output=True, text=True).stdout
    TOK = remote.split('x-access-token:')[1].split('@')[0]

S = requests.Session()
S.headers.update({'Authorization': f'Bearer {TOK}', 'Accept': 'application/vnd.github+json',
                  'User-Agent': 'wb-apipush'})
API = 'https://api.github.com/repos/11zpt12138/xingdongpai'

BRANCH = sys.argv[1] if len(sys.argv) > 1 else 'feat/night-2027-01-01'
BASE_REF = sys.argv[2] if len(sys.argv) > 2 else 'feat/night-2027-01-01'
CACHE = os.path.join(ROOT, 'Store', 'private', f'blob_cache_{BRANCH.replace("/", "_")}.json')
LOCK = threading.Lock()
_progress = {'ok': 0, 'skip': 0, 'fail': 0}


def api(method, path, payload=None, ok=(200, 201, 204), tries=5):
    last = None
    for a in range(tries):
        try:
            r = S.request(method, API + path, json=payload, timeout=300)
            if r.status_code in ok:
                return r.json() if r.content else {}
            last = RuntimeError(f'{method} {path} -> {r.status_code}: {r.text[:300]}')
            if r.status_code in (409, 422, 404):
                raise last
        except requests.RequestException as e:
            last = e
        time.sleep(min(30, 3 * (a + 1)))
    raise last


def main():
    # 1) 远端基线
    base = api('GET', f'/git/ref/heads/{BASE_REF}')
    base_sha = base['object']['sha']
    base_commit = api('GET', f'/git/commits/{base_sha}')
    base_tree = base_commit['tree']['sha']
    print(f'base {BASE_REF} = {base_sha[:10]} tree={base_tree[:10]}', flush=True)

    # 2) 变更清单（A/M/D）
    diff = subprocess.run(['git', '-C', ROOT, 'diff', '--name-status', base_sha, 'HEAD'],
                          capture_output=True, text=True).stdout
    adds, mods, dels = [], [], []
    for line in diff.splitlines():
        st, _, path = line.partition('\t')
        if st == 'A': adds.append(path)
        elif st == 'M': mods.append(path)
        elif st == 'D': dels.append(path)
        else:
            raise SystemExit(f'unhandled status: {line}')
    print(f'changes: A={len(adds)} M={len(mods)} D={len(dels)}', flush=True)

    cache = json.load(open(CACHE, encoding='utf-8')) if os.path.exists(CACHE) else {}
    save_lock = threading.Lock()

    def save_cache():
        with save_lock:
            json.dump(cache, open(CACHE, 'w', encoding='utf-8'))

    def upload(rel):
        key = rel
        if key in cache:
            with LOCK:
                _progress['skip'] += 1
            return rel, cache[key]
        raw = open(os.path.join(ROOT, rel), 'rb').read()
        for a in range(6):
            try:
                blob = api('POST', '/git/blobs',
                           {'content': base64.b64encode(raw).decode('ascii'), 'encoding': 'base64'})
                cache[key] = blob['sha']
                with LOCK:
                    _progress['ok'] += 1
                    n = _progress['ok'] + _progress['skip']
                    if n % 100 == 0:
                        save_cache()
                        print(f'  progress {n}/{len(adds)+len(mods)}', flush=True)
                return rel, blob['sha']
            except Exception as e:
                if a == 5:
                    with LOCK:
                        _progress['fail'] += 1
                    raise
                time.sleep(min(60, 5 * (a + 1)))

    entries = []
    todo = adds + mods
    t0 = time.time()
    with cf.ThreadPoolExecutor(max_workers=8) as ex:
        futs = [ex.submit(upload, rel) for rel in todo]
        done = 0
        for f in cf.as_completed(futs):
            rel, sha = f.result()
            entries.append({'path': rel, 'mode': '100644', 'type': 'blob', 'sha': sha})
            done += 1
    save_cache()
    print(f'blobs done in {time.time()-t0:.0f}s ({_progress["ok"]} new, {_progress["skip"]} cached, {_progress["fail"]} failed)', flush=True)

    # 3) 删除项
    for rel in dels:
        entries.append({'path': rel, 'mode': '100644', 'type': 'blob', 'sha': None})

    # 4) 分批增量建 tree（一次性提交 1600+ entries 会 422 超时）
    #    小的 null-sha 删除项放最后一批；每批以上一批返回的 tree 为 base_tree。
    BATCH = 300
    cur_base = base_tree
    total_tree = None
    for i in range(0, len(entries), BATCH):
        batch = entries[i:i + BATCH]
        t = api('POST', '/git/trees', {'base_tree': cur_base, 'tree': batch})
        cur_base = t['sha']
        print(f'tree batch {i//BATCH + 1}: +{len(batch)} -> {cur_base[:10]}', flush=True)
    total_tree = cur_base

    # 5) commit -> ref
    msg = subprocess.run(['git', '-C', ROOT, 'log', '-1', '--pretty=%B', 'HEAD'],
                         capture_output=True, text=True).stdout.strip()
    commit = api('POST', '/git/commits', {'message': msg, 'tree': total_tree, 'parents': [base_sha]})
    api('PATCH', f'/git/refs/heads/{BRANCH}', {'sha': commit['sha'], 'force': False}, ok=(200,))
    print(f'COMMIT_OK {commit["sha"]} pushed to {BRANCH}', flush=True)
    print(f'message: {msg.splitlines()[0] if msg else ""}', flush=True)


if __name__ == '__main__':
    main()
