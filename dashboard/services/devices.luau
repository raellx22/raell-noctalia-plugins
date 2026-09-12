--!nonstrict

local process = require("../lib/process.luau")
local format = require("../lib/format.luau")
local M = {}

local audioBusy = false
local brightnessBusy = false
local statusBusy = {}
local tick = 0
local ddcBuses = nil
local ddcDetectBusy = false
local brightnessMode = nil

local function parseOnOff(stdout)
  local value = string.lower(noctalia.string.trim(stdout or ""))
  return value == "on" or value == "true" or value == "enabled" or value == "active"
end

local function pollStatus(snapshot, key, command, publish)
  if statusBusy[key] then return end
  statusBusy[key] = true
  process.run({ "noctalia", "msg", command }, function(ok, stdout)
    statusBusy[key] = false
    if ok then snapshot.toggles[key] = parseOnOff(stdout) end
    publish()
  end)
end

local function pollAudio(snapshot, publish)
  if audioBusy or not noctalia.commandExists("wpctl") then return end
  audioBusy = true
  local pending = 2
  local function done()
    pending -= 1
    if pending <= 0 then audioBusy = false; publish() end
  end
  process.run({ "wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@" }, function(ok, stdout)
    if ok then
      snapshot.audio.output = format.clamp(string.match(stdout, "([0-9]+%.?[0-9]*)"), 0, 1)
      snapshot.audio.outputMuted = string.find(stdout, "MUTED", 1, true) ~= nil
      snapshot.audio.outputAvailable = true
    else
      snapshot.audio.outputAvailable = false
    end
    done()
  end)
  process.run({ "wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@" }, function(ok, stdout)
    if ok then
      snapshot.audio.input = format.clamp(string.match(stdout, "([0-9]+%.?[0-9]*)"), 0, 1)
      snapshot.audio.inputMuted = string.find(stdout, "MUTED", 1, true) ~= nil
      snapshot.audio.inputAvailable = true
    else
      snapshot.audio.inputAvailable = false
    end
    done()
  end)
end

local function parseDdcBuses(stdout)
  local buses = {}
  local bus = nil
  for line in string.gmatch(stdout or "", "[^\r\n]+") do
    local foundBus = string.match(line, "I2C bus:%s*/dev/i2c%-(%d+)")
    if foundBus ~= nil then bus = foundBus end
    local connector = string.match(line, "DRM connector:%s*card%d+%-(.+)")
    if connector ~= nil and bus ~= nil then buses[connector] = bus end
  end
  return buses
end

local function discoverDdc(snapshot, publish)
  if ddcBuses ~= nil or ddcDetectBusy or not noctalia.commandExists("ddcutil") then return end
  ddcDetectBusy = true
  process.run({ "ddcutil", "detect", "--brief" }, function(ok, stdout)
    ddcDetectBusy = false
    ddcBuses = ok and parseDdcBuses(stdout) or {}
    if not ok then snapshot.brightnessAvailable = false; publish() end
  end, 15000)
end

local function pollDdc(snapshot, publish)
  discoverDdc(snapshot, publish)
  if ddcBuses == nil then return end
  local output = noctalia.focusedOutputName()
  local bus = output and ddcBuses[output] or nil
  if bus == nil then
    for _, candidate in pairs(ddcBuses) do bus = candidate; break end
  end
  if bus == nil then snapshot.brightnessAvailable = false; publish(); return end
  brightnessBusy = true
  process.run({ "ddcutil", "getvcp", "10", "--bus", tostring(bus), "--brief" }, function(ok, stdout)
    brightnessBusy = false
    local current, maximum = string.match(stdout or "", "VCP%s+10%s+C%s+(%d+)%s+(%d+)")
    if ok and tonumber(maximum) and tonumber(maximum) > 0 then
      snapshot.brightness = format.clamp(tonumber(current) / tonumber(maximum) * 100, 0, 100)
      snapshot.brightnessAvailable = true
      snapshot.brightnessBackend = "ddcutil"
      brightnessMode = "ddcutil"
    else
      snapshot.brightnessAvailable = false
    end
    publish()
  end, 10000)
end

local function pollBrightness(snapshot, publish)
  if brightnessBusy then return end
  if brightnessMode == "ddcutil" then pollDdc(snapshot, publish); return end
  if not noctalia.commandExists("brightnessctl") then
    pollDdc(snapshot, publish)
    return
  end
  brightnessBusy = true
  process.run({ "brightnessctl", "-m" }, function(ok, stdout)
    brightnessBusy = false
    local class = string.match(stdout or "", "^[^,]*,([^,]*),")
    local percent = tonumber(string.match(stdout or "", ",([0-9]+)%%"))
    if ok and class == "backlight" and percent ~= nil then
      snapshot.brightness = format.clamp(percent, 0, 100)
      snapshot.brightnessAvailable = true
      snapshot.brightnessBackend = "brightnessctl"
      brightnessMode = "brightnessctl"
      publish()
    else
      pollDdc(snapshot, publish)
    end
  end)
end

local function pollPower(snapshot, publish)
  if not noctalia.commandExists("powerprofilesctl") or statusBusy.powerProfile then return end
  statusBusy.powerProfile = true
  process.run({ "powerprofilesctl", "get" }, function(ok, stdout)
    statusBusy.powerProfile = false
    if ok then snapshot.powerProfile = noctalia.string.trim(stdout) end
    publish()
  end)
end

function M.setCaffeine(snapshot, enabled)
  snapshot.toggles.caffeine = enabled == true
  snapshot.toggles.caffeineKnown = true
end

function M.poll(snapshot, publish)
  tick += 1
  pollAudio(snapshot, publish)
  if tick == 1 or tick % 5 == 0 then pollBrightness(snapshot, publish) end
  if tick == 1 or tick % 2 == 0 then
    pollStatus(snapshot, "wifi", "wifi-status", publish)
    pollStatus(snapshot, "bluetooth", "bluetooth-status", publish)
    pollStatus(snapshot, "dnd", "notification-dnd-status", publish)
  end
  if tick == 1 or tick % 5 == 0 then pollPower(snapshot, publish) end
end

return M
