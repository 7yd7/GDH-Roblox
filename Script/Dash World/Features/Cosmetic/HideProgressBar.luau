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

local HideProgressBar = {}

function HideProgressBar.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Hide Progress Bar",
        Default = false,
        Description = "Hides the progress bar when playing levels",
        Cheating = false,
        OnEnable = function()
            if not Util then
                return
            end
            return Util.ApplyToLevelHud({ "progress-bar" }, false)
        end,
    })
end

return HideProgressBar
