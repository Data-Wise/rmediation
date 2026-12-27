#!/bin/sh
# Tag and publish a GitHub release from `main`, and check the live site. It never uploads to CRAN.
#
# Usage:  scripts/release.sh status                       check everything, change nothing
#         scripts/release.sh publish --notes FILE         the same, and say what --yes would do
#         scripts/release.sh publish --notes FILE --yes   tag main, publish, wait for the site, check it
#         scripts/release.sh verify                       check the live site of the released version
# --yes is the maintainer's decision: an agent asks first and never adds it by itself.
#
# Before it: scripts/pre-release-matrix.sh on dev, the version bump, and the release PR from dev, merged with a merge
# commit. `status` then wants, for the commit at the tip of main on GitHub:
#   - the six workflows that a push to main starts, each concluded with success;
#   - nothing stale in the documents (scripts/check-release-docs.py --released, on that commit, not the working tree);
#   - no tag v<Version> yet, or one on this commit (a publish that was cut short can be run again).
# FILE is the text of the release and must name the version. Pushing the tag deploys the site (pkgdown.yaml).
# Needs git, python3, curl and an authenticated `gh`. RELEASE_WAIT sets the longest wait for the site in minutes (30).
# Exit status: 0 fine, 1 a check failed or a step did not finish, 2 usage or setup error. Test: scripts/test-release.sh
set -eu

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
repo=Data-Wise/rmediation
site=https://data-wise.github.io/rmediation
wait_min=${RELEASE_WAIT:-30}
pause=${RELEASE_PAUSE:-20}
workflows="R-CMD-check.yaml test-coverage.yaml lint.yaml pkgdown.yaml semfit-mbco.yaml issue-84-gate.yaml"

usage() { sed -n '4,7p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }
setup() { echo "release: $1" >&2; exit 2; }
command=${1:-}
[ $# -gt 0 ] && shift
notes=
yes=0
while [ $# -gt 0 ]; do
  case "$1" in
    --notes) [ $# -ge 2 ] || usage; notes=$2; shift 2 ;;
    --yes) yes=1; shift ;;
    *) usage ;;
  esac
done
case "$command" in
  status | verify) [ -z "$notes" ] && [ "$yes" = 0 ] || usage ;;
  publish) [ -n "$notes" ] || usage ;;
  *) usage ;;
esac
case "$wait_min" in '' | *[!0-9]*) setup "RELEASE_WAIT needs whole minutes" ;; esac
for tool in git gh python3 curl; do command -v "$tool" >/dev/null 2>&1 || setup "$tool is required"; done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$root"
# git and gh must mean the same repository, whatever the environment says.
for url in "$(git remote get-url origin)" "$(git remote get-url --push origin)"; do
  case "$(echo "${url%.git}" | tr '[:upper:]' '[:lower:]')" in
    https://github.com/data-wise/rmediation | git@github.com:data-wise/rmediation) ;;
    ssh://git@github.com/data-wise/rmediation | /*/data-wise/rmediation) ;; # the last is a local copy, as in the test
    *) setup "origin is $url, not $repo" ;;
  esac
done
unset GH_HOST
export GH_REPO="$repo"
git fetch --quiet origin +refs/heads/main:refs/remotes/origin/main || setup "cannot fetch main from origin"
sha=$(git rev-parse refs/remotes/origin/main)
mkdir "$tmp/tree"
git archive "$sha" | tar -x -C "$tmp/tree"
version=$(sed -n 's/^Version: *//p' "$tmp/tree/DESCRIPTION")
[ -n "$version" ] || setup "no Version in DESCRIPTION on main"
tag=v$version

# The commit that the tag has on GitHub, or nothing. An annotated tag has a second line, which names the commit.
remote_tag() {
  git ls-remote origin "refs/tags/$tag" "refs/tags/$tag^{}" > "$tmp/tags" || setup "cannot read the tags of origin"
  tail -n 1 "$tmp/tags" | cut -f 1
}

check_workflows() {
  for wf in $workflows; do
    state=$(gh run list --workflow "$wf" --branch main --event push --commit "$sha" --limit 1 \
      --json status,conclusion -q '.[0] | if . == null then "not started" elif .status == "completed" then .conclusion else .status end') ||
      setup "cannot read the runs of $wf (is gh authenticated?)"
    if [ "$state" = success ]; then ok "$wf"; else no "$wf: ${state:-unknown}"; fi
  done
}

check_main() {
  bad=0
  ok() { echo "  ok    $1"; }
  no() { echo "  FAIL  $1"; bad=1; }
  echo "release: $tag from main at $sha"
  check_workflows
  if python3 "$here/check-release-docs.py" --root "$tmp/tree" --released > "$tmp/docs" 2>&1; then
    ok "documents"
  else
    no "documents:"
    sed 's/^/          /' "$tmp/docs"
  fi
  tagged=$(remote_tag) || exit 2 # `check_main ||` switches set -e off in here
  case "$tagged" in
    '') ok "$tag is not used yet" ;;
    "$sha") ok "$tag is already on this commit" ;;
    *) no "$tag is on another commit, $tagged; main needs a new version" ;;
  esac
  return "$bad"
}

# Right before the tag: main or a workflow can have changed while the checks ran.
recheck() {
  ok() { :; }
  check_workflows
  now=$(git ls-remote origin refs/heads/main | cut -f 1)
  [ "$now" = "$sha" ] || no "main moved to $now meanwhile"
  return "$bad"
}

has() { # has PAGE TEXT: does the live page have the text? The number avoids a cached copy.
  curl -fsSL "$site/$1?release=$(date +%s)" -o "$tmp/page" 2>/dev/null && grep -qF "$2" "$tmp/page"
}

check_site() {
  deadline=$(($(date +%s) + wait_min * 60))
  echo "release: waiting for $site to show $version"
  until has news/index.html "RMediation $version" && has index.html "rmediation@$tag"; do
    [ "$(date +%s)" -lt "$deadline" ] || { echo "  FAIL  the site does not show $version after $wait_min min; see the pkgdown run of $tag."
      echo "        If it was cancelled, rerun it (gh run list --repo $repo --workflow pkgdown.yaml --branch $tag, then"
      echo "        gh run rerun ID): a rerun keeps the rule of scripts/site-deploy-ok.sh, a dispatch does not."; return 1; }
    sleep "$pause"
  done
  echo "  ok    News and the install command show $version"
  if python3 "$here/check-site-links.py" "$site/" > "$tmp/links" 2>&1; then
    echo "  ok    $(tail -n 1 "$tmp/links")"
  else
    echo "  FAIL  links:"
    sed 's/^/          /' "$tmp/links"
    return 1
  fi
}

check_release() {
  latest=$(gh release view --json tagName -q .tagName 2>/dev/null) || latest=
  if [ "$latest" = "$tag" ]; then echo "  ok    $tag is the latest release on GitHub"; else
    echo "  FAIL  the latest release on GitHub is ${latest:-unknown}, not $tag"
    return 1
  fi
}

case "$command" in
  status)
    check_main || { echo "release: not ready"; exit 1; }
    echo "release: ready"
    ;;
  verify)
    result=0
    check_release || result=1
    check_site || result=1
    exit "$result"
    ;;
  publish)
    [ -s "$notes" ] || setup "$notes is missing or empty"
    grep -qF "$version" "$notes" || setup "$notes does not name $version; is it the text of another release?"
    check_main || { echo "release: not ready, nothing was tagged or published"; exit 1; }
    if [ "$yes" = 0 ]; then
      echo "release: nothing was tagged or published. With --yes this tags $sha as $tag, publishes the release with"
      echo "         the text in $notes, and so deploys the site."
      exit 0
    fi
    recheck || { echo "release: something changed during the checks, nothing was tagged or published"; exit 1; }
    if [ -z "$tagged" ]; then
      if git rev-parse --verify --quiet "refs/tags/$tag" >/dev/null; then
        [ "$(git rev-parse "refs/tags/$tag^{commit}")" = "$sha" ] || setup "the local tag $tag is on another commit; delete it first"
      else
        git tag -a "$tag" "$sha" -m "RMediation $version"
      fi
      git push --quiet origin "refs/tags/$tag" || { echo "release: could not push $tag; nothing was published" >&2; exit 1; }
      echo "  done  pushed $tag"
    fi
    [ "$(remote_tag)" = "$sha" ] || { echo "release: $tag on GitHub is not $sha; nothing was published" >&2; exit 1; }
    if gh release view "$tag" >/dev/null 2>&1; then
      echo "  ok    the release $tag is already there; its text was not changed"
    else
      gh release create "$tag" --verify-tag --title "RMediation $version" --notes-file "$notes" --latest ||
        { echo "release: $tag is pushed, but the release was not created; run this again" >&2; exit 1; }
    fi
    result=0
    check_release || result=1
    check_site || result=1
    [ "$result" = 0 ] && echo "release: $tag is published. Record it in .STATUS."
    exit "$result"
    ;;
esac
