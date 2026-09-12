--!nonstrict

local M = {}

local function push(history, value)
  table.insert(history, math.max(0, math.min(1, tonumber(value) or 0)))
  if #history > 60 then table.remove(history, 1) end
end

function M.poll(snapshot)
  local stats = noctalia.systemStats()
  snapshot.system = stats
  if stats ~= nil then
    local cpu = stats.cpu or {}
    local ram = stats.ram or {}
    local gpu = stats.gpu or {}
    local net = stats.net or {}
    push(snapshot.history.cpu, (cpu.usagePercent or 0) / 100)
    push(snapshot.history.ram, (ram.usagePercent or 0) / 100)
    if gpu.usagePercent ~= nil then
      push(snapshot.history.gpu, gpu.usagePercent / 100)
    end
    snapshot.network = {
      down = net.rxBytesPerSec or 0,
      up = net.txBytesPerSec or 0,
      interfaces = net.interfaces or {},
    }
  end

  snapshot.disks = {}
  if noctalia.getConfig("show_disks") then
    for _, mount in ipairs(noctalia.diskMounts()) do
      local disk = noctalia.diskStats(mount.path)
      if disk ~= nil then
        table.insert(snapshot.disks, {
          path = mount.path,
          source = mount.source,
          filesystem = mount.filesystem,
          usage = disk.usagePercent,
          totalBytes = disk.totalBytes,
          freeBytes = disk.freeBytes,
          availableBytes = disk.availableBytes,
        })
      end
    end
  end
end

return M
