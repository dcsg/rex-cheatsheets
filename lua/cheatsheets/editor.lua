local M = {}
local clean = require("cheatsheets.model").clean
local title = rex.tui.style({ fg = "cyan", bold = true })

function M.open(item, group)
  local fields = {}
  local function add(label, text)
    fields[#fields + 1] = { label = label, field = rex.tui.field({ text = text or "" }) }
  end
  add("Section", group)
  add("Name", item and item.name)
  add("When", item and item.note)
  for line in ((item and item.body or "") .. "\n"):gmatch("([^\n]*)\n") do
    add("Prompt", line)
  end
  return { fields = fields, at = item and 2 or 1, index = item and item.index }
end

function M.draw(edit, frame)
  local first = math.max(1, edit.at - frame.height + 1)
  for i = first, math.min(#edit.fields, first + frame.height - 1) do
    local line = edit.fields[i]
    local label, value = frame:row(i - first + 1):cut_left(10)
    label:print(1, 1, i == edit.at and title("> " .. line.label) or "  " .. line.label)
    if i == edit.at then
      value:field(line.field)
    else
      value:print(1, 1, rex.text.truncate(clean(line.field.text), value.width))
    end
  end
end

function M.insert(edit, text)
  text = text:gsub("\r\n?", "\n")
  if edit.at < 4 then
    text = text:gsub("\n", " ")
  end
  local first = true
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do
    if not first then
      M.key(edit, { key = "enter" })
    end
    edit.fields[edit.at].field:insert(line)
    first = false
  end
end

function M.key(edit, ev)
  local at, fields = edit.at, edit.fields
  local key = ev.key
  local first = edit.index and 2 or 1
  if key == "ctrl+d" or key == "ctrl+y" then
    local body = {}
    for i = 4, #fields do
      body[#body + 1] = fields[i].field.text
    end
    return {
      group = fields[1].field.text,
      name = fields[2].field.text,
      note = fields[3].field.text,
      body = table.concat(body, "\n"),
    }
  elseif key == "shift+tab" or key == "up" then
    edit.at = math.max(first, at - 1)
  elseif key == "tab" or key == "down" then
    edit.at = math.min(at + 1, #fields)
  elseif key == "enter" then
    if at >= 4 then
      local field = fields[at].field
      local before = field.text
      field:key({ key = "ctrl+k" })
      local nextLine = rex.tui.field({ text = before:sub(#field.text + 1) })
      nextLine:key({ key = "home" })
      table.insert(fields, at + 1, { label = "Prompt", field = nextLine })
    end
    edit.at = at + 1
  elseif key == "backspace" and at > 4 and fields[at].field.text == "" then
    table.remove(fields, at)
    edit.at = at - 1
  else
    fields[at].field:key(ev)
  end
end

return M
