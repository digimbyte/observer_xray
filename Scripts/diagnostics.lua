local D = {}
local UE = require("UEHelpers")
local root = debug.getinfo(1, "S").source:sub(2):gsub("[/\\]Scripts[/\\]diagnostics.lua$", "")
D.root = root
local sequence = 0
function D.path(kind, extension)
    repeat
        sequence = sequence + 1
        local path = root .. "/Diagnostics/" .. kind .. "_" .. os.date("%Y-%m-%d_%H-%M-%S") .. string.format("_%04d", sequence) .. extension
        local exists = io.open(path, "rb")
        if not exists then return path end
        exists:close()
    until false
end

function D.schema()
    local mod = rawget(_G, "ObserverTools")
    if mod then
        local source = assert(io.open(root .. "/Scripts/gameplay.lua", "r"))
        local text = source:read("*a")
        source:close()
        local phaserSource = assert(io.open(root .. "/Scripts/phaser.lua", "r"))
        local phaserText = phaserSource:read("*a")
        phaserSource:close()
        local chunksSource = assert(io.open(root .. "/Scripts/chunks.lua", "r"))
        local chunksText = chunksSource:read("*a")
        chunksSource:close()
        local mapSource = assert(io.open(root .. "/Scripts/minimap.lua", "r"))
        local mapText = mapSource:read("*a")
        mapSource:close()
        if text ~= rawget(_G, "ObserverToolsSource") or phaserText ~= rawget(_G, "ObserverPhaserSource") or
                chunksText ~= rawget(_G, "ObserverChunksSource") or
                mapText ~= rawget(_G, "ObserverMinimapSource") then
            assert(load(text, "@" .. root .. "/Scripts/gameplay.lua"))()(D)
            _G.ObserverPhaserSource = phaserText
            _G.ObserverChunksSource = chunksText
            _G.ObserverMinimapSource = mapText
        end
    end
    local path = root .. "/Diagnostics/diagnostics.txt"
    local f = assert(io.open(path, "w"))
    f:write("ObserverTools diagnostics\n", os.date("%Y-%m-%dT%H:%M:%S%z"), "\n")
    local function property(p)
        local line = p:GetFullName()
        f:write("  ", line, "\n")
        if line:find("/Script/InputRebinding.", 1, true) then
            if p:IsA(PropertyTypes.ArrayProperty) then p = p:GetInner() end
            if p:IsA(PropertyTypes.StructProperty) then
                f:write("    TYPE ", p:GetStruct():GetFullName(), "\n")
            end
        end
    end
    local ok, err = pcall(function()
        local pc = UE.GetPlayerController()
        local mod = rawget(_G, "ObserverTools")
        local globals = StaticFindObject("/Game/TheObserver/Blueprints/GameplayGlobals/GameplayGlobalsTable.GameplayGlobalsTable")
        if globals and globals:IsValid() then
            local names = {}
            StaticFindObject("/Script/Engine.Default__DataTableFunctionLibrary"):GetDataTableRowNames(globals, names)
            f:write("\nGAMEPLAY GLOBAL KEYS\n")
            for _, name in ipairs(names) do
                f:write("  ", name:get():ToString(), "\n")
            end
        end
        if pc and pc:IsValid() and pc.Pawn:IsValid() and
                pc.Pawn:IsA("/Script/InteractionsModule.InteractionsCharacter") then
            local trigger = pc.Pawn.LastVisualTriggerComp
            local active = pc.Pawn._ActiveMinigame
            if active and active:IsValid() and active:GetFullName():find("CarInvestigation", 1, true) then
                trigger = active.ObjectInvestigationVisualTrigger
            end
            if trigger and trigger:IsValid() and (trigger:GetFullName():find("BodyInvest", 1, true) or
                    trigger:GetFullName():find("CarInvestigation", 1, true)) then
                if trigger:GetFullName():find("CarInvestigation", 1, true) then
                    local item = trigger:GetOwner().InteractionItem
                    if item and item:IsValid() then
                        local mesh = item:GetRootMesh()
                        f:write("\nRC ITEM id=", item:GetItemId():ToString(), " analyzed=", tostring(item._Analized),
                            " root=", mesh and mesh:IsValid() and mesh:GetFullName() or "none", "\n")
                        if mesh and mesh:IsValid() and mesh:IsA("/Script/Engine.StaticMeshComponent") and mesh.StaticMesh:IsValid() then
                            f:write("RC MESH ", mesh.StaticMesh:GetFullName(), "\n")
                        end
                    end
                end
                for _, object in ipairs({trigger, trigger:GetOwner()}) do
                    if object:IsValid() then
                        f:write("\nINTERACTION STATE ", object:GetFullName(), "\n")
                        local c = object:GetClass()
                        while c:IsValid() and not c:GetFullName():find("/Script/Engine.", 1, true) do
                            f:write("  ", c:GetFullName(), "\n")
                            c:ForEachProperty(function(p)
                                local key = p:GetFName():ToString()
                                local success, value = pcall(function()
                                    local v = object[key]
                                    if p:IsA(PropertyTypes.ObjectProperty) then return v:GetFullName() end
                                    if p:IsA(PropertyTypes.StrProperty) or p:IsA(PropertyTypes.NameProperty) or
                                            p:IsA(PropertyTypes.TextProperty) then return v:ToString() end
                                    return tostring(v)
                                end)
                                if success then f:write("  ", key, "=", tostring(value), "\n") end
                            end)
                            c:ForEachFunction(function(fn)
                                f:write(" ", fn:GetFullName(), "\n")
                                fn:ForEachProperty(property)
                            end)
                            c = c:GetSuperStruct()
                        end
                    end
                end
            end
        end
        if pc and pc:IsValid() and mod and mod.phaser then
            local actor = mod.phaser.trace(pc)
            f:write("\nAIM ", actor and actor:IsValid() and actor:GetFullName() or "none", "\n")
            if actor and actor:IsValid() then
                if actor:IsA("/Game/TheObserver/environment/architecture/door/o_door_lock_01/DoorPanelSetParent.DoorPanelSetParent_C") then
                    f:write("DOOR panelActive=", tostring(actor["IsPanelActive?"]), "\n")
                    local trigger = actor.visualTrigger
                    if trigger and trigger:IsValid() then
                        f:write("DOOR triggerActive=", tostring(trigger.isVTActive), "\n")
                    end
                end
                if actor:IsA("/Game/TheObserver/Blueprints/Locks/DoorUnlockMinigame_BP.DoorUnlockMinigame_BP_C") then
                    f:write("KEYPAD code=", actor.DoorCode:ToString(), " ongoing=", tostring(actor._Ongoing),
                        " background=", tostring(actor._BackgroundGame), " initialized=", tostring(actor.Initialized), "\n")
                    local widget = actor.Widget
                    if widget and widget:IsValid() then
                        f:write("KEYPAD WIDGET ", widget:GetFullName(), " visible=", tostring(widget:IsVisible()), "\n")
                    end
                end
                local c = actor:GetClass()
                if actor:GetFullName():find("door_fence_01_C", 1, true) then
                    for _, component in ipairs({actor.PhysicalDoor, actor.DoorTrigger}) do
                        if component and component:IsValid() then
                            local componentClass = component:GetClass()
                            while componentClass:IsValid() and not componentClass:GetFullName():find("/Script/Engine.", 1, true) do
                                f:write("\nDOOR COMPONENT ", componentClass:GetFullName(), "\n")
                                componentClass:ForEachProperty(property)
                                componentClass:ForEachFunction(function(fn)
                                    f:write(" ", fn:GetFullName(), "\n")
                                    fn:ForEachProperty(property)
                                end)
                                componentClass = componentClass:GetSuperStruct()
                            end
                        end
                    end
                end
                while c:IsValid() and not c:GetFullName():find("/Script/Engine.", 1, true) do
                    f:write("  ", c:GetFullName(), "\n")
                    c:ForEachProperty(property)
                    c = c:GetSuperStruct()
                end
            end
            -- Include nearby NPCs even when their meshes ignore the aiming
            -- trace, so a wall hit does not conceal the actual target's class.
            local camera = pc.PlayerCameraManager:GetCameraLocation()
            local statics = StaticFindObject("/Script/Engine.Default__GameplayStatics")
            for _, pawn in ipairs(FindAllOf("Pawn") or {}) do
                local player = pawn:IsValid() and statics:GetPlayerController(pawn, 0) or nil
                if player and player:IsValid() and player:GetAddress() == pc:GetAddress() then
                    local p = pawn:K2_GetActorLocation()
                    local d2 = (p.X-camera.X)^2+(p.Y-camera.Y)^2+(p.Z-camera.Z)^2
                    if d2 <= 1000^2 then
                        f:write("\nNEARBY NPC ", pawn:GetFullName(), "\n")
                        f:write("  collision=", tostring(pawn:GetActorEnableCollision()), " hidden=", tostring(pawn.bHidden), "\n")
                        local c = pawn:GetClass()
                        while c:IsValid() and not c:GetFullName():find("/Script/Engine.", 1, true) do
                            f:write("  ", c:GetFullName(), "\n")
                            c:ForEachProperty(property)
                            c = c:GetSuperStruct()
                        end
                    end
                end
            end
        end
        for _, catalog in ipairs(FindAllOf("EnumedNameListDataAsset") or {}) do
            f:write("\nCHUNK CATALOG ", catalog:GetFullName(), "\n")
            catalog.Values:ForEach(function(_, entry)
                local value = entry:get()
                f:write("  key=", value.Key, " name=", value.Value:ToString(), "\n")
            end)
        end
        for _, catalog in ipairs(FindAllOf("SpawnPointDataAsset") or {}) do
            f:write("\nSPAWN CATALOG ", catalog:GetFullName(), "\n")
            catalog.Values:ForEach(function(_, entry)
                local value = entry:get()
                f:write("  key=", value.Key, " name=", value.Name:ToString(), " batch=", value.BatchKey, "\n")
            end)
        end
        ForEachUObject(function(o)
            local name = o:GetFullName()
            if o:IsA("/Script/CoreUObject.Enum") and (name:find("/Script/TheObserver.", 1, true) or name:find("ItemType") or name:find("Objective") or name:find("Quest")) then
                f:write("\n", name, "\n")
                o:ForEachName(function(n, v) f:write("  ", n:ToString(), "=", tostring(v), "\n") end)
            end
            if (o:IsAnyClass() or o:IsA("/Script/CoreUObject.ScriptStruct")) and
                (name:find("/Script/TheObserver.", 1, true) or name:find("/Script/Bloober", 1, true) or
                name:find("PostProcessing", 1, true) or
                name:find("LevelStreaming", 1, true) or name:find("LevelsStreamer", 1, true) or
                name:find("LevelPack", 1, true) or name:find("LevelInfo", 1, true) or
                name:find("LevelsInfoDebug", 1, true) or name:find("SpawnPoint", 1, true) or
                name:find("/Script/InputRebinding.", 1, true) or name:find("/Script/Mai.", 1, true) or
                name == "Class /Script/Dialog.DialogFunctions" or name == "Class /Script/Dialog.DialogManager" or
                name:find("/Script/Camera.", 1, true) or name == "Class /Script/Engine.InputSettings" or
                (name:find("/Script/", 1, true) and (name:find("Objective") or name:find("Quest") or name:find("ItemVisibleInVisions") or name:find("InteractionItemComponent") or name:find("ScanItemComponent") or name:find("PatientCard") or name:find("ObjectAnalysis") or name:find("Collectible") or name:find("VisualTrigger") or name:find("RaycastDetector") or name:find("PhysicalObjectGrab"))) or
                name:find("/Script/Save", 1, true) or
                (name:find("/Script/", 1, true) and (name:find("PhysicalDoor", 1, true) or name:find("DoorTrigger", 1, true))) or
                (name:find("/Game/", 1, true) and (name:lower():find("save") or name:find("PickablePills", 1, true) or
                    name:find("/Blueprints/MemoryShards/Rose.", 1, true) or name:find("NanophagePatientCard", 1, true)))) then
                f:write("\n", name, "\n")
                if o:IsAnyClass() then f:write("  SUPER ", o:GetSuperStruct():GetFullName(), "\n") end
                o:ForEachProperty(property)
                if o:IsAnyClass() then o:ForEachFunction(function(fn)
                    f:write(" ", fn:GetFullName(), "\n")
                    fn:ForEachProperty(property)
                end) end
            end
        end)
        for _, class in ipairs({"CustomPostProcessingComponent", "SanityVisualizerComponent", "SanityCounterComponent", "ObserverSaveManager", "TheObserverSaveManager", "TheObserverGameInstance", "TheObserverGameMode", "ObserverLevelsStreamer_C", "ZoneBasedLevelStreamerComponent", "DreameaterMinigame", "ItemVisibleInVisionsComponent", "VarObjectiveData", "Quest", "TheObserverHUD", "Rose_C"}) do
            for _, o in ipairs(FindAllOf(class) or {}) do
                f:write("\nINSTANCE ", o:GetFullName(), "\n")
                local c = o:GetClass()
                while c:IsValid() and not c:GetFullName():find("/Script/Engine.", 1, true) do
                    c:ForEachProperty(function(p)
                        local key = p:GetFName():ToString()
                        local success, value = pcall(function()
                            local v = o[key]
                            if p:IsA(PropertyTypes.ObjectProperty) then return v:GetFullName() end
                            if p:IsA(PropertyTypes.StrProperty) or p:IsA(PropertyTypes.NameProperty) or p:IsA(PropertyTypes.TextProperty) then return v:ToString() end
                            return tostring(v)
                        end)
                        if success then f:write("  ", key, "=", tostring(value), "\n") end
                    end)
                    c = c:GetSuperStruct()
                end
            end
        end
    end)
    if not ok then f:write("\nERROR: ", tostring(err), "\n") end
    f:close()
    print("[ObserverTools] Diagnostics: " .. path .. "\n")
end

function D.snapshot(state)
    local controller = UE.GetPlayerController()
    if controller and controller:IsValid() and controller:IsInputKeyDown({KeyName=FName("F11")}) then return end
    if state then
        if state.snapshotFrame == state.drawCalls then return end
        state.snapshotFrame = state.drawCalls
    end
    local path = D.path("snapshot", ".txt")
    local f = assert(io.open(path, "w"))
    f:write("ObserverTools snapshot\n", os.date("%Y-%m-%dT%H:%M:%S%z"), "\n")
    if state then
        for k, v in pairs(state) do
            if type(v) ~= "table" then f:write(k, "=", tostring(v), "\n") end
        end
    end
    local pc = UE.GetPlayerController()
    local ok, err = pcall(function()
        if pc and pc:IsValid() then
            f:write("controller=", pc:GetFullName(), "\nworld=", pc:GetWorld():GetFullName(), "\n")
            local pawn = pc.Pawn
            if pawn and pawn:IsValid() then
                local p = pawn:K2_GetActorLocation()
                local r = pc:GetControlRotation()
                f:write(string.format("player=%s\nposition=%.3f,%.3f,%.3f\nrotation=%.3f,%.3f,%.3f\n",
                    pawn:GetFullName(), p.X, p.Y, p.Z, r.Pitch, r.Yaw, r.Roll))
            end
            local hud = pc:GetHUD()
            if hud and hud:IsValid() then f:write("hud=", hud:GetFullName(), "\n") end
            local system = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
            system:ExecuteConsoleCommand(pc, 'Shot SHOWUI filename="' .. path:gsub("%.txt$", ".png") .. '"', pc)
        end
    end)
    if not ok then f:write("ERROR=", tostring(err), "\n") end
    f:close()
    print("[ObserverTools] Snapshot: " .. path .. "\n")
    local mod = rawget(_G, "ObserverTools")
    if mod then mod.notify(ok and "Debug snapshot saved" or "Snapshot failed: see diagnostics") end
end
return D
