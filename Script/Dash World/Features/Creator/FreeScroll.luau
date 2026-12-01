local U = nil
local F = nil
local function load()
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
    local import = genv.Import
    U = import and import("Dash World/Features/DWUtil.luau") or U
    F = import and import("Dash World/Features/DWFactory.luau") or F
end
load()

local FreeScroll = {}

function FreeScroll.Setup(window)
    if not U or not F then
        return
    end
    F.Toggle(window, {
        Name = "Free Scroll",
        Default = false,
        Description = "Clears camera bounds so the editor can scroll freely",
        OnEnable = function()
            return F.HookCamera("LockToBounds", "dw_creator_free_scroll", function(nextHook, camera, ...)
                pcall(function()
                    camera:ClearCameraBounds(Enum.Axis.X, true, true)
                    camera:ClearCameraBounds(Enum.Axis.Y, true, true)
                end)
                return nextHook(camera, ...)
            end)
        end,
    })
end

return FreeScroll
