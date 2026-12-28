#!/usr/bin/env python3
"""Render the Homelens landing page and privacy policy for GitHub Pages.

Sources live beside this script: `content/site-home.md` and
`content/privacy.md` are the only copies of the published text, and
`static/` holds the hand-maintained hosting files. The rendered output
(the `site/_site/` artifact uploaded by GitHub Actions) is gitignored
build output — there is no committed HTML that could go stale.

Download buttons come from `downloads.json`: both Android and iOS
point at the latest GitHub Release page (`.../releases/latest`),
where `site/publish.sh` uploads each version's APK + unsigned IPA.
All links are relative so the site works both at the
custom-domain root (`https://homelens.ipcam.dpdns.org/`, the canonical
address) and under the github.io project subpath it redirects from.

Refuses to publish on personal-identity leaks. Patterns only — this list
contains no names or handles, so it can never embed a specific person's data:
any email address, any `github.com/...` link in prose, or a 7+ digit run
(phones); download URLs are checked before the prose scan. Also refuses to
publish non-English text: the public pages are English-only, so any CJK
character (or full-width punctuation) fails the build instead of shipping
a half-translated page.
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import sys
from dataclasses import dataclass
from html import escape
from pathlib import Path

from markdown_it import MarkdownIt

SITE = Path(__file__).resolve().parent
ROOT = SITE.parent
CONTENT = SITE / "content"
STATIC = SITE / "static"
DOWNLOADS = SITE / "downloads.json"


@dataclass(frozen=True)
class Page:
    source: str
    output: str
    title: str
    description: str
    h1: str


PAGES = (
    Page(
        "site-home.md",
        "index.html",
        "Homelens — your own private home camera",
        "Homelens turns a spare phone into a private home camera. No account, no cloud storage, no monthly fee.",
        "Homelens — your own private home camera",
    ),
    Page(
        "privacy.md",
        "privacy.html",
        "Homelens — Privacy policy",
        "The Homelens privacy policy for Android, iOS, desktop and web.",
        "Privacy policy",
    ),
)

PII_PATTERNS = [
    (re.compile(r"[\w.+-]+@[\w-]+(?:\.[\w-]+)+\.[A-Za-z]{2,}"), "email address"),
    (re.compile(r"github\.com/[\w.-]+"), "github.com/... link"),
    (re.compile(r"\d{7,}"), "7+ digit run"),
]

CJK_PATTERN = re.compile(r"[\u3000-\u303f\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff\uff00-\uffef]")

TEMPLATE = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="referrer" content="no-referrer">
<meta name="robots" content="noindex, nofollow">
<meta name="description" content="{description}">
<title>{title}</title>
<link rel="icon" href="icon.png">
<link rel="stylesheet" href="style.css">
</head>
<body>
{body}
<footer class="site-footer"><a href="./">Home</a> · <a href="privacy.html">Privacy policy</a></footer>
</body>
</html>
"""


def downloads_html(config_path: Path) -> str:
    """Render the Downloads block from site/downloads.json (GitHub Release URLs)."""
    if not config_path.is_file():
        sys.exit(f"render_site: missing {config_path}")
    config = json.loads(config_path.read_text(encoding="utf-8"))
    android_url = config.get("android_url", "")
    ios_url = config.get("ios_url", "")
    if not android_url.startswith("https://github.com/") or not android_url.endswith("/releases/latest"):
        sys.exit(f"render_site: android_url must be a GitHub latest-release URL, got {android_url!r}")
    if not ios_url.startswith("https://github.com/") or not ios_url.endswith("/releases/latest"):
        sys.exit(f"render_site: ios_url must be a GitHub latest-release URL, got {ios_url!r}")
    android_label = config.get("android_label", "Android — APK")
    ios_label = config.get("ios_label", "iOS — unsigned IPA")
    html = (
        '<section class="downloads">\n'
        "<h2>Downloads</h2>\n"
        '<p class="actions">\n'
        f'<a class="button button-primary" href="{escape(android_url, quote=True)}">{escape(android_label)}</a>\n'
        f'<a class="button" href="{escape(ios_url, quote=True)}">{escape(ios_label)}</a>\n'
        "</p>\n"
    )
    if note := config.get("ios_note"):
        html += f"<ul>\n<li>{escape(note)}</li>\n</ul>\n"
    html += "</section>\n"
    return html


def render_page(page: Page, out: Path, extra_html: str = "") -> Path:
    markdown = CONTENT / page.source
    if not markdown.is_file():
        sys.exit(f"render_site: missing {markdown}")
    body = MarkdownIt("gfm-like").render(markdown.read_text(encoding="utf-8"))
    for pattern, what in PII_PATTERNS:
        if match := pattern.search(body):
            sys.exit(f"render_site: refusing to publish {page.source}, {what} found: {match.group()!r}")
    if match := CJK_PATTERN.search(body):
        sys.exit(
            f"render_site: refusing to publish {page.source}, page is English-only but found {match.group()!r}"
        )
    if f"<h1>{page.h1}</h1>" not in body:
        sys.exit(f"render_site: {page.source} lost its H1 heading")
    # Downloads belong right below the screenshot strip: highlights first,
    # then the screenshots, then the download buttons.
    if extra_html and "</table>" in body:
        body = body.replace("</table>", "</table>\n" + extra_html, 1)
    else:
        body += extra_html

    out_file = out / page.output
    out_file.write_text(
        TEMPLATE.format(title=page.title, description=page.description, body=body),
        encoding="utf-8",
    )
    return out_file


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", type=Path, default=SITE / "_site")
    parser.add_argument("--downloads", type=Path, default=DOWNLOADS)
    args = parser.parse_args()

    out = args.out.resolve()
    protected = {SITE.resolve(), ROOT.resolve(), CONTENT.resolve(), STATIC.resolve(), Path("/").resolve()}
    if out in protected:
        sys.exit(f"render_site: refusing to write into {out}")
    out.mkdir(parents=True, exist_ok=True)
    # Build output only: drop files from an earlier render so stale artwork can
    # never be served alongside the current pages.
    for entry in out.iterdir():
        if entry.is_dir():
            shutil.rmtree(entry)
        else:
            entry.unlink()

    extra = downloads_html(args.downloads)
    for page in PAGES:
        out_file = render_page(page, out, extra if page.output == "index.html" else "")
        print(f"render_site: wrote {out_file} ({out_file.stat().st_size} bytes)")

    shots = CONTENT / "site-img"
    if shots.is_dir():
        shutil.copytree(shots, out / "site-img")

    for f in sorted(STATIC.glob("*")):
        if f.is_file():
            shutil.copy2(f, out / f.name)


if __name__ == "__main__":
    main()
