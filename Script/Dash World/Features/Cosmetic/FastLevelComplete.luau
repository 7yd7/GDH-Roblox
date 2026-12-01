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

local FastLevelComplete = {}

local function veryFast()
    return U.GetSetting("Fast Level Complete", "very_fast", false) == true
end

local function scale(duration)
    if type(duration) ~= "number" then
        return duration
    end
    if duration <= 0 then
        return duration
    end
    if veryFast() then
        return 0
    end
    return duration / 12
end

local function patchWaits(fn)
    if type(fn) ~= "function" or type(setfenv) ~= "function" then
        return function() end
    end
    local env = U.Safe(function()
        return getfenv(fn)
    end)
    if type(env) ~= "table" then
        return function() end
    end
    local originalTask = env.task
    if type(originalTask) ~= "table" or type(originalTask.wait) ~= "function" then
        return function() end
    end
    local patchedTask = setmetatable({
        wait = function(duration)
            return originalTask.wait(scale(duration))
        end,
    }, { __index = originalTask })
    local patchedEnv = setmetatable({ task = patchedTask }, { __index = env })
    local applied = U.Safe(function()
        setfenv(fn, patchedEnv)
        return getfenv(fn) == patchedEnv
    end)
    if applied ~= true then
        return function() end
    end
    return function()
        U.Safe(function()
            if getfenv(fn) == patchedEnv then
                setfenv(fn, env)
            end
        end)
    end
end

function FastLevelComplete.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Fast Level Complete",
        Default = false,
        Description = "Fast level completion without animations",
        Cheating = false,
        Settings = {
            { Kind = "Toggle", Text = "Very fast", Key = "very_fast", Default = false },
        },
        OnEnable = function()
            local saved = setmetatable({}, { __mode = "k" })
            local envPatches = setmetatable({}, { __mode = "k" })

            local function wrap(target, name)
                if type(target) ~= "table" or type(target[name]) ~= "function" then
                    return
                end
                local holder = saved[target]
                if type(holder) ~= "table" then
                    holder = {}
                    saved[target] = holder
                end
                if holder[name] then
                    return
                end
                local original = target[name]
                holder[name] = original
                target[name] = function(self, ...)
                    if name == "playLevelEnding" and veryFast() then
                        return
                    end
                    return original(self, ...)
                end
            end

            local function patch(fn)
                if type(fn) ~= "function" or envPatches[fn] then
                    return
                end
                envPatches[fn] = patchWaits(fn)
            end

            local function apply()
                local level = U.GetLevel()
                local scene = U.GetLevelScene()
                wrap(level, "playLevelEnding")
                if type(scene) == "table" and type(scene.completed) == "function" then
                    wrap(scene, "completed")
                end
                for _, fn in ipairs(U.FindFunctions("playLevelEnding", "Scene")) do
                    patch(fn)
                end
                for _, fn in ipairs(U.FindFunctions("completed", "Scene")) do
                    patch(fn)
                end
            end

            local unwatch = U.WatchLevel(apply)
            apply()

            return {
                unwatch,
                function()
                    for target, holder in pairs(saved) do
                        if type(target) == "table" then
                            for name, original in pairs(holder) do
                                target[name] = original
                            end
                        end
                    end
                    table.clear(saved)
                    for fn, restore in pairs(envPatches) do
                        restore()
                        envPatches[fn] = nil
                    end
                end,
            }
        end,
    })
end

return FastLevelComplete
