#!/bin/sh
set -eu

receipts=$(git rev-parse --git-common-dir)/ci-passed
while IFS= read -r update; do
  without_remote_oid=${update% *}
  remote_ref=${without_remote_oid##* }
  if [ "$remote_ref" = refs/heads/main ]; then
    echo "Push a feature branch and open a pull request for main." >&2
    exit 1
  fi
  local_pair=${without_remote_oid% *}
  oid=${local_pair##* }
  case "$oid" in
    *[!0]*) ;;
    *) continue ;;
  esac
  commit=$(git rev-parse --verify "$oid^{commit}")
  if ! grep -Fxq "$commit" "$receipts" 2>/dev/null; then
    echo "Run make ci with $commit checked out before pushing $remote_ref." >&2
    exit 1
  fi
done
