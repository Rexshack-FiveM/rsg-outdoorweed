-- The plants around the player: the props, the targets and the card with how a plant is doing. Everything is only drawn here; the server decides.
C = { plants = {}, busy = false } -- C.plants[id] = what the server told about a plant
local VIEW, NEAR, CARD = 90.0, 12.0, 2.2 -- metres: props, targets, the card
local objects, zones = {}, {}     -- [id] = { ent, look } / [id] = id of the target zone
local labels = LocaleTable()
local shown

function C.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'info' }) end
function C.useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end
function C.load(request, loaded, name)
    local limit = GetGameTimer() + 5000
    request(name)
    while not loaded(name) and GetGameTimer() < limit do Wait(10) end
    return loaded(name)
end

local function at(p) return vector3(p.x, p.y, p.z) end
function C.free()
    local ped = PlayerPedId()
    return not C.busy and not IsEntityDead(ped) and not IsPedInAnyVehicle(ped, true)
end

-- The nearest plant within reach.
function C.nearest(range)
    local pos, best, gap = GetEntityCoords(PlayerPedId()), nil, range
    for _, p in pairs(C.plants) do
        local d = #(pos - vector3(p.x, p.y, p.z + 1.0)) -- a player stands about a metre above the ground
        if d <= gap then best, gap = p, d end
    end
    return best, gap
end

---------------------------------------------------------------- what can be done with a plant
function C.can(kind, p)
    if not p or not C.free() then return false end
    if kind == 'harvest' then return p.growth >= 100 and (p.mine or Config.Others.harvest) end
    if kind == 'destroy' then
        if p.mine or Config.Others.destroy then return true end
        local d = exports['rsg-core']:GetPlayerData()
        return d and d.job and d.job.name == Config.Police.job or false
    end
    if p.growth >= 100 or not (p.mine or Config.Others.care) then return false end
    if kind == 'water' then return p.water < 95 end
    return not p.fed
end

local OPTIONS = { { 'harvest', 'fa-solid fa-hand' }, { 'water', 'fa-solid fa-fill-drip' }, { 'feed', 'fa-solid fa-box' }, { 'destroy', 'fa-solid fa-fire' } }

local function addZone(p)
    local id, options = p.id, {}
    for i, o in ipairs(OPTIONS) do
        options[i] = { name = 'outdoorweed_' .. o[1], label = L('target_' .. o[1]), icon = o[2], distance = Config.Distance,
            canInteract = function() return C.can(o[1], C.plants[id]) end,
            onSelect = function() CreateThread(function() C.work(o[1], { id = id }) end) end }
    end
    return exports['rsg-target']:addSphereZone({ coords = vector3(p.x, p.y, p.z + 0.5), radius = 0.8, name = 'rsg-outdoorweed:' .. id, options = options })
end

local function removeZone(id)
    if zones[id] and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeZone(zones[id]) end
    zones[id] = nil
end

---------------------------------------------------------------- the props
local function lookOf(p)
    local best = 1
    for i, l in ipairs(Config.Looks) do if p.growth >= l.from then best = i end end
    return best
end

local function removeObject(id)
    local o = objects[id]
    objects[id] = nil
    if o and DoesEntityExist(o.ent) then DeleteEntity(o.ent) end
end

local function makeObject(p)
    local look = lookOf(p)
    local l = Config.Looks[look]
    local model = joaat(l.model)
    if not IsModelInCdimage(model) or not C.load(RequestModel, HasModelLoaded, model) then return end
    if C.plants[p.id] ~= p then return end -- gone or changed while the model was loading
    removeObject(p.id)
    local ent = CreateObject(model, p.x, p.y, p.z - l.sink, false, false, false)
    SetModelAsNoLongerNeeded(model)
    if ent == 0 then return end
    SetEntityHeading(ent, p.h)
    FreezeEntityPosition(ent, true)
    SetEntityCollision(ent, false, false)
    objects[p.id] = { ent = ent, look = look }
end

local function forget(id)
    C.plants[id] = nil
    removeObject(id)
    removeZone(id)
end

local function update(plants)
    local pos, target = GetEntityCoords(PlayerPedId()), C.useTarget()
    for id, p in pairs(plants) do
        local d, o = #(pos - at(p)), objects[id]
        if C.plants[id] ~= p then goto next end -- gone or changed meanwhile
        if d > VIEW + 10.0 then removeObject(id)
        elseif d <= VIEW and (not o or o.look ~= lookOf(p) or not DoesEntityExist(o.ent)) then makeObject(p) end
        if zones[id] and (d > NEAR + 3.0 or not target) then removeZone(id)
        elseif target and not zones[id] and d <= NEAR and C.plants[id] then zones[id] = addZone(p) end
        ::next::
    end
end

CreateThread(function()
    TriggerServerEvent('rsg-outdoorweed:server:hello')
    while true do
        local copy = {} -- makeObject waits, and the list may change meanwhile
        for id, p in pairs(C.plants) do copy[id] = p end
        if next(copy) then
            local ok, err = pcall(update, copy)
            if not ok then print(('^1[rsg-outdoorweed] %s^0'):format(err)) end
        end
        Wait(500)
    end
end)
-- A restarted rsg-target has forgotten the zones; the loop above adds them again.
AddEventHandler('onClientResourceStop', function(res) if res == 'rsg-target' then zones = {} end end)

---------------------------------------------------------------- the card
local function minutesLeft(p) return math.ceil((100 - p.growth) * Config.GrowMinutes / 100 / p.quality) end

local function card(p)
    local id = p and table.concat({ p.id, p.growth, p.water, p.health, tostring(p.fed) }, '|') or false
    if id == shown then return end
    shown = id
    if not p then return SendNUIMessage({ action = 'hide' }) end
    SendNUIMessage({ action = 'show', labels = labels, mine = p.mine, fed = p.fed, growth = p.growth, water = p.water, health = p.health, soil = math.floor(p.quality * 100 + 0.5), left = minutesLeft(p) })
end

CreateThread(function()
    while true do
        local p
        if next(C.plants) and not IsPauseMenuActive() and not IsEntityDead(PlayerPedId()) and not IsPedInAnyVehicle(PlayerPedId(), false) then p = C.nearest(CARD) end
        card(p)
        Wait(300)
    end
end)

---------------------------------------------------------------- without rsg-target: a prompt and keys
CreateThread(function()
    while true do
        local wait = 500
        local p = not C.useTarget() and C.free() and C.nearest(Config.Distance)
        if p then
            wait = 0
            local kind = C.can('harvest', p) and 'harvest' or C.can('water', p) and p.water < 70 and 'water' or C.can('feed', p) and 'feed' or C.can('water', p) and 'water' or nil
            local text = kind and ('~INPUT_PICKUP~ %s'):format(L('target_' .. kind)) or ''
            local destroy = C.can('destroy', p)
            if destroy then text = text .. ('%s~INPUT_COVER~ %s'):format(kind and '~n~' or '', L('target_destroy')) end
            BeginTextCommandDisplayHelp('STRING')
            AddTextComponentSubstringPlayerName(text)
            EndTextCommandDisplayHelp(0, false, true, -1)
            if kind and IsControlJustPressed(0, 38) then C.work(kind, { id = p.id })
            elseif destroy and IsControlJustPressed(0, 44) then C.work('destroy', { id = p.id }) end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- from the server
-- all = true: the whole list, everything else is gone.
RegisterNetEvent('rsg-outdoorweed:client:plants', function(list, all)
    local new = {}
    for _, p in ipairs(list) do
        new[p.id] = true
        C.plants[p.id] = p
    end
    if not all then return end
    local old = {}
    for id in pairs(C.plants) do if not new[id] then old[#old + 1] = id end end
    for _, id in ipairs(old) do forget(id) end
end)

local function burn(pos)
    if not C.load(RequestNamedPtfxAsset, HasNamedPtfxAssetLoaded, 'scr_mp_house') then return end
    UseParticleFxAsset('scr_mp_house')
    local fx = StartParticleFxLoopedAtCoord('scr_mp_int_fireplace_sml', pos.x, pos.y, pos.z + 0.2, 0.0, 0.0, 0.0, 1.5, false, false, false, false)
    Wait(10000)
    StopParticleFxLooped(fx, false)
    RemoveNamedPtfxAsset('scr_mp_house')
end

RegisterNetEvent('rsg-outdoorweed:client:removed', function(id, fire)
    local p = C.plants[id]
    if not p then return end
    forget(id)
    if fire and #(GetEntityCoords(PlayerPedId()) - at(p)) < VIEW then CreateThread(function() burn(at(p)) end) end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    local ids = {}
    for id in pairs(C.plants) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do forget(id) end
end)
