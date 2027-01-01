-- Planting, watering, feeding, harvesting and destroying. Every piece of work is announced, timed and checked twice: when it starts and when it ends.
local core, inv = exports['rsg-core'], exports['rsg-inventory']
local I = Config.Items
local doing = {}      -- [src] = { kind, id, pos, heading, soil, ms }
local reported = -1e9 -- when the police were called last
local blocked = {}
for _, job in ipairs(Config.BlockedJobs) do blocked[job] = true end

local function notify(src, key, kind, ...) TriggerClientEvent('rsg-core:client:notify', src, L(key, ...), kind) end
local function fail(err, ...) return { ok = false, err = err, args = { ... } } end
local function log(on, event, src, title, level, fields)
    if on then core:Log('outdoorweed', event, { src = src, title = title, level = level, fields = fields }) end
end
local function number(n) return type(n) == 'number' and n == n and n > -1e5 and n < 1e5 end
local function jobOf(src)
    local j = core:GetJob(src)
    return j and j.name or ''
end
local function where(p) return ('%.1f, %.1f, %.1f'):format(p.x, p.y, p.z) end

local function held(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, yes = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and yes == true
end

---------------------------------------------------------------- the watering can: how full it is, is its durability
local function usesOf(it) return math.floor((tonumber((it.metadata or {}).durability) or 0) * Config.CanUses / 100 + 0.5) end

-- The first can that has water (or, to fill one, the emptiest). Returns the slot, its metadata and the uses left.
local function findCan(src, toFill)
    local slot, meta, uses
    for _, s in ipairs(inv:GetSlotsWithItem(src, I.Can) or {}) do
        local it = inv:GetSlot(src, s)
        local n = it and it.name == I.Can and usesOf(it)
        if n and ((toFill and n < Config.CanUses and (not uses or n < uses)) or (not toFill and n > 0 and (not uses or n < uses))) then slot, meta, uses = s, it.metadata or {}, n end
    end
    return slot, meta, uses
end

local function canMeta(meta, uses)
    local share = uses / Config.CanUses
    meta.durability = math.max(1, share * 100) -- never 0: rsg-inventory would not let players use an empty can to fill it
    meta.weight = math.floor(Config.CanWeight.empty + (Config.CanWeight.full - Config.CanWeight.empty) * share + 0.5)
    return meta
end

---------------------------------------------------------------- the checks
-- What stops this work, or nil.
local function check(src, a)
    local ped = GetPlayerPed(src)
    if not W.ready or not ped or ped == 0 or core:IsDead(src) ~= false or GetVehiclePedIsIn(ped, false) ~= 0 or GetPlayerRoutingBucket(src) ~= 0 or held(src) then return 'err_generic' end
    local cid, pos = core:GetCitizenId(src), GetEntityCoords(ped)
    if not cid then return 'err_generic' end
    if a.kind == 'refill' then
        local slot, _, uses = findCan(src, true)
        if not slot then return inv:GetItemCount(src, I.Can) > 0 and 'err_full' or 'err_can' end
        if not inv:CanCarryWeight(src, math.ceil((Config.CanWeight.full - Config.CanWeight.empty) * (1 - uses / Config.CanUses))) then return 'err_carry' end
        return
    end
    local job = jobOf(src)
    if (a.kind == 'plant' or a.kind == 'harvest') and blocked[job] then return 'err_job' end
    if a.kind == 'plant' then
        if not exports['rsg-gizmo']:IsPlacementValid(src, a.pos, Config.PlaceDistance) then return 'err_far' end
        if not W.free(a.pos) then return 'err_space' end
        if W.count(cid) >= Config.MaxPlants then return 'err_max', Config.MaxPlants end
        if inv:GetItemCount(src, I.Seed) < 1 then return 'err_seed' end
        return
    end
    local p = W.plants[a.id]
    if not p then return 'err_gone' end
    if #(pos - vector3(p.x, p.y, p.z + 1.0)) > Config.Distance + 2.0 then return 'err_far' end
    local mine, officer = p.citizenid == cid, job == Config.Police.job
    if a.kind == 'harvest' then
        if not mine and not Config.Others.harvest then return 'err_owner' end
        if p.growth < 100 then return 'err_unripe' end
    elseif a.kind == 'destroy' then
        if not mine and not officer and not Config.Others.destroy then return 'err_owner' end
    else
        if not mine and not Config.Others.care then return 'err_owner' end
        if p.growth >= 100 then return 'err_ripe' end
        if a.kind == 'water' then
            if p.water >= 95 then return 'err_wet' end
            if not findCan(src) then return inv:GetItemCount(src, I.Can) > 0 and 'err_empty' or 'err_can' end
        else
            if p.fed then return 'err_fed' end
            if inv:GetItemCount(src, I.Food) < 1 then return 'err_food' end
        end
    end
end

---------------------------------------------------------------- what the work does
local function reputation(src)
    if type(Config.Reputation) ~= 'table' or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        for track, points in pairs(Config.Reputation) do
            W.guard(function()
                if points > 0 then exports['rsg-reputation']:Add(src, track, points, 'crime_outdoorweed')
                elseif points < 0 then exports['rsg-reputation']:Remove(src, track, -points, 'crime_outdoorweed') end
            end)
        end
    end)
end

-- The area on the map is moved a little, so officers have to look for the place.
local function police(p)
    local C, now = Config.Police, os.time()
    if math.random(100) > C.chance or now - reported < C.quiet then return end
    reported = now
    local angle, off = math.random() * 2 * math.pi, math.random() * C.radius * 0.7
    local x, y = p.x + math.cos(angle) * off, p.y + math.sin(angle) * off
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if jobOf(id) == C.job then TriggerClientEvent('rsg-outdoorweed:client:police', id, x, y, p.z) end
    end
end

local work = {}

function work.plant(src, a)
    if not inv:RemoveItem(src, I.Seed, 1) then return fail('err_seed') end
    local p = W.add(core:GetCitizenId(src), a.pos, a.heading, a.soil)
    notify(src, 'planted', 'success')
    log(Config.LogPlant, 'plant', src, 'Weed planted', 'info', { { name = 'Place', value = where(p) } })
end

function work.water(src, a)
    local p, slot, meta, uses = W.plants[a.id], findCan(src)
    if not slot or not inv:SetMetadata(src, slot, canMeta(meta, uses - 1)) then return fail('err_empty') end
    p.water, p.dirty = 100.0, true
    W.send({ p })
    notify(src, 'watered', 'success', uses - 1)
end

function work.feed(src, a)
    local p = W.plants[a.id]
    if not inv:RemoveItem(src, I.Food, 1) then return fail('err_food') end
    p.fed, p.dirty = true, true
    W.send({ p })
    notify(src, 'fed', 'success')
end

function work.refill(src)
    local slot, meta = findCan(src, true)
    if not slot or not inv:SetMetadata(src, slot, canMeta(meta, Config.CanUses)) then return fail('err_can') end
    notify(src, 'refilled', 'success')
end

function work.harvest(src, a)
    local p, Y = W.plants[a.id], Config.Yield
    local bags = math.floor(Y[1] + (Y[2] - Y[1]) * p.health / 100 + 0.5) + (p.fed and Config.FoodBonus or 0)
    if not inv:CanCarryItem(src, I.Product, bags) or not inv:AddItem(src, I.Product, bags) then return fail('err_carry') end
    W.remove(p)
    local seeds = math.random(Config.Seeds[1], Config.Seeds[2])
    if seeds > 0 and not inv:AddItem(src, I.Seed, seeds) then seeds = 0 end
    notify(src, 'harvested', 'success', bags, seeds)
    reputation(src)
    police(p)
    log(Config.LogHarvest, 'harvest', src, 'Weed harvested', 'success', { { name = 'Bags', value = tostring(bags) }, { name = 'Seeds', value = tostring(seeds) },
        { name = 'Planted by', value = p.citizenid }, { name = 'Place', value = where(p) } })
end

function work.destroy(src, a)
    local p = W.plants[a.id]
    W.remove(p, true)
    notify(src, 'destroyed', 'success')
    log(Config.LogDestroy, 'destroy', src, 'Weed plant destroyed', 'warn', { { name = 'Planted by', value = p.citizenid }, { name = 'Growth', value = math.floor(p.growth) .. '%' },
        { name = 'Officer', value = jobOf(src) == Config.Police.job and 'yes' or 'no' }, { name = 'Place', value = where(p) } })
end

---------------------------------------------------------------- start, end, stop
Callback.register('begin', function(src, kind, d)
    if type(kind) ~= 'string' or not work[kind] or type(d) ~= 'table' then return fail('err_generic') end
    local a = { kind = kind, ms = GetGameTimer() }
    if kind == 'plant' then
        if not number(d.x) or not number(d.y) or not number(d.z) then return fail('err_generic') end
        a.pos = vector3(d.x + 0.0, d.y + 0.0, d.z + 0.0)
        a.heading = number(d.heading) and d.heading % 360.0 or 0.0
        a.soil = math.tointeger(d.soil)
        if not a.soil or not Config.Soil[a.soil] then return fail('err_soil') end
    elseif kind ~= 'refill' then
        a.id = math.tointeger(d.id)
        if not a.id then return fail('err_generic') end
    end
    doing[src] = nil
    local err, arg = check(src, a)
    if err then return fail(err, arg) end
    doing[src] = a
    return { ok = true }
end)

Callback.register('finish', function(src)
    local a = doing[src]
    doing[src] = nil
    if not a then return fail('err_generic') end
    if GetGameTimer() - a.ms < Config.Seconds[a.kind] * 1000 - 500 then
        if GetResourceState('rsg-anticheat') == 'started' then exports['rsg-anticheat']:Flag(src, 'outdoorweed', 'finished work too early: ' .. a.kind, 3) end
        return fail('err_generic')
    end
    local err, arg = check(src, a)
    if err then return fail(err, arg) end
    return work[a.kind](src, a) or { ok = true }
end)

RegisterNetEvent('rsg-outdoorweed:server:stop', function() doing[source] = nil end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src) doing[src] = nil end)
AddEventHandler('playerDropped', function() doing[source] = nil end)

---------------------------------------------------------------- the seller
RegisterNetEvent('rsg-outdoorweed:server:shop', function()
    local src, S = source, Config.Seller
    local ped = GetPlayerPed(src)
    if not S.enabled or not ped or ped == 0 or core:IsDead(src) ~= false or held(src) or GetPlayerRoutingBucket(src) ~= 0 or GetVehiclePedIsIn(ped, false) ~= 0 then return end
    if #(GetEntityCoords(ped) - vector3(S.at.x, S.at.y, S.at.z)) > Config.Distance + 3.0 then return end
    if blocked[jobOf(src)] then return notify(src, 'err_seller', 'error') end
    if not inv:ForceOpenInventory(src, 'shop', S.shop) then
        print(('^3[rsg-outdoorweed] there is no shop "%s" in rsg-inventory/shared/config.lua^0'):format(S.shop))
        notify(src, 'err_generic', 'error')
    end
end)

---------------------------------------------------------------- items
-- rsg-inventory calls these when an item is used. They are server events, so players cannot send them.
for name, what in pairs({ [I.Seed] = 'plant', [I.Can] = 'can', [I.Food] = 'feed' }) do
    AddEventHandler('rsg-outdoorweed:server:use_' .. what, function(src, item)
        if type(item) == 'table' and item.name == name then TriggerClientEvent('rsg-outdoorweed:client:use', src, what) end
    end)
end

-- Adds missing items, and gives existing ones that do nothing yet their use. Anything else stays as the owner set it.
local function setItems()
    local ok, have = pcall(function() return inv:Items() end)
    if not ok or type(have) ~= 'table' or not next(have) then return false end
    local uses = { [I.Seed] = 'plant', [I.Can] = 'can', [I.Food] = 'feed' }
    for name, def in pairs(Config.Definitions) do
        local old = have[name]
        if not old or (uses[name] and not old.use) then
            local new = {}
            for k, v in pairs(old or def) do new[k] = v end
            if uses[name] then new.close, new.use = true, { consume = 0, serverEvent = 'rsg-outdoorweed:server:use_' .. uses[name] } end
            local added, err = inv:AddItemDefinition(name, new)
            if not added then print(('^1[rsg-outdoorweed] item %s was not saved: %s^0'):format(name, tostring(err))) end
        end
    end
    return true
end

local function setup()
    for _ = 1, 60 do
        if GetResourceState('rsg-inventory') == 'started' and setItems() then return end
        Wait(1000)
    end
    print('^1[rsg-outdoorweed] rsg-inventory did not start: the items were not added^0')
end
AddEventHandler('onResourceStart', function(res)
    if res == GetCurrentResourceName() or res == 'rsg-inventory' then CreateThread(setup) end
end)

---------------------------------------------------------------- staff
if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(src, args)
        if src == 0 then return print('Use this command in game.') end
        if not IsPlayerAceAllowed(src, Config.Ace) then return notify(src, 'err_access', 'error') end
        local what = args[1]
        if what == 'soil' then return TriggerClientEvent('rsg-outdoorweed:client:soil', src) end
        if what == 'kit' then
            inv:AddItem(src, I.Seed, 5)
            inv:AddItem(src, I.Food, 5)
            inv:AddItem(src, I.Can, 1, canMeta({}, Config.CanUses))
        elseif what == 'grow' or what == 'dry' or what == 'remove' then -- the plants within 10 metres
            local pos, list = GetEntityCoords(GetPlayerPed(src)), {}
            for _, p in pairs(W.plants) do if #(pos - vector3(p.x, p.y, p.z)) <= 10.0 then list[#list + 1] = p end end
            for _, p in ipairs(list) do
                if what == 'remove' then W.remove(p)
                elseif what == 'dry' then p.water = 0.0
                else p.growth = math.min(100.0, p.growth + 20.0) end
                p.dirty = true
            end
            if what ~= 'remove' then W.send(list) end
            notify(src, 'test_done', 'info', #list)
        else
            return notify(src, 'usage', 'info', Config.TestCommand)
        end
        log(Config.LogAdmin, 'admin', src, 'Outdoor weed test command', 'admin', { { name = 'Command', value = what } })
    end, false)
end
