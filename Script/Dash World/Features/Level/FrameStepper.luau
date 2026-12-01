local UserInputService = game:GetService("UserInputService")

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

local FrameStepper = {}

local DEFAULT_BINDS = {
    step = { Key = Enum.KeyCode.G, Mods = {} },
    multi = { Key = Enum.KeyCode.G, Mods = { "Ctrl" } },
    pause = { Key = Enum.KeyCode.H, Mods = {} },
    back = { Key = Enum.KeyCode.F, Mods = {} },
}

local binds = nil
local function ensureBinds()
    if type(binds) == "table" then
        return binds
    end
    binds = genv.GDH_FRAME_STEPPER_BINDS
    if type(binds) ~= "table" then
        binds = {}
        genv.GDH_FRAME_STEPPER_BINDS = binds
    end
    for id, default in pairs(DEFAULT_BINDS) do
        if type(binds[id]) ~= "table" then
            binds[id] = { Key = default.Key, Mods = {} }
            for index, mod in ipairs(default.Mods) do
                binds[id].Mods[index] = mod
            end
        end
    end
    return binds
end

function FrameStepper.Setup(window)
    if not F then
        return
    end

    local ui = genv.GDH_UI
    local Keybind = type(ui) == "table" and type(ui.Widget) == "table" and ui.Widget.Keybind or nil
    local enabled = false
    local recording = nil
    local keybindRow = nil
    local keybindRowsBuilt = false
    local history = {}
    local cursor = 0
    local lastTicks = nil
    local pausedByFeature = false

    local function bindText(bind)
        if type(Keybind) ~= "table" or type(bind) ~= "table" or bind.Key == nil then
            return "None"
        end
        return Keybind.BindLabel(bind.Key, bind.Mods)
    end

    local function modsFromLabel(text, code)
        local mods = {}
        if type(text) ~= "string" or typeof(code) ~= "EnumItem" then
            return mods
        end
        local suffix = "+" .. code.Name
        if text:sub(-#suffix) ~= suffix then
            return mods
        end
        local prefix = text:sub(1, #text - #suffix)
        for part in string.gmatch(prefix, "[^%+]+") do
            if part ~= "" then
                mods[#mods + 1] = part
            end
        end
        return mods
    end

    local function buildKeybindRows(row)
        if type(Keybind) ~= "table" then
            return
        end
        local popups = genv.GDH_SHOW_POPUPS
        local popup = type(popups) == "table" and popups[row] or nil
        if type(popup) ~= "table" or type(popup.AddKeybind) ~= "function" then
            return
        end
        local activeBinds = ensureBinds()
        for index, def in ipairs({
            { id = "step", label = "Step" },
            { id = "multi", label = "Multi-Step" },
            { id = "pause", label = "Pause" },
            { id = "back", label = "Back" },
        }) do
            local id = def.id
            local pill = nil
            pill = U.Safe(function()
                return popup:AddKeybind({
                    Label = def.label,
                    Key = bindText(activeBinds[id]),
                    Callback = function(code)
                        if code == nil then
                            activeBinds[id] = nil
                        else
                            local mods = Keybind.HeldModifiers()
                            if #mods == 0 and typeof(pill) == "Instance" then
                                local api = Keybind.PillApis[pill]
                                if type(api) == "table" and type(api.GetKeyText) == "function" then
                                    local okText, text = pcall(api.GetKeyText)
                                    if okText and type(text) == "string" then
                                        mods = modsFromLabel(text, code)
                                    end
                                end
                            end
                            activeBinds[id] = { Key = code, Mods = mods }
                        end
                        recording = nil
                    end,
                })
            end)
            if typeof(pill) == "Instance" then
                pcall(function()
                    pill.LayoutOrder = -100 + index
                end)
                pcall(function()
                    pill.Activated:Connect(function()
                        if recording == nil then
                            recording = id
                        end
                    end)
                end)
            end
        end
        pcall(function()
            local separator = popup:AddSeparator()
            if typeof(separator) == "Instance" then
                separator.LayoutOrder = -1
            end
        end)
        local scale = type(ui) == "table" and type(ui.Theme) == "table" and ui.Theme.ScreenScale or 1
        pcall(function()
            popup.Root.Size = UDim2.fromOffset(
                math.floor(240 * scale + 0.5),
                math.floor(310 * scale + 0.5))
        end)
        pcall(function()
            popup:FitContentWidth()
        end)
        keybindRowsBuilt = true
    end

    local function tryBuildKeybindRows()
        if keybindRowsBuilt or keybindRow == nil then
            return
        end
        buildKeybindRows(keybindRow)
    end

    local function readInt(key, fallback)
        local value = U.GetSetting("Frame Stepper", key, fallback)
        if type(value) ~= "number" or value < 1 then
            return fallback
        end
        return math.floor(value + 0.5)
    end

    local function ensurePaused(level)
        if type(level) ~= "table" or type(level.pause) ~= "function" then
            return false
        end
        if level.paused ~= true then
            level:pause()
            pausedByFeature = true
        end
        return true
    end

    local function togglePause()
        local level = U.GetLevel()
        if type(level) ~= "table" then
            return
        end
        if level.paused == true then
            if type(level.resume) == "function" then
                level:resume()
            end
            pausedByFeature = false
        elseif type(level.pause) == "function" then
            level:pause()
            pausedByFeature = true
        end
    end

    local function capture(level)
        local player = U.GetPlayer()
        if type(level) ~= "table" or type(player) ~= "table" then
            return
        end
        local ticks = level.ticks
        if type(ticks) ~= "number" or lastTicks == ticks then
            return
        end
        if cursor < #history then
            for index = #history, cursor + 1, -1 do
                history[index] = nil
            end
        end
        lastTicks = ticks
        local position = U.Safe(function()
            return player:getWorldPosition()
        end)
        if typeof(position) ~= "Vector3" then
            position = player.position
        end
        local snapshot = U.Safe(function()
            return level:saveCurrentLevelState()
        end)
        history[#history + 1] = {
            ticks = ticks,
            percentage = level.percentage,
            position = position,
            velocityX = player.velocityX,
            velocityY = player.velocityY,
            gravity = player.gravity,
            rotationVelocity = player.rotationVelocity,
            isMini = player.isMini,
            gamemode = player.gamemode,
            died = player.died,
            inGameplayFrame = player._inGameplayFrame,
            frame = U.Safe(function()
                return player:getGameplayFrame()
            end),
            snapshot = snapshot,
        }
        cursor = #history
        local limit = readInt("back_frames", 240)
        while #history > limit do
            table.remove(history, 1)
            cursor -= 1
        end
    end

    local function stepForward(amount)
        local level = U.GetLevel()
        if type(level) ~= "table" or type(level.runStep) ~= "function" or type(level.resume) ~= "function" then
            return
        end
        if not ensurePaused(level) then
            return
        end
        local dt = type(level.tick_rate) == "number" and level.tick_rate or (1 / 240)
        capture(level)
        level:resume()
        for _ = 1, amount do
            level:runStep(dt)
            capture(level)
        end
        level:pause()
    end

    local function stepBackward()
        if U.GetSetting("Frame Stepper", "backward", true) ~= true then
            return
        end
        local level = U.GetLevel()
        local player = U.GetPlayer()
        if type(level) ~= "table" or type(player) ~= "table" or cursor <= 1 then
            return
        end
        if not ensurePaused(level) then
            return
        end
        local wasPaused = level.paused == true
        cursor -= 1
        local state = history[cursor]
        if type(state) ~= "table" then
            return
        end
        if type(state.snapshot) == "table" and type(level.loadLevelState) == "function" then
            U.Safe(function()
                level:loadLevelState(state.snapshot)
            end)
            player = U.GetPlayer() or player
        end
        if type(player) == "table" then
            if type(state.frame) == "number" and type(player.setGameplayFrame) == "function" then
                pcall(function()
                    player:setGameplayFrame(state.frame)
                end)
            end
            player._inGameplayFrame = state.inGameplayFrame
            if typeof(state.position) == "Vector3" then
                player.position = state.position
                pcall(function()
                    player:setWorldPosition(state.position)
                end)
            end
            player.velocityX = state.velocityX
            player.velocityY = state.velocityY
            player.gravity = state.gravity
            player.rotationVelocity = state.rotationVelocity
            player.isMini = state.isMini
            player.gamemode = state.gamemode
            player.died = state.died
        end
        level.ticks = state.ticks
        level.percentage = state.percentage
        if wasPaused and type(level.pause) == "function" then
            pcall(function()
                level:pause()
            end)
        end
        lastTicks = state.ticks
    end

    local function createInput()
        return UserInputService.InputBegan:Connect(function(inputObject)
        if not enabled then
            return
        end
        if recording ~= nil then
            if inputObject.UserInputType == Enum.UserInputType.MouseButton1 then
                recording = nil
            end
            return
        end
        if inputObject.UserInputType ~= Enum.UserInputType.Keyboard then
            return
        end
        local focused = UserInputService:GetFocusedTextBox()
        if focused ~= nil and focused.TextEditable ~= false then
            return
        end
        if not enabled or type(Keybind) ~= "table" then
            return
        end
        local code = inputObject.KeyCode
        local mods = Keybind.HeldModifiers()
        local activeBinds = ensureBinds()
        local order = { "step", "multi", "pause", "back" }
        local matched = nil
        for _, id in ipairs(order) do
            local bind = activeBinds[id]
            if type(bind) == "table" and bind.Key == code and Keybind.ModsEqual(bind.Mods, mods) then
                matched = id
                break
            end
        end
        if matched == nil then
            for _, id in ipairs(order) do
                local bind = activeBinds[id]
                if type(bind) == "table" and bind.Key == code and (type(bind.Mods) ~= "table" or #bind.Mods == 0) then
                    matched = id
                    break
                end
            end
        end
        if matched == "step" then
            stepForward(1)
        elseif matched == "multi" then
            stepForward(readInt("multi_step", 5))
        elseif matched == "pause" then
            togglePause()
        elseif matched == "back" then
            stepBackward()
        end
        end)
    end

    local toggle = F.Toggle(window, {
        Name = "Frame Stepper",
        Default = false,
        Description = "Allows forwards and backwards stepping frame-by-frame",
        Cheating = true,
        Settings = {
            { Kind = "Int", Text = "Multi-Step Frames Count", Key = "multi_step", Min = 1, Max = 1000, Default = 5, Increment = 1, Precision = 0 },
            { Kind = "Toggle", Text = "Backward Stepping", Key = "backward", Default = true },
            { Kind = "Int", Text = "Back Frames Length", Key = "back_frames", Min = 1, Max = 1000, Default = 240, Increment = 1, Precision = 0 },
        },
        Callback = function(state)
            enabled = state == true
            recording = nil
            tryBuildKeybindRows()
        end,
        OnEnable = function()
            local function reset(level, captureNow)
                table.clear(history)
                cursor = 0
                lastTicks = nil
                if type(level) ~= "table" or captureNow == false then
                    return
                end
                pausedByFeature = false
                capture(level)
                if level.paused ~= true
                    and type(level.resume) == "function"
                    and type(level.runStep) == "function"
                    and type(level.pause) == "function"
                then
                    local dt = type(level.tick_rate) == "number" and level.tick_rate or (1 / 240)
                    local ok = pcall(function()
                        level:resume()
                        level:runStep(dt)
                        level:pause()
                    end)
                    if not ok then
                        pcall(function()
                            level:pause()
                        end)
                    end
                    pausedByFeature = true
                    lastTicks = nil
                    capture(level)
                elseif level.paused ~= true and type(level.pause) == "function" then
                    pcall(function()
                        level:pause()
                    end)
                    pausedByFeature = true
                end
            end
            return {
                createInput(),
                U.WatchLevel(reset),
                function()
                    reset(nil, false)
                    local level = U.GetLevel()
                    if pausedByFeature and type(level) == "table" and type(level.resume) == "function" then
                        pcall(function()
                            level:resume()
                        end)
                    end
                    pausedByFeature = false
                end,
            }
        end,
    })

    keybindRow = toggle.Row
    tryBuildKeybindRows()
    task.defer(tryBuildKeybindRows)
end

return FrameStepper
