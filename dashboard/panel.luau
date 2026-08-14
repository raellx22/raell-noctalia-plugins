--!nonstrict
-- The v5 host owns the surface and palette. This script composes dashboard cards
-- from the retained ui.* vocabulary and sends all mutations to the service.
--
-- Vertical budget: the panel is 700px tall. Root padding (2x10) + header (28) +
-- header gap (6) leaves 646px for the card row. Every column keeps its intrinsic
-- content below that and hands the remainder to exactly one flexGrow card, so a
-- column can never push a card past the panel edge.

local snapshot = {}
local view = "overview"
local calendarOffset = 0
local profileFrame = 0
local profileFrameElapsed = 0

local function command(kind, value)
  noctalia.state.set("dashboard.command", { kind = kind, value = value })
end

local function percent(value)
  return string.format("%.0f%%", tonumber(value) or 0)
end
local function weatherCodeText(code)
  local labels = {
    [0] = "Clear", [1] = "Mostly clear", [2] = "Partly cloudy", [3] = "Overcast",
    [45] = "Fog", [51] = "Drizzle", [61] = "Rain", [71] = "Snow",
    [80] = "Rain showers", [95] = "Thunderstorm",
  }
  return labels[code] or "Weather"
end
local function weatherCodeGlyph(code)
  local value = tonumber(code) or 0
  if value == 0 then return "sun" end
  if value <= 3 then return "cloud-sun" end
  if value == 71 then return "snowflake" end
  if value >= 95 then return "bolt" end
  return "cloud-rain"
end



local function bytes(value)
  local number = tonumber(value) or 0
  if number >= 1024 * 1024 * 1024 then return string.format("%.1f GiB", number / 1024 / 1024 / 1024) end
  if number >= 1024 * 1024 then return string.format("%.1f MiB", number / 1024 / 1024) end
  return string.format("%.0f KiB", number / 1024)
end
local function rate(value)
  local number = tonumber(value) or 0
  if number >= 1024 * 1024 then return string.format("%.1f MB/s", number / 1024 / 1024) end
  if number >= 1024 then return string.format("%.1f KB/s", number / 1024) end
  return string.format("%.0f B/s", number)
end

local function mediaTime(value)
  local seconds = math.max(0, math.floor(tonumber(value) or 0))
  return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function relativeTime(milliseconds)
  local seconds = math.max(0, (noctalia.nowMs() - (tonumber(milliseconds) or 0)) / 1000)
  if seconds < 60 then
    return noctalia.tr("panel.time_now")
  end
  if seconds < 3600 then
    return noctalia.tr("panel.time_minutes", { count = math.floor(seconds / 60) })
  end
  if seconds < 86400 then
    return noctalia.tr("panel.time_hours", { count = math.floor(seconds / 3600) })
  end
  return noctalia.tr("panel.time_days", { count = math.floor(seconds / 86400) })
end

local function profileImagePath(kind, fallback)
  local profile = snapshot.profile or {}
  local frames = profile[kind .. "Frames"]
  if type(frames) == "table" and #frames > 0 then
    return frames[(profileFrame % #frames) + 1]
  end
  return fallback
end



local function card(children, props)
  props = props or {}
  props.fill = props.fill or "surface_variant/0.5"
  props.radius = props.radius or 12
  props.border = props.border or "primary/0.12"
  props.borderWidth = props.borderWidth or 1
  props.padding = props.padding or 10
  props.gap = props.gap or 6
  return ui.column(props, children)
end

local function sectionTitle(title, action)
  local children = { ui.label({ text = title, fontSize = 15, fontWeight = "bold", flexGrow = 1 }) }
  if action ~= nil then table.insert(children, action) end
  return ui.row({ align = "center", gap = 6 }, children)
end

local function tile(label, glyph, active, onClick)
  return ui.button({
    text = label,
    glyph = glyph,
    variant = active and "primary" or "default",
    selected = active,
    controlSize = "lg",
    flexGrow = 1,
    onClick = onClick,
  })
end

local function metric(label, glyph, value, fraction, onClick, subvalue)
  local children = {
    ui.row({ align = "center", gap = 5 }, {
      ui.glyph({ name = glyph, size = 18, color = "primary" }),
      ui.label({ text = label, fontSize = 13, color = "on_surface_variant", flexGrow = 1 }),
      ui.label({ text = value, fontSize = 16, fontWeight = "bold" }),
    }),
    ui.progress({ progress = math.max(0, math.min(1, fraction or 0)), height = 7, fill = "primary", track = "surface_variant" }),
  }
  if subvalue ~= nil and subvalue ~= "" then
    table.insert(children, ui.label({ text = subvalue, fontSize = 11, color = "on_surface_variant", maxLines = 1 }))
  end
  return ui.column({
    key = label,
    gap = 4,
    padding = 10,
    radius = 8,
    fill = "surface/0.58",
    flexGrow = 1,
    onClick = onClick,
  }, children)
end

local function profileCard()
  local name = noctalia.getConfig("profile_name")
  if name == nil or name == "" then name = noctalia.getenv("USER") or "Raell" end
  local session = snapshot.session or {}
  local identity = {
    ui.label({ text = name, fontSize = 20, fontWeight = "bold" }),
    ui.row({ gap = 6, align = "center" }, {
      ui.glyph({ name = "device-desktop", size = 12, color = "primary" }),
      ui.label({ text = session.desktop or "Wayland", fontSize = 11, color = "on_surface_variant" }),
    }),
    ui.label({ text = noctalia.formatTime("%H:%M"), fontSize = 25, fontWeight = "bold", color = "primary" }),
  }
  local avatar = noctalia.getConfig("avatar_path")
  local avatarNode
  if avatar ~= nil and avatar ~= "" then
    avatarNode = ui.image({ path = profileImagePath("avatar", noctalia.expandPath(avatar)), width = 62, height = 62, radius = 16, fit = "cover", border = "primary/0.45", borderWidth = 2 })
  else
    avatarNode = ui.column({ width = 62, height = 62, radius = 16, fill = "primary/0.2", border = "primary/0.45", borderWidth = 2, align = "center", justify = "center" }, {
      ui.glyph({ name = "user", size = 30, color = "primary" }),
    })
  end
  -- v4 painted the cover as the card background with the avatar and text on top.
  -- The v5 declarative tree has no stacking ('image' cannot have children), so the
  -- cover shares the same band instead: avatar | identity | cover, one compact row.
  local children = { avatarNode, ui.column({ flexGrow = 1, gap = 4 }, identity) }
  local cover = noctalia.getConfig("profile_cover_path")
  if cover ~= nil and cover ~= "" then
    table.insert(children, ui.image({ path = profileImagePath("cover", noctalia.expandPath(cover)), width = 62, height = 62, radius = 16, fit = "cover" }))
  end
  return card({ ui.row({ align = "center", gap = 12 }, children) })
end

local function quickControls()
  local audio = snapshot.audio or {}
  local toggles = snapshot.toggles or {}
  return card({
    sectionTitle(noctalia.tr("panel.controls"), ui.button({ glyph = noctalia.isDarkMode() and "sun" or "moon", variant = "ghost", controlSize = "sm", tooltip = noctalia.tr("panel.theme"), onClick = function() command("theme-toggle") end })),
    ui.row({ gap = 7, flexGrow = 1 }, {
      tile(noctalia.tr("panel.wifi"), "wifi", toggles.wifi, function() command("wifi-toggle") end),
      tile(noctalia.tr("panel.bluetooth"), "bluetooth", toggles.bluetooth, function() command("bluetooth-toggle") end),
    }),
    ui.row({ gap = 7, flexGrow = 1 }, {
      tile(noctalia.tr("panel.dnd"), "bell-off", toggles.dnd, function() command("dnd-toggle") end),
      tile(noctalia.tr("panel.microphone"), audio.inputMuted and "microphone-off" or "microphone", not audio.inputMuted, function() command("mic-mute") end),
    }),
    ui.row({ gap = 7, flexGrow = 1 }, {
      tile(noctalia.tr("panel.performance_mode"), "gauge", false, function() command("power-cycle") end),
      tile(noctalia.tr("panel.awake"), "coffee", toggles.caffeine, function() command("caffeine-toggle") end),
    }),
    -- Wrapped in a flexGrow row so the four tile rows share the card's spare
    -- height and the buttons stretch, instead of leaving a gap like v4 never had.
    ui.row({ flexGrow = 1 }, {
      tile(noctalia.tr("panel.settings"), "settings", false, function() noctalia.openSettings() end),
    }),
  }, { flexGrow = 1, minHeight = 200 })
end

local function audioCard()
  local audio = snapshot.audio or {}
  local brightness = snapshot.brightness or 0
  local function sliderRow(label, glyph, value, onChange, onGlyphClick)
    local icon = onGlyphClick and ui.button({ glyph = glyph, variant = "ghost", controlSize = "sm", onClick = onGlyphClick })
      or ui.glyph({ name = glyph, size = 17, color = "primary" })
    return ui.row({ align = "center", gap = 8 }, {
      icon,
      ui.column({ flexGrow = 1, gap = 2 }, {
        ui.row({ align = "center" }, {
          ui.label({ text = label, fontSize = 11, color = "on_surface_variant", flexGrow = 1 }),
          ui.label({ text = percent(value), fontSize = 11, fontWeight = "bold" }),
        }),
        ui.slider({ min = 0, max = 100, step = 1, value = value, controlSize = "lg", onChange = onChange }),
      }),
    })
  end
  return card({
    sectionTitle(noctalia.tr("panel.system"), ui.button({ glyph = "adjustments", variant = "ghost", controlSize = "sm", tooltip = noctalia.tr("panel.audio_details"), onClick = function() view = "media"; render() end })),
    sliderRow(noctalia.tr("panel.volume"), audio.outputMuted and "volume-off" or "volume", (audio.output or 0) * 100, function(value) command("volume", value) end, function() command("volume-mute") end),
    sliderRow(noctalia.tr("panel.microphone"), audio.inputMuted and "microphone-off" or "microphone", (audio.input or 0) * 100, function(value) command("mic-volume", value) end, function() command("mic-mute") end),
    sliderRow(noctalia.tr("panel.brightness"), "sun", brightness, function(value) command("brightness", value) end),
  })
end

local function performanceCard(compact)
  local stats = snapshot.system or {}
  local cpu = stats.cpu or {}
  local ram = stats.ram or {}
  local gpu = stats.gpu or {}
  local disk = (snapshot.disks or {})[1] or {}
  local network = snapshot.network or {}
  local openDetails = function() view = "performance"; render() end
  local cpuSub = cpu.freqMhz and string.format("%.0f MHz", cpu.freqMhz) or ""
  if noctalia.getConfig("display_temperature") and cpu.tempC ~= nil then
    cpuSub = string.format("%.0f°C", cpu.tempC) .. (cpuSub ~= "" and " • " .. cpuSub or "")
  end
  local ramSub = bytes((ram.usedMb or 0) * 1024 * 1024) .. " / " .. bytes((ram.totalMb or 0) * 1024 * 1024)
  local diskSub = disk.totalBytes and (bytes(math.max(0, disk.totalBytes - (disk.freeBytes or 0))) .. " / " .. bytes(disk.totalBytes)) or ""
  local gpuSub = gpu.tempC and string.format("%.0f°C", gpu.tempC) or ""
  local children = {
    sectionTitle(noctalia.tr("panel.performance"), ui.button({ glyph = "chart-line", variant = "ghost", controlSize = "sm", onClick = openDetails })),
    ui.row({ gap = 7 }, {
      metric("CPU", "cpu", percent(cpu.usagePercent), (cpu.usagePercent or 0) / 100, openDetails, cpuSub),
      metric("RAM", "device-desktop", percent(ram.usagePercent), (ram.usagePercent or 0) / 100, openDetails, ramSub),
    }),
    ui.row({ gap = 7 }, {
      metric(noctalia.tr("panel.disk"), "database", percent(disk.usage), (disk.usage or 0) / 100, openDetails, diskSub),
      metric("GPU", "cpu", gpu.usagePercent and percent(gpu.usagePercent) or "—", (gpu.usagePercent or 0) / 100, openDetails, gpuSub),
    }),
  }
  if not compact then
    table.insert(children, ui.label({ text = noctalia.tr("panel.current_traffic"), fontSize = 11, fontWeight = "medium", color = "on_surface_variant" }))
    table.insert(children, ui.row({ gap = 7 }, {
      ui.column({ flexGrow = 1, gap = 2, padding = 7, radius = 8, fill = "surface/0.58" }, {
        ui.row({ gap = 5, align = "center" }, {
          ui.glyph({ name = "arrow-down", size = 13, color = "primary" }),
          ui.label({ text = noctalia.tr("panel.download"), fontSize = 10, color = "on_surface_variant" }),
        }),
        ui.label({ text = rate(network.down), fontSize = 13, fontWeight = "bold" }),
      }),
      ui.column({ flexGrow = 1, gap = 2, padding = 7, radius = 8, fill = "surface/0.58" }, {
        ui.row({ gap = 5, align = "center" }, {
          ui.glyph({ name = "arrow-up", size = 13, color = "primary" }),
          ui.label({ text = noctalia.tr("panel.upload"), fontSize = 10, color = "on_surface_variant" }),
        }),
        ui.label({ text = rate(network.up), fontSize = 13, fontWeight = "bold" }),
      }),
    }))
    -- The graph absorbs the column's spare height, so nothing is pushed onto the
    -- card border the way justify="space_between" did.
    table.insert(children, ui.graph({ values = (snapshot.history or {}).cpu or {}, values2 = (snapshot.history or {}).ram or {}, color = "primary", color2 = "secondary", flexGrow = 1, lineWidth = 2, fillOpacity = 0.16 }))
  end
  return card(children, compact and {} or { flexGrow = 1, minHeight = 300 })
end

local function disksCard()
  if not noctalia.getConfig("show_disks") then return nil end
  local rows = { sectionTitle(noctalia.tr("panel.disk")) }
  for _, disk in ipairs(snapshot.disks or {}) do
    local diskLabel = disk.path
    if #diskLabel > 24 then diskLabel = "…" .. string.sub(diskLabel, -20) end
    table.insert(rows, ui.column({ gap = 3 }, {
      ui.row({ gap = 6, align = "center" }, {
        ui.label({ text = diskLabel, fontSize = 11, flexGrow = 1, maxLines = 1 }),
        ui.label({ text = percent(disk.usage), fontSize = 11, fontWeight = "bold" }),
        ui.label({ text = bytes(disk.freeBytes) .. " free", fontSize = 9, color = "on_surface_variant" }),
      }),
      ui.progress({ progress = (disk.usage or 0) / 100, height = 5, fill = "tertiary", track = "surface_variant" }),
    }))
  end
  if #rows == 1 then table.insert(rows, ui.label({ text = noctalia.tr("panel.no_disks"), color = "on_surface_variant", fontSize = 12 })) end
  return card(rows, { flexGrow = 1 })
end

local function notificationRow(item)
  local urgent = item.urgency == "critical"
  local accent = urgent and "error" or (item.active and "primary" or "on_surface_variant")
  local leading
  if item.icon ~= "" then
    leading = ui.image({ path = item.icon, width = 26, height = 26, radius = 6, fit = "cover" })
  else
    leading = ui.glyph({ name = "bell", size = 18, color = accent })
  end
  local lines = {
    ui.row({ align = "center", gap = 6 }, {
      ui.label({ text = item.app ~= "" and item.app or noctalia.tr("panel.notifications"), fontSize = 11, fontWeight = "bold", color = accent, flexGrow = 1, maxLines = 1 }),
      ui.label({ text = relativeTime(item.receivedMs), fontSize = 9, color = "on_surface_variant" }),
    }),
    ui.label({ text = item.summary ~= "" and item.summary or noctalia.tr("panel.unknown_title"), fontSize = 11, maxLines = 1 }),
  }
  if item.body ~= "" then
    table.insert(lines, ui.label({ text = item.body, fontSize = 10, color = "on_surface_variant", maxLines = 1 }))
  end
  return ui.row({
    key = "note-" .. tostring(item.id) .. "-" .. tostring(item.receivedMs),
    align = "center",
    gap = 8,
    padding = 8,
    radius = 8,
    fill = item.active and "primary/0.10" or "surface/0.58",
  }, {
    leading,
    ui.column({ flexGrow = 1, gap = 2 }, lines),
  })
end

local function notificationsCard()
  local items = snapshot.notifications or {}
  local children = {
    sectionTitle(noctalia.tr("panel.notifications"), ui.row({ align = "center", gap = 4 }, {
      ui.button({ glyph = "external-link", variant = "ghost", controlSize = "sm", tooltip = noctalia.tr("panel.open_notifications"), onClick = function() command("open-notifications") end }),
      ui.button({ glyph = "trash", variant = "ghost", controlSize = "sm", tooltip = noctalia.tr("panel.clear_history"), onClick = function() command("clear-history") end }),
    })),
  }
  if #items == 0 then
    table.insert(children, ui.column({ flexGrow = 1, align = "center", justify = "center", gap = 6 }, {
      ui.glyph({ name = "bell-off", size = 26, color = "on_surface_variant" }),
      ui.label({ text = noctalia.tr("panel.notifications_empty"), fontSize = 12, color = "on_surface_variant" }),
    }))
  else
    local rows = {}
    for _, item in ipairs(items) do
      table.insert(rows, notificationRow(item))
    end
    table.insert(children, ui.scroll({ flexGrow = 1, gap = 6 }, rows))
  end
  return card(children, { flexGrow = 1, minHeight = 150 })
end

local function mediaCard(detail)
  local media = snapshot.media or {}
  local children = { sectionTitle(noctalia.tr("panel.media"), ui.button({ glyph = detail and "chevron-left" or "chevron-right", variant = "ghost", controlSize = "sm", onClick = function() view = detail and "overview" or "media"; render() end })) }
  if media.active then
    local controls = ui.row({ justify = "center", gap = 2 }, {
      ui.button({ glyph = "player-skip-back", variant = "ghost", controlSize = "sm", onClick = function() command("media-previous") end }),
      ui.button({ glyph = media.status == "Playing" and "player-pause" or "player-play", variant = "primary", controlSize = "sm", onClick = function() command("media-toggle") end }),
      ui.button({ glyph = "player-skip-forward", variant = "ghost", controlSize = "sm", onClick = function() command("media-next") end }),
    })
    local content = {
      ui.column({ flexGrow = 1, gap = 3 }, {
        ui.label({ text = media.title ~= "" and (media.title or "") or noctalia.tr("panel.unknown_title"), fontSize = 15, fontWeight = "bold", maxLines = 1 }),
        ui.label({ text = media.artist or "", fontSize = 13, color = "on_surface_variant", maxLines = 1 }),
        ui.label({ text = media.album or "", fontSize = 12, color = "on_surface_variant", maxLines = 1 }),
      }),
    }
    if media.artPath ~= nil and media.artPath ~= "" then table.insert(content, 1, ui.image({ path = media.artPath, width = detail and 132 or 64, height = detail and 132 or 64, radius = 8, fit = "cover" })) end
    if not detail then table.insert(content, controls) end
    table.insert(children, ui.row({ align = "center", gap = 7 }, content))
    if (media.duration or 0) > 0 then
      table.insert(children, ui.progress({ progress = math.min(1, (media.position or 0) / media.duration), height = 5, fill = "primary", track = "surface_variant" }))
      table.insert(children, ui.row({ justify = "space_between" }, {
        ui.label({ text = mediaTime(media.position), fontSize = 10, color = "on_surface_variant" }),
        ui.label({ text = mediaTime(media.duration), fontSize = 10, color = "on_surface_variant" }),
      }))
    end
    if detail then table.insert(children, controls) end
  else
    table.insert(children, ui.row({ align = "center", justify = "center", gap = 8, paddingV = 8 }, {
      ui.glyph({ name = "music", size = 22, color = "on_surface_variant" }),
      ui.label({ text = noctalia.tr("panel.nothing_playing"), color = "on_surface_variant", fontSize = 12 }),
    }))
  end
  return card(children, detail and { flexGrow = 1 } or nil)
end

local function captureCard()
  if not noctalia.getConfig("show_capture") then return nil end
  local capture = snapshot.capture or {}
  local isRecording = capture.state == "recording" or capture.state == "selecting" or capture.state == "converting"
  local actions = {}
  if isRecording then
    table.insert(actions, ui.row({ align = "center", gap = 8 }, {
      ui.glyph({ name = "recording", size = 18, color = "error" }),
      ui.label({ text = noctalia.tr("panel.capture_" .. capture.state), flexGrow = 1, fontWeight = "bold" }),
      ui.button({ text = noctalia.tr("panel.stop"), variant = "destructive", controlSize = "sm", onClick = function() command("capture-stop") end }),
    }))
  else
    table.insert(actions, ui.row({ gap = 7 }, {
      ui.button({ text = noctalia.tr("panel.record_gif"), glyph = "gif", controlSize = "sm", flexGrow = 1, onClick = function() command("capture-gif") end }),
      ui.button({ text = noctalia.tr("panel.record_mp4"), glyph = "video", controlSize = "sm", flexGrow = 1, onClick = function() command("capture-mp4") end }),
    }))
    table.insert(actions, ui.row({ gap = 7 }, {
      ui.button({ text = noctalia.tr("panel.screenshot_area"), glyph = "crop", controlSize = "sm", flexGrow = 1, onClick = function() command("screenshot-area") end }),
      ui.button({ text = noctalia.tr("panel.screenshot_screen"), glyph = "screenshot", controlSize = "sm", flexGrow = 1, onClick = function() command("screenshot-screen") end }),
    }))
    table.insert(actions, ui.button({ text = noctalia.tr("panel.wallpaper"), glyph = "wallpaper", controlSize = "sm", onClick = function() command("open-wallpaper") end }))
  end
  return card({
    sectionTitle(noctalia.tr("panel.capture")),
    ui.label({ text = noctalia.tr("panel.capture_integrated"), fontSize = 10, color = "on_surface_variant" }),
    ui.column({ gap = 7 }, actions),
  })
end

local function weatherCard(detail, props)
  local enabled = noctalia.getConfig("show_weather")
  local weather = snapshot.weather or {}
  local action = enabled and ui.button({ glyph = detail and "chevron-left" or "chevron-right", variant = "ghost", controlSize = "sm", onClick = function() view = detail and "overview" or "weather"; render() end })
    or ui.button({ glyph = "settings", variant = "ghost", controlSize = "sm", tooltip = noctalia.tr("panel.configure_weather"), onClick = function() noctalia.openSettings() end })
  local children = { sectionTitle(noctalia.tr("panel.weather"), action) }
  if enabled and weather.ready then
    -- v4's compact face: one big icon + temperature row, then the 5-day strip.
    table.insert(children, ui.row({ align = "center", gap = 10 }, {
      ui.glyph({ name = weatherCodeGlyph(weather.code), size = detail and 42 or 38, color = "primary" }),
      ui.column({ flexGrow = 1, gap = 1 }, {
        ui.label({ text = string.format("%.0f°", weather.temperature or 0), fontSize = detail and 32 or 28, fontWeight = "bold" }),
        ui.label({ text = weather.condition or "", fontSize = 12, color = "on_surface_variant", maxLines = 1 }),
      }),
      ui.column({ align = "end", gap = 2 }, {
        ui.label({ text = "💧 " .. percent(weather.humidity), fontSize = 11 }),
        ui.label({ text = "↗ " .. string.format("%.0f km/h", weather.wind or 0), fontSize = 11 }),
      }),
    }))
    if detail then
      -- The metrics the compact face drops live here, where there is room.
      table.insert(children, ui.row({ gap = 7 }, {
        ui.column({ flexGrow = 1, gap = 1, padding = 6, radius = 7, fill = "surface/0.42" }, {
          ui.label({ text = noctalia.tr("panel.feels_like"), fontSize = 9, color = "on_surface_variant" }),
          ui.label({ text = string.format("%.0f°", weather.apparent or weather.temperature or 0), fontSize = 11, fontWeight = "bold" }),
        }),
        ui.column({ flexGrow = 1, gap = 1, padding = 6, radius = 7, fill = "surface/0.42" }, {
          ui.label({ text = noctalia.tr("panel.sunrise"), fontSize = 9, color = "on_surface_variant" }),
          ui.label({ text = string.sub(weather.sunrise or "—", 12, 16), fontSize = 11, fontWeight = "bold" }),
        }),
        ui.column({ flexGrow = 1, gap = 1, padding = 6, radius = 7, fill = "surface/0.42" }, {
          ui.label({ text = noctalia.tr("panel.sunset"), fontSize = 9, color = "on_surface_variant" }),
          ui.label({ text = string.sub(weather.sunset or "—", 12, 16), fontSize = 11, fontWeight = "bold" }),
        }),
      }))
      table.insert(children, ui.label({ text = weather.location or "", fontSize = 12, color = "on_surface_variant" }))
      for _, day in ipairs(weather.forecast or {}) do
        table.insert(children, ui.row({ key = day.date, align = "center", gap = 8, paddingV = 4 }, {
          ui.glyph({ name = weatherCodeGlyph(day.code), size = 18, color = "primary" }),
          ui.label({ text = day.date or "", fontSize = 12, flexGrow = 1 }),
          ui.label({ text = weatherCodeText(day.code), fontSize = 11, color = "on_surface_variant", flexGrow = 1 }),
          ui.label({ text = string.format("%.0f° / %.0f°", day.high or 0, day.low or 0), fontSize = 12, fontWeight = "medium" }),
        }))
      end
    else
      local forecast = {}
      for index, day in ipairs(weather.forecast or {}) do
        if index > 5 then break end
        local year, month, date = string.match(day.date or "", "(%d+)%-(%d+)%-(%d+)")
        local weekday = day.date or ""
        if year ~= nil then
          -- No byte truncation: %a is already abbreviated and string.sub would
          -- split multi-byte characters (pt-BR "sáb" became "sá").
          weekday = os.date("%a", os.time({ year = tonumber(year), month = tonumber(month), day = tonumber(date) }))
        end
        table.insert(forecast, ui.column({ key = day.date, flexGrow = 1, align = "center", gap = 3 }, {
          ui.label({ text = weekday, fontSize = 10, color = "on_surface_variant" }),
          ui.glyph({ name = weatherCodeGlyph(day.code), size = 24, color = "primary" }),
          ui.label({ text = string.format("%.0f°/%.0f°", day.high or 0, day.low or 0), fontSize = 10 }),
        }))
      end
      if #forecast > 0 then table.insert(children, ui.row({ gap = 4 }, forecast)) end
    end
  else
    table.insert(children, ui.label({ text = noctalia.tr("panel.weather_unavailable"), color = "on_surface_variant", fontSize = 12, maxLines = 2 }))
  end
  return card(children, detail and { flexGrow = 1 } or props)
end

local function calendarGrid(year, month, cellHeight)
  local now = os.date("*t")
  local first = os.date("*t", os.time({ year = year, month = month, day = 1 }))
  local nextMonth = month == 12 and 1 or month + 1
  local nextYear = month == 12 and year + 1 or year
  local days = math.floor((os.time({ year = nextYear, month = nextMonth, day = 1 }) - os.time({ year = year, month = month, day = 1 })) / 86400)
  local cells = {}
  for _, label in ipairs({
    noctalia.tr("panel.weekday_mon"), noctalia.tr("panel.weekday_tue"), noctalia.tr("panel.weekday_wed"),
    noctalia.tr("panel.weekday_thu"), noctalia.tr("panel.weekday_fri"), noctalia.tr("panel.weekday_sat"),
    noctalia.tr("panel.weekday_sun"),
  }) do
    table.insert(cells, ui.label({ text = label, fontSize = 10, color = "on_surface_variant", textAlign = "center", flexGrow = 1 }))
  end
  local start = ((first.wday + 5) % 7) + 1
  for index = 1, 42 do
    local day = index - start + 1
    local visible = day >= 1 and day <= days
    local today = visible and day == now.day and month == now.month and year == now.year
    table.insert(cells, ui.column({ key = "day-" .. year .. "-" .. month .. "-" .. index, height = cellHeight, radius = 6, fill = today and "primary" or "surface/0.4", flexGrow = 1, align = "center", justify = "center" }, {
      ui.label({ text = visible and tostring(day) or "", textAlign = "center", fontSize = cellHeight > 22 and 12 or 10, color = today and "on_primary" or "on_surface" }),
    }))
  end
  local weeks = {}
  for row = 0, 6 do
    local children = {}
    for col = 1, 7 do table.insert(children, cells[row * 7 + col]) end
    table.insert(weeks, ui.row({ gap = 3, align = "center" }, children))
  end
  return ui.column({ gap = 3 }, weeks)
end

local function calendarCard(props, cellHeight)
  local now = os.date("*t")
  local children = {
    sectionTitle(noctalia.tr("panel.calendar"), ui.row({ align = "center", gap = 6 }, {
      ui.label({ text = os.date("%b %Y"), fontSize = 11, color = "on_surface_variant" }),
      ui.button({ glyph = "calendar", variant = "ghost", controlSize = "sm", onClick = function() view = "calendar"; render() end }),
    })),
    calendarGrid(now.year, now.month, cellHeight or 22),
  }
  return card(children, props or { flexGrow = 1 })
end

-- Weather and calendar share one region: each child is exactly the viewport
-- height, so the mouse wheel pages between them instead of half-scrolling.
local function climatePagerCard()
  -- A bare ui.scroll expands to fill the column, which let the calendar peek in
  -- below the weather card. The fixed-height wrapper pins the viewport instead.
  return ui.column({ height = 220 }, {
    ui.scroll({ flexGrow = 1, gap = 10 }, {
      weatherCard(false, { height = 220, justify = "space_between" }),
      calendarCard({ height = 220, justify = "space_between" }, 18),
    }),
  })
end

local function calendarView()
  local now = os.date("*t")
  local month = now.month + calendarOffset
  local year = now.year
  while month < 1 do month += 12; year -= 1 end
  while month > 12 do month -= 12; year += 1 end
  return card({
    sectionTitle(noctalia.tr("panel.calendar"), ui.button({ glyph = "chevron-left", variant = "ghost", controlSize = "sm", onClick = function() view = "overview"; render() end })),
    ui.row({ align = "center", justify = "space_between" }, {
      ui.button({ glyph = "chevron-left", variant = "ghost", controlSize = "sm", onClick = function() calendarOffset -= 1; render() end }),
      ui.label({ text = os.date("%B %Y", os.time({ year = year, month = month, day = 1 })), fontSize = 17, fontWeight = "bold" }),
      ui.button({ glyph = "chevron-right", variant = "ghost", controlSize = "sm", onClick = function() calendarOffset += 1; render() end }),
    }),
    calendarGrid(year, month, 32),
  }, { flexGrow = 1 })
end

local function performanceView()
  local stats = snapshot.system or {}
  local cpu = stats.cpu or {}
  local ram = stats.ram or {}
  local gpu = stats.gpu or {}
  local rows = {
    sectionTitle(noctalia.tr("panel.performance"), ui.button({ glyph = "chevron-left", variant = "ghost", controlSize = "sm", onClick = function() view = "overview"; render() end })),
    ui.graph({ values = (snapshot.history or {}).cpu or {}, values2 = (snapshot.history or {}).ram or {}, color = "primary", color2 = "secondary", height = 150, lineWidth = 2, fillOpacity = 0.2 }),
    ui.row({ gap = 8 }, {
      metric("CPU", "cpu", percent(cpu.usagePercent), (cpu.usagePercent or 0) / 100),
      metric("RAM", "device-desktop", percent(ram.usagePercent), (ram.usagePercent or 0) / 100),
      metric("GPU", "cpu", percent(gpu.usagePercent), (gpu.usagePercent or 0) / 100),
    }),
    ui.label({ text = noctalia.getConfig("display_temperature") and string.format("CPU %s°C • %.0f MHz", cpu.tempC and string.format("%.0f", cpu.tempC) or "—", cpu.freqMhz or 0) or string.format("CPU %.0f MHz", cpu.freqMhz or 0), color = "on_surface_variant", fontSize = 12 }),
    ui.label({ text = string.format("RAM %s / %s", bytes((ram.usedMb or 0) * 1024 * 1024), bytes((ram.totalMb or 0) * 1024 * 1024)), color = "on_surface_variant", fontSize = 12 }),
  }
  local disks = disksCard()
  if disks ~= nil then table.insert(rows, disks) end
  return ui.column({ flexGrow = 1, gap = 9, padding = 2 }, rows)
end

local function mediaView()
  return ui.column({ flexGrow = 1, gap = 9, padding = 2 }, { mediaCard(true), audioCard() })
end

local function overview()
  local left = { profileCard(), quickControls(), captureCard() }
  local middle = { performanceCard(false), audioCard() }
  local right = { notificationsCard(), mediaCard(false), climatePagerCard() }
  local function compact(items)
    local result = {}
    for _, node in ipairs(items) do if node ~= nil then table.insert(result, node) end end
    return result
  end
  return ui.row({ flexGrow = 1, gap = 10, align = "stretch" }, {
    ui.column({ flexGrow = 1, gap = 10 }, compact(left)),
    ui.column({ flexGrow = 1, gap = 10 }, compact(middle)),
    ui.column({ flexGrow = 1, gap = 10 }, compact(right)),
  })
end

function render()
  local body
  if view == "performance" then body = performanceView()
  elseif view == "media" then body = mediaView()
  elseif view == "weather" then body = ui.column({ flexGrow = 1, gap = 9, padding = 2 }, { weatherCard(true) })
  elseif view == "calendar" then body = calendarView()
  else body = overview() end
  panel.render(ui.column({ flexGrow = 1, gap = 6, padding = 10 }, {
    ui.row({ align = "center", gap = 7 }, {
      ui.glyph({ name = "layout-dashboard", size = 16, color = "primary" }),
      ui.label({ text = noctalia.tr("panel.title"), fontSize = 15, fontWeight = "bold", flexGrow = 1 }),
      ui.button({ glyph = "bell-x", variant = "ghost", height = 28, tooltip = noctalia.tr("panel.clear_notifications"), onClick = function() command("clear-notifications") end }),
      ui.button({ glyph = "x", variant = "ghost", height = 28, onClick = function() panel.close() end }),
    }),
    body,
  }))
end
function onOpen(_context)
  view = "overview"
  calendarOffset = 0
  panel.setWantsSecondTicks(true)
  panel.setNeedsFrameTick(true)
  render()
end

function update()
  render()
end
function onFrameTick(deltaMs)
  local profile = snapshot.profile or {}
  local avatarFrames = type(profile.avatarFrames) == "table" and #profile.avatarFrames or 0
  local coverFrames = type(profile.coverFrames) == "table" and #profile.coverFrames or 0
  if avatarFrames <= 1 and coverFrames <= 1 then return end
  profileFrameElapsed += tonumber(deltaMs) or 0
  local interval = tonumber(profile.frameIntervalMs) or 100
  if profileFrameElapsed >= interval then
    profileFrameElapsed %= interval
    profileFrame += 1
    render()
  end
end


noctalia.state.watch("dashboard.snapshot", function(value)
  snapshot = type(value) == "table" and value or {}
  render()
end)
