local F = nil
local U = nil
local function load()
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
    local import = genv.Import
    F = import and import("Dash World/Features/DWFactory.luau") or F
    U = type(F) == "table" and F.Util or nil
end
load()

local SafeMode = {}

local function levelScene()
    if type(U) ~= "table" or type(U.GetLevelScene) ~= "function" then
        return nil
    end
    local ok, scene = pcall(U.GetLevelScene)
    return if ok and type(scene) == "table" then scene else nil
end

local function isCoin(value)
    return value == 1 or value == true
end

local function attemptResponse()
    local scene = levelScene()
    local progress = scene and rawget(scene, "_levelProgress") or nil
    if type(progress) ~= "table" then
        progress = {}
    end
    return {
        ok = true,
        body = {
            bestPercentage = tonumber(progress.percentage) or 0,
            bestPracticePercentage = tonumber(progress.practicePercentage) or 0,
            bestTimeTaken = progress.bestTime,
            bestPoints = progress.bestPoints,
            hasCoin1 = isCoin(progress.hasCoin1),
            hasCoin2 = isCoin(progress.hasCoin2),
            hasCoin3 = isCoin(progress.hasCoin3),
        },
    }
end

local function clearPendingRewards()
    local scene = levelScene()
    if scene then
        scene._pendingRewards = {}
    end
end

local function suppressLocalRewards(cleanups: { () -> () })
    if type(U) ~= "table" or type(U.Hook) ~= "function" then
        return
    end
    local rs = game:GetService("ReplicatedStorage")
    local function hook(module: Instance, name: string, key: string, callback)
        local ok, target = pcall(require, module)
        if ok and type(target) == "table" then
            cleanups[#cleanups + 1] = U.Hook(target, name, key, callback)
        end
    end
    local newBestPending = false
    hook(rs.UserInterface.Scenes.LevelScene.Layers.DWEffectsLayer, "playNewBest", "dw_safe_new_best", function()
        newBestPending = true
        task.defer(function()
            newBestPending = false
        end)
        return {}
    end)
    hook(rs.UserInterface.Scenes.LevelScene.Layers.DWCompleteLayer, "playRewards", "dw_safe_complete_rewards", function()
        clearPendingRewards()
    end)
    hook(rs.UserInterface.Layers.DWRewardLayer, "create", "dw_safe_reward_layer",
        function(original, self, ...)
            if newBestPending then
                newBestPending = false
                clearPendingRewards()
                return { show = function() end }
            end
            return original(self, ...)
        end)
end

function SafeMode.Enable()
    if not F then
        return function() end
    end
    local cleanups = {}
    local responses = {
        LevelBegin = function()
            return { ok = true, body = {} }
        end,
        LevelAttempt = attemptResponse,
        LevelEnd = function()
            return { ok = true, body = { result = {} } }
        end,
    }
    local blocked = {
        LevelCountAttempt = true,
    }
    local blockedBegin: { any }? = nil
    cleanups[#cleanups + 1] = F.HookNetwork("dw_safe_network", function(original, self, method, ...)
        local response = responses[method]
        if type(response) == "function" then
            if method == "LevelBegin" then
                blockedBegin = table.pack(...)
            end
            return response()
        end
        if blocked[method] then
            return
        end
        return original(self, method, ...)
    end)
    suppressLocalRewards(cleanups)
    return function()
        for index = #cleanups, 1, -1 do
            pcall(cleanups[index])
            cleanups[index] = nil
        end

        local args = blockedBegin
        blockedBegin = nil
        if args == nil then
            return
        end
        local scene = levelScene()
        local levelData = scene and rawget(scene, "_levelData")
        if type(levelData) ~= "table" or levelData.id ~= args[2] then
            return
        end
        local okNet, networker = pcall(function()
            return require(game:GetService("ReplicatedStorage").Packages.Networker)
        end)
        if okNet and type(networker) == "table" then
            pcall(function()
                networker:InvokeServer("LevelBegin", table.unpack(args, 1, args.n))
            end)
        end
    end
end

function SafeMode.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Safe Mode",
        Default = false,
        Description = "Disables progress on levels",
        OnEnable = SafeMode.Enable,
    })
end

return SafeMode
