local HttpService = game:GetService("HttpService")

local genv = (typeof(getgenv) == "function" and getgenv())
    or (typeof(_G) == "table" and _G)
    or (typeof(shared) == "table" and shared)
    or {}

local MapSettings = {}
local cache = {}

local function decode(path: string): any?
    local Import = genv.Import
    if typeof(Import) == "table" and typeof(Import.JSON) == "function" then
        local ok, data = pcall(Import.JSON, path)
        if ok then
            return data
        end
    end
    local pkg = genv.GDH_PACKAGE
    if typeof(pkg) == "table" and typeof(pkg[path]) == "string" then
        local ok, data = pcall(function()
            return HttpService:JSONDecode(pkg[path])
        end)
        if ok then
            return data
        end
    end
    return nil
end

local function currentEntry(): (any?, string?)
    local ids = decode("Script/ids.json")
    if typeof(ids) ~= "table" then
        return nil, nil
    end
    local placeId = tostring(game.PlaceId)
    local gameId = tostring(game.GameId)
    local keys = {}
    for key in pairs(ids) do
        keys[#keys + 1] = tostring(key)
    end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local entry = ids[key]
        if typeof(entry) == "table" then
            local id = tostring(entry.id or "")
            if id == placeId or id == gameId then
                return entry, key
            end
        end
    end
    return nil, nil
end

function MapSettings.GetFolder(): string?
    local entry, key = currentEntry()
    if typeof(entry) == "table" and typeof(entry.path) == "string" then
        return entry.path:match("^([^/]+)/") or key
    end
    return key
end

function MapSettings.Get(folder: string?): { [string]: any }
    local name = folder or MapSettings.GetFolder()
    if typeof(name) ~= "string" or name == "" then
        return {}
    end
    if typeof(cache[name]) == "table" then
        return cache[name]
    end
    local data = decode("Script/" .. name .. "/Settings.json")
    local settings = typeof(data) == "table" and data or {}
    cache[name] = settings
    return settings
end

function MapSettings.GetBool(key: string, default: boolean): boolean
    local value = MapSettings.Get()[key]
    if typeof(value) == "boolean" then
        return value
    end
    return default
end

function MapSettings.UseCoreGui(): boolean
    return MapSettings.GetBool("CoreGui", true)
end

return MapSettings
