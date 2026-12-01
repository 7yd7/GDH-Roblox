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

local HidePlayer = {}

function HidePlayer.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Hide Player",
        Default = false,
        Description = "Uses native hideP1, hideP2 and hideMG options",
        Cheating = false,
        OnEnable = function()
            return {
                F.SetOption("hideP1", true),
                F.SetOption("hideP2", true),
                F.SetOption("hideMG", true),
            }
        end,
    })
end

return HidePlayer
