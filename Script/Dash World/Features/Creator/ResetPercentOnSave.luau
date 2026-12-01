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

local ResetPercentOnSave = {}

function ResetPercentOnSave.Setup(window)
    if not U or not F then
        return
    end
    F.Toggle(window, {
        Name = "Reset Percent on Save",
        Default = false,
        Description = "Clears saved progress whenever the editor commits level data",
        OnEnable = function()
            local ok, scene = pcall(function()
                return require(game.ReplicatedStorage.UserInterface.Scenes.CreatorScene)
            end)
            if not ok or type(scene) ~= "table" then
                return function() end
            end
            return U.Hook(scene, "saveLevelData", "dw_creator_reset_percent", function(nextHook, self, data)
                if type(data) == "table" and type(data.progress) == "table" then
                    data.progress.percentage = 0
                    data.progress.practicePercentage = 0
                    data.progress.bestTime = nil
                    data.progress.bestPoints = nil
                    data.progress.hasCoin1 = 0
                    data.progress.hasCoin2 = 0
                    data.progress.hasCoin3 = 0
                end
                return nextHook(self, data)
            end)
        end,
    })
end

return ResetPercentOnSave
