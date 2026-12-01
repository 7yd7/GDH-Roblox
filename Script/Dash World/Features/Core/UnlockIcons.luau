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
local Save = genv.GDH_Save or (import and import("Function/Save.luau")) or nil

local UnlockIcons = {}

local SAVE_KEY = "DashWorld.UnlockIcons"
local LEGACY_FILE = "GDH_DW_unlock_icons.json"

local function isCustomizationKey(key)
    if type(key) ~= "string" then
        return false
    end
    local lower = key:lower()
    return lower:find("id", 1, true) ~= nil
        or lower:find("color", 1, true) ~= nil
        or lower:find("custom", 1, true) ~= nil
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

local function loadSaved()
    local content = rawSaved()
    if type(content) ~= "string" or content == "" then
        return {}
    end
    local okDecode, values = pcall(function()
        return game:GetService("HttpService"):JSONDecode(content)
    end)
    if not okDecode or type(values) ~= "table" then
        return {}
    end
    local result = {}
    for key, value in pairs(values) do
        local kind = type(value)
        if isCustomizationKey(key) and (kind == "number" or kind == "boolean" or kind == "string") then
            result[key] = value
        end
    end
    return result
end

local function saveChanges(changes)
    local values = {}
    for key, record in pairs(changes) do
        if isCustomizationKey(key) then
            values[key] = record.new
        end
    end
    local okEncode, encoded = pcall(function()
        return game:GetService("HttpService"):JSONEncode(values)
    end)
    if okEncode and type(encoded) == "string" and type(Save) == "table" and type(Save.SetText) == "function" then
        pcall(function()
            Save.SetText(SAVE_KEY, encoded)
        end)
    end
end

function UnlockIcons.Setup(window)
    if not U or not F then
        return
    end
    F.Toggle(window, {
        Name = "Unlock Icons",
        Default = false,
        Description = "Unlocks every icon, color, trail and effect, including game pass items",
        OnEnable = function()
            local restoreCustomization = function() end
            local cleanups = {
                U.UnlockBoughtItems(true),
            }

            local okReward, reward = pcall(function()
                return require(game.ReplicatedStorage.Shared.Singletons.RewardManager)
            end)
            if okReward and type(reward) == "table" then
                cleanups[#cleanups + 1] = U.Hook(reward, "isItemOwned", "dw_unlock_icons_owned", function()
                    return true
                end)
            end

            local okPass, pass = pcall(function()
                return require(game.ReplicatedStorage.UserInterface.Classes.DWPassManager)
            end)
            if okPass and type(pass) == "table" then
                local owned = setmetatable({}, { __index = function()
                    return true
                end })
                if type(pass.PASSES) == "table" then
                    for key in pairs(pass.PASSES) do
                        owned[key] = true
                    end
                end
                cleanups[#cleanups + 1] = U.Hook(pass, "getOwnedPasses", "dw_unlock_icons_passes", function()
                    return owned
                end)
                cleanups[#cleanups + 1] = U.Hook(pass, "isOwnedAsync", "dw_unlock_icons_async", function()
                    return true
                end)
            end

            local itemPaths = {
                { path = "ReplicatedStorage.UserInterface.Scenes.GarageScene.Components.DWGarageItem", tag = "garage" },
                { path = "ReplicatedStorage.UserInterface.Scenes.GarageScene.Layers.DWColorSelectLayer.Components.DWColorItem", tag = "color" },
                { path = "ReplicatedStorage.UserInterface.Scenes.ShopScene.Components.DWShopItem", tag = "shop" },
            }
            local function requirePath(path)
                local parts = string.split(path, ".")
                local object = game:GetService(parts[1])
                for index = 2, #parts do
                    object = object:WaitForChild(parts[index])
                end
                return require(object)
            end
            for _, entry in ipairs(itemPaths) do
                local okItem, item = pcall(function()
                    return requirePath(entry.path)
                end)
                if okItem and type(item) == "table" then
                    local key = "dw_unlock_icons_" .. entry.tag
                    cleanups[#cleanups + 1] = U.Hook(item, "isLocked", key .. "_is_locked", function()
                        return false
                    end)
                    cleanups[#cleanups + 1] = U.Hook(item, "setIsLocked", key .. "_set_locked", function(nextHook, target, ...)
                        local results = table.pack(nextHook(target, false, ...))
                        if type(target) == "table" then
                            target._isLocked = false
                        end
                        return table.unpack(results, 1, results.n)
                    end)
                    cleanups[#cleanups + 1] = U.Hook(item, "lock", key .. "_lock", function(nextHook, target, ...)
                        local results = table.pack(nextHook(target, ...))
                        if type(target) == "table" then
                            target._isLocked = false
                        end
                        return table.unpack(results, 1, results.n)
                    end)
                    cleanups[#cleanups + 1] = U.Hook(item, "unlock", key .. "_unlock", function(nextHook, target, ...)
                        local results = table.pack(nextHook(target, ...))
                        if type(target) == "table" then
                            target._isLocked = false
                        end
                        return table.unpack(results, 1, results.n)
                    end)
                end
            end

            local okData, DataManager = pcall(function()
                return require(game.ReplicatedStorage.Shared.Singletons.DataManager)
            end)
            if okData and type(DataManager) == "table" then
                local changes = {}
                local refreshing = false
                local function customization()
                    if type(DataManager._data) == "table" and type(DataManager._data.customization) == "table" then
                        return DataManager._data.customization
                    end
                    return nil
                end
                local function reapply()
                    local values = customization()
                    if type(values) ~= "table" then
                        return
                    end
                    for key, record in pairs(changes) do
                        values[key] = record.new
                    end
                end
                local function refresh()
                    if refreshing then
                        return
                    end
                    refreshing = true
                    pcall(function()
                        DataManager.onDataChanged:Fire(DataManager._data)
                    end)
                    refreshing = false
                end
                local saved = loadSaved()
                local currentValues = customization()
                if type(currentValues) == "table" then
                    for key, value in pairs(saved) do
                        if currentValues[key] ~= value then
                            changes[key] = {
                                old = currentValues[key],
                                exists = currentValues[key] ~= nil,
                                new = value,
                            }
                            currentValues[key] = value
                        end
                    end
                end
                local function merge(values)
                    if type(values) ~= "table" then
                        return
                    end
                    local current = customization()
                    if type(current) ~= "table" then
                        return
                    end
                    local dirty = false
                    for key, value in next, values do
                        if isCustomizationKey(key) then
                            if changes[key] == nil then
                                changes[key] = {
                                    old = current[key],
                                    exists = current[key] ~= nil,
                                }
                            end
                            if changes[key].new ~= value then
                                dirty = true
                            end
                            changes[key].new = value
                            current[key] = value
                        end
                    end
                    if dirty then
                        saveChanges(changes)
                    end
                    reapply()
                    refresh()
                end
                cleanups[#cleanups + 1] = U.Hook(DataManager.onDataChanged, "Fire", "dw_unlock_icons_custom_refresh", function(nextHook, self, ...)
                    reapply()
                    local results = table.pack(nextHook(self, ...))
                    reapply()
                    return table.unpack(results, 1, results.n)
                end)
                restoreCustomization = function()
                    local current = customization()
                    if type(current) == "table" then
                        for key, record in pairs(changes) do
                            current[key] = record.exists and record.old or nil
                        end
                    end
                    table.clear(changes)
                end
                table.insert(cleanups, 1, restoreCustomization)

                local function savedCustomization()
                    local values = customization()
                    local result = type(values) == "table" and table.clone(values) or {}
                    for key, record in pairs(changes) do
                        result[key] = record.new
                    end
                    return result
                end

                cleanups[#cleanups + 1] = U.HookNetwork("dw_unlock_icons_network", function(original, self, method, ...)
                    local name = tostring(method):lower()
                    if name:find("customization", 1, true) then
                        local args = table.pack(...)
                        merge(args[1])
                        if name == "getcustomization" then
                            return savedCustomization()
                        end
                        return { ok = true }
                    end
                    return original(self, method, ...)
                end)
                refresh()
            else
                cleanups[#cleanups + 1] = U.HookNetwork("dw_unlock_icons_network", function(original, self, method, ...)
                    return original(self, method, ...)
                end)
            end

            return cleanups
        end,
    })
end

return UnlockIcons
