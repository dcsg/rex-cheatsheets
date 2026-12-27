#!/bin/sh
set -eu

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
unset REX_CONFIG REX_CHEATSHEETS_SYNC PROMPTS_FILE SKILLS_FILE XDG_CONFIG_HOME
home="$tmp/Rex test & docs"
config="$home/.config/rex"
case "$(uname -s)" in
  MINGW*|MSYS*)
    config="$home/AppData/Roaming/rex"
    USERPROFILE=$(cygpath -w "$home")
    APPDATA=$(cygpath -w "$home/AppData/Roaming")
    export USERPROFILE APPDATA
    ;;
esac
export HOME="$home"
plugin="$config/plugins/cheatsheets"
mkdir -p "$plugin"
cp -R init.lua lua defaults "$plugin/"
cp tests/platform.lua "$config/init.lua"
if ! "$1" config check --json "$config/init.lua" > "$tmp/report"; then
  cat "$tmp/report"
  exit 1
fi
grep -Eq '"module_file":[[:space:]]*".*cheatsheets[.]lua"' "$tmp/report" || { cat "$tmp/report"; exit 1; }
test -f "$config/cheatsheets/verified"
echo "Verified Rex setup, file replacement, conflicts and Markdown on $(uname -s)"
