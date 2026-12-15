return function(D)
local UE = require("UEHelpers")
local G = rawget(_G, "ObserverTools") or {state = {cheats = false, xray = false, drawCalls = 0, targets = 0}}
local S = G.state
local safety = rawget(_G, "ObserverSafety") or assert(loadfile(D.root .. "/Scripts/safety.lua"))()(D.root)
_G.ObserverSafety = safety
S.tickError, S.drawError = nil, nil
local pc, gm, worldName, dialogManager
local targets, dirty, refreshAt = {}, true, 0
local f4Latched, pendingSave = false, false
local f4HeldSince
local keypad, keypadCode, keypadUntil
local keypads, keypadsDirty = {}, true
local gameplayStatics = StaticFindObject("/Script/Engine.Default__GameplayStatics")
local dialogFunctions = StaticFindObject("/Script/Dialog.Default__DialogFunctions")
local f4 = {KeyName = FName("F4")}
local f12, f12HeldSince, f12Latched = {KeyName = FName("F12")}, nil, false
local slashKey, slashHeld, noclipHeldSince = {KeyName = FName("Slash")}, false, nil
local leftShift, rightShift = {KeyName = FName("LeftShift")}, {KeyName = FName("RightShift")}
local mathLib = StaticFindObject("/Script/Engine.Default__KismetMathLibrary")

local function valid(o) return o and o:IsValid() end
local dialogIDFields = {}
do
    local struct = StaticFindObject("/Script/Dialog.DialogObjectID")
    while valid(struct) do
        struct:ForEachProperty(function(p) dialogIDFields[#dialogIDFields+1] = p:GetFName():ToString() end)
        struct = struct:GetSuperStruct()
    end
end
local function notice(message)
    S.message, S.messageUntil = message, os.time() + 4
    print("[ObserverTools] " .. message .. "\n")
end
G.notify = notice
safety.run("Phaser load", function() G.phaser = assert(loadfile(D.root .. "/Scripts/phaser.lua"))()(G) end)
safety.run("Minimap load", function() G.minimap = assert(loadfile(D.root .. "/Scripts/minimap.lua"))()(G) end)
function G.disableNoclip()
    local flight = G.noclip
    if not flight then return end
    if valid(flight.pawn) then flight.pawn:SetActorEnableCollision(flight.collision) end
    if valid(flight.movement) then
        flight.movement:StopMovementImmediately()
        flight.movement:SetMovementMode(flight.mode, flight.customMode)
    end
    G.noclip, S.noclip = nil, false
end
local function context()
    if not valid(pc) then pc = UE.GetPlayerController() end
    if not valid(pc) then return false end
    local world = pc:GetWorld()
    if not valid(world) then return false end
    local name = world:GetFullName()
    if name ~= worldName or not valid(gm) then
        if G.noclip and G.noclip.world ~= name then G.disableNoclip() end
        safety.reset()
        worldName, targets, dirty, refreshAt = name, {}, true, 0
        keypad, keypadCode, keypadUntil = nil, nil, nil
        keypads, keypadsDirty = {}, true
        S.targets = 0
        dialogManager = nil
        gm = world.AuthorityGameMode
    end
    return valid(gm) and gm:IsA("/Script/TheObserver.TheObserverGameMode") and gm:IsPlayableLevel()
end

function G.enableNoclip()
    if not context() or not S.cheats then return false end
    local pawn = pc.Pawn
    if not valid(pawn) or not pawn:IsA("/Script/Camera.FppCharacter") then return false end
    if G.noclip and valid(G.noclip.pawn) and G.noclip.pawn:GetAddress() == pawn:GetAddress() then return true end
    G.disableNoclip()
    local movement = pawn:GetFppCharacterMovementComponent()
    if not valid(movement) then return false end
    -- Keep the original state once, including across teleports and F10 reloads.
    G.noclip = {pawn=pawn, movement=movement, world=worldName,
        collision=pawn:GetActorEnableCollision(), mode=movement.MovementMode,
        customMode=movement.CustomMovementMode, speed=movement.MaxWalkSpeed,
        time=gameplayStatics:GetTimeSeconds(pc)}
    movement:StopMovementImmediately()
    movement:SetMovementMode(0, 0)
    pawn:SetActorEnableCollision(false)
    S.noclip = true
    return true
end
safety.run("Chunk menu load", function() G.chunks = assert(loadfile(D.root .. "/Scripts/chunks.lua"))()(G) end)

local function updateNoclip()
    local pawn = pc.Pawn
    local playable = S.cheats and gm:IsGameForeground() and not gm:IsGameMenuShown() and
        not gm:GetIsDreameaterLoading() and not pc._IsInCutscene and not pc._IsInDialog and
        not pc._IsInvestigatingObject and valid(pawn) and
        pawn:IsA("/Script/Camera.FppCharacter") and valid(pc.PlayerCameraManager)
    if G.noclip and (not S.cheats or not valid(G.noclip.pawn) or not valid(pawn) or
            G.noclip.pawn:GetAddress() ~= pawn:GetAddress()) then G.disableNoclip() end
    if not playable or (G.chunks and G.chunks.open) then
        noclipHeldSince = nil
        if G.noclip then G.noclip.time = gameplayStatics:GetTimeSeconds(pc) end
        return
    end
    if noclipHeldSince and gameplayStatics:GetRealTimeSeconds(pc) - noclipHeldSince >= 1 then
        noclipHeldSince = nil
        if G.noclip then
            G.disableNoclip()
            notice("Noclip OFF")
            return
        end
        if not G.enableNoclip() then notice("Noclip unavailable: movement missing"); return end
        notice("Noclip ON")
    end
    local flight = G.noclip
    if not flight then return end
    local now = gameplayStatics:GetTimeSeconds(pc)
    local dt = math.max(0, math.min(now - flight.time, 0.1))
    flight.time = now
    if dt == 0 then return end
    local forward, right = pawn:GetGhostForwardMovement(), pawn:GetGhostRightMovement()
    local length = math.max(1, math.sqrt(forward*forward + right*right))
    local distance = flight.speed * dt / length
    if forward == 0 and right == 0 then return end
    local rotation = pc.PlayerCameraManager:GetCameraRotation()
    local f, r = mathLib:GetForwardVector(rotation), mathLib:GetRightVector(rotation)
    pawn:K2_AddActorWorldOffset({X=(f.X*forward+r.X*right)*distance,
        Y=(f.Y*forward+r.Y*right)*distance, Z=(f.Z*forward+r.Z*right)*distance}, false, {}, true)
end

if not S.noclipMapHookInstalled then
    RegisterLoadMapPreHook(function()
        G.disableNoclip()
        if G.chunks then G.chunks.reset() end
    end)
    S.noclipMapHookInstalled = true
end

local function updateGrabRange()
    local multiplier = 2.2
    local pawn = valid(pc) and pc.Pawn or nil
    local range = G.grabRange
    if range and (not S.cheats or range.multiplier ~= multiplier or not valid(range.pawn) or not valid(pawn) or
            range.pawn:GetAddress() ~= pawn:GetAddress()) then
        if valid(range.pawn) then range.pawn._MaxTriggerRange = range.original end
        G.grabRange = nil
    end
    if not S.cheats or G.grabRange or not valid(pawn) or
            not pawn:IsA("/Script/InteractionsModule.InteractionsCharacter") then return end
    local original = pawn._MaxTriggerRange
    assert(type(original) == "number" and original > 0, "Grab range unavailable")
    -- Retain the original on G so F10 reloads cannot compound the multiplier.
    G.grabRange = {pawn=pawn, original=original, multiplier=multiplier}
    pawn._MaxTriggerRange = original * multiplier
end

-- These five fields are private native data in Steam build 7368691.
local pickupRangeRefreshAt = 0
local function updatePickupRange()
    G.pickupRanges = G.pickupRanges or {}
    if not S.cheats then
        for _, entry in pairs(G.pickupRanges) do
            if valid(entry.object) then entry.object._TriggerRange = entry.original end
        end
        G.pickupRanges = {}
        pickupRangeRefreshAt = 0
        return
    end
    local now = gameplayStatics:GetRealTimeSeconds(pc)
    if now < pickupRangeRefreshAt then return end
    pickupRangeRefreshAt = now + 2
    for address, entry in pairs(G.pickupRanges) do
        if not valid(entry.object) then G.pickupRanges[address] = nil end
    end
    for _, trigger in ipairs(FindAllOf("ObjectInvestigationVisualTrigger") or {}) do
        if valid(trigger) then
            local player = gameplayStatics:GetPlayerController(trigger, 0)
            if valid(player) and player:GetAddress() == pc:GetAddress() then
                local address = trigger:GetAddress()
                local entry = G.pickupRanges[address]
                if not entry and trigger._TriggerRange > 0 then
                    entry = {object=trigger, original=trigger._TriggerRange}
                    G.pickupRanges[address] = entry
                end
                if entry and entry.multiplier ~= 2.2 then
                    trigger._TriggerRange = entry.original * 2.2
                    entry.multiplier = 2.2
                end
            end
        end
    end
end

-- These five fields are private native data in Steam build 7368691.
-- Check the owning binary before exposing them; other builds fail closed.
local function supportedBuild()
    local f = io.open(D.root .. "/../../../ObserverSystemRedux.exe", "rb")
    if not f then return false end
    local size = f:seek("end")
    f:seek("set", 60)
    local pe = string.unpack("<I4", f:read(4))
    f:seek("set", pe + 8)
    local stamp = string.unpack("<I4", f:read(4))
    f:seek("set", 0xCC167C - 0xA00)
    local partial = f:read(14)
    f:close()
    return size == 74276864 and stamp == 0x613F58EE and
        partial == string.char(0x48,0x8d,0x8b,0x58,0x02,0,0,0xc6,0x83,0x51,0x02,0,0,1)
end
local buildRead, buildSupported = pcall(supportedBuild)
S.saveBuildSupported = buildRead and buildSupported or false
local fireSwordEnabled
local enableFireSword, fireSwordLoadError = package.loadlib(D.root .. "/ObserverFireSword.dll", "ObserverFireSwordEnable")
local disableFireSword = package.loadlib(D.root .. "/ObserverFireSword.dll", "ObserverFireSwordDisable")
local function updateFireSword()
    local enabled = S.cheats and S.saveBuildSupported
    if enabled == fireSwordEnabled then return end
    assert(enableFireSword and disableFireSword, fireSwordLoadError or "Fire Sword module unavailable")
    if enabled then enableFireSword() else disableFireSword() end
    local f = assert(io.open(D.root .. "/Diagnostics/fire-sword.txt", "r"))
    local result = f:read("*a")
    f:close()
    assert(result == (enabled and "enabled" or "disabled"), result)
    fireSwordEnabled = enabled
end
if S.saveBuildSupported and not S.customPropertiesRegistered then
    for _, p in ipairs({
        {"OT_PartialPending", "ByteProperty", 0x251},
        {"OT_PartialTitle", "StrProperty", 0x258},
        {"OT_PartialSlot", "IntProperty", 0x268},
        {"OT_PartialNoReturn", "ByteProperty", 0x26C},
    }) do
        RegisterCustomProperty({Name=p[1], Type=PropertyTypes[p[2]],
            BelongsToClass="/Script/TheObserver.TheObserverSaveManager", OffsetInternal=p[3]})
    end
    RegisterCustomProperty({Name="OT_CreationTicks", Type=PropertyTypes.Int64Property,
        BelongsToClass="/Script/SaveModule.SaveGameBasic", OffsetInternal=0x40})
    S.customPropertiesRegistered = true
end

local function localDateTicks()
    local zone = os.date("%z")
    local sign, hour, minute = zone:match("([+-])(%d%d)(%d%d)")
    local offset = (tonumber(hour or 0)*60 + tonumber(minute or 0))*60
    if sign == "-" then offset = -offset end
    return (os.time() + offset + 62135596800) * 10000000
end

function G.save()
    if pendingSave then return end
    if not S.saveBuildSupported then notice("Quicksave unavailable: unsupported game build"); return end
    if not context() or not gm:IsSavegameAllowed() or gm:IsGameMenuShown() or gm:GetIsDreameaterLoading() then
        notice("Cannot quicksave here"); return
    end
    local manager = FindFirstOf("TheObserverSaveManager")
    if not valid(manager) or manager:GetWorld():GetFullName() ~= worldName then
        notice("Quicksave unavailable: save manager missing"); return
    end
    local native = manager.m_Manager
    if not valid(native) or not valid(native._CurrentSave) then
        notice("Quicksave unavailable: current save missing"); return
    end
    local stem = "ObserverQuick_" .. os.date("%Y-%m-%d_%H-%M-%S")
    local slot, number = stem, 0
    while gameplayStatics:DoesSaveGameExist(slot, 0) do
        number = number + 1
        slot = stem .. string.format("_%03d", number)
    end
    local title = "Quicksave " .. os.date("%Y-%m-%d %H:%M:%S %z")
    local old = {pending=manager.OT_PartialPending, title=manager.OT_PartialTitle:ToString(),
        slot=manager.OT_PartialSlot, noReturn=manager.OT_PartialNoReturn}
    pendingSave = true
    -- Partial mode captures current player/world state but never writes a native
    -- slot. Restore its deferred-save bookkeeping before leaving the game thread.
    local ok, err = pcall(function() manager:Save(0, title, true, false, false) end)
    manager.OT_PartialTitle = old.title
    manager.OT_PartialSlot = old.slot
    manager.OT_PartialNoReturn = old.noReturn
    manager.OT_PartialPending = old.pending
    if not ok then pendingSave = false; error(err) end
    local save = native._CurrentSave
    local oldTitle, oldTicks = save.Title:ToString(), save.OT_CreationTicks
    local written
    ok, err = pcall(function()
        save.Title = title
        save.OT_CreationTicks = localDateTicks()
        -- The name was checked above and is outside the native savegame_N slots.
        written = gameplayStatics:SaveGameToSlot(save, slot, 0)
    end)
    save.Title = oldTitle
    save.OT_CreationTicks = oldTicks
    pendingSave = false
    if not ok then error(err) end
    if written then
        S.lastSave = slot
        notice("Saved " .. os.date("%Y-%m-%d %H:%M:%S"))
    else notice("Quicksave failed: could not write save file") end
end

local function isTrigger(o)
    if o:IsA("/Script/Engine.ActorComponent") then
        local owner = o:GetOwner()
        if valid(owner) then o = owner end
    end
    if o:IsA("/Script/Engine.TriggerBase") or o:IsA("/Script/Engine.TriggerVolume") then return true end
    return o:GetClass():GetFName():ToString():lower():find("trigger", 1, true) ~= nil
end
local function inPlayerWorld(o)
    if not valid(o) then return false end
    local player = gameplayStatics:GetPlayerController(o, 0)
    return valid(player) and player:GetAddress() == pc:GetAddress()
end
local function inVisibleLevel(owner)
    -- Streamed-out actors remain discoverable with component positions at zero.
    local level = owner:GetOuter()
    return valid(level) and level:IsA("/Script/Engine.Level") and level.bIsVisible
end
local function refreshTargets()
    targets = {}
    local seen = {}
    for _, panel in ipairs(FindAllOf("DoorPanelSetParent_C") or {}) do
        if inPlayerWorld(panel) then
            local screen = panel.PanelScreen
            local target = {object=valid(screen) and screen or panel, owner=panel, panel=panel, talk=true}
            targets[#targets+1] = target
            seen[panel:GetAddress()] = true
        end
    end
    -- Classify actual pickups before their generic inspection components.
    for _, pickup in ipairs(FindAllOf("PickablePills_C") or {}) do
        if inPlayerWorld(pickup) and not seen[pickup:GetAddress()] then
            seen[pickup:GetAddress()] = true
            targets[#targets+1] = {object=pickup, owner=pickup, collectible=true, trigger=false}
        end
    end
    -- Roses remain relevant after inspection: their own Done? flag tracks completion.
    for _, rose in ipairs(FindAllOf("Rose_C") or {}) do
        if inPlayerWorld(rose) and not seen[rose:GetAddress()] then
            seen[rose:GetAddress()] = true
            local item = rose.InteractionItem
            targets[#targets+1] = {object=valid(item) and item or rose, owner=rose,
                rose=true, collectible=true, trigger=false}
        end
    end
    -- Computer variants share this base and remain usable after inspection.
    for _, computer in ipairs(FindAllOf("Generic_PC_BP_C") or {}) do
        if inPlayerWorld(computer) and not seen[computer:GetAddress()] then
            seen[computer:GetAddress()] = true
            local item = computer.InteractionItem
            targets[#targets+1] = {object=valid(item) and item or computer, owner=computer, computer=true}
        end
    end
    for _, item in ipairs(FindAllOf("InteractionItemComponent") or {}) do
        local rcCar = valid(item) and item:GetItemId():ToString() == "Collectibles_Car"
        if valid(item) and (rcCar or ((item._Collectible or item._ItemType == 1 or item._Movable) and not item._Analized)) then
            local owner = item:GetOwner()
            if inPlayerWorld(owner) and not owner:IsA("/Script/Engine.Pawn") then
                local address = owner:GetAddress()
                if not seen[address] then
                    seen[address] = true
                    local connector = owner:IsA("/Game/TheObserver/Blueprints/PoweCable/PowerCable_BP.PowerCable_BP_C")
                    -- Patient cards use the inspection component but are permanently collected.
                    -- Class inheritance covers every placed card and its Blueprint variants.
                    local collectible = not connector and (item._Collectible or item._ItemType == 1 or
                        owner:IsA("/Game/TheObserver/Blueprints/Minigame/NanophagePatientCard.NanophagePatientCard_C"))
                    local anchor = item
                    if connector and valid(owner.Plug) then anchor = owner.Plug end
                    targets[#targets+1] = {object=anchor, owner=owner, item=item, rcCar=rcCar, collectible=collectible,
                        connector=connector, interactive=not collectible and not connector, trigger=isTrigger(owner)}
                end
            end
        end
    end
    S.targets, dirty = #targets, false
end
local function canTalk(target)
    local panel = target.panel
    if not valid(panel) then return false end
    local trigger = panel.visualTrigger
    if not panel["IsPanelActive?"] or not valid(trigger) or not trigger.isVTActive then return false end
    -- UE4SS rejects copying derived struct userdata into a base-struct parameter.
    -- Field tables let each query marshal its own concrete parameter type.
    local id, dialog = {}, panel.Dialog
    for _, name in ipairs(dialogIDFields) do id[name] = dialog[name] end
    if not dialogFunctions:isValidFlowObjectID(id) then return false end
    if not valid(dialogManager) then dialogManager = dialogFunctions:getDialogManager(pc) end
    return valid(dialogManager) and dialogManager:CanPlayDialog(id)
end
local function position(o)
    if o:IsA("/Script/InteractionsModule.InteractionItemComponent") then return o:GetRootPosition() end
    if o:IsA("/Script/Engine.SceneComponent") then return o:K2_GetComponentLocation() end
    if o:IsA("/Script/Engine.Actor") then return o:K2_GetActorLocation() end
end

function G.toggleXray()
    if not context() or gm:IsGameMenuShown() then return end
    if not S.cheats then notice("Cheats OFF"); return end
    S.xray = not S.xray
    safety.reset()
    if S.xray then dirty, refreshAt = true, 0 else targets = {}; S.targets = 0 end
    notice(S.xray and "X-ray ON" or "X-ray OFF")
end

function G.restoreVisions()
    if not context() or not gm:IsGameForeground() or gm:IsGameMenuShown() or
            gm:GetIsDreameaterLoading() then return end
    if not S.cheats then notice("Cheats OFF"); return end
    local pawn = pc.Pawn
    local memory, corpse
    if valid(pawn) and pawn:IsA("/Script/InteractionsModule.InteractionsCharacter") then
        local trigger = pawn.LastVisualTriggerComp
        local owner = valid(trigger) and trigger:GetOwner() or nil
        if valid(owner) and owner:IsA("/Script/TheObserver.DreameaterMinigame") then
            memory = owner
        elseif valid(owner) and owner:IsA("/Game/TheObserver/Maps/TenementHouse/Basement/bt_37/Blueprints/HFSDeadBody.HFSDeadBody_C") then
            corpse, memory = owner, owner.Dreameater
        end
        if not valid(memory) or not memory:IsA("/Script/TheObserver.DreameaterMinigame") then
            memory, corpse = nil, nil
            local active = pawn._ActiveMinigame
            if valid(active) and active:IsA("/Script/TheObserver.DreameaterMinigame") then memory = active end
        end
    end
    if memory then
        memory.WasPlayed = false
        memory._AlreadyPlayed = false
        if corpse then memory.DreameaterFinished = false end
    end
    gm:SetPlayerInDreameater(false)
    -- EVisionMode: Ultraviolet = 1, Laser = 2, Night = 3.
    for mode = 1, 3 do gm:EnableVision(mode) end
    gm:EnableVisions()
    gm:SetSanityOverride(false)
    local sanity = gm.SanityCounter
    if valid(sanity) then
        sanity:SetSanityLevel(sanity:GetMaxSanityLevel())
        sanity:ChangeDrugsLevel(0, false)
    end
    pc:StopCustomFOV()
    if valid(pc.PlayerCameraManager) then pc.PlayerCameraManager:StopAllCameraShakes(true) end
    local post = gm:GetCustomPostProcessing()
    if valid(post) then
        local effects = post.ShadersData
        effects.GlitchesIntensity = 0
        effects.MoshEntropy = 0
        effects.MoshNoiseContrast = 0
        effects.MoshVelocityScale = 0
        effects.MoshDiffusion = 0
    end
    notice(memory and "Scanners / sanity restored / memory replay reset" or "Scanners / sanity restored")
end

local function updateKeypad()
    if keypadsDirty then
        keypads = FindAllOf("DoorUnlockMinigame_BP_C") or {}
        keypadsDirty = false
    end
    local minigame
    -- Background minigames do not populate the player's _ActiveMinigame.
    for _, candidate in ipairs(keypads) do
        if valid(candidate) and candidate._Ongoing then
            -- Resolve the owning game world natively; streamed levels have
            -- different package worlds in UE4SS's GetWorld().
            local player = gameplayStatics:GetPlayerController(candidate, 0)
            if valid(player) and player:GetAddress() == pc:GetAddress() then
                minigame = candidate
                break
            end
        end
    end
    if not minigame then keypad = nil; return end
    local address = minigame:GetAddress()
    if keypad == address then return end
    local code = minigame.DoorCode:ToString()
    if code == "" then return end
    keypad = address
    keypadCode, keypadUntil = code, gameplayStatics:GetRealTimeSeconds(pc) + 10
    print("[ObserverTools] Keypad code: " .. code .. "\n")
end

local function completeCollectibles()
    local cards = FindAllOf("NanophagePatientCard_C") or {}
    local catalog
    for _, card in ipairs(cards) do
        if valid(card) and valid(card.data) and card.data:IsA("/Script/Engine.DataTable") then
            catalog = card.data
            break
        end
    end
    assert(valid(catalog), "Picture catalog unavailable; load a room containing a picture first")
    local rows = {}
    StaticFindObject("/Script/Engine.Default__DataTableFunctionLibrary"):GetDataTableRowNames(catalog, rows)
    assert(#rows > 0, "Picture catalog is empty")
    local instance = gameplayStatics:GetGameInstance(pc)
    local observer = StaticFindObject("/Script/TheObserver.Default__TheObserverGameplayStatics")
    for id = 0, #rows-1 do
        if not instance:WasPatientCardCollected(id) then instance:PatientCardCollected(id) end
    end
    for _, kind in ipairs({"Car", "Rose"}) do
        for id = 1, 3 do
            observer:SetGameplayGlobalBool(pc, {GPGName=FName("Shard_" .. kind .. id .. "Collected")}, true)
        end
    end
    for _, rose in ipairs(FindAllOf("Rose_C") or {}) do
        if inPlayerWorld(rose) then rose["Done?"] = true end
    end
    for _, item in ipairs(FindAllOf("InteractionItemComponent") or {}) do
        if valid(item) and inPlayerWorld(item:GetOwner()) and
                item:GetItemId():ToString() == "Collectibles_Car" and not item._Analized then
            item:SetItemAnalized()
        end
    end
    for _, card in ipairs(cards) do
        if inPlayerWorld(card) then
            card:SetActorHiddenInGame(true)
            card:SetActorEnableCollision(false)
        end
    end
    dirty = true
    notice("Pictures / RC cars / roses completed")
end

function G.tick()
    if not context() then
        f4HeldSince, noclipHeldSince, slashHeld = nil, nil, false
        f12HeldSince = nil
        if G.chunks then G.chunks.reset() end
        G.disableNoclip()
        return
    end
    if not gm:IsGameForeground() then
        f4HeldSince, noclipHeldSince = nil, nil
        f12HeldSince = nil
        if G.chunks then G.chunks.close() end
        if G.noclip then G.noclip.time = gameplayStatics:GetTimeSeconds(pc) end
        return
    end
    if not pc:IsInputKeyDown(f4) then f4HeldSince, f4Latched = nil, false
    elseif not f4Latched then
        local now = gameplayStatics:GetRealTimeSeconds(pc)
        f4HeldSince = f4HeldSince or now
        if now - f4HeldSince >= 2 then
            f4Latched = true
            S.cheats = not S.cheats
            safety.reset()
            if not S.cheats then S.xray = false; targets = {}; S.targets = 0 end
            notice(S.cheats and "Cheats ON" or "Cheats OFF")
        end
    end
    if G.chunks then
        safety.run("Chunk menu", function()
            local ok, err = pcall(G.chunks.tick, pc, gm)
            if not ok then
                pcall(G.chunks.reset)
                notice("Chunk menu error: see diagnostics")
                error(err)
            end
        end)
    end
    local slashDown = pc:IsInputKeyDown(slashKey)
    local slashPressed = slashDown and not slashHeld
    slashHeld = slashDown
    local shifted = slashDown and (pc:IsInputKeyDown(leftShift) or pc:IsInputKeyDown(rightShift))
    if not slashDown or shifted then
        noclipHeldSince = nil
    elseif slashPressed then
        noclipHeldSince = gameplayStatics:GetRealTimeSeconds(pc)
    end
    safety.run("Noclip", function()
        local ok, err = pcall(updateNoclip)
        if not ok then G.disableNoclip(); error(err) end
    end)
    if not pc:IsInputKeyDown(f12) then
        f12HeldSince, f12Latched = nil, false
    elseif not S.cheats or gm:IsGameMenuShown() or gm:GetIsDreameaterLoading() or
            (G.chunks and G.chunks.open) then
        f12HeldSince = nil
    elseif not f12Latched then
        local now = gameplayStatics:GetRealTimeSeconds(pc)
        f12HeldSince = f12HeldSince or now
        if now - f12HeldSince >= 10 then
            f12Latched = true
            local ok, err = pcall(completeCollectibles)
            if not ok then
                safety.report("Collectibles", err)
                if tostring(err):find("Picture catalog unavailable", 1, true) then
                    notice("Load a room containing a picture first")
                else
                    notice("Collectibles failed: see diagnostics")
                end
            end
        end
    end
    if G.chunks and G.chunks.open then return end
    if slashPressed and shifted then safety.run("Restore scanners", G.restoreVisions) end
end

local function line(hud, x1, y1, x2, y2, color)
    hud:DrawLine(x1, y1, x2, y2, color, 1.5)
end
local function glyph(hud, x, y, trigger, color, talk, interactive, connector, completed, unfinished, computer)
    if completed then
        line(hud,x-9,y,x-2,y+7,color)
        line(hud,x-2,y+7,x+11,y-9,color)
    elseif unfinished then
        hud:DrawRect(color,x-2.5,y-13,5,16)
        hud:DrawRect(color,x-2.5,y+7,5,5)
    elseif computer then
        line(hud,x-12,y-12,x+12,y-12,color)
        line(hud,x+12,y-12,x+12,y+3,color)
        line(hud,x+12,y+3,x-12,y+3,color)
        line(hud,x-12,y+3,x-12,y-12,color)
        line(hud,x,y+3,x,y+10,color)
        line(hud,x-7,y+10,x+7,y+10,color)
    elseif talk then
        local points = {{-12,-10},{12,-10},{12,6},{0,6},{-7,12},{-7,6},{-12,6},{-12,-10}}
        for i=1,#points-1 do
            line(hud,x+points[i][1],y+points[i][2],x+points[i+1][1],y+points[i+1][2],color)
        end
        for dot=-1,1 do hud:DrawRect(color,x+dot*6-1,y-3,3,3) end
    elseif trigger then
        line(hud,x-8,y-8,x+8,y-8,color); line(hud,x+8,y-8,x+8,y+8,color)
        line(hud,x+8,y+8,x-8,y+8,color); line(hud,x-8,y+8,x-8,y-8,color)
        -- A filled downward triangle directly above the hollow trigger square.
        for row=0,8 do
            local half = 7*(1-row/8)
            hud:DrawRect(color,x-half,y-21+row,math.max(1,half*2),1)
        end
    elseif connector then
        local points = {{-7,-4},{7,-4},{7,3},{3,7},{-3,7},{-7,3},{-7,-4}}
        for i=1,#points-1 do
            line(hud,x+points[i][1],y+points[i][2],x+points[i+1][1],y+points[i+1][2],color)
        end
        line(hud,x-4,y-11,x-4,y-4,color)
        line(hud,x+4,y-11,x+4,y-4,color)
        line(hud,x,y+7,x,y+13,color)
    elseif interactive then
        local points = {{-13,0},{-6,-7},{6,-7},{13,0},{6,7},{-6,7},{-13,0}}
        for i=1,#points-1 do
            line(hud,x+points[i][1],y+points[i][2],x+points[i+1][1],y+points[i+1][2],color)
        end
        hud:DrawRect(color,x-2,y-3,4,6)
    else
        local points = {{-3,-13},{3,-13},{3,-2},{9,-2},{0,10},{-9,-2},{-3,-2},{-3,-13}}
        for i=1,#points-1 do
            line(hud,x+points[i][1],y+points[i][2],x+points[i+1][1],y+points[i+1][2],color)
        end
    end
end
local pickDoor, pickStarted, pickFinished
local function drawLockpick(hud, width, height)
    local pawn = valid(pc) and pc.Pawn or nil
    if not S.cheats or not valid(pawn) or not gm:IsGameForeground() or gm:IsGameMenuShown() or
            S.gun or not pawn._MouseLeftPressed then
        pickDoor, pickStarted, pickFinished = nil, nil, nil
        return
    end
    local trigger = pawn.LastVisualTriggerComp
    if not valid(trigger) or not trigger:IsA("/Script/InteractionsModule.DoorTriggerComponent") or
            not trigger.isVTActive or not trigger._Locked then
        pickDoor, pickStarted, pickFinished = nil, nil, nil
        return
    end
    local now = gameplayStatics:GetRealTimeSeconds(pc)
    if not valid(pickDoor) or pickDoor:GetAddress() ~= trigger:GetAddress() then
        pickDoor, pickStarted, pickFinished = trigger, now, false
    end
    if pickFinished then return end
    local elapsed = now - pickStarted
    if elapsed >= 8 then
        pickFinished = true
        trigger:UnlockDoor()
        return
    end
    if elapsed < 1 then return end
    local cx, cy, radius = width / 2, height / 2, 24
    local progress = elapsed / 8
    for i = 0, 47 do
        local a, b = (i / 48) * math.pi * 2 - math.pi / 2, ((i + 1) / 48) * math.pi * 2 - math.pi / 2
        local color = (i + 1) / 48 <= progress and {R=1,G=0.85,B=0,A=1} or {R=0.18,G=0.18,B=0.18,A=0.9}
        line(hud,cx+math.cos(a)*radius,cy+math.sin(a)*radius,cx+math.cos(b)*radius,cy+math.sin(b)*radius,color)
    end
end
local function finite(n) return type(n) == "number" and n == n and n > -math.huge and n < math.huge end
local function drawTarget(hud, width, height, camera, o, trigger, talk, interactive, connector, completed, unfinished, computer)
    local p = position(o)
    if not p or not finite(p.X) or not finite(p.Y) or not finite(p.Z) then return end
    local dx,dy,dz = p.X-camera.X,p.Y-camera.Y,p.Z-camera.Z
    local distance = math.sqrt(dx*dx+dy*dy+dz*dz)
    local screen = {X=0,Y=0}
    if not pc:ProjectWorldLocationToScreen(p, screen, false) then return end
    local x,y = screen.X,screen.Y
    if not finite(x) or not finite(y) then return end
    -- Keep the same requested glyph visible at the edge for offscreen targets.
    local vx,vy = x-width/2,y-height/2
    local scale = math.min(1,(width/2-32)/math.max(math.abs(vx),1),(height/2-32)/math.max(math.abs(vy),1))
    x,y = width/2+vx*scale,height/2+vy*scale
    local color = completed and {R=0,G=1,B=0,A=0.9} or unfinished and {R=1,G=0.35,B=0,A=1} or
        {R=1,G=1-math.min(distance/10000,1),B=0,A=0.9}
    glyph(hud,x,y,trigger,color,talk,interactive,connector,completed,unfinished,computer)
end
local function draw(hud, width, height)
    S.drawCalls = S.drawCalls + 1
    if not finite(width) or not finite(height) or width < 64 or height < 64 then return end
    safety.run("Display scheduling", safety.ensureDisplay)
    safety.run("Cheat input", G.tick)
    safety.run("Fire Sword", updateFireSword)
    local ok, playable = safety.run("World context", context)
    if not ok or not playable then
        pickDoor, pickStarted, pickFinished = nil, nil, nil
        return
    end
    if G.chunks and G.chunks.open then
        safety.run("Chunk menu draw", function()
            local drawn, err = pcall(G.chunks.draw, hud, width, height)
            if not drawn then pcall(G.chunks.reset); error(err) end
        end)
        return
    end
    if G.minimap then
        safety.run("Minimap", function() G.minimap.draw(hud,width,height,pc,gm) end)
    end
    safety.run("Door lockpick", function() drawLockpick(hud, width, height) end)
    safety.run("Grab range", updateGrabRange)
    safety.run("Pickup range", updatePickupRange)
    if S.cheats then safety.run("Keypad", updateKeypad)
    else keypad, keypadCode, keypadUntil = nil, nil, nil end
    if G.phaser then
        safety.run("Phaser", function()
            local drawn, err = pcall(G.phaser.draw, hud, width, height)
            if not drawn then pcall(G.phaser.disable); error(err) end
        end)
    end
    local color = {R=1,G=0.85,B=0,A=1}
    if S.message and os.time() <= S.messageUntil then
        hud:DrawText(S.message, color, 24, 48, nil, 1, false)
    end
    if S.cheats and keypadCode then
        if gameplayStatics:GetRealTimeSeconds(pc) < keypadUntil then
            hud:DrawText(keypadCode, {R=1,G=0.05,B=0.35,A=1}, 24, 80, nil, 1.5, false)
        else keypadCode, keypadUntil = nil, nil end
    end
    if not S.cheats or gm:IsGameMenuShown() then return end
    hud:DrawText(S.xray and "CHEATS / X-RAY" or "CHEATS", color, 24, 24, nil, 1, false)
    if not S.xray then return end
    local now = gameplayStatics:GetRealTimeSeconds(pc)
    if now >= refreshAt then
        safety.run("X-ray discovery", refreshTargets)
        refreshAt = now + 2
    end
    if not valid(pc.PlayerCameraManager) then return end
    local camera = pc.PlayerCameraManager:GetCameraLocation()
    if not finite(camera.X) or not finite(camera.Y) or not finite(camera.Z) then return end
    for _, target in ipairs(targets) do
        if not target.failed then
            local drawn, err = pcall(function()
                local o, owner = target.object, target.owner
                if valid(o) and valid(owner) and inVisibleLevel(owner) and not owner.bHidden and
                        (not target.item or (valid(target.item) and (target.rcCar or not target.item._Analized))) then
                    if not target.talk or canTalk(target) then
                        local completed = (target.rose and owner["Done?"]) or (target.rcCar and target.item._Analized)
                        drawTarget(hud,width,height,camera,o,target.trigger,target.talk,target.interactive,target.connector,
                            completed,(target.rose or target.rcCar) and not completed,target.computer)
                    end
                end
            end)
            if not drawn then
                target.failed = true
                safety.run("X-ray marker report", function() safety.report("X-ray marker", err) end)
            end
        end
    end
    safety.run("Objective marker", function()
        local objective = gm._CurrentObjective
        if valid(objective) then drawTarget(hud,width,height,camera,objective,isTrigger(objective)) end
    end)
end
G.draw = draw
G.markDirty = function() dirty = true end
if not S.talkListenerInstalled then
    NotifyOnNewObject("/Script/InteractionsModule.VisualTriggerComponent", function() G.markDirty() end)
    S.talkListenerInstalled = true
end
G.markKeypadsDirty = function() keypadsDirty = true end
if not S.keypadListenerInstalled then
    NotifyOnNewObject("/Script/InteractionsModule.Minigame", function() G.markKeypadsDirty() end)
    S.keypadListenerInstalled = true
end
if not S.pickupListenerInstalled then
    NotifyOnNewObject("/Script/Engine.Actor", function(o)
        if o:GetClass():GetFName():ToString() == "PickablePills_C" then G.markDirty() end
    end)
    S.pickupListenerInstalled = true
end
if not S.hudOwnerHookInstalled then
local pre, post = RegisterHook("/Script/Engine.HUD:GetOwningPlayerController", function(ctx)
    local hud = ctx:get()
    if not hud:IsA("/Script/TheObserver.TheObserverHUD") then return end
    local canvas = hud.Canvas
    if not valid(canvas) then return end
    local ok, err = pcall(G.draw,hud,canvas.SizeX,canvas.SizeY)
    if not ok and not S.drawError then
        S.drawError = tostring(err)
        print("[ObserverTools] Overlay error: " .. tostring(err) .. "\n")
    end
end)
NotifyOnNewObject("/Script/InteractionsModule.InteractionItemComponent", function() G.markDirty() end)
S.hudOwnerHookInstalled = true
S.renderPreHook, S.renderPostHook = pre, post
end
if S.saveBuildSupported then
    safety.run("HUD attach", function()
    local callback = StaticFindObject("/Script/Engine.HUD:GetOwningPlayerController")
    assert(valid(callback), "HUD render callback unavailable")
    local f = assert(io.open(D.root .. "/Diagnostics/render-function.txt", "w"))
    f:write(string.format("%x", callback:GetAddress()))
    f:close()
    local attach, err = package.loadlib(D.root .. "/ObserverRender.dll", "ObserverRenderAttach")
    assert(attach, err)
    attach()
    local status = assert(io.open(D.root .. "/Diagnostics/native-render.txt", "r"))
    local result = status:read("*a")
    status:close()
    assert(result == "attached", result)
    end)
end
if not S.snapshotKeyBound then
    RegisterKeyBind(Key.F9, function()
        ExecuteInGameThread(function()
            safety.run("Snapshot", function()
                local diagnostics = assert(loadfile(D.root .. "/Scripts/diagnostics.lua"))()
                diagnostics.snapshot(G.state)
            end)
        end)
    end)
    S.snapshotKeyBound = true
end

function G.diagnostics()
    if context() and S.cheats then updateKeypad() end
    if S.xray and dirty then refreshTargets() end
    local f = assert(io.open(D.root .. "/Diagnostics/mod-state.txt", "w"))
    local written, err = pcall(function()
    f:write(os.date("%Y-%m-%dT%H:%M:%S%z"), "\n")
    for k,v in pairs(S) do f:write(k,"=",tostring(v),"\n") end
    local function interactionFields(o)
        if not valid(o) then return end
        f:write(" interactionObject=", o:GetFullName(), "\n")
        if o:IsA("/Script/InteractionsModule.VisualTriggerComponent") then
            f:write(" _TriggerRange=", tostring(o._TriggerRange),
                " active=", tostring(o.isVTActive), " colliderConstraint=", tostring(o.UseColliderConstraint), "\n")
        end
    end
    local camera, grabRange, originalRange
    if valid(pc) then
        if valid(pc.PlayerCameraManager) then camera = pc.PlayerCameraManager:GetCameraLocation() end
        local pawn = pc.Pawn
        if valid(pawn) and pawn:IsA("/Script/InteractionsModule.InteractionsCharacter") then
            grabRange = pawn._MaxTriggerRange
            originalRange = G.grabRange and G.grabRange.original
            f:write("grabRangeCurrent=", tostring(grabRange), "\ngrabRangeOriginal=", tostring(originalRange), "\n")
            if originalRange and originalRange > 0 then
                f:write(string.format("grabRangeActualMultiplier=%.3f\n", grabRange / originalRange))
            end
            local trigger = pawn.LastVisualTriggerComp
            f:write("grabTrigger=", valid(trigger) and trigger:GetFullName() or "none", "\n")
            interactionFields(pawn._RaycastDetector)
            interactionFields(pawn._PhysicalObjectGrabHelper)
        end
    end
    if valid(gm) then
        local objective = gm._CurrentObjective
        f:write("objective=",valid(objective) and objective:GetFullName() or "none","\n")
    end
    f:write("keypad=", tostring(keypad), "\nkeypadCode=", keypadCode or "", "\n")
    f:write("keypadCount=", #keypads, "\nplayerWorld=", worldName or "none", "\n")
    for _, candidate in ipairs(keypads) do
        if valid(candidate) then
            f:write("keypadCandidate=", candidate:GetFullName(), "\n ongoing=", tostring(candidate._Ongoing),
                " world=", candidate:GetWorld():GetFullName(), " code=", candidate.DoorCode:ToString(), "\n")
        end
    end
    for _, t in ipairs(targets) do
        if valid(t.object) then
            f:write("target=",t.object:GetFullName(),"\n")
            if valid(t.owner) and inVisibleLevel(t.owner) then
                if t.talk then f:write(" talkAvailable=",tostring(canTalk(t)),"\n") end
                local p, screen = position(t.object), {X=0,Y=0}
                if p then
                    local projected = pc:ProjectWorldLocationToScreen(p, screen, false)
                    f:write(string.format(" markerWorld=%.3f,%.3f,%.3f screen=%.1f,%.1f projected=%s\n",
                        p.X,p.Y,p.Z,screen.X,screen.Y,tostring(projected)))
                    if camera then
                        local distance = math.sqrt((p.X-camera.X)^2+(p.Y-camera.Y)^2+(p.Z-camera.Z)^2)
                        f:write(string.format(" cameraDistance=%.3f", distance))
                        if originalRange and originalRange > 0 then
                            f:write(string.format(" distanceInBaseRanges=%.3f", distance / originalRange))
                        end
                        if grabRange then f:write(" withinGrabDistance=", tostring(distance <= grabRange)) end
                        f:write("\n")
                        if projected and distance < 500 and t.item then
                            interactionFields(t.owner)
                            if t.owner:IsA("/Game/TheObserver/Blueprints/Minigame/Object_Investigation_Minigame_BP.Object_Investigation_Minigame_BP_C") then
                                interactionFields(t.owner.ObjectInvestigationVisualTrigger)
                            end
                        end
                    end
                end
            end
        end
    end
    end)
    f:close()
    if not written then error(err) end
    notice("Diagnostics saved")
end
_G.ObserverTools = G
local source = assert(io.open(D.root .. "/Scripts/gameplay.lua", "r"))
_G.ObserverToolsSource = source:read("*a")
source:close()
notice("ObserverTools ready")
return G
end
