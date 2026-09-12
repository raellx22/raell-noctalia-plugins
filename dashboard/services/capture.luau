--!nonstrict

local process = require("../lib/process.luau")
local M = {}
local busy = false

local function scriptPath()
  local directory = noctalia.pluginDir()
  return directory and (directory .. "/scripts/capture.sh") or nil
end

function M.poll(snapshot, publish)
  if busy or not noctalia.getConfig("show_capture") then return end
  local script = scriptPath()
  if script == nil then return end
  busy = true
  process.run({ "bash", script, "status" }, function(ok, stdout)
    busy = false
    if ok then
      local state, output, captureFormat = string.match(stdout, "([^|]*)|([^|]*)|([^\n\r]*)")
      snapshot.capture = {
        state = state ~= "" and state or "idle",
        output = output or "",
        format = captureFormat or "",
      }
    else
      snapshot.capture = { state = "idle", output = "", format = "" }
    end
    publish()
  end)
end

function M.run(action, captureFormat, callback)
  local script = scriptPath()
  if script == nil then
    if callback then callback(false) end
    return false
  end
  local argv = { "bash", script, action }
  if captureFormat ~= nil then table.insert(argv, captureFormat) end
  return process.run(argv, function(ok, stdout, stderr)
    if callback then callback(ok, stdout, stderr) end
  end)
end

return M
