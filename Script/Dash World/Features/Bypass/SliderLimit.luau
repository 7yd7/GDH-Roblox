local RunService = game:GetService("RunService")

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

local SliderLimit = {}

local hookNames = {
    "clamp",
    "clampValue",
    "clampSlider",
    "limitValue",
    "limitSlider",
    "constrain",
    "constrainValue",
    "validateValue",
    "sanitizeValue",
    "roundValue",
}
local fragments = { "UserInterface", "Editor", "Slider" }

local function saveField(store, field, value, saved)
    if saved[store] == nil then
        saved[store] = {}
    end
    if saved[store][field] == nil then
        saved[store][field] = value
    end
end

local function restoreFields(saved)
    for store, fields in pairs(saved) do
        for field, value in pairs(fields) do
            pcall(function()
                if typeof(store) == "Instance" then
                    store:SetAttribute(field, value)
                else
                    store[field] = value
                end
            end)
        end
    end
    table.clear(saved)
end

local function patchModuleFields(saved)
    local okConstants, constants = pcall(function()
        return require(game.ReplicatedStorage.Shared.Classes.Editor.Mixins.EditorConstants)
    end)
    if okConstants and type(constants) == "table" then
        for field, value in pairs(constants) do
            if type(field) == "string" and type(value) == "number" then
                local upper = field:upper()
                if (upper:find("SLIDER", 1, true) or upper:find("SCALE", 1, true))
                    and not upper:find("BLOCKS", 1, true) then
                    saveField(constants, field, value, saved)
                    if upper:find("MIN", 1, true) or upper:find("LOW", 1, true) then
                        constants[field] = -1000000
                    elseif upper:find("MAX", 1, true) or upper:find("HIGH", 1, true) then
                        constants[field] = 1000000
                    else
                        constants[field] = value * 128
                    end
                end
            end
        end
    end

    local okEditor, editor = pcall(function()
        return require(game.ReplicatedStorage.Shared.Classes.Editor)
    end)
    if okEditor and type(editor) == "table" then
        for field, value in pairs(editor) do
            if type(field) == "string" and type(value) == "number" then
                local upper = field:upper()
                if upper:find("SLIDER", 1, true) or upper:find("SCALE", 1, true) then
                    saveField(editor, field, value, saved)
                    editor[field] = value * 128
                end
            end
        end
    end
end

local function isGdhInstance(instance)
    local node = instance
    while typeof(node) == "Instance" do
        local ok, flag = pcall(function()
            return node:GetAttribute("GDHUI")
        end)
        if ok and flag == true then
            return true
        end
        node = node.Parent
    end
    return false
end

local function collectRoots()
    local roots = {}
    local localPlayer = U.Safe(function()
        return game:GetService("Players").LocalPlayer
    end)
    if localPlayer then
        local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
        if playerGui then
            roots[#roots + 1] = playerGui
        end
    end
    roots[#roots + 1] = game:GetService("CoreGui")
    local froot = U.Safe(function()
        local director = U.GetDirector and U.GetDirector() or nil
        local instance = director and director.getInstance and director.getInstance() or nil
        return instance and instance.froot and instance.froot._instance or nil
    end)
    if typeof(froot) == "Instance" then
        roots[#roots + 1] = froot
    end
    return roots
end

local function patchSliderInstance(node, saved)
    if typeof(node) ~= "Instance" or isGdhInstance(node) then
        return
    end
    local label = (node.Name .. " " .. node.ClassName):lower()
    if not (label:find("slider", 1, true) or label:find("scale", 1, true)) then
        return
    end
    local okAttributes, attributes = pcall(function()
        return node:GetAttributes()
    end)
    if not okAttributes or type(attributes) ~= "table" then
        return
    end
    for field, value in pairs(attributes) do
        if type(value) == "number" then
            local upper = field:upper()
            if upper:find("MIN", 1, true) or upper:find("MAX", 1, true)
                or upper:find("LIMIT", 1, true) or upper:find("RANGE", 1, true) then
                saveField(node, field, value, saved)
                local replacement = 1000000
                if upper:find("MIN", 1, true) then
                    replacement = -1000000
                end
                pcall(function()
                    node:SetAttribute(field, replacement)
                end)
            end
        end
    end
end

function SliderLimit.Setup(window)
    if not U or not F then
        return
    end
    F.Toggle(window, {
        Name = "Slider Limit",
        Default = false,
        Description = "Removes the limit on sliding beyond set limits",
        OnEnable = function()
            local saved = {}
            local handles = {}
            patchModuleFields(saved)

            for _, name in ipairs(hookNames) do
                for index, fragment in ipairs(fragments) do
                    handles[#handles + 1] = U.HookLocal(name, fragment, "dw_sliderlimit_" .. name .. "_" .. index,
                        function(_, callNext, ...)
                            local args = table.pack(...)
                            local valueIndex = nil
                            for argumentIndex = 1, args.n do
                                if type(args[argumentIndex]) == "number" then
                                    valueIndex = argumentIndex
                                    break
                                end
                            end
                            if valueIndex then
                                for argumentIndex = 1, args.n do
                                    if argumentIndex ~= valueIndex and type(args[argumentIndex]) == "number" then
                                        return args[valueIndex]
                                    end
                                end
                            end
                            return callNext(...)
                        end)
                end
            end

            local connections = {}
            local watched = setmetatable({}, { __mode = "k" })

            local function scanRoot(root)
                local okDescendants, nodes = pcall(function()
                    return root:GetDescendants()
                end)
                if okDescendants and type(nodes) == "table" then
                    for _, node in ipairs(nodes) do
                        patchSliderInstance(node, saved)
                    end
                end
            end

            local function watchRoots()
                for _, root in ipairs(collectRoots()) do
                    if not watched[root] then
                        watched[root] = true
                        scanRoot(root)
                        local okConn, conn = pcall(function()
                            return root.DescendantAdded:Connect(function(node)
                                patchSliderInstance(node, saved)
                            end)
                        end)
                        if okConn and conn then
                            connections[#connections + 1] = conn
                        end
                    end
                end
            end

            watchRoots()
            local unwatch = U.WatchLevel(watchRoots)

            return {
                handles,
                connections,
                unwatch,
                function()
                    restoreFields(saved)
                end,
            }
        end,
    })
end

return SliderLimit
