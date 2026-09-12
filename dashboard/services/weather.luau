--!nonstrict

local format = require("../lib/format.luau")
local M = {}
local lastWeatherAt = 0
local loading = false
local requestKey = ""

function M.invalidate()
  lastWeatherAt = 0
  requestKey = ""
end

function M.poll(snapshot, publish)
  if not noctalia.getConfig("show_weather") then
    if snapshot.weather.ready or snapshot.weather.loading then
      snapshot.weather = { ready = false, loading = false }
      publish()
    end
    return
  end
  local latitude = tonumber(noctalia.getConfig("weather_latitude")) or 0
  local longitude = tonumber(noctalia.getConfig("weather_longitude")) or 0
  local key = tostring(latitude) .. "|" .. tostring(longitude)
  local now = noctalia.nowMs()
  local minutes = tonumber(noctalia.getConfig("weather_refresh_minutes")) or 15
  if loading or (key == requestKey and now - lastWeatherAt < minutes * 60000) then return end
  loading = true
  requestKey = key
  lastWeatherAt = now
  snapshot.weather.loading = true
  publish()
  local url = "https://api.open-meteo.com/v1/forecast?latitude=" .. latitude
    .. "&longitude=" .. longitude
    .. "&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m"
    .. "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset&timezone=auto"
  local accepted = noctalia.http({ url = url }, function(response)
    loading = false
    if not response.ok or response.status ~= 200 then
      snapshot.weather = { ready = false, loading = false, error = "http" }
      publish()
      return
    end
    local decoded = noctalia.json.decode(response.body)
    if type(decoded) ~= "table" or type(decoded.current) ~= "table" then
      snapshot.weather = { ready = false, loading = false, error = "decode" }
      publish()
      return
    end
    local current = decoded.current
    local daily = decoded.daily or {}
    local forecast = {}
    for index, date in ipairs(daily.time or {}) do
      if index > 5 then break end
      table.insert(forecast, {
        date = date,
        code = daily.weather_code and daily.weather_code[index] or 0,
        high = daily.temperature_2m_max and daily.temperature_2m_max[index] or 0,
        low = daily.temperature_2m_min and daily.temperature_2m_min[index] or 0,
      })
    end
    snapshot.weather = {
      ready = true,
      loading = false,
      location = noctalia.getConfig("weather_location") or "",
      temperature = current.temperature_2m or 0,
      apparent = current.apparent_temperature or 0,
      humidity = current.relative_humidity_2m or 0,
      wind = current.wind_speed_10m or 0,
      code = current.weather_code or 0,
      condition = format.weatherText(current.weather_code or 0),
      sunrise = daily.sunrise and daily.sunrise[1] or "",
      sunset = daily.sunset and daily.sunset[1] or "",
      forecast = forecast,
    }
    publish()
  end)
  if not accepted then
    loading = false
    snapshot.weather = { ready = false, loading = false, error = "offline" }
    publish()
  end
end

return M
