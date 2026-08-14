--!nonstrict
-- Owns all external polling. Panels and bar widgets only consume this plain state.

local snapshot = {
  media = { active = false },
  audio = { output = 0, input = 0, outputMuted = false, inputMuted = false },
  toggles = { wifi = false, bluetooth = false, dnd = false, caffeine = false },
  capture = { state = "idle", output = "", format = "" },
  weather = { ready = false },
  disks = {},
  history = { cpu = {}, ram = {}, gpu = {} },
  session = {
    desktop = noctalia.getenv("XDG_CURRENT_DESKTOP") or noctalia.getenv("XDG_SESSION_DESKTOP") or "Wayland",
  },
  profile = { avatarFrames = {}, coverFrames = {}, frameIntervalMs = 100 },
  notifications = {},
}

local pendingArtUrl = nil
local lastWeatherAt = 0
local lastAvatarPath = nil
local lastCoverPath = nil
local runQueue = {}
local activeRuns = 0
local MAX_ACTIVE_RUNS = 4
local NOTIFICATION_LIMIT = 20
local notificationHistoryFile = nil
local lastNotificationMtime = -1

local function clamp(value, low, high)
  return math.max(low, math.min(high, value))
end

local function push(history, value)
  table.insert(history, clamp(tonumber(value) or 0, 0, 1))
  if #history > 60 then
    table.remove(history, 1)
  end
end

local function publish()
  noctalia.state.set("dashboard.snapshot", snapshot)
end

local function shellQuote(value)
  return "'" .. string.gsub(value, "'", "'\\''") .. "'"
end

local function pumpRunQueue()
  while activeRuns < MAX_ACTIVE_RUNS and #runQueue > 0 do
    local item = table.remove(runQueue, 1)
    activeRuns += 1
    local launched = noctalia.runAsync(item.command, function(result)
      activeRuns -= 1
      if item.callback ~= nil then
        item.callback(result.exitCode == 0, result.stdout or "", result.stderr or "")
      end
      pumpRunQueue()
    end)
    if not launched then
      activeRuns -= 1
      if item.callback ~= nil then
        item.callback(false, "", "command could not be started")
      end
    end
  end
end

local function run(command, callback)
  table.insert(runQueue, { command = command, callback = callback })
  pumpRunQueue()
end

local function statusBool(command, key)
  run("noctalia msg " .. command, function(ok, stdout)
    if ok then
      local value = string.lower(stdout)
      snapshot.toggles[key] = string.find(value, "enabled", 1, true) ~= nil
        or string.find(value, "true", 1, true) ~= nil
        or string.find(value, "on", 1, true) ~= nil
    end
    publish()
  end)
end

local function updateAlbumArt(url)
  if url == nil or url == "" or url == pendingArtUrl then
    return
  end
  pendingArtUrl = url
  if string.sub(url, 1, 7) == "file://" then
    snapshot.media.artPath = string.sub(url, 8)
    pendingArtUrl = nil
    publish()
    return
  end
  if string.sub(url, 1, 8) ~= "https://" and string.sub(url, 1, 7) ~= "http://" then
    pendingArtUrl = nil
    return
  end
  local dir = noctalia.pluginDataDir()
  if dir == nil then
    pendingArtUrl = nil
    return
  end
  local target = dir .. "/album-art"
  noctalia.download(url, target, function(ok)
    if pendingArtUrl == url then
      pendingArtUrl = nil
      if ok then
        snapshot.media.artPath = target
      end
      publish()
    end
  end)
end
local function prepareProfileGif(kind, path)
  local framesKey = kind .. "Frames"
  snapshot.profile[kind .. "Path"] = path or ""
  snapshot.profile[framesKey] = {}
  if path == nil or path == "" or string.lower(string.sub(path, -4)) ~= ".gif" then
    publish()
    return
  end
  local directory = noctalia.pluginDataDir()
  if directory == nil then
    noctalia.notifyError("Raell Dashboard", "Unable to create the GIF frame directory")
    publish()
    return
  end
  local prefix = "profile-" .. kind
  local outputPattern = directory .. "/" .. prefix .. "-%03d.png"
  local cleanupBase = shellQuote(directory .. "/" .. prefix)
  local command = "rm -f " .. cleanupBase .. "-*.webp " .. cleanupBase .. "-*.png"
    .. " && /usr/bin/ffmpeg -hide_banner -loglevel error -y -i " .. shellQuote(path)
    .. " -vf fps=10 -frames:v 120 " .. shellQuote(outputPattern)
  run(command, function(ok, _, stderr)
    if snapshot.profile[kind .. "Path"] ~= path then return end
    if ok then
      local frames = {}
      for index = 1, 120 do
        local framePath = string.format("%s/%s-%03d.png", directory, prefix, index)
        if not noctalia.fileExists(framePath) then break end
        table.insert(frames, framePath)
      end
      snapshot.profile[framesKey] = frames
    else
      noctalia.notify("Raell Dashboard", "GIF " .. kind .. ": " .. (stderr ~= "" and stderr or "ffmpeg failed"))
    end
    publish()
  end)
end

local function pollProfileAssets()
  local avatar = noctalia.getConfig("avatar_path") or ""
  if avatar ~= lastAvatarPath then
    lastAvatarPath = avatar
    prepareProfileGif("avatar", noctalia.expandPath(avatar))
  end
  local cover = noctalia.getConfig("profile_cover_path") or ""
  if cover ~= lastCoverPath then
    lastCoverPath = cover
    prepareProfileGif("cover", noctalia.expandPath(cover))
  end
end

-- The host persists its notification list to <state>/notification_history.json.
-- pluginDataDir() is <state>/plugins/data/<author>/<plugin>, so the state root is
-- derived from it instead of hardcoding a path that NOCTALIA_STATE_HOME can move.
local function notificationHistoryPath()
  if notificationHistoryFile ~= nil then
    return notificationHistoryFile
  end
  local dataDir = noctalia.pluginDataDir()
  if dataDir == nil then
    return nil
  end
  local stateDir = string.match(dataDir, "^(.*)/plugins/data/")
  if stateDir == nil then
    return nil
  end
  notificationHistoryFile = stateDir .. "/notification_history.json"
  return notificationHistoryFile
end

local function pollNotifications()
  local path = notificationHistoryPath()
  if path == nil then
    return
  end
  local info = noctalia.fileInfo(path)
  if info == nil then
    if #snapshot.notifications > 0 then
      snapshot.notifications = {}
      publish()
    end
    return
  end
  if info.mtime == lastNotificationMtime then
    return
  end
  lastNotificationMtime = info.mtime
  local contents = noctalia.readFile(path)
  if contents == nil then
    return
  end
  local decoded = noctalia.json.decode(contents)
  if type(decoded) ~= "table" or type(decoded.entries) ~= "table" then
    return
  end
  local items = {}
  local entries = decoded.entries
  for index = #entries, 1, -1 do
    local entry = entries[index]
    local note = type(entry) == "table" and entry.notification or nil
    if type(note) == "table" then
      local icon = type(note.icon) == "string" and note.icon or ""
      if string.sub(icon, 1, 1) ~= "/" then
        icon = ""
      end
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
      if #items >= NOTIFICATION_LIMIT then
        break
      end
    end
  end
  snapshot.notifications = items
  publish()
end


local function pollMedia()
  run("playerctl status 2>/dev/null", function(ok, stdout)
    if not ok then
      snapshot.media = { active = false }
      publish()
      return
    end
    snapshot.media.active = true
    snapshot.media.status = noctalia.string.trim(stdout)
    run("playerctl metadata --format '{{artist}}RAELLSEP{{title}}RAELLSEP{{album}}RAELLSEP{{mpris:artUrl}}RAELLSEP{{mpris:length}}' 2>/dev/null", function(metadataOk, metadata)
      if metadataOk then
        local artist, title, album, art, duration = string.match(metadata, "^(.-)RAELLSEP(.-)RAELLSEP(.-)RAELLSEP(.-)RAELLSEP([^\\n\\r]*)")
        snapshot.media.artist = noctalia.string.trim(artist or "")
        snapshot.media.title = noctalia.string.trim(title or "")
        snapshot.media.album = noctalia.string.trim(album or "")
        snapshot.media.duration = (tonumber(duration) or 0) / 1000000
        updateAlbumArt(noctalia.string.trim(art or ""))
      end
      publish()
    end)
    run("playerctl position 2>/dev/null", function(positionOk, position)
      if positionOk then snapshot.media.position = tonumber(position) or 0 end
      publish()
    end)
  end)
end

local function pollAudio()
  run("wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null", function(ok, stdout)
    if ok then
      local volume = tonumber(string.match(stdout, "([0-9]+%.?[0-9]*)")) or 0
      snapshot.audio.output = clamp(volume, 0, 1)
      snapshot.audio.outputMuted = string.find(stdout, "MUTED", 1, true) ~= nil
    end
    publish()
  end)
  run("wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null", function(ok, stdout)
    if ok then
      local volume = tonumber(string.match(stdout, "([0-9]+%.?[0-9]*)")) or 0
      snapshot.audio.input = clamp(volume, 0, 1)
      snapshot.audio.inputMuted = string.find(stdout, "MUTED", 1, true) ~= nil
    end
    publish()
  end)
end

local function pollBrightness()
  run("brightnessctl -m 2>/dev/null", function(ok, stdout)
    if ok then
      local percent = tonumber(string.match(stdout, ",([0-9]+)%%"))
      if percent ~= nil then
        snapshot.brightness = clamp(percent, 0, 100)
      end
    end
    publish()
  end)
end

local function pollCapture()
  local directory = noctalia.pluginDir()
  if directory == nil then
    return
  end
  run("bash " .. shellQuote(directory .. "/scripts/capture.sh") .. " status", function(ok, stdout)
    if ok then
      local state, output, format = string.match(stdout, "([^|]*)|([^|]*)|([^\\n\\r]*)")
      snapshot.capture = { state = state or "idle", output = output or "", format = format or "" }
    else
      snapshot.capture = { state = "idle", output = "", format = "" }
    end
    publish()
  end)
end

local function pollSystem()
  local stats = noctalia.systemStats()
  snapshot.system = stats
  if stats ~= nil then
    push(snapshot.history.cpu, (stats.cpu.usagePercent or 0) / 100)
    push(snapshot.history.ram, (stats.ram.usagePercent or 0) / 100)
    if stats.gpu.usagePercent ~= nil then
      push(snapshot.history.gpu, stats.gpu.usagePercent / 100)
    end
    snapshot.network = {
      down = stats.net.rxBytesPerSec or 0,
      up = stats.net.txBytesPerSec or 0,
    }
  end

  snapshot.disks = {}
  if noctalia.getConfig("show_disks") then
    for _, mount in ipairs(noctalia.diskMounts()) do
      local disk = noctalia.diskStats(mount.path)
      if disk ~= nil then
        table.insert(snapshot.disks, {
          path = mount.path,
          usage = disk.usagePercent,
          totalBytes = disk.totalBytes,
          freeBytes = disk.freeBytes,
        })
      end
    end
  end
  publish()
end

local function weatherCodeText(code)
  local labels = {
    [0] = "Clear",
    [1] = "Mostly clear",
    [2] = "Partly cloudy",
    [3] = "Overcast",
    [45] = "Fog",
    [48] = "Rime fog",
    [51] = "Drizzle",
    [61] = "Rain",
    [71] = "Snow",
    [80] = "Rain showers",
    [95] = "Thunderstorm",
  }
  return labels[code] or "Weather"
end

local function pollWeather()
  if not noctalia.getConfig("show_weather") then
    snapshot.weather = { ready = false }
    return
  end
  local now = noctalia.nowMs()
  local minutes = tonumber(noctalia.getConfig("weather_refresh_minutes")) or 15
  if now - lastWeatherAt < minutes * 60000 then
    return
  end
  lastWeatherAt = now
  local latitude = tonumber(noctalia.getConfig("weather_latitude")) or 0
  local longitude = tonumber(noctalia.getConfig("weather_longitude")) or 0
  local url = "https://api.open-meteo.com/v1/forecast?latitude=" .. latitude
    .. "&longitude=" .. longitude
    .. "&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m"
    .. "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset&timezone=auto"
  noctalia.http({ url = url }, function(response)
    if not response.ok or response.status ~= 200 then
      snapshot.weather = { ready = false }
      publish()
      return
    end
    local decoded = noctalia.json.decode(response.body)
    if type(decoded) ~= "table" or type(decoded.current) ~= "table" then
      snapshot.weather = { ready = false }
      publish()
      return
    end
    local current = decoded.current
    local daily = decoded.daily or {}
    local forecast = {}
    for index, date in ipairs(daily.time or {}) do
      table.insert(forecast, {
        date = date,
        code = daily.weather_code and daily.weather_code[index] or 0,
        high = daily.temperature_2m_max and daily.temperature_2m_max[index] or 0,
        low = daily.temperature_2m_min and daily.temperature_2m_min[index] or 0,
      })
    end
    snapshot.weather = {
      ready = true,
      location = noctalia.getConfig("weather_location") or "",
      temperature = current.temperature_2m or 0,
      apparent = current.apparent_temperature or 0,
      humidity = current.relative_humidity_2m or 0,
      wind = current.wind_speed_10m or 0,
      code = current.weather_code or 0,
      condition = weatherCodeText(current.weather_code or 0),
      sunrise = daily.sunrise and daily.sunrise[1] or "",
      sunset = daily.sunset and daily.sunset[1] or "",
      forecast = forecast,
    }
    publish()
  end)
end

local function runAction(command)
  run(command, function()
    update()
  end)
end

function onConfigChanged()
  lastWeatherAt = 0
  update()
end

function update()
  pollSystem()
  pollMedia()
  pollAudio()
  pollBrightness()
  pollCapture()
  statusBool("wifi-status", "wifi")
  statusBool("bluetooth-status", "bluetooth")
  statusBool("notification-dnd-status", "dnd")
  statusBool("caffeine-status", "caffeine")
  pollProfileAssets()
  pollNotifications()
  pollWeather()
end

noctalia.state.watch("dashboard.command", function(command)
  if type(command) ~= "table" or type(command.kind) ~= "string" then
    return
  end
  local kind = command.kind
  if kind == "media-toggle" then runAction("noctalia msg media toggle")
  elseif kind == "media-next" then runAction("noctalia msg media next")
  elseif kind == "media-previous" then runAction("noctalia msg media previous")
  elseif kind == "volume" then runAction("noctalia msg volume-set " .. math.floor(clamp(tonumber(command.value) or 0, 0, 100)))
  elseif kind == "volume-mute" then runAction("noctalia msg volume-mute")
  elseif kind == "mic-volume" then runAction("noctalia msg mic-volume-set " .. math.floor(clamp(tonumber(command.value) or 0, 0, 100)))
  elseif kind == "mic-mute" then runAction("noctalia msg mic-mute")
  elseif kind == "brightness" then runAction("noctalia msg brightness-set current " .. math.floor(clamp(tonumber(command.value) or 0, 0, 100)))
  elseif kind == "wifi-toggle" then runAction("noctalia msg wifi-toggle")
  elseif kind == "bluetooth-toggle" then runAction("noctalia msg bluetooth-toggle")
  elseif kind == "dnd-toggle" then runAction("noctalia msg notification-dnd-toggle")
  elseif kind == "caffeine-toggle" then runAction("noctalia msg caffeine-toggle")
  elseif kind == "theme-toggle" then runAction("noctalia msg theme-mode-toggle")
  elseif kind == "power-cycle" then runAction("noctalia msg power-cycle")
  elseif kind == "capture-gif" or kind == "capture-mp4" then
    local directory = noctalia.pluginDir()
    if directory ~= nil then
      local format = kind == "capture-gif" and "gif" or "mp4"
      runAction("bash " .. shellQuote(directory .. "/scripts/capture.sh") .. " start " .. format)
    end
  elseif kind == "capture-stop" then
    local directory = noctalia.pluginDir()
    if directory ~= nil then runAction("bash " .. shellQuote(directory .. "/scripts/capture.sh") .. " stop") end
  elseif kind == "screenshot-area" then runAction("grim -g \"$(slurp)\" - | wl-copy")
  elseif kind == "screenshot-screen" then runAction("grim - | wl-copy")
  elseif kind == "clear-notifications" then runAction("noctalia msg notification-clear-active")
  elseif kind == "clear-history" then
    lastNotificationMtime = -1
    runAction("noctalia msg notification-clear-history")
  elseif kind == "open-notifications" then runAction("noctalia msg panel-open control-center notifications")
  elseif kind == "open-wallpaper" then runAction("noctalia msg panel-toggle wallpaper")
  end
end)

noctalia.setUpdateInterval(2000)
update()
