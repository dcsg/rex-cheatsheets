local script = debug.getinfo(1, "S").source:gsub("^@", "")
local windows = package.config:sub(1, 1) == "\\" or script:match("^%a:[/\\]") or script:match("^\\\\")
local function normalize(path)
  if windows then
    return (path:gsub("\\", "/"))
  end
  return path
end

local root = assert(normalize(script):match("^(.+)/[^/]+$"), "Load Rex Cheatsheets by path")
local home = normalize(assert(os.getenv(windows and "USERPROFILE" or "HOME"), "Missing home directory"))

local function absolute(path)
  path = normalize(path):gsub("^~/", function() return home .. "/" end)
  local valid
  if windows then
    valid = path:match("^%a:/") or path:match("^//[^/?%.][^/]*/[^/]+")
  else
    valid = path:sub(1, 1) == "/"
  end
  assert(valid, "Use an absolute path or ~/ for your tab source")
  return path
end

local sources = dofile(root .. "/lua/cheatsheets/sources.lua")
local data

local function defaultTabs()
  local base = os.getenv("XDG_CONFIG_HOME")
  if windows then
    base = normalize(assert(os.getenv("APPDATA"), "Missing APPDATA"))
  elseif not base or base:sub(1, 1) ~= "/" then
    base = home .. "/.config"
  end
  local dir = base .. "/rex/cheatsheets"
  local prompts = os.getenv("PROMPTS_FILE")
  local skills = os.getenv("SKILLS_FILE")
  return {
    {
      name = "Prompts",
      type = "prompts",
      source = prompts or dir .. "/prompts.md",
      seed = not prompts and root .. "/defaults/prompts.md" or nil,
    },
    { name = "Docs", type = "markdown", source = dir .. "/docs" },
    {
      name = "Skills",
      type = "skills",
      source = skills or dir .. "/skills.txt",
      fallback = not skills and root .. "/defaults/skills.txt" or nil,
    },
  }
end

local function setup(config)
  local tabs = config and config.tabs or defaultTabs()
  local names = {}
  for _, tab in ipairs(tabs) do
    assert(
      type(tab.name) == "string" and tab.name:find("%S") and not names[tab.name],
      "Give each tab a unique name"
    )
    assert(tab.type == "prompts" or tab.type == "markdown" or tab.type == "skills", "Unknown tab type")
    names[tab.name] = true
    tab.source = absolute(tab.source)
    if tab.fallback then
      tab.fallback = absolute(tab.fallback)
    end
    if tab.seed then
      tab.seed = absolute(tab.seed)
    end
  end
  data = sources(tabs, root, windows)
end

local options = ...
setup(type(options) == "table" and options or nil)
rex.action({
  name = "cheatsheets_data",
  title = "Cheatsheets data",
  category = "Internal",
  args = { op = "string", name = "string?", topic = "string?", previous = "string?", text = "string?" },
  run = function(_, args)
    return data(args)
  end,
})

local flavor = "rex.cheatsheets.browser"
local previous = package.path
package.path = root .. "/lua/?.lua;" .. previous
rex.plugin({ name = "cheatsheets", module = "cheatsheets" })
package.path = previous

local function open(ctx, typeName, topic)
  local view, err = rex.session.view({ session_id = ctx.session_id })
  if not view then
    error(err or "No Rex session")
  end
  local window = ctx.window_id or view.active_window_id
  local target
  for _, w in ipairs(view.windows) do
    if w.window_id == window then
      for _, layer in ipairs(w.layers) do
        for _, block in ipairs(layer.blocks) do
          if
            layer.kind == "floating"
            and (block.flavor == flavor or (not block.flavor and block.label == "Cheatsheets"))
          then
            local result, reason = rex.block.call("rex.cheatsheets", "dismiss", {
              session_id = view.session_id,
              block_id = block.block_id,
            })
            if not result then
              error(tostring(reason), 0)
            end
            return result
          end
          if block.block_id == (ctx.block_id or w.focused_block_id) then
            target = block.block_id
          end
        end
      end
    end
  end
  local result, reason = rex.call("session.new_layer", {
    session_id = view.session_id,
    window_id = window,
    focus = true,
    bounds = { 0.06, 0.05, 0.88, 0.90 },
    layout = {
      block = {
        flavor = flavor,
        label = "Cheatsheets",
        options = {
          target = target,
          kind = typeName,
          topic = topic,
        },
      },
    },
  })
  if not result then
    error(tostring(reason), 0)
  end
  return result
end

rex.action({
  name = "prompts_cheatsheet",
  title = "Cheatsheets: Prompts",
  run = function(ctx)
    return open(ctx, "prompts")
  end,
})
rex.action({
  name = "skills_cheatsheet",
  title = "Cheatsheets: Skills",
  run = function(ctx)
    return open(ctx, "skills")
  end,
})
rex.action({
  name = "prompt_guide",
  title = "Cheatsheets: Docs",
  args = { topic = "string?" },
  run = function(ctx, args)
    return open(ctx, "markdown", args.topic)
  end,
})

return { setup = setup }
