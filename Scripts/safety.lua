return function(root)
local R = {errors = {}, reported = {}, displayPending = false, displayReady = false}
function R.report(feature, err)
    if R.reported[feature] == tostring(err) then return end
    R.reported[feature] = tostring(err)
    local message = "[ObserverTools] " .. feature .. ": " .. tostring(err)
    print(message .. "\n")
    local f = io.open(root .. "/Diagnostics/runtime-error.txt", "w")
    if f then f:write(os.date("%Y-%m-%dT%H:%M:%S%z"), "\n", message, "\n"); f:close() end
end
function R.run(feature, fn, ...)
    if R.errors[feature] then return false end
    local ok, result = pcall(fn, ...)
    if not ok then
        R.errors[feature] = tostring(result)
        pcall(R.report, feature, result)
    end
    return ok, result
end
function R.reset()
    R.errors = {}
end
R.run("Crash capture", function()
    local init, err = package.loadlib(root .. "/ObserverRecovery.dll", "ObserverRecoveryInit")
    assert(init, err)
    init()
    local f = assert(io.open(root .. "/Diagnostics/recovery-status.txt", "r"))
    local status = f:read("*a"); f:close()
    assert(status == "ready", status)
end)
function R.ensureDisplay()
    if R.displayReady or R.displayPending or R.errors["Display safety"] then return end
    R.displayPending = true
    -- Apply outside the HUD callback, on the next engine tick. This guards the
    -- known exclusive-fullscreen DXGI failure on every installation, not just
    -- the development machine. Engine settings retain resolution and quality.
    ExecuteInGameThread(function()
        R.run("Display safety", function()
            local library = StaticFindObject("/Script/Engine.Default__GameUserSettings")
            assert(library and library:IsValid(), "GameUserSettings unavailable")
            local settings = library:GetGameUserSettings()
            if not settings or not settings:IsValid() then return end
            if settings:GetFullscreenMode() == 0 then
                settings:SetFullscreenMode(1)
                settings:ApplyResolutionSettings(false)
                settings:ConfirmVideoMode()
                settings:SaveSettings()
                print("[ObserverTools] Borderless display safety applied\n")
            end
            R.displayReady = true
            local pending = io.open(root .. "/Diagnostics/recovery.pending", "r")
            if pending then
                local action = pending:read("*a"); pending:close()
                if action == "borderless\n" then os.remove(root .. "/Diagnostics/recovery.pending") end
            end
        end)
        R.displayPending = false
    end)
end
return R
end
