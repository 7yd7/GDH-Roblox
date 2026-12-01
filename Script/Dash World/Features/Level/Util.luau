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

function Util.Level()
    return U and U.GetLevel() or nil
end

function Util.Player(index)
    return U and U.GetPlayer(index) or nil
end

function Util.Hook(name, key, callback)
    return U and U.HookLevel(name, key, callback) or function() end
end

function Util.HookPlayer(name, key, callback)
    return U and U.HookPlayer(name, key, callback) or function() end
end

function Util.Setting(name, key, default)
    return U and U.GetSetting(name, key, default) or default
end

return Util
