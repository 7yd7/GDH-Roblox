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

local NoGlow = {}

function NoGlow.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Glow",
        Default = false,
        Description = "Glow images on tagged objects and the native glow cache stay cleared",
        Cheating = false,
        OnEnable = function()
            return {
                F.HideTagVisuals("dw_noglow", {
                    Tag = "HasGlow",
                    ImageNames = { "Glow", "GlowOverlay" },
                }),
                F.ApplyToLevel({ glowImages = {} }),
            }
        end,
    })
end

return NoGlow
