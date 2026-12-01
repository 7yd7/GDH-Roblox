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

local RespawnLagFix = {}

function RespawnLagFix.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Respawn Lag Fix",
        Default = false,
        Description = "Smoothing respawns with a spawn delay",
        Cheating = false,
        Settings = {
            {
                Kind = "Int",
                Text = "Delay",
                Key = "delay",
                Min = 0,
                Max = 1000,
                Default = 30,
                Increment = 1,
                Precision = 0,
                Suffix = " frames",
            },
        },
        OnEnable = function()
            local saved = setmetatable({}, { __mode = "k" })
            local function delaySeconds(level: any?): number
                local frames = tonumber(U.GetSetting("Respawn Lag Fix", "delay", 30)) or 30
                local rate = type(level) == "table" and tonumber(level.tick_rate) or nil
                return math.clamp(frames, 0, 1000) * (rate ~= nil and rate > 0 and rate or 1 / 240)
            end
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
                F.HookLevel("getRespawnTime", "dw_respawnlagfix_get", function(original, level, ...)
                    return delaySeconds(level)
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
                        level:setRespawnTime(delaySeconds(level))
                    end)
                end),
            }
        end,
    })
end

return RespawnLagFix
