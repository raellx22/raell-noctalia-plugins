--!nonstrict

local helpers = require("../lib/ui_helpers.luau")
local weather = require("./weather.luau")
local calendar = require("./calendar.luau")
local M = {}

local function selector(ctx)
  local showingWeather = ctx.climateView == "weather"
  return ui.row({ align = "center", gap = 5 }, {
    ui.box({ width = showingWeather and 18 or 6, height = 4, radius = 2, fill = showingWeather and "primary" or "outline/0.42", onClick = function() ctx.setClimate("weather") end }),
    ui.box({ width = showingWeather and 6 or 18, height = 4, radius = 2, fill = showingWeather and "outline/0.42" or "primary", onClick = function() ctx.setClimate("calendar") end }),
  })
end

function M.build(ctx)
  local showingWeather = ctx.climateView == "weather"
  local expanded = not noctalia.getConfig("show_media")
  local action = ui.row({ align = "center", gap = 5 }, {
    selector(ctx),
    helpers.iconButton(showingWeather and "calendar" or "cloud-sun", function() ctx.setClimate(showingWeather and "calendar" or "weather") end),
    helpers.iconButton("chevron-right", function() ctx.open(showingWeather and "weather" or "calendar") end),
  })
  return helpers.card({
    helpers.sectionTitle(noctalia.tr(showingWeather and "panel.weather" or "panel.calendar"), action),
    showingWeather and weather.compact(ctx, expanded) or calendar.compact(ctx, expanded),
  }, { key = "climate-" .. ctx.climateView, height = ctx.narrow and nil or (expanded and 376 or 224) })
end

return M
