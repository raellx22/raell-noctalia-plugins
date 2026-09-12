--!nonstrict

local snapshot = noctalia.state.get("dashboard.snapshot") or {}

local function render()
  local media = snapshot.media or {}
  local stats = snapshot.system
  local layout = barWidget.isVertical() and ui.column or ui.row
  local children = {
    ui.glyph({ name = "layout-dashboard", size = 15, color = "primary" }),
  }

  if noctalia.getConfig("show_media") and media.active then
    local title = media.title or ""
    local artist = media.artist or ""
    local text = title
    if artist ~= "" then text = artist .. " — " .. title end
    if text == "" then text = "Media" end
    table.insert(children, ui.label({ text = text, maxWidth = 180, maxLines = 1, fontWeight = "medium" }))
    table.insert(children, ui.button({
      key = "bar-media-toggle",
      glyph = media.status == "Playing" and "player-pause" or "player-play",
      glyphSize = 14,
      variant = "ghost",
      controlSize = "sm",
      tooltip = noctalia.tr("bar.play_pause"),
      onClick = function() noctalia.state.set("dashboard.command", { kind = "media-toggle" }) end,
    }))
  elseif stats ~= nil then
    table.insert(children, ui.label({
      text = string.format("CPU %.0f%%", stats.cpu.usagePercent or 0),
      fontWeight = "medium",
    }))
  end

  barWidget.render(layout({ gap = 6, align = "center" }, children))
end

function onClick()
  noctalia.togglePanel("raell/dashboard:dashboard")
end

function onMiddleClick()
  noctalia.openSettings()
end

noctalia.state.watch("dashboard.snapshot", function(value)
  snapshot = type(value) == "table" and value or {}
  render()
end)

render()
