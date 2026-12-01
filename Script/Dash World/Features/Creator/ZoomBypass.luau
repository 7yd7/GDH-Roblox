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

local ZoomBypass = {}

function ZoomBypass.Setup(window)
    if not U or not F then
        return
    end
    F.Toggle(window, {
        Name = "Zoom Bypass",
        Default = false,
        Description = "Removes the editor zoom clamp",
        OnEnable = function()
            local ok, editor = pcall(function()
                return require(game.ReplicatedStorage.Shared.Classes.Editor)
            end)
            if not ok or type(editor) ~= "table" or type(editor.cameraZoomByScalar) ~= "function" then
                return function() end
            end

            return U.Hook(editor, "cameraZoomByScalar", "dw_creator_zoom_bypass", function(nextHook, self, scalar)
                if type(self) == "table" and type(self.Camera) == "table"
                    and type(self.Camera.zoom) == "number" and type(scalar) == "number" then
                    self.Camera.zoom = self.Camera.zoom * scalar
                    return U.BLOCK
                end
                return nextHook(self, scalar)
            end)
        end,
    })
end

return ZoomBypass
