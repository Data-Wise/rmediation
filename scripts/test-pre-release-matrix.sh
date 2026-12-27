#!/bin/sh
# Stub-gh test for scripts/pre-release-matrix.sh: all workflows registered passes; one missing workflow is
# PARTIAL (exit 1) unless --allow-partial; a failed job fails; no dispatchable workflow is exit 2. A run passes
# only when its own conclusion is success and every expected job is there and succeeded, so a cancelled run,
# an empty job list, a missing job and a skipped job all fail. The expected job names must match the workflows.
# REGISTERED lists the workflow files the stub reports; CASE picks what the stub reports for the runs.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/gh" <<'STUB'
#!/bin/sh
jobs() { # jobs <run id> <conclusion of the last job>
  case "$1" in
    41) echo "ubuntu-latest (release): $2" ;;
    42) echo "macos-latest (release): success"; echo "windows-latest (release): success"
        echo "newest medfit release: success"
        [ "$CASE" = missing-job ] || echo "ubuntu-latest (devel): $2" ;;
    43) echo "lint: $2" ;;
    44) echo "test-coverage: $2" ;;
  esac
}
case "$*" in
  "api repos/{owner}/{repo}/commits/"*) echo abc123 ;;
  "api repos/{owner}/{repo}/actions/workflows"*) for w in $REGISTERED; do echo ".github/workflows/$w"; done ;;
  "workflow run"*) ;;
  "run list --workflow R-CMD-check.yaml"*) echo 41 ;;
  "run list --workflow cross-platform-check.yaml"*) echo 42 ;;
  "run list --workflow lint.yaml"*) echo 43 ;;
  "run list --workflow test-coverage.yaml"*) echo 44 ;;
  "run view "*" --json status"*) echo completed ;;
  "run view "*" --json conclusion"*)
    case "$CASE" in failure) echo failure ;; cancelled*) echo cancelled ;; *) echo success ;; esac ;;
  "run view "*" --json jobs"*)
    case "$CASE" in
      cancelled-empty | empty) ;;
      failure | skipped) jobs "$3" "$CASE" ;;
      extra-failure) jobs "$3" success; echo "extra: failure" ;;
      *) jobs "$3" success ;;
    esac ;;
  *) echo "stub gh: unexpected: $*" >&2; exit 99 ;;
esac
STUB
chmod +x "$tmp/gh"
all="R-CMD-check.yaml cross-platform-check.yaml lint.yaml test-coverage.yaml"
fail=0
expect() { # expect <exit> <label> <registered> <case> [args...]
  want=$1; label=$2; reg=$3; res=$4; shift 4
  set +e
  out=$(PATH="$tmp:$PATH" REGISTERED="$reg" CASE="$res" sh "$here/pre-release-matrix.sh" "$@" 2>&1); got=$?
  set -e
  if [ "$got" -ne "$want" ]; then echo "FAIL $label: exit $got, want $want"; echo "$out"; fail=1; else echo "ok   $label"; fi
}
expect 0 "all registered, all pass" "$all" success
expect 1 "one missing is PARTIAL" "R-CMD-check.yaml lint.yaml test-coverage.yaml" success
expect 0 "one missing with --allow-partial" "R-CMD-check.yaml lint.yaml" success --allow-partial
expect 1 "failed job fails even with --allow-partial" "R-CMD-check.yaml lint.yaml" failure --allow-partial
expect 2 "nothing dispatchable" "" success
expect 1 "cancelled run without jobs" "$all" cancelled-empty
expect 1 "cancelled run whose jobs succeeded" "$all" cancelled
expect 1 "successful run without jobs" "$all" empty
expect 1 "skipped job" "$all" skipped
expect 1 "missing platform job" "$all" missing-job
expect 1 "failed job that is not on the list" "$all" extra-failure

# The names the script expects are the names GitHub gives the jobs of the real workflow files.
wfdir=$here/../.github/workflows
real=$(
  sed -n "s/^ *- {os: *\([^,]*\), *r: *'\([^']*\)'.*/\1 (\2)/p" "$wfdir/R-CMD-check.yaml" "$wfdir/cross-platform-check.yaml"
  sed -n 's/^    name: \([^$]*\)$/\1/p' "$wfdir/cross-platform-check.yaml"
  for wf in lint test-coverage; do sed -n '/^jobs:/,$ s/^  \([A-Za-z0-9_-]*\):$/\1/p' "$wfdir/$wf.yaml"; done
)
listed=$(sed -n '/^expected_jobs()/,/^}/p' "$here/pre-release-matrix.sh" | grep -o '"[^"$%\\]*"' | tr -d '"')
if [ "$(echo "$real" | sort)" = "$(echo "$listed" | sort)" ]; then
  echo "ok   expected job names match the workflows"
else
  echo "FAIL expected job names differ from the workflows"; echo "workflows:"; echo "$real"; echo "script:"; echo "$listed"; fail=1
fi
exit "$fail"
