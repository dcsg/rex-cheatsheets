local M = {}

function M.clean(s)
  return (s:gsub("\27%[[0-?]*[ -/]*[@-~]", ""):gsub("[%z\1-\31\127]", " "):gsub("\194[\128-\159]", ""))
end

function M.fence(line, mark)
  local run, tail = line:match("^ *(```+)(.*)$")
  if not run then
    run, tail = line:match("^ *(~~~+)(.*)$")
  end
  if not run then
    return mark
  end
  if not mark then
    if run:sub(1, 1) == "~" or not tail:find("`") then
      return run
    end
  elseif run:sub(1, #mark) == mark and tail:match("^%s*$") then
    return nil
  end
  return mark
end

function M.prompts(raw)
  local rows, groups, current, mark = {}, {}
  local group = "Prompts"
  local function finish(pos)
    if not current then
      return
    end
    current.stop = pos
    local body = raw:sub(current.start, pos - 1):gsub("\r\n", "\n"):gsub("^%s*\n", "")
    local note = body:match("^> ([^\n]*)")
    if note then
      body = body:sub(#note + 3):gsub("^%s*\n", "")
    end
    current.note = note or ""
    current.body = body:gsub("%s+$", "")
    local when, result, usage = current.note:match("^(.-) | (.-) | (.*)$")
    if not when then
      when, result = current.note:match("^(.-) | (.*)$")
    end
    current.when, current.result, current.usage = when or current.note, result, usage
    current = nil
  end
  for pos, line, nextpos in (raw .. "\n"):gmatch("()([^\n]*)\n()") do
    local text = line:gsub("\r$", "")
    local first = pos
    if pos == 1 and text:sub(1, 3) == "\239\187\191" then
      first, text = 4, text:sub(4)
    end
    mark = M.fence(text, mark)
    if not mark and text:match("^##? ") then
      finish(first)
      if text:match("^# ") then
        groups[group] = first
        group = text:sub(3)
      else
        current = { name = text:sub(4), group = group, first = first, start = nextpos, index = #rows + 1 }
        rows[#rows + 1] = current
      end
    end
  end
  finish(#raw + 1)
  groups[group] = #raw + 1
  return rows, groups, mark
end

function M.change(raw, index, draft)
  local old, groups, open = M.prompts(raw)
  if open then
    return nil, "Close the open code fence first"
  end
  local original = old[index]
  if index and not original then
    return nil, "Prompt no longer exists"
  end
  if not draft then
    local before = raw:sub(1, original.first - 1)
    if original.stop == #raw + 1 then
      before = before:gsub("(\r?\n)\r?\n$", "%1")
    end
    return before .. raw:sub(original.stop)
  end
  local group = original and original.group or draft.group
  local name, note, body = draft.name, draft.note or "", draft.body
  if not (group:find("%S") and name:find("%S") and body:find("%S")) then
    return nil, "Enter a section, a name and a prompt"
  end
  if (group .. name .. note):find("%c") then
    return nil, "Use one line for each heading and note"
  end
  local nl = raw:find("\r\n", 1, true) and "\r\n" or "\n"
  local first = original and original.first or groups[group] or #raw + 1
  local before = raw:sub(1, first - 1)
  local after = raw:sub(original and original.stop or first)
  if #before > 0 and before:sub(-1) ~= "\n" then
    before = before .. nl
  end
  if not original and #before > 0 and before:sub(-2 * #nl) ~= nl .. nl then
    before = before .. nl
  end
  if not groups[group] then
    before = before .. "# " .. group .. nl .. nl
  end
  local heading = "## " .. name .. nl .. (note ~= "" and "> " .. note .. nl or "")
  body = body:gsub("\r\n", "\n"):gsub("^%s*\n", ""):gsub("%s+$", "")
  local updated = before .. heading .. nl .. body:gsub("\n", nl) .. nl .. (#after > 0 and nl or "") .. after
  local new, _, unclosed = M.prompts(updated)
  if not unclosed and #new == #old + (original and 0 or 1) then
    for i, item in ipairs(new) do
      if
        item.first == #before + 1
        and item.body == body
        and item.name == name
        and item.group == group
        and item.note == note
      then
        return updated, nil, i
      end
    end
  end
  return nil, "Check headings, quotes and code fences in the prompt"
end

function M.skills(raw)
  local rows, section, group = {}, "", ""
  for line in raw:gmatch("[^\r\n]+") do
    if line:match("^@ ") then
      section, group = line:sub(3), ""
    elseif line:match("^# ") then
      group = line:match("^# ([^|]*)")
    else
      local name, when, body = line:match("^([^|]+)|([^|]*)|(.*)$")
      if name then
        rows[#rows + 1] = {
          name = name,
          when = when,
          body = body,
          group = section .. (group ~= "" and " / " .. group or ""),
        }
      end
    end
  end
  return rows
end

return M
