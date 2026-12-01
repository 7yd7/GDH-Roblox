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

local ToolboxButtonBypass = {}

function ToolboxButtonBypass.Setup(window)
    if not U or not F then
        return
    end
    F.Toggle(window, {
        Name = "Toolbox Button Bypass",
        Default = false,
        Description = "Keeps the editor toolbox controls available locally",
        OnEnable = function()
            local cleanups = {}
            local ok, editor = pcall(function()
                return require(game.ReplicatedStorage.Shared.Classes.Editor)
            end)
            if ok and type(editor) == "table" and type(editor.getEditorMode) == "function" then
                cleanups[#cleanups + 1] = U.Hook(editor, "getEditorMode", "dw_creator_toolbox_buttons", function()
                    return 1
                end)
            end
            return cleanups
        end,
    })
end

return ToolboxButtonBypass
