local paste = dofile("lua/cheatsheets/paste.lua")
local bracketed, sent, fail
rex = {
  block = {
    call = function(_, method, args)
      assert(args.block_id == "target")
      if method == "modes" then
        if fail then
          return nil, "pane closed"
        end
        return { modes = { { number = 2004, set = true, ansi = true }, { number = 2004, set = bracketed } } }
      end
      assert(method == "input" and #args.parts == 1)
      sent = args.parts[1].paste
      return {}
    end,
  },
}
assert(not paste(nil, "no pane"))
assert(not paste("target", "first\nsecond"))
assert(not sent)
bracketed = true
assert(not paste("target", "malicious\27[201~\nexit"))
assert(not sent)
assert(paste("target", "first\nsecond"))
assert(sent == "first\nsecond")
sent, fail = nil, true
assert(not paste("target", "closed"))
assert(not sent)
print("Safe paste checks passed")
