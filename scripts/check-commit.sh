#!/bin/sh
set -eu

root=$(git rev-parse --show-toplevel)
common=$(git rev-parse --path-format=absolute --git-common-dir)
commit=$(git rev-parse --verify HEAD)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/home"
(
  unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
  export HOME="$tmp/home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  git init -q "$tmp/src"
  cd "$tmp/src"
  git fetch -q --depth=1 --no-tags --no-recurse-submodules "$root" "$commit"
  git checkout -q --detach "$commit"
  env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 GIT_CONFIG_NOSYSTEM=1 make check
)
printf '%s\n' "$commit" >> "$common/ci-passed"
printf 'Local checks passed for %s\n' "$commit"
