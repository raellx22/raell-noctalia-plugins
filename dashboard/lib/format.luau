--!nonstrict

local M = {}

function M.clamp(value, low, high)
  return math.max(low, math.min(high, tonumber(value) or 0))
end

function M.percent(value)
  return string.format("%.0f%%", tonumber(value) or 0)
end

function M.bytes(value)
  local number = tonumber(value) or 0
  if number >= 1024 * 1024 * 1024 then
    return string.format("%.1f GiB", number / 1024 / 1024 / 1024)
  end
  if number >= 1024 * 1024 then
    return string.format("%.1f MiB", number / 1024 / 1024)
  end
  if number >= 1024 then
    return string.format("%.1f KiB", number / 1024)
  end
  return string.format("%.0f B", number)
end

function M.rate(value)
  local number = tonumber(value) or 0
  if number >= 1024 * 1024 * 1024 then
    return string.format("%.1f GB/s", number / 1024 / 1024 / 1024)
  end
  if number >= 1024 * 1024 then
    return string.format("%.1f MB/s", number / 1024 / 1024)
  end
  if number >= 1024 then
    return string.format("%.1f KB/s", number / 1024)
  end
  return string.format("%.0f B/s", number)
end

function M.mediaTime(value)
  local seconds = math.max(0, math.floor(tonumber(value) or 0))
  return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

function M.relativeTime(milliseconds)
  local seconds = math.max(0, (noctalia.nowMs() - (tonumber(milliseconds) or 0)) / 1000)
  if seconds < 60 then return noctalia.tr("panel.time_now") end
  if seconds < 3600 then
    return noctalia.tr("panel.time_minutes", { count = math.floor(seconds / 60) })
  end
  if seconds < 86400 then
    return noctalia.tr("panel.time_hours", { count = math.floor(seconds / 3600) })
  end
  return noctalia.tr("panel.time_days", { count = math.floor(seconds / 86400) })
end

function M.weatherText(code)
  local labels = {
    [0] = "Clear", [1] = "Mostly clear", [2] = "Partly cloudy", [3] = "Overcast",
    [45] = "Fog", [48] = "Rime fog", [51] = "Drizzle", [53] = "Drizzle",
    [55] = "Drizzle", [61] = "Rain", [63] = "Rain", [65] = "Heavy rain",
    [71] = "Snow", [73] = "Snow", [75] = "Heavy snow", [80] = "Rain showers",
    [81] = "Rain showers", [82] = "Heavy showers", [95] = "Thunderstorm",
  }
  return labels[tonumber(code) or 0] or "Weather"
end

function M.weatherGlyph(code)
  local value = tonumber(code) or 0
  if value == 0 then return "sun" end
  if value <= 3 then return "cloud-sun" end
  if value == 45 or value == 48 then return "mist" end
  if value >= 71 and value <= 77 then return "snowflake" end
  if value >= 95 then return "bolt" end
  return "cloud-rain"
end

return M
