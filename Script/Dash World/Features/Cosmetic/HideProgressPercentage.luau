local genv = (typeof(getgenv) == "function" and getgenv())
    or (typeof(_G) == "table" and _G)
    or (typeof(shared) == "table" and shared)
    or {}
local import = genv.Import
local Boot = import and import("Dash World/Features/DWBoot.luau") or nil
local Util = import and import("Dash World/Features/Cosmetic/Util.luau") or nil
local U = nil
local F = nil
if Boot then
    U, F = Boot.Get()
end

local HideProgressPercentage = {}

function HideProgressPercentage.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Hide Progress Percentage",
        Default = false,
        Description = "Hides the progress percentage when playing levels",
        Cheating = false,
        OnEnable = function()
            if not Util then
                return
            end
            return Util.ApplyToLevelHud({ "percentage-label" }, false)
        end,
    })
end

return HideProgressPercentage
