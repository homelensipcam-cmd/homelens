# Homelens site (GitHub Pages)

Static sources for <https://homelens.ipcam.dpdns.org/> (GitHub Pages custom
domain; the `homelensipcam-cmd.github.io/homelens/` URL redirects here).

- `content/` — the landing page and privacy policy markdown (+ screenshots).
  `content/privacy.md` is synced verbatim from the ipcam repo's `docs/privacy.md`
  (the authoring source) — re-sync on every policy change before publishing;
  last synced 2026-12-13.
- `static/` — CSS, icon, robots.txt, app-ads.txt.
- `render_site.py` — renders `content/` + `downloads.json` into `_site/`.
- `downloads.json` — Android (Google Play) and iOS (GitHub Release) links.
- `publish.sh` — one-click publish (below).

## Publish

Normal path: one-click from the ipcam repo root — builds the bumped
Android APK and the unsigned iOS IPA (xtool), stages both into
`../release/`, then runs this script:

```bash
cd ~/ipcam && ./publish_release.sh
```

Manual equivalent: put `homelens.apk` and a fresh unsigned
IPA (`homelens-unsigned.ipa`) in `../release/`, then:

```bash
cd site
TAG=v0.2.408 ./publish.sh
```

The script creates a new versioned (non-prerelease) GitHub Release
tagged with the Android version (`v<versionName>`) carrying both
assets — an existing tag aborts instead of overwriting — then
re-renders the site, commits any `site/` changes, pushes `main`, and
waits for GitHub Pages (Actions artifact, `.github/workflows/pages.yml`).
It needs an authenticated `gh` (`gh auth login`) and Python with
`markdown-it-py` (`python3 -m pip install -r site/requirements.txt`).

The page's Android button stays on Google Play (`com.homelens.ipcam`);
the iOS button points at `.../releases/latest`, which always lands on
the newest versioned release (APK + unsigned IPA assets there).
