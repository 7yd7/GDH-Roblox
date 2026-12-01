local U = nil
local F = nil
local function load()
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
    local import = genv.Import
    U = import and import("Dash World/Features/DWUtil.luau") or U
    F = import and import("Dash World/Features/DWFactory.luau") or F
end
load()

local Noclip = {}

function Noclip.Setup(window)
    if not F then
        return
    end
    local saved = setmetatable({}, { __mode = "k" })
    local function apply(level, value)
        if type(level) ~= "table" or type(level.setIgnoreDamage) ~= "function" then
            return
        end
        if saved[level] == nil then
            saved[level] = level.ignoreDamage
        end
        pcall(function()
            level:setIgnoreDamage(value)
        end)
    end
    F.Toggle(window, {
        Name = "Noclip",
        Default = false,
        Cheating = true,
        Description = "The level's own damage gate is kept open and hazard deaths are rejected",
        OnEnable = function()
            return {
                function()
                    for level, value in pairs(saved) do
                        apply(level, value)
                    end
                    table.clear(saved)
                end,
                F.HookLevel("setIgnoreDamage", "dw_noclip_ignore", function(original, level)
                    return original(level, true)
                end),
                F.HookLevel("didPlayerDie", "dw_noclip_die", function()
                    return false
                end),
                F.HookLevel("died", "dw_noclip_died", function()
                    return U.BLOCK
                end),
                F.HookPlayer("StartDisappearing", "dw_noclip_blink_start", function()
                    return U.BLOCK
                end),
                F.HookPlayer("TickDisappearing", "dw_noclip_blink_tick", function()
                    return U.BLOCK
                end),
                F.OnLevel(function(level)
                    apply(level, true)
                end),
            }
        end,
    })
end

return Noclip
