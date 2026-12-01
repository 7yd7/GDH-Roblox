local F = nil
local function load()
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
    local import = genv.Import
    F = import and import("Dash World/Features/DWFactory.luau") or F
end
load()

local EditorExtension = {}

function EditorExtension.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Editor Extension",
        Default = false,
        Description = "Extends the editor build bounds locally",
        OnEnable = function()
            local ok, constants = pcall(function()
                return require(game.ReplicatedStorage.Shared.Classes.Editor.Mixins.EditorConstants)
            end)
            if not ok or type(constants) ~= "table" then
                return function() end
            end

            local fields = { "BLOCKS_MIN_X", "BLOCKS_MAX_X", "BLOCKS_MIN_Y", "BLOCKS_MAX_Y" }
            local saved = {}
            for _, field in ipairs(fields) do
                if type(constants[field]) == "number" then
                    saved[field] = constants[field]
                    constants[field] = constants[field] * 128
                end
            end

            return function()
                for field, value in pairs(saved) do
                    constants[field] = value
                end
            end
        end,
    })
end

return EditorExtension
