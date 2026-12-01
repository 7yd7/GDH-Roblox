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

local ForcePlatformer = {}

function ForcePlatformer.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Force Platformer",
        Default = false,
        Description = "Enables platformer mode on all levels",
        Cheating = false,
        OnEnable = function()
            local saved = setmetatable({}, { __mode = "k" })
            local function applyPlayers()
                for _, player in pairs(U.GetPlayers()) do
                    if type(player) == "table" and type(player.SetGamemode) == "function" then
                        pcall(function()
                            player:SetGamemode(player.gamemode)
                        end)
                    end
                end
            end
            local function apply(level)
                if type(level) ~= "table" or type(level.levelSettings) ~= "table" then
                    return
                end
                if saved[level] == nil then
                    saved[level] = level.levelSettings.playMode
                end
                if level.levelSettings.playMode ~= 1 then
                    level.levelSettings.playMode = 1
                    applyPlayers()
                end
            end
            return {
                U.WatchLevel(apply),
                F.Heartbeat(function()
                    apply(U.GetLevel())
                end),
                function()
                    for level, mode in pairs(saved) do
                        if type(level) == "table" and type(level.levelSettings) == "table" then
                            level.levelSettings.playMode = mode
                        end
                    end
                    table.clear(saved)
                    applyPlayers()
                end,
            }
        end,
    })
end

return ForcePlatformer
