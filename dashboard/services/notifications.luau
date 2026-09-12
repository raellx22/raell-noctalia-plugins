--!nonstrict

local M = {}
local historyFile = nil
local lastMtime = -1
local reading = false
local LIMIT = 20

local function path()
  if historyFile ~= nil then return historyFile end
  local dataDir = noctalia.pluginDataDir()
  if dataDir == nil then return nil end
  local stateDir = string.match(dataDir, "^(.*)/plugins/data/")
  if stateDir == nil then return nil end
  historyFile = stateDir .. "/notification_history.json"
  return historyFile
end

local function apply(snapshot, contents, publish)
  local decoded = noctalia.json.decode(contents)
  if type(decoded) ~= "table" or type(decoded.entries) ~= "table" then return end
  local items = {}
  for index = #decoded.entries, 1, -1 do
    local entry = decoded.entries[index]
    local note = type(entry) == "table" and entry.notification or nil
    if type(note) == "table" then
      local icon = type(note.icon) == "string" and note.icon or ""
      if string.sub(icon, 1, 1) ~= "/" then icon = "" end
      table.insert(items, {
        id = note.id or 0,
        app = note.app_name or "",
        summary = note.summary or "",
        body = note.body or "",
        urgency = note.urgency or "normal",
        receivedMs = note.received_wall_ms or 0,
        active = entry.active == true,
        icon = icon,
      })
      if #items >= LIMIT then break end
    end
  end
  snapshot.notifications = items
  publish()
end

function M.invalidate()
  lastMtime = -1
end

function M.poll(snapshot, publish)
  local filename = path()
  if filename == nil or reading then return end
  local info = noctalia.fileInfo(filename)
  if info == nil then
    if #snapshot.notifications > 0 then snapshot.notifications = {}; publish() end
    return
  end
  if info.mtime == lastMtime then return end
  lastMtime = info.mtime
  reading = true
  local accepted = noctalia.readFileAsync(filename, function(contents)
    reading = false
    if contents ~= nil then apply(snapshot, contents, publish) end
  end)
  if not accepted then reading = false end
end

return M
