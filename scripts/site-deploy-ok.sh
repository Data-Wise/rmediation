#!/bin/sh
# Decides whether .github/workflows/pkgdown.yaml may deploy the site it built. Prints `deploy=true` or
# `deploy=false` for $GITHUB_OUTPUT on stdout and the reason on stderr. Exit status 0 either way, 2 on a setup error.
#
# The site names its own version in the install commands, so it must not go live before that tag exists: at 1.13.0
# the merge to main deployed it, and the command failed until the release was tagged. So a push deploys only when
#   - the commit is the tip of main (never a tag on dev, which overwrote the site on 2026-08-17; see SPEC-29), and
#   - the tag v<Version in DESCRIPTION> exists on it, or on an earlier tip of main.
# The release goes: merge to main (builds, no deploy), checks green, push the tag (deploys). A later push to main
# with the same version deploys too. workflow_dispatch deploys the chosen ref on purpose; pull requests never deploy.
#
# Usage:  scripts/site-deploy-ok.sh EVENT_NAME      (in a full clone with tags and origin/main)
# Test:   scripts/test-site-deploy-ok.sh
set -eu

answer() { echo "deploy=$1"; echo "site-deploy-ok: deploy=$1: $2" >&2; exit 0; }

case "${1:-}" in
  push) ;;
  workflow_dispatch) answer true "started by hand" ;;
  pull_request) answer false "a pull request only builds the site" ;;
  *) echo "site-deploy-ok: unknown event: ${1:-none}" >&2; exit 2 ;;
esac

version=$(sed -n 's/^Version: *//p' DESCRIPTION)
[ -n "$version" ] || { echo "site-deploy-ok: no Version in DESCRIPTION" >&2; exit 2; }
head=$(git rev-parse HEAD)
main=$(git rev-parse --verify --quiet refs/remotes/origin/main) ||
  { echo "site-deploy-ok: origin/main is not here; the checkout needs fetch-depth: 0" >&2; exit 2; }

[ "$head" = "$main" ] || answer false "$head is not the tip of main ($main)"
tag=$(git rev-parse --verify --quiet "refs/tags/v$version^{commit}") ||
  answer false "the tag v$version does not exist yet; pushing it deploys the site"
# Only commits that were a tip of main: a tag on dev becomes an ancestor of main with the next merge.
git rev-list --first-parent "$head" | grep -qx "$tag" || answer false "the tag v$version is not on a commit of main itself"
answer true "v$version is tagged and this is the tip of main"
