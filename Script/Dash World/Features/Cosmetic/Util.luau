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

local Util = {}
Util.Util = U
Util.Factory = F

function Util.GetLevel()
    return U and U.GetLevel() or nil
end

function Util.GetPlayer(index)
    return U and U.GetPlayer(index) or nil
end

function Util.Hook(name, key, callback)
    return U and U.HookLevel(name, key, callback) or function() end
end

function Util.ApplyToLevelHud(ids, visible)
    if not U or type(ids) ~= "table" then
        return function() end
    end
    local saved = setmetatable({}, { __mode = "k" })
    local function apply(scene)
        local main = scene and rawget(scene, "_mainLayer")
        local menu = main and type(main.getChildById) == "function" and main:getChildById("main-menu") or nil
        if not menu then
            return
        end
        for _, id in ipairs(ids) do
            local node = menu:getChildById(id)
            local ok, instance = pcall(function()
                return node and node:getRblxInstance()
            end)
            if ok and typeof(instance) == "Instance" then
                if saved[instance] == nil then
                    saved[instance] = instance.Visible
                end
                pcall(function()
                    instance.Visible = visible
                end)
            end
        end
    end
    apply(U.GetLevelScene())
    local unwatch = U.WatchLevel(function(_, scene)
        apply(scene)
    end)

    local tick = function() end
    if type(U.ThrottledHeartbeat) == "function" then
        tick = U.ThrottledHeartbeat(function()
            apply(U.GetLevelScene())
        end, 0.1)
    end
    return function()
        tick()
        unwatch()
        for instance, wasVisible in pairs(saved) do
            if typeof(instance) == "Instance" then
                pcall(function()
                    instance.Visible = wasVisible
                end)
            end
        end
        table.clear(saved)
    end
end

return Util
