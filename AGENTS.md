# Working on Rex Cheatsheets

Run `make check` before opening a PR. It runs lint, checks the local push guard against a temporary Git remote, then runs the Lua and Rex tests. Keep Rex tests on private sockets with temporary homes.

Keep file and process access in `lua/cheatsheets/sources.lua` and `lua/cheatsheets/sync.lua`. Luacheck limits direct access to those APIs in the other Lua modules.

Use fictional examples in tests and starter files. Keep personal files outside this checkout.

Install the local push guard with `make hooks`. Run `make ci` on the committed tip before pushing a branch or tag. Open a PR for main.
