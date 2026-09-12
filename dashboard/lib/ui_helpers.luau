--!nonstrict

local theme = require("./theme.luau")
local M = {}

local function copyProps(source)
  local target = {}
  for key, value in pairs(source or {}) do target[key] = value end
  return target
end

function M.card(children, props)
  local out = copyProps(props)
  if out.fill == nil then out.fill = theme.cardFill end
  if out.radius == nil then out.radius = theme.cardRadius end
  if out.border == nil then out.border = theme.cardBorder end
  if out.borderWidth == nil then out.borderWidth = 1 end
  if out.padding == nil then out.padding = 10 end
  if out.gap == nil then out.gap = 7 end
  return ui.column(out, children)
end

function M.sectionTitle(title, action, props)
  local children = {
    ui.label({ text = title, fontSize = 15, fontWeight = "bold", color = "on_surface", flexGrow = 1 }),
  }
  if action ~= nil then table.insert(children, action) end
  local out = copyProps(props)
  out.align = out.align or "center"
  out.gap = out.gap or 6
  return ui.row(out, children)
end

function M.iconButton(glyph, onClick, tooltip, variant)
  return ui.button({
    glyph = glyph,
    glyphSize = 15,
    variant = variant or "ghost",
    controlSize = "sm",
    tooltip = tooltip,
    onClick = onClick,
  })
end

function M.compactAction(key, label, glyph, active, hovered, onClick, onHover)
  local fill = "surface/0.34"
  local border = "outline/0.16"
  local iconColor = "on_surface_variant"
  if active then
    fill = "primary/0.14"
    border = "primary/0.48"
    iconColor = "primary"
  elseif hovered then
    fill = "surface/0.62"
    border = "outline/0.38"
    iconColor = "on_surface"
  end
  return ui.row({
    key = key,
    height = 36,
    gap = 7,
    paddingH = 9,
    align = "center",
    fill = fill,
    radius = 8,
    border = border,
    borderWidth = 1,
    flexGrow = 1,
    onClick = onClick,
    onHover = onHover,
  }, {
    ui.glyph({ name = glyph, size = 15, color = iconColor }),
    ui.label({
      text = label,
      fontSize = 11,
      fontWeight = active and "semibold" or "medium",
      color = active and "on_surface" or "on_surface_variant",
      maxLines = 1,
      flexGrow = 1,
    }),
  })
end

function M.emptyState(glyph, text, props)
  local out = copyProps(props)
  out.align = out.align or "center"
  out.justify = out.justify or "center"
  out.gap = out.gap or 7
  return ui.column(out, {
    ui.glyph({ name = glyph, size = 26, color = "on_surface_variant" }),
    ui.label({ text = text, fontSize = 12, color = "on_surface_variant", textAlign = "center", maxLines = 2 }),
  })
end

return M
