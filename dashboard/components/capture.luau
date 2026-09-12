--!nonstrict

local helpers = require("../lib/ui_helpers.luau")
local M = {}

function M.build(ctx)
  if not noctalia.getConfig("show_capture") then return nil end
  local state = ctx.snapshot.capture or {}
  local running = state.state == "recording" or state.state == "selecting" or state.state == "converting"
  local body = {}
  if running then
    table.insert(body, ui.row({ align = "center", gap = 8, flexGrow = 1 }, {
      ui.glyph({ name = "recording", size = 18, color = "error" }),
      ui.column({ flexGrow = 1, gap = 2 }, {
        ui.label({ text = noctalia.tr("panel.capture_" .. state.state), fontSize = 11, fontWeight = "bold" }),
        ui.label({ text = state.format or "", fontSize = 9, color = "on_surface_variant" }),
      }),
      ui.button({ text = noctalia.tr("panel.stop"), variant = "destructive", controlSize = "sm", onClick = function() ctx.command("capture-stop") end }),
    }))
  else
    table.insert(body, ui.row({ gap = 6 }, {
      ui.button({ text = noctalia.tr("panel.record_gif"), glyph = "gif", controlSize = "sm", flexGrow = 1, onClick = function() ctx.command("capture-gif") end }),
      ui.button({ text = noctalia.tr("panel.record_mp4"), glyph = "video", controlSize = "sm", flexGrow = 1, onClick = function() ctx.command("capture-mp4") end }),
    }))
    table.insert(body, ui.row({ gap = 6 }, {
      ui.button({ text = noctalia.tr("panel.screenshot_area"), glyph = "crop", controlSize = "sm", flexGrow = 1, onClick = function() ctx.command("screenshot-area") end }),
      ui.button({ text = noctalia.tr("panel.screenshot_screen"), glyph = "screenshot", controlSize = "sm", flexGrow = 1, onClick = function() ctx.command("screenshot-screen") end }),
    }))
  end
  local children = {
    helpers.sectionTitle(noctalia.tr("panel.capture")),
    ui.label({ text = noctalia.tr("panel.capture_integrated"), fontSize = 9, color = "on_surface_variant" }),
  }
  for _, node in ipairs(body) do table.insert(children, node) end
  return helpers.card(children, { key = "capture", height = ctx.narrow and nil or 176 })
end

return M
