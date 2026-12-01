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

local PlaytestZoomBypass = {}

function PlaytestZoomBypass.Setup(window)
    if not U or not F then
        return
    end
    F.Toggle(window, {
        Name = "Playtest Zoom Bypass",
        Default = false,
        Description = "Disables auto-zoom 1.x when starting playtesting.",
        OnEnable = function()
            local ok, modules = pcall(function()
                return require(game.ReplicatedStorage.Shared.Classes.Editor.Mixins.Modules)
            end)
            if not ok or type(modules) ~= "table" or type(modules.Editor) ~= "table"
                or type(rawget(modules.Editor, "startPlaytest")) ~= "function" then
                return function() end
            end

            return U.Hook(modules.Editor, "startPlaytest", "dw_creator_playtest_zoom", function(nextHook, self, ...)
                local editorZoom = nil
                if type(self) == "table" then
                    if type(self.Camera) == "table" and type(self.Camera.zoom) == "number" then
                        editorZoom = self.Camera.zoom
                    elseif type(self.getCameraZoom) == "function" then
                        editorZoom = self:getCameraZoom()
                    end
                end

                local results = table.pack(nextHook(self, ...))

                local level = nil
                if type(self) == "table" then
                    if type(self.getCurrentPlaytestLevel) == "function" then
                        level = self:getCurrentPlaytestLevel()
                    elseif type(self.currentPlaytestLevel) == "table" then
                        level = self.currentPlaytestLevel
                    end
                end
                if type(editorZoom) == "number" and type(level) == "table"
                    and type(level.Camera) == "table" and type(level.Camera.zoom) == "number" then
                    level.Camera.zoom = editorZoom
                end

                return table.unpack(results, 1, results.n)
            end)
        end,
    })
end

return PlaytestZoomBypass
