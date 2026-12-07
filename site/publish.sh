#!/usr/bin/env bash
# One-click publish: upload the unsigned iOS IPA to a GitHub Release, render
# the site, then deploy it with GitHub Pages (Actions artifact).
#
#   cd ~/homelens/site && ./publish.sh
#
# Source package: ../release/homelens-unsigned.ipa (put a fresh unsigned IPA
# there first). Android is not uploaded — the page links to Google Play.
# Optional env: TAG (default ios-unsigned-latest), REPO (default: from `gh`).
set -euo pipefail
cd "$(dirname "$0")"
SITE_DIR="$PWD"
ROOT="$(cd .. && pwd)"
cd "$ROOT"

log() { printf '[publish] %s\n' "$*"; }
die() { printf '[publish] ERROR: %s\n' "$*" >&2; exit 1; }

command -v git >/dev/null 2>&1 || die "git not on PATH"
command -v gh >/dev/null 2>&1 || die "gh not on PATH (https://cli.github.com/)"
command -v python3 >/dev/null 2>&1 || die "python3 not on PATH"
command -v sha256sum >/dev/null 2>&1 || die "sha256sum not on PATH"
command -v curl >/dev/null 2>&1 || die "curl not on PATH"
python3 -c 'import markdown_it' >/dev/null 2>&1 \
    || die "markdown_it missing; run: python3 -m pip install -r site/requirements.txt"

REPO="${REPO:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)}"
[[ "$REPO" == */* ]] || die "could not determine GitHub repo (got: $REPO)"
TAG="${TAG:-ios-unsigned-latest}"
IPA="$ROOT/release/homelens-unsigned.ipa"
ASSET_NAME="$(basename "$IPA")"
[[ -f "$IPA" ]] || die "$IPA not found — put the unsigned IPA in release/ first"

python3 - "$IPA" <<'PY'
import sys, zipfile
from pathlib import Path

path = Path(sys.argv[1])
head = path.read_bytes()[:512]
if b"oid sha256" in head or head.startswith(b"version https://git-lfs"):
    sys.exit(f"publish: {path} is a Git LFS pointer — run `git lfs pull` first")
if not zipfile.is_zipfile(path):
    sys.exit(f"publish: {path} is not a valid ZIP/IPA")
with zipfile.ZipFile(path) as zf:
    if not any(n.startswith("Payload/") and n.endswith(".app/Info.plist") for n in zf.namelist()):
        sys.exit(f"publish: {path} has no Payload/*.app/Info.plist — not an iOS app bundle")
PY

SIZE="$(stat -c%s "$IPA")"
(( SIZE > 1024 * 1024 )) || die "$IPA is only $SIZE bytes — truncated or wrong file"
SHA256="$(sha256sum "$IPA" | cut -d' ' -f1)"
log "IPA: $ASSET_NAME ($SIZE bytes, sha256=$SHA256)"

NOTES="$(mktemp)"
LIVE="$(mktemp)"
trap 'rm -f "$NOTES" "$LIVE"' EXIT
cat >"$NOTES" <<EOF
Unsigned Homelens IPA for sideloading (SideStore, Sideloadly or ESign).
Not installable as-is — self-signing is required.

- Asset: $ASSET_NAME
- Size: $SIZE bytes
- SHA-256: $SHA256
EOF

TITLE="Homelens iOS unsigned (latest)"
if gh release view "$TAG" --repo "$REPO" >/dev/null 2>&1; then
    log "updating release $TAG"
    gh release edit "$TAG" --repo "$REPO" --prerelease --title "$TITLE" --notes-file "$NOTES"
    gh release upload "$TAG" "$IPA" --repo "$REPO" --clobber
else
    log "creating release $TAG"
    gh release create "$TAG" "$IPA" --repo "$REPO" --prerelease --title "$TITLE" --notes-file "$NOTES"
fi

ASSET_URL="https://github.com/$REPO/releases/download/$TAG/$ASSET_NAME"
REMOTE_SIZE="$(gh release view "$TAG" --repo "$REPO" --json assets | ASSET_NAME="$ASSET_NAME" python3 -c 'import json, os, sys; assets = json.load(sys.stdin)["assets"]; print(next(a["size"] for a in assets if a["name"] == os.environ["ASSET_NAME"]))')"
[[ "$REMOTE_SIZE" == "$SIZE" ]] || die "release asset size mismatch (remote: $REMOTE_SIZE, local: $SIZE)"
log "release asset: $ASSET_URL"

python3 - "$SITE_DIR/downloads.json" "$ASSET_URL" <<'PY'
import json, pathlib, sys

path = pathlib.Path(sys.argv[1])
config = json.loads(path.read_text(encoding="utf-8"))
if config.get("ios_url") != sys.argv[2]:
    config["ios_url"] = sys.argv[2]
    path.write_text(json.dumps(config, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
PY

python3 site/render_site.py --out site/_site --downloads site/downloads.json
grep -Fq "https://play.google.com/store/apps/details?id=com.homelens.ipcam" site/_site/index.html \
    || die "rendered index.html is missing the Google Play link"
grep -Fq "$ASSET_URL" site/_site/index.html \
    || die "rendered index.html is missing the iOS release link"
if grep -Rqs "downloads.ipcam.dpdns.org" site/_site; then
    die "rendered site still contains a Cloudflare downloads URL"
fi
if grep -Fqs 'href="/privacy.html"' site/_site/index.html site/_site/privacy.html; then
    die "rendered site contains a root-absolute privacy link (breaks the Pages subpath)"
fi
log "rendered site/_site OK"

if ! git diff --cached --quiet; then
    die "git index already has staged changes; commit or unstage them first"
fi
PUSHED_COMMIT=0
if [[ -n "$(git status --porcelain -- site .github/workflows/pages.yml)" ]]; then
    git add site .github/workflows/pages.yml
    git diff --cached --stat
    git commit -m "site: publish GitHub Pages downloads"
    PUSHED_COMMIT=1
fi
BRANCH="$(git branch --show-current)"
[[ "$BRANCH" == "main" ]] || die "publish only from main (currently: $BRANCH)"
git push origin main

RUN_ID=""
if [[ "$PUSHED_COMMIT" == "1" ]]; then
    HEAD_SHA="$(git rev-parse HEAD)"
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        RUN_ID="$(gh run list --repo "$REPO" --workflow pages.yml --branch main --limit 10 \
            --json databaseId,headSha | HEAD_SHA="$HEAD_SHA" python3 -c 'import json, os, sys; sha = os.environ["HEAD_SHA"]; print(next((str(r["databaseId"]) for r in json.load(sys.stdin) if r["headSha"] == sha), ""))')"
        [[ -n "$RUN_ID" ]] && break
        sleep 3
    done
fi
if [[ -z "$RUN_ID" ]]; then
    RUN_URL="$(gh workflow run pages.yml --repo "$REPO" --ref main)"
    RUN_ID="$(printf '%s\n' "$RUN_URL" | grep -oE '[0-9]+$' | tail -1)"
fi
[[ "$RUN_ID" =~ ^[0-9]+$ ]] || die "could not find the Pages workflow run"
log "watching Pages run $RUN_ID"
gh run watch "$RUN_ID" --repo "$REPO" --exit-status

OWNER="${REPO%%/*}"
NAME="${REPO#*/}"
PAGE_URL="https://${OWNER}.github.io/${NAME}/"
for _ in 1 2 3 4 5 6; do
    if curl -fsSL "$PAGE_URL" -o "$LIVE" && grep -Fq "$ASSET_URL" "$LIVE"; then
        log "site:    $PAGE_URL"
        log "release: https://github.com/$REPO/releases/tag/$TAG"
        log "ipa:     $ASSET_URL"
        log "done"
        exit 0
    fi
    sleep 5
done
die "Pages workflow passed but $PAGE_URL does not serve the new download link yet"
