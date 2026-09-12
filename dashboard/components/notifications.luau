--!nonstrict

local helpers = require("../lib/ui_helpers.luau")
local format = require("../lib/format.luau")
local M = {}

local function notificationRow(item, detailed)
  local urgent = item.urgency == "critical"
  local accent = urgent and "error" or (item.active and "primary" or "on_surface_variant")
  local leading = item.icon ~= "" and ui.image({ path = item.icon, width = detailed and 34 or 27, height = detailed and 34 or 27, radius = 7, fit = "cover" })
    or ui.column({ width = detailed and 34 or 27, height = detailed and 34 or 27, radius = 7, fill = urgent and "error/0.14" or "primary/0.10", align = "center", justify = "center" }, {
      ui.glyph({ name = urgent and "alert-triangle" or "bell", size = detailed and 18 or 15, color = accent }),
    })
  local lines = {
    ui.row({ align = "center", gap = 6 }, {
      ui.label({ text = item.app ~= "" and item.app or noctalia.tr("panel.notifications"), fontSize = 10, fontWeight = "bold", color = accent, flexGrow = 1, maxLines = 1 }),
      ui.label({ text = format.relativeTime(item.receivedMs), fontSize = 9, color = "on_surface_variant" }),
    }),
    ui.label({ text = item.summary ~= "" and item.summary or noctalia.tr("panel.unknown_title"), fontSize = detailed and 12 or 11, fontWeight = "medium", maxLines = 1 }),
  }
  if item.body ~= "" then
    table.insert(lines, ui.label({ text = item.body, fontSize = 10, color = "on_surface_variant", maxLines = detailed and 3 or 1 }))
  end
  return ui.row({
    key = "note-" .. tostring(item.id) .. "-" .. tostring(item.receivedMs),
    align = "start",
    gap = 8,
    padding = detailed and 9 or 7,
    radius = 8,
    fill = urgent and "error/0.09" or (item.active and "primary/0.09" or "surface/0.42"),
    border = urgent and "error/0.38" or (item.active and "primary/0.28" or "outline/0.10"),
    borderWidth = 1,
  }, { leading, ui.column({ flexGrow = 1, gap = 2 }, lines) })
end

local function body(ctx, detailed)
  local items = ctx.snapshot.notifications or {}
  if #items == 0 then
    return helpers.emptyState("bell-off", noctalia.tr("panel.notifications_empty"), { flexGrow = 1 })
  end
  local rows = {}
  for _, item in ipairs(items) do table.insert(rows, notificationRow(item, detailed)) end
  return ui.scroll({ key = detailed and "notifications-scroll-detail" or "notifications-scroll", flexGrow = 1, gap = 6 }, rows)
end

local function titleActions(ctx, detailed)
  return ui.row({ align = "center", gap = 2 }, {
    helpers.iconButton("external-link", function() ctx.command("open-notifications") end, noctalia.tr("panel.open_notifications")),
    helpers.iconButton("trash", function() ctx.command("clear-history") end, noctalia.tr("panel.clear_history")),
    helpers.iconButton(detailed and "chevron-left" or "chevron-right", function() ctx.open(detailed and "overview" or "notifications") end),
  })
end

function M.build(ctx)
  return helpers.card({
    helpers.sectionTitle(noctalia.tr("panel.notifications"), titleActions(ctx, false)),
    body(ctx, false),
  }, { key = "notifications", height = ctx.narrow and 272 or 272 })
end

function M.detail(ctx)
  return helpers.card({
    helpers.sectionTitle(noctalia.tr("panel.notifications"), titleActions(ctx, true)),
    body(ctx, true),
  }, { key = "notifications-detail", flexGrow = 1 })
end

return M
