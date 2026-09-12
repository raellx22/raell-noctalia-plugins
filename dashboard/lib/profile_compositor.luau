--!nonstrict
-- Profile compositor for the declarative v5 UI.  ui.image is a leaf node, so
-- banner + overlay + avatar + identity are precomposed into small cached PNGs.
-- Source GIFs are decoded only when their file stamp changes; the cheaper text
-- pass is the only work repeated when the displayed minute changes.

local process = require("./process.luau")
local M = {}

local FPS = 8
local MAX_FRAMES = 80
local WIDTH = 300
local HEIGHT = 132

local cacheDir = nil
local metaPath = nil
local meta = {}
local loaded = false
local busy = false
local pending = nil
local legacyCleaned = false
local current = {
  composedFrames = {},
  avatarFrames = {},
  frameIntervalMs = math.floor(1000 / FPS),
  status = "native",
  available = noctalia.commandExists("ffmpeg"),
  width = WIDTH,
  height = HEIGHT,
}

local function ensureCache()
  if cacheDir ~= nil then return true end
  local dataDir = noctalia.pluginDataDir()
  if dataDir == nil then return false end
  if not legacyCleaned then
    legacyCleaned = true
    for _, name in ipairs(noctalia.listDir(dataDir) or {}) do
      if string.match(name, "^profile%-avatar%-%d+%.png$")
        or string.match(name, "^profile%-cover%-%d+%.png$") then
        noctalia.removeFile(dataDir .. "/" .. name)
      end
    end
  end
  cacheDir = dataDir .. "/profile-compositor"
  metaPath = cacheDir .. "/meta.json"
  return noctalia.mkdirAll(cacheDir)
end

local function loadMeta()
  if loaded then return end
  loaded = true
  if not ensureCache() then return end
  local raw = noctalia.readFile(metaPath)
  if raw ~= nil then
    local decoded = noctalia.json.decode(raw)
    if type(decoded) == "table" then meta = decoded end
  end
end

local function saveMeta()
  if not ensureCache() then return end
  local encoded = noctalia.json.encode(meta, true)
  if encoded ~= nil then noctalia.writeFile(metaPath, encoded) end
end

local function isGif(path)
  return type(path) == "string" and string.lower(string.sub(path, -4)) == ".gif"
end

local function fileStamp(path)
  if path == nil or path == "" then return "" end
  local info = noctalia.fileInfo(path)
  if info == nil or info.isDir then return "" end
  return path .. "|" .. tostring(info.size or 0) .. "|" .. tostring(info.mtime or 0)
end

local function collect(prefix, count)
  local frames = {}
  for index = 1, math.min(MAX_FRAMES, tonumber(count) or MAX_FRAMES) do
    local path = string.format("%s/%s-%03d.png", cacheDir, prefix, index)
    if not noctalia.fileExists(path) then break end
    table.insert(frames, path)
  end
  return frames
end

local function clean(prefix)
  local entries = noctalia.listDir(cacheDir) or {}
  for _, name in ipairs(entries) do
    if string.sub(name, 1, #prefix + 1) == prefix .. "-" and string.sub(name, -4) == ".png" then
      noctalia.removeFile(cacheDir .. "/" .. name)
    end
  end
end

local function other(slot)
  return slot == "a" and "b" or "a"
end

local function finish()
  busy = false
  if pending ~= nil then
    local nextJob = pending
    pending = nil
    M.sync(nextJob.spec, nextJob.callback)
  end
end

local function emit(callback)
  if callback ~= nil then callback(current) end
end

local function argvInput(argv, path, animated)
  if animated then
    table.insert(argv, "-stream_loop")
    table.insert(argv, "-1")
  else
    table.insert(argv, "-loop")
    table.insert(argv, "1")
  end
  table.insert(argv, "-i")
  table.insert(argv, path)
end

local function buildBase(spec, baseKey, callback)
  local coverAnimated = isGif(spec.cover)
  local avatarStamp = fileStamp(spec.avatar)
  local avatarAnimated = avatarStamp ~= "" and isGif(spec.avatar)
  local animated = coverAnimated or avatarAnimated
  local slot = other(meta.baseSlot)
  local prefix = "base-" .. slot
  clean(prefix)

  local argv = { "ffmpeg", "-hide_banner", "-loglevel", "error", "-y" }
  argvInput(argv, spec.cover, coverAnimated)
  if avatarStamp ~= "" then argvInput(argv, spec.avatar, avatarAnimated) end

  local overlayOpacity = spec.dark and "0.50" or "0.42"
  local background = "[0:v]fps=" .. FPS
    .. ",scale=" .. WIDTH .. ":" .. HEIGHT .. ":force_original_aspect_ratio=increase"
    .. ",crop=" .. WIDTH .. ":" .. HEIGHT
    .. ",setsar=1,drawbox=x=0:y=0:w=iw:h=ih:color=black@" .. overlayOpacity .. ":t=fill[bg]"
  local filter = background
  local outputLabel = "bg"
  if avatarStamp ~= "" then
    filter = filter
      .. ";[1:v]fps=" .. FPS
      .. ",scale=72:72:force_original_aspect_ratio=increase,crop=72:72,format=rgba"
      .. ",geq=r='r(X,Y)':g='g(X,Y)':b='b(X,Y)':a='if(lte((X-36)*(X-36)+(Y-36)*(Y-36),1296),255,0)'[av]"
      .. ";color=c=white@0.78:s=76x76,format=rgba"
      .. ",geq=r='r(X,Y)':g='g(X,Y)':b='b(X,Y)':a='if(lte((X-38)*(X-38)+(Y-38)*(Y-38),1444),200,0)'[ring]"
      .. ";[ring][av]overlay=2:2[portrait]"
      .. ";[bg][portrait]overlay=14:28:shortest=1[base]"
    outputLabel = "base"
  end
  table.insert(argv, "-filter_complex")
  table.insert(argv, filter)
  table.insert(argv, "-map")
  table.insert(argv, "[" .. outputLabel .. "]")
  table.insert(argv, "-frames:v")
  table.insert(argv, tostring(animated and MAX_FRAMES or 1))
  table.insert(argv, cacheDir .. "/" .. prefix .. "-%03d.png")

  busy = true
  current.status = "composing"
  emit(callback)
  process.run(argv, function(ok, _, stderr)
    if ok then
      local frames = collect(prefix, animated and MAX_FRAMES or 1)
      if #frames > 0 then
        meta.baseKey = baseKey
        meta.baseSlot = slot
        meta.baseCount = #frames
        meta.baseAnimated = animated
        meta.finalKey = ""
        saveMeta()
      else
        ok = false
        stderr = "ffmpeg produced no profile frames"
      end
    end
    if not ok then
      current.status = "fallback"
      current.error = stderr ~= "" and stderr or "ffmpeg base composition failed"
      emit(callback)
      finish()
      return
    end
    busy = false
    M.sync(spec, callback)
  end, 60000)
end

local function filterPath(path)
  local value = string.gsub(path, "\\", "\\\\")
  value = string.gsub(value, ":", "\\:")
  value = string.gsub(value, "'", "\\'")
  return value
end

local function buildFinal(spec, finalKey, callback)
  local basePrefix = "base-" .. tostring(meta.baseSlot)
  local animated = meta.baseAnimated == true
  local slot = other(meta.finalSlot)
  local prefix = "final-" .. slot
  clean(prefix)

  local nameFile = cacheDir .. "/name.txt"
  local sessionFile = cacheDir .. "/session.txt"
  local timeFile = cacheDir .. "/time.txt"
  noctalia.writeFile(nameFile, spec.name or "")
  noctalia.writeFile(sessionFile, spec.session or "Wayland")
  noctalia.writeFile(timeFile, spec.time or "")

  local textX = fileStamp(spec.avatar) ~= "" and 102 or 18
  local textFilter = "drawtext=textfile='" .. filterPath(nameFile) .. "':x=" .. textX
    .. ":y=25:fontsize=20:fontcolor=white:shadowcolor=black@0.82:shadowx=1:shadowy=1"
    .. ",drawtext=textfile='" .. filterPath(sessionFile) .. "':x=" .. textX
    .. ":y=56:fontsize=11:fontcolor=white@0.84:shadowcolor=black@0.82:shadowx=1:shadowy=1"
    .. ",drawtext=textfile='" .. filterPath(timeFile) .. "':x=" .. textX
    .. ":y=76:fontsize=25:fontcolor=white:shadowcolor=black@0.82:shadowx=1:shadowy=1"

  local argv = { "ffmpeg", "-hide_banner", "-loglevel", "error", "-y" }
  if animated then
    table.insert(argv, "-framerate")
    table.insert(argv, tostring(FPS))
  end
  table.insert(argv, "-start_number")
  table.insert(argv, "1")
  table.insert(argv, "-i")
  table.insert(argv, cacheDir .. "/" .. basePrefix .. "-%03d.png")
  table.insert(argv, "-vf")
  table.insert(argv, textFilter)
  table.insert(argv, "-frames:v")
  table.insert(argv, tostring(meta.baseCount or 1))
  table.insert(argv, cacheDir .. "/" .. prefix .. "-%03d.png")

  busy = true
  current.status = "composing"
  emit(callback)
  process.run(argv, function(ok, _, stderr)
    if ok then
      local frames = collect(prefix, meta.baseCount or 1)
      if #frames > 0 then
        meta.finalKey = finalKey
        meta.finalSlot = slot
        meta.finalCount = #frames
        saveMeta()
        current.composedFrames = frames
        current.avatarFrames = {}
        current.status = "ready"
        current.error = nil
        emit(callback)
      else
        ok = false
        stderr = "ffmpeg produced no final profile frames"
      end
    end
    if not ok then
      current.status = "fallback"
      current.error = stderr ~= "" and stderr or "ffmpeg text composition failed"
      emit(callback)
    end
    finish()
  end, 60000)
end

local function buildAvatar(spec, avatarKey, callback)
  local slot = other(meta.avatarSlot)
  local prefix = "avatar-" .. slot
  clean(prefix)
  local argv = {
    "ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", spec.avatar,
    "-vf", "fps=" .. FPS .. ",scale=72:72:force_original_aspect_ratio=increase,crop=72:72",
    "-frames:v", tostring(MAX_FRAMES), cacheDir .. "/" .. prefix .. "-%03d.png",
  }
  busy = true
  current.status = "composing"
  emit(callback)
  process.run(argv, function(ok, _, stderr)
    if ok then
      local frames = collect(prefix, MAX_FRAMES)
      if #frames > 0 then
        meta.avatarKey = avatarKey
        meta.avatarSlot = slot
        meta.avatarCount = #frames
        saveMeta()
        current.avatarFrames = frames
        current.composedFrames = {}
        current.status = "native"
        current.error = nil
        emit(callback)
      else
        ok = false
        stderr = "ffmpeg produced no avatar frames"
      end
    end
    if not ok then
      current.status = "fallback"
      current.error = stderr ~= "" and stderr or "ffmpeg avatar extraction failed"
      emit(callback)
    end
    finish()
  end, 60000)
end

function M.sync(spec, callback)
  loadMeta()
  if busy then pending = { spec = spec, callback = callback }; return end
  current.available = noctalia.commandExists("ffmpeg")
  local coverStamp = fileStamp(spec.cover)
  local avatarStamp = fileStamp(spec.avatar)

  if coverStamp == "" then
    current.composedFrames = {}
    current.status = "native"
    if avatarStamp ~= "" and isGif(spec.avatar) and current.available and ensureCache() then
      local avatarKey = avatarStamp .. "|" .. FPS .. "|72"
      local frames = meta.avatarKey == avatarKey and collect("avatar-" .. tostring(meta.avatarSlot), meta.avatarCount) or {}
      if #frames > 0 then
        current.avatarFrames = frames
        emit(callback)
      else
        buildAvatar(spec, avatarKey, callback)
      end
    else
      current.avatarFrames = {}
      if avatarStamp ~= "" and isGif(spec.avatar) and not current.available then current.status = "fallback" end
      emit(callback)
    end
    return
  end

  current.avatarFrames = {}
  if not current.available or not ensureCache() then
    current.composedFrames = {}
    current.status = "fallback"
    current.error = current.available and "profile cache unavailable" or "ffmpeg unavailable"
    emit(callback)
    return
  end

  local baseKey = table.concat({
    coverStamp,
    avatarStamp,
    tostring(WIDTH),
    tostring(HEIGHT),
    tostring(FPS),
    tostring(spec.dark),
  }, "|")
  local baseFrames = meta.baseKey == baseKey and collect("base-" .. tostring(meta.baseSlot), meta.baseCount) or {}
  if #baseFrames == 0 then buildBase(spec, baseKey, callback); return end

  local finalKey = table.concat({ baseKey, spec.name or "", spec.session or "", spec.time or "" }, "|")
  local finalFrames = meta.finalKey == finalKey and collect("final-" .. tostring(meta.finalSlot), meta.finalCount) or {}
  if #finalFrames == 0 then buildFinal(spec, finalKey, callback); return end

  current.composedFrames = finalFrames
  current.status = "ready"
  current.error = nil
  emit(callback)
end

return M
