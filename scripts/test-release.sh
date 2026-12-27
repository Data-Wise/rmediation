#!/bin/sh
# Test for scripts/release.sh with a throwaway repository and stand-ins for gh, curl and the link checker: nothing
# is tagged or published without --yes, with a workflow that is not green, stale documents, a tag elsewhere or
# notes for another version; --yes does each step once; a publish that was cut short can be run again.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@localhost GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@localhost
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE 2>/dev/null || true
mkdir "$tmp/bin" "$tmp/state"
cat > "$tmp/bin/gh" <<'STUB'
#!/bin/sh
# RED names a workflow and its state. $STATE/release holds the tag of the published release.
echo "gh $*" >> "$STATE/log"
[ "${GH_REPO:-}" = Data-Wise/rmediation ] || { echo "stub gh: wrong repository: ${GH_REPO:-}" >&2; exit 98; }
case "$*" in
  "run list --workflow "*)
    case "$*" in *"--commit $SHA "*) ;; *) echo "not started"; exit 0 ;; esac
    # MOVE: main gets a commit after the first look at the last workflow. LATE: a workflow turns red after that look.
    [ "$4" = issue-84-gate.yaml ] && [ -n "$MOVE" ] && git push -q -f origin "$MOVE:refs/heads/main"
    [ -n "$LATE" ] && [ "$(grep -c "workflow $4 " "$STATE/log")" -gt 1 ] && RED=$LATE
    case "$RED" in "$4 "*) echo "${RED#* }" ;; *) echo success ;; esac ;;
  "release view --json"*) if [ -f "$STATE/release" ]; then cat "$STATE/release"; else echo v1.0.0; fi ;;
  "release view "*) [ -f "$STATE/release" ] && [ "$(cat "$STATE/release")" = "$3" ] ;;
  "release create "*) [ -z "${NO_CREATE:-}" ] || exit 1; echo "$3" > "$STATE/release" ;;
  *) echo "stub gh: unexpected: $*" >&2; exit 99 ;;
esac
STUB
cat > "$tmp/bin/curl" <<'STUB'
#!/bin/sh
# The site shows $SITE_VERSION on every page.
while [ $# -gt 0 ]; do [ "$1" = -o ] && out=$2; shift; done
echo "RMediation $SITE_VERSION rmediation@v$SITE_VERSION" > "$out"
STUB
chmod +x "$tmp/bin/gh" "$tmp/bin/curl"
export STATE="$tmp/state" RELEASE_PAUSE=0 RELEASE_WAIT=0

mkdir "$tmp/Data-Wise"
origin=$tmp/Data-Wise/rmediation.git
git init -q --bare "$origin"
git init -q "$tmp/repo"
cd "$tmp/repo"
git remote add origin "$origin"
mkdir scripts R vignettes
cp "$here/release.sh" "$here/check-release-docs.py" scripts/
sed -i.bak '/^    "ProductNormal2"/d; /^    "p_prod3"/d' scripts/check-release-docs.py && rm scripts/check-release-docs.py.bak
echo 'print("checked 1 pages: 0 broken link(s)")' > scripts/check-site-links.py
printf 'Package: RMediation\nVersion: 1.1.0\n' > DESCRIPTION
printf '# RMediation 1.1.0 (2027-01-01)\n' > NEWS.md
printf 'version: 1.1.0\n' > CITATION.cff
cat > README.md <<'README'
### From GitHub (release 1.1.0)
`f()`
pak::pak("data-wise/rmediation@v1.1.0")
remotes::install_github("data-wise/rmediation", ref = "v1.1.0")
README
printf 'export(f)\n' > NAMESPACE
git add -A && git commit -q -m one && git push -q origin HEAD:refs/heads/main
first=$(git rev-parse HEAD)
# What the stand-ins read. `NAME=value run ...` keeps NAME in some shells after the call, so run() sets them back.
defaults() { RED=""; SITE_VERSION=1.1.0; NO_CREATE=""; MOVE=""; LATE=""; GH_REPO=other/repo; SHA=$first; export RED SITE_VERSION NO_CREATE MOVE LATE GH_REPO SHA; }
defaults
echo "RMediation 1.1.0" > "$tmp/notes"
echo "RMediation 1.0.0" > "$tmp/old-notes"

fail=0
run() { # run <exit> <text in the output> <label> <args...>
  want=$1; text=$2; label=$3; shift 3
  : > "$STATE/log"
  set +e
  out=$(PATH="$tmp/bin:$PATH" sh scripts/release.sh "$@" 2>&1); got=$?
  set -e
  if [ "$got" = "$want" ] && printf '%s' "$out" | grep -qF -- "$text"; then echo "ok   $label"; else
    echo "FAIL $label: exit $got, want $want, with: $text"; printf '%s\n' "$out"; fail=1
  fi
  defaults
}
tags() { git ls-remote origin 'refs/tags/*' | grep -c '{}' || true; }
clean() { # nothing was tagged or published
  if [ "$(tags)" = 0 ] && [ ! -f "$STATE/release" ] && ! grep -q "release create" "$STATE/log" && [ -z "$(git tag)" ]; then
    echo "ok     and nothing was tagged or published"; else echo "FAIL   something was tagged or published"; fail=1; fi
}

run 2 "Usage" "no command"
run 2 "Usage" "an unknown option" status --force
run 2 "Usage" "--yes without publish" status --yes
run 2 "Usage" "publish without notes" publish --yes
run 0 "release: ready" "everything is ready" status; clean
run 0 "nothing was tagged" "publish without --yes" publish --notes "$tmp/notes"; clean
run 2 "does not name 1.1.0" "notes of another release" publish --notes "$tmp/old-notes" --yes; clean
run 2 "missing or empty" "notes that are not there" publish --notes "$tmp/none" --yes; clean
for wf in R-CMD-check test-coverage lint pkgdown semfit-mbco issue-84-gate; do
  RED="$wf.yaml failure" run 1 "FAIL  $wf.yaml: failure" "$wf failed" publish --notes "$tmp/notes" --yes; clean
done
RED="test-coverage.yaml in_progress" run 1 "test-coverage.yaml: in_progress" "a workflow that still runs" publish --notes "$tmp/notes" --yes; clean
SHA=other run 1 "lint.yaml: not started" "runs of another commit do not count" publish --notes "$tmp/notes" --yes; clean

RED="lint.yaml failure" run 1 "release: not ready" "status with a red workflow" status
LATE="lint.yaml failure" run 1 "something changed" "a workflow that turns red during the checks" publish --notes "$tmp/notes" --yes; clean
later=$(git commit-tree -p "$first" -m later "$first^{tree}")
MOVE=$later run 1 "main moved" "main that moves during the checks" publish --notes "$tmp/notes" --yes; clean
git push -q -f origin "$first:refs/heads/main"
git remote set-url --push origin "$tmp/elsewhere.git"
run 2 "not Data-Wise/rmediation" "a push address of another repository" publish --notes "$tmp/notes" --yes
git remote set-url --push origin https://gitlab.com/Data-Wise/rmediation.git
run 2 "not Data-Wise/rmediation" "the same name on another host" publish --notes "$tmp/notes" --yes
git remote set-url --push origin "$tmp/elsewhere.git"
git remote set-url --delete --push origin "$tmp/elsewhere.git"; clean

# The working tree does not count, only main on GitHub does.
printf 'version: 9.9.9\n' > CITATION.cff
run 0 "release: ready" "a change that is only in the working tree" status
git commit -q -am stale && git push -q origin HEAD:refs/heads/main
SHA=$(git rev-parse HEAD) run 1 "CITATION.cff:1: version is 9.9.9" "stale documents on main" publish --notes "$tmp/notes" --yes; clean
git push -q -f origin "$first:refs/heads/main"

NO_CREATE=1 run 1 "run this again" "the release cannot be created" publish --notes "$tmp/notes" --yes
[ "$(tags)" = 1 ] && echo "ok     and the tag is pushed" || { echo "FAIL   no tag"; fail=1; }
SITE_VERSION=1.0.0 run 1 "does not show 1.1.0" "the second try publishes, but the site is old" publish --notes "$tmp/notes" --yes
grep -q "release create v1.1.0 --verify-tag" "$STATE/log" && echo "ok     and the release is there" || { echo "FAIL   no release"; fail=1; }
run 0 "is published" "the third try only checks" publish --notes "$tmp/notes" --yes
grep -q "release create" "$STATE/log" && { echo "FAIL   it was created twice"; fail=1; } || echo "ok     and creates nothing"
run 0 "latest release" "verify" verify
[ "$(git ls-remote origin 'refs/tags/v1.1.0^{}' | cut -f 1)" = "$first" ] && echo "ok   the tag is on main" || { echo "FAIL the tag is elsewhere"; fail=1; }

git checkout -q "$first" && git commit -q --allow-empty -m later && git push -q origin HEAD:refs/heads/main
SHA=$(git rev-parse HEAD) run 1 "needs a new version" "main moved on without a new version" publish --notes "$tmp/notes" --yes
SHA=$(git rev-parse HEAD) run 1 "release: not ready" "status says so too" status
exit "$fail"
