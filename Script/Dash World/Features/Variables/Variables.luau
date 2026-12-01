local genv = (typeof(getgenv) == "function" and getgenv())
    or (typeof(_G) == "table" and _G)
    or (typeof(shared) == "table" and shared)
    or {}
local import = genv.Import
local Boot = import and import("Dash World/Features/DWBoot.luau") or nil
local U = nil
if Boot then
    U = Boot.Get()
end

local Variables = {}

local PLAYER_FIELDS = {
    "Attempts",
    "Jumps",
    "Normal %",
    "Position X",
    "Position Y",
    "Practice %",
    "Song ID",
    "Speed",
    "Level ID",
}

local function number(value: any): number?
    if type(value) == "number" then
        return value
    end
    local ok, result = pcall(tonumber, value)
    if ok then
        return result
    end
    return nil
end

local function isFloat(name: string): boolean
    return name == "Position X" or name == "Position Y" or name == "Speed"
end

local function parseEdit(text: string?, floatValue: boolean, current: any?): (number?, string?)
    local source = type(text) == "string" and text or ""
    local sign, deltaRaw = source:match("^%s*([%+%-])%s*([%d%.]+)%s*$")
    local raw
    if sign then
        raw = deltaRaw
    else
        raw = source:match("^%s*([-+]?[%d%.]+)%s*$")
    end
    local value = tonumber(raw or "")
    if value == nil then
        return nil, nil
    end
    if not floatValue then
        value = math.floor(value)
    end
    if sign == nil then
        return value, "set"
    end
    local base = number(current) or 0
    local result = sign == "+" and (base + value) or (base - value)
    if not floatValue then
        result = math.floor(result)
    end
    return result, sign == "+" and "add" or "sub"
end

local function clampValue(name: string, value: number): number
    if name == "Normal %" or name == "Practice %" then
        return math.max(0, math.min(100, value))
    end
    if name == "Attempts" or name == "Jumps" then
        return math.max(0, value)
    end
    return value
end

local function formatValue(value: any, floatValue: boolean): string
    local numeric = number(value)
    if numeric == nil then
        return tostring(value or "")
    end
    if not floatValue then
        return tostring(math.floor(numeric))
    end
    local text = string.format("%.6f", numeric):gsub("0+$", ""):gsub("%.$", "")
    return text
end

local function getPosition(player: any): Vector3?
    if type(player) ~= "table" then
        return nil
    end
    local ok, position = pcall(function()
        return player:getWorldPosition()
    end)
    if ok and typeof(position) == "Vector3" then
        return position
    end
    if typeof(player.position) == "Vector3" then
        return player.position
    end
    return nil
end

local function setPosition(player: any, x: number, y: number)
    if type(player) ~= "table" then
        return
    end
    local position = getPosition(player) or Vector3.zero
    local target = Vector3.new(x, y, position.Z)
    pcall(function()
        if type(player.setWorldPosition) == "function" then
            player:setWorldPosition(target)
        else
            player.position = target
        end
    end)
end

local function updateVelocity(level: any)
    if type(level) ~= "table" or type(U.GetPlayers) ~= "function" then
        return
    end
    local ok, players = pcall(U.GetPlayers, level)
    if not ok or type(players) ~= "table" then
        return
    end
    for _, player in pairs(players) do
        if type(player) == "table" then
            pcall(function()
                player:UpdateVelocityX()
            end)
        end
    end
end

local function runtime()
    if type(U) ~= "table" then
        return nil, nil, nil
    end
    local level = type(U.GetLevel) == "function" and U.Safe(U.GetLevel) or nil
    local scene = type(U.GetLevelScene) == "function" and U.Safe(U.GetLevelScene) or nil
    local player = type(U.GetPlayer) == "function" and U.Safe(U.GetPlayer) or nil
    return level, scene, player
end

local function storedProgress(scene: any): any?
    if type(scene) ~= "table" then
        return nil
    end
    local progress = rawget(scene, "_levelProgress")
    if type(progress) ~= "table" then
        local data = rawget(scene, "_levelData")
        if type(data) == "table" then
            progress = rawget(data, "progress")
        end
    end
    if type(progress) ~= "table" then
        return nil
    end
    return progress
end

local function pushProgress(progress: any, level: any, scene: any)
    if type(progress) ~= "table" then
        return
    end
    local ok, networker = pcall(function()
        return require(game.ReplicatedStorage.Packages.Networker)
    end)
    if not ok or type(networker) ~= "table" or type(networker.InvokeServer) ~= "function" then
        return
    end
    local data = type(scene) == "table" and rawget(scene, "_levelData") or nil
    local levelId = rawget(progress, "levelId")
    if levelId == nil and type(data) == "table" then
        levelId = rawget(data, "id")
    end
    local levelData = type(data) == "table" and rawget(data, "data") or nil
    if type(levelId) ~= "number" or type(levelData) ~= "string" then
        return
    end
    local spent = type(level) == "table" and number(rawget(level, "timeSpent")) or nil
    if spent == nil then
        spent = type(level) == "table" and number(rawget(level, "attemptTimeSpent")) or nil
    end
    local stars = type(data) == "table" and number(rawget(data, "stars")) or nil
    local function coin(key: string): boolean
        local value = rawget(progress, key)
        return value == 1 or value == true
    end
    pcall(function()
        networker:InvokeServer(
            "LevelAttempt_RF",
            spent or 0,
            levelId,
            number(rawget(progress, "percentage")) or 0,
            number(rawget(progress, "practicePercentage")) or 0,
            stars or 0,
            coin("hasCoin1"),
            coin("hasCoin2"),
            coin("hasCoin3"),
            levelData
        )
    end)
end

local selectedFunctions = {}
local objectFields = { "id", "objectId", "objectID", "_id", "objectIndex", "selectedObjectIndex" }
local holderFields = { "selectedObjectIndex", "_selectedObjectIndex", "objectIndex", "objectId" }

local function selectedObjects(level: any, scene: any): any?
    local function finish(list)
        if type(list) == "table" then
            return list
        end
        return nil
    end
    if type(level) == "table" then
        local fn = rawget(level, "getSelectedGameObjects")
        if type(fn) ~= "function" and type(U.Proto) == "function" then
            local ok, proto = pcall(U.Proto, level)
            if ok and type(proto) == "table" then
                fn = proto.getSelectedGameObjects
            end
        end
        if type(fn) == "function" then
            local ok, list = pcall(fn, level)
            if ok then
                local result = finish(list)
                if result then
                    return result
                end
            end
        end
    end
    for _, fn in ipairs(selectedFunctions) do
        for _, holder in ipairs({ scene, level }) do
            if type(holder) == "table" then
                local ok, list = pcall(fn, holder)
                if ok then
                    local result = finish(list)
                    if result then
                        return result
                    end
                end
            end
        end
    end
    return nil
end

local function objectTarget(level: any, scene: any): (any?, string?)
    local list = selectedObjects(level, scene)
    if type(list) == "table" then
        for _, item in pairs(list) do
            if type(item) == "table" then
                for _, field in ipairs(objectFields) do
                    local ok, value = pcall(function()
                        return item[field]
                    end)
                    if ok and value ~= nil then
                        return item, field
                    end
                end
            end
        end
    end
    for _, holder in ipairs({ level, scene }) do
        if type(holder) == "table" then
            for _, field in ipairs(holderFields) do
                local ok, value = pcall(function()
                    return holder[field]
                end)
                if ok and value ~= nil then
                    return holder, field
                end
            end
        end
    end
    return nil, nil
end

local function readValue(name: string): (any?, boolean)
    local level, scene, player = runtime()
    if name == "Object ID" then
        local target, field = objectTarget(level, scene)
        if target and field then
            return rawget(target, field), false
        end
        return nil, false
    end
    local progress = storedProgress(scene)
    if name == "Attempts" then
        if type(progress) == "table" and rawget(progress, "totalAttempts") ~= nil then
            return rawget(progress, "totalAttempts"), false
        end
        if type(level) ~= "table" then
            return nil, false
        end
        local value = rawget(level, "attempts")
        if value == nil and type(level.getAttempts) == "function" then
            value = U.Safe(function()
                return level:getAttempts()
            end)
        end
        return value, false
    end
    if name == "Jumps" then
        if type(progress) == "table" and rawget(progress, "totalJumps") ~= nil then
            return rawget(progress, "totalJumps"), false
        end
        if type(level) ~= "table" then
            return nil, false
        end
        local value = rawget(level, "jumps")
        if value == nil and type(level.getJumps) == "function" then
            value = U.Safe(function()
                return level:getJumps()
            end)
        end
        return value, false
    end
    if name == "Normal %" then
        if type(progress) == "table" and rawget(progress, "percentage") ~= nil then
            return rawget(progress, "percentage"), false
        end
        if type(level) ~= "table" then
            return nil, false
        end
        return rawget(level, "percentage"), false
    end
    if name == "Practice %" then
        if type(progress) == "table" and rawget(progress, "practicePercentage") ~= nil then
            return rawget(progress, "practicePercentage"), false
        end
        if type(level) ~= "table" then
            return nil, false
        end
        local value = rawget(level, "practicePercentage")
        if value == nil then
            value = rawget(level, "practicePercent")
        end
        if value == nil then
            value = rawget(level, "percentage")
        end
        return value, false
    end
    if type(level) ~= "table" then
        return nil, isFloat(name)
    end
    if name == "Song ID" then
        local settings = rawget(level, "levelSettings")
        local value = type(settings) == "table" and rawget(settings, "songId") or nil
        if value == nil then
            value = rawget(level, "songId")
        end
        return value, false
    end
    if name == "Speed" then
        local value = rawget(level, "levelSpeed")
        if value == nil and type(level.getGameplaySpeed) == "function" then
            value = U.Safe(function()
                return level:getGameplaySpeed()
            end)
        end
        return value, true
    end
    if name == "Level ID" then
        local value = rawget(level, "id")
        if value == nil then
            value = rawget(level, "serverId")
        end
        if value == nil and type(scene) == "table" then
            value = rawget(scene, "_levelId")
        end
        return value, false
    end
    if name == "Position X" or name == "Position Y" then
        local position = getPosition(player)
        if position == nil then
            return nil, true
        end
        return name == "Position X" and position.X or position.Y, true
    end
    return nil, isFloat(name)
end

local function writeValue(name: string, value: number)
    local level, scene, player = runtime()
    if name == "Object ID" then
        local target, field = objectTarget(level, scene)
        if target and field then
            pcall(function()
                target[field] = value
            end)
        end
        return
    end
    if type(level) ~= "table" then
        return
    end
    local progress = storedProgress(scene)
    if name == "Attempts" then
        if type(progress) == "table" then
            rawset(progress, "totalAttempts", value)
            pushProgress(progress, level, scene)
        end
        rawset(level, "attempts", value)
    elseif name == "Jumps" then
        if type(progress) == "table" then
            rawset(progress, "totalJumps", value)
            pushProgress(progress, level, scene)
        end
        rawset(level, "jumps", value)
    elseif name == "Normal %" then
        if type(progress) == "table" then
            rawset(progress, "percentage", value)
            pushProgress(progress, level, scene)
        end
        rawset(level, "percentage", value)
    elseif name == "Practice %" then
        if type(progress) == "table" then
            rawset(progress, "practicePercentage", value)
            pushProgress(progress, level, scene)
        end
        if rawget(level, "practicePercentage") ~= nil then
            rawset(level, "practicePercentage", value)
        elseif rawget(level, "practicePercent") ~= nil then
            rawset(level, "practicePercent", value)
        else
            rawset(level, "percentage", value)
        end
    elseif name == "Song ID" then
        local settings = rawget(level, "levelSettings")
        if type(settings) == "table" then
            rawset(settings, "songId", value)
        end
        if rawget(level, "songId") ~= nil then
            rawset(level, "songId", value)
        end
    elseif name == "Speed" then
        rawset(level, "levelSpeed", value)
        if rawget(level, "speed") ~= nil then
            rawset(level, "speed", value)
        end
        updateVelocity(level)
    elseif name == "Level ID" then
        rawset(level, "id", value)
        if rawget(level, "serverId") ~= nil then
            rawset(level, "serverId", value)
        end
    elseif name == "Position X" or name == "Position Y" then
        local position = getPosition(player) or Vector3.zero
        if name == "Position X" then
            setPosition(player, value, position.Y)
        else
            setPosition(player, position.X, value)
        end
    end
end

function Variables.Setup(window)
    if type(U) ~= "table" or type(window) ~= "table" then
        return
    end
    if type(U.FindFunctions) == "function" and type(U.Safe) == "function" then
        local found = U.Safe(function()
            return U.FindFunctions("getSelectedGameObjects")
        end)
        if type(found) == "table" then
            selectedFunctions = found
        end
    end

    local category = "Creator"
    local creatorVariable = "Object ID"
    local playerVariable = PLAYER_FIELDS[1]
    local variable = creatorVariable
    local creatorRow = nil
    local playerRow = nil
    local inputRow = nil
    local textBox = nil

    local function findTextBox(row)
        if typeof(row) ~= "Instance" or type(row.GetDescendants) ~= "function" then
            return nil
        end
        for _, item in ipairs(row:GetDescendants()) do
            if typeof(item) == "Instance" and item:IsA("TextBox") then
                return item
            end
        end
        return nil
    end

    local function setText(text)
        if typeof(textBox) ~= "Instance" then
            return
        end
        local apis = genv.GDH_TextRowApis
        local pill = textBox.Parent
        local api = type(apis) == "table" and typeof(pill) == "Instance" and apis[pill] or nil
        if type(api) == "table" and type(api.SetText) == "function" then
            pcall(api.SetText, text)
            return
        end
        pcall(function()
            textBox.Text = text
            if typeof(pill) == "Instance" then
                pill:SetAttribute("Value", text)
            end
        end)
    end

    local function getText()
        if typeof(textBox) ~= "Instance" then
            return ""
        end
        local ok, text = pcall(function()
            return textBox.Text
        end)
        return ok and type(text) == "string" and text or ""
    end

    local function closeRow(row)
        if typeof(row) ~= "Instance" or row.Visible then
            return
        end
        local apis = genv.GDH_DropdownRowApis
        local api = type(apis) == "table" and apis[row] or nil
        if type(api) == "table" and type(api.Close) == "function" then
            pcall(api.Close, true)
        end
    end

    local function applyCategory()
        if category == "Creator" then
            if typeof(creatorRow) == "Instance" then
                creatorRow.Visible = true
            end
            if typeof(playerRow) == "Instance" then
                playerRow.Visible = false
            end
            variable = creatorVariable
        else
            if typeof(creatorRow) == "Instance" then
                creatorRow.Visible = false
            end
            if typeof(playerRow) == "Instance" then
                playerRow.Visible = true
            end
            variable = playerVariable
        end
        closeRow(creatorRow)
        closeRow(playerRow)
    end

    window:AddDropdown({
        Label = "",
        Options = { "Creator", "Player" },
        Default = 1,
        Callback = function(_index, option)
            category = option == "Player" and "Player" or "Creator"
            applyCategory()
        end,
    })

    creatorRow = window:AddDropdown({
        Label = "",
        Options = { "Object ID" },
        Default = 1,
        Callback = function(_index, option)
            if type(option) == "string" then
                creatorVariable = option
                if category == "Creator" then
                    variable = option
                end
            end
        end,
    })

    playerRow = window:AddDropdown({
        Label = "",
        Options = PLAYER_FIELDS,
        Default = 1,
        Callback = function(_index, option)
            if type(option) == "string" then
                playerVariable = option
                if category == "Player" then
                    variable = option
                end
            end
        end,
    })

    applyCategory()

    inputRow = window:AddInputRow({
        Hint = "Value",
        Text = "",
    })
    textBox = findTextBox(inputRow)

    local function doGet()
        local value, floatValue = readValue(variable)
        setText(value == nil and "" or formatValue(value, floatValue))
    end

    local function doSet()
        local floatValue = isFloat(variable)
        local current = readValue(variable)
        local value = parseEdit(getText(), floatValue, current)
        if value == nil then
            return
        end
        writeValue(variable, clampValue(variable, value))
    end

    window:AddButtonRow({
        {
            Text = "Get",
            Callback = doGet,
        },
        {
            Text = "Set",
            Callback = doSet,
        },
    })
end

return Variables
