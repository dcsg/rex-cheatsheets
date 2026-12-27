local terminal = "com.superlogical.terminal"

return function(target, text)
  if not target then
    return nil, "No pane to paste into"
  end
  if not text or not text:find("%S") then
    return nil, "Nothing to paste"
  end
  if text:find("[%z\1-\8\11\12\14-\31\127]") or text:find("\194[\128-\159]") then
    return nil, "Remove control characters before pasting"
  end
  local info, err = rex.block.call(terminal, "modes", { block_id = target })
  if not info then
    return nil, err
  end
  local bracketed = false
  for _, mode in ipairs(info.modes or {}) do
    if mode.number == 2004 and not mode.ansi then
      bracketed = mode.set
    end
  end
  if not bracketed and text:find("[\r\n]") then
    return nil, "That pane would run each line. Press c to copy."
  end
  return rex.block.call(terminal, "input", { block_id = target, parts = { { paste = text } } })
end
