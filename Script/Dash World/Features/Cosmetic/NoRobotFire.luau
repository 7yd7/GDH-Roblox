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

local NoRobotFire = {}

function NoRobotFire.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Robot Fire",
        Default = false,
        Description = "Robot-mode fire visuals are rejected while in robot mode",
        Cheating = false,
        OnEnable = function()
            return F.SuppressParticle("dw_norobotfire", function(_, _, name)
                local player = U.GetPlayer()
                return name == "fire_boost"
                    and type(player) == "table"
                    and player.gamemode == 6
            end)
        end,
    })
end

return NoRobotFire
