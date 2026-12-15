return function(G)
local C = G.chunks or {}
if C.reset then C.reset() end
local valid = function(o) return o and o:IsValid() end
local statics = StaticFindObject("/Script/Engine.Default__GameplayStatics")
local keys, held = {}, {}
for _, name in ipairs({"Tilde", "LeftShift", "RightShift", "Up", "Down", "Left", "Right",
        "PageUp", "PageDown", "Home", "End", "Enter", "Escape", "BackSpace", "MouseWheelAxis",
        "Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine",
        "NumPadZero", "NumPadOne", "NumPadTwo", "NumPadThree", "NumPadFour", "NumPadFive",
        "NumPadSix", "NumPadSeven", "NumPadEight", "NumPadNine"}) do
    keys[name] = {KeyName=FName(name)}
end
local digits = {"Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"}
local controller, pawn, manager, world
local toggleHeld, lastTick, refreshAt = false, nil, 0
C.open, C.entries, C.selected, C.top, C.rows = false, {}, 1, 1, 12
C.number, C.typing, C.status = "", false, nil
C.pending, C.current = nil, nil

local function release(request)
    if request and request.owned and valid(request.manager) then
        request.manager:UnloadLevelByKey(request.batch, 0, false)
        request.owned = false
    end
end
local function cancel()
    local pending = C.pending
    C.pending = nil
    release(pending)
end
function C.release()
    cancel()
    local current = C.current
    C.current = nil
    release(current)
end
function C.close()
    cancel()
    if C.open then
        C.open = false
        if valid(pawn) and valid(controller) then pawn:EnableInput(controller) end
        if valid(controller) then controller:EnableInput(controller) end
    end
    C.status = nil
end
function C.reset()
    -- Input restoration must also run if releasing a streaming request fails.
    local ok, err = pcall(C.release)
    C.close()
    controller, pawn, manager, world = nil, nil, nil, nil
    C.entries, held, lastTick = {}, {}, nil
    if not ok then error(err) end
end
local function select(index)
    if #C.entries == 0 then return end
    C.selected = math.max(1, math.min(#C.entries, index))
    C.top = math.max(1, math.min(C.top, C.selected))
    if C.selected >= C.top + C.rows then C.top = C.selected - C.rows + 1 end
    C.number, C.typing = tostring(C.entries[C.selected].id), false
    C.status = nil
    refreshAt = 0
end
local function open(pc)
    local catalog = StaticFindObject("/Game/TheObserver/Blueprints/LevelsStreaming/ObserverSpawnPointsDataAsset.ObserverSpawnPointsDataAsset")
    assert(valid(catalog), "Chunk destination catalog unavailable")
    local streamer = pc.Pawn.ZoneBasedLevelStreamer
    assert(valid(streamer) and valid(streamer._LevelStreamingManager), "Chunk loader unavailable")
    controller, pawn, manager, world = pc, pc.Pawn, streamer._LevelStreamingManager, pc:GetWorld():GetAddress()
    C.entries = {}
    catalog.Values:ForEach(function(_, entry)
        local value = entry:get()
        C.entries[#C.entries+1] = {id=value.Key, name=value.Name:ToString(), batch=value.BatchKey}
    end)
    table.sort(C.entries, function(a,b) return a.name:lower() < b.name:lower() end)
    assert(#C.entries > 0, "No chunk destinations available")
    C.open = true
    pawn:DisableInput(pc)
    pc:DisableInput(pc)
    held = {}
    for name, key in pairs(keys) do held[name] = pc:IsInputKeyDown(key) end
    select(C.selected)
end
local function start()
    if C.pending then return end
    local id = tonumber(C.number)
    local row
    for i, entry in ipairs(C.entries) do
        if entry.id == id then row = entry; select(i); break end
    end
    if not row then C.status = "Unknown destination ID"; return end
    local alreadyOwned = C.current and C.current.batch == row.batch
    C.pending = {id=row.id, name=row.name, batch=row.batch, manager=manager,
        owned=not alreadyOwned, deadline=statics:GetRealTimeSeconds(controller)+30}
    C.status = "Loading " .. row.name
    if not alreadyOwned then
        -- Acquire exactly one native batch reference, including its related levels.
        manager:LoadLevels({{Value=row.batch}}, true, false)
    else
        manager:MakeLevelVisible(row.batch, true, 0)
    end
end
local function finishLoading()
    local pending = C.pending
    if not pending then return end
    if statics:GetRealTimeSeconds(controller) > pending.deadline then
        cancel()
        C.status = "Chunk load timed out"
        return
    end
    if not manager:IsLevelVisibleByKey(pending.batch) then return end
    local spawn = manager:GetSpawnPointByKey(pending.id)
    if not valid(spawn) then return end
    local location, rotation = spawn:K2_GetActorLocation(), spawn:K2_GetActorRotation()
    local point = {X=location.X, Y=location.Y, Z=location.Z}
    local facing = {Pitch=rotation.Pitch, Yaw=rotation.Yaw, Roll=rotation.Roll}
    -- Move the existing player only; do not fire quest/spawn activation events.
    assert(G.enableNoclip(), "Noclip unavailable")
    assert(pawn:K2_SetActorLocation(point, false, {}, true), "Teleport failed")
    controller:SetControlRotation(facing)
    local previous = C.current
    if previous and previous.batch == pending.batch then
        pending.owned, previous.owned = previous.owned, false
    end
    -- Keep the destination's floor collision loaded even after noclip or cheats turn off.
    C.current, C.pending = pending, nil
    release(previous)
    C.close()
    G.notify("Teleported: " .. pending.name .. " / noclip ON")
end
local function pressed(pc, name)
    local down = pc:IsInputKeyDown(keys[name])
    local edge = down and not held[name]
    held[name] = down
    return edge
end
function C.tick(pc, gm)
    if controller and (not valid(controller) or not valid(pawn) or not valid(manager) or
            pc:GetAddress() ~= controller:GetAddress() or not valid(pc.Pawn) or
            pc.Pawn:GetAddress() ~= pawn:GetAddress() or pc:GetWorld():GetAddress() ~= world) then C.reset() end
    local down = pc:IsInputKeyDown(keys.Tilde)
    local toggle = down and not toggleHeld and not pc:IsInputKeyDown(keys.LeftShift) and
        not pc:IsInputKeyDown(keys.RightShift)
    toggleHeld = down
    local playable = G.state.cheats and gm:IsGameForeground() and not gm:IsGameMenuShown() and
        not gm:GetIsDreameaterLoading() and not pc._IsInCutscene and not pc._IsInDialog and
        not pc._IsInvestigatingObject and valid(pc.Pawn)
    if not playable then
        if C.open then C.close() end
        return
    end
    if toggle then
        if C.open then C.close() else open(pc) end
        return
    end
    if not C.open then return end
    local now = statics:GetRealTimeSeconds(pc)
    if now == lastTick then return end
    lastTick = now
    if pressed(pc, "Escape") then C.close(); return end
    if not C.pending then
        local up, left = pressed(pc, "Up"), pressed(pc, "Left")
        local downArrow, right = pressed(pc, "Down"), pressed(pc, "Right")
        if up or left then select(C.selected-1) end
        if downArrow or right then select(C.selected+1) end
        if pressed(pc, "PageUp") then select(C.selected-C.rows) end
        if pressed(pc, "PageDown") then select(C.selected+C.rows) end
        if pressed(pc, "Home") then select(1) end
        if pressed(pc, "End") then select(#C.entries) end
        local wheel = pc:GetInputAnalogKeyState(keys.MouseWheelAxis)
        if wheel ~= 0 then select(C.selected + (wheel > 0 and -1 or 1)) end
        for i, name in ipairs(digits) do
            local number, numpad = pressed(pc, name), pressed(pc, "NumPad" .. name)
            if number or numpad then
                if not C.typing then C.number = "" end
                C.typing = true
                if #C.number < 6 then C.number = C.number .. tostring(i-1) end
            end
        end
        if pressed(pc, "BackSpace") then C.number, C.typing = C.number:sub(1,-2), true end
        if pressed(pc, "Enter") then start() end
    end
    finishLoading()
    if C.open and now >= refreshAt then
        for i=C.top,math.min(#C.entries,C.top+C.rows-1) do
            local row = C.entries[i]
            row.visible = manager:IsLevelVisibleByKey(row.batch)
        end
        refreshAt = now + 0.5
    end
end
function C.draw(hud, width, height)
    if not C.open then return end
    local panelWidth = math.min(900, width-64)
    C.rows = math.max(1, math.min(16, math.floor((height-220)/28)))
    if C.selected >= C.top+C.rows then C.top = C.selected-C.rows+1 end
    local panelHeight = C.rows*28+160
    local x,y = (width-panelWidth)/2, math.max(16,(height-panelHeight)/2)
    local white, muted = {R=0.92,G=0.94,B=0.97,A=1}, {R=0.55,G=0.62,B=0.7,A=1}
    hud:DrawRect({R=0.018,G=0.023,B=0.03,A=0.98},x,y,panelWidth,panelHeight)
    hud:DrawText("CHUNK TELEPORT",white,x+20,y+14,nil,1.3,false)
    hud:DrawText("ID     Destination",muted,x+20,y+48,nil,1,false)
    hud:DrawText("Chunk / State",muted,x+panelWidth-172,y+48,nil,1,false)
    for i=C.top,math.min(#C.entries,C.top+C.rows-1) do
        local row = C.entries[i]
        local rowY = y+72+(i-C.top)*28
        if i == C.selected then hud:DrawRect({R=0.06,G=0.18,B=0.28,A=1},x+10,rowY-2,panelWidth-20,27) end
        hud:DrawText(string.format("%3d    %s",row.id,row.name),white,x+20,rowY,nil,1,false)
        local state = C.pending and C.pending.batch == row.batch and "Loading" or row.visible and "Loaded" or "Unloaded"
        hud:DrawText(tostring(row.batch) .. " / " .. state,muted,x+panelWidth-172,rowY,nil,1,false)
    end
    local bottom = y+72+C.rows*28
    hud:DrawText("Destination ID: " .. C.number .. (C.typing and "_" or ""),white,x+20,bottom+4,nil,1,false)
    hud:DrawText("Enter: Load + teleport",white,x+panelWidth-240,bottom+4,nil,1,false)
    hud:DrawText(C.status or "Arrows / Wheel: Select    PgUp / PgDn: Page    ` / Esc: Close",
        C.status and white or muted,x+20,bottom+34,nil,1,false)
end
if not G.state.chunkMapHookInstalled then
    RegisterLoadMapPreHook(function()
        if G.chunks then G.chunks.reset() end
    end)
    G.state.chunkMapHookInstalled = true
end
return C
end
