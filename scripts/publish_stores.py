#!/usr/bin/env python3
"""
Automated App Store Connect & Google Play Console publisher for Khatma Mushaf.
Uses pure Python 3 + `cryptography` + `requests` + `xcodebuild` (zero external CLIs).
Reads credentials strictly from the local gitignored `release_secrets/` directory.

Usage:
  python3 scripts/publish_stores.py --google --notes-file release_secrets/notes_1.1.0.json
  python3 scripts/publish_stores.py --apple  --notes-file release_secrets/notes_1.1.0.json
  python3 scripts/publish_stores.py --google --apple --notes-file release_secrets/notes_1.1.0.json
"""

import argparse
import base64
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

import requests
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec, padding
from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature

ROOT = Path(__file__).resolve().parent.parent
SECRETS_DIR = ROOT / "release_secrets"
CONFIG_PATH = SECRETS_DIR / "config.json"
PUBSPEC_PATH = ROOT / "pubspec.yaml"


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def parse_pubspec_version() -> tuple[str, int]:
    text = PUBSPEC_PATH.read_text(encoding="utf-8")
    m = re.search(r"^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)", text, re.M)
    if not m:
        raise RuntimeError("Could not parse version: X.Y.Z+N from pubspec.yaml")
    return m.group(1), int(m.group(2))


def load_config() -> dict:
    if not CONFIG_PATH.exists():
        raise FileNotFoundError(f"Missing {CONFIG_PATH}")
    return json.loads(CONFIG_PATH.read_text(encoding="utf-8"))


def load_notes(notes_path: str | None) -> dict:
    if notes_path:
        return json.loads(Path(notes_path).read_text(encoding="utf-8"))
    return {
        "ar": "تحسينات وميزات جديدة في مصحف الختمة.",
        "en": "New features and improvements in Khatma Mushaf.",
        "ur": "مصحف الختمة میں نئے فیچرز اور بہتری۔",
    }


# =============================================================================
# GOOGLE PLAY DEVELOPER API v3
# =============================================================================

def google_get_access_token(sa_json_path: Path) -> str:
    sa = json.loads(sa_json_path.read_text(encoding="utf-8"))
    now = int(time.time())
    header = {"alg": "RS256", "typ": "JWT"}
    claim = {
        "iss": sa["client_email"],
        "scope": "https://www.googleapis.com/auth/androidpublisher",
        "aud": sa["token_uri"],
        "iat": now,
        "exp": now + 3600,
    }
    signing_input = f"{b64url(json.dumps(header, separators=(',', ':')).encode())}.{b64url(json.dumps(claim, separators=(',', ':')).encode())}".encode("ascii")
    private_key = serialization.load_pem_private_key(
        sa["private_key"].encode("utf-8"), password=None
    )
    signature = private_key.sign(signing_input, padding.PKCS1v15(), hashes.SHA256())
    jwt_token = f"{signing_input.decode('ascii')}.{b64url(signature)}"

    resp = requests.post(
        sa["token_uri"],
        data={
            "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
            "assertion": jwt_token,
        },
        timeout=30,
    )
    if not resp.ok:
        raise RuntimeError(f"Google OAuth token error ({resp.status_code}): {resp.text}")
    return resp.json()["access_token"]


def publish_google_play(
    cfg: dict,
    version_name: str,
    build_number: int,
    notes: dict,
    aab_path: Path,
    track: str = "production",
    dry_run: bool = False,
) -> None:
    print(f"\n=== Google Play Console: Publishing v{version_name} (versionCode {build_number}) ===")
    if not aab_path.exists():
        raise FileNotFoundError(f"Android App Bundle not found: {aab_path}")

    g_cfg = cfg["google"]
    package_name = g_cfg["package_name"]
    sa_path = SECRETS_DIR / g_cfg["service_account_json"]
    token = google_get_access_token(sa_path)
    headers = {"Authorization": f"Bearer {token}"}

    base = f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{package_name}"
    upload_base = f"https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/{package_name}"

    # 1. Create Edit
    r = requests.post(f"{base}/edits", headers=headers, json={}, timeout=30)
    if not r.ok:
        raise RuntimeError(f"Create edit failed ({r.status_code}): {r.text}")
    edit_id = r.json()["id"]
    print(f"[Google] Created edit: {edit_id}")

    # Check existing production track to see active release note language codes
    r_track = requests.get(f"{base}/edits/{edit_id}/tracks/{track}", headers=headers, timeout=30)
    existing_langs = []
    if r_track.ok:
        for rel in r_track.json().get("releases", []):
            for rn in rel.get("releaseNotes", []):
                if rn.get("language") and rn["language"] not in existing_langs:
                    existing_langs.append(rn["language"])
    print(f"[Google] Existing track locales detected: {existing_langs}")

    # 2. Upload AAB
    size_mb = aab_path.stat().st_size / (1024 * 1024)
    print(f"[Google] Uploading {aab_path.name} ({size_mb:.1f} MB)...")
    with aab_path.open("rb") as f:
        r_up = requests.post(
            f"{upload_base}/edits/{edit_id}/bundles?uploadType=media",
            headers={**headers, "Content-Type": "application/octet-stream"},
            data=f,
            timeout=600,
        )
    if not r_up.ok:
        raise RuntimeError(f"AAB upload failed ({r_up.status_code}): {r_up.text}")
    uploaded_code = r_up.json()["versionCode"]
    print(f"[Google] Uploaded bundle successfully! versionCode={uploaded_code}")

    # 3. Prepare localized release notes (Google Play max 500 chars per locale)
    def trim500(s: str) -> str:
        s = s.strip()
        return s if len(s) <= 500 else s[:497].rstrip() + "..."

    release_notes = []
    target_langs = existing_langs if existing_langs else ["ar", "en-US", "ur"]
    for lang in target_langs:
        lc = lang.lower()
        if lc.startswith("ar"):
            text = notes.get("google_ar") or notes.get("ar", "")
        elif lc.startswith("ur"):
            text = notes.get("google_ur") or notes.get("ur", "")
        else:
            text = notes.get("google_en") or notes.get("en", "")
        if text:
            release_notes.append({"language": lang, "text": trim500(text)})

    track_payload = {
        "track": track,
        "releases": [
            {
                "name": f"{uploaded_code} ({version_name})",
                "versionCodes": [str(uploaded_code)],
                "status": "completed",
                "releaseNotes": release_notes,
            }
        ],
    }
    r_put = requests.put(
        f"{base}/edits/{edit_id}/tracks/{track}",
        headers=headers,
        json=track_payload,
        timeout=30,
    )
    if not r_put.ok:
        raise RuntimeError(f"Update track failed ({r_put.status_code}): {r_put.text}")
    print(f"[Google] Updated '{track}' track with {len(release_notes)} release note locale(s).")

    # 4. Validate Edit
    r_val = requests.post(f"{base}/edits/{edit_id}:validate", headers=headers, timeout=60)
    if not r_val.ok:
        raise RuntimeError(f"Edit validation failed ({r_val.status_code}): {r_val.text}")
    print("[Google] Edit validated cleanly!")

    if dry_run:
        print("[Google] Dry-run enabled — skipping commit.")
        return

    # 5. Commit Edit
    r_com = requests.post(f"{base}/edits/{edit_id}:commit", headers=headers, timeout=60)
    if not r_com.ok:
        raise RuntimeError(f"Edit commit failed ({r_com.status_code}): {r_com.text}")
    print(f"[Google] SUCCESS! Release v{version_name} (code {uploaded_code}) committed to '{track}'!")


# =============================================================================
# APPLE APP STORE CONNECT API v1 + XCODEBUILD UPLOAD
# =============================================================================

def apple_generate_jwt(issuer_id: str, key_id: str, p8_path: Path) -> str:
    now = int(time.time())
    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    payload = {
        "iss": issuer_id,
        "iat": now,
        "exp": now + 1100,  # Apple max is 20 min
        "aud": "appstoreconnect-v1",
    }
    signing_input = f"{b64url(json.dumps(header, separators=(',', ':')).encode())}.{b64url(json.dumps(payload, separators=(',', ':')).encode())}".encode("ascii")
    private_key = serialization.load_pem_private_key(p8_path.read_bytes(), password=None)
    der_sig = private_key.sign(signing_input, ec.ECDSA(hashes.SHA256()))
    r_int, s_int = decode_dss_signature(der_sig)
    raw_sig = r_int.to_bytes(32, "big") + s_int.to_bytes(32, "big")
    return f"{signing_input.decode('ascii')}.{b64url(raw_sig)}"


class AppStoreClient:
    BASE = "https://api.appstoreconnect.apple.com/v1"

    def __init__(self, issuer_id: str, key_id: str, p8_path: Path):
        self.issuer_id = issuer_id
        self.key_id = key_id
        self.p8_path = p8_path
        self._token = None
        self._token_at = 0

    def _headers(self) -> dict:
        if not self._token or (time.time() - self._token_at) > 900:
            self._token = apple_generate_jwt(self.issuer_id, self.key_id, self.p8_path)
            self._token_at = time.time()
        return {
            "Authorization": f"Bearer {self._token}",
            "Content-Type": "application/json",
        }

    def request(self, method: str, path: str, **kwargs) -> dict:
        url = path if path.startswith("http") else f"{self.BASE}{path}"
        resp = requests.request(method, url, headers=self._headers(), timeout=45, **kwargs)
        if not resp.ok:
            raise RuntimeError(f"ASC {method} {path} failed ({resp.status_code}): {resp.text}")
        if resp.status_code == 204 or not resp.text.strip():
            return {}
        return resp.json()


def upload_ios_archive(cfg: dict, archive_path: Path) -> None:
    a_cfg = cfg["apple"]
    p8_path = SECRETS_DIR / a_cfg["p8_file"]
    export_plist = SECRETS_DIR / "ExportOptions.plist"
    export_dir = ROOT / "build" / "ios" / "ipa_upload"
    export_dir.mkdir(parents=True, exist_ok=True)

    cmd = [
        "xcodebuild",
        "-exportArchive",
        "-archivePath", str(archive_path),
        "-exportOptionsPlist", str(export_plist),
        "-exportPath", str(export_dir),
        "-allowProvisioningUpdates",
        "-authenticationKeyPath", str(p8_path),
        "-authenticationKeyID", a_cfg["key_id"],
        "-authenticationKeyIssuerID", a_cfg["issuer_id"],
    ]
    print("[Apple] Running xcodebuild -exportArchive (signing & uploading to App Store Connect)...")
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0:
        print(proc.stdout[-2500:])
        print(proc.stderr[-2500:], file=sys.stderr)
        raise RuntimeError(f"xcodebuild -exportArchive failed with exit code {proc.returncode}")
    print("[Apple] Archive uploaded to App Store Connect successfully!")


def publish_app_store(
    cfg: dict,
    version_name: str,
    build_number: int,
    notes: dict,
    archive_path: Path,
    skip_upload: bool = False,
    submit_for_review: bool = True,
    max_wait_seconds: int = 900,
) -> None:
    print(f"\n=== Apple App Store Connect: Publishing v{version_name} (Build {build_number}) ===")
    a_cfg = cfg["apple"]
    app_id = a_cfg["app_id"]
    p8_path = SECRETS_DIR / a_cfg["p8_file"]
    asc = AppStoreClient(a_cfg["issuer_id"], a_cfg["key_id"], p8_path)

    # Quick auth check first
    app_info = asc.request("GET", f"/apps/{app_id}")
    print(f"[Apple] Authenticated cleanly for app: {app_info['data']['attributes'].get('name')} ({app_id})")

    # 1. Check if build already exists on ASC; if not, upload archive
    existing_builds = asc.request(
        "GET",
        f"/builds?filter[app]={app_id}&filter[version]={build_number}&limit=5",
    ).get("data", [])

    if existing_builds:
        print(f"[Apple] Build {build_number} is already present on App Store Connect (state={existing_builds[0]['attributes'].get('processingState')}).")
    elif not skip_upload:
        if not archive_path.exists():
            raise FileNotFoundError(f"iOS archive not found: {archive_path}")
        upload_ios_archive(cfg, archive_path)
    else:
        print("[Apple] --skip-upload set; waiting for build to appear...")

    # 2. Ensure App Store Version for version_name exists in editable state
    versions = asc.request(
        "GET",
        f"/apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=10",
    ).get("data", [])
    target_version = None
    for v in versions:
        attrs = v["attributes"]
        if attrs.get("versionString") == version_name:
            target_version = v
            break

    if target_version is None:
        print(f"[Apple] Creating new iOS App Store Version {version_name}...")
        created = asc.request(
            "POST",
            "/appStoreVersions",
            json={
                "data": {
                    "type": "appStoreVersions",
                    "attributes": {
                        "platform": "IOS",
                        "versionString": version_name,
                        "releaseType": "AFTER_APPROVAL",
                    },
                    "relationships": {
                        "app": {"data": {"type": "apps", "id": app_id}}
                    },
                }
            },
        )
        target_version = created["data"]
        print(f"[Apple] Created version {version_name} (id={target_version['id']})")
    else:
        print(f"[Apple] Found existing version {version_name} (id={target_version['id']}, state={target_version['attributes'].get('appStoreState')})")

    version_id = target_version["id"]

    # 3. Update What's New across all active localizations on this version
    locs = asc.request(
        "GET", f"/appStoreVersions/{version_id}/appStoreVersionLocalizations"
    ).get("data", [])
    for loc in locs:
        loc_id = loc["id"]
        locale = loc["attributes"].get("locale", "")
        if locale.lower().startswith("ar"):
            whats_new = notes.get("apple_ar") or notes.get("ar", "")
        elif locale.lower().startswith("ur"):
            whats_new = notes.get("apple_ur") or notes.get("ur", "")
        else:
            whats_new = notes.get("apple_en") or notes.get("en", "")
        if whats_new:
            asc.request(
                "PATCH",
                f"/appStoreVersionLocalizations/{loc_id}",
                json={
                    "data": {
                        "type": "appStoreVersionLocalizations",
                        "id": loc_id,
                        "attributes": {"whatsNew": whats_new.strip()},
                    }
                },
            )
            print(f"[Apple] Updated What's New for locale '{locale}'.")

    # 4. Wait for Build to finish Apple processing (VALID)
    print(f"[Apple] Waiting for Build {build_number} to finish processing on App Store Connect...")
    deadline = time.time() + max_wait_seconds
    valid_build = None
    while time.time() < deadline:
        builds = asc.request(
            "GET",
            f"/builds?filter[app]={app_id}&filter[version]={build_number}&sort=-uploadedDate&limit=5",
        ).get("data", [])
        if builds:
            b = builds[0]
            state = b["attributes"].get("processingState")
            print(f"[Apple] Build {build_number} status: {state}")
            if state == "VALID":
                valid_build = b
                break
            if state in ("FAILED", "INVALID"):
                raise RuntimeError(f"Apple build processing failed with state={state}")
        else:
            print(f"[Apple] Build {build_number} not yet indexed by Apple...")
        time.sleep(20)

    if valid_build is None:
        raise TimeoutError(f"Timed out waiting for Apple to process Build {build_number}")

    build_id = valid_build["id"]

    # Ensure export compliance (usesNonExemptEncryption = False) is declared on the build
    if valid_build["attributes"].get("usesNonExemptEncryption") is None:
        print("[Apple] Setting usesNonExemptEncryption=false on build...")
        asc.request(
            "PATCH",
            f"/builds/{build_id}",
            json={
                "data": {
                    "type": "builds",
                    "id": build_id,
                    "attributes": {"usesNonExemptEncryption": False},
                }
            },
        )

    # 5. Attach Build to Version
    print(f"[Apple] Attaching Build {build_number} ({build_id}) to Version {version_name}...")
    asc.request(
        "PATCH",
        f"/appStoreVersions/{version_id}/relationships/build",
        json={"data": {"type": "builds", "id": build_id}},
    )
    print("[Apple] Build attached cleanly!")

    if not submit_for_review:
        print("[Apple] --no-submit set; version prepared and ready in App Store Connect.")
        return

    # 6. Submit for Apple Review via modern reviewSubmissions API
    print("[Apple] Creating Review Submission...")
    # Check if an UNRESOLVED_ISSUES or READY_FOR_REVIEW submission already exists
    existing_subs = asc.request(
        "GET",
        f"/apps/{app_id}/reviewSubmissions?filter[platform]=IOS&filter[state]=READY_FOR_REVIEW,UNRESOLVED_ISSUES",
    ).get("data", [])
    if existing_subs:
        sub_id = existing_subs[0]["id"]
        print(f"[Apple] Reusing open review submission: {sub_id}")
    else:
        sub = asc.request(
            "POST",
            "/reviewSubmissions",
            json={
                "data": {
                    "type": "reviewSubmissions",
                    "attributes": {"platform": "IOS"},
                    "relationships": {
                        "app": {"data": {"type": "apps", "id": app_id}}
                    },
                }
            },
        )
        sub_id = sub["data"]["id"]
        print(f"[Apple] Created review submission: {sub_id}")

    # Add version item to review submission (ignore 409 if already attached)
    try:
        asc.request(
            "POST",
            "/reviewSubmissionItems",
            json={
                "data": {
                    "type": "reviewSubmissionItems",
                    "relationships": {
                        "reviewSubmission": {
                            "data": {"type": "reviewSubmissions", "id": sub_id}
                        },
                        "appStoreVersion": {
                            "data": {"type": "appStoreVersions", "id": version_id}
                        },
                    },
                }
            },
        )
    except RuntimeError as e:
        if "409" not in str(e):
            raise

    # Submit!
    asc.request(
        "PATCH",
        f"/reviewSubmissions/{sub_id}",
        json={
            "data": {
                "type": "reviewSubmissions",
                "id": sub_id,
                "attributes": {"submitted": True},
            }
        },
    )
    print(f"[Apple] SUCCESS! iOS v{version_name} (Build {build_number}) submitted for App Store Review!")


def main():
    parser = argparse.ArgumentParser(description="Publish Khatma Mushaf to Google Play & App Store Connect")
    parser.add_argument("--google", action="store_true", help="Publish Android .aab to Google Play")
    parser.add_argument("--apple", action="store_true", help="Upload & submit iOS .xcarchive to App Store Connect")
    parser.add_argument("--notes-file", type=str, default=None, help="JSON file with localized release notes")
    parser.add_argument("--track", type=str, default="production", help="Google Play track (default: production)")
    parser.add_argument("--skip-upload", action="store_true", help="Skip xcodebuild upload if build is already uploaded")
    parser.add_argument("--no-submit", action="store_true", help="Prepare Apple version without final review submission")
    parser.add_argument("--dry-run", action="store_true", help="Validate Google edit without committing")
    args = parser.parse_args()

    if not args.google and not args.apple:
        parser.error("Specify at least one of --google or --apple")

    cfg = load_config()
    version_name, build_number = parse_pubspec_version()
    notes = load_notes(args.notes_file)

    if args.google:
        aab = ROOT / "build" / "app" / "outputs" / "bundle" / "release" / "app-release.aab"
        publish_google_play(
            cfg=cfg,
            version_name=version_name,
            build_number=build_number,
            notes=notes,
            aab_path=aab,
            track=args.track,
            dry_run=args.dry_run,
        )

    if args.apple:
        archive = ROOT / "build" / "ios" / "archive" / "Runner.xcarchive"
        publish_app_store(
            cfg=cfg,
            version_name=version_name,
            build_number=build_number,
            notes=notes,
            archive_path=archive,
            skip_upload=args.skip_upload,
            submit_for_review=not args.no_submit,
        )


if __name__ == "__main__":
    main()
