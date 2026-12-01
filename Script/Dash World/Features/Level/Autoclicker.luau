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

local Autoclicker = {}

function Autoclicker.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Autoclicker",
        Default = false,
        Cheating = true,
        Description = "Drives the level's own jump input on a frame schedule",

        Settings = {
            { Kind = "Int", Text = "Push Length", Key = "push_length", Min = 0, Max = 1000, Default = 4, Increment = 1, Precision = 0 },
            { Kind = "Int", Text = "Release Length", Key = "release_length", Min = 0, Max = 1000, Default = 4, Increment = 1, Precision = 0 },
            { Kind = "Toggle", Text = "First Player", Key = "first_player", Default = true },
            { Kind = "Toggle", Text = "Second Player", Key = "second_player", Default = false },
        },
        OnEnable = function()
            local frames = 0
            local held = false
            local lastMask = 0

            local function readLength(key, fallback)
                local value = U.GetSetting("Autoclicker", key, fallback)
                if type(value) ~= "number" or value < 1 then
                    return 1
                end
                return math.floor(value + 0.5)
            end

            local function currentMask()
                local mask = 0
                if U.GetSetting("Autoclicker", "first_player", true) == true then
                    mask = mask + 1
                end
                if U.GetSetting("Autoclicker", "second_player", false) == true then
                    mask = mask + 2
                end
                return mask
            end

            local function stopAll(level)
                if type(level) ~= "table" or type(level.stopJump) ~= "function" then
                    return
                end
                pcall(function()
                    level:stopJump(false)
                    level:stopJump(true)
                end)
            end

            local function applyPlayers(down)
                local level = U.GetLevel()
                if type(level) ~= "table" then
                    return
                end
                local mask = currentMask()
                if mask ~= lastMask then
                    stopAll(level)
                    lastMask = mask
                end
                for index = 1, 2 do
                    if bit32.btest(mask, 2 ^ (index - 1)) then
                        local isP2 = index == 2
                        pcall(function()
                            if down and type(level.jump) == "function" then
                                level:jump(isP2)
                            elseif not down and type(level.stopJump) == "function" then
                                level:stopJump(isP2)
                            end
                        end)
                    end
                end
            end

            local function resetState()
                frames = 0
                held = false
                lastMask = 0
                stopAll(U.GetLevel())
            end

            local unwatch = U.WatchLevel(resetState)
            local unreset = U.OnReset(function()
                resetState()
            end)
            return {
                unwatch,
                unreset,
                F.Heartbeat(function()
                    frames += 1
                    local limit = readLength(held and "push_length" or "release_length", 4)
                    if frames < limit then
                        return
                    end
                    frames = 0
                    held = not held
                    applyPlayers(held)
                end),
                function()
                    stopAll(U.GetLevel())
                end,
            }
        end,
    })
end

return Autoclicker
