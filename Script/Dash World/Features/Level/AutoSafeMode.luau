local genv = (typeof(getgenv) == "function" and getgenv())
    or (typeof(_G) == "table" and _G)
    or (typeof(shared) == "table" and shared)
    or {}
local import = genv.Import
local Boot = import and import("Dash World/Features/DWBoot.luau") or nil
local U = nil
local F = nil
if Boot then
    U, F = Boot.Get()
end

local AutoSafeMode = {}

function AutoSafeMode.Setup(window)
    if not F then
        return
    end

    local function safeModeSession(): any
        local sessions = genv.GDH_DW_TOGGLE_SESSIONS
        local session = type(sessions) == "table" and sessions["Safe Mode"] or nil
        if type(session) == "table"
            and type(session.Set) == "function"
            and type(session.IsEnabled) == "function"
        then
            return session
        end
        return nil
    end

    local function step()
        local session = safeModeSession()
        if session == nil then
            return
        end
        local isRed = genv.GDH_CHEAT_INDICATOR_RED == true
        local okActive, isActive = pcall(session.IsEnabled)
        if not okActive then
            return
        end
        if (isActive == true) ~= isRed then
            pcall(session.Set, isRed)
        end
    end

    F.Toggle(window, {
        Name = "Auto Safe Mode",
        Default = false,
        Cheating = false,
        OnEnable = function()
            step()
            return F.Heartbeat(step, 0.1)
        end,
    })
end

return AutoSafeMode
