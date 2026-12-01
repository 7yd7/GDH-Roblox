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

local AutoPickupCoins = {}
local coinTags = { "is_collected", "isDestroyed", "IS_COLLECTED" }
local active = false
local state = nil

local function restoreLevel(level)
    if type(state) ~= "table" or type(state.saved) ~= "table" then
        return
    end
    local saved = state.saved[level]
    if type(saved) ~= "table" then
        return
    end
    pcall(function()
        level.collected_coins = saved.coins
    end)
    for data, tags in pairs(saved.tags) do
        if type(data) == "table" then
            for _, tag in ipairs(coinTags) do
                pcall(function()
                    if tags[tag] then
                        if type(data.SetTag) == "function" then
                            data:SetTag(tag, true)
                        end
                    elseif type(data.RemoveTag) == "function" then
                        data:RemoveTag(tag)
                    end
                end)
            end
        end
    end
    state.saved[level] = nil
end

local function scanCoins(level)
    local objects = {}
    for _, data in pairs(level.GameObjects) do
        if type(data) == "table" and data.toolbox_id == 153 then
            objects[#objects + 1] = data
        end
    end
    return objects
end

local function collectLevel(level, rescan)
    if type(U) ~= "table" or type(level) ~= "table" or type(level.GameObjects) ~= "table" or type(state) ~= "table" then
        return
    end
    if state.saved[level] == nil then
        local tags = setmetatable({}, { __mode = "k" })
        local objects = {}
        for _, data in pairs(level.GameObjects) do
            if type(data) == "table" and data.toolbox_id == 153 then
                objects[#objects + 1] = data
                local old = {}
                for _, tag in ipairs(coinTags) do
                    old[tag] = U.Safe(function()
                        return type(data.HasTag) == "function" and data:HasTag(tag) == true
                    end) == true
                end
                tags[data] = old
            end
        end
        state.saved[level] = { coins = level.collected_coins, tags = tags }
        state.coins[level] = objects
    end
    local objects = state.coins[level]
    if type(objects) ~= "table" or rescan == true then
        objects = scanCoins(level)
        state.coins[level] = objects
        state.coinIds[level] = nil
    end
    local marked = state.marked[level]
    if type(marked) ~= "table" then
        marked = setmetatable({}, { __mode = "k" })
        state.marked[level] = marked
    end
    for _, data in ipairs(objects) do
        if not marked[data] then
            for _, tag in ipairs(coinTags) do
                if type(data.SetTag) == "function" then
                    pcall(function()
                        data:SetTag(tag, true)
                    end)
                end
            end
            marked[data] = true
        end
    end
    local ids = state.coinIds[level]
    if type(ids) ~= "table" then
        ids = {}
        for _, data in ipairs(objects) do
            local coinId = U.Safe(function()
                return type(data.GetValue) == "function" and data:GetValue("coin_id")
            end)
            if type(coinId) ~= "number" and type(data.__values) == "table" then
                coinId = data.__values.coin_id
            end
            if type(coinId) == "number" then
                ids[#ids + 1] = coinId
            end
        end
        table.sort(ids)
        state.coinIds[level] = ids
    end
    if #ids > 0 then
        level.collected_coins = ids
    end
end

function AutoPickupCoins.Collect(level)
    collectLevel(level or (type(U) == "table" and U.GetLevel() or nil), true)
end

function AutoPickupCoins.IsEnabled()
    return active == true
end

function AutoPickupCoins.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Auto Pickup Coins",
        Default = false,
        Description = "Every secret coin in the level is marked as collected, including before an instant finish",
        Cheating = true,
        OnEnable = function()
            active = true
            state = {
                saved = setmetatable({}, { __mode = "k" }),
                coins = setmetatable({}, { __mode = "k" }),
                coinIds = setmetatable({}, { __mode = "k" }),
                marked = setmetatable({}, { __mode = "k" }),
            }
            local nextCheck = 0
            return {
                U.WatchLevel(function(level)
                    collectLevel(level, true)
                end),
                U.OnReset(function()
                    local level = U.GetLevel()
                    if type(level) == "table" then
                        state.marked[level] = nil
                        collectLevel(level, true)
                    end
                end),
                F.Heartbeat(function()
                    local now = os.clock()
                    if now < nextCheck then
                        return
                    end
                    nextCheck = now + 0.25
                    collectLevel(U.GetLevel(), false)
                end),
                function()
                    active = false
                    for level in pairs(state.saved) do
                        restoreLevel(level)
                    end
                    state = nil
                end,
            }
        end,
    })
end

return AutoPickupCoins
