local U = nil
local F = nil
local function load()
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
    local import = genv.Import
    U = import and import("Dash World/Features/DWUtil.luau") or U
    F = import and import("Dash World/Features/DWFactory.luau") or F
end
load()

local CustomObjectBypass = {}

function CustomObjectBypass.Setup(window)
    if not U or not F then
        return
    end
    F.Toggle(window, {
        Name = "Custom Object Bypass",
        Default = false,
        Description = "Removes the local object-count limit in the editor",
        OnEnable = function()
            local cleanups = {}
            local okValues, values = pcall(function()
                return require(game.ReplicatedStorage.UserInterface.Values)
            end)
            if okValues and type(values) == "table" and type(values.HIGH_OBJECT_COUNT) == "number" then
                local original = values.HIGH_OBJECT_COUNT
                values.HIGH_OBJECT_COUNT = 1000000000
                cleanups[#cleanups + 1] = function()
                    values.HIGH_OBJECT_COUNT = original
                end
            end

            local okEditor, editor = pcall(function()
                return require(game.ReplicatedStorage.Shared.Classes.Editor)
            end)
            if okEditor and type(editor) == "table" and type(editor.getObjectCount) == "function" then
                cleanups[#cleanups + 1] = U.Hook(editor, "getObjectCount", "dw_creator_custom_objects", function()
                    return 0
                end)
            end
            return cleanups
        end,
    })
end

return CustomObjectBypass
