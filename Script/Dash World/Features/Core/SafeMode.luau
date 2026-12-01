local F = nil
local function load()
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
    local import = genv.Import
    F = import and import("Dash World/Features/DWFactory.luau") or F
end
load()

local SafeMode = {}

function SafeMode.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Safe Mode",
        Default = false,
        Description = "Attempts, completions and rewards are never submitted to the server",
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
            return F.HookNetwork("dw_safe_network", function(original, self, method, ...)
                local response = responses[method]
                if type(response) == "function" then
                    return response()
                end
                return original(self, method, ...)
            end)
        end,
    })
end

return SafeMode
