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

local NoPortalLighting = {}

function NoPortalLighting.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Portal Lighting",
        Default = false,
        Description = "Portal shine images stay hidden while their tweens run",
        Cheating = false,
        OnEnable = function()
            return F.HideTagVisuals("dw_noportallighting", {
                Tag = "Portal",
                ImageNames = { "Shine" },
            })
        end,
    })
end

return NoPortalLighting
