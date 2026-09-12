--!nonstrict
-- Data/service orchestrator. Collectors own their polling details; UI scripts
-- only consume dashboard.snapshot and publish dashboard.command intents.

local process = require("./lib/process.luau")
local format = require("./lib/format.luau")
local compositor = require("./lib/profile_compositor.luau")
local systemStats = require("./services/system_stats.luau")
local devices = require("./services/devices.luau")
local media = require("./services/media.luau")
local notifications = require("./services/notifications.luau")
local weather = require("./services/weather.luau")
local capture = require("./services/capture.luau")

local snapshot = {
  media = { active = false },
  audio = {
    output = 0,
    input = 0,
    outputMuted = false,
    inputMuted = false,
    outputAvailable = false,
    inputAvailable = false,
  },
  toggles = {
    wifi = false,
    bluetooth = false,
    dnd = false,
    caffeine = false,
    caffeineKnown = false,
  },
  capture = { state = "idle", output = "", format = "" },
  weather = { ready = false, loading = false },
  disks = {},
  history = { cpu = {}, ram = {}, gpu = {} },
  network = { down = 0, up = 0, interfaces = {} },
  session = {
    desktop = noctalia.getenv("XDG_CURRENT_DESKTOP")
      or noctalia.getenv("XDG_SESSION_DESKTOP")
      or "Wayland",
  },
  profile = {
    composedFrames = {},
    avatarFrames = {},
    frameIntervalMs = 125,
    status = "native",
  },
  notifications = {},
}

local update = nil

local function publish()
  noctalia.state.set("dashboard.snapshot", snapshot)
end

local function expandedConfigPath(key)
  local value = noctalia.getConfig(key)
  if type(value) ~= "string" or value == "" then return "" end
  return noctalia.expandPath(value) or ""
end

local function profileSpec()
  local username = noctalia.getenv("USER") or "User"
  local name = noctalia.getConfig("profile_name")
  if type(name) ~= "string" or name == "" then name = username end
  return {
    name = name,
    avatar = expandedConfigPath("avatar_path"),
    cover = expandedConfigPath("profile_cover_path"),
    session = snapshot.session.desktop,
    time = noctalia.formatTime("%H:%M"),
    dark = noctalia.isDarkMode(),
  }
end

local function pollProfile()
  local spec = profileSpec()
  compositor.sync(spec, function(result)
    snapshot.profile = {
      name = spec.name,
      avatarPath = spec.avatar,
      coverPath = spec.cover,
      session = spec.session,
      time = spec.time,
      composedFrames = result.composedFrames or {},
      avatarFrames = result.avatarFrames or {},
      frameIntervalMs = result.frameIntervalMs or 125,
      status = result.status or "native",
      compositorAvailable = result.available == true,
      compositorError = result.error,
      width = result.width,
      height = result.height,
    }
    publish()
  end)
end

local function runAction(argv, after)
  process.run(argv, function(ok, _, stderr)
    if not ok and stderr ~= "" then
      noctalia.log("dashboard action failed: " .. stderr)
    end
    if after ~= nil then after(ok) end
    if update ~= nil then update() end
  end)
end

local function msg(...)
  local argv = { "noctalia", "msg" }
  for _, value in ipairs({ ... }) do table.insert(argv, tostring(value)) end
  return argv
end

local function handleCommand(command)
  if type(command) ~= "table" or type(command.kind) ~= "string" then return end
  local kind = command.kind
  if kind == "media-toggle" then runAction(msg("media", "toggle"))
  elseif kind == "media-next" then runAction(msg("media", "next"))
  elseif kind == "media-previous" then runAction(msg("media", "previous"))
  elseif kind == "volume" then
    runAction(msg("volume-set", math.floor(format.clamp(tonumber(command.value), 0, 100))))
  elseif kind == "volume-mute" then runAction(msg("volume-mute"))
  elseif kind == "mic-volume" then
    runAction(msg("mic-volume-set", math.floor(format.clamp(tonumber(command.value), 0, 100))))
  elseif kind == "mic-mute" then runAction(msg("mic-mute"))
  elseif kind == "brightness" then
    runAction(msg("brightness-set", "current", math.floor(format.clamp(tonumber(command.value), 0, 100))))
  elseif kind == "wifi-toggle" then runAction(msg("wifi-toggle"))
  elseif kind == "bluetooth-toggle" then runAction(msg("bluetooth-toggle"))
  elseif kind == "dnd-toggle" then runAction(msg("notification-dnd-toggle"))
  elseif kind == "caffeine-toggle" then
    local enabled = not snapshot.toggles.caffeine
    devices.setCaffeine(snapshot, enabled)
    publish()
    runAction(msg(enabled and "caffeine-enable" or "caffeine-disable"))
  elseif kind == "theme-toggle" then runAction(msg("theme-mode-toggle"))
  elseif kind == "power-cycle" then runAction(msg("power-cycle", "next"))
  elseif kind == "capture-gif" or kind == "capture-mp4" then
    capture.run("start", kind == "capture-gif" and "gif" or "mp4", function()
      capture.poll(snapshot, publish)
    end)
  elseif kind == "capture-stop" then
    capture.run("stop", nil, function() capture.poll(snapshot, publish) end)
  elseif kind == "screenshot-area" then runAction(msg("screenshot-region"))
  elseif kind == "screenshot-screen" then runAction(msg("screenshot-fullscreen"))
  elseif kind == "clear-notifications" then runAction(msg("notification-clear-active"))
  elseif kind == "clear-history" then
    notifications.invalidate()
    runAction(msg("notification-clear-history"))
  elseif kind == "open-notifications" then
    runAction(msg("panel-open", "control-center", "notifications"))
  elseif kind == "open-wallpaper" then noctalia.togglePanel("wallpaper")
  end
end

function onConfigChanged()
  weather.invalidate()
  notifications.invalidate()
  if update ~= nil then update() end
end

update = function()
  systemStats.poll(snapshot)
  publish()
  devices.poll(snapshot, publish)
  media.poll(snapshot, publish)
  capture.poll(snapshot, publish)
  notifications.poll(snapshot, publish)
  weather.poll(snapshot, publish)
  pollProfile()
end

noctalia.state.watch("dashboard.command", handleCommand)
noctalia.setUpdateInterval(2000)
update()
