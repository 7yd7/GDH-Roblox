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

local HidePlaytestText = {}

function HidePlaytestText.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Hide Playtest Text",
        Default = false,
        Description = "Editor playtest labels are hidden through native and UI paths",
        Cheating = false,
        OnEnable = function()
            return {
                F.SetOption("hideMG", true),
                F.HideUi("playtest"),
            }
        end,
    })
end

return HidePlaytestText
