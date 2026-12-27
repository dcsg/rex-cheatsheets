std = "lua54"
files["init.lua"].read_globals = {"rex.action", "rex.block.call", "rex.call", "rex.plugin", "rex.session.view"}
files["tests"].globals = {"rex"}

files["lua"].not_globals = {
  "io", "os", "debug", "package", "load", "loadfile", "dofile", "require", "_G",
}
files["lua/cheatsheets.lua"].read_globals = {"require", "rex.block_type", "rex.call", "rex.tui", "rex.text"}
files["lua/cheatsheets/markdown.lua"].read_globals = {"require", "rex.tui", "rex.text"}
files["lua/cheatsheets/editor.lua"].read_globals = {"require", "rex.tui", "rex.text"}
files["lua/cheatsheets/paste.lua"].read_globals = {"rex.block.call"}
files["lua/cheatsheets/sources.lua"].read_globals = {"dofile", "rex.fs", "rex.exec", "os.getenv", "os.rename", "os.remove"}
files["lua/cheatsheets/sync.lua"].read_globals = {"rex.fs.stat", "rex.exec"}
