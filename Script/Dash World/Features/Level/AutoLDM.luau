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

local AutoLDM = {}

function AutoLDM.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Auto LDM",
        Default = false,
        Description = "Every level is initialized with the native low-detail flag",
        Cheating = false,
        OnEnable = function()
            return {
                F.HookLevel("setExternalSettings", "dw_autoldm_external", function(original, level, lowDetail, shake, explosion, flip)
                    return original(level, true, shake, explosion, flip)
                end),
                F.ApplyToLevel({ __is_low_detail = true }),
            }
        end,
    })
end

return AutoLDM
