local RunService = game:GetService("RunService")

local NIL = {}

local function getGenv()
    return (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
end

local Util = nil
local okImported, imported = pcall(function()
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
    local import = genv.Import
    if import then
        return import("Dash World/Features/DWUtil.luau")
    end
    return nil
end)
if okImported and type(imported) == "table" then
    Util = imported
end
if type(Util) ~= "table" then
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
    local modules = genv.GDH_MODULES
    local factory = modules and modules["Script/Dash World/Features/DWUtil.luau"]
    if typeof(factory) == "function" then
        local ok, result = pcall(factory)
        if ok and type(result) == "table" then
            Util = result
        end
    end
end

local Factory = {}
Factory.Util = Util

local function collect(result, list)
    if type(result) == "function" then
        list[#list + 1] = result
        return
    end
    local ok, disconnect = pcall(function()
        return result and result.Disconnect
    end)
    if ok and type(disconnect) == "function" then
        list[#list + 1] = function()
            pcall(disconnect, result)
        end
        return
    end
    if type(result) == "table" then
        for _, value in ipairs(result) do
            collect(value, list)
        end
    end
end

function Factory.Toggle(window, options)
    options = type(options) == "table" and options or {}
    local name = options.Name or "Toggle"
    local genv = getGenv()
    local sessions = genv.GDH_DW_TOGGLE_SESSIONS
    if type(sessions) ~= "table" then
        sessions = {}
        genv.GDH_DW_TOGGLE_SESSIONS = sessions
    end
    local previous = sessions[name]
    if type(previous) == "table" and previous ~= nil and type(previous.Set) == "function" then
        pcall(previous.Set, false)
    end
    local enabled = false
    local cleanups = {}
    local wrapper = {}

    local function stop()
        for index = #cleanups, 1, -1 do
            pcall(cleanups[index])
            cleanups[index] = nil
        end
    end

    local function apply(state)
        enabled = state == true
        if options.Cheating == true and type(Util) == "table" and type(Util.RegisterCheat) == "function" then
            Util.RegisterCheat(options.Name or "Unknown", enabled)
        end
        stop()
        if enabled and type(options.OnEnable) == "function" then
            local results = table.pack(options.OnEnable())
            for index = 1, results.n do
                collect(results[index], cleanups)
            end
        end
        if type(options.Callback) == "function" then
            options.Callback(enabled)
        end

        local rowApis = genv.GDH_ToggleRowApis
        local rowApi = if type(rowApis) == "table" and wrapper.Row ~= nil then rowApis[wrapper.Row] else nil
        if type(rowApi) == "table" and type(rowApi.SetStateSilent) == "function" then
            pcall(rowApi.SetStateSilent, enabled)
        end
    end

    function wrapper.IsEnabled()
        return enabled
    end

    function wrapper.Set(state)
        apply(state)
    end

    sessions[name] = wrapper

    wrapper.Row = window:AddToggle({
        Name = options.Name or "Toggle",
        Default = options.Default == true,
        Cheating = options.Cheating == true,
        Description = options.Description,
        Settings = options.Settings,
        Callback = apply,
    })

    if options.Default == true then
        apply(true)
    end

    return wrapper
end

function Factory.Separator(window, text)
    window:AddSeparator(text)
end

function Factory.Heartbeat(callback, interval)
    if type(Util) == "table" and type(Util.ThrottledHeartbeat) == "function" then
        return Util.ThrottledHeartbeat(callback, interval)
    end
    if type(callback) ~= "function" then
        return function() end
    end
    local conn = RunService.Heartbeat:Connect(function(dt)
        pcall(callback, dt)
    end)
    return function()
        conn:Disconnect()
    end
end

function Factory.OnLevel(callback)
    return Util.WatchLevel(callback)
end

function Factory.HookLevel(name, key, callback)
    return Util.HookLevel(name, key, callback)
end

function Factory.HookPlayer(name, key, callback)
    return Util.HookPlayer(name, key, callback)
end

function Factory.HookNetworker(name, key, callback)
    return Util.HookNetworker(name, key, callback)
end

function Factory.HookNetwork(key, callback)
    return Util.HookNetwork(key, callback)
end

function Factory.HookFireServer(name, key, callback)
    return Util.HookFireServer(name, key, callback)
end

function Factory.HookFireServerUnreliable(name, key, callback)
    return Util.HookFireServerUnreliable(name, key, callback)
end

function Factory.HookCamera(name, key, callback)
    return Util.HookCamera(name, key, callback)
end

function Factory.HookTrigger(name, key, callback)
    return Util.HookTrigger(name, key, callback)
end

function Factory.HookParticle(name, key, callback)
    return Util.HookParticle(name, key, callback)
end

function Factory.SuppressParticle(key, predicate)
    local dummies = setmetatable({}, { __mode = "k" })
    local function hide(manager, id)
        if type(id) ~= "number" or type(manager) ~= "table" or type(manager.particles) ~= "table" then
            return
        end
        local particle = manager.particles[id]
        if type(particle) ~= "table" then
            return
        end
        local hidden = dummies[manager]
        if type(hidden) ~= "table" then
            hidden = setmetatable({}, { __mode = "k" })
            dummies[manager] = hidden
        end
        local state = hidden[particle]
        if type(state) ~= "table" then
            state = { id = id }
            hidden[particle] = state
        end
        if typeof(particle.part) == "Instance" and state.parent == nil and particle.part.Parent ~= nil then
            state.parent = particle.part.Parent
            particle.part.Parent = nil
        end
        if typeof(particle.image) == "Instance" and state.visible == nil and particle.image.Visible then
            state.visible = particle.image.Visible
            particle.image.Visible = false
        end
    end
    local unhookAdd = Factory.HookParticle("AddParticle", key .. "_add", function(original, manager, color, name, ...)
        if type(predicate) == "function" and not predicate(manager, color, name, ...) then
            return original(manager, color, name, ...)
        end
        local id = original(manager, color, name, ...)
        hide(manager, id)
        return id
    end)
    return function()
        unhookAdd()
        for manager, hidden in pairs(dummies) do
            if type(manager) == "table" and type(manager.particles) == "table" then
                for particle, state in pairs(hidden) do
                    if type(state) == "table" and manager.particles[state.id] == particle then
                        if typeof(particle.part) == "Instance" and state.parent ~= nil and particle.part.Parent == nil then
                            pcall(function()
                                particle.part.Parent = state.parent
                            end)
                        end
                        if typeof(particle.image) == "Instance" and state.visible ~= nil and particle.image.Visible == false then
                            pcall(function()
                                particle.image.Visible = state.visible
                            end)
                        end
                    end
                end
            end
        end
        table.clear(dummies)
    end
end

function Factory.HideTagVisuals(key, options)
    options = type(options) == "table" and options or {}
    local tag = options.Tag or ""
    local imageNames = {}
    local emitterRoots = {}
    for _, name in ipairs(options.ImageNames or {}) do
        imageNames[name] = true
    end
    for _, name in ipairs(options.EmitterRoots or {}) do
        emitterRoots[name] = true
    end
    local collection = game:GetService("CollectionService")
    local hiddenTransparency = NumberSequence.new(1)
    local genv = getGenv()
    local registry = genv.GDH_DW_HIDE_TAG_REGISTRY
    if type(registry) ~= "table" then
        registry = setmetatable({}, { __mode = "k" })
        genv.GDH_DW_HIDE_TAG_REGISTRY = registry
    end
    local hidden = setmetatable({}, { __mode = "k" })
    local processed = setmetatable({}, { __mode = "k" })
    local connections = {}
    local owned = {}

    local function sameValue(a, b)
        if typeof(a) == "NumberSequence" and typeof(b) == "NumberSequence" then
            local ak = a.Keypoints
            local bk = b.Keypoints
            if #ak ~= #bk then
                return false
            end
            for index, point in ipairs(ak) do
                local other = bk[index]
                if point.Time ~= other.Time or point.Value ~= other.Value or point.Envelope ~= other.Envelope then
                    return false
                end
            end
            return true
        end
        return a == b
    end

    local function suppress(instance, property, value)
        if typeof(instance) ~= "Instance" then
            return
        end
        local ok, current = pcall(function()
            return instance[property]
        end)
        if not ok then
            return
        end
        local entry = registry[instance]
        if type(entry) ~= "table" then
            entry = {}
            registry[instance] = entry
        end
        local state = entry[property]
        if type(state) ~= "table" then
            state = { original = current, owners = {} }
            entry[property] = state
        end
        if state.owners[key] == nil then
            state.owners[key] = true
            owned[#owned + 1] = { instance = instance, property = property, suppressed = value }
        end
        pcall(function()
            instance[property] = value
        end)
    end

    local function release()
        for _, record in ipairs(owned) do
            local entry = registry[record.instance]
            local state = type(entry) == "table" and entry[record.property] or nil
            if type(state) == "table" and state.owners[key] then
                state.owners[key] = nil
                if next(state.owners) == nil then
                    local ok, current = pcall(function()
                        return record.instance[record.property]
                    end)
                    if ok and sameValue(current, record.suppressed) then
                        pcall(function()
                            record.instance[record.property] = state.original
                        end)
                    end
                    entry[record.property] = nil
                    if next(entry) == nil then
                        registry[record.instance] = nil
                    end
                end
            end
        end
        table.clear(owned)
    end

    local function isEmitterUnderRoot(instance, object)
        local current = instance.Parent
        while current and current ~= object.Parent do
            if emitterRoots[current.Name] then
                return true
            end
            current = current.Parent
        end
        return false
    end

    local function hide(instance, object)
        if typeof(instance) ~= "Instance" or hidden[instance] then
            return
        end
        if imageNames[instance.Name] and (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then
            hidden[instance] = true
            suppress(instance, "ImageTransparency", 1)
        elseif instance:IsA("ParticleEmitter") and isEmitterUnderRoot(instance, object) then
            hidden[instance] = true
            suppress(instance, "Enabled", false)
            suppress(instance, "Transparency", hiddenTransparency)
        end
    end

    local function applyObject(object)
        if typeof(object) ~= "Instance" or processed[object] then
            return
        end
        processed[object] = true
        for _, instance in ipairs(object:GetDescendants()) do
            hide(instance, object)
        end
        if next(emitterRoots) ~= nil or next(imageNames) ~= nil then
            local connection = object.DescendantAdded:Connect(function(instance)
                hide(instance, object)
                for _, child in ipairs(instance:GetDescendants()) do
                    hide(child, object)
                end
            end)
            connections[#connections + 1] = connection
        end
    end

    local function scan()
        if type(tag) ~= "string" or tag == "" then
            return
        end
        for _, object in ipairs(collection:GetTagged(tag)) do
            applyObject(object)
        end
    end

    local unwatch = Util.WatchLevel(function()
        for _, connection in ipairs(connections) do
            pcall(function()
                connection:Disconnect()
            end)
        end
        table.clear(connections)
        table.clear(processed)
        table.clear(hidden)
        scan()
    end)
    local addedConn = nil
    if type(tag) == "string" and tag ~= "" then
        addedConn = collection:GetInstanceAddedSignal(tag):Connect(function(object)
            applyObject(object)
        end)
    end
    scan()
    return function()
        if addedConn then
            addedConn:Disconnect()
        end
        unwatch()
        for _, connection in ipairs(connections) do
            pcall(function()
                connection:Disconnect()
            end)
        end
        table.clear(connections)
        release()
        table.clear(hidden)
        table.clear(processed)
    end
end

function Factory.HookShader(name, key, callback)
    return Util.HookShader(name, key, callback)
end

function Factory.HookObject(getter, name, key, callback)
    return Util.HookObject(getter, name, key, callback)
end

function Factory.SetOption(key, value)
    return Util.SetLevelOption(key, value)
end

function Factory.SetDataSetting(key, value)
    return Util.SetDataSetting(key, value)
end

function Factory.HideUi(pattern)
    return Util.HideUi(pattern)
end

local function applyFields(fields, listGetter)
    local saved = setmetatable({}, { __mode = "k" })
    local heartbeat = Factory.Heartbeat(function()
        for _, object in ipairs(listGetter()) do
            if type(object) ~= "table" then
                continue
            end
            if saved[object] == nil then
                saved[object] = {}
                for field in pairs(fields) do
                    local value = rawget(object, field)
                    saved[object][field] = value == nil and NIL or value
                end
            end
            for field, value in pairs(fields) do
                local resolved = type(value) == "function" and value(object) or value
                if rawget(object, field) ~= resolved then
                    rawset(object, field, resolved)
                end
            end
        end
    end, 0.1)
    return function()
        heartbeat()
        for object, original in pairs(saved) do
            for field, value in pairs(fields) do
                local savedValue = original[field]
                rawset(object, field, savedValue == NIL and nil or savedValue)
            end
        end
        table.clear(saved)
    end
end

function Factory.ApplyToPlayers(fields)
    return applyFields(fields, Util.GetPlayers)
end

function Factory.ApplyToLevel(fields)
    return applyFields(fields, function()
        return { Util.GetLevel() }
    end)
end

function Factory.BlockEffect(patterns, key)
    return Factory.HookLevel("playEffect", key, function(original, level, effectName, ...)
        local text = string.lower(tostring(effectName or ""))
        for _, pattern in ipairs(patterns) do
            if text:find(pattern, 1, true) then
                return Util.BLOCK
            end
        end
        return original(level, effectName, ...)
    end)
end

function Factory.SafeHook(target, name, key, callback)
    return Util.Hook(target, name, key, callback)
end

return Factory
