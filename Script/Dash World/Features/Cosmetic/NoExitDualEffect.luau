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

local NoExitDualEffect = {}

function NoExitDualEffect.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Exit Dual Effect",
        Default = false,
        Description = "The second player is removed without the dual exit burst",
        Cheating = false,
        OnEnable = function()
            return F.HookLevel("disableDual", "dw_noexitdual", function(original, level, disappearing)
                return original(level, false)
            end)
        end,
    })
end

return NoExitDualEffect
