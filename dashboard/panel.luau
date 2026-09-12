--!nonstrict
-- Panel coordinator: state, routes, responsive assembly and animation lifecycle.

local theme = require("./lib/theme.luau")
local profile = require("./components/profile.luau")
local quickControls = require("./components/quick_controls.luau")
local performance = require("./components/performance.luau")
local systemControls = require("./components/system_controls.luau")
local notifications = require("./components/notifications.luau")
local media = require("./components/media.luau")
local capture = require("./components/capture.luau")
local climate = require("./components/climate.luau")
local weather = require("./components/weather.luau")
local calendar = require("./components/calendar.luau")

local snapshot = noctalia.state.get("dashboard.snapshot") or {}
local view = "overview"
local climateView = "weather"
local calendarOffset = 0
local profileFrame = 0
local profileElapsed = 0
local isOpen = false

local function command(kind, value)
  noctalia.state.set("dashboard.command", { kind = kind, value = value })
end

local function narrowOutput()
  local focused = nil
  for _, output in ipairs(noctalia.outputs()) do
    if output.focused then focused = output; break end
    if focused == nil then focused = output end
  end
  if focused == nil then return false end
  local scale = tonumber(focused.scale) or 1
  if scale > 8 then scale = scale / 120 end
  local width = (tonumber(focused.width) or theme.panelWidth) / math.max(scale, 1)
  local height = (tonumber(focused.height) or theme.panelHeight) / math.max(scale, 1)
  return width < 1180 or height < 760
end

local function append(nodes, node)
  if node ~= nil then table.insert(nodes, node) end
end

local function frameCount()
  local state = snapshot.profile or {}
  local composed = type(state.composedFrames) == "table" and #state.composedFrames or 0
  local avatar = type(state.avatarFrames) == "table" and #state.avatarFrames or 0
  return math.max(composed, avatar)
end

local function syncAnimation()
  panel.setNeedsFrameTick(isOpen and frameCount() > 1)
end

local function context(narrow)
  return {
    snapshot = snapshot,
    narrow = narrow,
    profileFrame = profileFrame,
    climateView = climateView,
    calendarOffset = calendarOffset,
    command = command,
    render = render,
    open = function(nextView) view = nextView; render() end,
    setClimate = function(nextView) climateView = nextView; render() end,
    shiftCalendar = function(delta) calendarOffset += delta; render() end,
  }
end

local function overview(ctx)
  local leftNodes = { profile.build(ctx), quickControls.build(ctx) }
  append(leftNodes, capture.build(ctx))
  local left = ui.column({ key = "column-left", width = theme.leftWidth, gap = theme.columnGap }, leftNodes)
  local middle = ui.column({ key = "column-middle", width = theme.middleWidth, gap = theme.columnGap }, {
    performance.build(ctx),
    systemControls.build(ctx),
  })
  local rightNodes = { notifications.build(ctx) }
  append(rightNodes, media.build(ctx))
  append(rightNodes, climate.build(ctx))
  local right = ui.column({ key = "column-right", width = theme.rightWidth, gap = theme.columnGap }, rightNodes)
  return ui.row({ key = "dashboard-columns", flexGrow = 1, gap = theme.columnGap, align = "stretch" }, { left, middle, right })
end

local function narrowOverview(ctx)
  local nodes = { profile.build(ctx), quickControls.build(ctx), performance.build(ctx), systemControls.build(ctx), notifications.build(ctx) }
  append(nodes, media.build(ctx))
  append(nodes, climate.build(ctx))
  append(nodes, capture.build(ctx))
  return ui.scroll({ key = "dashboard-narrow", flexGrow = 1, gap = theme.cardGap }, nodes)
end

local function body(ctx)
  if view == "performance" then return performance.detail(ctx) end
  if view == "system" then return systemControls.detail(ctx) end
  if view == "notifications" then return notifications.detail(ctx) end
  if view == "media" then return media.detail(ctx) end
  if view == "weather" then return weather.detail(ctx) end
  if view == "calendar" then return calendar.detail(ctx) end
  return ctx.narrow and narrowOverview(ctx) or overview(ctx)
end

function render()
  local ctx = context(narrowOutput())
  local header = ui.row({ key = "dashboard-header", height = 26, align = "center", gap = 6 }, {
    ui.glyph({ name = "layout-dashboard", size = 14, color = "primary" }),
    ui.label({ text = noctalia.tr("panel.title"), fontSize = 13, fontWeight = "semibold", color = "on_surface_variant", flexGrow = 1 }),
    ui.button({ glyph = "bell-x", variant = "ghost", controlSize = "sm", tooltip = noctalia.tr("panel.clear_notifications"), onClick = function() command("clear-notifications") end }),
    ui.button({ glyph = "x", variant = "ghost", controlSize = "sm", onClick = function() panel.close() end }),
  })
  panel.render(ui.column({ flexGrow = 1, paddingH = 10, paddingV = 4, gap = 6 }, { header, body(ctx) }))
  syncAnimation()
end

function onOpen(contextValue)
  isOpen = true
  view = contextValue ~= nil and contextValue ~= "" and contextValue or "overview"
  if view ~= "performance" and view ~= "system" and view ~= "notifications" and view ~= "media" and view ~= "weather" and view ~= "calendar" then
    view = "overview"
  end
  calendarOffset = 0
  profileElapsed = 0
  panel.setWantsSecondTicks(true)
  render()
end

function onClose()
  isOpen = false
  panel.setNeedsFrameTick(false)
  panel.setWantsSecondTicks(false)
end

function update()
  if isOpen then render() end
end

function onFrameTick(deltaMs)
  local count = frameCount()
  if count <= 1 then syncAnimation(); return end
  profileElapsed += tonumber(deltaMs) or 0
  local interval = tonumber((snapshot.profile or {}).frameIntervalMs) or 125
  if profileElapsed >= interval then
    profileElapsed %= interval
    profileFrame = (profileFrame + 1) % count
    render()
  end
end

function onIpc(event, payload)
  if event == "view" then
    view = payload ~= nil and payload ~= "" and payload or "overview"
    if isOpen then render() end
    return "ok"
  end
  return "unknown event"
end

noctalia.state.watch("dashboard.snapshot", function(value)
  snapshot = type(value) == "table" and value or {}
  if isOpen then render() else syncAnimation() end
end)
