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

local StopTriggersOnDeath = {}

function StopTriggersOnDeath.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Stop Triggers On Death",
        Default = false,
        Description = "The trigger manager is reset as soon as the death gate reports a death",
        Cheating = false,
        OnEnable = function()
            return F.HookLevel("didPlayerDie", "dw_stoptriggers_death", function(original, level, ...)
                local died = original(level, ...)
                if died then
                    U.Safe(function()
                        local manager = level.TriggerManager
                        if type(manager) == "table" and type(manager.Reset) == "function" then
                            manager:Reset()
                        end
                        if type(manager) == "table" and type(manager.runningTriggers) == "table" then
                            table.clear(manager.runningTriggers)
                        end
                    end)
                end
                return died
            end)
        end,
    })
end

return StopTriggersOnDeath
