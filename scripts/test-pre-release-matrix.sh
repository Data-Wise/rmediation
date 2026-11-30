#!/bin/sh
# Stub-gh test for scripts/pre-release-matrix.sh: all workflows registered passes; one missing workflow is
# PARTIAL (exit 1) unless --allow-partial; a failed job fails; no dispatchable workflow is exit 2.
# REGISTERED lists the workflow files the stub reports; JOB_RESULT is the stub's job conclusion.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/gh" <<'STUB'
#!/bin/sh
case "$*" in
  "api repos/{owner}/{repo}/commits/"*) echo abc123 ;;
  "api repos/{owner}/{repo}/actions/workflows"*) for w in $REGISTERED; do echo ".github/workflows/$w"; done ;;
  "workflow run"*) ;;
  "run list"*) echo 42 ;;
  "run view 42 --json status"*) echo completed ;;
  "run view 42 --json jobs -q [.jobs"*) if [ "$JOB_RESULT" = success ]; then echo 0; else echo 1; fi ;;
  "run view 42 --json jobs"*) echo "  job: $JOB_RESULT" ;;
  *) echo "stub gh: unexpected: $*" >&2; exit 99 ;;
esac
STUB
chmod +x "$tmp/gh"
all="R-CMD-check.yaml cross-platform-check.yaml lint.yaml"
fail=0
expect() { # expect <exit> <label> <registered> <job_result> [args...]
  want=$1; label=$2; reg=$3; res=$4; shift 4
  set +e
  out=$(PATH="$tmp:$PATH" REGISTERED="$reg" JOB_RESULT="$res" sh "$here/pre-release-matrix.sh" "$@" 2>&1); got=$?
  set -e
  if [ "$got" -ne "$want" ]; then echo "FAIL $label: exit $got, want $want"; echo "$out"; fail=1; else echo "ok   $label"; fi
}
expect 0 "all registered, all pass" "$all" success
expect 1 "one missing is PARTIAL" "R-CMD-check.yaml lint.yaml" success
expect 0 "one missing with --allow-partial" "R-CMD-check.yaml lint.yaml" success --allow-partial
expect 1 "failed job fails even with --allow-partial" "R-CMD-check.yaml lint.yaml" failure --allow-partial
expect 2 "nothing dispatchable" "" success
exit "$fail"
