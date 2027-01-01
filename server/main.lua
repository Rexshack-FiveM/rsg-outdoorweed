-- The plants: loading, growing, saving, and telling each player only about the plants around them.
-- An idea of esx_uteknark by DemmyDemon (MIT, see THIRD-PARTY-LICENSES.md), written anew.
W = { plants = {}, ready = false }
local core = exports['rsg-core']
local CELL = 100.0          -- metres: players know the plants of their own square and the eight around it
local cells = {}            -- [square] = { [id] = true }
local seen = {}             -- [src] = the square a player was told about
local lastId, online = 0, {} -- online[citizenid] = true

local function square(x, y) return math.floor(x / CELL), math.floor(y / CELL) end
local function key(cx, cy) return cx .. ':' .. cy end

function W.guard(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then print(('^1[rsg-outdoorweed] %s^0'):format(tostring(err))) end
end

function W.quality(p) return Config.Soil[p.soil] or 1.0 end

---------------------------------------------------------------- what players get to see
local function view(p, cid)
    return { id = p.id, x = p.x, y = p.y, z = p.z, h = p.heading, growth = math.floor(p.growth), water = math.ceil(p.water), health = math.ceil(p.health),
        fed = p.fed, quality = W.quality(p), mine = p.citizenid == cid }
end

local function around(cx, cy, fn)
    for x = cx - 1, cx + 1 do
        for y = cy - 1, cy + 1 do
            for id in pairs(cells[key(x, y)] or {}) do fn(W.plants[id]) end
        end
    end
end

local function knows(src, p)
    local s, cx, cy = seen[src], square(p.x, p.y)
    return s and math.abs(s.x - cx) <= 1 and math.abs(s.y - cy) <= 1
end

-- Sends changed plants to everybody who can know them.
function W.send(list)
    for src in pairs(seen) do
        local out, cid = {}, core:GetCitizenId(src)
        for _, p in ipairs(list) do if knows(src, p) then out[#out + 1] = view(p, cid) end end
        if #out > 0 then TriggerClientEvent('rsg-outdoorweed:client:plants', src, out) end
    end
end

-- Somebody walked into another square: the whole list again. Inside another world there are no plants.
local function look(src)
    local ped, cid = GetPlayerPed(src), core:GetCitizenId(src)
    local s = seen[src]
    if not cid or not ped or ped == 0 or GetPlayerRoutingBucket(src) ~= 0 then
        if s then
            seen[src] = nil
            TriggerClientEvent('rsg-outdoorweed:client:plants', src, {}, true)
        end
        return
    end
    local pos = GetEntityCoords(ped)
    local cx, cy = square(pos.x, pos.y)
    if s and s.x == cx and s.y == cy then return end
    seen[src] = { x = cx, y = cy }
    local list = {}
    around(cx, cy, function(p) list[#list + 1] = view(p, cid) end)
    TriggerClientEvent('rsg-outdoorweed:client:plants', src, list, true)
end

RegisterNetEvent('rsg-outdoorweed:server:hello', function() seen[source] = nil end)

---------------------------------------------------------------- adding and removing
local function index(p)
    W.plants[p.id] = p
    local k = key(square(p.x, p.y))
    cells[k] = cells[k] or {}
    cells[k][p.id] = true
end

function W.add(cid, pos, heading, soil)
    lastId = lastId + 1
    local p = { id = lastId, citizenid = cid, x = pos.x, y = pos.y, z = pos.z, heading = heading, soil = soil, growth = 0.0, water = Config.StartWater + 0.0,
        health = 100.0, fed = false, ripe = 0.0 }
    index(p)
    MySQL.insert('INSERT INTO rsg_outdoorweed (id, citizenid, x, y, z, heading, soil, growth, water, health, fed, ripe) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, 0)',
        { p.id, cid, p.x, p.y, p.z, heading, soil, p.growth, p.water, p.health })
    W.send({ p })
    return p
end

-- burn: players near see it go up in smoke.
function W.remove(p, burn)
    if not W.plants[p.id] then return end
    W.plants[p.id] = nil
    local k = key(square(p.x, p.y))
    if cells[k] then
        cells[k][p.id] = nil
        if not next(cells[k]) then cells[k] = nil end
    end
    MySQL.update('DELETE FROM rsg_outdoorweed WHERE id = ?', { p.id })
    for src in pairs(seen) do
        if knows(src, p) then TriggerClientEvent('rsg-outdoorweed:client:removed', src, p.id, burn and true or false) end
    end
end

function W.count(cid)
    local n = 0
    for _, p in pairs(W.plants) do if p.citizenid == cid then n = n + 1 end end
    return n
end

function W.free(pos)
    local ok = true
    local cx, cy = square(pos.x, pos.y)
    around(cx, cy, function(p) if #(vector3(p.x, p.y, p.z) - pos) < Config.Space then ok = false end end)
    return ok
end

---------------------------------------------------------------- growing
local function raining()
    if Config.Rain.PerMinute <= 0 or GetResourceState('rsg-weather') ~= 'started' then return false end
    local ok, now = pcall(function() return exports['rsg-weather']:GetWeather() end)
    return ok and Config.Rain.Types[now] == true
end

-- One plant, some minutes later. safe: it cannot die now. Returns false when it died.
function W.grow(p, minutes, rain, safe)
    if p.growth >= 100 then
        if safe then return true end
        p.ripe = p.ripe + minutes
        return p.ripe < Config.RipeHours * 60
    end
    if rain then p.water = math.min(100, p.water + Config.Rain.PerMinute * minutes) end
    local wet = math.min(minutes, p.water / Config.WaterPerHour * 60) -- minutes until it is dry
    local dry = safe and 0 or minutes - wet
    p.water = math.max(0, p.water - Config.WaterPerHour / 60 * minutes)
    p.growth = math.min(100, p.growth + 100 * wet * W.quality(p) / Config.GrowMinutes)
    p.health = math.min(100, p.health + Config.HealPerHour / 60 * wet) - Config.DryPerHour / 60 * dry
    return p.health > 0
end

local function tick(minutes)
    local rain, changed = raining(), {}
    for _, p in pairs(W.plants) do
        if Config.GrowOffline or online[p.citizenid] then changed[#changed + 1] = p end
    end
    for i = #changed, 1, -1 do
        local p = changed[i]
        p.dirty = true
        if not W.grow(p, minutes, rain, not online[p.citizenid] and not Config.DieOffline) then
            W.remove(p)
            table.remove(changed, i)
        end
    end
    W.send(changed)
end

local function save()
    for _, p in pairs(W.plants) do
        if p.dirty then
            p.dirty = nil
            MySQL.update('UPDATE rsg_outdoorweed SET growth = ?, water = ?, health = ?, fed = ?, ripe = ? WHERE id = ?', { p.growth, p.water, p.health, p.fed and 1 or 0, p.ripe, p.id })
        end
    end
end

CreateThread(function()
    if Config.AutoDatabase then
        for statement in (LoadResourceFile(GetCurrentResourceName(), 'sql/rsg-outdoorweed.sql') or ''):gmatch('[^;]+') do
            if statement:find('%S') then MySQL.query.await(statement) end
        end
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_outdoorweed') or {}) do
        lastId = math.max(lastId, r.id)
        r.fed = r.fed == 1 or r.fed == true
        for _, k in ipairs({ 'x', 'y', 'z', 'heading', 'growth', 'water', 'health', 'ripe' }) do r[k] = r[k] + 0.0 end
        index(r)
    end
    W.ready = true
    local grown, saved = GetGameTimer(), GetGameTimer()
    while true do
        Wait(1500)
        online = {}
        for _, id in ipairs(GetPlayers()) do
            local src = tonumber(id)
            local cid = core:GetCitizenId(src)
            if cid then online[cid] = true end
            W.guard(look, src)
        end
        local now = GetGameTimer()
        if now - grown >= 60000 then
            W.guard(tick, math.min(5, (now - grown) / 60000))
            grown = now
        end
        if now - saved >= 120000 then
            W.guard(save)
            saved = now
        end
    end
end)

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then save() end end)
AddEventHandler('txAdmin:events:serverShuttingDown', save)
AddEventHandler('rsg-core:server:playerUnloaded', function(src)
    if not seen[src] then return end
    seen[src] = nil
    TriggerClientEvent('rsg-outdoorweed:client:plants', src, {}, true)
end)
AddEventHandler('playerDropped', function() seen[source] = nil end)
AddEventHandler('rsg-core:server:characterDeleted', function(cid)
    local list = {}
    for _, p in pairs(W.plants) do if p.citizenid == cid then list[#list + 1] = p end end
    for _, p in ipairs(list) do W.remove(p) end
end)
