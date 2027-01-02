-- Finding a place for a seed, and the work on the plants. The server checks everything again.
local GARDEN = { dict = 'amb@world_human_gardener_plant@male@base', clip = 'base' }
local ANIMS = { water = Config.Watering }
local BLOCKED = { 21, 22, 23, 24, 25, 30, 31, 37, 44, 73, 140, 141, 142, 257, 263 }

---------------------------------------------------------------- the ground
-- Map and objects between two points: where, which way the surface faces, and its material.
local function probe(from, to, flags)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, flags, PlayerPedId(), 7)
    local _, hit, pos, normal, material = GetShapeTestResultIncludingMaterial(ray)
    if hit == 1 or hit == true then return pos, normal, material & 0xFFFFFFFF end
end

-- The ground at a place, and what is wrong with it.
local function ground(pos)
    local at, normal, material = probe(pos + vector3(0.0, 0.0, 1.0), pos - vector3(0.0, 0.0, 2.5), 1 | 16)
    if not at then return nil, 'err_soil' end
    if not Config.Soil[material] then return at, 'err_soil', material end
    if math.deg(math.acos(math.max(-1.0, math.min(1.0, normal.z)))) > Config.MaxSlope then return at, 'err_steep', material end
    for _, p in pairs(C.plants) do if #(vector3(p.x, p.y, p.z) - at) < Config.Space then return at, 'err_space', material end end
    if GetInteriorFromEntity(PlayerPedId()) ~= 0 or probe(at + vector3(0.0, 0.0, 0.3), at + vector3(0.0, 0.0, Config.Above), 1 | 16 | 256) then return at, 'err_sky', material end
    return at, nil, material
end

local function plant()
    if exports['rsg-gizmo']:IsActive() then return end
    C.busy = true
    local ok, res = pcall(function()
        return exports['rsg-gizmo']:Place(Config.Looks[1].model, { title = L('plant_title'), maxDistance = Config.PlaceDistance, rayDistance = 10.0, allowInterior = false, showRange = true,
            validate = function(coords)
                local _, err = ground(coords)
                return err == nil, err and L(err) or nil
            end })
    end)
    C.busy = false
    if not ok then return print(('^1[rsg-outdoorweed] %s^0'):format(res)) end
    if not res then return end
    local at, err, soil = ground(res.coords)
    if err then return C.notify(err, 'error') end
    C.work('plant', { x = at.x, y = at.y, z = at.z, heading = res.heading, soil = soil })
end

---------------------------------------------------------------- the work
local function bar(share)
    DrawRect(0.5, 0.90, 0.164, 0.014, 15, 17, 21, 200)
    DrawRect(0.42 + 0.08 * share, 0.90, 0.16 * share, 0.008, 45, 212, 191, 255)
end

-- The shape of the can: which side the spout is on, how far it reaches and where the handle is.
local function shapeOf(model, a)
    local low, high = GetModelDimensions(model)
    local size = high - low
    if math.max(size.x, size.y, size.z) > 1.2 or math.min(size.x, size.y, size.z) < 0.05 then -- the game does not know the size
        low, high = vector3(-0.2, -0.1, 0.0), vector3(0.35, 0.1, 0.3)
    end
    local reach = { x = high.x, ['-x'] = -low.x, y = high.y, ['-y'] = -low.y }
    local side = reach[a.spout] and a.spout
    if not side then -- the long way of the model, and there the end farther from its middle point
        local axis = high.x - low.x >= high.y - low.y and 'x' or 'y'
        side = reach[axis] >= reach['-' .. axis] and axis or '-' .. axis
    end
    return { side = side, reach = reach[side], top = high.z - 0.03, spoutZ = low.z + (high.z - low.z) * 0.8 }
end

-- Keeps the can upright in the hand, whatever the animation does with the wrist.
local function hold(ped, prop, a, s)
    local hand, heading, tilt = GetPedBoneCoords(ped, 28422, 0.0, 0.0, 0.0), GetEntityHeading(ped), math.rad(a.tilt)
    local turn = ({ x = { 0.0, a.tilt, 90.0 }, ['-x'] = { 0.0, -a.tilt, -90.0 }, y = { -a.tilt, 0.0, 0.0 }, ['-y'] = { a.tilt, 0.0, 180.0 } })[s.side]
    -- From the middle point of the model to its handle, after tilting: ahead and up.
    local ahead, up = s.top * math.sin(tilt) - a.grip.x, s.top * math.cos(tilt) - a.grip.y
    local h = math.rad(heading)
    SetEntityCoordsNoOffset(prop, hand.x + math.sin(h) * ahead, hand.y - math.cos(h) * ahead, hand.z - up, false, false, false)
    SetEntityRotation(prop, turn[1], turn[2], heading + turn[3], 2, true)
end

-- Water out of the can. Only on this player's screen: rsg-anticheat refuses effects that are sent to others.
local function pour(prop, scale, s)
    if not scale or scale <= 0 or not C.load(RequestNamedPtfxAsset, HasNamedPtfxAssetLoaded, 'core') then return end
    UseParticleFxAsset('core')
    return StartParticleFxLoopedOnEntity('ent_sht_water', prop, s.side == 'x' and s.reach or s.side == '-x' and -s.reach or 0.0, s.side == 'y' and s.reach or s.side == '-y' and -s.reach or 0.0, s.spoutZ,
        0.0, 0.0, 0.0, scale + 0.0, false, false, false)
end

local function animate(kind, d, seconds)
    local ped, a, prop, water, shape = PlayerPedId(), ANIMS[kind] or GARDEN, nil, nil, nil
    local p = d.id and C.plants[d.id] or d
    SetCurrentPedWeapon(ped, joaat('WEAPON_UNARMED'), true)
    if p.x then
        TaskTurnPedToFaceCoord(ped, p.x, p.y, p.z, 700)
        Wait(700)
    end
    local loaded, flag = C.load(RequestAnimDict, HasAnimDictLoaded, a.dict), a.flag or 1
    local function play() if loaded then TaskPlayAnim(ped, a.dict, a.clip, 4.0, -4.0, -1, flag, 0.0, false, false, false) end end
    play()
    local model = a.prop and joaat(a.prop)
    if model and IsModelInCdimage(model) and C.load(RequestModel, HasModelLoaded, model) then
        local at = GetEntityCoords(ped)
        prop = CreateObject(model, at.x, at.y, at.z, true, false, false)
        SetModelAsNoLongerNeeded(model)
        if prop == 0 then prop = nil end
        if prop then
            shape = shapeOf(model, a)
            SetEntityCollision(prop, false, false)
            FreezeEntityPosition(prop, true)
            hold(ped, prop, a, shape)
        end
    end
    if prop then water = pour(prop, a.water, shape) end
    local start, from, stopped = GetGameTimer(), GetEntityCoords(ped), false
    local heading, again = GetEntityHeading(ped), start + 600
    while not stopped and GetGameTimer() - start < seconds * 1000 do
        Wait(0)
        for _, c in ipairs(BLOCKED) do DisableControlAction(0, c, true) end
        BeginTextCommandDisplayHelp('STRING')
        AddTextComponentSubstringPlayerName(L('help_stop'))
        EndTextCommandDisplayHelp(0, false, false, -1)
        if a.sweep and a.sweep > 0 then SetEntityHeading(ped, heading + math.sin((GetGameTimer() - start) / 400) * a.sweep) end
        if prop then hold(ped, prop, a, shape) end
        if GetGameTimer() >= again then -- something else ended the animation: start it again
            again = GetGameTimer() + 600
            if not IsEntityPlayingAnim(ped, a.dict, a.clip, 3) then play() end
        end
        bar(math.min(1.0, (GetGameTimer() - start) / (seconds * 1000)))
        stopped = IsEntityDead(ped) or IsPedRagdoll(ped) or IsDisabledControlJustPressed(0, 73) or #(GetEntityCoords(ped) - from) > 1.5 or (d.id and not C.plants[d.id])
    end
    if water then StopParticleFxLooped(water, false) end
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
    if not IsEntityDead(ped) then StopAnimTask(ped, a.dict, a.clip, 2.0) end
    RemoveAnimDict(a.dict)
    return not stopped
end

local function answer(res)
    if type(res) == 'table' and res.ok then return true end
    if type(res) == 'table' and res.err then C.notify(res.err, 'error', table.unpack(res.args or {})) else C.notify('err_generic', 'error') end
    return false
end

function C.work(kind, d)
    if not C.free() then return end
    C.busy = true
    if answer(Callback.await('begin', kind, d)) then
        local ok, done = pcall(animate, kind, d, Config.Seconds[kind])
        if not ok then print(('^1[rsg-outdoorweed] %s^0'):format(done)) end
        if ok and done then answer(Callback.await('finish')) else TriggerServerEvent('rsg-outdoorweed:server:stop') end
    end
    C.busy = false
end

-- An item was used in the inventory.
RegisterNetEvent('rsg-outdoorweed:client:use', function(what)
    CreateThread(function()
        if not C.free() then return end
        if what == 'plant' then return plant() end
        if what == 'can' and IsEntityInWater(PlayerPedId()) then return C.work('refill', {}) end
        local p = C.nearest(Config.Distance)
        if not p then return C.notify(what == 'can' and 'err_can_use' or 'err_no_plant', 'info') end
        C.work(what == 'can' and 'water' or 'feed', { id = p.id })
    end)
end)

-- Staff: what the ground here is made of.
RegisterNetEvent('rsg-outdoorweed:client:soil', function()
    local _, _, material = ground(GetEntityCoords(PlayerPedId()) - vector3(0.0, 0.0, 1.0))
    local quality = material and Config.Soil[material]
    print(('[rsg-outdoorweed] ground material %s, quality %s'):format(material or '-', quality or '-'))
    C.notify('soil_here', 'info', tostring(material or '-'), quality and ('%d%%'):format(math.floor(quality * 100 + 0.5)) or '-')
end)

---------------------------------------------------------------- police
RegisterNetEvent('rsg-outdoorweed:client:police', function(x, y, z)
    local P = Config.Police
    exports['rsg-core']:Notify({ description = L('police_alert', GetLabelText(GetNameOfZone(x, y, z))), type = 'warn', icon = 'shield' })
    local area = AddBlipForRadius(x, y, z, P.radius)
    SetBlipColour(area, 47)
    SetBlipAlpha(area, 110)
    SetTimeout(P.seconds * 1000, function() if DoesBlipExist(area) then RemoveBlip(area) end end)
end)
