local Boot = {}

function Boot.Get()
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
    local import = genv.Import
    if not import then
        return nil, nil
    end
    local okU, util = pcall(function()
        return import("Dash World/Features/DWUtil.luau")
    end)
    local okF, factory = pcall(function()
        return import("Dash World/Features/DWFactory.luau")
    end)
    if okU and type(util) == "table" and okF and type(factory) == "table" then
        return util, factory
    end
    return nil, nil
end

return Boot
