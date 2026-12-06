local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local U = nil
local F = nil

local function genvOf()
    return (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
end

local function load()
    local env = genvOf()
    local import = env.Import or env.import
    if type(import) == "function" then
        local okUtil, util = pcall(import, "Dash World/Features/DWUtil.luau")
        if okUtil and type(util) == "table" then
            U = U or util
        end
        local okFactory, factory = pcall(import, "Dash World/Features/DWFactory.luau")
        if okFactory and type(factory) == "table" then
            F = F or factory
        end
    end
    if U == nil or F == nil then
        local modules = env.GDH_MODULES
        local function module(path)
            local factory = type(modules) == "table" and modules[path] or nil
            if type(factory) ~= "function" then
                return nil
            end
            local ok, result = pcall(factory)
            return ok and result or nil
        end
        U = U or module("Script/Dash World/Features/DWUtil.luau")
        F = F or module("Script/Dash World/Features/DWFactory.luau")
    end
end
load()

local Noclip = {}
local FEATURE = "Noclip"

local function setting(key, default)
    if type(U) == "table" and type(U.GetSetting) == "function" then
        local ok, value = pcall(U.GetSetting, FEATURE, key, default)
        if ok and value ~= nil then
            return value
        end
    end
    local store = genvOf().GDH_HACK_SETTINGS_STATE
    local state = type(store) == "table" and store[string.lower(FEATURE)] or nil
    if type(state) == "table" and state[key] ~= nil then
        return state[key]
    end
    return default
end

local function flag(key, default)
    return setting(key, default) == true
end

local function number(key, default, min, max)
    local value = tonumber(setting(key, default))
    if value == nil then
        value = default
    end
    if min ~= nil and max ~= nil then
        value = math.clamp(value, min, max)
    end
    return value
end

local DEFAULT_TINT = Color3.fromRGB(255, 0, 0)

local LEAVE_GRACE = 0.06

function Noclip.Setup(window)
    if not F or not U then
        return
    end

    local stats = {
        frames = 0,
        deaths = 0,
        episodes = 0,
        blockedTick = false,
        attempts = nil,
    }
    local inHazard = false
    local lastHazardAt = -math.huge

    local tintGui = nil
    local tintFrame = nil
    local tintTween = nil

    local function accuracy()
        if stats.frames <= 0 then
            return 100
        end
        return (1 - stats.deaths / stats.frames) * 100
    end

    local function publishDeathCount()
        local env = genvOf()
        env.GDH_DW_NoclipDeaths = stats.episodes
        env.GDH_DW_NoclipAccuracy = accuracy()
    end

    local function hideTint()
        if tintTween then
            pcall(function()
                tintTween:Cancel()
            end)
            tintTween = nil
        end
        if tintFrame and tintFrame.Parent then
            tintFrame.BackgroundTransparency = 1
            tintFrame.Visible = false
        end
    end

    local function reset()
        stats.frames = 0
        stats.deaths = 0
        stats.episodes = 0
        stats.blockedTick = false
        inHazard = false
        lastHazardAt = -math.huge
        hideTint()
        publishDeathCount()
    end

    local function ensureTintFrame()
        if not flag("tint_on_death", true) then
            return nil
        end

        local player = Players.LocalPlayer
        local gui = player and player:FindFirstChildOfClass("PlayerGui")
        if not gui then
            return nil
        end
        if not tintGui or tintGui.Parent ~= gui then
            if tintGui then
                pcall(function()
                    tintGui:Destroy()
                end)
            end
            tintGui = Instance.new("ScreenGui")
            tintGui.Name = "GDHNoclipDeathTint"
            tintGui.IgnoreGuiInset = true
            tintGui.ResetOnSpawn = false
            tintGui.DisplayOrder = 10000
            tintGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

            tintFrame = Instance.new("Frame")
            tintFrame.Name = "Tint"
            tintFrame.BorderSizePixel = 0
            tintFrame.Size = UDim2.fromScale(1, 1)
            tintFrame.Position = UDim2.fromScale(0, 0)
            tintFrame.BackgroundColor3 = DEFAULT_TINT
            tintFrame.BackgroundTransparency = 1
            tintFrame.ZIndex = 10000
            tintFrame.Parent = tintGui

            tintGui.Parent = gui
        end
        if not tintFrame or not tintFrame.Parent then
            return nil
        end
        return tintFrame
    end

    local function holdTint()
        local frame = ensureTintFrame()
        if not frame then
            return
        end

        if tintTween then
            pcall(function()
                tintTween:Cancel()
            end)
            tintTween = nil
        end

        local opacity = number("tint_opacity", 100, 0, 255)

        frame.BackgroundColor3 = DEFAULT_TINT
        frame.BackgroundTransparency = 1 - opacity / 255
        frame.Visible = true
    end

    local function fadeTintOut()
        if not tintFrame or not tintFrame.Parent or not tintFrame.Visible then
            return
        end

        if tintTween then
            pcall(function()
                tintTween:Cancel()
            end)
            tintTween = nil
        end

        local fade = number("tint_fade", 0.35, 0, 1)
        if fade <= 0 then
            tintFrame.BackgroundTransparency = 1
            tintFrame.Visible = false
            return
        end

        local tween = TweenService:Create(
            tintFrame,
            TweenInfo.new(fade, Enum.EasingStyle.Linear),
            { BackgroundTransparency = 1 }
        )
        tintTween = tween
        tween.Completed:Connect(function()
            if tintTween == tween then
                tintTween = nil
            end
            if tintFrame and tintFrame.Parent then
                tintFrame.Visible = false
            end
        end)
        tween:Play()
    end

    local function flashTint()
        holdTint()
        fadeTintOut()
    end

    local function destroyTint()
        if tintTween then
            pcall(function()
                tintTween:Cancel()
            end)
            tintTween = nil
        end
        if tintGui then
            pcall(function()
                tintGui:Destroy()
            end)
        end
        tintGui = nil
        tintFrame = nil
    end

    local function playerIndex(level)
        local players = rawget(level, "Players")
        local count = type(players) == "table" and #players or 0
        if count <= 1 then
            return 1
        end
        local hint = tonumber(rawget(level, "player_responsible_death"))
        if hint ~= 1 and hint ~= 2 then
            hint = tonumber(rawget(level, "player_death_responsible"))
        end
        if hint == 1 or hint == 2 then
            return hint
        end
        return nil
    end

    local function protects(level)
        local index = playerIndex(level)
        if index == 1 then
            return flag("p1", true)
        end
        if index == 2 then
            return flag("p2", true)
        end
        return flag("p1", true) and flag("p2", true)
    end

    local function isLevelPaused(level)
        return rawget(level, "paused") == true
            or rawget(level, "isPaused") == true
            or rawget(level, "_paused") == true
    end

    local function clearPlayerDied(level)
        local players = rawget(level, "Players")
        if type(players) ~= "table" then
            return
        end
        local index = playerIndex(level)
        if index == 1 or index == 2 then
            local p = players[index]
            if type(p) == "table" and p.died == true then
                p.died = false
            end
            return
        end
        for _, p in ipairs(players) do
            if type(p) == "table" and p.died == true then
                p.died = false
            end
        end
    end

    local function deathLimitReached()
        if not flag("limit_deaths", false) then
            return false
        end
        local maxDeaths = math.max(0, math.floor(number("limit_deaths_val", 5, 0, 100)))
        return stats.episodes + 1 >= maxDeaths
    end

    local function accuracyLimitReached()
        if not flag("limit_acc", false) then
            return false
        end
        return accuracy() < number("limit_acc_val", 80, 0, 100)
    end

    local function leaveHazardIfQuiet(now)
        if inHazard and (now - lastHazardAt) > LEAVE_GRACE then
            inHazard = false
            fadeTintOut()
        end
    end

    local function tick(level)
        local attempts = tonumber(rawget(level, "attempts"))
        if attempts ~= nil and attempts ~= stats.attempts then
            reset()
            stats.attempts = attempts
        end
        if isLevelPaused(level) or rawget(level, "dead") == true or rawget(level, "completed") == true then
            return
        end
        leaveHazardIfQuiet(os.clock())
        stats.frames += 1
        if stats.blockedTick then
            stats.blockedTick = false
            stats.deaths += 1
        end
        publishDeathCount()
    end

    F.Toggle(window, {
        Name = "Noclip",
        Default = false,
        Cheating = true,
        Description = "Hazard deaths are rejected at the level's own death gate; the tint, accuracy and death limits stay live",
        Settings = {
            { Kind = "Toggle", Text = "Tint On Death", Key = "tint_on_death", Default = true },
            { Kind = "Int", Text = "Tint Opacity", Key = "tint_opacity", Min = 0, Max = 255, Default = 100 },
            { Kind = "Float", Text = "Tint Fade", Key = "tint_fade", Min = 0, Max = 1, Increment = 0.01, Precision = 2, Default = 0.35 },
            { Kind = "Separator" },
            { Kind = "Toggle", Text = "Player 1", Key = "p1", Default = true },
            { Kind = "Toggle", Text = "Player 2", Key = "p2", Default = true },
            { Kind = "Separator" },
            { Kind = "Toggle", Text = "Limit Accuracy", Key = "limit_acc", Default = false },
            { Kind = "Float", Text = "Min Accuracy", Key = "limit_acc_val", Min = 0, Max = 100, Increment = 0.5, Precision = 1, Suffix = "%", Default = 80 },
            { Kind = "Separator" },
            { Kind = "Toggle", Text = "Limit Deaths", Key = "limit_deaths", Default = false },
            { Kind = "Int", Text = "Max Deaths", Key = "limit_deaths_val", Min = 0, Max = 100, Default = 5 },
        },
        OnEnable = function()
            reset()
            local level = U.GetLevel()
            if type(level) == "table" then
                stats.attempts = tonumber(rawget(level, "attempts"))
            end
            return {
                destroyTint,
                F.Heartbeat(function()
                    local current = U.GetLevel()
                    if type(current) == "table" then
                        tick(current)
                    end
                end),
                F.HookLevel("didPlayerDie", "dw_noclip_gate", function(original, current, ...)
                    if type(current) ~= "table" then
                        return original(current, ...)
                    end
                    if isLevelPaused(current) then
                        return false
                    end
                    if rawget(current, "dead") == true or rawget(current, "completed") == true then
                        return original(current, ...)
                    end
                    local now = os.clock()
                    local died = original(current, ...)
                    if not died then
                        leaveHazardIfQuiet(now)
                        return false
                    end
                    if not protects(current) then
                        return true
                    end

                    lastHazardAt = now
                    if inHazard then
                        stats.blockedTick = true
                        clearPlayerDied(current)
                        return false
                    end
                    if deathLimitReached() or accuracyLimitReached() then
                        stats.episodes += 1
                        publishDeathCount()
                        flashTint()
                        return true
                    end
                    inHazard = true
                    stats.episodes += 1
                    publishDeathCount()
                    stats.blockedTick = true
                    clearPlayerDied(current)
                    holdTint()
                    return false
                end),
                F.HookPlayer("StartDisappearing", "dw_noclip_blink_start", function()
                    return U.BLOCK
                end),
                F.HookPlayer("TickDisappearing", "dw_noclip_blink_tick", function()
                    return U.BLOCK
                end),
                F.OnLevel(function(current)
                    reset()
                    if type(current) == "table" then
                        stats.attempts = tonumber(rawget(current, "attempts"))
                    end
                end),
            }
        end,
    })
end

return Noclip
