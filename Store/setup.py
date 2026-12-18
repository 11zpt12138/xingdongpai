"""One-shot setup from Windows. Fills GitHub Secrets and prepares App Store Connect.

Prerequisites:
  1. pip install -r Store/requirements.txt
  2. gh auth login
  3. Apple Developer Program already paid
  4. App Store Connect API Key created (Admin role), AuthKey_XXX.p8 downloaded
"""
import base64
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Store"))


def ask(prompt, default=""):
    value = input(f"{prompt}" + (f" [{default}]" if default else "") + ": ").strip()
    return value or default


def set_secret(name, value):
    proc = subprocess.run(["gh", "secret", "set", name], input=value.encode(), capture_output=True)
    if proc.returncode != 0:
        print(f"  FAILED {name}: {proc.stderr.decode()[:200]}")
        return False
    print(f"  secret {name}: set")
    return True


def main():
    print("== 型动派 · 无 Mac 上架初始化 ==\n")
    key_id = ask("ASC Key ID (例 7ZMV4Z7XB8)")
    issuer = ask("ASC Issuer ID")
    key_path = Path(ask("AuthKey_XXX.p8 完整路径", str(Path.home() / "Downloads")))
    # 如果用户只给了目录，自动找一个 .p8
    if key_path.is_dir():
        p8s = list(key_path.glob("AuthKey_*.p8"))
        if not p8s:
            sys.exit("目录下没有 AuthKey_*.p8")
        key_path = p8s[0]
    team = ask("Apple Team ID (10 位)")

    if not key_path.exists():
        sys.exit(f"找不到密钥文件: {key_path}")
    key_b64 = base64.b64encode(key_path.read_bytes()).decode()

    print("\n== 写入 GitHub Secrets ==")
    ok = True
    ok &= set_secret("ASC_KEY_ID", key_id)
    ok &= set_secret("ASC_ISSUER_ID", issuer)
    ok &= set_secret("ASC_KEY_CONTENT", key_b64)
    ok &= set_secret("DEVELOPMENT_TEAM", team)
    if not ok:
        sys.exit("有 Secret 写入失败，请确认 gh auth login 已执行")

    env = os.environ.copy()
    env.update({"ASC_KEY_ID": key_id, "ASC_ISSUER_ID": issuer, "ASC_KEY_PATH": str(key_path)})

    print("\n== 创建分发证书（只创建一次） ==")
    proc = subprocess.run([sys.executable, str(ROOT / "Store" / "signing.py"), "create"],
                          env=env, cwd=ROOT)
    if proc.returncode != 0:
        sys.exit("证书创建失败")

    print("\n== 注册 Bundle ID / 尝试创建 App / 推送资料 / 创建内购 ==")
    for cmd in ["register-bundles", "create-app", "push-metadata", "create-iap"]:
        print(f"\n-- {cmd} --")
        subprocess.run([sys.executable, str(ROOT / "Store" / "asc.py"), cmd],
                       env=env, cwd=ROOT)

    print("""
完成。接下来：
  1. 到 Developer 后台给两个 App ID 勾选 HealthKit capability（一次性）
  2. 到 App Store Connect 确认 App 记录存在（若 API 403，请手动 New App）
  3. 推送代码到公开 GitHub 仓库
  4. 运行 gh workflow run appstore.yml -f action=dry_run
""")


if __name__ == "__main__":
    main()
