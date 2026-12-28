#!/usr/bin/env bash
# Release publisher. Two modes, one script:
#
# Local (default): validate the staged packages in ../release/,
# commit them (Git LFS, see ../.gitattributes) tagged $TAG on main,
# push branch + tag, then watch the Release workflow
# (.github/workflows/release.yml) that the tag push triggers. The
# workflow checks out the tagged tree and runs this script in CI
# mode to create the versioned (non-prerelease) GitHub Release.
#
# CI (PUBLISH_CI=1, release.yml only): validate the tagged
# checkout's packages and create the Release with GITHUB_TOKEN,
# then verify every remote asset size and that /releases/latest
# lands on this tag. No git writes.
#
#   TAG=v0.2.408 ./publish.sh          (usually via ~/ipcam/publish_release.sh)
#   PUBLISH_CI=1 TAG=v0.2.408 ./publish.sh   (release.yml)
#
# TAG must be the Android versionName (v0.2.$BUILD_NUMBER from
# ~/ipcam/android/version.properties) with a v prefix; an existing
# release aborts instead of overwriting (delete it first to redo).
# Packages: ../release/homelens.apk + homelens-unsigned.ipa.
# The site needs no per-release push: both download buttons point
# at the constant .../releases/latest (site/downloads.json); the
# local mode still renders + link-checks the site before tagging.
# Optional env: REPO (default: from `gh`).
set -euo pipefail
cd "$(dirname "$0")"
SITE_DIR="$PWD"
ROOT="$(cd .. && pwd)"
cd "$ROOT"

log() { printf '[publish] %s\n' "$*"; }
die() { printf '[publish] ERROR: %s\n' "$*" >&2; exit 1; }

CI_MODE="${PUBLISH_CI:-0}"

command -v git >/dev/null 2>&1 || die "git not on PATH"
command -v gh >/dev/null 2>&1 || die "gh not on PATH (https://cli.github.com/)"
command -v python3 >/dev/null 2>&1 || die "python3 not on PATH"
command -v sha256sum >/dev/null 2>&1 || die "sha256sum not on PATH"
command -v curl >/dev/null 2>&1 || die "curl not on PATH"
if [[ "$CI_MODE" != "1" ]]; then
    python3 -c 'import markdown_it' >/dev/null 2>&1 \
        || die "markdown_it missing; run: python3 -m pip install -r site/requirements.txt"
fi

REPO="${REPO:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)}"
[[ "$REPO" == */* ]] || die "could not determine GitHub repo (got: $REPO)"
[[ -n "${TAG:-}" ]] || die "TAG required, e.g. TAG=v0.2.408 ./publish.sh"
[[ "$TAG" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "TAG must look like v<major>.<minor>.<patch> (got: $TAG)"
VERSION_NAME="${TAG#v}"
APK="$ROOT/release/homelens.apk"
IPA="$ROOT/release/homelens-unsigned.ipa"
APK_NAME="$(basename "$APK")"
IPA_NAME="$(basename "$IPA")"
[[ -f "$APK" ]] || die "$APK not found — stage the release APK in release/ first (see ~/ipcam/publish_release.sh)"
[[ -f "$IPA" ]] || die "$IPA not found — put the unsigned IPA in release/ first"

python3 - "$APK" <<'PY'
import sys, zipfile
from pathlib import Path

path = Path(sys.argv[1])
head = path.read_bytes()[:512]
if b"oid sha256" in head or head.startswith(b"version https://git-lfs"):
    sys.exit(f"publish: {path} is a Git LFS pointer — run `git lfs pull` first")
if not zipfile.is_zipfile(path):
    sys.exit(f"publish: {path} is not a valid ZIP/APK")
with zipfile.ZipFile(path) as zf:
    if "AndroidManifest.xml" not in zf.namelist():
        sys.exit(f"publish: {path} has no AndroidManifest.xml — not an Android package")
PY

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

APK_SIZE="$(stat -c%s "$APK")"
(( APK_SIZE > 1024 * 1024 )) || die "$APK is only $APK_SIZE bytes — truncated or wrong file"
APK_SHA256="$(sha256sum "$APK" | cut -d' ' -f1)"
log "APK: $APK_NAME ($APK_SIZE bytes, sha256=$APK_SHA256)"
IPA_SIZE="$(stat -c%s "$IPA")"
(( IPA_SIZE > 1024 * 1024 )) || die "$IPA is only $IPA_SIZE bytes — truncated or wrong file"
IPA_SHA256="$(sha256sum "$IPA" | cut -d' ' -f1)"
log "IPA: $IPA_NAME ($IPA_SIZE bytes, sha256=$IPA_SHA256)"

NOTES="$(mktemp)"
trap 'rm -f "$NOTES"' EXIT
cat >"$NOTES" <<EOF
Homelens $TAG (Android versionName $VERSION_NAME; the IPA carries its
own internal version).

- Android APK: $APK_NAME ($APK_SIZE bytes, SHA-256 $APK_SHA256)
- iOS IPA: $IPA_NAME ($IPA_SIZE bytes, SHA-256 $IPA_SHA256) — unsigned,
  for sideloading (SideStore, Sideloadly or ESign); not installable
  as-is, self-signing is required.
EOF

TITLE="Homelens $TAG"
RELEASE_URL="https://github.com/$REPO/releases/tag/$TAG"
LATEST_URL="https://github.com/$REPO/releases/latest"
if gh release view "$TAG" --repo "$REPO" >/dev/null 2>&1; then
    die "release $TAG already exists in $REPO — delete it first if you really mean to re-publish"
fi

verify_latest() {
    # /releases/latest must land on this tag's page; that is what pins
    # the site's download buttons to the version just published.
    local landed="" tries=0
    while (( tries < 6 )); do
        landed="$(curl -fsSL -o /dev/null -w '%{url_effective}' "$LATEST_URL" 2>/dev/null || true)"
        [[ "$landed" == "$RELEASE_URL" ]] && return 0
        tries=$((tries + 1))
        sleep 5
    done
    die "/releases/latest lands on $landed, want $RELEASE_URL"
}

if [[ "$CI_MODE" == "1" ]]; then
    log "creating release $TAG"
    gh release create "$TAG" "$APK" "$IPA" --repo "$REPO" --title "$TITLE" --notes-file "$NOTES"

    gh release view "$TAG" --repo "$REPO" --json assets \
        | APK_NAME="$APK_NAME" APK_SIZE="$APK_SIZE" IPA_NAME="$IPA_NAME" IPA_SIZE="$IPA_SIZE" \
          python3 -c '
import json, os, sys
assets = {a["name"]: a["size"] for a in json.load(sys.stdin)["assets"]}
for key in ("APK", "IPA"):
    want = int(os.environ[f"{key}_SIZE"])
    got = assets.get(os.environ[f"{key}_NAME"])
    if got != want:
        sys.exit(f"publish: {key} asset size mismatch (remote: {got}, local: {want})")
' || die "release asset size mismatch (see above)"
    log "release: $RELEASE_URL"

    verify_latest
    log "latest:  $LATEST_URL"
    log "apk:     https://github.com/$REPO/releases/download/$TAG/$APK_NAME"
    log "ipa:     https://github.com/$REPO/releases/download/$TAG/$IPA_NAME"
    log "done"
    exit 0
fi

# Local mode: point the site at /releases/latest (already the constant
# in downloads.json; drift is committed with the artifacts below),
# render + link-check, then commit + tag + push and let the Release
# workflow create the actual release from the tagged tree.
python3 - "$SITE_DIR/downloads.json" "$LATEST_URL" <<'PY'
import json, pathlib, sys

path = pathlib.Path(sys.argv[1])
config = json.loads(path.read_text(encoding="utf-8"))
changed = False
for key in ("android_url", "ios_url"):
    if config.get(key) != sys.argv[2]:
        config[key] = sys.argv[2]
        changed = True
if changed:
    path.write_text(json.dumps(config, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
PY

python3 site/render_site.py --out site/_site --downloads site/downloads.json
# Both buttons share the constant /releases/latest URL; require both
# rendered buttons, so dropping either one fails the publish.
grep -Fq "<a class=\"button button-primary\" href=\"$LATEST_URL\">Android" site/_site/index.html \
    || die "rendered index.html is missing the Android release link"
grep -Fq "<a class=\"button\" href=\"$LATEST_URL\">iOS" site/_site/index.html \
    || die "rendered index.html is missing the iOS release link"
if grep -Rqs "downloads.ipcam.dpdns.org" site/_site; then
    die "rendered site still contains a Cloudflare downloads URL"
fi
if grep -Fqs 'href="/privacy.html"' site/_site/index.html site/_site/privacy.html; then
    die "rendered site contains a root-absolute privacy link (breaks the Pages subpath)"
fi
log "rendered site/_site OK"

# Only this version's APK stays in release/: the tag preserves its
# tree, older APKs are just LFS storage in every clone.
for old in "$ROOT"/release/homelens*.apk; do
    [[ -e "$old" ]] || continue
    [[ "$old" == "$APK" ]] || { log "drop stale $old"; rm -f "$old"; }
done

if ! git diff --cached --quiet; then
    die "git index already has staged changes; commit or unstage them first"
fi
if [[ -n "$(git status --porcelain -- .github/workflows/release.yml site/publish.sh)" ]]; then
    die "release workflow/publish.sh changes are uncommitted; commit them first (the tag must carry both)"
fi
git add -A release/ site/downloads.json
git diff --cached --stat
if ! git diff --cached --quiet; then
    git commit -m "release: $TAG artifacts"
fi
BRANCH="$(git branch --show-current)"
[[ "$BRANCH" == "main" ]] || die "publish only from main (currently: $BRANCH)"
# Resume after an interrupted push (e.g. SSH drop while LFS objects
# were uploading): if the tag already exists locally at HEAD, the
# commit+tag from the failed run are intact -- skip re-tagging and
# just (re)push; pushing an already-pushed ref is a no-op. A tag at
# any other commit is a genuine re-tag ambiguity: still refuse.
if git rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
    [[ "$(git rev-parse "$TAG^{commit}")" == "$(git rev-parse HEAD)" ]] \
        || die "tag $TAG already exists locally at a different commit — delete it first if you really mean to re-tag"
    log "tag $TAG exists locally at HEAD (interrupted previous run?) — resuming push"
else
    git tag "$TAG"
fi
log "pushing main + tag $TAG (Release workflow creates the release)"
export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o ServerAliveInterval=15 -o ServerAliveCountMax=3}"
push_retry() {
    local attempt=1
    until git push origin "$@"; do
        (( attempt >= 3 )) \
            && die "git push origin $* failed after $attempt attempts; rerun publish.sh to resume (commit+tag are kept)"
        log "git push origin $* failed (attempt $attempt/3), retrying in 10s..."
        attempt=$((attempt + 1))
        sleep 10
    done
}
push_retry main
push_retry "$TAG"

RUN_ID=""
HEAD_SHA="$(git rev-parse HEAD)"
for _ in 1 2 3 4 5 6 7 8 9 10; do
    RUN_ID="$(gh run list --repo "$REPO" --workflow release.yml --branch "$TAG" --limit 10 \
        --json databaseId,headSha | HEAD_SHA="$HEAD_SHA" python3 -c 'import json, os, sys; sha = os.environ["HEAD_SHA"]; print(next((str(r["databaseId"]) for r in json.load(sys.stdin) if r["headSha"] == sha), ""))')"
    [[ -n "$RUN_ID" ]] && break
    sleep 3
done
if [[ -z "$RUN_ID" ]]; then
    RUN_URL="$(gh workflow run release.yml --repo "$REPO" --ref "$TAG")"
    RUN_ID="$(printf '%s\n' "$RUN_URL" | grep -oE '[0-9]+$' | tail -1)"
fi
[[ "$RUN_ID" =~ ^[0-9]+$ ]] || die "could not find the Release workflow run"
log "watching Release run $RUN_ID"
gh run watch "$RUN_ID" --repo "$REPO" --exit-status

verify_latest
log "site:    https://homelens.ipcam.dpdns.org/"
log "release: $RELEASE_URL"
log "latest:  $LATEST_URL"
log "apk:     https://github.com/$REPO/releases/download/$TAG/$APK_NAME"
log "ipa:     https://github.com/$REPO/releases/download/$TAG/$IPA_NAME"
log "done"
