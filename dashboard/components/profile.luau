--!nonstrict

local helpers = require("../lib/ui_helpers.luau")
local theme = require("../lib/theme.luau")
local M = {}

local function selected(frames, frame)
  if type(frames) ~= "table" or #frames == 0 then return nil end
  return frames[(frame % #frames) + 1]
end

function M.build(ctx)
  local profile = ctx.snapshot.profile or {}
  local composed = selected(profile.composedFrames, ctx.profileFrame)
  if composed ~= nil then
    return ui.image({
      key = "profile-composed",
      path = composed,
      width = theme.leftWidth,
      height = 132,
      radius = theme.cardRadius,
      fit = "cover",
      border = theme.cardBorder,
      borderWidth = 1,
    })
  end

  local avatarPath = selected(profile.avatarFrames, ctx.profileFrame)
    or (profile.avatarPath ~= "" and profile.avatarPath or nil)
  local avatar
  if avatarPath ~= nil then
    avatar = ui.image({
      key = "profile-avatar",
      path = avatarPath,
      width = 68,
      height = 68,
      radius = 18,
      fit = "cover",
      border = "primary/0.52",
      borderWidth = 2,
    })
  else
    avatar = ui.column({
      width = 68,
      height = 68,
      radius = 18,
      fill = "primary/0.14",
      border = "primary/0.42",
      borderWidth = 2,
      align = "center",
      justify = "center",
    }, { ui.glyph({ name = "user", size = 31, color = "primary" }) })
  end

  local identity = ui.column({ flexGrow = 1, gap = 3 }, {
    ui.label({ text = profile.name or "User", fontSize = 19, fontWeight = "bold", maxLines = 1 }),
    ui.row({ gap = 5, align = "center" }, {
      ui.glyph({ name = "device-desktop", size = 12, color = "secondary" }),
      ui.label({ text = profile.session or "Wayland", fontSize = 10, color = "on_surface_variant", maxLines = 1 }),
    }),
    ui.label({ text = profile.time or noctalia.formatTime("%H:%M"), fontSize = 24, fontWeight = "bold", color = "primary" }),
  })

  local children = { avatar, identity }
  if profile.coverPath ~= nil and profile.coverPath ~= "" then
    table.insert(children, ui.image({
      key = "profile-cover-fallback",
      path = profile.coverPath,
      width = 54,
      height = 68,
      radius = 10,
      fit = "cover",
      opacity = 0.76,
    }))
  end
  return helpers.card({ ui.row({ flexGrow = 1, align = "center", gap = 11 }, children) }, {
    key = "profile-native",
    width = ctx.narrow and nil or theme.leftWidth,
    height = 132,
    justify = "center",
  })
end

return M
