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

local TrailAlwaysOff = {}

function TrailAlwaysOff.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Trail Always Off",
        Default = false,
        Description = "Player trail flags are held off on every frame",
        Cheating = false,
        OnEnable = function()
            return F.ApplyToPlayers({
                trailEnabled = false,
                isPlayerTrailEnabled = false,
                ghostTrailEnabled = false,
                dartTrailShowInner = false,
                dartTrailSolid = false,
            })
        end,
    })
end

return TrailAlwaysOff
