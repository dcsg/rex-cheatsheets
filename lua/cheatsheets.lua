local model = require("cheatsheets.model")
local editor = require("cheatsheets.editor")
local layout = require("cheatsheets.markdown")
local paste = require("cheatsheets.paste")

local Browser = rex.block_type({
  name = "rex.cheatsheets.browser",
  title = "Cheatsheets",
  options = { target = "string?", kind = "string?", topic = "string?" },
})
local accent = rex.tui.style({ fg = "cyan", bold = true })
local active = rex.tui.style({ fg = "cyan", reverse = true, bold = true })
local dim = rex.tui.style({ dim = true })
local warning = rex.tui.style({ fg = "yellow", bold = true })
local clean = model.clean

local function request(args)
  local response, reason = rex.call("client.action", { action = "cheatsheets_data", args = args })
  if not response then
    return nil, tostring(reason)
  end
  local result = response.result or response
  if result.error then
    return nil, result.error
  end
  return result
end

local function selectRow(tab, index)
  tab.at = math.max(1, math.min(index, #tab.rows))
  tab.preview = nil
  tab.wheel = 0
end

local function filter(tab, query)
  tab.query, tab.rows, tab.groupCount = query, {}, 0
  for _, item in ipairs(tab.items) do
    local text = table.concat({ item.name, item.section or "", item.group, item.when, item.body or "" }, "\n")
    if query == "" or text:lower():find(query:lower(), 1, true) then
      local previous = tab.rows[#tab.rows]
      if not previous or previous.group ~= item.group then
        tab.groupCount = tab.groupCount + 1
      end
      tab.rows[#tab.rows + 1] = item
    end
  end
  selectRow(tab, 1)
end

local function groupPrompt(tab, item)
  item.section = item.group
  if not tab.groups then
    return
  end
  local prefix = tab.prefix and tab.prefix .. " " or ""
  if item.body:sub(1, #prefix) == prefix then
    local rest = item.body:sub(#prefix + 1)
    for _, section in ipairs(tab.groups) do
      for _, cmd in ipairs(section.commands) do
        if rest == cmd or (section.children and rest:sub(1, #cmd + 1) == cmd .. " ") then
          item.group = section.name
          item.child = rest ~= cmd
          return
        end
      end
    end
  end
  item.group = "Other prompts"
end

local function load(self, name, position)
  local c = self.cache
  local data, err = request({ op = "load" })
  if not data then
    c.message = err
    return
  end
  local previous = {}
  for _, tab in ipairs(c.tabs) do
    previous[tab.name] = tab
  end
  local matched = false
  c.tabs, c.at, c.prompts, c.guide = {}, 1, nil, nil
  for _, tab in ipairs(data.tabs) do
    if tab.error then
      c.message = tostring(tab.error)
    else
      if tab.type == "prompts" then
        tab.items = model.prompts(tab.raw or "")
        for _, item in ipairs(tab.items) do
          groupPrompt(tab, item)
        end
        c.prompts = c.prompts or tab
      elseif tab.type == "skills" then
        tab.items = model.skills(tab.raw or "")
      end
      if #tab.items > 0 then
        local prior = previous[tab.name]
        if prior and tab.name ~= name then
          filter(tab, prior.query)
          selectRow(tab, prior.at)
        else
          filter(tab, "")
        end
        c.tabs[#c.tabs + 1] = tab
        if tab.name == name or (not name and tab.type == self.options.kind and not matched) then
          c.at = #c.tabs
          matched = true
          selectRow(tab, position or 1)
        end
      end
    end
  end
end

local function openGuide(c, topic, source)
  local match, owner, ambiguous
  for _, tab in ipairs(c.tabs) do
    if tab.type == "markdown" and (not source or source == tab) then
      for _, item in ipairs(tab.items) do
        if item.id == topic then
          ambiguous = match and match.id == topic
          match, owner = item, tab
        elseif not source and item.id:match("[^/]+$") == topic and not (match and match.id == topic) then
          ambiguous = match ~= nil
          match, owner = item, tab
        end
      end
    end
  end
  if ambiguous then
    c.message = "Several documents match. Choose one from its tab."
    return
  end
  if not match then
    c.message = "Document unavailable"
    return
  end
  c.busy = true
  local data, err = request({ op = "guide", name = owner.name, topic = match.id })
  c.busy = nil
  if not data then
    c.message = err
    return
  end
  c.guide = { text = data.text, scroll = 0 }
end

function Browser:create()
  self.cache.tabs, self.cache.at = {}, 1
  load(self)
  if self.options.topic then
    openGuide(self.cache, self.options.topic)
    if self.cache.guide then
      self.cache.guide.direct = true
    end
  end
end

Browser.methods.dismiss = {
  description = "Close the picker unless an edit or operation is in progress.",
  run = function(self)
    if self.cache.edit or self.cache.busy then
      return { closed = false }
    end
    self:close()
    return { closed = true }
  end,
}

local function save(self, tab, index, draft)
  local c = self.cache
  local text, err, position = model.change(tab.raw or "", index, draft)
  if not text then
    c.message = err
    return
  end
  c.busy = true
  local done, why = request({ op = "save", name = tab.name, previous = tab.raw, text = text })
  if not done then
    c.busy = nil
    c.message = why
    return
  end
  c.edit = nil
  c.message = draft and "Saved" or "Deleted"
  load(self, tab.name, position or index)
  c.busy = nil
end

local function switch(c, index)
  if #c.tabs <= 1 then
    return
  end
  c.at = (index - 1) % #c.tabs + 1
  c.guide, c.message, c.list = nil, nil, nil
end

local function scrollGuide(guide, dy)
  guide.scroll = math.max(0, math.min(guide.scroll + dy, guide.last or 0))
end

local function closeKey(key)
  return key == "esc" or key == "escape"
end

function Browser:key(ev)
  local c = self.cache
  if c.busy then
    return
  end
  local key = ev.key or ""
  local tab = c.tabs[c.at]
  local item = tab and tab.rows[tab.at]
  c.message = nil
  if c.edit then
    if closeKey(key) then
      if c.edit.discard then
        c.edit = nil
      else
        c.edit.discard = true
        c.message = "Esc again to discard this draft"
      end
      return
    end
    c.edit.discard = nil
    local draft = editor.key(c.edit, ev)
    if key == "ctrl+y" then
      local note = draft.note ~= "" and "> " .. draft.note .. "\n" or ""
      self:copy("# " .. draft.group .. "\n\n## " .. draft.name .. "\n" .. note .. "\n" .. draft.body)
      c.message = "Draft copied"
    elseif draft then
      save(self, c.edit.tab, c.edit.index, draft)
    end
    return
  elseif c.search then
    if closeKey(key) then
      filter(tab, c.search.before)
      selectRow(tab, c.search.at)
      c.search = nil
    elseif key == "enter" then
      c.search = nil
    else
      c.search.field:key(ev)
      filter(tab, c.search.field.text)
    end
    return
  elseif c.confirm then
    local action = c.confirm
    c.confirm = nil
    if key == "y" then
      if action == "delete" then
        save(self, tab, item.index)
      else
        c.busy = true
        local result, err = request({ op = "sync", name = tab.name })
        c.message = err or "Synced"
        if result then
          load(self, tab.name, tab.at)
        end
        c.busy = nil
      end
    end
    return
  end
  if key == "tab" or key == "right" then
    switch(c, c.at + 1)
  elseif key == "shift+tab" or key == "left" then
    switch(c, c.at - 1)
  elseif key:match("^[1-9]$") and c.tabs[tonumber(key)] then
    switch(c, tonumber(key))
  elseif closeKey(key) or key == "q" then
    if c.guide then
      if c.guide.direct then
        self:close()
      else
        c.guide = nil
      end
    elseif tab and tab.query ~= "" then
      filter(tab, "")
    else
      self:close()
    end
  elseif c.guide then
    local page = math.max(1, (c.guide.height or 1) - 1)
    local step = ({
      j = 1,
      down = 1,
      k = -1,
      up = -1,
      g = -math.huge,
      home = -math.huge,
      ["shift+g"] = math.huge,
      ["end"] = math.huge,
      d = page,
      space = page,
      pagedown = page,
      u = -page,
      b = -page,
      pageup = -page,
    })[key]
    if step then
      scrollGuide(c.guide, step)
    end
  elseif key == "n" and c.prompts and (not tab or tab.type == "prompts" or not c.prompts.rows) then
    local dest = tab and tab.type == "prompts" and tab or c.prompts
    local selected = dest.rows and dest.rows[dest.at]
    c.edit = editor.open(nil, selected and selected.section or "Prompts")
    c.edit.tab = dest
  elseif not tab then
    return
  elseif key == "/" then
    c.search = { field = rex.tui.field({ text = tab.query }), before = tab.query, at = tab.at }
  elseif key == "j" or key == "down" then
    selectRow(tab, tab.at + 1)
  elseif key == "k" or key == "up" then
    selectRow(tab, tab.at - 1)
  elseif key == "home" or key == "g" then
    selectRow(tab, 1)
  elseif key == "shift+g" or key == "end" then
    selectRow(tab, #tab.rows)
  elseif key == "space" or key == "b" or key == "pageup" or key == "pagedown" then
    if tab.preview then
      local dir = (key == "space" or key == "pagedown") and 1 or -1
      tab.preview:scroll(dir * math.max(1, tab.height - 1))
    end
  elseif not item then
    return
  elseif key == "enter" and tab.type == "markdown" then
    openGuide(c, item.id, tab)
  elseif key == "c" then
    self:copy(tab.type == "prompts" and item.body or item.name)
    c.message = "Copied"
  elseif tab.type == "prompts" then
    if key == "enter" then
      c.busy = true
      local ok, err = paste(self.options.target, item.body)
      if ok then
        self:close()
      else
        c.busy = nil
        c.message = tostring(err)
      end
    elseif key == "e" then
      c.edit = editor.open(item, item.section)
      c.edit.tab = tab
    elseif key == "d" then
      c.confirm = "delete"
    elseif key == "s" and tab.sync then
      c.confirm = "sync"
    end
  end
end

function Browser.on:paste(ev)
  local c = self.cache
  if c.busy then
    return
  end
  if c.edit then
    c.edit.discard, c.message = nil, nil
    editor.insert(c.edit, ev.text)
  elseif c.search then
    c.search.field:insert(clean(ev.text))
    filter(c.tabs[c.at], c.search.field.text)
  end
end

function Browser.on:mouse(ev)
  local c = self.cache
  if c.busy or c.search or c.edit or c.confirm then
    return
  end
  local tab = c.tabs[c.at]
  if ev.kind == "wheel" then
    if c.guide then
      scrollGuide(c.guide, ev.dy)
    elseif tab then
      tab.wheel = tab.wheel + ev.dy
      local steps = tab.wheel > 0 and math.floor(tab.wheel) or math.ceil(tab.wheel)
      if steps ~= 0 then
        local rest = tab.wheel - steps
        if tab.preview and c.list and not c.list:at(ev.x, ev.y) then
          tab.preview:scroll(steps)
        else
          selectRow(tab, tab.at + steps)
        end
        tab.wheel = rest
      end
    end
  elseif ev.kind == "press" or ev.kind == "down" then
    if ev.y == 1 then
      for i, area in pairs(c.areas or {}) do
        if ev.x >= area[1] and ev.x <= area[2] then
          switch(c, i)
        end
      end
    elseif c.list and not c.guide then
      local row = c.list:at(ev.x, ev.y)
      if c.indices then
        row = c.indices[row]
      end
      if row then
        selectRow(tab, row)
      end
    end
  end
end

local function bar(c, frame)
  local labels, total = {}, 0
  c.areas = {}
  for i, t in ipairs(c.tabs) do
    labels[i] = " " .. i .. " " .. clean(t.name) .. " "
    total = total + rex.text.width(labels[i]) + 1
  end
  local width = frame.width
  if total > width + 1 and #c.tabs > 1 then
    width = width - 6
    frame:print_right(1, dim("Tab ↔"))
  end
  local x = 1
  for i, label in ipairs(labels) do
    if total <= frame.width + 1 or i == c.at then
      local text = rex.text.truncate(label, width - x + 1)
      frame:print(x, 1, i == c.at and active(text) or dim(text))
      c.areas[i] = { x, x + rex.text.width(text) - 1 }
      x = x + rex.text.width(text) + 1
    end
  end
end

local function guideView(guide, frame)
  if guide.width ~= frame.width then
    guide.rows = layout(guide.text, frame.width - 2)
    guide.width = frame.width
  end
  guide.height = frame.height
  guide.last = math.max(0, #guide.rows - frame.height)
  scrollGuide(guide, 0)
  local start = math.floor(guide.scroll + 0.5)
  for y = 1, frame.height do
    for _, part in ipairs(guide.rows[start + y] or {}) do
      frame:print(2 + part.x, y, part.text)
    end
  end
end

local function preview(tab, item, frame)
  if not tab.preview then
    local lines = {}
    for line in (item.body .. "\n"):gmatch("([^\n]*)\n") do
      lines[#lines + 1] = clean(line)
    end
    for _, pair in ipairs({ { "When", item.when }, { "How", item.usage }, { "Result", item.result } }) do
      if pair[2] and pair[2] ~= "" then
        lines[#lines + 1] = "\n" .. pair[1] .. "   " .. clean(pair[2])
      end
    end
    tab.preview = rex.tui.text_view({ text = table.concat(lines, "\n"), wrap = true })
  end
  local title, body = frame:cut_top(1)
  title:print(1, 1, accent(rex.text.truncate(clean(item.name), frame.width)))
  tab.height = body.height
  body:text_view(tab.preview)
end

local function groupedList(c, tab, frame)
  local rows, height = tab.rows, frame.height
  local first, used = tab.at, 2
  while first > 1 do
    local cost = rows[first - 1].group == rows[first].group and 1 or 2
    if used + cost > height then
      break
    end
    first, used = first - 1, used + cost
  end
  local spaced = #rows + 2 * tab.groupCount - 1 <= height
  local items, selected = {}, nil
  c.indices = {}
  for i = first, #rows do
    local item = rows[i]
    if i == first or item.group ~= rows[i - 1].group then
      if #items + 2 > height then
        break
      end
      if spaced and i ~= first then
        items[#items + 1] = ""
      end
      items[#items + 1] = accent(" " .. clean(item.group))
    end
    local prefix = "   "
    if item.child then
      prefix = rows[i + 1] and rows[i + 1].child and "    ├ " or "    └ "
    end
    items[#items + 1] = prefix .. clean(item.name)
    c.indices[#items] = i
    if i == tab.at then
      selected = #items
    end
    if #items == height then
      break
    end
  end
  c.list = frame:list({ items = items, selected = selected })
end

local function browser(c, tab, frame)
  local header, content = frame:cut_top(1)
  local item = tab.rows[tab.at]
  local path = item and item.group or "No matches"
  local stacked = content.width < 78
  local listHeight = stacked and math.max(1, math.floor(content.height * 0.44)) or content.height
  local grouped = item and tab.type == "prompts" and listHeight >= 2 and (tab.groups or tab.groupCount > 1)
  if grouped then
    path = tab.groups and item.section or tab.name
  end
  if c.search then
    if not item then
      content:print(1, 1, dim(" No matches"))
    end
    local prefix, field = header:cut_left(3)
    prefix:print(1, 1, accent(" / "))
    field:field(c.search.field)
  else
    local count = (item and tab.at or 0) .. "/" .. #tab.rows
    local text = tab.query ~= "" and ("/" .. tab.query .. "  " .. path) or path
    header:print(1, 1, accent(rex.text.truncate(" " .. clean(text), header.width - #count - 2)))
    header:print_right(1, dim(count .. " "))
  end
  if not item then
    return
  end
  local list = content
  if tab.type ~= "markdown" then
    local detail
    if not stacked then
      local left, right = content:cut_left(math.floor(content.width * 0.43))
      list = left
      local gutter
      gutter, detail = right:cut_left(2)
      for y = 1, gutter.height do
        gutter:print(1, y, dim("│"))
      end
    else
      list, detail = content:cut_top(listHeight)
    end
    preview(tab, item, detail)
  end
  if grouped then
    return groupedList(c, tab, list)
  end
  local function label(row)
    return " " .. clean(row.name)
  end
  local spec = { items = tab.rows, selected = tab.at, row = label }
  if tab.type == "markdown" and list.width >= 48 then
    spec.columns =
      { { title = "Document", width = math.floor(list.width * 0.42) }, { title = "Source", width = "auto" } }
    spec.row = function(row)
      return { label(row), clean(row.when) }
    end
  end
  c.list = list:list(spec)
end

function Browser:draw(frame)
  local c = self.cache
  c.list, c.indices = nil, nil
  if frame.width < 16 or frame.height < 7 then
    frame:print(1, 1, "Resize to 16x7")
    return
  end
  local tabs, main = frame:cut_top(1)
  bar(c, tabs)
  local body, footer = main:cut_bottom(2)
  local tab = c.tabs[c.at]
  local item = tab and tab.rows[tab.at]
  local hints, extra = {}, {}
  local row = hints
  local function hint(key, label)
    row[#row + 1] = { key = key, label = label }
  end
  if c.edit then
    editor.draw(c.edit, body)
    hint("Ctrl+D", "save")
    hint("Ctrl+Y", "copy draft")
    hint("Esc", "cancel")
    hint("Enter", "next / new line")
    hint("↑↓", "line")
  elseif c.guide then
    guideView(c.guide, body)
    hint("Esc", "back")
    hint("j/k", "scroll")
    hint("d/u", "page")
    hint("g/G", "top/end")
    if #c.tabs > 1 then
      extra[1] = { key = "Tab", label = "switch" }
    end
    extra[#extra + 1] = {
      key = math.floor(100 * (c.guide.scroll + body.height) / (c.guide.last + body.height)) .. "%",
      label = "read",
    }
  elseif tab then
    browser(c, tab, body)
    if c.search then
      hint("Enter", "apply")
      hint("Esc", "cancel")
    elseif c.confirm then
      hint("y", "confirm")
      hint("Esc", "cancel")
    else
      if item and tab.type ~= "skills" then
        hint("Enter", tab.type == "markdown" and "open" or "paste")
      end
      if #c.tabs > 1 then
        hint("Tab", "switch")
      end
      hint("/", "search")
      hint("j/k", "select")
      hint("g/G", "first/last")
      hint("Esc", "back")
      if tab.type ~= "markdown" then
        hint("Space/b", "scroll")
      end
      row = extra
      if item then
        hint("c", tab.type == "prompts" and "copy" or "copy name")
      end
      if tab.type == "prompts" or (c.prompts and not c.prompts.rows) then
        hint("n", "new")
      end
      if item and tab.type == "prompts" then
        hint("e", "edit")
        hint("d", "delete")
        if tab.sync then
          hint("s", "sync")
        end
      end
    end
  else
    body:print(1, 1, "No entries")
    if c.prompts then
      hint("n", "new prompt")
    end
    hint("Esc", "close")
  end
  local message = c.message
  if c.confirm then
    message = c.confirm == "delete" and "Delete " .. item.name .. "?"
      or "Commit prompts, merge and push this branch?"
  end
  footer:row(1):hints(hints)
  if message then
    footer:print(1, 2, warning(rex.text.truncate(clean(message), footer.width)))
  elseif #extra > 0 then
    footer:row(2):hints(extra)
  end
end
