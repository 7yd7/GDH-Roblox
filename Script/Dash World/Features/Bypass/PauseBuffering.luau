local UserInputService = game:GetService("UserInputService")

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

local PauseBuffering = {}

local pauseFields = { "paused", "isPaused", "_paused" }

local function isPaused(level)
    if type(level) ~= "table" then
        return false
    end
    for _, field in ipairs(pauseFields) do
        if level[field] == true then
            return true
        end
    end
    return false
end

local function invoke(level, down)
    if type(level) ~= "table" then
        return
    end
    local method = down and level.jump or level.stopJump
    if type(method) ~= "function" then
        return
    end
    local previous = {}
    for _, field in ipairs(pauseFields) do
        if level[field] == true then
            previous[field] = true
            level[field] = false
        end
    end
    pcall(method, level, false)
    for field in pairs(previous) do
        level[field] = true
    end
end

local function isGameplayInput(input)
    if not input then
        return false
    end
    local inputType = input.UserInputType
    if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
        return true
    end
    return input.KeyCode == Enum.KeyCode.Space
end

function PauseBuffering.Setup(window)
    if not U or not F then
        return
    end
    F.Toggle(window, {
        Name = "Pause Buffering",
        Default = false,
        OnEnable = function()
            local began = UserInputService.InputBegan:Connect(function(input, processed)
                if processed or UserInputService:GetFocusedTextBox() then
                    return
                end
                if not isGameplayInput(input) then
                    return
                end
                local level = U.GetLevel and U.GetLevel() or nil
                if isPaused(level) then
                    invoke(level, true)
                end
            end)
            local ended = UserInputService.InputEnded:Connect(function(input, processed)
                if processed or UserInputService:GetFocusedTextBox() then
                    return
                end
                if not isGameplayInput(input) then
                    return
                end
                local level = U.GetLevel and U.GetLevel() or nil
                if isPaused(level) then
                    invoke(level, false)
                end
            end)
            return { began, ended }
        end,
    })
end

return PauseBuffering
