--!nonstrict

local helpers = require("../lib/ui_helpers.luau")
local M = {}
local hovered = nil

local function action(ctx, key, label, glyph, active, command)
  return helpers.compactAction(
    "quick-" .. key,
    label,
    glyph,
    active,
    hovered == key,
    command,
    function(state)
      local nextValue = state == "true" and key or nil
      if hovered ~= nextValue then hovered = nextValue; ctx.render() end
    end
  )
end

function M.build(ctx)
  local audio = ctx.snapshot.audio or {}
  local toggles = ctx.snapshot.toggles or {}
  local profile = ctx.snapshot.powerProfile or "balanced"
  local themeButton = helpers.iconButton(
    noctalia.isDarkMode() and "sun" or "moon",
    function() ctx.command("theme-toggle") end,
    noctalia.tr("panel.theme")
  )
  return helpers.card({
    helpers.sectionTitle(noctalia.tr("panel.controls"), themeButton),
    ui.separator({ color = "outline/0.16", spacing = 1 }),
    ui.row({ gap = 7 }, {
      action(ctx, "wifi", noctalia.tr("panel.wifi"), "wifi", toggles.wifi, function() ctx.command("wifi-toggle") end),
      action(ctx, "bluetooth", noctalia.tr("panel.bluetooth"), "bluetooth", toggles.bluetooth, function() ctx.command("bluetooth-toggle") end),
    }),
    ui.row({ gap = 7 }, {
      action(ctx, "dnd", noctalia.tr("panel.dnd"), "bell-off", toggles.dnd, function() ctx.command("dnd-toggle") end),
      action(ctx, "microphone", noctalia.tr("panel.microphone"), audio.inputMuted and "microphone-off" or "microphone", not audio.inputMuted, function() ctx.command("mic-mute") end),
    }),
    ui.row({ gap = 7 }, {
      action(ctx, "power", noctalia.tr("panel.performance_mode"), "gauge", profile == "performance", function() ctx.command("power-cycle") end),
      action(ctx, "caffeine", noctalia.tr("panel.awake"), "coffee", toggles.caffeine and toggles.caffeineKnown, function() ctx.command("caffeine-toggle") end),
    }),
    ui.row({ gap = 7 }, {
      action(ctx, "settings", noctalia.tr("panel.settings"), "settings", false, function() noctalia.openSettings() end),
      action(ctx, "wallpaper", noctalia.tr("panel.wallpaper"), "wallpaper", false, function() ctx.command("open-wallpaper") end),
    }),
    ui.row({ align = "center", gap = 6 }, {
      ui.box({ width = 5, height = 5, radius = 3, fill = "secondary" }),
      ui.label({
        text = profile ~= "" and profile or "balanced",
        fontSize = 10,
        color = "on_surface_variant",
        flexGrow = 1,
      }),
      ui.label({
        text = toggles.caffeineKnown and (toggles.caffeine and "ON" or "OFF") or "—",
        fontSize = 9,
        color = toggles.caffeine and "primary" or "on_surface_variant",
      }),
    }),
  }, { key = "quick-controls", height = ctx.narrow and nil or 330, justify = "space_between" })
end

return M
