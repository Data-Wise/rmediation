#!/usr/bin/env python3
"""Crawl a pkgdown site and report broken internal links and anchors.

Usage:
    python3 scripts/check-site-links.py BASE [--exclude PREFIX ...] [--max-pages N]

BASE is a URL (https://data-wise.github.io/rmediation/) or a local directory (docs).
Every HTML page reachable from BASE/index.html inside BASE is fetched; each link
that stays inside BASE must resolve (HTTP 200, or an existing file), and each
`#fragment` on such a link must match an id or name on the target page. Links
outside BASE are not checked: the crawl answers "does the site we publish hang
together", not "is the internet up".

Exit status: 0 when every internal link resolves, 1 when any is broken (one
line per broken link on stdout), 2 on a usage error, an unreachable BASE, or a
crawl cut short by --max-pages (an unchecked page is not a passing page).
Standard library only, so it runs on a bare CI runner.
"""
import argparse
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from collections import deque
from html.parser import HTMLParser


class _Page(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.links = []
        self.ids = set()

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        for key in ("id", "name"):
            if a.get(key):
                self.ids.add(a[key])
        if tag in ("a", "area"):
            ref = a.get("href")
        elif tag == "link" and a.get("rel") in ("stylesheet", "icon"):
            ref = a.get("href")
        elif tag in ("img", "script", "iframe"):
            ref = a.get("src")
        else:
            ref = None
        if ref:
            self.links.append((tag, ref))


class Fetcher:
    """Read pages either over HTTP or from a local directory, keyed by URL path."""

    def __init__(self, base):
        self.local = os.path.isdir(base)
        if self.local:
            self.root = os.path.abspath(base)
            self.base = "file:///site/"
        else:
            self.base = base if base.endswith("/") else base + "/"

    def get(self, url):
        """Return (ok, html_or_None, final_url). html is returned only for HTML pages."""
        if self.local:
            rel = urllib.parse.unquote(urllib.parse.urlsplit(url[len(self.base):]).path)
            path = os.path.join(self.root, rel)
            if rel == "" or rel.endswith("/"):
                path = os.path.join(path, "index.html")
            if not os.path.isfile(path):
                return False, None, url
            if path.endswith(".html"):
                with open(path, encoding="utf-8", errors="replace") as f:
                    return True, f.read(), url
            return True, None, url
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "site-link-check"})
            with urllib.request.urlopen(req, timeout=30) as r:
                if r.status != 200:
                    return False, None, url
                ctype = r.headers.get("Content-Type", "")
                body = r.read().decode("utf-8", "replace") if "html" in ctype else None
                return True, body, r.geturl()
        except (urllib.error.URLError, TimeoutError, ValueError):
            return False, None, url


def crawl(base, exclude=(), max_pages=5000):
    f = Fetcher(base)
    start = f.base + "index.html"
    ok, html, final = f.get(start)
    if not ok or html is None:
        print(f"cannot read {start}", file=sys.stderr)
        return None
    pages = {}          # url -> parsed page (HTML only)
    status = {}         # url -> bool
    sources = {}        # url -> list of (page, ref) that point to it
    status[start] = True
    queue = deque([(start, html, final)])
    while queue and len(pages) < max_pages:
        url, html, final = queue.popleft()
        p = _Page()
        p.feed(html)
        pages[url] = p
        for _tag, ref in p.links:
            if ref.startswith(("mailto:", "javascript:", "data:", "tel:")):
                continue
            # resolve against the URL the page was served from (after redirects)
            target = urllib.parse.urljoin(final, ref)
            bare, frag = urllib.parse.urldefrag(target)
            frag = urllib.parse.unquote(frag)
            if not bare.startswith(f.base):
                continue
            rel = bare[len(f.base):]
            if any(rel.startswith(x) for x in exclude):
                continue
            if bare.endswith("/"):
                bare += "index.html"
            sources.setdefault(bare, []).append((url, ref, frag))
            if bare in status:
                continue
            good, body, served = f.get(bare)
            status[bare] = good
            if good and body is not None:
                queue.append((bare, body, served))
    broken = []
    for target, refs in sorted(sources.items()):
        for page, ref, frag in refs:
            short = page[len(f.base):] or "index.html"
            if not status.get(target):
                broken.append(f"{short}: {ref} -> missing page")
            elif frag and target in pages and frag not in pages[target].ids:
                broken.append(f"{short}: {ref} -> missing anchor #{frag}")
    return sorted(set(broken)), len(pages), len(queue)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("base")
    ap.add_argument("--exclude", action="append", default=[], help="path prefix inside BASE to skip (repeatable)")
    ap.add_argument("--max-pages", type=int, default=5000)
    a = ap.parse_args(argv)
    if not os.path.isdir(a.base) and not a.base.startswith(("http://", "https://")):
        print(f"BASE must be a directory or an http(s) URL: {a.base}", file=sys.stderr)
        return 2
    res = crawl(a.base, a.exclude, a.max_pages)
    if res is None:
        return 2
    broken, n, left = res
    for line in broken:
        print(line)
    print(f"checked {n} pages under {a.base}: {len(broken)} broken link(s)", file=sys.stderr)
    if broken:
        return 1
    if left:
        print(f"crawl stopped at --max-pages {a.max_pages} with {left} page(s) unchecked", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
