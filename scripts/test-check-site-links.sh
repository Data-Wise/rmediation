#!/bin/sh
# Fixture test for scripts/check-site-links.py: a clean site passes, and each
# planted defect (missing page, missing anchor, broken asset) fails the crawl;
# a ?query link and a percent-encoded anchor resolve; a truncated crawl is exit 2.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
crawler="$here/check-site-links.py"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

mk_site() {
  rm -rf "$tmp/site"
  mkdir -p "$tmp/site/articles" "$tmp/site/dev"
  cat > "$tmp/site/index.html" <<'EOF'
<html><body><a href="articles/a.html#sec">A</a> <a href="https://example.org/">ext</a>
<a href="articles/a.html?v=1#caf%C3%A9">query, encoded anchor</a>
<a href="dev/index.html">dev</a> <img src="logo.png"></body></html>
EOF
  printf 'png' > "$tmp/site/logo.png"
  cat > "$tmp/site/articles/a.html" <<'EOF'
<html><body><h2 id="sec">Sec</h2><h2 id="café">Café</h2><a href="../index.html">home</a> <a href="#sec">top</a></body></html>
EOF
  echo '<html><body><a href="gone.html">gone</a></body></html>' > "$tmp/site/dev/index.html"
}

fail=0
expect() { # expect <exit> <label> <args...>
  want=$1; label=$2; shift 2
  set +e; out=$(python3 "$crawler" "$@" 2>/dev/null); got=$?; set -e
  if [ "$got" -ne "$want" ]; then echo "FAIL $label: exit $got, want $want"; echo "$out"; fail=1; else echo "ok   $label"; fi
}

mk_site
expect 0 "clean site (dev/ excluded)" "$tmp/site" --exclude dev/
expect 1 "broken page under dev/ is found when not excluded" "$tmp/site"

mk_site; rm "$tmp/site/articles/a.html"
expect 1 "planted missing page" "$tmp/site" --exclude dev/

mk_site; sed 's/id="sec"/id="other"/' "$tmp/site/articles/a.html" > "$tmp/x" && mv "$tmp/x" "$tmp/site/articles/a.html"
expect 1 "planted missing anchor" "$tmp/site" --exclude dev/

mk_site; rm "$tmp/site/logo.png"
expect 1 "planted missing image" "$tmp/site" --exclude dev/

mk_site; sed 's/id="café"/id="other"/' "$tmp/site/articles/a.html" > "$tmp/x" && mv "$tmp/x" "$tmp/site/articles/a.html"
expect 1 "planted missing encoded anchor" "$tmp/site" --exclude dev/

mk_site
expect 2 "crawl cut short by --max-pages" "$tmp/site" --exclude dev/ --max-pages 1

expect 2 "unreadable base" "$tmp/nope"

[ "$fail" -eq 0 ] && echo "site link crawler: PASS" || { echo "site link crawler: FAIL"; exit 1; }
