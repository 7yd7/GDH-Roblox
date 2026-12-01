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

local StraightFlyBot = {}

function StraightFlyBot.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Straight Fly Bot",
        Default = false,
        Cheating = true,
        Description = "Holds a native gravity equilibrium instead of moving the player directly",

        Settings = {
            { Kind = "Float", Text = "Y Accuracy", Key = "y_accuracy", Min = 0, Max = 1000, Default = 40, Increment = 0.5, Precision = 1 },
            { Kind = "Toggle", Text = "First Player", Key = "first_player", Default = true },
            { Kind = "Toggle", Text = "Second Player", Key = "second_player", Default = false },
        },
        OnEnable = function()
            local baseY = {}
            local originalGravity = {}
            local lastMask = 0
            local function currentMask()
                local mask = 0
                if U.GetSetting("Straight Fly Bot", "first_player", true) == true then
                    mask = mask + 1
                end
                if U.GetSetting("Straight Fly Bot", "second_player", false) == true then
                    mask = mask + 2
                end
                return mask
            end
            local function restoreGravity(index)
                local player = U.GetPlayer(index)
                if type(player) == "table" and type(player.SetGravity) == "function" and originalGravity[index] ~= nil then
                    pcall(function()
                        player:SetGravity(originalGravity[index])
                    end)
                end
                baseY[index] = nil
            end
            local function drive(index)
                local player = U.GetPlayer(index)
                if type(player) ~= "table" or type(player.getWorldPosition) ~= "function" or type(player.SetGravity) ~= "function" then
                    return
                end
                if originalGravity[index] == nil then
                    originalGravity[index] = player.gravity
                end
                local position = U.Safe(function()
                    return player:getWorldPosition()
                end)
                if typeof(position) ~= "Vector3" then
                    return
                end
                if baseY[index] == nil then
                    baseY[index] = position.Y
                end
                local accuracy = U.GetSetting("Straight Fly Bot", "y_accuracy", 40)
                if type(accuracy) ~= "number" then
                    accuracy = 40
                end
                local tolerance = math.max(0.05, accuracy / 100)
                local error = position.Y - baseY[index]
                local gravity = 0
                if error > tolerance then
                    gravity = 1
                elseif error < -tolerance then
                    gravity = -1
                end
                pcall(function()
                    player:SetGravity(gravity)
                end)
            end
            return {
                F.Heartbeat(function()
                    local mask = currentMask()
                    if bit32.btest(mask, 1) then
                        drive(1)
                    elseif bit32.btest(lastMask, 1) then
                        restoreGravity(1)
                    end
                    if bit32.btest(mask, 2) then
                        drive(2)
                    elseif bit32.btest(lastMask, 2) then
                        restoreGravity(2)
                    end
                    lastMask = mask
                end),
                function()
                    for index, player in pairs(U.GetPlayers()) do
                        if type(player) == "table" and type(player.SetGravity) == "function" and originalGravity[index] ~= nil then
                            pcall(function()
                                player:SetGravity(originalGravity[index])
                            end)
                        end
                    end
                end,
            }
        end,
    })
end

return StraightFlyBot
