return function(G)
local UE = require("UEHelpers")
local P = G.phaser or {active = false}
if P.active then P.disable() end
local controller, input, level, shot, held
local applying = false
local toggleHeld = false
local toggleKey = {KeyName = FName("G")}
local left = {KeyName = FName("LeftMouseButton")}
local emptyKey = {KeyName = FName("None")}
local color = {R=0.1,G=0.8,B=1,A=1}
local clear = {R=0,G=0,B=0,A=0}
local settings = StaticFindObject("/Script/Engine.Default__InputSettings")
local system = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
local statics = StaticFindObject("/Script/Engine.Default__GameplayStatics")
local mathLib = StaticFindObject("/Script/Engine.Default__KismetMathLibrary")
local meshClass = StaticFindObject("/Script/Engine.MeshComponent")
local valid = function(o) return o and o:IsValid() end

local function playable(pc)
    if not valid(pc) or not valid(pc.Pawn) or not valid(pc.PlayerCameraManager) then return false end
    local world = pc:GetWorld()
    if not valid(world) then return false end
    local gm = world.AuthorityGameMode
    return valid(gm) and gm:IsA("/Script/TheObserver.TheObserverGameMode") and
        gm:IsPlayableLevel() and gm:IsGameForeground() and not gm:IsGameMenuShown() and
        not gm:GetIsDreameaterLoading() and not pc._IsInCutscene and
        not pc._IsInDialog and not pc._IsInvestigatingObject
end

-- Compile the normal input configuration with just LMB omitted. Restore the
-- source data before returning, so profile saves and the settings UI retain it.
local function applyBindings(suppress)
    local edits = {}
    local function strip(container, key)
        local value = container[key]
        if value.KeyName:ToString() ~= "LeftMouseButton" then return end
        edits[#edits+1] = {container=container, key=key}
        container[key] = emptyKey
    end
    local function persistent(meta)
        if not valid(meta) then return end
        meta.PersistentKeys:ForEach(function(_, key)
            if key:get().KeyName:ToString() == "LeftMouseButton" then
                edits[#edits+1] = {element=key}
                key:set(emptyKey)
            end
        end)
    end
    applying = true
    local ok, err = pcall(function()
        if suppress then
            settings.ActionMappings:ForEach(function(_, mapping) strip(mapping:get(), "Key") end)
            input.FunctionSets:ForEach(function(_, set)
                local data = set:get().data
                for _, field in ipairs({"Actions", "Axes"}) do
                    data[field]:ForEach(function(_, binding)
                        local value = binding:get()
                        strip(value, "Key")
                        persistent(value.MetaData)
                    end)
                end
            end)
            input.KeySets:ForEach(function(_, set)
                set:get().data.Keys:ForEach(function(_, key)
                    local meta = key:get().MetaData
                    if valid(meta) then strip(meta, "Key") end
                end)
            end)
            if #edits == 0 then error("No left-click bindings found; phaser remains disabled") end
        end
        settings:ForceRebuildKeymaps()
        if valid(input) and valid(input.PlayerController) then input:Apply() end
    end)
    for i=#edits,1,-1 do
        local edit = edits[i]
        if edit.element then edit.element:set(left) else edit.container[edit.key] = left end
    end
    applying = false
    if not ok then error(err) end
end

function P.disable()
    if not P.active then return end
    P.active, G.state.gun, shot, held = false, false, nil, false
    applyBindings(false)
    controller, input, level = nil, nil, nil
end

function P.toggle()
    if P.active then P.disable(); G.notify("Phaser OFF"); return end
    local pc = UE.GetPlayerController()
    if not playable(pc) then return end
    controller, input, level = pc, pc:GetRebindableInput(), pc:GetWorld():GetFullName()
    if not valid(input) then G.notify("Phaser unavailable: input bindings missing"); return end
    local ok, err = pcall(applyBindings, true)
    if not ok then
        pcall(applyBindings, false)
        error(err)
    end
    P.active, G.state.gun, held = true, true, pc:IsInputKeyDown(left)
    G.notify("Phaser ON")
end

local function npc(actor, pc)
    -- Only an NPC pawn or its directly attached actor is eligible. A wall,
    -- door, trigger, interaction object or the player's own parts never are.
    for _=1,8 do
        if not valid(actor) then return end
        local player = statics:GetPlayerController(actor, 0)
        if not valid(player) or player:GetAddress() ~= pc:GetAddress() then return end
        if actor:IsA("/Script/Engine.Pawn") then
            if actor:GetAddress() == pc.Pawn:GetAddress() or actor:IsPlayerControlled() then return end
            local actorLevel = actor:GetOuter()
            if not valid(actorLevel) or not actorLevel:IsA("/Script/Engine.Level") or not actorLevel.bIsVisible then return end
            return actor
        end
        actor = actor:GetAttachParentActor()
    end
end

local function distanceSquared(a,b)
    return (a.X-b.X)^2 + (a.Y-b.Y)^2 + (a.Z-b.Z)^2
end

local function npcIntersection(actor,start,direction,limit)
    if actor.bHidden then return end
    local mesh = actor:GetComponentByClass(meshClass)
    if not valid(mesh) or not mesh:IsVisible() then return end
    local center,extent = {X=0,Y=0,Z=0},{X=0,Y=0,Z=0}
    system:GetComponentBounds(mesh,center,extent,{})
    if extent.X <= 0 or extent.Y <= 0 or extent.Z <= 0 then return end
    local near,far = 0,limit
    for _, axis in ipairs({"X","Y","Z"}) do
        local low,high = center[axis]-extent[axis],center[axis]+extent[axis]
        if math.abs(direction[axis]) < 0.000001 then
            if start[axis] < low or start[axis] > high then return end
        else
            local a,b = (low-start[axis])/direction[axis],(high-start[axis])/direction[axis]
            near,far = math.max(near,math.min(a,b)),math.min(far,math.max(a,b))
            if near > far then return end
        end
    end
    return near
end

function P.trace(pc)
    local camera = pc.PlayerCameraManager
    local start = camera:GetCameraLocation()
    local forward = mathLib:GetForwardVector(camera:GetCameraRotation())
    local finish = {X=start.X+forward.X*50000,Y=start.Y+forward.Y*50000,Z=start.Z+forward.Z*50000}
    local hit = {}
    local blocked = system:LineTraceSingle(pc.Pawn,start,finish,0,false,{pc.Pawn},0,hit,true,clear,clear,0)
    local actor, point
    if blocked then actor, point = hit.Actor:Get(), hit.ImpactPoint else point = finish end
    -- Resolve the same target for firing and F10, including pawn capsules that
    -- ignore Visibility. Neither route may reach beyond the first obstruction.
    local pawnHit = {}
    if system:LineTraceSingleForObjects(pc.Pawn,start,finish,{2},false,{pc.Pawn},0,
            pawnHit,true,clear,clear,0) and distanceSquared(start,pawnHit.ImpactPoint) <= distanceSquared(start,point)+1 then
        local candidate = npc(pawnHit.Actor:Get(),pc)
        if candidate then actor,point = candidate,pawnHit.ImpactPoint end
    end
    -- Apply the same visible-mesh fallback to every non-player pawn, including
    -- static-mesh and skeletal NPCs whose collision ignores both traces.
    -- Discovery happens only for a shot or an explicit aiming diagnostic.
    local limit = math.sqrt(distanceSquared(start,point))
    for _, pawn in ipairs(FindAllOf("Pawn") or {}) do
        local candidate = npc(pawn,pc)
        if candidate then
            local distance = npcIntersection(candidate,start,forward,limit)
            if distance then
                actor,limit = candidate,distance
                point = {X=start.X+forward.X*distance,Y=start.Y+forward.Y*distance,Z=start.Z+forward.Z*distance}
            end
        end
    end
    return actor, point, start, finish
end

function P.fire()
    if not P.active or held then return end
    if not playable(controller) or controller:GetWorld():GetFullName() ~= level then P.disable(); return end
    held = true
    local actor, point = P.trace(controller)
    local target = npc(actor, controller)
    shot = {point={X=point.X,Y=point.Y,Z=point.Z}, untilTime=system:GetGameTimeInSeconds(controller)+0.12}
    G.state.lastPhaserHit = valid(actor) and actor:GetFullName() or "none"
    if not valid(target) then
        print("[ObserverTools] Phaser hit (not NPC): " .. G.state.lastPhaserHit .. "\n")
        return
    end
    G.state.lastPhaserTarget = target:GetFullName()
    local ai = target:IsA("/Script/Engine.Pawn") and target.Controller or nil
    if valid(ai) and ai:IsA("/Script/AIModule.AIController") then
        if ai:IsA("/Script/Mai.MaiController") then ai:ClearAllActions() end
        local brain = ai.BrainComponent
        if valid(brain) then brain:StopLogic("Phaser") end
        ai:StopMovement()
    end
    target:SetActorEnableCollision(false)
    target:SetActorHiddenInGame(true)
    target:K2_DestroyActor()
    if valid(ai) then ai:K2_DestroyActor() end
    print("[ObserverTools] Phaser: " .. G.state.lastPhaserTarget .. "\n")
end

local function run(action)
    local ok, err = pcall(action)
    if not ok then
        pcall(P.disable)
        G.state.phaserError = tostring(err)
        G.notify("Phaser error: see diagnostics")
        print("[ObserverTools] Phaser error: " .. tostring(err) .. "\n")
    end
end

function P.tick()
    -- Poll on the game thread. The UE4SS key callback crashed in
    -- ExecuteInGameThread's Lua argument handling before P.fire ran.
    local pc = P.active and controller or UE.GetPlayerController()
    if not valid(pc) then
        toggleHeld = false
        if P.active then run(P.disable) end
        return
    end
    local toggleDown = pc:IsInputKeyDown(toggleKey)
    local togglePressed = toggleDown and not toggleHeld
    toggleHeld = toggleDown
    if togglePressed then run(P.toggle) end
    if not P.active then return end
    if not playable(controller) or controller:GetWorld():GetFullName() ~= level then run(P.disable); return end
    if controller:IsInputKeyDown(left) then
        if not held then run(P.fire) end
    else
        held = false
    end
end

function P.draw(hud,width,height)
    P.tick()
    if not P.active then return end
    local x,y = width/2,height/2
    hud:DrawLine(x-7,y,x+7,y,color,1.5)
    hud:DrawLine(x,y-7,x,y+7,color,1.5)
    if not shot then return end
    if system:GetGameTimeInSeconds(controller) > shot.untilTime then shot = nil; return end
    local screen = {X=0,Y=0}
    if controller:ProjectWorldLocationToScreen(shot.point,screen,false) then
        hud:DrawLine(width*0.65,height*0.85,screen.X,screen.Y,color,3)
    end
end

if not G.phaser then
RegisterHook("/Script/TheObserver.TheObserverGameMode:ShowInGameMenu", function() P.disable() end)
RegisterLoadMapPreHook(function() P.disable() end)
-- External input changes must not leave the gun armed with normal clicks live.
RegisterHook("/Script/InputRebinding.RebindableInput:Apply", function()
    if P.active and not applying then P.disable() end
end)
end
G.state.gun = false
return P
end
