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

local HideUi = {}

function HideUi.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Hide UI",
        Default = false,
        Description = "Hides the creator editor interface",
        OnEnable = function()
            return F.HideUi("DWEditLayer")
        end,
    })
end

return HideUi
