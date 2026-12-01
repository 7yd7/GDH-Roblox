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

local InstantRespawn = {}

function InstantRespawn.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Instant Respawn",
        Default = false,
        Description = "The level's respawn delay getter and setter both resolve to zero",
        Cheating = false,
        OnEnable = function()
            local saved = setmetatable({}, { __mode = "k" })
            local restore = function()
                for level, value in pairs(saved) do
                    if type(level) == "table" and type(level.setRespawnTime) == "function" and value ~= nil then
                        pcall(function()
                            level:setRespawnTime(value)
                        end)
                    end
                end
                table.clear(saved)
            end
            return {
                restore,
                F.HookLevel("getRespawnTime", "dw_instantrespawn_get", function()
                    return 0
                end),
                U.WatchLevel(function(level)
                    if type(level) ~= "table" or type(level.setRespawnTime) ~= "function" then
                        return
                    end
                    if saved[level] == nil then
                        saved[level] = U.Safe(function()
                            return level:getRespawnTime()
                        end)
                    end
                    pcall(function()
                        level:setRespawnTime(0)
                    end)
                end),
            }
        end,
    })
end

return InstantRespawn
