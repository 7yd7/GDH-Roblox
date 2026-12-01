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

local CoinsInPractice = {}
local tags = { "is_collected", "isDestroyed", "IS_COLLECTED" }

function CoinsInPractice.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Coins In Practice",
        Default = false,
        Description = "Coin counters and collectible tags are restored after any practice reset",
        Cheating = false,
        OnEnable = function()
            local function preserve(original, level, ...)
                local savedAmount = level.coin_amount
                local savedCoins = type(level.collected_coins) == "table" and table.clone(level.collected_coins) or nil
                local savedTags = setmetatable({}, { __mode = "k" })
                if type(level.GameObjects) == "table" then
                    for _, object in pairs(level.GameObjects) do
                        if type(object) == "table" and type(object.HasTag) == "function" then
                            local ok, collectible = pcall(function()
                                return object:HasTag("Collectible") or object.toolbox_id == 153
                            end)
                            if ok and collectible then
                                local state = {}
                                for _, tag in ipairs(tags) do
                                    local stateOk, value = pcall(function()
                                        return object:HasTag(tag)
                                    end)
                                    state[tag] = stateOk and value or false
                                end
                                savedTags[object] = state
                            end
                        end
                    end
                end
                local result = table.pack(original(level, ...))
                if level.isPracticeEnabled == true then
                    level.coin_amount = savedAmount
                    if savedCoins and type(level.collected_coins) == "table" then
                        table.clear(level.collected_coins)
                        for key, value in pairs(savedCoins) do
                            level.collected_coins[key] = value
                        end
                    end
                    for object, state in pairs(savedTags) do
                        for _, tag in ipairs(tags) do
                            if type(object.SetTag) == "function" then
                                pcall(function()
                                    object:SetTag(tag, state[tag])
                                end)
                            end
                            if type(object.SetTempTag) == "function" then
                                pcall(function()
                                    object:SetTempTag(tag, state[tag])
                                end)
                            end
                        end
                    end
                end
                return table.unpack(result, 1, result.n)
            end
            return {
                F.HookLevel("reset", "dw_coins_reset", preserve),
                F.HookLevel("resetLevelStateViaCheckpoint", "dw_coins_checkpoint", preserve),
            }
        end,
    })
end

return CoinsInPractice
