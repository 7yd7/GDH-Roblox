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

local TextLength = {}

local hookNames = {
    "truncateText",
    "truncate",
    "limitText",
    "limitLength",
    "checkLength",
    "validateLength",
    "filterText",
    "sanitizeText",
    "cleanText",
}
local patchNames = {
    truncateText = true,
    truncate = true,
    limitText = true,
    limitLength = true,
    checkLength = true,
    validateLength = true,
}
local limitedNumbers = {
    [8] = true,
    [10] = true,
    [16] = true,
    [20] = true,
    [30] = true,
    [32] = true,
    [40] = true,
    [50] = true,
    [64] = true,
    [100] = true,
    [128] = true,
    [255] = true,
}
local suspectWords = { "length", "len", "sub", "truncate", "limit", "max", "filter", "sanitize" }
local fragments = { "UserInterface", "Input", "Text" }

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
                for _, word in ipairs(suspectWords) do
                    if lower:find(word, 1, true) then
                        suspicious = true
                        break
                    end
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

local function patchConstants(saved)
    if type(debug) ~= "table" or type(debug.getconstants) ~= "function" or type(debug.setconstant) ~= "function" then
        return
    end
    for _, name in ipairs(hookNames) do
        if patchNames[name] then
            for _, fragment in ipairs(fragments) do
                for _, fn in ipairs(U.FindFunctions(name, fragment)) do
                    local okList, constants = pcall(function()
                        return debug.getconstants(fn)
                    end)
                    if okList and type(constants) == "table" then
                        for index, value in ipairs(constants) do
                            if type(value) == "number" and limitedNumbers[value] then
                                local okSet = pcall(function()
                                    debug.setconstant(fn, index, 1000000)
                                end)
                                if okSet then
                                    saved[#saved + 1] = { fn = fn, index = index, value = value }
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

function TextLength.Setup(window)
    if not U or not F then
        return
    end
    F.Toggle(window, {
        Name = "Text Length",
        Default = false,
        Description = "Removes the text input limit",
        OnEnable = function()
            local saved = {}
            local seen = {}
            local handles = {}
            patchConstants(saved)

            for _, name in ipairs(hookNames) do
                for index, fragment in ipairs(fragments) do
                    handles[#handles + 1] = U.HookLocal(name, fragment, "dw_textlength_" .. name .. "_" .. index,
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
                        if record.connection then
                            if record.enabled then
                                pcall(function()
                                    record.connection:Enable()
                                end)
                            end
                        elseif record.fn then
                            pcall(function()
                                debug.setconstant(record.fn, record.index, record.value)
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

return TextLength
