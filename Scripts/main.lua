local scriptDir = debug.getinfo(1, "S").source:sub(2):gsub("[/\\]main.lua$", "")
_G.ObserverSafety = assert(loadfile(scriptDir .. "/safety.lua"))()(scriptDir:gsub("[/\\]Scripts$", ""))
local D = assert(loadfile(scriptDir .. "/diagnostics.lua"))()
local G
local function gameplay()
    if G then return G end
    local path = scriptDir .. "/gameplay.lua"
    local f = io.open(path, "r")
    if not f then return nil end
    f:close()
    G = assert(loadfile(path))()(D)
    return G
end
local function run(fn)
    ExecuteInGameThread(function()
        local ok, err = pcall(fn)
        if not ok then print("[ObserverTools] ERROR: " .. tostring(err) .. "\n") end
    end)
end
RegisterKeyBind(Key.F10, function()
    run(function()
        _G.ObserverSafety.reset()
        D = assert(loadfile(scriptDir .. "/diagnostics.lua"))()
        D.schema()
        local g = gameplay()
        if g then g.diagnostics() end
    end)
end)
RegisterKeyBind(Key.F5, function()
    run(function() local g = gameplay(); if g then g.save() end end)
end)
RegisterKeyBind(Key.X, function()
    run(function() local g = gameplay(); if g then g.toggleXray() end end)
end)
run(function()
    _G.ObserverSafety.ensureDisplay()
    gameplay()
end)
print("[ObserverTools] Hotkeys loaded.\n")
