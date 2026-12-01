local ReplicatedStorage = game:GetService("ReplicatedStorage")

local U = nil
local F = nil
local function load()
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
    local import = genv.Import
    U = import and import("Dash World/Features/DWUtil.luau") or U
    F = import and import("Dash World/Features/DWFactory.luau") or F
end
load()

local VerifyHack = {}

local queue = {}
local queued = {}
local done = {}
local failed = {}
local workerRunning = false
local sessionId = 0

local function setStatus(text)
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or {}
    genv.GDH_DW_VERIFY_STATUS = text
end

local function requireModule(path)
    local ok, module = pcall(function()
        return require(path)
    end)
    if ok and type(module) == "table" then
        return module
    end
    return nil
end

local Networker = nil
local rawInvoke = nil
local rawFire = nil

local LevelClass = nil
local Macros = nil
local ItemPersistence = nil
local MacroClass = nil

local function captureNetworker()
    if Networker == nil then
        Networker = requireModule(ReplicatedStorage.Packages.Networker)
    end
    rawInvoke = type(Networker) == "table" and Networker.InvokeServer or nil
    rawFire = type(Networker) == "table" and Networker.FireServerUnreliable or nil
end

local function preloadModules()
    if LevelClass == nil then
        LevelClass = requireModule(ReplicatedStorage.Shared.Classes.Level)
    end
    if Macros == nil then
        Macros = requireModule(ReplicatedStorage.Shared.Classes.Level.Mixins.Macros)
    end
    if ItemPersistence == nil then
        ItemPersistence = requireModule(ReplicatedStorage.Shared.Classes.Level.Mixins.ItemPersistence)
    end
    if MacroClass == nil then
        MacroClass = requireModule(ReplicatedStorage.Shared.Classes.Level.Macro)
    end
end

captureNetworker()
preloadModules()

local function invoke(method, ...)
    if type(Networker) ~= "table" or type(rawInvoke) ~= "function" then
        return nil
    end
    local ok, response = pcall(rawInvoke, Networker, method, ...)
    if ok then
        return response
    end
    return nil
end

local function fireUnreliable(method, ...)
    if type(Networker) ~= "table" or type(rawFire) ~= "function" then
        return false
    end
    local ok = pcall(rawFire, Networker, method, ...)
    return ok == true
end

local function getLevel(id)
    local response = invoke("GetUserLevel", id)
    if type(response) ~= "table" or response.ok == false or type(response.body) ~= "table" then
        return nil
    end
    local level = response.body.result
    if type(level) ~= "table" then
        return nil
    end
    return level
end

local function markVerifiedRows(id)
    if typeof(getgc) ~= "function" then
        return
    end
    for _, value in pairs(getgc(true) or {}) do
        if type(value) == "table" and rawget(value, "isVerified") == 0 then
            local rowId = rawget(value, "id")
            local hasIdentity = type(rawget(value, "name")) == "string"
                or type(rawget(value, "data")) == "string"
            if hasIdentity and (id == nil or rowId == id) then
                value.isVerified = 1
            end
        end
    end
end

local function startWorker()
    if workerRunning then
        return
    end
    workerRunning = true
    task.spawn(function()
        local workerSession = sessionId
        while workerSession == sessionId do
            local nextId = table.remove(queue, 1)
            if type(nextId) ~= "number" then
                workerRunning = false
                return
            end
            setStatus("Verifying level " .. nextId)
            local called, ok, reason = pcall(VerifyHack._verify, nextId, workerSession)
            if not called then
                ok = false
                reason = tostring(ok)
            end
            if workerSession ~= sessionId then
                return
            end
            if ok then
                done[nextId] = true
                markVerifiedRows(nextId)
                setStatus("Level " .. nextId .. " verified")
            else
                failed[nextId] = reason or "failed"
                setStatus("Level " .. nextId .. " failed: " .. tostring(reason))
            end
            task.wait()
        end
        workerRunning = false
    end)
end

local function observeLevel(level)
    if type(level) ~= "table" then
        return
    end
    local id = rawget(level, "id")
    if type(id) ~= "number" or id <= 0 then
        return
    end
    if rawget(level, "isVerified") == 1 then
        done[id] = true
        markVerifiedRows(id)
        setStatus("Level " .. id .. " already verified")
        return
    end
    if done[id] or queued[id] or #queue >= 24 then
        return
    end
    queued[id] = true
    queue[#queue + 1] = id
    startWorker()
end

local function observeRows(rows)
    if type(rows) ~= "table" then
        return
    end
    for _, row in pairs(rows) do
        observeLevel(row)
    end
end

local function scanFunction(target, depth, seen)
    if type(target) ~= "function" or seen[target] or depth <= 0
        or type(debug) ~= "table" or type(debug.getinfo) ~= "function"
        or type(debug.getupvalue) ~= "function" then
        return nil
    end
    seen[target] = true
    for index = 1, debug.getinfo(target, "u").nups do
        local value = debug.getupvalue(target, index)
        if type(value) == "table" and type(rawget(value, "id")) == "number"
            and type(rawget(value, "data")) == "string" then
            return value
        end
        if type(value) == "function" then
            local found = scanFunction(value, depth - 1, seen)
            if found ~= nil then
                return found
            end
        end
    end
    return nil
end

local function findCurrentLevel()
    if U and type(U.FindFunctions) == "function" then
        local seen = {}
        for _, fragment in ipairs({
            "OnlineLevelViewScene",
            "OnlineLevelView",
            "Scenes.Online",
            "ReplicatedStorage.UserInterface",
        }) do
            for _, target in ipairs(U.FindFunctions("copyLevel", fragment)) do
                if not seen[target] then
                    seen[target] = true
                    local found = scanFunction(target, 4, {})
                    if found ~= nil then
                        return found
                    end
                end
            end
        end
    end
    if typeof(getgc) == "function" then
        for _, value in pairs(getgc(true) or {}) do
            if type(value) == "table" and type(rawget(value, "id")) == "number"
                and type(rawget(value, "data")) == "string"
                and rawget(value, "isVerified") == 0 then
                return value
            end
        end
    end
    return nil
end

local function queueInitialLevels()
    local current = findCurrentLevel()
    if current ~= nil then
        observeLevel(current)
    end
    for page = 1, 5 do
        local response = invoke("SearchUserLevels", "levels", "", page)
        if type(response) ~= "table" or type(response.body) ~= "table"
            or type(response.body.rows) ~= "table" or #response.body.rows == 0 then
            break
        end
        observeRows(response.body.rows)
    end
end

local function coinValue(coins, index)
    if type(coins) ~= "table" then
        return false
    end
    local value = coins[index]
    return value == true or value == 1
end

local function readNumber(callback, fallback)
    local ok, value = pcall(callback)
    if ok then
        local number = tonumber(value)
        if number then
            return number
        end
    end
    return fallback
end

local function waitForServerFlag(id, timeout)
    if type(id) ~= "number" then
        return false
    end
    local deadline = os.clock() + (tonumber(timeout) or 10)
    while os.clock() < deadline do
        local level = getLevel(id)
        if type(level) == "table" and rawget(level, "isVerified") == 1 then
            return true
        end
        task.wait(0.2)
    end
    return false
end

local function submitAttempt(stats, macroString, id)
    local timeSpent = math.max(1, math.floor(tonumber(stats.timeSpent) or 0))
    local levelTime = tonumber(stats.levelTime) or (timeSpent / 1000)
    if levelTime <= 0 then
        levelTime = timeSpent / 1000
    end

    invoke("LevelBegin", "UserLevel", id)
    fireUnreliable("LevelCountAttempt", math.ceil(tonumber(stats.jumps) or 0), levelTime)
    local response = invoke(
        "LevelAttempt",
        tonumber(stats.percentage) or 100,
        timeSpent,
        tonumber(stats.points) or 0,
        tonumber(stats.jumps) or 0,
        tonumber(stats.attemptInt) or math.ceil(timeSpent / 1000),
        coinValue(stats.coins, 1),
        coinValue(stats.coins, 2),
        coinValue(stats.coins, 3),
        macroString,
        levelTime
    )
    invoke("LevelEnd")

    local body = type(response) == "table" and response.body or nil
    local best = type(body) == "table" and tonumber(body.bestPercentage) or nil
    if best ~= nil and best < 100 then
        return false, "server"
    end
    if waitForServerFlag(id, 4) then
        setStatus("Level " .. id .. " verified on server")
        return true
    end
    return false, "server"
end

local function buildMacro(plan, tail)
    if type(MacroClass) ~= "table" or type(MacroClass.create) ~= "function" then
        preloadModules()
    end
    local macroClass = MacroClass
    if type(macroClass) ~= "table" or type(macroClass.create) ~= "function" then
        return nil, 0
    end
    local okCreate, macro = pcall(function()
        return macroClass:create()
    end)
    if not okCreate or type(macro) ~= "table" then
        return nil, 0
    end

    local hold = tonumber(plan.hold) or 0.12
    if hold <= 0 then
        hold = 0.12
    end
    local tailTime = tonumber(tail) or 10
    if tailTime <= 0 then
        tailTime = 10
    end

    local jumpTimes = {}
    local interval = tonumber(plan.interval) or 0
    if interval > 0 then
        local phase = tonumber(plan.jumpAt) or 0.05
        local stamp = phase
        while stamp < tailTime do
            jumpTimes[#jumpTimes + 1] = stamp
            stamp = stamp + interval
        end
    elseif type(plan.jumpAt) == "table" then
        for _, value in ipairs(plan.jumpAt) do
            local stamp = tonumber(value)
            if stamp ~= nil then
                jumpTimes[#jumpTimes + 1] = stamp
            end
        end
    elseif type(plan.jumpAt) == "number" then
        jumpTimes[1] = plan.jumpAt
    end
    table.sort(jumpTimes)

    local okBuild = pcall(function()
        macro:addCategory(5)
        macro:addCategory(3)
        for _, stamp in ipairs(jumpTimes) do
            macro:recordInput(5, stamp)
            macro:recordInput(5, stamp + hold)
        end
        macro:recordInput(3, tailTime)
        macro:recordInput(3, tailTime + 0.01)
    end)
    if not okBuild then
        return nil, 0
    end

    local okSave, saved = pcall(function()
        return macro:saveMacro(true)
    end)
    if okSave and type(saved) == "string" then
        return saved, #jumpTimes
    end
    return nil, 0
end

local function statsFromSimulation(result, macroString, jumps)
    if type(result) ~= "table" then
        return nil
    end
    if result.completed ~= true or result.died == true then
        return nil
    end
    local percentage = readNumber(function()
        return result.percentage
    end, 0)
    local seconds = readNumber(function()
        return result.seconds
    end, 0)
    if percentage < 100 then
        return nil
    end
    return {
        percentage = percentage,
        timeSpent = math.max(1, math.floor(seconds * 1000)),
        points = 0,
        jumps = jumps,
        attemptInt = math.max(1, math.ceil(seconds)),
        levelTime = seconds > 0 and seconds or 0.001,
        coins = type(result.collectedCoins) == "table" and result.collectedCoins or nil,
    }, macroString
end

local function getLevelTiming(data)
    if type(LevelClass) ~= "table" or type(LevelClass.create) ~= "function" then
        preloadModules()
    end
    local levelClass = LevelClass
    if type(levelClass) ~= "table" or type(levelClass.create) ~= "function" then
        return 10
    end
    local okCreate, levelInstance = pcall(levelClass.create, levelClass, nil, true)
    if not okCreate or type(levelInstance) ~= "table" then
        return 10
    end
    pcall(function()
        levelInstance:loadFromLevelData({ data = data })
    end)
    local ending = tonumber(rawget(levelInstance, "levelXEndingPosition"))
    local speed = tonumber(rawget(levelInstance, "levelSpeed"))
    pcall(function()
        levelInstance:destroy()
    end)
    if ending ~= nil and speed ~= nil and speed > 0 then
        return math.max(1, ending / speed)
    end
    return 10
end

local function playLevel(data, plan)
    if type(LevelClass) ~= "table" or type(Macros) ~= "table"
        or type(ItemPersistence) ~= "table" then
        preloadModules()
    end
    local levelClass = LevelClass
    local macros = Macros
    local persistence = ItemPersistence
    if type(levelClass) ~= "table" or type(levelClass.create) ~= "function"
        or type(macros) ~= "table" or type(macros.seedAttempt) ~= "function"
        or type(persistence) ~= "table"
        or type(persistence.seedAttemptPersistence) ~= "function" then
        return nil, nil, "modules"
    end

    local okCreate, levelInstance = pcall(levelClass.create, levelClass, nil, true)
    if not okCreate or type(levelInstance) ~= "table" then
        return nil, nil, "instance"
    end
    local okLoad = pcall(function()
        levelInstance:loadFromLevelData({ data = data })
    end)
    if not okLoad then
        pcall(function()
            levelInstance:destroy()
        end)
        return nil, nil, "load"
    end
    pcall(macros.seedAttempt, levelInstance)
    pcall(persistence.seedAttemptPersistence, levelInstance)

    local ending = tonumber(rawget(levelInstance, "levelXEndingPosition"))
    local speed = tonumber(rawget(levelInstance, "levelSpeed"))
    local expected = 10
    if ending ~= nil and speed ~= nil and speed > 0 then
        expected = math.max(1, ending / speed)
    end
    local probeTail = tonumber(plan.tail) or (expected + 0.02)
    local probeMacro, jumps = buildMacro(plan, probeTail)
    if type(probeMacro) ~= "string" then
        pcall(function()
            levelInstance:destroy()
        end)
        return nil, nil, "macro"
    end

    local okSim, result = pcall(function()
        return levelInstance:simulateMacro(probeMacro, probeTail + 5, 10)
    end)
    if not okSim or type(result) ~= "table" or result.completed ~= true
        or result.died == true or tonumber(result.percentage) < 100 then
        pcall(function()
            levelInstance:destroy()
        end)
        return nil, nil, "incomplete"
    end

    local seconds = tonumber(result.seconds) or probeTail
    local finalMacro = nil
    local finalResult = nil
    for _, offset in ipairs({ 0.008, 0.01, 0.005, 0.02 }) do
        local tail = math.floor((seconds + offset) * 1000 + 0.5) / 1000
        local candidate = buildMacro(plan, tail)
        if type(candidate) == "string" then
            local okCandidate, candidateResult = pcall(function()
                return levelInstance:simulateMacro(candidate, tail + 5, 10)
            end)
            if okCandidate and type(candidateResult) == "table"
                and candidateResult.completed == true and candidateResult.died ~= true
                and tonumber(candidateResult.percentage) >= 100 then
                finalMacro = candidate
                finalResult = candidateResult
                break
            end
        end
    end

    pcall(function()
        levelInstance:destroy()
    end)
    if type(finalMacro) ~= "string" then
        return nil, nil, "incomplete"
    end
    local stats = statsFromSimulation(finalResult, finalMacro, jumps)
    if stats == nil then
        return nil, nil, "incomplete"
    end
    return stats, finalMacro, nil
end

function VerifyHack._verify(id, currentSession)
    if type(id) ~= "number" or id <= 0 then
        return false, "id"
    end
    if currentSession ~= sessionId then
        return false, "stale"
    end

    local level = getLevel(id)
    if type(level) ~= "table" then
        return false, "level"
    end
    if rawget(level, "isVerified") == 1 then
        return true
    end
    local data = rawget(level, "data")
    if type(data) ~= "string" or #data < 10 then
        return false, "data"
    end

    local expected = getLevelTiming(data)
    local plans = {}
    local function addPlan(jumpAt, hold, interval)
        plans[#plans + 1] = { jumpAt = jumpAt, hold = hold, interval = interval }
    end

    addPlan(nil, 0.12, nil)
    addPlan(0.05, expected, nil)
    for _, stamp in ipairs({ 0.1, 0.15, 0.2, 0.25, 0.3 }) do
        addPlan(stamp, 0.12, nil)
    end
    for _, phase in ipairs({ 0.05, 0.2, 0.35 }) do
        for _, interval in ipairs({ 0.4, 0.6, 0.8, 1, 1.5, 2, 3 }) do
            addPlan(phase, 0.12, interval)
        end
    end
    for _, hold in ipairs({ 0.12, 0.2 }) do
        local steps = math.min(60, math.max(8, math.ceil(expected / 0.1)))
        for index = 0, steps - 1 do
            local stamp = 0.05 + (expected - 0.05) * index / math.max(1, steps - 1)
            addPlan(stamp, hold, nil)
        end
    end

    for index, plan in ipairs(plans) do
        if currentSession ~= sessionId then
            return false, "stale"
        end
        local stats, macroString, reason = playLevel(data, plan)
        if stats and macroString then
            local verified, submitReason = submitAttempt(stats, macroString, id)
            if verified then
                return true
            end
            failed[id] = submitReason or "server"
        elseif reason then
            failed[id] = reason
        end
        if index < #plans then
            task.wait()
        end
    end
    return false, "incomplete"
end

function VerifyHack.Setup(window)
    if not U or not F then
        return
    end
    F.Toggle(window, {
        Name = "Verify Hack",
        Default = false,
        Description = "Verifies the opened level immediately and future saves/uploads in the background.",
        OnEnable = function()
            local cleanups = {}
            local ok, err = pcall(function()
                sessionId += 1
                queue = {}
                queued = {}
                failed = {}
                workerRunning = false
                setStatus("Verifying your levels")

                if type(rawInvoke) ~= "function" then
                    captureNetworker()
                end

                cleanups[#cleanups + 1] = U.HookNetworker("GetUserLevel", "dw_verify_get_level", function(original, self, method, ...)
                    local response = original(self, method, ...)
                    if type(response) == "table" and type(response.body) == "table" then
                        observeLevel(response.body.result)
                    end
                    return response
                end)

                local function hookList(methodName, key)
                    return U.HookNetworker(methodName, key, function(original, self, method, ...)
                        local args = table.pack(...)
                        local response = original(self, method, table.unpack(args, 1, args.n))
                        if type(response) == "table" and type(response.body) == "table" then
                            observeRows(response.body.rows)
                        end
                        return response
                    end)
                end

                cleanups[#cleanups + 1] = hookList("SearchUserLevels", "dw_verify_list")
                cleanups[#cleanups + 1] = hookList("SearchVerifiableUserLevels", "dw_verify_shared_list")
                cleanups[#cleanups + 1] = hookList("SearchTrashedUserLevels", "dw_verify_trashed_list")

                cleanups[#cleanups + 1] = U.HookNetworker("UpdateUserLevel", "dw_verify_save", function(original, self, method, ...)
                    local args = table.pack(...)
                    local response = original(self, method, table.unpack(args, 1, args.n))
                    if type(response) == "table" and response.ok == true then
                        observeLevel({ id = args[1], isVerified = 0 })
                    end
                    return response
                end)

                cleanups[#cleanups + 1] = U.HookNetworker("UploadLevel", "dw_verify_upload", function(original, self, method, ...)
                    local args = table.pack(...)
                    local id = args[1]
                    if type(id) == "number" and not waitForServerFlag(id, 0.2) then
                        setStatus("Verifying before upload " .. id)
                        local called, verified, reason = pcall(VerifyHack._verify, id, sessionId)
                        if not called then
                            reason = tostring(verified)
                            verified = false
                        end
                        if verified then
                            done[id] = true
                            markVerifiedRows(id)
                        else
                            failed[id] = reason or "failed"
                        end
                    end
                    return original(self, method, table.unpack(args, 1, args.n))
                end)

                cleanups[#cleanups + 1] = function()
                    sessionId += 1
                    queue = {}
                    queued = {}
                    workerRunning = false
                    setStatus("Verify Hack stopped")
                end

                local scanSession = sessionId
                task.spawn(function()
                    if scanSession ~= sessionId then
                        return
                    end
                    local scanOk, scanErr = pcall(queueInitialLevels)
                    if not scanOk then
                        setStatus("Verify Hack scan failed: " .. tostring(scanErr))
                    end
                end)
            end)
            if not ok then
                setStatus("Verify Hack error: " .. tostring(err))
            end
            return cleanups
        end,
    })
end

return VerifyHack
