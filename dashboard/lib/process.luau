--!nonstrict
-- Small direct-process adapter.  API 24's argv form keeps dynamic values out of
-- /bin/sh and lets Noctalia own process lifetime and output limits.

local M = {}
local queue = {}
local active = 0
local MAX_ACTIVE = 6

local function pump()
  while active < MAX_ACTIVE and #queue > 0 do
    local item = table.remove(queue, 1)
    active += 1
    local accepted = noctalia.runAsync(item.argv, function(result)
      active -= 1
      if item.callback ~= nil then
        item.callback(result.exitCode == 0, result.stdout or "", result.stderr or "", result)
      end
      pump()
    end, item.timeoutMs)
    if not accepted then
      active -= 1
      if item.callback ~= nil then
        item.callback(false, "", "process could not be started", {
          exitCode = -1,
          stdout = "",
          stderr = "process could not be started",
          timedOut = false,
        })
      end
    end
  end
end

function M.run(argv, callback, timeoutMs)
  if type(argv) ~= "table" or #argv == 0 then return false end
  table.insert(queue, { argv = argv, callback = callback, timeoutMs = timeoutMs })
  pump()
  return true
end

function M.detached(argv)
  return noctalia.runAsync(argv)
end

return M
