local genv = (typeof(getgenv) == "function" and getgenv())
    or (typeof(_G) == "table" and _G)
    or {}

local UI = genv.GDH_UI
local Import = genv.Import
if typeof(UI) ~= "table" or Import == nil then return end

local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local Label = Import("interface/GD/Label")
local Theme = UI.Theme
local Widget = UI.Widget
local ModalListWidget = Import("interface/Pc/Widgets/ModalList")
local TextInputWidget = Import("interface/Pc/Widgets/TextInput")
local ButtonWidget = Import("interface/Pc/Widgets/Button")
if typeof(Label) ~= "table" or typeof(Label.Create) ~= "function" then return end

local Save = genv.GDH_Save
if typeof(Save) ~= "table" then
    local okSave, saveModule = pcall(function()
        return Import("Function/Save.luau")
    end)
    if okSave and typeof(saveModule) == "table" then
        Save = saveModule
    end
end

local U = nil
do
    local okBoot, boot = pcall(function()
        return Import("Dash World/Features/DWBoot.luau")
    end)
    if okBoot and typeof(boot) == "table" and typeof(boot.Get) == "function" then
        local okUtil, util = pcall(boot.Get)
        if okUtil and typeof(util) == "table" then
            U = util
        end
    end
    if typeof(U) ~= "table" then
        local okUtil, util = pcall(function()
            return Import("Dash World/Features/DWUtil.luau")
        end)
        if okUtil and typeof(util) == "table" then
            U = util
        end
    end
end

local function S(value: number): number
    return math.floor(value * (Theme.ScreenScale or 1) + 0.5)
end

local corners = {
    "Top Left", "Top Center", "Top Right",
    "Center Left", "Center Center", "Center Right",
    "Bottom Left", "Bottom Center", "Bottom Right",
}

local templates = {
    { Name = "Attempts", Text = "Attempt {attempt}" },
    { Name = "Best Run", Text = "Best Run: {best_run}" },
    { Name = "Best Time", Text = "Best Time: {best_time}" },
    { Name = "CPS Counter", Text = "{cps}/{cps_high}/{clicks}" },
    { Name = "Cheat Indicator", Text = "•", Type = "CheatIndicator", Transparency = 0 },
    { Name = "Custom text", Text = "Edit me!" },
    { Name = "Date", Text = "{date}" },
    { Name = "Death Counter", Text = "{deaths} Deaths" },
    { Name = "FPS", Text = "{fps} FPS" },
    { Name = "Level Info", Text = "{level_name} by {level_creator}" },
    { Name = "Level ID", Text = "{level_id}" },
    { Name = "Level progress", Text = "{progress}%" },
    { Name = "Noclip Accuracy (%)", Text = "{noclip_accuracy}%", Noclip = true },
    { Name = "Normal Percent", Text = "{normal_percent}%" },
    { Name = "Player 1 Information", Text = "{p1::x}{\\n}{p1::y}{\\n}{p1::y_vel}{\\n}P1Flip: {p1::is_upside_down}" },
    { Name = "Player 2 Information", Text = "{p2::x}{\\n}{p2::y}{\\n}{p2::y_vel}{\\n}P2Flip: {p2::is_upside_down}" },
    { Name = "Practice Percent", Text = "{practice_percent}%" },
    { Name = "Replay Engine State", Text = "{re_state}" },
    { Name = "Session time", Text = "{session_time}" },
    { Name = "Spacing", Text = "SPACING", Type = "Spacing", Size = 10 },
    { Name = "Time (12h)", Text = "{time_12}" },
    { Name = "Time (24h)", Text = "{time_24}" },
}

local names = {}
for _, item in ipairs(templates) do names[#names + 1] = item.Name end

local variables = genv.GDH_LabelVariables
if typeof(variables) ~= "table" then
    variables = {}
    genv.GDH_LabelVariables = variables
end
variables["\\n"] = "\n"

local function render(text: string): string
    return text:gsub("{([^{}]+)}", function(name)
        return variables[name] == nil and "0" or tostring(variables[name])
    end)
end

local records = {}
local currentCorner = "Top Left"
local cornerPadding = 22
local midPadding = 2
local disabled = false
local selected = nil
local serial = 0
local rebuildRows

local inLevel = typeof(U) ~= "table"
local activeLevel = nil
local rainbowHue = 0
local pressedInputs = {}
local clickTimes = {}
local clickCount = 0
local cpsCurrent = 0
local cpsHigh = 0
local bestRunStart = 0
local bestRunEnd = 0
local currentRunStart = 0
local currentRunEnd = 0
local lastLivePercent = 0
local lastDead = false
local pendingRunStart = false
local pendingWaitFrames = 0
local pendingMinLive = 0
local lastPracticeMode = false
local lastNoclipDeaths = 0
local cheatedInCurrentAttempt = false

local function anyCheatActive(): boolean
    local cheats = genv.GDH_DW_CHEATS
    if type(cheats) ~= "table" then
        return false
    end
    for _, active in pairs(cheats) do
        if active == true then
            return true
        end
    end
    return false
end
local sessionStart = os.clock()
local checkpointAnchorPercent: number? = nil
local lastCheckpointAnchorPercent: number? = nil
local checkpointHookLevel: any = nil
local checkpointHookOrig: any = nil
local levelHookCleanups: { (() -> ()) } = {}
local fpsSmoothed = 60
local nextRuntimeUpdate = 0

local function safeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, result = pcall(fn, ...)
    return if ok then result else nil
end

local function numberValue(value: any): number?
    if type(value) == "number" then
        return value
    end
    local ok, result = pcall(tonumber, value)
    return if ok then result else nil
end

local function normalizePercent(value: any): number?
    local n = numberValue(value)
    if n == nil then
        return nil
    end
    if n >= 0 and n <= 1 then
        n *= 100
    end
    return math.clamp(n, 0, 100)
end

local function clampPercent(value: any, fallback: number?): number
    local n = numberValue(value)
    if n == nil then
        return fallback or 0
    end
    return math.clamp(n, 0, 100)
end

local function progressOf(scene: any): any?
    if type(scene) ~= "table" then
        return nil
    end
    local progress = rawget(scene, "_levelProgress")
    if type(progress) == "table" then
        return progress
    end
    local data = rawget(scene, "_levelData")
    if type(data) == "table" then
        local nested = rawget(data, "progress")
        if type(nested) == "table" then
            return nested
        end
    end
    return nil
end

local function livePercent(level: any, scene: any?): number
    if type(level) == "table" and type(level.getPercentage100) == "function" then
        local value = safeCall(function()
            return level:getPercentage100()
        end)
        local n = numberValue(value)
        if n ~= nil then
            return math.clamp(n, 0, 100)
        end
    end
    local n = normalizePercent(type(level) == "table" and rawget(level, "percentage"))
    if n == nil and type(scene) == "table" then
        local progress = progressOf(scene)
        n = normalizePercent(type(progress) == "table" and rawget(progress, "percentage"))
    end
    return n or 0
end

local function isPracticeMode(level: any, scene: any?): boolean
    if type(level) == "table" then
        if rawget(level, "isPracticeEnabled") == true then
            return true
        end
        local ok, v = pcall(function()
            return level.isPracticeEnabled
        end)
        if ok and v == true then
            return true
        end
    end
    if type(scene) == "table" and rawget(scene, "_isPracticeEnabled") == true then
        return true
    end
    local progress = progressOf(scene)
    return type(progress) == "table" and rawget(progress, "practiceEnabled") == true
end

local function practiceStartPercent(level: any, scene: any?): number
    local progress = progressOf(scene)
    local value = normalizePercent(type(progress) == "table" and rawget(progress, "practicePercentage"))
        or normalizePercent(type(level) == "table" and rawget(level, "practicePercentage"))
        or normalizePercent(type(level) == "table" and rawget(level, "practicePercent"))
        or normalizePercent(type(scene) == "table" and rawget(scene, "_practicePercentage"))
        or 0
    return value
end

local function formatBestRun(): string
    return string.format(
        "%d%% - %d%%",
        math.floor(bestRunStart + 0.5),
        math.floor(bestRunEnd + 0.5))
end

local function tryCommitBestRun(fromPercent: number?, toPercent: number?)
    local fromValue = clampPercent(fromPercent, currentRunStart)
    local toValue = clampPercent(toPercent, lastLivePercent)
    local len = math.max(0, toValue - fromValue)
    local bestLen = math.max(0, bestRunEnd - bestRunStart)
    if len > bestLen then
        bestRunStart = fromValue
        bestRunEnd = toValue
    end
    variables.best_run = formatBestRun()
end

local function markPendingRunStart()
    pendingRunStart = true
    pendingWaitFrames = 0
    pendingMinLive = math.huge
end

local function commitCurrentRun()
    tryCommitBestRun(currentRunStart, math.max(currentRunEnd, lastLivePercent))
end

local function beginRun(_level: any, _scene: any?, fromPercent: number?)
    local live = clampPercent(fromPercent, lastLivePercent)
    currentRunStart = live
    currentRunEnd = live
    lastLivePercent = live
    pendingRunStart = false
    pendingWaitFrames = 0
    pendingMinLive = math.huge
end

local function detachCheckpointHook()
    for _, cleanup in ipairs(levelHookCleanups) do
        pcall(cleanup)
    end
    table.clear(levelHookCleanups)
    if type(checkpointHookLevel) == "table" and checkpointHookOrig ~= nil then
        pcall(function()
            rawset(checkpointHookLevel, "onSaveViaCheckpoint", checkpointHookOrig)
        end)
    end
    checkpointHookLevel = nil
    checkpointHookOrig = nil
end

local function onCheckpointRespawn(level: any)
    if not pendingRunStart then
        commitCurrentRun()
        markPendingRunStart()
    end
    local pct = livePercent(level, nil)
    if pct > 0.5 then
        checkpointAnchorPercent = pct
    end
end

local function attachCheckpointHook(level: any)
    if type(level) ~= "table" then
        detachCheckpointHook()
        return
    end
    if checkpointHookLevel == level then
        return
    end
    detachCheckpointHook()
    checkpointHookLevel = level

    if type(U) == "table" and type(U.HookLevel) == "function" then
        for _, methodName in ipairs({ "onSaveViaCheckpoint", "saveLevelStateViaCheckpoint", "_savePracticeCheckpointState" }) do
            local okHook, unhook = pcall(U.HookLevel, methodName, "dw_labels_cp_save_" .. methodName, function(nextHook, self, ...)
                local pct = livePercent(self, nil)
                local results = table.pack(nextHook(self, ...))
                checkpointAnchorPercent = pct
                lastCheckpointAnchorPercent = pct
                return table.unpack(results, 1, results.n)
            end)
            if okHook and type(unhook) == "function" then
                table.insert(levelHookCleanups, unhook)
            end
        end

        for _, methodName in ipairs({ "resetLevelStateViaCheckpoint", "onRespawn" }) do
            local okHook, unhook = pcall(U.HookLevel, methodName, "dw_labels_cp_load_" .. methodName, function(nextHook, self, ...)
                if not pendingRunStart then
                    commitCurrentRun()
                    markPendingRunStart()
                end
                local results = table.pack(nextHook(self, ...))
                onCheckpointRespawn(self)
                return table.unpack(results, 1, results.n)
            end)
            if okHook and type(unhook) == "function" then
                table.insert(levelHookCleanups, unhook)
            end
        end

        local okDied, unhookDied = pcall(U.HookLevel, "onDied", "dw_labels_on_died", function(nextHook, self, ...)
            if not pendingRunStart then
                commitCurrentRun()
                markPendingRunStart()
            end
            return nextHook(self, ...)
        end)
        if okDied and type(unhookDied) == "function" then
            table.insert(levelHookCleanups, unhookDied)
        end
        return
    end

    local orig = rawget(level, "onSaveViaCheckpoint")
    if type(orig) ~= "function" then
        local ok, fn = pcall(function()
            return level.onSaveViaCheckpoint
        end)
        if ok and type(fn) == "function" then
            orig = fn
        end
    end
    if type(orig) ~= "function" then
        return
    end
    checkpointHookOrig = orig
    rawset(level, "onSaveViaCheckpoint", function(self, checkpoint, data, ...)
        local pct = livePercent(self, nil)
        local ok, res = pcall(orig, self, checkpoint, data, ...)
        if ok then
            checkpointAnchorPercent = pct
            lastCheckpointAnchorPercent = pct
        end
        if not ok then
            error(res)
        end
        return res
    end)
end

local function noclipEnabled(): boolean
    local sessions = genv.GDH_DW_TOGGLE_SESSIONS
    local session = type(sessions) == "table" and sessions["Noclip"] or nil
    if type(session) ~= "table" or type(session.IsEnabled) ~= "function" then
        return false
    end
    local ok, enabled = pcall(session.IsEnabled)
    return ok and enabled == true
end

local function refreshVisibility()
    local noclip = noclipEnabled()
    for _, record in ipairs(records) do
        local visible = not disabled
            and record.Enabled
            and inLevel
            and (not record.Noclip or noclip)
        record.Controller:SetVisible(visible)
    end
end

local function resetCps()
    table.clear(pressedInputs)
    table.clear(clickTimes)
    clickCount = 0
    cpsCurrent = 0
    cpsHigh = 0
end

local function isJumpInput(input): boolean
    local inputType = input.UserInputType
    if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
        return true
    end
    local key = input.KeyCode
    return key == Enum.KeyCode.Space or key == Enum.KeyCode.Up or key == Enum.KeyCode.W
end

local function inputId(input): string
    if input.KeyCode ~= Enum.KeyCode.Unknown then
        return "key:" .. tostring(input.KeyCode.Value)
    end
    return "type:" .. tostring(input.UserInputType.Value)
end

local function onInputBegan(input, processed)
    if processed or UserInputService:GetFocusedTextBox() ~= nil then
        return
    end
    if not isJumpInput(input) then
        return
    end
    local id = inputId(input)
    if pressedInputs[id] then
        return
    end
    pressedInputs[id] = true
    clickCount += 1
    table.insert(clickTimes, os.clock())
end

local function onInputEnded(input)
    pressedInputs[inputId(input)] = nil
end

local function updateCps(now: number)
    while clickTimes[1] ~= nil and now - clickTimes[1] >= 1 do
        table.remove(clickTimes, 1)
    end
    cpsCurrent = #clickTimes
    if cpsCurrent > cpsHigh then
        cpsHigh = cpsCurrent
    end
end

local function formatDuration(seconds: number): string
    local total = math.max(0, math.floor(seconds))
    return string.format(
        "%02d:%02d:%02d",
        math.floor(total / 3600),
        math.floor((total % 3600) / 60),
        total % 60
    )
end

local function attemptOf(level: any, scene: any): number
    local value = nil
    if type(level) == "table" then
        value = numberValue(rawget(level, "attempts"))
        if value == nil and type(level.getAttempts) == "function" then
            value = numberValue(safeCall(function()
                return level:getAttempts()
            end))
        end
    end
    if value == nil then
        local progress = progressOf(scene)
        value = type(progress) == "table" and numberValue(rawget(progress, "totalAttempts")) or nil
    end
    return math.max(0, math.floor(value or 0))
end

local function stepRunState(level: any, scene: any)
    local live = livePercent(level, scene)
    local practice = isPracticeMode(level, scene)
    if not practice then
        if lastPracticeMode then
            checkpointAnchorPercent = nil
        end
        lastCheckpointAnchorPercent = nil
    end
    lastPracticeMode = practice

    local dead = type(level) == "table" and rawget(level, "dead") == true
    if dead then
        if not lastDead then
            commitCurrentRun()
            markPendingRunStart()
        end
        cheatedInCurrentAttempt = anyCheatActive()
        if lastLivePercent > currentRunEnd then
            currentRunEnd = lastLivePercent
        end
        lastDead = true
        return live
    end
    lastDead = false

    local wasComplete = lastLivePercent >= 99.5
    if not pendingRunStart then
        if wasComplete and live < 99.5 then
            checkpointAnchorPercent = nil
            cheatedInCurrentAttempt = anyCheatActive()
            beginRun(level, scene, live)
            variables.best_run = formatBestRun()
            return live
        end
        if live < lastLivePercent - 2 then
            commitCurrentRun()
            cheatedInCurrentAttempt = anyCheatActive()
            markPendingRunStart()
        end
    end

    if anyCheatActive() then
        cheatedInCurrentAttempt = true
    end

    if pendingRunStart then
        local start = checkpointAnchorPercent
        checkpointAnchorPercent = nil
        if type(start) == "number" then
            beginRun(level, scene, start)
            currentRunEnd = math.max(currentRunStart, clampPercent(live, currentRunStart))
            lastLivePercent = live
            variables.best_run = formatBestRun()
            return live
        end

        if practice then
            if type(lastCheckpointAnchorPercent) == "number" and lastCheckpointAnchorPercent > 1 and live < lastCheckpointAnchorPercent - 1 then
                pendingWaitFrames += 1
                if live < pendingMinLive then
                    pendingMinLive = live
                end
                local climbedFromZero = pendingWaitFrames >= 20 and live > 0.5 and (live - pendingMinLive) > 1.5
                if not climbedFromZero then
                    return live
                end
                lastCheckpointAnchorPercent = nil
            elseif lastCheckpointAnchorPercent == nil and live < 0.1 and pendingWaitFrames < 5 then
                pendingWaitFrames += 1
                return live
            end
        end

        beginRun(level, scene, live)
        variables.best_run = formatBestRun()
        return live
    end

    lastLivePercent = live
    if live > currentRunEnd then
        currentRunEnd = live
    end

    local noclip = noclipEnabled()
    local noclipDeaths = numberValue(genv.GDH_DW_NoclipDeaths) or 0
    if not noclip then
        lastNoclipDeaths = 0
    elseif noclipDeaths < lastNoclipDeaths then
        lastNoclipDeaths = noclipDeaths
    elseif noclipDeaths > lastNoclipDeaths then
        lastNoclipDeaths = noclipDeaths
        tryCommitBestRun(currentRunStart, math.max(currentRunEnd, live))
        beginRun(level, scene, live)
        variables.best_run = formatBestRun()
    end
    return live
end

local function replayEngineState(): string
    local stateFn = genv.GDH_REPLAY_STATE
    if type(stateFn) ~= "function" then
        return "Disable"
    end
    local state = safeCall(stateFn)
    local mode = type(state) == "table" and state.mode or "disable"
    if mode == "record" then
        return "Record"
    elseif mode == "play" then
        return "Play"
    elseif mode == "continue_mode" then
        return "Continue"
    end
    return "Disable"
end

local function updatePlayerVariables(player: any, tag: string, keyPrefix: string)
    local x, y, yVel, upsideDown = 0, 0, 0, false
    if type(player) == "table" then
        local pos = nil
        if type(player.getWorldPosition) == "function" then
            pos = safeCall(function()
                return player:getWorldPosition()
            end)
        end
        if typeof(pos) ~= "Vector3" then
            local rawPos = rawget(player, "position")
            if typeof(rawPos) == "Vector3" then
                pos = rawPos
            end
        end
        if typeof(pos) == "Vector3" then
            x = pos.X
            y = pos.Y
        end
        yVel = numberValue(rawget(player, "velocityY"))
            or numberValue(rawget(player, "yVelocity"))
            or 0
        local gravity = numberValue(rawget(player, "gravity")) or 1
        upsideDown = gravity < 0
    end
    variables[keyPrefix .. "::x"] = string.format("%sX: %.2f", tag, x)
    variables[keyPrefix .. "::y"] = string.format("%sY: %.2f", tag, y)
    variables[keyPrefix .. "::y_vel"] = string.format("%sYVEL: %.2f", tag, yVel)
    variables[keyPrefix .. "::is_upside_down"] = tostring(upsideDown)
end

local function refreshFastVariables(level: any, _scene: any, live: number)
    variables.progress = string.format("%.2f", live)
    variables.best_run = formatBestRun()
    variables.deaths = numberValue(genv.GDH_DW_NoclipDeaths) or 0
    variables.noclip_accuracy = string.format("%.2f", numberValue(genv.GDH_DW_NoclipAccuracy) or 100)
    variables.clicks = clickCount
    variables.cps = cpsCurrent
    variables.cps_high = cpsHigh
    variables.re_state = replayEngineState()

    local players = type(level) == "table" and rawget(level, "Players") or nil
    local p1 = type(players) == "table" and players[1] or nil
    local p2 = type(players) == "table" and players[2] or nil
    updatePlayerVariables(p1, "P1", "p1")
    updatePlayerVariables(p2, "P2", "p2")
end

local function refreshVariables(level: any, scene: any, liveOverride: number?)
    local progress = progressOf(scene)
    local live = liveOverride or livePercent(level, scene)
    local normalPercent = numberValue(progress and rawget(progress, "percentage"))
        or numberValue(type(level) == "table" and rawget(level, "normalPercentage"))
        or numberValue(type(level) == "table" and rawget(level, "normalPercent"))
        or 0
    local practicePercent = numberValue(progress and rawget(progress, "practicePercentage"))
        or numberValue(type(level) == "table" and rawget(level, "practicePercentage"))
        or numberValue(type(level) == "table" and rawget(level, "practicePercent"))
        or live
    local data = type(scene) == "table" and rawget(scene, "_levelData") or nil

    refreshFastVariables(level, scene, live)
    variables.attempt = attemptOf(level, scene)
    variables.session_time = formatDuration(os.clock() - sessionStart)
    variables.date = os.date("%Y-%m-%d")
    variables.time_12 = os.date("%I:%M:%S %p")
    variables.time_24 = os.date("%H:%M:%S")
    variables.normal_percent = math.floor(normalPercent)
    variables.practice_percent = math.floor(practicePercent)
    variables.fps = math.floor(fpsSmoothed + 0.5)
    variables.level_id = numberValue(type(level) == "table" and (rawget(level, "id")
        or rawget(level, "levelId")
        or rawget(level, "serverId")))
        or numberValue(type(level) == "table" and rawget(level, "serverId"))
        or numberValue(type(scene) == "table" and rawget(scene, "_levelId"))
        or numberValue(type(data) == "table" and (rawget(data, "id") or rawget(data, "levelId")))
        or 0

    local name = type(data) == "table" and rawget(data, "name") or nil
    if type(name) ~= "string" or name == "" then
        name = type(level) == "table" and (rawget(level, "levelName") or rawget(level, "name")) or nil
    end
    if type(name) ~= "string" or name == "" then
        name = game.Name
    end
    variables.level_name = name

    local creator = nil
    if type(data) == "table" then
        creator = rawget(data, "username")
            or rawget(data, "creatorName")
            or rawget(data, "creator")
            or rawget(data, "authorName")
            or rawget(data, "author")
    end
    if type(creator) ~= "string" or creator == "" then
        creator = type(level) == "table"
            and (rawget(level, "username")
                or rawget(level, "creatorName")
                or rawget(level, "creator"))
            or nil
    end
    if (type(creator) ~= "string" or creator == "")
        and type(scene) == "table"
        and rawget(scene, "_levelType") == "MainLevel"
    then
        creator = "RobTop"
    end
    variables.level_creator = type(creator) == "string" and creator ~= "" and creator or "Unknown"
end

local function refreshRuntime(now: number)
    if type(U) ~= "table" then
        return
    end
    local level = safeCall(U.GetLevel)
    local scene = safeCall(U.GetLevelScene)
    if type(level) ~= "table" and type(scene) == "table" then
        level = rawget(scene, "_levelInstance")
    end
    local nowInLevel = type(level) == "table"

    if nowInLevel ~= inLevel then
        inLevel = nowInLevel
        if inLevel then
            attachCheckpointHook(level)
            resetCps()
            bestRunStart = 0
            bestRunEnd = 0
            rainbowHue = 0
            sessionStart = now
            lastDead = type(level) == "table" and rawget(level, "dead") == true
            checkpointAnchorPercent = nil
            lastCheckpointAnchorPercent = nil
            lastPracticeMode = isPracticeMode(level, scene)
            lastNoclipDeaths = 0
            cheatedInCurrentAttempt = anyCheatActive()
            markPendingRunStart()
        else
            detachCheckpointHook()
            checkpointAnchorPercent = nil
            lastCheckpointAnchorPercent = nil
            lastPracticeMode = false
            cheatedInCurrentAttempt = anyCheatActive()
            activeLevel = nil
        end
    elseif inLevel and level ~= activeLevel then
        attachCheckpointHook(level)
        resetCps()
        bestRunStart = 0
        bestRunEnd = 0
        sessionStart = now
        lastDead = type(level) == "table" and rawget(level, "dead") == true
        checkpointAnchorPercent = nil
        lastCheckpointAnchorPercent = nil
        lastPracticeMode = isPracticeMode(level, scene)
        lastNoclipDeaths = 0
        cheatedInCurrentAttempt = anyCheatActive()
        beginRun(level, scene, livePercent(level, scene))
    elseif inLevel then
        attachCheckpointHook(level)
    end

    if inLevel then
        activeLevel = level
        local live = stepRunState(level, scene)
        refreshVariables(level, scene, live)
    end
    refreshVisibility()
end

UserInputService.InputBegan:Connect(onInputBegan)
UserInputService.InputEnded:Connect(onInputEnded)
if U and type(U.OnReset) == "function" then
    pcall(U.OnReset, function()
        resetCps()
        if not pendingRunStart then
            commitCurrentRun()
        end
        cheatedInCurrentAttempt = anyCheatActive()
        markPendingRunStart()
    end)
end
if U and type(U.OnDeath) == "function" then
    pcall(U.OnDeath, function()
        if not pendingRunStart then
            commitCurrentRun()
        end
        cheatedInCurrentAttempt = anyCheatActive()
        markPendingRunStart()
    end)
end

local SAVE_KEY = "Labels::State"
local SAVE_SCOPE = "Global"
local SAVE_DELAY = 0.5
local savingEnabled = false
local saveToken = 0

local function colorToTable(color: Color3): { number }
    return {
        math.floor(color.R * 255 + 0.5),
        math.floor(color.G * 255 + 0.5),
        math.floor(color.B * 255 + 0.5),
    }
end

local function colorFromTable(value: any, fallback: Color3): Color3
    if type(value) ~= "table" then
        return fallback
    end
    local r = numberValue(value[1])
    local g = numberValue(value[2])
    local b = numberValue(value[3])
    if r == nil or g == nil or b == nil then
        return fallback
    end
    return Color3.fromRGB(
        math.clamp(math.floor(r + 0.5), 0, 255),
        math.clamp(math.floor(g + 0.5), 0, 255),
        math.clamp(math.floor(b + 0.5), 0, 255)
    )
end

local function serializeRecord(record): any
    return {
        Name = record.Name,
        Type = record.Type or "Text",
        RawText = record.RawText,
        Corner = record.Corner,
        Enabled = record.Enabled,
        Size = record.Size,
        Color = colorToTable(record.Color),
        Transparency = record.Transparency,
        Rainbow = record.Rainbow,
        CPS = record.CPS,
        Noclip = record.Noclip,
    }
end

local function scheduleSave()
    if not savingEnabled or typeof(Save) ~= "table" or type(Save.SetText) ~= "function" then
        return
    end
    saveToken += 1
    local token = saveToken
    task.delay(SAVE_DELAY, function()
        if token ~= saveToken then
            return
        end
        local payload = {
            Version = 1,
            Disabled = disabled,
            Corner = currentCorner,
            CornerPadding = cornerPadding,
            MidPadding = midPadding,
            Records = {},
        }
        for _, record in ipairs(records) do
            table.insert(payload.Records, serializeRecord(record))
        end
        local ok, encoded = pcall(function()
            return HttpService:JSONEncode(payload)
        end)
        if not ok or typeof(encoded) ~= "string" then
            return
        end
        pcall(Save.SetText, SAVE_KEY, encoded, SAVE_SCOPE)
    end)
end

local function loadState(): any?
    if typeof(Save) ~= "table" or type(Save.TextValue) ~= "function" then
        return nil
    end
    local ok, text = pcall(Save.TextValue, SAVE_KEY, SAVE_SCOPE)
    if not ok or typeof(text) ~= "string" or text == "" then
        return nil
    end
    local okDecode, decoded = pcall(function()
        return HttpService:JSONDecode(text)
    end)
    if okDecode and type(decoded) == "table" then
        return decoded
    end
    return nil
end

local function layoutLabels()
    local groups = {}
    for _, record in ipairs(records) do
        if record.Enabled then
            groups[record.Corner] = groups[record.Corner] or {}
            table.insert(groups[record.Corner], record)
        end
    end
    for corner, group in pairs(groups) do
        local offset = 0
        local direction = corner:find("Bottom") and -1 or 1
        for order, record in ipairs(group) do
            if type(record.Controller.SetOrder) == "function" then
                record.Controller:SetOrder(order)
            end
            record.Controller:SetSpacing(midPadding)
            offset += direction * (record.Controller.Label.AbsoluteSize.Y + midPadding)
        end
    end
end

local function updateEmpty(emptyLabel)
    local hasLabel = false
    for _, record in ipairs(records) do
        if record.Corner == currentCorner then hasLabel = true break end
    end
    emptyLabel.Visible = not hasLabel
end

local function applyRecordVisual(record)
    local controller = record.Controller
    if not controller then
        return
    end
    local rType = record.Type or "Text"
    if rType == "Spacing" then
        controller:SetSpacerHeight(record.Size)
    elseif rType == "CheatIndicator" then
        controller:SetText("•")
        controller:SetTextSize(24 * record.Size / 0.35)
        controller:SetTransparency(record.Transparency / 255)
        controller:SetStrokeColor(Color3.fromRGB(0, 0, 0))
        controller:SetStrokeTransparency(record.Transparency / 255)
        controller:SetStrokeThickness(2)
    else
        controller:SetText(render(record.RawText))
        controller:SetTextSize(24 * record.Size / 0.35)
        controller:SetColor(record.Color)
        controller:SetTransparency(record.Transparency / 255)
        controller:SetStrokeColor(Color3.fromRGB(0, 0, 0))
        controller:SetStrokeTransparency(record.Transparency / 255)
        controller:SetStrokeThickness(2)
    end
    controller:SetPosition(record.Corner, cornerPadding)
end

local function createRecord(template)
    serial += 1
    local rType = template.Type or "Text"
    local defaultSize = if rType == "Spacing" then 10 else 0.35
    local defaultTrans = if rType == "CheatIndicator" then 0 else 77
    local record = {
        Name = template.Name,
        Type = rType,
        RawText = template.Text,
        Corner = currentCorner,
        Enabled = true,
        Size = numberValue(template.Size) or defaultSize,
        Color = Color3.fromRGB(255, 255, 255),
        Transparency = numberValue(template.Transparency) or defaultTrans,
        Rainbow = template.Rainbow == true,
        CPS = template.CPS == true,
        Noclip = template.Noclip == true,
    }
    record.Controller = Label.Create({
        Name = "Label" .. tostring(serial),
        Text = if rType == "CheatIndicator" then "•" elseif rType == "Spacing" then "" else render(record.RawText),
        TextProvider = if rType == "Text" then function()
            if record.Type ~= "Text" then
                return if record.Type == "CheatIndicator" then "•" else ""
            end
            return render(record.RawText)
        end else nil,
        Corner = record.Corner,
        TextSize = 24,
        Color = record.Color,
        Transparency = record.Transparency / 255,
        StrokeColor = Color3.fromRGB(0, 0, 0),
        StrokeTransparency = record.Transparency / 255,
        StrokeThickness = 2,
        Padding = cornerPadding,
        UpdateRate = 0.016,
        DisplayOrder = 150,
    })
    if not record.Controller then return nil end
    applyRecordVisual(record)
    table.insert(records, record)
    selected = record
    refreshVisibility()
    layoutLabels()
    scheduleSave()
    return record
end

local function applyLoadedState(state: any)
    if type(state) ~= "table" then
        return
    end
    if type(state.CornerPadding) == "number" then
        cornerPadding = math.clamp(state.CornerPadding, 0, 256)
    end
    if type(state.MidPadding) == "number" then
        midPadding = math.clamp(state.MidPadding, 0, 256)
    end
    if type(state.Corner) == "string" and table.find(corners, state.Corner) then
        currentCorner = state.Corner
    end
    if type(state.Disabled) == "boolean" then
        disabled = state.Disabled
    end

    local savedRecords = state.Records
    if type(savedRecords) ~= "table" then
        return
    end
    for _, entry in ipairs(savedRecords) do
        if type(entry) == "table" then
            local entryType = entry.Type
            if entryType ~= "Spacing" and entryType ~= "CheatIndicator" then
                entryType = "Text"
            end
            local record = createRecord({
                Name = tostring(entry.Name or "Label"),
                Type = entryType,
                Text = tostring(entry.RawText or ""),
            })
            if record then
                record.Enabled = entry.Enabled ~= false
                if entryType == "Spacing" then
                    record.Size = math.clamp(numberValue(entry.Size) or 10, 0, 150)
                else
                    record.Size = math.clamp(numberValue(entry.Size) or 0.35, 0.1, 4)
                end
                record.Color = colorFromTable(entry.Color, record.Color)
                record.Transparency = math.clamp(
                    math.floor(numberValue(entry.Transparency) or record.Transparency), 0, 255)
                record.Rainbow = entry.Rainbow == true
                record.CPS = entry.CPS == true
                record.Noclip = entry.Noclip == true
                if type(entry.Corner) == "string" and table.find(corners, entry.Corner) then
                    record.Corner = entry.Corner
                end
                applyRecordVisual(record)
            end
        end
    end
    selected = records[1]
    refreshVisibility()
    layoutLabels()
end

local window = UI:CreateWindow({
    Title = "Labels",
    Order = 5-1,
    Size = UDim2.fromOffset(S(210), S(120)),
    AutoHeight = true,
})

local function refreshWindowHeight()
    local internalWindow = (window :: any)._window
    if internalWindow ~= nil and typeof(internalWindow._startAutoHeightSettle) == "function" then
        internalWindow:_startAutoHeightSettle()
    end
end

local disableToggle = window:AddToggle({
    Name = "Disable All",
    Default = false,
    Callback = function(state)
        disabled = state
        refreshVisibility()
        scheduleSave()
    end,
})

local cornerPaddingSlider = window:AddSlider({
    Name = "Corner Padding",
    Suffix = "px",
    Min = 0,
    Max = 256,
    Increment = 1,
    Precision = 1,
    Default = cornerPadding,
    Callback = function(value)
        cornerPadding = value
        for _, record in ipairs(records) do record.Controller:SetPosition(record.Corner, value) end
        layoutLabels()
        scheduleSave()
    end,
})

local midPaddingSlider = window:AddSlider({
    Name = "Mid-label Padding",
    Suffix = "px",
    Min = 0,
    Max = 256,
    Increment = 1,
    Precision = 1,
    Default = midPadding,
    Callback = function(value)
        midPadding = value
        layoutLabels()
        scheduleSave()
    end,
})

local emptyLabel
local cornerDropdown = window:AddDropdown({
    Name = "Corner",
    Options = corners,
    Default = 1,
    Callback = function(_index, value)
        if typeof(value) == "string" then
            currentCorner = value
            if rebuildRows then rebuildRows() end
            if emptyLabel then updateEmpty(emptyLabel) end
            scheduleSave()
        end
    end,
})

window:AddSeparator()

local addPopup = nil
if typeof(ModalListWidget) == "table" and typeof(ModalListWidget.create) == "function" then
    addPopup = ModalListWidget.create({
        Title = "Add a label",
        ListWidth = 300,
        ListHeight = 500,
        FooterButtons = { "Close" },
        Parent = (window :: any)._screenGui,
    })
    if addPopup and typeof(addPopup.List) == "Instance" and addPopup.List.Parent then
        local contentFrame = addPopup.List.Parent
        for _, child in ipairs(contentFrame:GetChildren()) do
            if child ~= addPopup.List and child:IsA("GuiObject") then
                child.LayoutOrder = 3
            end
        end
        local footerSep = Widget.Separator({ Height = 10, LayoutOrder = 2 })
        footerSep.Parent = contentFrame
    end
end

local function openAddPopup()
    if not addPopup then return end
    local list = addPopup.List
    if typeof(list) ~= "Instance" then return end
    for _, child in ipairs(list:GetChildren()) do
        if child:IsA("GuiObject") then child:Destroy() end
    end
    for index, template in ipairs(templates) do
        local pill = Widget.Button({
            Text = template.Name,
            LayoutOrder = index,
            Callback = function()
                createRecord(template)
                if rebuildRows then rebuildRows() end
                if emptyLabel then updateEmpty(emptyLabel) end
                addPopup.Close()
            end,
        })
        pill.LayoutOrder = index
        pill.Parent = list
    end
    addPopup.ShowCentered()
end

local addButton = window:AddButton({ Text = "Add a label", Callback = openAddPopup })
addButton.Size = UDim2.fromOffset(S(78), Theme.Layout.ButtonHeight)
addButton.ClipsDescendants = false
local question = Instance.new("TextLabel")
question.Name = "Help"
question.BackgroundTransparency = 1
question.Size = UDim2.fromOffset(S(16), Theme.Layout.ButtonHeight)
question.Position = UDim2.new(1, S(4), 0, 0)
question.FontFace = Theme.GetFontFace()
question.Text = "?"
question.TextColor3 = Theme.Colors.TextDisabled
question.TextSize = Theme.Font.Body
question.TextXAlignment = Enum.TextXAlignment.Left
question.TextYAlignment = Enum.TextYAlignment.Center
question.ZIndex = addButton.ZIndex + 2
question.Parent = addButton

emptyLabel = window:AddLabel({ Text = "No labels in this corner" })
emptyLabel.LayoutOrder = 2000

local settingsWindow = UI:CreateWindow({
    Title = "",
    Popup = true,
    Visible = false,
    Size = UDim2.fromOffset(S(260), S(240)),
    AutoHeight = true,
})

local settingsEnabledRow = settingsWindow:AddToggle({
    Name = "Enabled",
    Default = true,
    Callback = function(state)
        if selected then
            selected.Enabled = state
            refreshVisibility()
            layoutLabels()
            scheduleSave()
        end
    end,
})

local syncSettingsVisibility
local labelTypeMap = { "Text", "Spacing", "CheatIndicator" }
local labelTypeDropdown = settingsWindow:AddDropdown({
    Label = "Label Type",
    Options = { "Text", "Spacing", "Cheat Indicator" },
    Default = 1,
    Callback = function(index)
        if not selected then return end
        local nextType = labelTypeMap[index] or "Text"
        if selected.Type ~= nextType then
            selected.Type = nextType
            if nextType == "Spacing" then
                selected.Size = math.clamp(math.floor(selected.Size + 0.5), 0, 150)
                if selected.Size < 1 then selected.Size = 10 end
                selected.Name = "Spacing"
            elseif nextType == "CheatIndicator" then
                selected.Size = math.clamp(selected.Size, 0.1, 4)
                selected.Name = "Cheat Indicator"
            else
                selected.Size = math.clamp(selected.Size, 0.1, 4)
            end
            applyRecordVisual(selected)
            if syncSettingsVisibility then syncSettingsVisibility(nextType) end
            if rebuildRows then rebuildRows() end
            scheduleSave()
        end
    end,
})
local labelTypeBox = labelTypeDropdown:FindFirstChild("ValueBox")
if labelTypeBox and labelTypeBox:IsA("TextButton") then
    labelTypeBox.Size = UDim2.new(1, -S(92), 0, Theme.Layout.ComboHeight)
end
local labelTypeTitle = labelTypeDropdown:FindFirstChild("Label")
if labelTypeTitle and labelTypeTitle:IsA("TextLabel") then
    labelTypeTitle.Text = ""
end
local labelTypeValue = labelTypeDropdown:FindFirstChild("Value", true)
if labelTypeValue and labelTypeValue:IsA("TextLabel") then
    labelTypeValue.TextSize = Theme.Font.Body
end
local labelTypeExternalTitle = Instance.new("TextLabel")
labelTypeExternalTitle.Name = "LabelTypeTitle"
labelTypeExternalTitle.BackgroundTransparency = 1
labelTypeExternalTitle.Size = UDim2.fromOffset(S(88), Theme.Layout.ComboHeight)
labelTypeExternalTitle.Position = UDim2.new(1, -S(88), 0, 0)
labelTypeExternalTitle.FontFace = Theme.GetFontFace()
labelTypeExternalTitle.Text = "Label Type"
labelTypeExternalTitle.TextColor3 = Theme.Colors.TextPrimary
labelTypeExternalTitle.TextSize = Theme.Font.Body
labelTypeExternalTitle.TextXAlignment = Enum.TextXAlignment.Left
labelTypeExternalTitle.TextYAlignment = Enum.TextYAlignment.Center
labelTypeExternalTitle.ZIndex = 4
labelTypeExternalTitle.Parent = labelTypeDropdown

local settingsTextRow = Instance.new("Frame")
settingsTextRow.Name = "LabelTextRow"
settingsTextRow.BackgroundTransparency = 1
settingsTextRow.Size = UDim2.new(1, 0, 0, Theme.Layout.RowHeight)
settingsTextRow.LayoutOrder = 3
settingsTextRow.Parent = settingsWindow:GetContentFrame()
local settingsTextInput = TextInputWidget({
    Hint = "Attempt {attempt}",
    Text = "",
    Callback = function(text)
        if selected then
            selected.RawText = text
            scheduleSave()
        end
    end,
})
settingsTextInput.Position = UDim2.fromOffset(0, 0)
settingsTextInput.Size = UDim2.new(1, -S(92), 0, Theme.Layout.ComboHeight)
settingsTextInput.Parent = settingsTextRow
local settingsTextLabel = Instance.new("TextLabel")
settingsTextLabel.BackgroundTransparency = 1
settingsTextLabel.Size = UDim2.fromOffset(S(88), Theme.Layout.ComboHeight)
settingsTextLabel.Position = UDim2.new(1, -S(88), 0, 0)
settingsTextLabel.FontFace = Theme.GetFontFace()
settingsTextLabel.Text = "Label Text"
settingsTextLabel.TextColor3 = Theme.Colors.TextPrimary
settingsTextLabel.TextSize = Theme.Font.Body
settingsTextLabel.TextXAlignment = Enum.TextXAlignment.Left
settingsTextLabel.TextYAlignment = Enum.TextYAlignment.Center
settingsTextLabel.Parent = settingsTextRow

local colorSliders = {}
local function makeColorRow(name, order)
    local row = Instance.new("Frame")
    row.Name = name
    row.BackgroundTransparency = 1
    row.Size = UDim2.new(1, 0, 0, Theme.Layout.RowHeight)
    row.LayoutOrder = order
    row.Parent = settingsWindow:GetContentFrame()
    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.Padding = UDim.new(0, S(3))
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = row
    return row
end
local function addColorSlider(row, list, defaultValue, color, callback)
    local slider = Widget.Slider({
        Name = "",
        Min = 0,
        Max = 255,
        Increment = 1,
        Precision = 0,
        Default = defaultValue,
        Callback = callback,
    })
    slider.Size = UDim2.fromOffset(S(52), Theme.Layout.RowHeight)
    slider.Parent = row
    local pill = slider:FindFirstChild("Pill")
    if pill and pill:IsA("TextButton") then
        pill.ClipsDescendants = true
        local accent = Instance.new("Frame")
        accent.Name = "ColorAccent"
        accent.BackgroundColor3 = color
        accent.BorderSizePixel = 0
        accent.Position = UDim2.fromOffset(S(0.5), S(4))
        accent.AnchorPoint = Vector2.new(0, 0)
        accent.Size = UDim2.new(0, S(4), 1, -S(8))
        accent.ZIndex = 1
        local accentCorner = Instance.new("UICorner")
        accentCorner.CornerRadius = UDim.new(1, 0)
        accentCorner.Parent = accent
        accent.Parent = pill
    end
    list[#list + 1] = slider
    return slider
end

local colorRow = makeColorRow("ColorValues", 4)
addColorSlider(colorRow, colorSliders, 255, Color3.fromRGB(180, 40, 40), function(value)
    if selected then
        selected.Color = Color3.fromRGB(value, math.floor(selected.Color.G * 255 + 0.5), math.floor(selected.Color.B * 255 + 0.5))
        selected.Controller:SetColor(selected.Color)
        scheduleSave()
    end
end)
addColorSlider(colorRow, colorSliders, 255, Color3.fromRGB(40, 180, 70), function(value)
    if selected then
        selected.Color = Color3.fromRGB(math.floor(selected.Color.R * 255 + 0.5), value, math.floor(selected.Color.B * 255 + 0.5))
        selected.Controller:SetColor(selected.Color)
        scheduleSave()
    end
end)
addColorSlider(colorRow, colorSliders, 255, Color3.fromRGB(60, 80, 205), function(value)
    if selected then
        selected.Color = Color3.fromRGB(math.floor(selected.Color.R * 255 + 0.5), math.floor(selected.Color.G * 255 + 0.5), value)
        selected.Controller:SetColor(selected.Color)
        scheduleSave()
    end
end)
addColorSlider(colorRow, colorSliders, 77, Color3.fromRGB(95, 95, 125), function(value)
    if selected then
        selected.Transparency = value
        selected.Controller:SetTransparency(value / 255)
        selected.Controller:SetStrokeTransparency(value / 255)
        scheduleSave()
    end
end)

local colorSeparator = settingsWindow:AddSeparator()
colorSeparator.LayoutOrder = 5
local colorActionLabel = settingsWindow:AddLabel({ Text = "Color Action:" })
colorActionLabel.LayoutOrder = 6
local actionRow = Instance.new("Frame")
actionRow.Name = "ColorActions"
actionRow.BackgroundTransparency = 1
actionRow.Size = UDim2.new(1, 0, 0, Theme.Layout.RowHeight)
actionRow.LayoutOrder = 8
actionRow.Parent = settingsWindow:GetContentFrame()
local actionRows = {}
local actionWidths = { S(102), S(70), S(88) }
local actionGap = S(3)
local actionOffset = 0
for index, actionName in ipairs({ "Rainbow", "CPS", "Noclip" }) do
    local key = actionName
    local action = Widget.Toggle({
        Name = actionName,
        Default = false,
        LayoutOrder = index,
        Callback = function(state)
            if selected then
                selected[key] = state
                refreshVisibility()
                scheduleSave()
            end
        end,
    })
    local actionWidth = actionWidths[index]
    action.Size = UDim2.fromOffset(actionWidth, Theme.Layout.RowHeight)
    action.Position = UDim2.fromOffset(actionOffset, 0)
    action.Parent = actionRow
    actionRows[key] = action
    actionOffset += actionWidth + actionGap
end
local settingsInternalWindow = (settingsWindow :: any)._window
if settingsInternalWindow and settingsInternalWindow.Root then
    local currentSize = settingsInternalWindow.Root.Size
    local requiredWidth = actionOffset + Theme.Layout.ListPaddingX * 2 + S(12)
    if currentSize.X.Offset < requiredWidth then
        settingsInternalWindow.Root.Size = UDim2.fromOffset(requiredWidth, currentSize.Y.Offset)
    end
end
local actionSeparator = settingsWindow:AddSeparator()
actionSeparator.LayoutOrder = 9
local syncingSlider = false
local sizeRow = Instance.new("Frame")
sizeRow.Name = "LabelSizeRow"
sizeRow.BackgroundTransparency = 1
sizeRow.Size = UDim2.new(1, 0, 0, Theme.Layout.RowHeight)
sizeRow.LayoutOrder = 10
sizeRow.Parent = settingsWindow:GetContentFrame()

local sizeSlider = Widget.Slider({
    Name = "",
    Min = 0.1,
    Max = 4,
    Increment = 0.05,
    Precision = 2,
    Default = 0.35,
    Callback = function(value)
        if selected and selected.Type ~= "Spacing" then
            selected.Size = value
            selected.Controller:SetTextSize(24 * value / 0.35)
            if not syncingSlider then
                local sliderApis = genv.GDH_SliderRowApis
                if selected.RowSlider and typeof(sliderApis) == "table" and sliderApis[selected.RowSlider] then
                    syncingSlider = true
                    sliderApis[selected.RowSlider].SetValue(value)
                    syncingSlider = false
                end
            end
            scheduleSave()
        end
    end,
})
sizeSlider.Position = UDim2.fromOffset(0, 0)
sizeSlider.Size = UDim2.new(1, -S(92), 0, Theme.Layout.RowHeight)
sizeSlider.Parent = sizeRow

local sizeLabel = Instance.new("TextLabel")
sizeLabel.BackgroundTransparency = 1
sizeLabel.Size = UDim2.fromOffset(S(88), Theme.Layout.RowHeight)
sizeLabel.Position = UDim2.new(1, -S(88), 0, 0)
sizeLabel.FontFace = Theme.GetFontFace()
sizeLabel.Text = "Size"
sizeLabel.TextColor3 = Theme.Colors.TextPrimary
sizeLabel.TextSize = Theme.Font.Body
sizeLabel.TextXAlignment = Enum.TextXAlignment.Left
sizeLabel.TextYAlignment = Enum.TextYAlignment.Center
sizeLabel.Parent = sizeRow

local opacityRow = Instance.new("Frame")
opacityRow.Name = "CheatOpacityRow"
opacityRow.BackgroundTransparency = 1
opacityRow.Size = UDim2.new(1, 0, 0, Theme.Layout.RowHeight)
opacityRow.LayoutOrder = 11
opacityRow.Visible = false
opacityRow.Parent = settingsWindow:GetContentFrame()

local opacitySlider = Widget.Slider({
    Name = "",
    Min = 0,
    Max = 1,
    Increment = 0.01,
    Precision = 2,
    Default = 1,
    Callback = function(value)
        if selected and selected.Type == "CheatIndicator" then
            local trans = math.clamp(math.floor((1 - value) * 255 + 0.5), 0, 255)
            selected.Transparency = trans
            selected.Controller:SetTransparency(trans / 255)
            selected.Controller:SetStrokeTransparency(trans / 255)
            scheduleSave()
        end
    end,
})
opacitySlider.Position = UDim2.fromOffset(0, 0)
opacitySlider.Size = UDim2.new(1, -S(92), 0, Theme.Layout.RowHeight)
opacitySlider.Parent = opacityRow

local opacityLabel = Instance.new("TextLabel")
opacityLabel.BackgroundTransparency = 1
opacityLabel.Size = UDim2.fromOffset(S(88), Theme.Layout.RowHeight)
opacityLabel.Position = UDim2.new(1, -S(88), 0, 0)
opacityLabel.FontFace = Theme.GetFontFace()
opacityLabel.Text = "Opacity"
opacityLabel.TextColor3 = Theme.Colors.TextPrimary
opacityLabel.TextSize = Theme.Font.Body
opacityLabel.TextXAlignment = Enum.TextXAlignment.Left
opacityLabel.TextYAlignment = Enum.TextYAlignment.Center
opacityLabel.Parent = opacityRow

local spacingRow = Instance.new("Frame")
spacingRow.Name = "LabelSpacingRow"
spacingRow.BackgroundTransparency = 1
spacingRow.Size = UDim2.new(1, 0, 0, Theme.Layout.RowHeight)
spacingRow.LayoutOrder = 12
spacingRow.Visible = false
spacingRow.Parent = settingsWindow:GetContentFrame()

local spacingSlider = Widget.Slider({
    Name = "Spacing",
    Suffix = "px",
    Min = 0,
    Max = 150,
    Increment = 0.5,
    Precision = 1,
    Default = 10,
    Callback = function(value)
        if selected and selected.Type == "Spacing" then
            selected.Size = value
            selected.Controller:SetSpacerHeight(value)
            if not syncingSlider then
                local sliderApis = genv.GDH_SliderRowApis
                if selected.RowSlider and typeof(sliderApis) == "table" and sliderApis[selected.RowSlider] then
                    syncingSlider = true
                    sliderApis[selected.RowSlider].SetValue(value)
                    syncingSlider = false
                end
            end
            scheduleSave()
        end
    end,
})
spacingSlider.Position = UDim2.fromOffset(0, 0)
spacingSlider.Size = UDim2.new(1, -S(92), 0, Theme.Layout.RowHeight)
spacingSlider.Parent = spacingRow

syncSettingsVisibility = function(recordType: string)
    local isText = recordType == "Text"
    local isSpacing = recordType == "Spacing"
    local isCheat = recordType == "CheatIndicator"

    settingsTextRow.Visible = isText
    colorRow.Visible = isText
    for _, slider in ipairs(colorSliders) do
        slider.Visible = isText
    end
    colorSeparator.Visible = isText
    colorActionLabel.Visible = isText
    actionRow.Visible = isText
    actionSeparator.Visible = isText
    sizeRow.Visible = isText or isCheat
    opacityRow.Visible = isCheat
    spacingRow.Visible = isSpacing

    if settingsInternalWindow and type(settingsInternalWindow._updateAutoHeight) == "function" then
        task.defer(function()
            settingsInternalWindow:_updateAutoHeight()
        end)
    end
end

local updateFooterState
local settingsFooter = settingsWindow:AddButtonRow({
    {
        Text = "Delete",
        Callback = function()
            if not selected then return end
            for index, record in ipairs(records) do
                if record == selected then
                    record.Controller:Destroy()
                    table.remove(records, index)
                    selected = nil
                    break
                end
            end
            settingsWindow:SetVisible(false)
            layoutLabels()
            if rebuildRows then rebuildRows() end
            if updateFooterState then updateFooterState() end
            scheduleSave()
        end,
    },
    {
        Text = "Move up",
        Callback = function()
            if not selected then return end
            local selectedIndex = table.find(records, selected)
            if not selectedIndex then return end
            for index = selectedIndex - 1, 1, -1 do
                if records[index].Corner == selected.Corner then
                    records[selectedIndex], records[index] = records[index], records[selectedIndex]
                    break
                end
            end
            layoutLabels()
            if rebuildRows then rebuildRows() end
            if updateFooterState then updateFooterState() end
            scheduleSave()
        end,
    },
    {
        Text = "Move down",
        Callback = function()
            if not selected then return end
            local selectedIndex = table.find(records, selected)
            if not selectedIndex then return end
            for index = selectedIndex + 1, #records do
                if records[index].Corner == selected.Corner then
                    records[selectedIndex], records[index] = records[index], records[selectedIndex]
                    break
                end
            end
            layoutLabels()
            if rebuildRows then rebuildRows() end
            if updateFooterState then updateFooterState() end
            scheduleSave()
        end,
    },
})
settingsFooter.LayoutOrder = 100
for _, footerButton in ipairs(settingsFooter:GetChildren()) do
    if footerButton:IsA("TextButton") then
        local footerTitle = footerButton:FindFirstChild("Title")
        if footerTitle and footerTitle:IsA("TextLabel") then
            footerTitle.TextSize = Theme.Font.Body
            footerTitle.TextWrapped = false
        end
    end
end

updateFooterState = function()
    local selectedIndex = nil
    if selected then
        for index, record in ipairs(records) do
            if record == selected then
                selectedIndex = index
                break
            end
        end
    end
    local function setButtonState(name, enabled)
        local button = settingsFooter:FindFirstChild(name)
        if not button or not button:IsA("TextButton") then return end
        button:SetAttribute("GDHDisabled", not enabled)
        button.Active = enabled
        button.Selectable = enabled
        local background = button:FindFirstChild("Rectangle 1")
        local title = button:FindFirstChild("Title")
        if background and background:IsA("Frame") then
            background.BackgroundColor3 = if enabled then Theme.Colors.ButtonBG else Color3.fromRGB(116, 105, 157)
        end
        if title and title:IsA("TextLabel") then
            title.TextColor3 = if enabled then Theme.Colors.ButtonText else Color3.fromRGB(54, 49, 91)
        end
    end
    local hasPrev, hasNext = false, false
    if selectedIndex ~= nil and selected ~= nil then
        for i = 1, selectedIndex - 1 do
            if records[i].Corner == selected.Corner then
                hasPrev = true
                break
            end
        end
        for i = selectedIndex + 1, #records do
            if records[i].Corner == selected.Corner then
                hasNext = true
                break
            end
        end
    end
    setButtonState("Move up", hasPrev)
    setButtonState("Move down", hasNext)
end
updateFooterState()

local content = window:GetContentFrame()

rebuildRows = function()
    for _, child in ipairs(content:GetChildren()) do
        if child:GetAttribute("GDHLabelRow") then child:Destroy() end
    end
    local order = 1000
    for _, record in ipairs(records) do
        if record.Corner == currentCorner then
            local row = Instance.new("Frame")
            row.Name = "LabelRow"
            row.BackgroundTransparency = 1
            row.Size = UDim2.new(1, 0, 0, Theme.Layout.RowHeight)
            row.LayoutOrder = order
            row:SetAttribute("GDHLabelRow", true)
            row.Parent = content
            order += 1

            local edit = ButtonWidget({ Text = "E", Callback = function()
                selected = record
                local toggleApis = genv.GDH_ToggleRowApis
                if typeof(toggleApis) == "table" and toggleApis[settingsEnabledRow] then
                    toggleApis[settingsEnabledRow].SetState(record.Enabled)
                end
                local settingsField = settingsTextInput:FindFirstChild("Field")
                if settingsField and settingsField:IsA("TextBox") then settingsField.Text = record.RawText end
                if typeof(toggleApis) == "table" then
                    for key, actionRow in pairs(actionRows) do
                        if toggleApis[actionRow] then
                            toggleApis[actionRow].SetState(record[key] == true)
                        end
                    end
                end
                local rType = record.Type or "Text"
                local dropdownApis = genv.GDH_DropdownRowApis
                if typeof(dropdownApis) == "table" and dropdownApis[labelTypeDropdown] then
                    local typeIdx = table.find(labelTypeMap, rType) or 1
                    if dropdownApis[labelTypeDropdown].GetValue() ~= typeIdx then
                        dropdownApis[labelTypeDropdown].SetValue(typeIdx)
                    end
                end
                local sliderApis = genv.GDH_SliderRowApis
                if typeof(sliderApis) == "table" then
                    local values = {
                        math.floor(record.Color.R * 255 + 0.5),
                        math.floor(record.Color.G * 255 + 0.5),
                        math.floor(record.Color.B * 255 + 0.5),
                        record.Transparency,
                    }
                    for index, slider in ipairs(colorSliders) do
                        if sliderApis[slider] then sliderApis[slider].SetValue(values[index]) end
                    end
                    if rType == "Spacing" then
                        if sliderApis[spacingSlider] then
                            sliderApis[spacingSlider].SetValue(record.Size)
                        end
                    else
                        if sliderApis[sizeSlider] then
                            sliderApis[sizeSlider].SetValue(record.Size)
                        end
                        if rType == "CheatIndicator" and sliderApis[opacitySlider] then
                            sliderApis[opacitySlider].SetValue(1 - (record.Transparency / 255))
                        end
                    end
                end
                if syncSettingsVisibility then syncSettingsVisibility(rType) end
                if updateFooterState then updateFooterState() end
                local mouse = UserInputService:GetMouseLocation()
                settingsWindow:ShowAt(Vector2.new(mouse.X, mouse.Y), Vector2.new(8, 8))
            end })
            edit.Size = UDim2.fromOffset(S(18), Theme.Layout.ButtonHeight)
            edit.Parent = row

            local rType = record.Type or "Text"
            if rType == "Text" then
                record.RowSlider = nil
                local input = TextInputWidget({ Hint = "Label Text", Text = record.RawText, Callback = function(text)
                    record.RawText = text
                    scheduleSave()
                end })
                input.Position = UDim2.fromOffset(S(22), 0)
                input.Size = UDim2.new(1, -S(22), 0, Theme.Layout.ComboHeight)
                input.Parent = row
            elseif rType == "Spacing" then
                local rowSlider = Widget.Slider({
                    Name = "Spacing",
                    Suffix = "px",
                    Min = 0,
                    Max = 150,
                    Increment = 0.5,
                    Precision = 1,
                    Default = record.Size,
                    Callback = function(value)
                        record.Size = value
                        record.Controller:SetSpacerHeight(value)
                        if not syncingSlider then
                            local sliderApis = genv.GDH_SliderRowApis
                            if selected == record and typeof(sliderApis) == "table" and sliderApis[spacingSlider] then
                                syncingSlider = true
                                sliderApis[spacingSlider].SetValue(value)
                                syncingSlider = false
                            end
                        end
                        scheduleSave()
                    end,
                })
                rowSlider.Position = UDim2.fromOffset(S(22), 0)
                rowSlider.Size = UDim2.new(1, -S(22), 0, Theme.Layout.RowHeight)
                rowSlider.Parent = row
                record.RowSlider = rowSlider
            else
                local rowSlider = Widget.Slider({
                    Name = "Indicator Size",
                    Suffix = "px",
                    Min = 0.1,
                    Max = 4,
                    Increment = 0.05,
                    Precision = 2,
                    Default = record.Size,
                    Callback = function(value)
                        record.Size = value
                        record.Controller:SetTextSize(24 * value / 0.35)
                        if not syncingSlider then
                            local sliderApis = genv.GDH_SliderRowApis
                            if selected == record and typeof(sliderApis) == "table" and sliderApis[sizeSlider] then
                                syncingSlider = true
                                sliderApis[sizeSlider].SetValue(value)
                                syncingSlider = false
                            end
                        end
                        scheduleSave()
                    end,
                })
                rowSlider.Position = UDim2.fromOffset(S(22), 0)
                rowSlider.Size = UDim2.new(1, -S(22), 0, Theme.Layout.RowHeight)
                rowSlider.Parent = row
                record.RowSlider = rowSlider
            end
        end
    end
    updateEmpty(emptyLabel)
    task.defer(refreshWindowHeight)
end

genv.GDH_Labels = {
    Create = function(config)
        local record = createRecord({ Name = config.Name or "Custom text", Text = config.Text or "" })
        if rebuildRows then rebuildRows() end
        return record and record.Controller
    end,
    Items = records,
    Window = window,
    Variables = variables,
    SetVariable = function(name, value) variables[name] = value end,
    GetCorners = function() return corners end,
    GetCorner = function() return currentCorner end,
    SetCorner = function(corner)
        if table.find(corners, corner) then
            currentCorner = corner
            if rebuildRows then rebuildRows() end
            scheduleSave()
        end
    end,
    GetDisabled = function() return disabled end,
    SetDisabled = function(state)
        disabled = state == true
        refreshVisibility()
        scheduleSave()
    end,
    GetCornerPadding = function() return cornerPadding end,
    SetCornerPadding = function(value)
        cornerPadding = math.clamp(numberValue(value) or cornerPadding, 0, 256)
        for _, record in ipairs(records) do
            record.Controller:SetPosition(record.Corner, cornerPadding)
        end
        layoutLabels()
        scheduleSave()
    end,
    GetMidPadding = function() return midPadding end,
    SetMidPadding = function(value)
        midPadding = math.clamp(numberValue(value) or midPadding, 0, 256)
        layoutLabels()
        scheduleSave()
    end,
    GetTemplates = function() return templates end,
    AddFromTemplate = function(template)
        local record = createRecord(template)
        if rebuildRows then rebuildRows() end
        if emptyLabel then updateEmpty(emptyLabel) end
        return record
    end,
    ApplyRecord = function(record)
        applyRecordVisual(record)
        refreshVisibility()
        layoutLabels()
        if rebuildRows then rebuildRows() end
        scheduleSave()
    end,
    MoveRecord = function(record, dir: number)
        local idx = table.find(records, record)
        if not idx then return false end
        if dir < 0 then
            for i = idx - 1, 1, -1 do
                if records[i].Corner == record.Corner then
                    records[idx], records[i] = records[i], records[idx]
                    layoutLabels()
                    if rebuildRows then rebuildRows() end
                    scheduleSave()
                    return true
                end
            end
        else
            for i = idx + 1, #records do
                if records[i].Corner == record.Corner then
                    records[idx], records[i] = records[i], records[idx]
                    layoutLabels()
                    if rebuildRows then rebuildRows() end
                    scheduleSave()
                    return true
                end
            end
        end
        return false
    end,
    DeleteRecord = function(record)
        local idx = table.find(records, record)
        if not idx then return false end
        record.Controller:Destroy()
        table.remove(records, idx)
        if selected == record then selected = nil end
        layoutLabels()
        if rebuildRows then rebuildRows() end
        if updateFooterState then updateFooterState() end
        scheduleSave()
        return true
    end,
}

RunService.RenderStepped:Connect(function(dt)
    rainbowHue = (rainbowHue + dt * 0.125) % 1
    if dt > 0 then
        fpsSmoothed += ((1 / dt) - fpsSmoothed) * 0.1
    end

    local now = os.clock()
    updateCps(now)
    if now >= nextRuntimeUpdate then
        nextRuntimeUpdate = now + 0.1
        refreshRuntime(now)
    elseif inLevel and type(U) == "table" and type(activeLevel) == "table" then
        local scene = safeCall(U.GetLevelScene)
        local live = stepRunState(activeLevel, scene)
        refreshFastVariables(activeLevel, scene, live)
    end

    genv.GDH_CHEAT_INDICATOR_RED = inLevel and cheatedInCurrentAttempt == true

    local noclip = noclipEnabled()
    local pressed = next(pressedInputs) ~= nil
    for _, record in ipairs(records) do
        local visible = not disabled
            and record.Enabled
            and inLevel
            and (not record.Noclip or noclip)
        if visible then
            local rType = record.Type or "Text"
            if rType == "CheatIndicator" then
                local color = if cheatedInCurrentAttempt
                    then Color3.fromRGB(255, 0, 0)
                    else Color3.fromRGB(0, 255, 0)
                record.Controller:SetColor(color)
                record.Controller:SetTransparency(record.Transparency / 255)
                record.Controller:SetStrokeColor(Color3.fromRGB(0, 0, 0))
                record.Controller:SetStrokeTransparency(record.Transparency / 255)
                record.Controller:SetStrokeThickness(2)
            elseif rType == "Text" then
                local color = record.Color
                if record.Rainbow then
                    color = Color3.fromHSV(rainbowHue, 1, 1)
                elseif record.CPS and pressed then
                    color = Color3.fromRGB(0, 255, 0)
                end
                record.Controller:SetColor(color)
                record.Controller:SetStrokeColor(Color3.fromRGB(0, 0, 0))
                record.Controller:SetStrokeTransparency(record.Transparency / 255)
                record.Controller:SetStrokeThickness(2)
            end
        end
    end
end)

local function syncControlsFromState()
    local toggleApis = genv.GDH_ToggleRowApis
    if typeof(toggleApis) == "table" and toggleApis[disableToggle] then
        toggleApis[disableToggle].SetState(disabled)
    end
    local sliderApis = genv.GDH_SliderRowApis
    if typeof(sliderApis) == "table" then
        if sliderApis[cornerPaddingSlider] then
            sliderApis[cornerPaddingSlider].SetValue(cornerPadding)
        end
        if sliderApis[midPaddingSlider] then
            sliderApis[midPaddingSlider].SetValue(midPadding)
        end
    end
    local dropdownApis = genv.GDH_DropdownRowApis
    if typeof(dropdownApis) == "table" and dropdownApis[cornerDropdown] then
        local index = table.find(corners, currentCorner) or 1
        if dropdownApis[cornerDropdown].GetValue() ~= index then
            dropdownApis[cornerDropdown].SetValue(index)
        end
    end
end

refreshRuntime(os.clock())
rebuildRows()
task.defer(function()
    local savedState = loadState()
    if savedState ~= nil then
        applyLoadedState(savedState)
        syncControlsFromState()
    end
    savingEnabled = true
    rebuildRows()
end)
