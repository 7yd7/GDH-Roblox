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

local NoRespawnBlink = {}

function NoRespawnBlink.Setup(window)
    F.Toggle(window, {
        Name = "No Respawn Blink",
        Default = false,
        Description = "The player's disappearance state machine is never advanced",
        OnEnable = function()
            return {
                F.HookPlayer("StartDisappearing", "dw_noblink_start", function()
                    return U.BLOCK
                end),
                F.HookPlayer("TickDisappearing", "dw_noblink_tick", function()
                    return U.BLOCK
                end),
            }
        end,
    })
end

return NoRespawnBlink
