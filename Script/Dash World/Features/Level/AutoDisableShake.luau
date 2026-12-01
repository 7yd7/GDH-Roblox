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

local AutoDisableShake = {}

function AutoDisableShake.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Auto Disable Shake",
        Default = false,
        Description = "Forces both native shake flags off whenever external settings are applied",
        Cheating = false,
        OnEnable = function()
            return {
                F.HookLevel("setExternalSettings", "dw_autoshake_external", function(original, level, lowDetail, shakeDisabled, explosionShakeDisabled, flip)
                    return original(level, lowDetail, true, true, flip)
                end),
                F.HookCamera("Shake", "dw_autoshake_camera", function()
                    return U.BLOCK
                end),
                F.ApplyToLevel({
                    __shake_disabled = true,
                    __explosion_shake_disabled = true,
                }),
            }
        end,
    })
end

return AutoDisableShake
