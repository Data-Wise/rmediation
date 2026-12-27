#!/bin/sh
# Run the full cross-platform CI on `dev` BEFORE the version bump and the release PR (issue #178).
#
# scripts/check-local.sh runs on one machine (macOS for the maintainer), and PRs to dev start only the cheap
# `risk-tier` check by design (see "CI Policy" in CLAUDE.md), so the first Linux and Windows run of a release
# was the release PR itself. That is how the 1.11.0 rounding bug (#174) surfaced late. This script dispatches
# the same workflows on demand, waits, and prints each job's result.
#
# Usage:  scripts/pre-release-matrix.sh [--ref BRANCH] [--timeout MINUTES] [--dry-run] [--allow-partial]
#   --ref BRANCH       branch to run on (default: dev)
#   --timeout MINUTES  give up waiting after this long (default: 75)
#   --dry-run          print what would run; dispatch nothing
#   --allow-partial    exit 0 when every workflow that could run passed, even if one is not on the default
#                      branch yet (GitHub cannot dispatch a workflow it has not registered from there)
# Runs: R-CMD-check (ubuntu release), cross-platform-check (macos, windows, ubuntu devel depends-only, and the medfit
# tests with the newest medfit release), lint, and test-coverage (the whole suite with the oldest supported medfit,
# which otherwise runs only after the merge to main; that is how 1.13.0 failed there), all with workflow_dispatch.
# Needs the GitHub CLI (`gh`), authenticated. Uses CI minutes, so run it once per release, after the last
# feature PR has merged to the branch.
# A workflow passes only when its run concluded with success and every job in expected_jobs() is there and
# succeeded; a cancelled run, an empty job list, a missing job or a skipped expected job is a failure.
# Exit status: 0 = every workflow passed, 1 = one did not or the wait timed out, 2 = usage or setup error.

ref=dev
timeout_min=75
dry=0
allow_partial=0
while [ $# -gt 0 ]; do
  case "$1" in
    --ref) ref=${2:-}; shift 2 ;;
    --timeout) timeout_min=${2:-}; shift 2 ;;
    --dry-run) dry=1; shift ;;
    --allow-partial) allow_partial=1; shift ;;
    -h | --help) sed -n '2,23p' "$0"; exit 0 ;;
    *) echo "pre-release-matrix: unknown argument: $1" >&2; exit 2 ;;
  esac
done
[ -n "$ref" ] || { echo "pre-release-matrix: --ref needs a branch name" >&2; exit 2; }
case "$timeout_min" in '' | *[!0-9]*) echo "pre-release-matrix: --timeout needs whole minutes" >&2; exit 2 ;; esac

workflows="R-CMD-check.yaml cross-platform-check.yaml lint.yaml test-coverage.yaml"

# Job names of each workflow, one per line. Keep in step with .github/workflows/ (the stub test compares them).
expected_jobs() {
  case "$1" in
    R-CMD-check.yaml) printf '%s\n' "ubuntu-latest (release)" ;;
    cross-platform-check.yaml) printf '%s\n' "macos-latest (release)" "windows-latest (release)" "ubuntu-latest (devel)" \
      "newest medfit release" ;;
    lint.yaml) printf '%s\n' "lint" ;;
    test-coverage.yaml) printf '%s\n' "test-coverage" ;;
    *) printf '%s\n' "(no expected jobs listed for $1)" ;;
  esac
}

if [ "$dry" = 1 ]; then
  echo "pre-release-matrix (dry run): would run on ref '$ref', waiting up to ${timeout_min} min:"
  for wf in $workflows; do echo "  gh workflow run $wf --ref $ref"; done
  echo "  then poll each run until it completes and print every job's result"
  exit 0
fi

command -v gh >/dev/null 2>&1 || { echo "pre-release-matrix: the GitHub CLI (gh) is required" >&2; exit 2; }
sha=$(gh api "repos/{owner}/{repo}/commits/$ref" -q .sha 2>/dev/null) ||
  { echo "pre-release-matrix: cannot read branch '$ref' (is gh authenticated?)" >&2; exit 2; }
echo "pre-release-matrix: $ref is at $sha"

# GitHub dispatches only workflows registered from the default branch, so a workflow added on `dev` 404s until
# a release carries it to `main`. Skip such a workflow loudly and never report it as a pass.
registered=$(gh api "repos/{owner}/{repo}/actions/workflows" --paginate -q '.workflows[].path' 2>/dev/null) ||
  { echo "pre-release-matrix: cannot list the repository workflows" >&2; exit 2; }
runnable=""
missing=""
for wf in $workflows; do
  if printf '%s\n' "$registered" | grep -qx ".github/workflows/$wf"; then
    runnable="$runnable $wf"
  else
    missing="$missing $wf"
    echo "pre-release-matrix: NOT RUN: $wf is not on the default branch yet (the next release carries it)" >&2
  fi
done
[ -n "$runnable" ] || { echo "pre-release-matrix: no workflow can be dispatched" >&2; exit 2; }
workflows=${runnable# }
start=$(date -u +%Y-%m-%dT%H:%M:%SZ)

for wf in $workflows; do
  gh workflow run "$wf" --ref "$ref" >/dev/null ||
    { echo "pre-release-matrix: could not dispatch $wf (it needs a workflow_dispatch trigger)" >&2; exit 2; }
  echo "pre-release-matrix: dispatched $wf"
done

# Find each dispatched run: same workflow, same head commit, created after the dispatch.
find_run() {
  gh run list --workflow "$1" --branch "$ref" --event workflow_dispatch --limit 10 \
    --json databaseId,headSha,createdAt \
    -q "[.[] | select(.headSha == \"$sha\" and .createdAt >= \"$start\")] | first | .databaseId // empty"
}

deadline=$(($(date +%s) + timeout_min * 60))
status=0
for wf in $workflows; do
  id=""
  while [ -z "$id" ]; do
    id=$(find_run "$wf")
    [ -n "$id" ] && break
    [ "$(date +%s)" -lt "$deadline" ] || { echo "pre-release-matrix: $wf did not start" >&2; exit 1; }
    sleep 10
  done
  while :; do
    state=$(gh run view "$id" --json status -q .status)
    [ "$state" = completed ] && break
    [ "$(date +%s)" -lt "$deadline" ] || { echo "pre-release-matrix: timed out waiting for $wf (run $id)" >&2; exit 1; }
    sleep 30
  done
  echo "== $wf (run $id)"
  conclusion=$(gh run view "$id" --json conclusion -q .conclusion)
  jobs=$(gh run view "$id" --json jobs -q '.jobs[] | "\(.name): \(.conclusion)"')
  printf '%s\n' "$jobs" | sed 's/^/  /'
  [ "$conclusion" = success ] || { echo "  the run concluded: ${conclusion:-unknown}"; status=1; }
  # a failed job that the workflow tolerates (continue-on-error) still counts
  if printf '%s\n' "$jobs" | grep -v '^$' | grep -qv -e ': success$' -e ': skipped$'; then status=1; fi
  while IFS= read -r job; do
    printf '%s\n' "$jobs" | grep -qxF "$job: success" || { echo "  no successful job: $job"; status=1; }
  done <<EOF
$(expected_jobs "$wf")
EOF
done

if [ "$status" = 0 ] && [ -n "$missing" ] && [ "$allow_partial" = 0 ]; then
  echo "pre-release-matrix: PARTIAL on $ref ($sha): passed, but not run:$missing. Rerun with --allow-partial to accept." >&2
  exit 1
fi
if [ "$status" = 0 ]; then
  [ -z "$missing" ] || echo "pre-release-matrix: partial run accepted (--allow-partial); not run:$missing"
  echo "pre-release-matrix: PASS on $ref ($sha). Record the run in .STATUS, then bump the version."
else
  echo "pre-release-matrix: FAIL on $ref ($sha). Fix on a branch, merge to $ref, and run again before bumping." >&2
fi
exit "$status"
