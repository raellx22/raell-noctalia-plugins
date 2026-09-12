--!nonstrict

local helpers = require("../lib/ui_helpers.luau")
local format = require("../lib/format.luau")
local M = {}

local function controls(ctx, media)
  return ui.row({ align = "center", justify = "center", gap = 1 }, {
    ui.button({ glyph = "player-skip-back", variant = "ghost", controlSize = "sm", tooltip = "Previous", onClick = function() ctx.command("media-previous") end }),
    ui.button({ glyph = media.status == "Playing" and "player-pause" or "player-play", variant = "primary", controlSize = "sm", tooltip = noctalia.tr("bar.play_pause"), onClick = function() ctx.command("media-toggle") end }),
    ui.button({ glyph = "player-skip-forward", variant = "ghost", controlSize = "sm", tooltip = "Next", onClick = function() ctx.command("media-next") end }),
  })
end

local function content(ctx, detailed)
  local media = ctx.snapshot.media or {}
  if not media.active then
    return { helpers.emptyState("music", noctalia.tr("panel.nothing_playing"), { flexGrow = 1 }) }
  end
  local identity = ui.column({ flexGrow = 1, gap = 2 }, {
    ui.label({ text = media.title ~= "" and (media.title or "") or noctalia.tr("panel.unknown_title"), fontSize = detailed and 19 or 13, fontWeight = "bold", maxLines = detailed and 2 or 1 }),
    ui.label({ text = media.artist or "", fontSize = detailed and 14 or 11, color = "on_surface_variant", maxLines = 1 }),
    ui.label({ text = media.album or "", fontSize = detailed and 12 or 9, color = "on_surface_variant", maxLines = 1 }),
  })
  local row = { identity }
  if media.artPath ~= nil and media.artPath ~= "" then
    table.insert(row, 1, ui.image({ key = "media-art", path = media.artPath, width = detailed and 148 or 64, height = detailed and 148 or 64, radius = detailed and 12 or 8, fit = "cover" }))
  else
    table.insert(row, 1, ui.column({ width = detailed and 148 or 64, height = detailed and 148 or 64, radius = 8, fill = "primary/0.10", align = "center", justify = "center" }, {
      ui.glyph({ name = "music", size = detailed and 48 or 24, color = "primary" }),
    }))
  end
  if not detailed then table.insert(row, controls(ctx, media)) end
  local nodes = { ui.row({ align = "center", gap = 8 }, row) }
  if (media.duration or 0) > 0 then
    table.insert(nodes, ui.progress({ progress = format.clamp((media.position or 0) / media.duration, 0, 1), height = 4, fill = "primary", track = "surface_variant" }))
    if detailed then
      table.insert(nodes, ui.row({ justify = "space_between" }, {
        ui.label({ text = format.mediaTime(media.position), fontSize = 10, color = "on_surface_variant" }),
        ui.label({ text = format.mediaTime(media.duration), fontSize = 10, color = "on_surface_variant" }),
      }))
    end
  end
  if detailed then table.insert(nodes, controls(ctx, media)) end
  return nodes
end

function M.build(ctx)
  if not noctalia.getConfig("show_media") then return nil end
  local nodes = {
    helpers.sectionTitle(noctalia.tr("panel.media"), helpers.iconButton("chevron-right", function() ctx.open("media") end)),
  }
  for _, node in ipairs(content(ctx, false)) do table.insert(nodes, node) end
  return helpers.card(nodes, { key = "media", height = ctx.narrow and nil or 142 })
end

function M.detail(ctx)
  local nodes = {
    helpers.sectionTitle(noctalia.tr("panel.media"), helpers.iconButton("chevron-left", function() ctx.open("overview") end)),
  }
  for _, node in ipairs(content(ctx, true)) do table.insert(nodes, node) end
  table.insert(nodes, ui.spacer({ flexGrow = 1 }))
  return helpers.card(nodes, { key = "media-detail", flexGrow = 1 })
end

return M
