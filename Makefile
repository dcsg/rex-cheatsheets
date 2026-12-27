.PHONY: check ci hooks lint

git_dir := $(shell git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
ifneq ($(git_dir),)
export PATH := $(git_dir)/ci-tools/bin:$(PATH)
endif

check: lint
	sh tests/test-hooks.sh
	sh tests/run.sh

ci:
	sh scripts/check-commit.sh

hooks:
	lefthook install

lint:
	luacheck .
	ruff check --no-cache .
	vulture . --min-confidence 80
	shellcheck scripts/*.sh tests/*.sh .lefthook/pre-push/*.sh
	lefthook validate
