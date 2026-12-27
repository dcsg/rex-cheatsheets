local fs = rex.fs
local dir = fs.script_dir() .. "/cheatsheets"
local data
local register = rex.action
rex.action = function(action)
  if action.name == "cheatsheets_data" then
    data = action.run
  end
  register(action)
end
local plugin = require("plugins.cheatsheets")
rex.action = register

local function loadTabs()
  return data({}, { op = "load" }).tabs
end

local function save(before, after)
  return data({}, { op = "save", name = "Prompts", previous = before, text = after })
end

local file = dir .. "/prompts.md"
assert(not fs.exists(file))
local tabs = loadTabs()
local seed = assert(tabs[1].raw, tabs[1].error)
assert(seed == fs.read(file) and seed:find("Trace a request"))
assert(tabs[3].raw and #tabs[3].raw > 0)

local text = "# Review\r\n\r\n## Retry\r\n\r\nFind the duplicate.\r\nCheck both IDs.\r\n"
local result = save(seed, text)
assert(result.saved, result.error)
assert(loadTabs()[1].raw == text)
assert(save(seed, "stale").error:find("File changed"))
assert(fs.read(file) == text)
for _, item in ipairs(assert(fs.list(dir))) do
  assert(item.name == "prompts.md", item.name)
end

assert(fs.mkdir(dir .. "/docs/Checks"))
assert(fs.write(dir .. "/docs/Checks/order.md", "# Retry"))
assert(loadTabs()[2].items[1].id == "Checks/order")
assert(data({}, { op = "guide", name = "Docs", topic = "Checks/order" }).text == "# Retry")

assert(fs.mkdir(fs.home_dir() .. "/notes"))
assert(fs.write(fs.home_dir() .. "/notes/first.md", "Home"))
plugin.setup({ tabs = {
  { name = "Prompts", type = "prompts", source = file },
  { name = "Notes", type = "markdown", source = "~/notes" },
} })
assert(loadTabs()[1].raw == text)
assert(loadTabs()[2].items[1].id == "first")
assert(not pcall(plugin.setup, { tabs = { { name = "Relative", type = "prompts", source = "notes.md" } } }))
if os.getenv("OS") == "Windows_NT" then
  assert(dir:match("^%a:"), dir)
  local windows = {
    { name = "Notes", type = "markdown", source = [[~\notes]], fallback = [[D:\Shared\docs]] },
    { name = "Tips", type = "prompts", source = [[\\server\share\team notes.md]] },
  }
  plugin.setup({ tabs = windows })
  assert(windows[1].source == fs.home_dir():gsub("\\", "/") .. "/notes")
  assert(windows[1].fallback == "D:/Shared/docs")
  assert(windows[2].source == "//server/share/team notes.md")
  for _, path in ipairs({ "C:relative.md", [[\relative]], [[\\.\pipe\bad]], [[\\?\C:\file]] }) do
    local tab = { name = "Invalid", type = "prompts", source = path }
    assert(not pcall(plugin.setup, { tabs = { tab } }), path)
  end
end
assert(fs.write(dir .. "/verified", "ok"))
