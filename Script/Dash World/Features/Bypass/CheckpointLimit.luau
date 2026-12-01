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

local CheckpointLimit = {}

local fullStateFields = { "levelSettings", "players", "objects", "triggers", "camera", "shaders" }
local limitFields = { "capacity", "limit", "max", "maxCount", "maxCheckpoints", "maxSize", "sizeLimit" }
local containerFields = {
    "checkpoints",
    "Checkpoints",
    "_checkpoints",
    "practiceCheckpoints",
    "_practiceCheckpoints",
    "checkpointStates",
    "_checkpointCache",
    "practiceCheckpointCache",
}
local containerMethods = { "add", "push", "save", "set", "create", "get", "clear", "trim", "prune" }
local modulePaths = {
    "ReplicatedStorage.GDPort.Checkpoints",
    "ReplicatedStorage.Shared.Classes.Level.Checkpoints",
    "ReplicatedStorage.Shared.Classes.Checkpoints",
    "ReplicatedStorage.UserInterface.Checkpoints",
}

local function requirePath(path)
    local ok, value = pcall(function()
        local node = game
        for _, part in ipairs(string.split(path, ".")) do
            if node == nil then
                return nil
            end
            node = node[part]
        end
        if typeof(node) == "Instance" then
            return require(node)
        end
        return nil
    end)
    if ok then
        return value
    end
    return nil
end

local function isCheckpointStore(value)
    if type(value) ~= "table" then
        return false
    end
    for _, field in ipairs(containerFields) do
        if type(value[field]) == "table" then
            return true
        end
    end
    for _, field in ipairs(containerMethods) do
        if type(value[field]) == "function" then
            return true
        end
    end
    return false
end

local function patchFields(store, saved)
    if not isCheckpointStore(store) then
        return
    end
    if saved[store] == nil then
        saved[store] = {}
    end
    for _, field in ipairs(limitFields) do
        local value = rawget(store, field)
        if type(value) == "number" and value > 0 and value ~= math.huge and value < 10000000 then
            if saved[store][field] == nil then
                saved[store][field] = value
            end
            store[field] = math.huge
        end
    end
end

local function patchLevel(level, saved)
    if type(level) ~= "table" then
        return
    end
    for _, field in ipairs(containerFields) do
        local child = level[field]
        if type(child) == "table" then
            patchFields(child, saved)
        end
    end
end

function CheckpointLimit.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Checkpoint Limit",
        Default = false,
        Description = "Removes the limit that deletes previous checkpoints after the 50th checkpoint",
        OnEnable = function()
            local saved = {}
            local cleanups = {}
            local levelHooks = {
                F.HookLevel("_savePracticeCheckpointState", "dw_cp_save", function(original, level, ...)
                    local result = table.pack(original(level, ...))
                    local state = result[1]
                    local full = U.Safe(function()
                        return level:saveCurrentLevelState()
                    end)
                    if type(state) == "table" and type(full) == "table" then
                        for _, key in ipairs(fullStateFields) do
                            if full[key] ~= nil then
                                state[key] = full[key]
                            end
                        end
                    end
                    return table.unpack(result, 1, result.n)
                end),
                F.HookLevel("_releasePracticeCheckpointCache", "dw_cp_release", function()
                    return U.BLOCK
                end),
            }
            cleanups[#cleanups + 1] = levelHooks

            for index, path in ipairs(modulePaths) do
                local module = requirePath(path)
                if type(module) == "table" and type(module.new) == "function" then
                    cleanups[#cleanups + 1] = U.Hook(module, "new", "dw_cp_limit_" .. index,
                        function(nextHook, self, ...)
                            local results = table.pack(nextHook(self, ...))
                            patchFields(results[1], saved)
                            return table.unpack(results, 1, results.n)
                        end)
                end
            end

            if U then
                cleanups[#cleanups + 1] = U.WatchLevel(function(level)
                    patchLevel(level, saved)
                end)
            end

            cleanups[#cleanups + 1] = function()
                for store, values in pairs(saved) do
                    for field, value in pairs(values) do
                        store[field] = value
                    end
                end
                table.clear(saved)
            end

            return cleanups
        end,
    })
end

return CheckpointLimit
