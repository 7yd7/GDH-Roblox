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

local NoPortalCircle = {}

function NoPortalCircle.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Portal Circle",
        Default = false,
        Description = "Portal hit and portal effect particles stay hidden",
        Cheating = false,
        OnEnable = function()
            return F.HideTagVisuals("dw_noportalcircle", {
                Tag = "Portal",
                EmitterRoots = { "hitEffect", "portalEffect" },
            })
        end,
    })
end

return NoPortalCircle
