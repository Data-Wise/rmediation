#!/bin/sh
# Test for scripts/site-deploy-ok.sh in a throwaway repository: main before and after the tag, a tag on dev, a tag
# that is not part of main, an old commit, a later push with the same version, and the other events.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@localhost GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@localhost
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE 2>/dev/null || true
cd "$tmp"
git init -q .
commit() { printf 'Package: p\nVersion: %s\n' "$1" > DESCRIPTION; echo "$2" > file; git add -A; git commit -q -m "$2"; }
tip_of_main() { git update-ref refs/remotes/origin/main "$1"; }
fail=0
expect() { # expect <true|false|error> <label> <event>
  if out=$(sh "$here/site-deploy-ok.sh" "$3" 2>/dev/null); then got=${out#deploy=}; else got=error; fi
  if [ "$got" = "$1" ]; then echo "ok   $2"; else echo "FAIL $2: got $got, want $1"; fail=1; fi
}

commit 1.0.0 one
expect error "no origin/main" push
tip_of_main HEAD
expect false "main before the tag" push
expect true "by hand before the tag" workflow_dispatch
expect false "a pull request" pull_request
expect error "an unknown event" release
git tag -a v1.0.0 -m one
expect true "the tag at the tip of main" push
expect false "a pull request after the tag" pull_request
first=$(git rev-parse HEAD)

commit 1.0.0 two
expect false "a commit that is not on main" push
tip_of_main HEAD
expect true "a later push with the same version" push
second=$(git rev-parse HEAD)
git checkout -q "$first"
expect false "the tagged commit after main moved on" push
git checkout -q "$second"

commit 1.1.0 three
git tag v1.1.0
expect false "a tag on dev" push
git checkout -q "$second"
commit 1.1.0 four
tip_of_main HEAD
expect false "main with a version whose tag is elsewhere" push
git merge -q -s ours --no-edit v1.1.0
tip_of_main HEAD
expect false "a tag on dev after dev is merged into main" push
exit "$fail"
