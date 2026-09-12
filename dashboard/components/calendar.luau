--!nonstrict

local helpers = require("../lib/ui_helpers.luau")
local M = {}

local function monthAt(offset)
  local now = os.date("*t")
  local month = now.month + (offset or 0)
  local year = now.year
  while month < 1 do month += 12; year -= 1 end
  while month > 12 do month -= 12; year += 1 end
  return year, month
end

local function grid(year, month, cellHeight)
  local now = os.date("*t")
  local first = os.date("*t", os.time({ year = year, month = month, day = 1 }))
  local nextMonth = month == 12 and 1 or month + 1
  local nextYear = month == 12 and year + 1 or year
  local days = math.floor((os.time({ year = nextYear, month = nextMonth, day = 1 }) - os.time({ year = year, month = month, day = 1 })) / 86400)
  local cells = {}
  local labels = {
    noctalia.tr("panel.weekday_mon"), noctalia.tr("panel.weekday_tue"), noctalia.tr("panel.weekday_wed"),
    noctalia.tr("panel.weekday_thu"), noctalia.tr("panel.weekday_fri"), noctalia.tr("panel.weekday_sat"),
    noctalia.tr("panel.weekday_sun"),
  }
  for _, label in ipairs(labels) do
    table.insert(cells, ui.label({ text = label, fontSize = 9, color = "on_surface_variant", textAlign = "center", flexGrow = 1 }))
  end
  local start = ((first.wday + 5) % 7) + 1
  for index = 1, 42 do
    local day = index - start + 1
    local visible = day >= 1 and day <= days
    local today = visible and day == now.day and month == now.month and year == now.year
    table.insert(cells, ui.column({
      key = "calendar-day-" .. year .. "-" .. month .. "-" .. index,
      height = cellHeight,
      radius = 5,
      fill = today and "primary" or "surface/0.34",
      flexGrow = 1,
      align = "center",
      justify = "center",
    }, { ui.label({ text = visible and tostring(day) or "", fontSize = cellHeight > 24 and 11 or 9, textAlign = "center", color = today and "on_primary" or "on_surface" }) }))
  end
  local rows = {}
  for row = 0, 6 do
    local children = {}
    for column = 1, 7 do table.insert(children, cells[row * 7 + column]) end
    table.insert(rows, ui.row({ gap = 3, align = "center" }, children))
  end
  return ui.column({ gap = 3 }, rows)
end

function M.compact(ctx, expanded)
  local year, month = monthAt(0)
  return ui.column({ flexGrow = 1, gap = 5 }, {
    ui.row({ align = "center" }, {
      ui.label({ text = os.date("%B %Y", os.time({ year = year, month = month, day = 1 })), fontSize = 11, fontWeight = "medium", flexGrow = 1 }),
      helpers.iconButton("calendar", function() ctx.open("calendar") end),
    }),
    grid(year, month, expanded and 30 or 18),
  })
end

function M.detail(ctx)
  local year, month = monthAt(ctx.calendarOffset)
  return helpers.card({
    helpers.sectionTitle(noctalia.tr("panel.calendar"), helpers.iconButton("chevron-left", function() ctx.open("overview") end)),
    ui.row({ align = "center", justify = "space_between" }, {
      helpers.iconButton("chevron-left", function() ctx.shiftCalendar(-1) end),
      ui.label({ text = os.date("%B %Y", os.time({ year = year, month = month, day = 1 })), fontSize = 17, fontWeight = "bold" }),
      helpers.iconButton("chevron-right", function() ctx.shiftCalendar(1) end),
    }),
    grid(year, month, 34),
    ui.spacer({ flexGrow = 1 }),
  }, { key = "calendar-detail", flexGrow = 1 })
end

return M
