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

local NoOrbRing = {}

function NoOrbRing.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Orb Ring",
        Default = false,
        Description = "Orb glow images and ring particles stay hidden",
        Cheating = false,
        OnEnable = function()
            return F.HideTagVisuals("dw_noorbring", {
                Tag = "Orb",
                ImageNames = { "Glow" },
                EmitterRoots = { "orbParticles" },
            })
        end,
    })
end

return NoOrbRing
