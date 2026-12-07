# Homelens site (GitHub Pages)

Static sources for <https://homelensipcam-cmd.github.io/homelens/>.

- `content/` — the landing page and privacy policy markdown (+ screenshots).
- `static/` — CSS, icon, robots.txt, app-ads.txt.
- `render_site.py` — renders `content/` + `downloads.json` into `_site/`.
- `downloads.json` — Android (Google Play) and iOS (GitHub Release) links.
- `publish.sh` — one-click publish (below).

## Publish

Put a fresh unsigned IPA at `../release/homelens-unsigned.ipa`, then:

```bash
cd site
./publish.sh
```

The script uploads/replaces the IPA on the rolling `ios-unsigned-latest`
prerelease, re-renders the site, commits any `site/` changes, pushes `main`,
and waits for GitHub Pages (Actions artifact, `.github/workflows/pages.yml`).
It needs an authenticated `gh` (`gh auth login`) and Python with
`markdown-it-py` (`python3 -m pip install -r site/requirements.txt`).

Android is never uploaded: the page links to Google Play
(`com.homelens.ipcam`).
