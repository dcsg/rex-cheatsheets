local model = require("cheatsheets.model")
local heading = rex.tui.style({ fg = "cyan", bold = true })
local bold = rex.tui.style({ bold = true })
local code = rex.tui.style({ fg = "yellow" })
local function plain(s)
  return s
end

local function layout(raw, width)
  local rows, fenced = {}, nil
  local function line(text, indent, base)
    if indent >= width - 1 then
      indent = 0
    end
    local row, used = {}, 0
    local function flush()
      rows[#rows + 1] = row
      row, used = {}, indent
    end
    local function span(s, style)
      for spaces, word in s:gmatch("(%s*)(%S+)") do
        local size = rex.text.width(word)
        if used + #spaces + size > width then
          if #row > 0 then
            flush()
          end
        else
          used = used + #spaces
        end
        local parts = size > width - indent and rex.text.wrap(word, width - indent) or { word }
        for i, part in ipairs(parts) do
          if i > 1 then
            flush()
          end
          row[#row + 1] = { x = used, text = style(part) }
          used = used + rex.text.width(part)
        end
      end
      if s:match("%s$") then
        used = used + 1
      end
    end
    local start = 1
    while not fenced do
      local a, _, marker = text:find("([*`])", start)
      if not a then
        break
      end
      if marker == "*" then
        marker = "**"
      end
      local first = a + #marker
      local last = text:find(marker, first, true)
      if not last or text:sub(a, first - 1) ~= marker then
        break
      end
      span(text:sub(start, a - 1), base)
      span(text:sub(first, last - 1), marker == "**" and bold or code)
      start = last + #marker
    end
    span(text:sub(start), base)
    flush()
  end

  for raw_line in (raw:gsub("\n$", "") .. "\n"):gmatch("(.-)\n") do
    local s = raw_line:gsub("\27%[[0-?]*[ -/]*[@-~]", ""):gsub("\t", "    ")
    s = s:gsub("[%z\1-\31\127]", ""):gsub("\194[\128-\159]", "")
    local previous = fenced
    fenced = model.fence(s, previous)
    if previous == fenced then
      if fenced then
        line(s, 0, code)
      elseif s:match("^#+ ") then
        line(s:gsub("^#+ ", ""), 0, heading)
      else
        local prefix = s:match("^%d+%. ") or s:match("^%- ") or ""
        line(s, #prefix, plain)
      end
    end
  end
  if #rows == 0 then
    rows[1] = {}
  end
  return rows
end

return layout
