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

local InstantComplete = {}

local function collectCoins(level)
    local coins = type(U) == "table" and U.Import("Dash World/Features/Level/AutoPickupCoins.luau") or nil
    if type(coins) ~= "table" or type(coins.IsEnabled) ~= "function" or not coins.IsEnabled() then
        return
    end
    if type(coins.Collect) == "function" then
        pcall(coins.Collect, level)
    end
end

local function finish(level)
    if type(level) ~= "table" then
        return false
    end
    if level.__is_editor == true or level.completed == true then
        return false
    end
    return U.Safe(function()
        collectCoins(level)
        local scene = U.GetLevelScene()
        local saved = {}
        for _, key in ipairs({ "dead", "paused", "completed", "percentage" }) do
            saved[key] = level[key]
            level[key] = (key == "percentage" and 100 or false)
        end
        local ok = pcall(function()
            level:complete()
        end)
        if not ok then
            for key, value in pairs(saved) do
                level[key] = value
            end
            return false
        end
        if type(scene) == "table" and type(scene.completed) == "function" then
            pcall(scene.completed, scene)
        elseif type(level.playLevelEnding) == "function" then
            pcall(level.playLevelEnding, level)
        end
        return true
    end) == true
end

function InstantComplete.ForceFinish(level)
    return finish(level)
end

function InstantComplete.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Instant Complete",
        Default = false,
        Cheating = true,
        Description = "Shows the native win animation and completes the level instantly",
        OnEnable = function()
            local active = true
            local generation = 0
            local unwatch = U.WatchLevel(function(level)
                if not active or type(level) ~= "table" or level.__is_editor == true then
                    return
                end
                generation += 1
                local current = generation
                task.delay(0.2, function()
                    if active and generation == current then
                        finish(level)
                    end
                end)
            end)
            return function()
                active = false
                generation += 1
                unwatch()
            end
        end,
    })
end

return InstantComplete
