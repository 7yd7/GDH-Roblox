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

local NoCameraZoom = {}

function NoCameraZoom.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Camera Zoom",
        Default = false,
        Description = "The camera zoom setter always receives its initial value",
        Cheating = false,
        OnEnable = function()
            local locked = setmetatable({}, { __mode = "k" })
            local saved = setmetatable({}, { __mode = "k" })
            local function currentZoom(camera)
                if type(camera) ~= "table" or type(camera.getZoom) ~= "function" then
                    return nil
                end
                return U.Safe(function()
                    return camera:getZoom()
                end)
            end
            local restore = function()
                for camera, fallback in pairs(locked) do
                    local zoom = saved[camera]
                    if zoom == nil then
                        zoom = fallback
                    end
                    if type(camera) == "table" and type(camera.setZoom) == "function" then
                        U.Safe(function()
                            camera:setZoom(zoom)
                        end)
                    end
                end
                table.clear(saved)
                table.clear(locked)
            end
            return {
                restore,
                F.HookCamera("setZoom", "dw_nozoom_set", function(original, camera, value)
                    if saved[camera] == nil then
                        saved[camera] = currentZoom(camera)
                    end
                    if locked[camera] == nil then
                        locked[camera] = saved[camera] or value
                    end
                    return original(camera, locked[camera])
                end),
                F.HookCamera("getZoom", "dw_nozoom_get", function(original, camera)
                    if locked[camera] ~= nil then
                        return locked[camera]
                    end
                    return original(camera)
                end),
            }
        end,
    })
end

return NoCameraZoom
