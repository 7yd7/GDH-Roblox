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
    F.Toggle(window, {
        Name = "Auto Safe Mode",
        Default = false,
        Cheating = false,
        Description = "Attempt and completion traffic is answered locally before every level starts",

        OnEnable = function()
            local begin = function()
                return { ok = true }
            end
            local attempt = function()
                return { ok = true, body = {} }
            end
            local finish = function()
                return { ok = true, body = { result = {} } }
            end
            local responses = {
                LevelBegin = begin,
                LevelAttempt = attempt,
                LevelEnd = finish,
            }
            return F.HookNetwork("dw_autosafe_network", function(original, self, method, ...)
                local response = responses[method]
                if type(response) == "function" then
                    return response()
                end
                return original(self, method, ...)
            end)
        end,
    })
end

return AutoSafeMode
