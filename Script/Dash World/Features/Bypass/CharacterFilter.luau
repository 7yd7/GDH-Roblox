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

local CharacterFilter = {}

local FILTER_NAMES = {
    "filterText",
    "filterString",
    "sanitizeText",
    "sanitizeString",
    "cleanText",
    "validateText",
    "validateInput",
    "filterInput",
    "filterName",
    "sanitizeName",
    "checkText",
    "checkInput",
    "isAllowedCharacter",
    "isAllowedChar",
    "allowedCharacters",
}
local SUSPECT_WORDS = {
    "filter",
    "sanitize",
    "allowed",
    "restrict",
    "validate",
    "match",
    "gsub",
    "length",
}
local FRAGMENTS = { "UserInterface", "Input", "Text" }

local function getConnectionFunction(connection)
    local ok, fn = pcall(function()
        return connection.Function
    end)
    if ok and type(fn) == "function" then
        return fn
    end
    return nil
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
    if not U then
        return roots
    end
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

local function patchConnection(connection, saved, seen)
    if seen[connection] then
        return
    end
    seen[connection] = true
    local fn = getConnectionFunction(connection)
    if not fn or type(debug) ~= "table" or type(debug.getinfo) ~= "function" then
        return
    end
    local info = U.Safe(function()
        return debug.getinfo(fn)
    end)
    local source = info and info.short_src or ""
    if not (source:find("UserInterface", 1, true) or source:find("Input", 1, true) or source:find("Text", 1, true)) then
        return
    end
    local suspicious = false
    local okList, constants = pcall(function()
        return debug.getconstants(fn)
    end)
    if okList and type(constants) == "table" then
        for _, value in ipairs(constants) do
            if type(value) == "string" then
                local lower = value:lower()
                for _, word in ipairs(SUSPECT_WORDS) do
                    if lower:find(word, 1, true) then
                        suspicious = true
                        break
                    end
                end
                if lower:find("%%", 1, true) and lower:find("w", 1, true) then
                    suspicious = true
                end
                if suspicious then
                    break
                end
            end
        end
    end
    if not suspicious then
        return
    end
    local okEnabled, enabled = pcall(function()
        return connection.Enabled
    end)
    if okEnabled and enabled == true then
        local okDisable = pcall(function()
            connection:Disable()
        end)
        if okDisable then
            saved[#saved + 1] = { connection = connection, enabled = true }
        end
    end
end

function CharacterFilter.Setup(window)
    if not U or not F then
        return
    end
    F.Toggle(window, {
        Name = "Character Filter",
        Default = false,
        Description = "Lets you input any character in all text inputs",
        OnEnable = function()
            local saved = {}
            local seen = {}
            local handles = {}

            for _, name in ipairs(FILTER_NAMES) do
                for index, fragment in ipairs(FRAGMENTS) do
                    handles[#handles + 1] = U.HookLocal(name, fragment, "dw_charfilter_" .. name .. "_" .. index,
                        function(_, callNext, ...)
                            local args = table.pack(...)
                            for argumentIndex = 1, args.n do
                                if type(args[argumentIndex]) == "string" then
                                    return args[argumentIndex]
                                end
                            end
                            return callNext(...)
                        end)
                end
            end

            local connections = {}
            local watched = setmetatable({}, { __mode = "k" })

            local function patchBox(box)
                if typeof(box) ~= "Instance" or not box:IsA("TextBox") or isGdhInstance(box) then
                    return
                end
                local okChanged, changedSignal = pcall(function()
                    return box.TextChanged
                end)
                if okChanged then
                    patchConnection(changedSignal, saved, seen)
                end
                local okSignal, signal = pcall(function()
                    return box:GetPropertyChangedSignal("Text")
                end)
                if okSignal then
                    patchConnection(signal, saved, seen)
                end
            end

            local function scanRoot(root)
                local okDescendants, boxes = pcall(function()
                    return root:GetDescendants()
                end)
                if okDescendants and type(boxes) == "table" then
                    for _, box in ipairs(boxes) do
                        patchBox(box)
                    end
                end
            end

            local function watchRoots()
                for _, root in ipairs(collectRoots()) do
                    if not watched[root] then
                        watched[root] = true
                        scanRoot(root)
                        local okConn, conn = pcall(function()
                            return root.DescendantAdded:Connect(patchBox)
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
                    for index = #saved, 1, -1 do
                        local record = saved[index]
                        if record.enabled then
                            pcall(function()
                                record.connection:Enable()
                            end)
                        end
                        saved[index] = nil
                    end
                    table.clear(seen)
                end,
            }
        end,
    })
end

return CharacterFilter
