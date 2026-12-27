#!/usr/bin/env sh
set -eu
cd "$(dirname "$0")/.."
lua tests/test-paths.lua
sh tests/platform.sh rex
lua tests/test-model.lua
lua tests/test-guide-viewer.lua
lua tests/test-paste.lua
lua tests/test-sync.lua
python3 -B -m unittest discover -s tests
