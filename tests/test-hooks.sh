#!/bin/sh
set -eu

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

git init -q --bare -b trunk "$tmp/remote"
git init -q -b feature "$tmp/client"
cp -R .lefthook lefthook.yml scripts "$tmp/client/"
cd "$tmp/client"
printf 'check:\n\t@! git symbolic-ref -q HEAD\n\t@test ! -e broken\n' > Makefile
git config user.name Test
git config user.email test@example.invalid
git add .
git commit -qm initial
git remote add origin "$tmp/remote"
git push -q origin HEAD:main
lefthook install

expect_denied() {
  reason=$1
  shift
  if git push -q origin "$@" >"$tmp/log" 2>&1; then
    echo "Expected the hook to reject $*" >&2
    exit 1
  fi
  grep -Fq "$reason" "$tmp/log" || { cat "$tmp/log" >&2; exit 1; }
}

git commit -qm update --allow-empty
expect_denied "make ci" HEAD:feature
sh scripts/check-commit.sh
git tag -a -m tested checked
git push -q origin HEAD:feature checked HEAD:refs/tags/main

expect_denied "open a pull request" HEAD:refs/heads/main
expect_denied "open a pull request" 'HEAD^{/update| HEAD example}:refs/heads/main'
expect_denied "open a pull request" :refs/heads/main
expect_denied "open a pull request" HEAD:topic HEAD:refs/heads/main
git commit -qm "Same tree, different commit" --allow-empty
expect_denied "make ci" HEAD:feature
expect_denied "make ci" HEAD^:refs/heads/another HEAD:feature
git push -q origin HEAD^:refs/heads/previous

touch broken
git add broken
git commit -qm broken
mv broken "$tmp/"
if sh scripts/check-commit.sh >"$tmp/check" 2>&1; then
  echo "The uncommitted fix masked a broken commit" >&2
  exit 1
fi
expect_denied "make ci" HEAD:feature
git push -q origin :feature
echo "Commit and main branch guards passed"
