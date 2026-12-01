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

local NoMirror = {}

function NoMirror.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Mirror",
        Default = false,
        Description = "Mirror changes are forced back to the unmirrored state",
        Cheating = false,
        OnEnable = function()
            return {
                F.HookLevel("setMirrored", "dw_nomirror_set", function(original, level)
                    return original(level, false)
                end),
                F.ApplyToLevel({
                    _mirrorTarget = 0,
                    _mirrorYaw = 0,
                }),
            }
        end,
    })
end

return NoMirror
