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

local HidePauseButton = {}

function HidePauseButton.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Hide Pause Button",
        Default = false,
        Description = "Pause related buttons are kept invisible",
        Cheating = false,
        OnEnable = function()
            return F.HideUi("pause")
        end,
    })
end

return HidePauseButton
