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

local NoParticles = {}

function NoParticles.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Particles",
        Default = false,
        Description = "Dash World's native particle suppression flag is enabled",
        Cheating = false,
        OnEnable = function()
            return {
                F.ApplyToLevel({ _noParticles = true }),
                F.SuppressParticle("dw_noparticles", function()
                    return true
                end),
            }
        end,
    })
end

return NoParticles
