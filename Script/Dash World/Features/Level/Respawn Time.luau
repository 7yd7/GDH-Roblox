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

local RespawnTime = {}

function RespawnTime.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Respawn Time",
        Default = false,
        Description = "Changes respawn time on death",
        Cheating = false,
        Settings = {
            {
                Kind = "Float",
                Text = "Respawn Time",
                Key = "respawn_time",
                Min = 0,
                Max = 60,
                Default = 1,
                Increment = 0.05,
                Precision = 2,
                Suffix = "s",
            },
        },
        OnEnable = function()
            local saved = setmetatable({}, { __mode = "k" })
            local function respawnSeconds(): number
                local value = tonumber(U.GetSetting("Respawn Time", "respawn_time", 1)) or 1
                return math.clamp(value, 0, 60)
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
                F.HookLevel("getRespawnTime", "dw_respawntime_get", function()
                    return respawnSeconds()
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
                        level:setRespawnTime(respawnSeconds())
                    end)
                end),
            }
        end,
    })
end

return RespawnTime
