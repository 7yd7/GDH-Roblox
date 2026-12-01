local genv = (typeof(getgenv) == "function" and getgenv())
    or (typeof(_G) == "table" and _G)
    or (typeof(shared) == "table" and shared)
    or {}
local import = genv.Import
local Boot = import and import("Dash World/Features/DWBoot.luau") or nil
local F = nil
if Boot then
    _, F = Boot.Get()
end

local NoDashFire = {}
local names = {
    dash_start = true,
    dash_base = true,
    dash_outline = true,
}

function NoDashFire.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Dash Fire",
        Default = false,
        Description = "Dash fire particles and dash effects are suppressed",
        Cheating = false,
        OnEnable = function()
            return F.SuppressParticle("dw_nodashfire", function(_, _, name)
                return names[name] == true
            end)
        end,
    })
end

return NoDashFire
