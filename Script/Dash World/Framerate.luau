local genv = (typeof(getgenv) == "function" and getgenv())
    or (typeof(_G) == "table" and _G)
    or {}

local UI = genv.GDH_UI
if typeof(UI) ~= "table" then
    return
end

local Theme = UI.Theme
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local runtime: any = nil
local wrappersReady = false
local originalAudioPitch: any = nil

local speed = { value = 1, enabled = false }
local speedAudio = { enabled = false }
local characterSpeed = {
    humanoid = nil,
    walkSpeed = nil,
}

local Save = nil
local SaveImport = genv.Import
if typeof(SaveImport) == "function" then
    pcall(function()
        Save = SaveImport("Function/Save")
    end)
end
if Save == nil then
    Save = genv.GDH_Save
end

local function S(n: number): number
    return math.floor(n * (Theme.ScreenScale or 1) + 0.5)
end

local Boot = nil
do
    local okBoot, moduleValue = pcall(function()
        local import = genv.Import
        return import and import("Dash World/Features/DWBoot.luau") or nil
    end)
    if okBoot and typeof(moduleValue) == "table" then
        Boot = moduleValue
    end
end

local U = nil
if type(Boot) == "table" and type(Boot.Get) == "function" then
    U = Boot.Get()
end
if type(U) ~= "table" then
    local okUtil, moduleValue = pcall(function()
        local import = genv.Import
        return import and import("Dash World/Features/DWUtil.luau") or nil
    end)
    if okUtil and typeof(moduleValue) == "table" then
        U = moduleValue
    end
end

local baseSpeed: number? = nil
local speedHookHandle: (() -> ())? = nil
local hookedLevel: any = nil
local watchedLevel: any = nil

local function getLevel(): any?
    if type(U) ~= "table" or type(U.GetLevel) ~= "function" then
        return nil
    end
    local ok, level = pcall(U.GetLevel)
    if ok and type(level) == "table" then
        return level
    end
    return nil
end

local function nativeSpeed(level: any): number?
    local ok, value = pcall(function()
        return level:getGameplaySpeed()
    end)
    if ok and type(value) == "number" and value > 0 then
        return value
    end
    local raw = tonumber(level.levelSpeed)
    if raw ~= nil and raw > 0 then
        return raw
    end
    return nil
end

local function updatePlayersVelocity(level: any)
    if type(level.Players) ~= "table" then
        return
    end
    for _, player in ipairs(level.Players) do
        if type(player) == "table" then
            pcall(function()
                player:UpdateVelocityX()
            end)
        end
    end
end

local function detachSpeedHook()
    if speedHookHandle ~= nil then
        pcall(speedHookHandle)
        speedHookHandle = nil
    end
    hookedLevel = nil
end

local function attachSpeedHook(level: any)
    if type(U) ~= "table" or type(U.Hook) ~= "function" then
        return
    end
    if speedHookHandle ~= nil and hookedLevel == level then
        return
    end
    if speedHookHandle ~= nil then
        pcall(speedHookHandle)
        speedHookHandle = nil
    end
    local handle = U.Hook(level, "setGameplaySpeed", "dw_fr_speed", function(nextHook, self, ...)
        local results = table.pack(nextHook(self, ...))
        if speed.enabled and type(self) == "table" then
            local native = baseSpeed or nativeSpeed(self)
            if native ~= nil then
                baseSpeed = native
                pcall(function()
                    self.levelSpeed = native * math.max(0.001, tonumber(speed.value) or 1)
                end)
                updatePlayersVelocity(self)
            end
        end
        return table.unpack(results, 1, results.n)
    end)
    if type(handle) == "function" then
        speedHookHandle = handle
        hookedLevel = level
    end
end

local function resetGameSpeed(): ()
    local level = getLevel()
    if type(level) == "table" and baseSpeed ~= nil then
        pcall(function()
            level.levelSpeed = baseSpeed
        end)
        updatePlayersVelocity(level)
    end
    baseSpeed = nil
    detachSpeedHook()
end

local function applyGameSpeed(): ()
    if not speed.enabled then
        resetGameSpeed()
        return
    end
    local level = getLevel()
    if type(level) ~= "table" then
        return
    end
    if baseSpeed == nil then
        baseSpeed = nativeSpeed(level)
    end
    if baseSpeed == nil then
        return
    end
    local multiplier = math.max(0.001, tonumber(speed.value) or 1)
    pcall(function()
        level.levelSpeed = baseSpeed * multiplier
    end)
    updatePlayersVelocity(level)
    attachSpeedHook(level)
end

local function isTypingForShortcuts(): boolean
    local keyboard = genv.GDH_Keyboard
    if typeof(keyboard) == "table" and typeof(keyboard.IsTyping) == "function" then
        local ok, result = pcall(keyboard.IsTyping)
        if ok then
            return result == true
        end
    end
    return game:GetService("UserInputService"):GetFocusedTextBox() ~= nil
end

local framerateWindow = UI:CreateWindow({
    Title = "Framerate",
    Order = 9997,
    AutoHeight = true,
    Searchable = false,
    Keybindable = false,
    Size = UDim2.fromOffset(S(202), S(305)),
})

local fps = { value = 240, enabled = false, baseline = nil }
local tps = { value = 240, enabled = false }
local lockDelta = { value = 240, enabled = false }
local pitch = { value = 0, enabled = false }
local syncTpsWithLock = true
if Save ~= nil then
    local savedSync = Save.ToggleState("Framerate::Sync TPS with Lock DT", "Global")
    if savedSync ~= nil then
        syncTpsWithLock = savedSync
    end
end

local PITCH_EFFECT_NAME = "GDHPitchShift"

local tpsSlider: Frame? = nil
local lockSlider: Frame? = nil

local function setFpsCap(cap: number): boolean
    if type(setfpscap) == "function" then
        local ok = pcall(setfpscap :: any, cap)
        if ok then
            return true
        end
    end
    if type(setfps) == "function" then
        local ok = pcall(setfps :: any, cap)
        if ok then
            return true
        end
    end
    return false
end

local function getFpsCap(): number?
    if type(getfpscap) == "function" then
        local ok, value = pcall(function()
            return (getfpscap :: any)()
        end)
        if ok and type(value) == "number" then
            return value
        end
    end
    return nil
end

local function refreshSpeedAudio(): ()
    applyGameSpeed()
end

local function applyPitchToSound(sound: Sound)
    local existing = sound:FindFirstChild(PITCH_EFFECT_NAME)
    if pitch.enabled and pitch.value ~= 0 then
        local octave = 2 ^ (pitch.value / 12)
        octave = math.clamp(octave, 0.5, 2)
        if existing == nil then
            local effect = Instance.new("PitchShiftSoundEffect")
            effect.Name = PITCH_EFFECT_NAME
            effect.Octave = octave
            effect.Parent = sound
        elseif existing:IsA("PitchShiftSoundEffect") then
            existing.Octave = octave
        end
    elseif existing ~= nil then
        existing:Destroy()
    end
end

local function refreshPitch()
    for _, descendant in game:GetDescendants() do
        if descendant:IsA("Sound") then
            applyPitchToSound(descendant)
        end
    end
end

local function applySpeed(): ()
    if not speed.enabled then
        resetGameSpeed()
        return
    end
    if getLevel() == nil then
        resetGameSpeed()
        return
    end
    applyGameSpeed()
end

local speedWatchTimer = 0
local speedWatchConn: RBXScriptConnection? = nil

local function stopSpeedWatch(): ()
    if speedWatchConn ~= nil then
        speedWatchConn:Disconnect()
        speedWatchConn = nil
    end
    speedWatchTimer = 0
end

local function startSpeedWatch(): ()
    if speedWatchConn ~= nil then
        return
    end
    speedWatchConn = RunService.Heartbeat:Connect(function(dt: number)
        speedWatchTimer += dt
        if speedWatchTimer < 0.2 then
            return
        end
        speedWatchTimer = 0
        if not speed.enabled then
            resetGameSpeed()
            return
        end
        local level = getLevel()
        if type(level) ~= "table" then
            return
        end
        if watchedLevel ~= level then
            resetGameSpeed()
            watchedLevel = level
        end
        applyGameSpeed()
    end)
end

local respawnConn = Players.LocalPlayer.CharacterAdded:Connect(function()
    if speed.enabled then
        task.defer(applySpeed)
    end
end)

local soundWatchConn: RBXScriptConnection? = nil

local function stopSoundWatch(): ()
    if soundWatchConn ~= nil then
        soundWatchConn:Disconnect()
        soundWatchConn = nil
    end
end

local function startSoundWatch(): ()
    if soundWatchConn ~= nil then
        return
    end
    soundWatchConn = game.DescendantAdded:Connect(function(descendant)
        if not descendant:IsA("Sound") then
            return
        end
        task.defer(function()
            if typeof(descendant) ~= "Instance" then
                return
            end
            if pitch.enabled then
                applyPitchToSound(descendant :: Sound)
            end
        end)
    end)
end

local function sliderLabelOf(sliderRow: Frame?): TextLabel?
    if sliderRow == nil then
        return nil
    end
    local pill = sliderRow:FindFirstChild("Pill")
    if pill == nil then
        return nil
    end
    local label = pill:FindFirstChild("Value")
    if label and label:IsA("TextLabel") then
        return label :: TextLabel
    end
    return nil
end

local function setSliderText(sliderRow: Frame?, text: string)
    local label = sliderLabelOf(sliderRow)
    if label ~= nil then
        label.Text = text
    end
end

framerateWindow:AddSlider({
    Suffix = " FPS",
    Min = 1,
    Max = math.huge,
    Increment = 1,
    Precision = 2,
    Default = 240,
    Toggle = true,
    ToggleDefault = true,
    ToggleCallback = function(enabled: boolean)
        fps.enabled = enabled
        if enabled then
            if fps.baseline == nil then
                fps.baseline = getFpsCap()
            end
            setFpsCap(fps.value)
        else
            local restore = if fps.baseline ~= nil then fps.baseline else 0
            setFpsCap(restore)
        end
    end,
    Callback = function(value: number)
        fps.value = value
        if fps.enabled then
            setFpsCap(value)
        end
    end,
})

local lastTpsWarn = 0
tpsSlider = framerateWindow:AddSlider({
    Suffix = " TPS",
    Min = 1,
    Max = math.huge,
    Increment = 1,
    Precision = 2,
    Default = 240,
    Toggle = true,
    ToggleDefault = false,
    ToggleCallback = function(enabled: boolean)
        tps.enabled = enabled
    end,
    Callback = function(value: number)
        tps.value = value
        if value < 240 then
            local now = os.clock()
            if now - lastTpsWarn > 2 then
                lastTpsWarn = now
            end
        end
        if syncTpsWithLock then
            lockDelta.value = value
            setSliderText(lockSlider, string.format("LockDT: %.2f FPS", lockDelta.value))
            if Save ~= nil then
                Save.SetSlider("Framerate::LockDT", value, "Global")
            end
        end
    end,
})

framerateWindow:AddSeparator()

lockSlider = framerateWindow:AddSlider({
    Name = "LockDT",
    Suffix = " FPS",
    Min = 1,
    Max = math.huge,
    Increment = 1,
    Precision = 2,
    Default = 240,
    Callback = function(value: number)
        lockDelta.value = value
        if syncTpsWithLock then
            tps.value = value
            setSliderText(tpsSlider, string.format("%.2f TPS", tps.value))
            if Save ~= nil then
                Save.SetSlider("Framerate::Slider2", value, "Global")
            end
        end
    end,
})

framerateWindow:AddToggle({
    Name = "Lock Delta Enabled",
    Default = false,
    Callback = function(state)
        lockDelta.enabled = state
    end,
})

framerateWindow:AddSeparator()

local audioScanClock = 0
local speedSlider: Frame? = framerateWindow:AddSlider({
    Name = "Speed",
    Suffix = "x",
    Min = 0,
    Max = 500,
    Increment = 0.01,
    Precision = 2,
    Default = 1,
    Toggle = true,
    ToggleDefault = false,
    ToggleCallback = function(enabled: boolean)
        speed.enabled = enabled
        if enabled then
            watchedLevel = getLevel()
            startSpeedWatch()
        else
            stopSpeedWatch()
        end
        applySpeed()
        task.defer(applySpeed)
    end,
    Callback = function(value: number)
        speed.value = value
        if speed.enabled then
            applyGameSpeed()
            local now = os.clock()
            if now - audioScanClock > 0.25 then
                audioScanClock = now
                refreshSpeedAudio()
            end
        end
    end,
})

do
    local actions = genv.GDH_KeybindActions
    if typeof(actions) ~= "table" then
        actions = {}
        genv.GDH_KeybindActions = actions
    end

    local function switchApi(): any
        local row = speedSlider :: Frame?
        if row == nil then
            return nil
        end
        local switch = (row :: Frame):FindFirstChild("Switch")
        if switch == nil then
            return nil
        end
        local apis = genv.GDH_ToggleRowApis
        if typeof(apis) ~= "table" then
            return nil
        end
        return apis[switch]
    end

    local function refreshSpeedLabel()
        if speedSlider ~= nil then
            setSliderText(speedSlider :: Frame, string.format("Speed: %.2fx", speed.value))
        end
    end

    local function adjustSpeedBy(delta: number): boolean
        local nextValue = math.clamp(speed.value + delta, 0, 500)
        if nextValue == speed.value then
            return false
        end
        speed.value = nextValue
        if speed.enabled then
            applyGameSpeed()
        end
        refreshSpeedLabel()
        return true
    end

    table.insert(actions, {
        Id = "Framerate::Speedhack",
        Module = "Framerate",
        Name = "Speedhack",
        Default = nil,
        Callback = function()
            local api = switchApi()
            if api ~= nil then
                api.SetState(not api.GetState())
            end
        end,
    })
    table.insert(actions, {
        Id = "Framerate::Speedhack +0.05x",
        Module = "Framerate",
        Name = "Speedhack +0.05x",
        Default = nil,
        Callback = function()
            adjustSpeedBy(0.05)
        end,
    })
    table.insert(actions, {
        Id = "Framerate::Speedhack -0.05x",
        Module = "Framerate",
        Name = "Speedhack -0.05x",
        Default = nil,
        Callback = function()
            adjustSpeedBy(-0.05)
        end,
    })

    local UserInputService = game:GetService("UserInputService")
    local speedShortcutConn = UserInputService.InputBegan:Connect(function(input)
        if isTypingForShortcuts() then
            return
        end
        if input.UserInputType ~= Enum.UserInputType.Keyboard then
            return
        end
        if input.KeyCode == Enum.KeyCode.Plus or input.KeyCode == Enum.KeyCode.KeypadPlus then
            adjustSpeedBy(0.05)
        elseif input.KeyCode == Enum.KeyCode.Minus or input.KeyCode == Enum.KeyCode.KeypadMinus then
            adjustSpeedBy(-0.05)
        end
    end)
end

local pitchScanClock = 0
framerateWindow:AddSlider({
    Name = "Pitch",
    Suffix = " ST",
    Min = -24,
    Max = 24,
    Increment = 1,
    Precision = 0,
    Default = 0,
    Toggle = true,
    ToggleDefault = false,
    ToggleCallback = function(enabled: boolean)
        pitch.enabled = enabled
        if enabled then
            startSoundWatch()
        else
            stopSoundWatch()
        end
        refreshPitch()
    end,
    Callback = function(value: number)
        pitch.value = value
        local now = os.clock()
        if now - pitchScanClock > 0.1 then
            pitchScanClock = now
            refreshPitch()
        end
    end,
})

framerateWindow:AddToggle({
    Name = "Speedhack Audio",
    Default = false,
    Callback = function(state)
        speedAudio.enabled = state
        refreshSpeedAudio()
    end,
})

framerateWindow:AddSeparator()

framerateWindow:AddToggle({
    Name = "Vertical Sync",
    Default = false,
    Callback = function(_state)
    end,
})

framerateWindow:AddToggle({
    Name = "Real Time (Lock Delta)",
    Default = true,
    Callback = function(_state)
    end,
})

framerateWindow:AddToggle({
    Name = "Sync TPS with Lock DT",
    Default = true,
    Callback = function(state)
        syncTpsWithLock = state
        if state then
            lockDelta.value = tps.value
            setSliderText(lockSlider, string.format("LockDT: %.2f FPS", lockDelta.value))
            if Save ~= nil then
                Save.SetSlider("Framerate::LockDT", tps.value, "Global")
            end
        end
    end,
})

fps.enabled = true
if fps.baseline == nil then
    fps.baseline = getFpsCap()
end
task.defer(function()
    if fps.enabled then
        setFpsCap(fps.value)
    end
end)
