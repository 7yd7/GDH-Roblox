local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local genv = (typeof(getgenv) == "function" and getgenv())
    or (typeof(_G) == "table" and _G)
    or (typeof(shared) == "table" and shared)
    or {}

local Util = {}
local BLOCK = {}
local HANDLED = {}
local NIL = {}
Util.BLOCK = BLOCK
Util.HANDLED = HANDLED

local hookRegistry = {}
local hookSeq = 0
local functionCache = {}
local levelListeners = {}
local currentLevel = nil
local fastWaitActive = false
local originalWait = task.wait
local unlockCount = 0
local originalBoughtMetatable = nil

local function safe(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, result = pcall(fn, ...)
    if ok then
        return result
    end
    return nil
end

local sharedJobs = {}
local sharedConn = nil

local function runSharedJobs(dt)
    local now = os.clock()
    for index = #sharedJobs, 1, -1 do
        local job = sharedJobs[index]
        if now >= job.next then
            job.next = now + job.interval
            pcall(job.fn, dt)
        end
    end
end

function Util.ThrottledHeartbeat(fn, interval)
    if type(fn) ~= "function" then
        return function() end
    end
    local job = {
        fn = fn,
        interval = type(interval) == "number" and math.max(0, interval) or 0,
        next = 0,
    }
    sharedJobs[#sharedJobs + 1] = job
    if sharedConn == nil then
        sharedConn = RunService.Heartbeat:Connect(runSharedJobs)
    end
    return function()
        for index, value in ipairs(sharedJobs) do
            if value == job then
                table.remove(sharedJobs, index)
                break
            end
        end
        if #sharedJobs == 0 and sharedConn ~= nil then
            sharedConn:Disconnect()
            sharedConn = nil
        end
    end
end

function Util.Heartbeat(fn)
    return Util.ThrottledHeartbeat(fn, 0)
end

function Util.Genv()
    return genv
end

function Util.Safe(fn, ...)
    return safe(fn, ...)
end

function Util.Import(path)
    local import = genv.Import
    if import then
        local ok, result = pcall(function()
            return import(path)
        end)
        if ok and result ~= nil then
            return result
        end
    end
    local modules = genv.GDH_MODULES
    local key = path
    if key:sub(1, 7) ~= "Script/" then
        key = "Script/" .. key
    end
    local factory = modules and modules[key]
    if typeof(factory) == "function" then
        local ok, result = pcall(factory)
        if ok then
            return result
        end
    end
    return nil
end

local directorCache = NIL

function Util.GetDirector()
    if directorCache ~= NIL then
        return directorCache or nil
    end
    local ok, director = pcall(function()
        local packages = ReplicatedStorage:FindFirstChild("Packages")
        local nodekit = packages and packages:FindFirstChild("Nodekit")
        local module = nodekit and nodekit:FindFirstChild("Director")
        return module and require(module) or nil
    end)
    if ok and type(director) == "table" then
        directorCache = director
        return director
    end
    return nil
end

function Util.GetScene()
    local director = Util.GetDirector()
    if not director then
        return nil
    end
    local instance = safe(function()
        return director.getInstance and director.getInstance()
    end)
    local stack = instance and instance.sceneStack
    local scene = stack and stack[#stack]
    if not scene then
        scene = safe(function()
            return director.getRunningScene and director.getRunningScene()
        end)
    end
    return scene
end

local gcLevel = NIL
local gcLevelAt = 0

local function isLiveLevel(object)
    if type(object) ~= "table" then
        return false
    end
    local hasStep = type(rawget(object, "runStep")) == "function"
        or type(rawget(object, "RunStep")) == "function"
    return type(rawget(object, "ticks")) == "number"
        and type(rawget(object, "GameObjects")) == "table"
        and hasStep
        and type(rawget(object, "Players")) == "table"
end

local function findLiveLevel()
    local now = os.clock()
    if gcLevel ~= NIL and now - gcLevelAt < 3.0 then
        return gcLevel or nil
    end
    gcLevelAt = now
    gcLevel = false
    local found = nil
    if typeof(filtergc) == "function" then
        local matches = safe(function()
            return filtergc("table", { Keys = { "ticks", "GameObjects", "Players" } })
        end)
        if type(matches) == "table" then
            for _, object in ipairs(matches) do
                if isLiveLevel(object) then
                    found = object
                    break
                end
            end
        end
    end
    if found == nil and typeof(getgc) == "function" then
        for _, object in pairs(getgc(true) or {}) do
            if isLiveLevel(object) then
                found = object
                break
            end
        end
    end
    gcLevel = found or false
    return found
end

function Util.GetLevelScene()
    local director = Util.GetDirector()
    if director then
        local instance = safe(function()
            return director.getInstance and director.getInstance()
        end)
        local stack = instance and instance.sceneStack
        if type(stack) == "table" then
            for index = #stack, 1, -1 do
                local scene = stack[index]
                if type(scene) == "table" and scene._levelInstance then
                    return scene
                end
            end
        end
    end
    local scene = Util.GetScene()
    if scene and scene._levelInstance then
        return scene
    end
    return nil
end

function Util.GetLevel()
    if type(currentLevel) == "table" and type(rawget(currentLevel, "GameObjects")) == "table" then
        return currentLevel
    end
    local scene = Util.GetLevelScene()
    if scene and scene._levelInstance then
        return scene._levelInstance
    end
    if Util.GetDirector() ~= nil then
        return nil
    end
    return findLiveLevel()
end

function Util.GetPlayers(level)
    level = level or Util.GetLevel()
    if type(level) == "table" and type(level.Players) == "table" then
        return level.Players
    end
    return {}
end

function Util.GetPlayer(index)
    return Util.GetPlayers()[index or 1]
end

function Util.Proto(object)
    if type(object) ~= "table" then
        return nil
    end
    local mt = getmetatable(object)
    local proto = type(mt) == "table" and mt.__index or nil
    if type(proto) == "table" then
        return proto
    end
    return nil
end

local function resolveMethod(object, name)
    if type(object) ~= "table" or type(name) ~= "string" then
        return nil, nil
    end
    local lower = name:sub(1, 1):lower() .. name:sub(2)
    local candidates = { name }
    if lower ~= name then
        candidates[#candidates + 1] = lower
    end
    for _, candidate in ipairs(candidates) do
        if type(rawget(object, candidate)) == "function" then
            return object, candidate
        end
    end
    local proto = Util.Proto(object)
    if type(proto) == "table" then
        for _, candidate in ipairs(candidates) do
            if type(rawget(proto, candidate)) == "function" then
                return proto, candidate
            end
        end
        for key, value in pairs(proto) do
            if type(value) == "function" and type(key) == "string" and key:lower() == name:lower() then
                return proto, key
            end
        end
    end
    for key, value in pairs(object) do
        if type(value) == "function" and type(key) == "string" and key:lower() == name:lower() then
            return object, key
        end
    end
    return nil, nil
end

local flagTable = setmetatable({}, { __mode = "k" })

function Util.GetFlags(level)
    level = level or Util.GetLevel()
    if type(level) ~= "table" then
        return {}
    end
    local flags = flagTable[level]
    if type(flags) ~= "table" then
        flags = {}
        flagTable[level] = flags
    end
    return flags
end

function Util.SetFlag(key, value, level)
    Util.GetFlags(level)[key] = value
    return value
end

function Util.GetFlag(key, default, level)
    local value = Util.GetFlags(level)[key]
    if value == nil then
        return default
    end
    return value
end

local function notifyLevel(level, scene)
    if currentLevel == level then
        return
    end
    currentLevel = level
    for key in pairs(functionCache) do
        functionCache[key] = nil
    end
    if level == nil then
        return
    end
    for index = #levelListeners, 1, -1 do
        local listener = levelListeners[index]
        if listener then
            safe(listener, level, scene)
        end
    end
end

local updateLevelWatch: () -> ()

local levelWatchJob = nil

local function stopLevelWatch(): ()
    if levelWatchJob ~= nil then
        levelWatchJob()
        levelWatchJob = nil
    end
end

local function startLevelWatch(): ()
    if levelWatchJob ~= nil then
        return
    end
    levelWatchJob = Util.ThrottledHeartbeat(function()
        local scene = Util.GetLevelScene()
        local level = scene and scene._levelInstance or nil
        if level ~= currentLevel then
            notifyLevel(level, scene)
        end
    end, 0.1)
end

updateLevelWatch = function(): ()
    if #levelListeners > 0 then
        startLevelWatch()
    else
        stopLevelWatch()
    end
end

function Util.WatchLevel(callback)
    if type(callback) ~= "function" then
        return function() end
    end
    levelListeners[#levelListeners + 1] = callback
    updateLevelWatch()
    local removed = false
    if currentLevel then
        safe(callback, currentLevel, Util.GetLevelScene())
    else
        local scene = Util.GetLevelScene()
        local level = scene and scene._levelInstance or Util.GetLevel()
        if type(level) == "table" then
            notifyLevel(level, scene)
        end
    end
    return function()
        if removed then
            return
        end
        removed = true
        for index, listener in ipairs(levelListeners) do
            if listener == callback then
                table.remove(levelListeners, index)
                break
            end
        end
        updateLevelWatch()
    end
end

Util.OnLevel = Util.WatchLevel

function Util.Hook(target, name, key, callback)
    local resolved, actualName = resolveMethod(target, name)
    if resolved == nil or type(callback) ~= "function" then
        return function() end
    end
    target, name = resolved, actualName
    local byName = hookRegistry[target]
    if type(byName) ~= "table" then
        byName = {}
        hookRegistry[target] = byName
    end
    local entry = byName[name]
    local wrapper = nil
    if type(entry) ~= "table" then
        entry = { original = target[name], hooks = {}, list = {} }
        byName[name] = entry
        wrapper = function(self, ...)
            local list = entry.list
            local count = #list
            if count == 0 then
                return entry.original(self, ...)
            end
            local function invoke(index, current, ...)
                if index > count then
                    return entry.original(current, ...)
                end
                local hook = list[index]
                if hook.enabled == false then
                    return invoke(index + 1, current, ...)
                end
                local advanced = false
                local function nextHook(nextCurrent, ...)
                    advanced = true
                    return invoke(index + 1, nextCurrent, ...)
                end
                local result = table.pack(hook.fn(nextHook, current, ...))
                if result[1] == BLOCK then
                    return
                end
                if advanced or result[1] ~= nil then
                    return table.unpack(result, 1, result.n)
                end
                return invoke(index + 1, current, ...)
            end
            return invoke(1, self, ...)
        end
        target[name] = wrapper
    else
        wrapper = target[name]
    end
    hookSeq += 1
    local item = { fn = callback, enabled = true, order = hookSeq }
    entry.hooks[key] = item
    entry.list[#entry.list + 1] = item
    return function()
        local item = entry.hooks[key]
        entry.hooks[key] = nil
        if type(item) == "table" then
            for index, candidate in ipairs(entry.list) do
                if candidate == item then
                    table.remove(entry.list, index)
                    break
                end
            end
        end
        if next(entry.hooks) == nil and target[name] == wrapper then
            target[name] = entry.original
            if hookRegistry[target] == byName then
                byName[name] = nil
                if next(byName) == nil then
                    hookRegistry[target] = nil
                end
            end
        end
    end
end

Util.Override = Util.Hook

local function hookRuntime(getter, name, key, callback)
    local unhook = nil
    local hookedTarget = nil
    local hookedName = nil
    local unwatch = nil
    local function detach()
        if unhook then
            unhook()
            unhook = nil
        end
        hookedTarget = nil
        hookedName = nil
    end
    local function try()
        local object = getter()
        if type(object) ~= "table" then
            return false
        end
        local target, actualName = resolveMethod(object, name)
        if target == nil then
            return false
        end
        if target == hookedTarget and actualName == hookedName then
            return true
        end
        detach()
        unhook = Util.Hook(target, actualName, key, callback)
        hookedTarget = target
        hookedName = actualName
        return true
    end
    unwatch = Util.WatchLevel(function()
        try()
    end)
    try()
    return function()
        detach()
        if unwatch then
            unwatch()
            unwatch = nil
        end
    end
end

function Util.HookLevel(name, key, callback)
    return hookRuntime(Util.GetLevel, name, key, callback)
end

local resetCallbacks = {}
local resetHook = nil

function Util.OnReset(callback)
    if type(callback) ~= "function" then
        return function() end
    end
    if resetHook == nil then
        resetHook = Util.HookLevel("reset", "dw_shared_reset", function(nextHook, self, ...)
            local results = table.pack(nextHook(self, ...))
            for _, listener in pairs(resetCallbacks) do
                safe(listener, self, ...)
            end
            return table.unpack(results, 1, results.n)
        end)
    end
    local token = {}
    resetCallbacks[token] = callback
    return function()
        resetCallbacks[token] = nil
        if next(resetCallbacks) == nil and resetHook ~= nil then
            resetHook()
            resetHook = nil
        end
    end
end

function Util.HookPlayer(name, key, callback)
    return hookRuntime(function()
        return Util.GetPlayer()
    end, name, key, callback)
end

function Util.HookNetworker(name, key, callback)
    local ok, networker = pcall(function()
        return require(ReplicatedStorage.Packages.Networker)
    end)
    if not ok or type(networker) ~= "table" then
        return function() end
    end
    return Util.Hook(networker, "InvokeServer", key, function(original, self, method, ...)
        if method == name then
            return callback(original, self, method, ...)
        end
        return original(self, method, ...)
    end)
end

function Util.HookFireServer(name, key, callback)
    local ok, networker = pcall(function()
        return require(ReplicatedStorage.Packages.Networker)
    end)
    if not ok or type(networker) ~= "table" then
        return function() end
    end
    return Util.Hook(networker, "FireServer", key, function(original, self, method, ...)
        if method == name then
            return callback(original, self, method, ...)
        end
        return original(self, method, ...)
    end)
end

function Util.HookFireServerUnreliable(name, key, callback)
    local ok, networker = pcall(function()
        return require(ReplicatedStorage.Packages.Networker)
    end)
    if not ok or type(networker) ~= "table" then
        return function() end
    end
    return Util.Hook(networker, "FireServerUnreliable", key, function(original, self, method, ...)
        if method == name then
            return callback(original, self, method, ...)
        end
        return original(self, method, ...)
    end)
end

function Util.HookNetwork(key, callback)
    local ok, networker = pcall(function()
        return require(ReplicatedStorage.Packages.Networker)
    end)
    if not ok or type(networker) ~= "table" or type(callback) ~= "function" then
        return function() end
    end
    local cleanups = {}
    for _, field in ipairs({ "InvokeServer", "FireServer", "FireServerUnreliable" }) do
        if type(networker[field]) == "function" then
            cleanups[#cleanups + 1] = Util.Hook(networker, field, key .. "_" .. field,
                function(original, self, method, ...)
                    return callback(original, self, method, ...)
                end)
        end
    end
    return function()
        for index = #cleanups, 1, -1 do
            cleanups[index]()
            cleanups[index] = nil
        end
    end
end

function Util.HookObject(getter, name, key, callback)
    local unhook = nil
    local hookedTarget = nil
    local hookedName = nil
    local unwatch = nil
    local function detach()
        if unhook then
            unhook()
            unhook = nil
        end
        hookedTarget = nil
        hookedName = nil
    end
    local function try()
        local object = getter()
        if type(object) ~= "table" then
            return false
        end
        local target, actualName = resolveMethod(object, name)
        if target == nil then
            return false
        end
        if target == hookedTarget and actualName == hookedName then
            return true
        end
        detach()
        unhook = Util.Hook(target, actualName, key, callback)
        hookedTarget = target
        hookedName = actualName
        return true
    end
    unwatch = Util.WatchLevel(function()
        try()
    end)
    try()
    return function()
        detach()
        if unwatch then
            unwatch()
            unwatch = nil
        end
    end
end

function Util.FindFunctions(name, sourceFragment)
    local key = tostring(name) .. "\0" .. tostring(sourceFragment or "")
    local cached = functionCache[key]
    local now = os.clock()
    if type(cached) == "table" and now - cached.at < 0.5 then
        return cached.functions
    end
    local found = {}
    local seen = {}
    local candidates = { tostring(name) }
    local lowered = candidates[1]:sub(1, 1):lower() .. candidates[1]:sub(2)
    if lowered ~= candidates[1] then
        candidates[#candidates + 1] = lowered
    end
    local function add(value, info)
        if type(value) ~= "function" or seen[value] then
            return
        end
        if info and (not sourceFragment or tostring(info.short_src):find(sourceFragment, 1, true)) then
            seen[value] = true
            found[#found + 1] = value
        end
    end
    if type(debug) == "table" and type(debug.getinfo) == "function" then
        for _, candidate in ipairs(candidates) do
            local matches = nil
            if typeof(filtergc) == "function" then
                matches = safe(function()
                    return filtergc("function", { Name = candidate })
                end)
            end
            if type(matches) == "table" then
                for _, value in ipairs(matches) do
                    add(value, safe(debug.getinfo, value))
                end
            elseif typeof(getgc) == "function" then
                for _, value in pairs(getgc(true) or {}) do
                    if type(value) == "function" then
                        local info = safe(debug.getinfo, value)
                        if info and info.name == candidate then
                            add(value, info)
                        end
                    end
                end
            end
        end
    end
    functionCache[key] = { functions = found, at = now }
    return found
end

function Util.CallLocal(name, sourceFragment, self, ...)
    local functions = Util.FindFunctions(name, sourceFragment)
    local results = nil
    for _, fn in ipairs(functions) do
        local packed = table.pack(safe(fn, self, ...))
        if results == nil or packed.n > results.n then
            results = packed
        end
    end
    if results then
        return table.unpack(results, 1, results.n)
    end
    return nil
end

function Util.HookLocal(name, sourceFragment, key, callback)
    local allRecords = {}

    local function makeHandle(detach, count)
        local handle = { count = count }
        handle.Disconnect = detach
        return setmetatable(handle, {
            __call = function(_, ...)
                return detach(...)
            end,
        })
    end

    local function setRecord(record, value)
        if record.kind == "field" then
            record.target[record.field] = value
        else
            pcall(debug.setupvalue, record.target, record.index, value)
        end
    end

    local function restore(records)
        for index = #records, 1, -1 do
            local record = records[index]
            pcall(setRecord, record, record.value)
        end
    end

    local function apply(records)
        for _, record in ipairs(records) do
            pcall(setRecord, record, record.wrapper)
        end
    end

    local targets = Util.FindFunctions(name, sourceFragment)
    if #targets == 0 or typeof(getgc) ~= "function" or type(debug) ~= "table"
        or type(debug.getupvalue) ~= "function" or type(debug.setupvalue) ~= "function" then
        return makeHandle(function() end, 0)
    end

    for _, target in ipairs(targets) do
        local records = {}
        local inside = false
        local wrapper = nil
        wrapper = function(...)
            if inside then
                return target(...)
            end
            inside = true
            local restored = false
            local function callNext(...)
                if not restored then
                    restore(records)
                    restored = true
                end
                return target(...)
            end
            local packed = table.pack(pcall(callback, target, callNext, ...))
            if restored then
                apply(records)
            end
            inside = false
            if not packed[1] then
                error(packed[2], 0)
            end
            local result = table.pack(table.unpack(packed, 2, packed.n))
            if result[1] == BLOCK or result[1] == HANDLED then
                return
            end
            if result.n > 0 then
                return table.unpack(result, 1, result.n)
            end
            return target(...)
        end
        for _, object in pairs(getgc(true) or {}) do
            if type(object) == "table" then
                for field, value in pairs(object) do
                    if value == target then
                        records[#records + 1] = {
                            kind = "field", target = object, field = field, value = target, wrapper = wrapper,
                        }
                    end
                end
            elseif type(object) == "function" then
                local info = safe(debug.getinfo, object)
                for index = 1, info and info.nups or 0 do
                    local value = safe(debug.getupvalue, object, index)
                    if value == target then
                        records[#records + 1] = {
                            kind = "upvalue", target = object, index = index, value = target, wrapper = wrapper,
                        }
                    end
                end
            end
        end
        for _, record in ipairs(records) do
            allRecords[#allRecords + 1] = record
        end
        apply(records)
    end

    return makeHandle(function()
        restore(allRecords)
        table.clear(allRecords)
    end, #allRecords)
end

function Util.HookCamera(name, key, callback)
    return Util.HookObject(function()
        local level = Util.GetLevel()
        return level and level.Camera or nil
    end, name, key, callback)
end

function Util.HookTrigger(name, key, callback)
    return Util.HookObject(function()
        local level = Util.GetLevel()
        return level and level.TriggerManager or nil
    end, name, key, callback)
end

function Util.HookParticle(name, key, callback)
    return Util.HookObject(function()
        local level = Util.GetLevel()
        return level and level.ParticleManager or nil
    end, name, key, callback)
end

function Util.HookShader(name, key, callback)
    return Util.HookObject(function()
        local level = Util.GetLevel()
        return level and level.ShaderManager or nil
    end, name, key, callback)
end

function Util.SetLevelOption(key, value)
    local saved = setmetatable({}, { __mode = "k" })
    local function reapply(level)
        if type(level) ~= "table" or saved[level] == nil or type(level.setOption) ~= "function" then
            return
        end
        safe(function()
            level:setOption(key, value)
        end)
    end
    local unwatch = Util.WatchLevel(function(level)
        if type(level) ~= "table" or type(level.setOption) ~= "function" then
            return
        end
        if saved[level] == nil then
            local old = NIL
            if type(level.getOption) == "function" then
                local original = safe(function()
                    return level:getOption(key)
                end)
                if original ~= nil then
                    old = original
                end
            end
            saved[level] = old
        end
        reapply(level)
    end)
    local unreset = Util.OnReset(function(level)
        reapply(level)
    end)
    local token = {}
    local unresetOptions = Util.HookLevel("resetOptions", "dw_option_" .. tostring(key) .. "_" .. tostring(token), function(nextHook, self, ...)
        local results = table.pack(nextHook(self, ...))
        reapply(self)
        return table.unpack(results, 1, results.n)
    end)
    return function()
        unreset()
        unresetOptions()
        for level, oldValue in pairs(saved) do
            if type(level) == "table" and type(level.setOption) == "function" then
                safe(function()
                    level:setOption(key, oldValue == NIL and nil or oldValue)
                end)
            end
        end
        table.clear(saved)
        unwatch()
    end
end

function Util.SetDataSetting(key, value)
    local dataManager = safe(function()
        return require(ReplicatedStorage.Shared.Singletons.DataManager)
    end)
    if type(dataManager) ~= "table" then
        return function() end
    end
    local saved = setmetatable({}, { __mode = "k" })
    local function apply(data)
        if type(data) ~= "table" or type(data.settings) ~= "table" then
            return
        end
        if saved[data.settings] == nil then
            local old = data.settings[key]
            saved[data.settings] = old == nil and NIL or old
        end
        data.settings[key] = value
    end
    apply(dataManager._data)
    local unhook = Util.Hook(dataManager, "getData", "dw_data_" .. tostring(key), function(nextHook, manager, ...)
        local result = table.pack(nextHook(manager, ...))
        apply(result[1])
        return table.unpack(result, 1, result.n)
    end)
    return function()
        unhook()
        for settings, oldValue in pairs(saved) do
            if type(settings) == "table" then
                settings[key] = oldValue == NIL and nil or oldValue
            end
        end
        table.clear(saved)
    end
end

function Util.FindInstances(pattern, scene)
    local found = {}
    local seen = {}
    local roots = {}
    if scene and scene._instance then
        roots[#roots + 1] = scene._instance
    end
    local director = Util.GetDirector()
    local instance = director and safe(function()
        return director.getInstance and director.getInstance()
    end) or nil
    local froot = instance and instance.froot and instance.froot._instance or nil
    if froot then
        roots[#roots + 1] = froot
    end
    roots[#roots + 1] = game:GetService("CoreGui")
    local player = safe(function()
        return game:GetService("Players").LocalPlayer
    end)
    local playerGui = player and player:FindFirstChildOfClass("PlayerGui") or nil
    if playerGui then
        roots[#roots + 1] = playerGui
    end
    if typeof(genv.GDH_GUI_FOLDER) == "Instance" then
        roots[#roots + 1] = genv.GDH_GUI_FOLDER
    end
    if typeof(genv.GDH_PC_SCREEN_GUI) == "Instance" then
        roots[#roots + 1] = genv.GDH_PC_SCREEN_GUI
    end
    for _, root in ipairs(roots) do
        if typeof(root) == "Instance" and not seen[root] then
            seen[root] = true
            for _, child in ipairs(root:GetDescendants()) do
                if child.Name:find(pattern, 1, true) and child:IsA("GuiObject") and not seen[child] then
                    seen[child] = true
                    found[#found + 1] = child
                end
            end
        end
    end
    return found
end

function Util.HideUi(pattern)
    if type(pattern) ~= "string" or pattern == "" then
        return function() end
    end
    local saved = setmetatable({}, { __mode = "k" })
    local watched = setmetatable({}, { __mode = "k" })
    local connections = {}
    local stopped = false
    local excluded = setmetatable({}, { __mode = "k" })
    if typeof(genv.GDH_GUI_FOLDER) == "Instance" then
        excluded[genv.GDH_GUI_FOLDER] = true
    end
    if typeof(genv.GDH_PC_SCREEN_GUI) == "Instance" then
        excluded[genv.GDH_PC_SCREEN_GUI] = true
    end

    local function isExcluded(instance)
        local current = instance
        while current do
            if excluded[current] then
                return true
            end
            current = current.Parent
        end
        return false
    end

    local function matches(instance)
        return typeof(instance) == "Instance" and instance:IsA("GuiObject")
            and not isExcluded(instance)
            and string.find(string.lower(instance.Name), string.lower(pattern), 1, true) ~= nil
    end

    local function hideOne(instance)
        if saved[instance] == nil then
            saved[instance] = instance.Visible
        end
        instance.Visible = false
    end

    local function hideSubtree(root)
        for _, instance in ipairs(root:GetDescendants()) do
            if matches(instance) then
                hideOne(instance)
            end
        end
    end

    local function watchRoot(root)
        if typeof(root) ~= "Instance" or watched[root] or stopped then
            return
        end
        watched[root] = true
        hideSubtree(root)
        local ok, connection = pcall(function()
            return root.DescendantAdded:Connect(function(instance)
                if stopped then
                    return
                end
                if matches(instance) then
                    hideOne(instance)
                end
                for _, child in ipairs(instance:GetDescendants()) do
                    if matches(child) then
                        hideOne(child)
                    end
                end
            end)
        end)
        if ok and connection then
            connections[#connections + 1] = connection
        end
    end

    local function uiRoots(scene)
        local roots = {}
        if scene and scene._instance then
            roots[#roots + 1] = scene._instance
        end
        local director = Util.GetDirector()
        local instance = director and safe(function()
            return director.getInstance and director.getInstance()
        end) or nil
        local froot = instance and instance.froot and instance.froot._instance or nil
        if froot then
            roots[#roots + 1] = froot
        end
        roots[#roots + 1] = game:GetService("CoreGui")
        local player = safe(function()
            return game:GetService("Players").LocalPlayer
        end)
        local playerGui = player and player:FindFirstChildOfClass("PlayerGui") or nil
        if playerGui then
            roots[#roots + 1] = playerGui
        end
        return roots
    end

    local function apply(scene)
        for _, root in ipairs(uiRoots(scene)) do
            watchRoot(root)
        end
    end

    local unwatch = Util.WatchLevel(function(_, scene)
        apply(scene)
    end)
    apply(Util.GetLevelScene())

    local assertJob = Util.ThrottledHeartbeat(function()
        for instance in pairs(saved) do
            if typeof(instance) == "Instance" and instance.Visible then
                pcall(function()
                    instance.Visible = false
                end)
            end
        end
    end, 0.25)

    return function()
        stopped = true
        assertJob()
        unwatch()
        for _, connection in ipairs(connections) do
            pcall(function()
                connection:Disconnect()
            end)
        end
        table.clear(connections)
        for instance, visible in pairs(saved) do
            if typeof(instance) == "Instance" and instance.Visible == false then
                pcall(function()
                    instance.Visible = visible
                end)
            end
        end
        table.clear(saved)
        table.clear(watched)
    end
end

function Util.HideImage(assetId)
    if type(assetId) ~= "string" then
        assetId = tostring(assetId)
    end
    local digits = assetId:gsub("%D", "")
    if digits == "" then
        return function() end
    end
    local saved = setmetatable({}, { __mode = "k" })
    local watched = setmetatable({}, { __mode = "k" })
    local connections = {}
    local stopped = false
    local excluded = setmetatable({}, { __mode = "k" })
    if typeof(genv.GDH_GUI_FOLDER) == "Instance" then
        excluded[genv.GDH_GUI_FOLDER] = true
    end
    if typeof(genv.GDH_PC_SCREEN_GUI) == "Instance" then
        excluded[genv.GDH_PC_SCREEN_GUI] = true
    end

    local function isExcluded(instance)
        local current = instance
        while current do
            if excluded[current] then
                return true
            end
            current = current.Parent
        end
        return false
    end

    local function matches(instance)
        if typeof(instance) ~= "Instance" or isExcluded(instance) then
            return false
        end
        if not instance:IsA("ImageLabel") and not instance:IsA("ImageButton") then
            return false
        end
        local image = safe(function()
            return instance.Image
        end)
        if type(image) ~= "string" then
            return false
        end
        return image:gsub("%D", "") == digits
    end

    local function hideOne(instance)
        if saved[instance] == nil then
            saved[instance] = instance.Visible
        end
        instance.Visible = false
    end

    local containerHints = { "leftmenu", "animationcontent", "popup", "content", "layer" }
    local function hideWithContainer(instance)
        local current = instance.Parent
        local depth = 0
        while typeof(current) == "Instance" and depth < 8 do
            local name = tostring(current.Name):gsub("[^%w]", ""):lower()
            for _, hint in ipairs(containerHints) do
                if string.find(name, hint, 1, true) then
                    hideOne(current)
                    return
                end
            end
            current = current.Parent
            depth = depth + 1
        end
        hideOne(instance)
    end

    local function hideSubtree(root)
        for _, instance in ipairs(root:GetDescendants()) do
            if matches(instance) then
                hideWithContainer(instance)
            end
        end
    end

    local function watchRoot(root)
        if typeof(root) ~= "Instance" or watched[root] or stopped then
            return
        end
        watched[root] = true
        hideSubtree(root)
        local ok, connection = pcall(function()
            return root.DescendantAdded:Connect(function(instance)
                if stopped then
                    return
                end
                if matches(instance) then
                    hideWithContainer(instance)
                end
                for _, child in ipairs(instance:GetDescendants()) do
                    if matches(child) then
                        hideWithContainer(child)
                    end
                end
            end)
        end)
        if ok and connection then
            connections[#connections + 1] = connection
        end
    end

    local function uiRoots(scene)
        local roots = {}
        if scene and scene._instance then
            roots[#roots + 1] = scene._instance
        end
        local director = Util.GetDirector()
        local instance = director and safe(function()
            return director.getInstance and director.getInstance()
        end) or nil
        local froot = instance and instance.froot and instance.froot._instance or nil
        if froot then
            roots[#roots + 1] = froot
        end
        roots[#roots + 1] = game:GetService("CoreGui")
        local player = safe(function()
            return game:GetService("Players").LocalPlayer
        end)
        local playerGui = player and player:FindFirstChildOfClass("PlayerGui") or nil
        if playerGui then
            roots[#roots + 1] = playerGui
        end
        return roots
    end

    local function apply(scene)
        for _, root in ipairs(uiRoots(scene)) do
            watchRoot(root)
        end
    end

    local unwatch = Util.WatchLevel(function(_, scene)
        apply(scene)
    end)
    apply(Util.GetLevelScene())

    local assertJob = Util.ThrottledHeartbeat(function()
        for instance in pairs(saved) do
            if typeof(instance) == "Instance" and instance.Visible then
                pcall(function()
                    instance.Visible = false
                end)
            end
        end
    end, 0.25)

    return function()
        stopped = true
        assertJob()
        unwatch()
        for _, connection in ipairs(connections) do
            pcall(function()
                connection:Disconnect()
            end)
        end
        table.clear(connections)
        for instance, visible in pairs(saved) do
            if typeof(instance) == "Instance" and instance.Visible == false then
                pcall(function()
                    instance.Visible = visible
                end)
            end
        end
        table.clear(saved)
        table.clear(watched)
    end
end

function Util.GetSetting(name, key, default)
    local store = genv.GDH_HACK_SETTINGS_STATE
    local state = type(store) == "table" and store[string.lower(name)] or nil
    if type(state) ~= "table" then
        return default
    end
    local value = state[key]
    if value == nil then
        return default
    end
    return value
end

function Util.RegisterCheat(name, enabled)
    if type(genv.GDH_DW_CHEATS) ~= "table" then
        genv.GDH_DW_CHEATS = {}
    end
    genv.GDH_DW_CHEATS[name] = enabled == true
    return genv.GDH_DW_CHEATS
end

function Util.SetFastWait(enabled)
    fastWaitActive = enabled == true
    if not fastWaitActive then
        task.wait = originalWait
        return
    end
    task.wait = function(seconds)
        if seconds == nil or seconds <= 3 then
            return originalWait(0)
        end
        return originalWait(seconds)
    end
end

function Util.GetFastWait()
    return fastWaitActive
end

function Util.UnlockBoughtItems(enabled)
    local dataManager = safe(function()
        return require(ReplicatedStorage.Shared.Singletons.DataManager)
    end)
    local data = type(dataManager) == "table" and dataManager._data or nil
    local items = type(data) == "table" and data.boughtItems or nil
    if type(items) ~= "table" then
        return function() end
    end
    if enabled then
        if unlockCount == 0 then
            originalBoughtMetatable = getmetatable(items)
            setmetatable(items, {
                __index = function()
                    return true
                end,
                __newindex = function(tableValue, key, value)
                    rawset(tableValue, key, value)
                end,
            })
        end
        unlockCount += 1
    else
        unlockCount = math.max(0, unlockCount - 1)
        if unlockCount == 0 then
            setmetatable(items, originalBoughtMetatable)
            originalBoughtMetatable = nil
        end
    end
    return function()
        Util.UnlockBoughtItems(false)
    end
end

function Util.GrantPermissions(enabled)
    local permissions = safe(function()
        return require(ReplicatedStorage.UserInterface.Permissions)
    end)
    if type(permissions) ~= "table" or type(permissions.hasPermission) ~= "function" then
        return function() end
    end
    local key = "dw_permission_bypass"
    if enabled then
        return Util.Hook(permissions, "hasPermission", key, function()
            return true
        end)
    end
    return function() end
end

function Util.CustomSongInfo(id)
    return {
        songId = id,
        songName = "Custom Song " .. tostring(id),
        creatorName = "GDH",
        author = "GDH",
        id = id,
        isCustom = true,
    }
end

function Util.Hsv(h, s, v)
    h = h % 1
    local i = math.floor(h * 6)
    local f = h * 6 - i
    local p = v * (1 - s)
    local q = v * (1 - f * s)
    local t = v * (1 - (1 - f) * s)
    local r, g, b
    if i == 0 then
        r, g, b = v, t, p
    elseif i == 1 then
        r, g, b = q, v, p
    elseif i == 2 then
        r, g, b = p, v, t
    elseif i == 3 then
        r, g, b = p, q, v
    elseif i == 4 then
        r, g, b = t, p, v
    else
        r, g, b = v, p, q
    end
    return Color3.new(r, g, b)
end

return Util
