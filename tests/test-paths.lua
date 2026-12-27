local setup, getTabs
local env = {
  USERPROFILE = [[C:\Users\Ada]],
  APPDATA = [[C:\Users\Ada\AppData\Roaming]],
}
local root = [[C:\Rex plugins\cheatsheets]]
local sandbox = setmetatable({
  os = { getenv = function(key) return env[key] end },
  rex = { action = function() end, plugin = function() end },
  dofile = function(path)
    assert(path == "C:/Rex plugins/cheatsheets/lua/cheatsheets/sources.lua", path)
    return function(tabs)
      getTabs = function() return tabs end
    end
  end,
}, { __index = _G })
local file = assert(io.open("init.lua"))
local init = assert(load(file:read("*a"), "@" .. root .. [[\init.lua]], "t", sandbox))
file:close()
setup = init().setup
local tabs = getTabs()
assert(tabs[1].source == "C:/Users/Ada/AppData/Roaming/rex/cheatsheets/prompts.md")
assert(tabs[3].fallback == "C:/Rex plugins/cheatsheets/defaults/skills.txt")
setup({ tabs = {
  { name = "Notes", type = "markdown", source = [[~\docs]], fallback = [[D:\Shared\docs]] },
  { name = "Tips", type = "prompts", source = [[\\server\share\team notes.md]] },
} })
assert(getTabs()[1].source == "C:/Users/Ada/docs")
assert(getTabs()[1].fallback == "D:/Shared/docs")
assert(getTabs()[2].source == "//server/share/team notes.md")
for _, path in ipairs({ "C:relative.md", "notes.md", [[\relative]], [[\\.\pipe\bad]], [[\\?\C:\file]] }) do
  assert(not pcall(setup, { tabs = { { name = "Invalid", type = "prompts", source = path } } }), path)
end
print("Windows path handling passed")
