package.path = "lua/?.lua;" .. package.path
rex = {
  tui = {
    style = function(style)
      return function(text)
        return { text = text, style = style }
      end
    end,
  },
  text = {
    width = function(text)
      return #text
    end,
    wrap = function(s, width)
      local result = {}
      for i = 1, #s, width do
        result[#result + 1] = s:sub(i, i + width - 1)
      end
      return result
    end,
  },
}
local layout = require("cheatsheets.markdown")
local styles = {}
local function draw(text, width)
  local lines = {}
  for i, row in ipairs(layout(text, width)) do
    local output = ""
    for _, part in ipairs(row) do
      local value = part.text
      if type(value) == "table" then
        styles[value.text], value = value.style, value.text
      end
      assert(part.x >= #output and part.x + #value <= width and not value:find("%c"))
      output = output .. (" "):rep(part.x - #output) .. value
    end
    lines[i] = output
  end
  return lines
end
local guide = [[# Quickstart
- **Save** with `quickstart save`
~~~
  +-- literal **diagram**
~~~
## Find a file
Open a file by name
Averylongwordthatwillwrap
Last line]]
local lines = draw(guide, 42)
assert(lines[1] == "Quickstart" and lines[2] == "- Save with quickstart save")
assert(lines[3] == "  +-- literal **diagram**" and lines[4] == "Find a file")
assert(styles.Quickstart.bold and styles.Save.bold and styles.quickstart.fg)
assert(draw(guide, 14)[3] == "  quickstart")
for width = 10, 80 do
  draw(guide, width)
  local sanitized = draw("\27[31mred\27[0m\n              ---- save -->\n\27]52;BAD\7", width)
  assert(sanitized[1] == "red")
end
print("Markdown styling, fences, wrapping and controls passed")
