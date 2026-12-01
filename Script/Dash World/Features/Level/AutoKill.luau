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

local AutoKill = {}

function AutoKill.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Auto Kill",
        Default = false,
        Cheating = false,
        Description = "Kills the player, or kills when the chosen percentage or time trigger is reached",

        Settings = {
            {
                Kind = "Float",
                Text = "Percentage",
                Key = "threshold",
                Min = 0,
                Max = 100,
                Default = 50,
                Increment = 1,
                Precision = 0,
                Suffix = "%",
                Toggle = true,
                ToggleDefault = false,
            },
            {
                Kind = "Float",
                Text = "Time (seconds)",
                Key = "seconds",
                Min = 0,
                Max = 100,
                Default = 10,
                Increment = 1,
                Precision = 0,
                Toggle = true,
                ToggleDefault = false,
            },
        },
        OnEnable = function()
            local started = os.clock()
            local done = false
            local unwatch = U.WatchLevel(function()
                started = os.clock()
                done = false
            end)
            local unreset = U.OnReset(function()
                started = os.clock()
                done = false
            end)
            return {
                unwatch,
                unreset,
                F.Heartbeat(function()
                    local level = U.GetLevel()
                    local player = U.GetPlayer()
                    if type(player) ~= "table" or type(player.kill) ~= "function" then
                        return
                    end
                    if player.died == true or (type(level) == "table" and level.dead == true) then
                        return
                    end
                    local threshold = U.GetSetting("Auto Kill", "threshold", 50)
                    local thresholdOn = U.GetSetting("Auto Kill", "threshold_toggle", false) == true
                    local seconds = U.GetSetting("Auto Kill", "seconds", 10)
                    local secondsOn = U.GetSetting("Auto Kill", "seconds_toggle", false) == true
                    if not thresholdOn and not secondsOn then
                        pcall(function()
                            player:kill()
                        end)
                        return
                    end
                    if done then
                        return
                    end
                    local percentage = 0
                    if type(level) == "table" then
                        percentage = U.Safe(function()
                            return level:getPercentage100()
                        end) or 0
                    end
                    local elapsed = os.clock() - started
                    local byPercentage = thresholdOn and type(threshold) == "number" and percentage >= threshold
                    local byTime = secondsOn and type(seconds) == "number" and elapsed >= seconds
                    if not (byPercentage or byTime) then
                        return
                    end
                    done = true
                    pcall(function()
                        player:kill()
                    end)
                end),
            }
        end,
    })
end

return AutoKill
