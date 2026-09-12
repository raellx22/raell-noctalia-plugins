--!nonstrict

local helpers = require("../lib/ui_helpers.luau")
local format = require("../lib/format.luau")
local M = {}

local function weekday(date)
  local year, month, day = string.match(date or "", "(%d+)%-(%d+)%-(%d+)")
  if year == nil then return date or "" end
  return os.date("%a", os.time({ year = tonumber(year), month = tonumber(month), day = tonumber(day) }))
end

local function unavailable(ctx)
  local weather = ctx.snapshot.weather or {}
  if weather.loading then return helpers.emptyState("cloud", "…", { flexGrow = 1 }) end
  return helpers.emptyState("cloud-off", noctalia.tr("panel.weather_unavailable"), { flexGrow = 1 })
end

function M.compact(ctx, expanded)
  local weather = ctx.snapshot.weather or {}
  if not noctalia.getConfig("show_weather") or not weather.ready then return unavailable(ctx) end
  local forecast = {}
  for index, day in ipairs(weather.forecast or {}) do
    if index > 5 then break end
    table.insert(forecast, ui.column({ key = "forecast-" .. tostring(day.date), flexGrow = 1, align = "center", gap = 2 }, {
      ui.label({ text = weekday(day.date), fontSize = 9, color = "on_surface_variant" }),
      ui.glyph({ name = format.weatherGlyph(day.code), size = 18, color = "secondary" }),
      ui.label({ text = string.format("%.0f°/%.0f°", day.high or 0, day.low or 0), fontSize = 9 }),
    }))
  end
  local children = {
    ui.row({ align = "center", gap = 10 }, {
      ui.glyph({ name = format.weatherGlyph(weather.code), size = 36, color = "primary" }),
      ui.column({ flexGrow = 1, gap = 0 }, {
        ui.label({ text = string.format("%.0f°", weather.temperature or 0), fontSize = 27, fontWeight = "bold" }),
        ui.label({ text = weather.condition or "", fontSize = 10, color = "on_surface_variant", maxLines = 1 }),
      }),
      ui.column({ align = "end", gap = 2 }, {
        ui.label({ text = format.percent(weather.humidity), fontSize = 10, fontWeight = "medium" }),
        ui.label({ text = string.format("%.0f km/h", weather.wind or 0), fontSize = 9, color = "on_surface_variant" }),
      }),
    }),
  }
  if expanded then
    table.insert(children, ui.row({ gap = 6 }, {
      ui.column({ flexGrow = 1, gap = 2, padding = 8, radius = 7, fill = "surface/0.38" }, {
        ui.label({ text = noctalia.tr("panel.feels_like"), fontSize = 9, color = "on_surface_variant" }),
        ui.label({ text = string.format("%.0f°", weather.apparent or weather.temperature or 0), fontSize = 13, fontWeight = "bold" }),
      }),
      ui.column({ flexGrow = 1, gap = 2, padding = 8, radius = 7, fill = "surface/0.38" }, {
        ui.label({ text = noctalia.tr("panel.sunrise"), fontSize = 9, color = "on_surface_variant" }),
        ui.label({ text = string.sub(weather.sunrise or "—", 12, 16), fontSize = 13, fontWeight = "bold" }),
      }),
      ui.column({ flexGrow = 1, gap = 2, padding = 8, radius = 7, fill = "surface/0.38" }, {
        ui.label({ text = noctalia.tr("panel.sunset"), fontSize = 9, color = "on_surface_variant" }),
        ui.label({ text = string.sub(weather.sunset or "—", 12, 16), fontSize = 13, fontWeight = "bold" }),
      }),
    }))
    table.insert(children, ui.label({ text = weather.location or "", fontSize = 10, color = "on_surface_variant" }))
  end
  table.insert(children, ui.row({ gap = 3 }, forecast))
  return ui.column({ flexGrow = 1, justify = "space_between", gap = 5 }, children)
end

function M.detail(ctx)
  local weather = ctx.snapshot.weather or {}
  local children = {
    helpers.sectionTitle(noctalia.tr("panel.weather"), helpers.iconButton("chevron-left", function() ctx.open("overview") end)),
  }
  if not weather.ready then
    table.insert(children, unavailable(ctx))
    return helpers.card(children, { key = "weather-detail", flexGrow = 1 })
  end
  table.insert(children, ui.row({ align = "center", gap = 14, padding = 8 }, {
    ui.glyph({ name = format.weatherGlyph(weather.code), size = 48, color = "primary" }),
    ui.column({ flexGrow = 1, gap = 2 }, {
      ui.label({ text = string.format("%.0f°", weather.temperature or 0), fontSize = 36, fontWeight = "bold" }),
      ui.label({ text = weather.condition or "", fontSize = 14, color = "on_surface_variant" }),
      ui.label({ text = weather.location or "", fontSize = 11, color = "on_surface_variant" }),
    }),
  }))
  local facts = {
    { noctalia.tr("panel.feels_like"), string.format("%.0f°", weather.apparent or weather.temperature or 0) },
    { "💧", format.percent(weather.humidity) },
    { "↗", string.format("%.0f km/h", weather.wind or 0) },
    { noctalia.tr("panel.sunrise"), string.sub(weather.sunrise or "—", 12, 16) },
    { noctalia.tr("panel.sunset"), string.sub(weather.sunset or "—", 12, 16) },
  }
  local factNodes = {}
  for index, fact in ipairs(facts) do
    table.insert(factNodes, ui.column({ key = "weather-fact-" .. index, flexGrow = 1, padding = 8, gap = 2, radius = 8, fill = "surface/0.42" }, {
      ui.label({ text = fact[1], fontSize = 9, color = "on_surface_variant" }),
      ui.label({ text = fact[2], fontSize = 13, fontWeight = "bold" }),
    }))
  end
  table.insert(children, ui.row({ gap = 6 }, factNodes))
  table.insert(children, ui.separator({ color = "outline/0.18", spacing = 3 }))
  for _, day in ipairs(weather.forecast or {}) do
    table.insert(children, ui.row({ key = "weather-day-" .. tostring(day.date), align = "center", gap = 9, paddingV = 5 }, {
      ui.glyph({ name = format.weatherGlyph(day.code), size = 19, color = "secondary" }),
      ui.label({ text = weekday(day.date), fontSize = 12, fontWeight = "medium", flexGrow = 1 }),
      ui.label({ text = format.weatherText(day.code), fontSize = 10, color = "on_surface_variant", flexGrow = 1 }),
      ui.label({ text = string.format("%.0f° / %.0f°", day.high or 0, day.low or 0), fontSize = 12, fontWeight = "bold" }),
    }))
  end
  return helpers.card(children, { key = "weather-detail", flexGrow = 1 })
end

return M
