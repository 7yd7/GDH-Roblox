local U = nil
local F = nil
local Save = nil
local function load()
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
    local import = genv.Import
    U = import and import("Dash World/Features/DWUtil.luau") or U
    F = import and import("Dash World/Features/DWFactory.luau") or F
    Save = genv.GDH_Save or (import and import("Function/Save.luau")) or Save
end
load()

local CopyHack = {}

local SAVE_KEY = "DashWorld.CopyHack"
local LEGACY_FILE = "GDH_DW_copied_levels.json"

local function getHttp()
    local ok, http = pcall(function()
        return game:GetService("HttpService")
    end)
    return ok and http or nil
end

local function isLocalLevel(level)
    return type(level) == "table"
        and type(rawget(level, "id")) == "number"
        and type(rawget(level, "data")) == "string"
end

local function readLegacy()
    if typeof(readfile) ~= "function" then
        return nil
    end
    local ok, content = pcall(function()
        return readfile(LEGACY_FILE)
    end)
    if ok and type(content) == "string" and content ~= "" then
        return content
    end
    return nil
end

local function rawSaved()
    if type(Save) == "table" and type(Save.TextValue) == "function" then
        local ok, value = pcall(function()
            return Save.TextValue(SAVE_KEY)
        end)
        if ok and type(value) == "string" and value ~= "" then
            return value
        end
    end
    local legacy = readLegacy()
    if legacy ~= nil and type(Save) == "table" and type(Save.SetText) == "function" then
        local okSave = pcall(function()
            Save.SetText(SAVE_KEY, legacy)
        end)
        if okSave and typeof(delfile) == "function" then
            pcall(delfile, LEGACY_FILE)
        end
    end
    return legacy
end

local function loadLocalLevels()
    local result = {}
    local content = rawSaved()
    if type(content) ~= "string" or content == "" then
        return result
    end
    local http = getHttp()
    if not http then
        return result
    end
    local okDecode, values = pcall(function()
        return http:JSONDecode(content)
    end)
    if okDecode and type(values) == "table" then
        for _, level in pairs(values) do
            if isLocalLevel(level) then
                result[level.id] = level
            end
        end
    end
    return result
end

local function persistLocalLevels(levels)
    local http = getHttp()
    if not http or type(Save) ~= "table" or type(Save.SetText) ~= "function" then
        return
    end
    local list = {}
    for _, level in pairs(levels) do
        if isLocalLevel(level) then
            list[#list + 1] = level
        end
    end
    local okEncode, encoded = pcall(function()
        return http:JSONEncode(list)
    end)
    if okEncode and type(encoded) == "string" then
        pcall(function()
            Save.SetText(SAVE_KEY, encoded)
        end)
    end
end

local function refreshLevelList()
    local okCache, cache = pcall(function()
        return require(game.ReplicatedStorage.UserInterface.Cache)
    end)
    if okCache and type(cache) == "table" then
        pcall(function()
            cache:setCache("custom-levels-menu-levels", nil)
        end)
    end
    if typeof(getgc) ~= "function" then
        return
    end
    for _, value in pairs(getgc(true) or {}) do
        if type(value) == "table" and type(rawget(value, "refresh")) == "function"
            and type(rawget(value, "getTab")) == "function"
            and type(rawget(value, "switchToTab")) == "function" then
            pcall(function()
                value:switchToTab("levels")
            end)
            pcall(function()
                value:refresh(true)
            end)
        end
    end
end

function CopyHack.Setup(window)
    if not U or not F then
        return
    end
    F.Toggle(window, {
        Name = "Copy Hack",
        Default = false,
        Description = "Copies the opened level locally. The first Save uploads it to your account as a new server level",
        OnEnable = function()
            local cleanups = {}
            local levels = loadLocalLevels()

            local okPermissions, permissions = pcall(function()
                return require(game.ReplicatedStorage.UserInterface.Permissions)
            end)
            if okPermissions and type(permissions) == "table"
                and type(permissions.hasPermission) == "function" then
                cleanups[#cleanups + 1] = U.Hook(permissions, "hasPermission", "dw_creator_copy_permission", function(nextHook, self, data, key)
                    if key == permissions.COPY_ANY_LEVEL then
                        return true
                    end
                    return nextHook(self, data, key)
                end)
            end

            cleanups[#cleanups + 1] = U.HookNetworker("CheckPasswordLevel", "dw_creator_copy_password", function()
                return { ok = true, body = {} }
            end)

            local function scanFunction(target, depth, seen, levelId)
                if type(target) ~= "function" or seen[target] or depth <= 0
                    or type(debug) ~= "table" or type(debug.getinfo) ~= "function"
                    or type(debug.getupvalue) ~= "function" then
                    return nil
                end
                seen[target] = true
                for index = 1, debug.getinfo(target, "u").nups do
                    local value = debug.getupvalue(target, index)
                    if type(value) == "table" and type(rawget(value, "id")) == "number"
                        and type(rawget(value, "data")) == "string"
                        and (levelId == nil or rawget(value, "id") == levelId) then
                        return value
                    end
                    if type(value) == "function" then
                        local found = scanFunction(value, depth - 1, seen, levelId)
                        if found ~= nil then
                            return found
                        end
                    end
                end
                return nil
            end

            local function findLevelFunctions()
                local functions = {}
                local seen = {}
                for _, fragment in ipairs({
                    "OnlineLevelViewScene",
                    "OnlineLevelView",
                    "Scenes.OnlineLevelViewScene",
                    "UserInterface.Scenes.Online",
                    "ReplicatedStorage.UserInterface",
                }) do
                    for _, target in ipairs(U.FindFunctions("copyLevel", fragment)) do
                        if not seen[target] then
                            seen[target] = true
                            functions[#functions + 1] = target
                        end
                    end
                end
                return functions
            end

            local function findSourceById(levelId)
                if typeof(getgc) ~= "function" then
                    return nil
                end
                for _, value in pairs(getgc(true) or {}) do
                    if isLocalLevel(value) and rawget(value, "id") == levelId then
                        return value
                    end
                end
                return nil
            end

            local function findLevelData(levelId)
                local targetId = tonumber(levelId)
                if targetId ~= nil then
                    for _, candidate in ipairs(findLevelFunctions()) do
                        local found = scanFunction(candidate, 4, {}, targetId)
                        if found ~= nil then
                            return found
                        end
                    end
                    local byId = findSourceById(targetId)
                    if byId ~= nil then
                        return byId
                    end
                end
                for _, candidate in ipairs(findLevelFunctions()) do
                    local found = scanFunction(candidate, 4, {}, nil)
                    if found ~= nil then
                        return found
                    end
                end
                return nil
            end

            local function cloneLevel(source)
                local result = table.clone(source)
                local newId = -(math.floor(os.time() * 1000) % 1000000000)
                while levels[newId] ~= nil do
                    newId -= 1
                end
                result.id = newId
                result.serverId = nil
                result.uploadedLevelId = nil
                result.isCopyable = 1
                result.requiresPassword = 0
                result.isVerified = 0
                result.progress = {
                    percentage = 0,
                    practicePercentage = 0,
                    hasCoin1 = 0,
                    hasCoin2 = 0,
                    hasCoin3 = 0,
                }
                levels[result.id] = result
                persistLocalLevels(levels)
                return result
            end

            cleanups[#cleanups + 1] = U.HookNetworker("CopyLevel", "dw_creator_copy_network", function(original, self, method, levelId, password)
                local source = findLevelData(levelId)
                if source == nil then
                    return original(self, method, levelId, password)
                end
                local result = cloneLevel(source)
                return { ok = true, body = { id = result.id } }
            end)

            cleanups[#cleanups + 1] = U.HookNetworker("GetUserLevel", "dw_creator_copy_get", function(original, self, method, levelId)
                local cached = levels[levelId]
                if cached ~= nil then
                    local serverId = tonumber(cached.serverId)
                    if serverId ~= nil then
                        local okRemote, remote = pcall(original, self, method, serverId)
                        if okRemote and type(remote) == "table" and remote.ok then
                            return remote
                        end
                    end
                    return { ok = true, body = { result = cached } }
                end
                return original(self, method, levelId)
            end)

            cleanups[#cleanups + 1] = U.HookNetworker("UpdateUserLevel", "dw_creator_copy_save", function(original, self, method, levelId, levelData, ...)
                local stored = levels[levelId]
                if type(stored) ~= "table" then
                    return original(self, method, levelId, levelData, ...)
                end
                if type(levelData) == "table" then
                    for key, value in pairs(levelData) do
                        stored[key] = value
                    end
                elseif type(levelData) == "string" then
                    stored.data = levelData
                end
                stored.id = levelId
                local payload = type(levelData) == "string" and levelData or stored.data
                local serverId = tonumber(stored.serverId)
                if serverId == nil then
                    local okCreate, created = pcall(original, self, "CreateUserLevel")
                    if not okCreate or type(created) ~= "table" or created.ok ~= true
                        or type(created.body) ~= "table" or type(created.body.result) ~= "table"
                        or type(rawget(created.body.result, "id")) ~= "number" then
                        persistLocalLevels(levels)
                        return okCreate and created or { ok = false, body = {} }
                    end
                    serverId = created.body.result.id
                    stored.serverId = serverId
                    persistLocalLevels(levels)
                end
                local okSave, response = pcall(original, self, method, serverId, payload, ...)
                if okSave and type(response) == "table" and response.ok then
                    local songId, length, coinAmount, objectCount, editorTime, isPlatformer, is2P = ...
                    if type(songId) == "number" then
                        stored.songId = songId
                    end
                    if type(length) == "number" then
                        stored.length = length
                    end
                    if type(coinAmount) == "number" then
                        stored.coinAmount = coinAmount
                    end
                    if type(objectCount) == "number" then
                        stored.objectCount = objectCount
                    end
                    if type(editorTime) == "number" then
                        stored.editorTime = editorTime
                    end
                    if type(isPlatformer) == "boolean" then
                        stored.isPlatformer = isPlatformer and 1 or 0
                    end
                    if type(is2P) == "boolean" then
                        stored.is2P = is2P and 1 or 0
                    end
                    persistLocalLevels(levels)
                    refreshLevelList()
                end
                return okSave and response or { ok = false, body = {} }
            end)

            cleanups[#cleanups + 1] = U.HookNetworker("DeleteUserLevel", "dw_creator_copy_delete", function(original, self, method, levelId, ...)
                local okResponse, response = pcall(original, self, method, levelId, ...)
                if okResponse and type(response) == "table" and response.ok then
                    for id, level in pairs(levels) do
                        if tonumber(level.serverId) == levelId then
                            level.serverId = nil
                            persistLocalLevels(levels)
                            refreshLevelList()
                            break
                        end
                    end
                end
                return okResponse and response or { ok = false, body = {} }
            end)

            cleanups[#cleanups + 1] = U.HookNetworker("SearchUserLevels", "dw_creator_copy_list", function(original, self, method, tab, search, page, ...)
                if tab ~= "levels" then
                    return original(self, method, tab, search, page, ...)
                end
                local okResult, result = pcall(original, self, method, tab, search, page, ...)
                local localRows = {}
                for id, level in pairs(levels) do
                    if isLocalLevel(level) then
                        local row = table.clone(level)
                        row.id = tonumber(level.serverId) or level.id
                        row.uploadedLevelId = row.id
                        localRows[#localRows + 1] = row
                    end
                end
                if not okResult or type(result) ~= "table" or result.ok ~= true then
                    if search == "" and (tonumber(page) or 1) <= 1 then
                        return { ok = true, body = { rows = localRows, paging = { total = #localRows } } }
                    end
                    return okResult and result or { ok = false, body = {} }
                end
                if type(result.body) ~= "table" or type(result.body.rows) ~= "table" then
                    return result
                end
                local seen = {}
                for _, row in ipairs(result.body.rows) do
                    if type(row) == "table" and type(rawget(row, "id")) == "number" then
                        seen[row.id] = true
                    end
                end
                for _, level in ipairs(localRows) do
                    if not seen[level.id] then
                        result.body.rows[#result.body.rows + 1] = level
                        seen[level.id] = true
                        if type(result.body.paging) == "table" then
                            result.body.paging.total = (tonumber(result.body.paging.total) or 0) + 1
                        end
                    end
                end
                return result
            end)

            return cleanups
        end,
    })
end

return CopyHack
