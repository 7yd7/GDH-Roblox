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

local NoCameraMove = {}

function NoCameraMove.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Camera Move",
        Default = false,
        Description = "Camera movement channels are redirected to no-ops",
        Cheating = false,
        OnEnable = function()
            local hooks = {}
            for _, name in ipairs({ "TickCameraMovement", "SetCameraX", "SetCameraY", "SetOffsetX", "SetOffsetY", "Shake" }) do
                hooks[#hooks + 1] = F.HookCamera(name, "dw_nocamera_" .. name, function()
                    return U.BLOCK
                end)
            end
            return hooks
        end,
    })
end

return NoCameraMove
