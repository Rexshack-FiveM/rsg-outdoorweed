-- Who sells the seeds. Every game has its own copy; the server opens the shop.
local S = Config.Seller
if not S.enabled then return end
local SHOWN = 50.0
local ped, targeted, blip
local place = vector3(S.at.x, S.at.y, S.at.z)

local function remove()
    if ped and targeted and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeLocalEntity(ped, { 'outdoorweed_shop' }) end
    if ped and DoesEntityExist(ped) then DeleteEntity(ped) end
    ped, targeted = nil, false
end

local function make()
    local model = joaat(S.model)
    if not IsModelInCdimage(model) or not C.load(RequestModel, HasModelLoaded, model) then return end
    local found, z = GetGroundZFor_3dCoord(place.x, place.y, place.z + 1.0, false)
    ped = CreatePed(26, model, place.x, place.y, found and z or place.z - 1.0, S.at.w, false, false)
    SetModelAsNoLongerNeeded(model)
    if ped == 0 then ped = nil return end
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityInvincible(ped, true)
    SetPedCanRagdoll(ped, false)
    FreezeEntityPosition(ped, true)
    TaskStartScenarioInPlace(ped, S.scenario, 0, true)
end

local function open() if C.free() then TriggerServerEvent('rsg-outdoorweed:server:shop') end end

CreateThread(function()
    if S.blip then
        blip = AddBlipForCoord(place.x, place.y, place.z)
        SetBlipSprite(blip, S.blip.sprite)
        SetBlipColour(blip, S.blip.colour)
        SetBlipScale(blip, S.blip.scale)
        SetBlipAsShortRange(blip, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(L('seller'))
        EndTextCommandSetBlipName(blip)
    end
    while true do
        local wait, gap = 1000, #(GetEntityCoords(PlayerPedId()) - place)
        if ped and (gap > SHOWN + 10.0 or not DoesEntityExist(ped)) then remove() end
        if not ped and gap <= SHOWN then make() end
        if ped and not targeted and C.useTarget() then
            targeted = true
            exports['rsg-target']:addLocalEntity(ped, { { name = 'outdoorweed_shop', label = L('target_shop'), icon = 'fa-solid fa-cart-shopping', distance = 2.5, canInteract = C.free, onSelect = open } })
        elseif ped and not C.useTarget() and gap < 2.5 and C.free() then
            wait = 0
            BeginTextCommandDisplayHelp('STRING')
            AddTextComponentSubstringPlayerName(('~INPUT_PICKUP~ %s'):format(L('target_shop')))
            EndTextCommandDisplayHelp(0, false, true, -1)
            if IsControlJustPressed(0, 38) then open() end
        end
        Wait(wait)
    end
end)
-- A restarted rsg-target has forgotten the seller; the loop above adds them again.
AddEventHandler('onClientResourceStop', function(res) if res == 'rsg-target' then targeted = false end end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    remove()
    if blip then RemoveBlip(blip) end
end)
