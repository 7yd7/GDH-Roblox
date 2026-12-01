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

local AccuratePercentage = {}

function AccuratePercentage.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Accurate Percentage",
        Default = false,
        Description = "The level's own percentage value is written to the HUD with decimals",
        Cheating = false,
        Settings = {
            {
                Kind = "Int",
                Text = "Decimals",
                Key = "decimals",
                Min = 0,
                Max = 4,
                Default = 2,
                Increment = 1,
            },
        },
        OnEnable = function()
            local saved = setmetatable({}, { __mode = "k" })
            local labels = {}
            local restore = function()
                for label, text in pairs(saved) do
                    if typeof(label) == "Instance" then
                        pcall(function()
                            label.Text = text
                        end)
                    end
                end
                table.clear(saved)
                table.clear(labels)
            end
            local heartbeat = F.Heartbeat(function()
                local level = U.GetLevel()
                if type(level) ~= "table" or type(level.getPercentage100) ~= "function" then
                    return
                end
                local value = U.Safe(function()
                    return level:getPercentage100()
                end)
                if type(value) ~= "number" then
                    return
                end
                local decimals = U.GetSetting("Accurate Percentage", "decimals", 2)
                local format = "%." .. tostring(decimals) .. "f%%"
                local text = string.format(format, value)
                if next(labels) == nil then
                    labels = U.FindInstances("percentage-label")
                end
                for _, label in ipairs(labels) do
                    if saved[label] == nil then
                        saved[label] = label.Text
                    end
                    if label.Text ~= text then
                        label.Text = text
                    end
                end
            end)
            local watch = F.OnLevel(function()
                table.clear(labels)
            end)
            return restore, heartbeat, watch
        end,
    })
end

return AccuratePercentage
