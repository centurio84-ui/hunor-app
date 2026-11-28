#!/usr/bin/env python3
"""
HUNOR Webportál (https://hun01usar.hu) Élesítő Szkript (macOS / Linux / Windows)
Használat Mac-en:
  python3 deploy_portal.py
"""
import hashlib
import io
import json
import os
import shutil
import ssl
import subprocess
import sys
import time
from tempfile import TemporaryDirectory
import urllib.request
import zipfile
from pathlib import Path

SITE_ID = "e3cb84ef-0c83-4ac4-9f2e-472f14a76369"
ROOT_DIR = Path(__file__).resolve().parent
PORTAL_DIR = ROOT_DIR / "portal"
FUNCTIONS_DIR = ROOT_DIR / "netlify" / "functions"
TOKEN_FILE = ROOT_DIR / ".netlify-token"


def get_token() -> str:
    token = os.environ.get("NETLIFY_AUTH_TOKEN", "").strip()
    if not token and TOKEN_FILE.exists():
        token = TOKEN_FILE.read_text(encoding="utf-8").strip()
    if not token:
        print("HIBA: Hiányzik a Netlify token!")
        print("Hozd létre a '.netlify-token' fájlt a projekt gyökerében, vagy állítsd be a NETLIFY_AUTH_TOKEN környezeti változót.")
        sys.exit(1)
    return token


def api_request(url: str, method: str, token: str, data: bytes = None, content_type: str = "application/json"):
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", f"Bearer {token}")
    if data is not None:
        req.add_header("Content-Type", content_type)
    ctx = ssl._create_unverified_context()
    with urllib.request.urlopen(req, context=ctx) as resp:
        raw = resp.read().decode("utf-8")
        return json.loads(raw) if raw.strip() else {}


def build_function_zips():
    func_hashes = {}
    func_zips_by_name = {}
    if not FUNCTIONS_DIR.exists():
        return func_hashes, func_zips_by_name

    for js_file in sorted(FUNCTIONS_DIR.glob("*.js")):
        name = js_file.stem
        buf = io.BytesIO()
        with zipfile.ZipFile(buf, "w", compression=zipfile.ZIP_DEFLATED) as zf:
            info = zipfile.ZipInfo(js_file.name)
            info.date_time = (2026, 1, 1, 0, 0, 0)
            info.external_attr = 0o644 << 16
            zf.writestr(info, js_file.read_bytes())
        zip_bytes = buf.getvalue()
        sha256_hex = hashlib.sha256(zip_bytes).hexdigest().lower()
        func_hashes[name] = sha256_hex
        func_zips_by_name[name] = (sha256_hex, zip_bytes)
    return func_hashes, func_zips_by_name


def main():
    if not PORTAL_DIR.exists():
        print(f"HIBA: Nem található a portal mappa: {PORTAL_DIR}")
        sys.exit(1)

    token = get_token()
    flutter_bin = shutil.which("flutter") or str(
        Path.home() / "development" / "flutter" / "bin" / "flutter"
    )
    with TemporaryDirectory(prefix="hunor-planning-") as temporary_dir:
        planning = Path(temporary_dir) / "planning"
        subprocess.run(
            [
                flutter_bin, "build", "web", "--release",
                "--base-href", "/planning/",
                "--dart-define=HUNOR_PORTAL_PLANNING=true",
                "--output", str(planning),
            ],
            cwd=ROOT_DIR,
            check=True,
        )
        deploy_site(token, planning)


def deploy_site(token: str, planning: Path):
    sha_map = {}
    file_objects = {}

    for directory, prefix in ((PORTAL_DIR, ""), (planning, "planning/")):
        for path in directory.rglob("*"):
            if path.is_file():
                relative = "/" + prefix + path.relative_to(directory).as_posix()
                sha1 = hashlib.sha1(path.read_bytes()).hexdigest().lower()
                sha_map[relative] = sha1
                file_objects[sha1] = path

    func_hashes, func_zips_by_name = build_function_zips()

    print(f"Feltöltendő portál- és tervezőfájlok: {len(sha_map)} (Netlify Functions: {len(func_hashes)})")

    payload = {"files": sha_map}
    if func_hashes:
        payload["functions"] = func_hashes

    body = json.dumps(payload).encode("utf-8")
    deploy = api_request(
        f"https://api.netlify.com/api/v1/sites/{SITE_ID}/deploys",
        "POST",
        token,
        data=body,
    )

    deploy_id = deploy["id"]
    required = deploy.get("required", [])
    required_funcs = set(deploy.get("required_functions", []) or [])
    print(
        f"Deploy létrehozva: {deploy_id} "
        f"(Módosult fájlok: {len(required)} db, Módosult függvények: {len(required_funcs)} db)"
    )

    for sha in required:
        fpath = file_objects[sha]
        raw_bytes = fpath.read_bytes()
        api_request(
            f"https://api.netlify.com/api/v1/deploys/{deploy_id}/files/{sha}",
            "PUT",
            token,
            data=raw_bytes,
            content_type="application/octet-stream",
        )
        print(f"  ✓ Feltöltve: {fpath.name}")

    for fn_name, (fn_sha256, zip_bytes) in func_zips_by_name.items():
        if fn_sha256 in required_funcs or required_funcs:
            api_request(
                f"https://api.netlify.com/api/v1/deploys/{deploy_id}/functions/{fn_name}?runtime=js",
                "PUT",
                token,
                data=zip_bytes,
                content_type="application/octet-stream",
            )
            print(f"  ✓ Netlify Function feltöltve: {fn_name}")

    for _ in range(20):
        time.sleep(2)
        check = api_request(
            f"https://api.netlify.com/api/v1/sites/{SITE_ID}/deploys/{deploy_id}",
            "GET",
            token,
        )
        state = check.get("state")
        print(f"Állapot: {state}")
        if state == "ready":
            break

    pub = api_request(
        f"https://api.netlify.com/api/v1/sites/{SITE_ID}/deploys/{deploy_id}/restore",
        "POST",
        token,
        data=b"{}",
    )
    print(f"🎉 Sikeresen élesítve a https://hun01usar.hu oldalon! (Deploy ID: {pub.get('id')})")


if __name__ == "__main__":
    main()
