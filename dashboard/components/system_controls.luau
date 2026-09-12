--!nonstrict

local helpers = require("../lib/ui_helpers.luau")
local format = require("../lib/format.luau")
local M = {}

local function sliderRow(ctx, key, label, glyph, value, enabled, onChange, onGlyphClick)
  local leading
  if onGlyphClick ~= nil then
    leading = ui.button({ key = "system-icon-" .. key, glyph = glyph, variant = "ghost", controlSize = "sm", onClick = onGlyphClick })
  else
    leading = ui.glyph({ name = glyph, size = 17, color = enabled and "primary" or "on_surface_variant" })
  end
  return ui.row({ key = "system-" .. key, align = "center", gap = 8 }, {
    leading,
    ui.column({ flexGrow = 1, gap = 3 }, {
      ui.row({ align = "center" }, {
        ui.label({ text = label, fontSize = 10, color = "on_surface_variant", flexGrow = 1 }),
        ui.label({ text = enabled and format.percent(value) or "—", fontSize = 10, fontWeight = "bold" }),
      }),
      ui.slider({ min = 0, max = 100, step = 1, value = value, enabled = enabled, controlSize = "sm", onChange = onChange }),
    }),
  })
end

local function rows(ctx)
  local audio = ctx.snapshot.audio or {}
  return {
    sliderRow(ctx, "volume", noctalia.tr("panel.volume"), audio.outputMuted and "volume-off" or "volume", (audio.output or 0) * 100, audio.outputAvailable ~= false, function(value) ctx.command("volume", value) end, function() ctx.command("volume-mute") end),
    sliderRow(ctx, "microphone", noctalia.tr("panel.microphone"), audio.inputMuted and "microphone-off" or "microphone", (audio.input or 0) * 100, audio.inputAvailable ~= false, function(value) ctx.command("mic-volume", value) end, function() ctx.command("mic-mute") end),
    sliderRow(ctx, "brightness", noctalia.tr("panel.brightness"), "sun", ctx.snapshot.brightness or 0, ctx.snapshot.brightnessAvailable == true, function(value) ctx.command("brightness", value) end),
  }
end

function M.build(ctx)
  local values = rows(ctx)
  return helpers.card({
    helpers.sectionTitle(noctalia.tr("panel.system"), helpers.iconButton("adjustments", function() ctx.open("system") end, noctalia.tr("panel.audio_details"))),
    ui.separator({ color = "outline/0.16", spacing = 1 }),
    values[1], values[2], values[3],
  }, { key = "system-controls", height = ctx.narrow and nil or 258, justify = "space_between" })
end

function M.detail(ctx)
  local values = rows(ctx)
  local audio = ctx.snapshot.audio or {}
  return helpers.card({
    helpers.sectionTitle(noctalia.tr("panel.system"), helpers.iconButton("chevron-left", function() ctx.open("overview") end)),
    ui.separator({ color = "outline/0.18", spacing = 3 }),
    values[1], values[2], values[3],
    ui.row({ gap = 8 }, {
      ui.column({ flexGrow = 1, padding = 10, gap = 3, radius = 8, fill = "surface/0.42" }, {
        ui.label({ text = noctalia.tr("panel.volume"), fontSize = 10, color = "on_surface_variant" }),
        ui.label({ text = format.percent((audio.output or 0) * 100), fontSize = 14, fontWeight = "bold", color = audio.outputMuted and "error" or "primary" }),
      }),
      ui.column({ flexGrow = 1, padding = 10, gap = 3, radius = 8, fill = "surface/0.42" }, {
        ui.label({ text = noctalia.tr("panel.brightness"), fontSize = 10, color = "on_surface_variant" }),
        ui.label({ text = ctx.snapshot.brightnessAvailable and (ctx.snapshot.brightnessBackend or "—") or "—", fontSize = 14, fontWeight = "bold" }),
      }),
    }),
    ui.spacer({ flexGrow = 1 }),
  }, { key = "system-detail", flexGrow = 1 })
end

return M
