local fs = rex.fs
local limit = 256 * 1024

local function read(path, max)
  local info, err = fs.stat(path)
  if not info then
    return nil, err
  end
  if info.kind ~= "file" then
    return nil, "Expected a file"
  end
  if info.size > max then
    return nil, "File exceeds " .. (max / 1024) .. " KiB"
  end
  local text, why = fs.read(path)
  if text and #text > max then
    return nil, "File too large"
  end
  return text, why
end

-- Keep temporary files private and on the same filesystem as the destination.
local function replace(path, previous, text)
  if #text > limit then
    return nil, "Prompts file too large"
  end
  local dir = path:match("^(.+)/[^/]+$")
  if not dir then
    return nil, "Invalid path"
  end
  if not fs.exists(dir) then
    local ok, err = fs.mkdir(dir)
    if not ok then
      return nil, err
    end
  end
  local entries, reason = fs.list(dir)
  if not entries then
    return nil, reason
  end
  for _, entry in ipairs(entries) do
    if entry.link and path == dir .. "/" .. entry.name then
      return nil, "Edit the source of the symlink instead"
    end
  end
  local temp, why = rex.exec({ "mktemp", dir .. "/.prompts.XXXXXXXX" })
  if not temp then
    return nil, why
  end
  if not temp.ok then
    return nil, temp.stderr
  end
  local file = temp.stdout:gsub("\n$", "")
  local ok, err = fs.write(file, text)
  if ok and (previous and read(path, limit) ~= previous or not previous and fs.exists(path)) then
    ok, err = nil, "File changed. Copy with Ctrl+Y before reopening."
  end
  if ok then
    ok, err = os.rename(file, path)
  end
  if not ok then
    os.remove(file)
  end
  return ok, err
end

local function guides(tab)
  local found, items = {}, {}
  local function walk(dir, prefix, depth)
    if not dir or depth > 8 then
      return
    end
    for _, entry in ipairs(fs.list(dir) or {}) do
      local rel = prefix .. entry.name
      if not entry.link and entry.name:sub(1, 1) ~= "." then
        if entry.kind == "directory" then
          walk(dir .. "/" .. entry.name, rel .. "/", depth + 1)
        elseif entry.kind == "file" and rel:match("%.md$") then
          local id = rel:sub(1, -4)
          if not found[id] then
            local name = entry.name:sub(1, -4):gsub("[-_]", " "):gsub("^%l", string.upper)
            items[#items + 1] = { id = id, name = name, group = prefix:sub(1, -2), when = rel }
            found[id] = dir .. "/" .. entry.name
          end
        end
      end
    end
  end
  walk(tab.source, "", 1)
  walk(tab.fallback, "", 1)
  table.sort(items, function(a, b)
    return a.id < b.id
  end)
  return items, found
end

local function catalog(tabs)
  local out = {}
  for _, tab in ipairs(tabs) do
    local entry = { name = tab.name, type = tab.type, prefix = tab.prefix, groups = tab.groups }
    if tab.type == "markdown" then
      entry.items = guides(tab)
    else
      local path = tab.source
      if not fs.exists(path) then
        if tab.seed then
          local seed, err = read(tab.seed, limit)
          if seed then
            local saved, why = replace(path, nil, seed)
            if not saved then
              err = why
            end
          end
          entry.error = err
        elseif tab.fallback then
          path = tab.fallback
        end
      end
      if not entry.error and fs.exists(path) then
        entry.raw, entry.error = read(path, limit)
      end
      if tab.type == "prompts" then
        entry.sync = os.getenv("REX_CHEATSHEETS_SYNC") == "1"
      end
    end
    out[#out + 1] = entry
  end
  return { tabs = out }
end

return function(tabs, root)
  return function(args)
    if args.op == "load" then
      return catalog(tabs)
    end
    for _, tab in ipairs(tabs) do
      if tab.name == args.name then
        if tab.type == "markdown" and args.op == "guide" then
          local _, paths = guides(tab)
          local path = paths[args.topic]
          if not path then
            return { error = "Unknown document" }
          end
          local text, err = read(path, 65536)
          if not text or not text:find("%S") then
            return { error = err or "Empty document" }
          end
          return { text = text }
        elseif tab.type == "prompts" then
          if args.op == "save" and args.text then
            local ok, err = replace(tab.source, args.previous, args.text)
            if not ok then
              return { error = tostring(err) }
            end
            return { saved = true }
          elseif args.op == "sync" and os.getenv("REX_CHEATSHEETS_SYNC") == "1" then
            return dofile(root .. "/lua/cheatsheets/sync.lua")(tab.source)
          end
        end
      end
    end
    return { error = "Unavailable cheatsheet action" }
  end
end
