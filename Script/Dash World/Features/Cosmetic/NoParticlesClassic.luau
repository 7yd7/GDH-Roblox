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

local NoParticlesClassic = {}

function NoParticlesClassic.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Particles Classic",
        Default = false,
        Description = "Particles are suppressed only while the player is in classic mode",
        Cheating = false,
        OnEnable = function()
            return F.SuppressParticle("dw_noparticles_classic", function()
                local player = U.GetPlayer()
                return type(player) == "table" and player.gamemode == 1
            end)
        end,
    })
end

return NoParticlesClassic
