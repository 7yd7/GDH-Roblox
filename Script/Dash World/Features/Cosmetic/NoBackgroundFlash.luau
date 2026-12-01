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

local NoBackgroundFlash = {}

function NoBackgroundFlash.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Background Flash",
        Default = false,
        Description = "The native background effect emitter is gated off",
        Cheating = false,
        OnEnable = function()
            return {
                F.ApplyToLevel({ isBgEffectEnabled = false }),
                F.HookLevel("isBackgroundEffectEnabled", "dw_nobgflash_gate", function()
                    return false
                end),
            }
        end,
    })
end

return NoBackgroundFlash
