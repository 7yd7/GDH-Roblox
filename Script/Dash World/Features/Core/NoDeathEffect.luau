local U = nil
local F = nil
local function load()
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
    local import = genv.Import
    U = import and import("Dash World/Features/DWUtil.luau") or U
    F = import and import("Dash World/Features/DWFactory.luau") or F
end
load()

local NoDeathEffect = {}

function NoDeathEffect.Setup(window)
    F.Toggle(window, {
        Name = "No Death Effect",
        Default = false,
        Description = "Uses the native noDeathSfx option and suppresses the explosion effect",
        OnEnable = function()
            return {
                F.SetOption("noDeathSfx", true),
                F.HookLevel("playExplosionEffect", "dw_nodeath_explosion", function()
                    return U.BLOCK
                end),
            }
        end,
    })
end

return NoDeathEffect
