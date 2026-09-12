--!nonstrict

local process = require("../lib/process.luau")
local M = {}
local busy = false
local pendingArtUrl = nil

local function updateAlbumArt(snapshot, url, publish)
  url = url or ""
  if url == "" then
    pendingArtUrl = nil
    snapshot.media.artUrl = ""
    snapshot.media.artPath = nil
    return
  end
  if url == pendingArtUrl or url == snapshot.media.artUrl then return end
  pendingArtUrl = url
  snapshot.media.artUrl = url
  if string.sub(url, 1, 7) == "file://" then
    snapshot.media.artPath = string.sub(url, 8)
    pendingArtUrl = nil
    publish()
    return
  end
  if string.sub(url, 1, 8) ~= "https://" and string.sub(url, 1, 7) ~= "http://" then
    pendingArtUrl = nil
    snapshot.media.artPath = nil
    return
  end
  local dir = noctalia.pluginDataDir()
  if dir == nil then pendingArtUrl = nil; return end
  local target = dir .. "/album-art"
  noctalia.download(url, target, function(ok)
    if pendingArtUrl ~= url then return end
    pendingArtUrl = nil
    if ok then snapshot.media.artPath = target end
    publish()
  end)
end

function M.poll(snapshot, publish)
  if busy then return end
  if not noctalia.getConfig("show_media") then
    if snapshot.media.active then snapshot.media = { active = false }; publish() end
    return
  end
  if not noctalia.commandExists("playerctl") then
    if snapshot.media.active then snapshot.media = { active = false }; publish() end
    return
  end
  busy = true
  process.run({
    "playerctl", "metadata", "--format",
    "{{status}}RAELLSEP{{artist}}RAELLSEP{{title}}RAELLSEP{{album}}RAELLSEP{{mpris:artUrl}}RAELLSEP{{position}}RAELLSEP{{mpris:length}}",
  }, function(ok, stdout)
    busy = false
    if not ok then
      snapshot.media = { active = false }
      publish()
      return
    end
    local status, artist, title, album, art, position, duration = string.match(
      stdout,
      "^(.-)RAELLSEP(.-)RAELLSEP(.-)RAELLSEP(.-)RAELLSEP(.-)RAELLSEP(.-)RAELLSEP([^\n\r]*)"
    )
    snapshot.media.active = true
    snapshot.media.status = noctalia.string.trim(status or "")
    snapshot.media.artist = noctalia.string.trim(artist or "")
    snapshot.media.title = noctalia.string.trim(title or "")
    snapshot.media.album = noctalia.string.trim(album or "")
    -- playerctl's template exposes position in seconds, while mpris:length is
    -- the raw MPRIS microsecond value.
    snapshot.media.position = tonumber(position) or 0
    snapshot.media.duration = (tonumber(duration) or 0) / 1000000
    updateAlbumArt(snapshot, noctalia.string.trim(art or ""), publish)
    publish()
  end)
end

return M
