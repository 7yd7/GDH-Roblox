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

local HidePauseMenu = {}

function HidePauseMenu.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Hide Pause Menu",
        Default = false,
        Description = "The pause popup node is kept invisible",
        Cheating = false,
        OnEnable = function()
            return F.HideUi("DWPauseLayer")
        end,
    })
end

return HidePauseMenu
