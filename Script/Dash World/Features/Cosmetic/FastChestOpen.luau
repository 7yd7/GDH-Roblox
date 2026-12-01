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

local FastChestOpen = {}

local CHEST_DIVISOR = 12
local MIN_DURATION = 0.01

local function fastDuration(duration)
    if type(duration) ~= "number" or duration <= 0 then
        return duration
    end
    local scaled = duration / CHEST_DIVISOR
    if scaled < MIN_DURATION then
        return MIN_DURATION
    end
    return scaled
end

local function findChestFunction(name, sourcePart)
    local functions = U.FindFunctions(name, sourcePart)
    return functions[1]
end

local function patchConstants(fn, restores)
    if type(fn) ~= "function" or type(debug.setconstant) ~= "function" then
        return
    end
    for index = 1, 200 do
        local ok, value = pcall(debug.getconstant, fn, index)
        if not ok or value == nil then
            break
        end
        if type(value) == "number" and value > 0 and value <= 1 then
            local replacement = fastDuration(value)
            if replacement ~= value and pcall(debug.setconstant, fn, index, replacement) then
                restores[#restores + 1] = {
                    fn = fn,
                    index = index,
                    value = value,
                }
            end
        end
    end
end

local function patchEnvironment(fn, cleanups)
    local env = U.Safe(function()
        return getfenv(fn)
    end)
    if type(env) ~= "table" then
        return
    end
    local originalTask = env.task
    if type(originalTask) == "table" and type(originalTask.wait) == "function" then
        local hadOwn = rawget(env, "task") ~= nil
        env.task = setmetatable({
            wait = function(duration)
                return originalTask.wait(fastDuration(duration))
            end,
        }, { __index = originalTask })
        cleanups[#cleanups + 1] = function()
            if hadOwn then
                env.task = originalTask
            else
                rawset(env, "task", nil)
            end
        end
    end
    local originalTweenInfo = env.TweenInfo
    if type(originalTweenInfo) == "table" and type(originalTweenInfo.new) == "function" then
        local hadOwn = rawget(env, "TweenInfo") ~= nil
        env.TweenInfo = setmetatable({
            new = function(duration, ...)
                return originalTweenInfo.new(fastDuration(duration), ...)
            end,
        }, { __index = originalTweenInfo })
        cleanups[#cleanups + 1] = function()
            if hadOwn then
                env.TweenInfo = originalTweenInfo
            else
                rawset(env, "TweenInfo", nil)
            end
        end
    end
end

function FastChestOpen.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Fast Chest Open",
        Default = false,
        Description = "Skips the waiting frames in the reward chest opening animation",
        Cheating = false,
        OnEnable = function()
            local restores = {}
            local cleanups = {}
            patchConstants(findChestFunction("returnFromChest", "DWRewardChestsLayer"), restores)
            patchConstants(findChestFunction("fadeContent", "DWRewardChestsLayer"), restores)
            patchConstants(findChestFunction("show", "DWChestLayer"), restores)
            patchEnvironment(findChestFunction("playChestAnimation", "DWChestLayer"), cleanups)
            return function()
                for index = #cleanups, 1, -1 do
                    pcall(cleanups[index])
                end
                for index = #restores, 1, -1 do
                    local entry = restores[index]
                    pcall(debug.setconstant, entry.fn, entry.index, entry.value)
                end
                table.clear(cleanups)
                table.clear(restores)
            end
        end,
    })
end

return FastChestOpen
