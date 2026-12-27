local sync = dofile("lua/cheatsheets/sync.lua")
local commands = {}
local fail
rex = {
  fs = {
    stat = function()
      return { size = 10 }
    end,
  },
  exec = function(argv)
    local command = argv[5]
    if command == "-c" then
      command = argv[7]
    end
    commands[#commands + 1] = command
    if command == fail then
      return nil, "command failed"
    end
    if argv[6] == "-q" or command == "diff" then
      return { ok = false, code = 1 }
    end
    if command == "add" or command == "commit" then
      assert(argv[#argv - 1] == "--" and argv[#argv] == "prompts.md")
    end
    return { ok = true }
  end,
}
assert(sync("/test/prompts.md").synced and commands[#commands] == "push")
for _, stop in ipairs({ "fetch", "add", "commit", "merge" }) do
  fail = stop
  commands = {}
  assert(sync("/test/prompts.md").error)
  assert(not table.concat(commands, " "):find("push"))
end
print("Git sync checks passed with a test double")
