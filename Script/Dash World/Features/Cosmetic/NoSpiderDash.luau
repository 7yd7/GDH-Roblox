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

local NoSpiderDash = {}

function NoSpiderDash.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Spider Dash",
        Default = false,
        Description = "Spider dash effects are rejected while in spider mode",
        Cheating = false,
        OnEnable = function()
            return F.SuppressParticle("dw_nospiderdash", function(_, _, name)
                local player = U.GetPlayer()
                return name == "spider_dash"
                    and type(player) == "table"
                    and player.gamemode == 7
            end)
        end,
    })
end

return NoSpiderDash
