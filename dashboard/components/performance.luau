--!nonstrict

local helpers = require("../lib/ui_helpers.luau")
local format = require("../lib/format.luau")
local M = {}

local function metric(key, label, glyph, value, fraction, subvalue, onClick)
  return ui.column({
    key = "metric-" .. key,
    flexGrow = 1,
    gap = 5,
    padding = 8,
    radius = 8,
    fill = "surface/0.48",
    border = "outline/0.12",
    borderWidth = 1,
    onClick = onClick,
  }, {
    ui.row({ align = "center", gap = 5 }, {
      ui.glyph({ name = glyph, size = 15, color = "primary" }),
      ui.label({ text = label, fontSize = 11, color = "on_surface_variant", flexGrow = 1 }),
      ui.label({ text = value, fontSize = 15, fontWeight = "bold" }),
    }),
    ui.progress({ progress = format.clamp(fraction, 0, 1), height = 5, fill = "primary", track = "surface_variant" }),
    ui.label({ text = subvalue or "", fontSize = 9, color = "on_surface_variant", maxLines = 1 }),
  })
end

local function values(ctx)
  local stats = ctx.snapshot.system or {}
  local cpu = stats.cpu or {}
  local ram = stats.ram or {}
  local gpu = stats.gpu or {}
  local disk = (ctx.snapshot.disks or {})[1] or {}
  local cpuSub = cpu.freqMhz and string.format("%.0f MHz", cpu.freqMhz) or "—"
  if noctalia.getConfig("display_temperature") and cpu.tempC ~= nil then
    cpuSub = string.format("%.0f°C  ·  %s", cpu.tempC, cpuSub)
  end
  local gpuSub = gpu.freqMhz and string.format("%.0f MHz", gpu.freqMhz) or ""
  if gpu.tempC ~= nil then gpuSub = string.format("%.0f°C", gpu.tempC) .. (gpuSub ~= "" and "  ·  " .. gpuSub or "") end
  return cpu, ram, gpu, disk, cpuSub, gpuSub
end

local function metricRows(ctx, onClick)
  local cpu, ram, gpu, disk, cpuSub, gpuSub = values(ctx)
  local ramSub = format.bytes((ram.usedMb or 0) * 1024 * 1024) .. " / " .. format.bytes((ram.totalMb or 0) * 1024 * 1024)
  local diskSub = disk.totalBytes and (format.bytes(math.max(0, disk.totalBytes - (disk.freeBytes or 0))) .. " / " .. format.bytes(disk.totalBytes)) or "—"
  return {
    ui.row({ gap = 7 }, {
      metric("cpu", "CPU", "cpu", format.percent(cpu.usagePercent), (cpu.usagePercent or 0) / 100, cpuSub, onClick),
      metric("ram", "RAM", "device-desktop", format.percent(ram.usagePercent), (ram.usagePercent or 0) / 100, ramSub, onClick),
    }),
    ui.row({ gap = 7 }, {
      metric("disk", noctalia.tr("panel.disk"), "database", disk.usage and format.percent(disk.usage) or "—", (disk.usage or 0) / 100, diskSub, onClick),
      metric("gpu", "GPU", "cpu", gpu.usagePercent and format.percent(gpu.usagePercent) or "—", (gpu.usagePercent or 0) / 100, gpuSub, onClick),
    }),
  }
end

local function traffic(ctx)
  local network = ctx.snapshot.network or {}
  return ui.row({ gap = 7 }, {
    ui.row({ flexGrow = 1, gap = 6, align = "center", padding = 7, radius = 7, fill = "surface/0.40" }, {
      ui.glyph({ name = "arrow-down", size = 13, color = "primary" }),
      ui.column({ flexGrow = 1, gap = 1 }, {
        ui.label({ text = noctalia.tr("panel.download"), fontSize = 9, color = "on_surface_variant" }),
        ui.label({ text = format.rate(network.down), fontSize = 12, fontWeight = "bold" }),
      }),
    }),
    ui.row({ flexGrow = 1, gap = 6, align = "center", padding = 7, radius = 7, fill = "surface/0.40" }, {
      ui.glyph({ name = "arrow-up", size = 13, color = "secondary" }),
      ui.column({ flexGrow = 1, gap = 1 }, {
        ui.label({ text = noctalia.tr("panel.upload"), fontSize = 9, color = "on_surface_variant" }),
        ui.label({ text = format.rate(network.up), fontSize = 12, fontWeight = "bold" }),
      }),
    }),
  })
end

function M.build(ctx)
  local open = function() ctx.open("performance") end
  local rows = metricRows(ctx, open)
  return helpers.card({
    helpers.sectionTitle(noctalia.tr("panel.performance"), helpers.iconButton("chart-line", open)),
    rows[1],
    rows[2],
    ui.row({ align = "center" }, {
      ui.label({ text = noctalia.tr("panel.current_traffic"), fontSize = 10, fontWeight = "medium", color = "on_surface_variant", flexGrow = 1 }),
      ui.box({ width = 28, height = 2, radius = 1, fill = "primary/0.68" }),
    }),
    traffic(ctx),
    ui.column({ key = "performance-history-frame", height = 82, gap = 3, padding = 6, radius = 7, fill = "surface/0.34", border = "outline/0.10", borderWidth = 1 }, {
      ui.row({ align = "center", gap = 8 }, {
        ui.label({ text = "CPU", fontSize = 9, color = "primary" }),
        ui.label({ text = "RAM", fontSize = 9, color = "secondary" }),
        ui.spacer({ flexGrow = 1 }),
        ui.label({ text = "60 samples", fontSize = 8, color = "on_surface_variant" }),
      }),
      ui.graph({
        key = "performance-history",
        values = (ctx.snapshot.history or {}).cpu or {},
        values2 = (ctx.snapshot.history or {}).ram or {},
        color = "primary",
        color2 = "secondary",
        height = 56,
        lineWidth = 2,
        fillOpacity = 0.18,
      }),
    }),
  }, { key = "performance", height = ctx.narrow and nil or 390 })
end

function M.detail(ctx)
  local rows = metricRows(ctx, nil)
  local children = {
    helpers.sectionTitle(noctalia.tr("panel.performance"), helpers.iconButton("chevron-left", function() ctx.open("overview") end)),
    ui.column({ height = 168, gap = 4, padding = 9, radius = 8, fill = "surface/0.36", border = "outline/0.12", borderWidth = 1 }, {
      ui.row({ align = "center", gap = 10 }, {
        ui.label({ text = "CPU", fontSize = 10, color = "primary" }),
        ui.label({ text = "RAM", fontSize = 10, color = "secondary" }),
        ui.spacer({ flexGrow = 1 }),
        ui.label({ text = "60 samples", fontSize = 9, color = "on_surface_variant" }),
      }),
      ui.graph({ key = "performance-history-detail", values = (ctx.snapshot.history or {}).cpu or {}, values2 = (ctx.snapshot.history or {}).ram or {}, color = "primary", color2 = "secondary", height = 134, lineWidth = 2, fillOpacity = 0.18 }),
    }),
    rows[1], rows[2], traffic(ctx),
    helpers.sectionTitle(noctalia.tr("panel.disk")),
  }
  local disks = ctx.snapshot.disks or {}
  if #disks == 0 then
    table.insert(children, helpers.emptyState("database", noctalia.tr("panel.no_disks"), { height = 86 }))
  else
    local diskRows = {}
    for index, disk in ipairs(disks) do
      table.insert(diskRows, ui.column({ key = "disk-" .. tostring(disk.path or index), gap = 4, padding = 7, radius = 7, fill = "surface/0.38" }, {
        ui.row({ align = "center", gap = 7 }, {
          ui.label({ text = disk.path or "—", fontSize = 11, fontWeight = "medium", maxLines = 1, flexGrow = 1 }),
          ui.label({ text = format.percent(disk.usage), fontSize = 11, fontWeight = "bold" }),
          ui.label({ text = format.bytes(disk.freeBytes) .. " free", fontSize = 9, color = "on_surface_variant" }),
        }),
        ui.progress({ progress = (disk.usage or 0) / 100, height = 5, fill = "tertiary", track = "surface_variant" }),
      }))
    end
    table.insert(children, ui.scroll({ height = 135, gap = 6 }, diskRows))
  end
  return helpers.card(children, { key = "performance-detail", flexGrow = 1 })
end

return M
