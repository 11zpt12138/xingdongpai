"""Create the App Store distribution certificate ONCE, on your own machine.

Never let CI create a certificate: the private key would die with the runner and
Apple would keep an unusable certificate, burning one of your limited slots.

Commands:
  python Store/signing.py list
  python Store/signing.py create
"""

import base64
import subprocess
import sys
from pathlib import Path

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives.serialization import pkcs12, PrivateFormat
from cryptography.x509.oid import NameOID

sys.path.insert(0, str(Path(__file__).resolve().parent))
from asc import call  # noqa: E402

OUT = Path(__file__).resolve().parent / "private"
P12_PASSWORD = "xingdongpai"
COMMON_NAME = "XingDongPai Distribution"


def list_certs():
    r = call("GET", "/v1/certificates", params={"limit": 50})
    data = (r or {}).get("data", [])
    print(f"{len(data)} certificate(s):")
    for d in data:
        a = d["attributes"]
        print(f"  {a.get('certificateType'):16} id={d['id']} expires {a.get('expirationDate', '')[:10]}")
    return data


def create():
    OUT.mkdir(exist_ok=True)
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    csr = (x509.CertificateSigningRequestBuilder()
           .subject_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, COMMON_NAME)]))
           .sign(key, hashes.SHA256()))
    made = call("POST", "/v1/certificates", {"data": {
        "type": "certificates",
        "attributes": {
            "certificateType": "DISTRIBUTION",
            "csrContent": csr.public_bytes(serialization.Encoding.PEM).decode(),
        },
    }})
    if not made:
        sys.exit("Apple refused to issue the certificate")
    cert_id = made["data"]["id"]
    content = made["data"]["attributes"]["certificateContent"]
    print(f"issued {cert_id}")

    cert = x509.load_der_x509_certificate(base64.b64decode(content))
    encryption = (PrivateFormat.PKCS12.encryption_builder()
                  .key_cert_algorithm(pkcs12.PBES.PBESv1SHA1And3KeyTripleDESCBC)
                  .hmac_hash(hashes.SHA1())
                  .build(P12_PASSWORD.encode()))
    blob = pkcs12.serialize_key_and_certificates(
        name=COMMON_NAME.encode(), key=key, cert=cert, cas=None, encryption_algorithm=encryption)
    p12 = OUT / "distribution.p12"
    p12.write_bytes(blob)
    b64 = base64.b64encode(blob).decode()
    (OUT / "distribution.p12.base64").write_text(b64)

    for name, value in [("DIST_CERT_P12", b64), ("DIST_CERT_PASSWORD", P12_PASSWORD)]:
        ok = set_secret_api(name, value)
        print(f"secret {name}: {'set' if ok else 'FAILED'}")
    print("\nDone. CI now imports this identity instead of creating one.")


def set_secret_api(name, value):
    """Write a repo secret via GitHub API (works without gh CLI)."""
    import base64 as _b64
    import json
    import urllib.request
    from nacl.public import PublicKey, SealedBox

    tok_file = OUT / "gh_token.txt"
    if not tok_file.exists():
        print("  no gh_token.txt; secret not written")
        return False
    tok = tok_file.read_text(encoding="utf-8").strip()
    repo = "11zpt12138/xingdongpai"
    H = {"Authorization": "Bearer " + tok,
         "Accept": "application/vnd.github+json", "User-Agent": "xd-ci"}

    def api(path, method="GET", data=None):
        body = json.dumps(data).encode() if data is not None else None
        req = urllib.request.Request("https://api.github.com" + path, data=body,
                                     method=method, headers=H)
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.loads(r.read().decode())

    pub = api(f"/repos/{repo}/actions/secrets/public-key")
    key = PublicKey(_b64.b64decode(pub["key"]))
    sealed = SealedBox(key).encrypt(value.encode())
    api(f"/repos/{repo}/actions/secrets/{name}", method="PUT", data={
        "encrypted_value": _b64.b64encode(sealed).decode(), "key_id": pub["key_id"]})
    return True


COMMANDS = {"list": list_certs, "create": create}

if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in COMMANDS:
        sys.exit(f"usage: python Store/signing.py [{'|'.join(COMMANDS)}]")
    COMMANDS[sys.argv[1]]()
