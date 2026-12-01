local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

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

local ShowTouches = {}

function ShowTouches.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Show Touches",
        Default = false,
        Description = "Draws a small marker at every active touch position",
        Cheating = false,
        OnEnable = function()
            local player = Players.LocalPlayer
            local gui = Instance.new("ScreenGui")
            gui.Name = "GDH_DW_ShowTouches"
            gui.ResetOnSpawn = false
            gui.DisplayOrder = 110
            local host = (typeof(genv.GDH_GUI_FOLDER) == "Instance"
                and genv.GDH_GUI_FOLDER.Parent ~= nil
                and genv.GDH_GUI_FOLDER)
                or (player and player:FindFirstChildOfClass("PlayerGui"))
                or game:GetService("CoreGui")
            gui.Parent = host
            local markers = {}
            local function getMarker(id)
                local marker = markers[id]
                if marker then
                    return marker
                end
                marker = Instance.new("Frame")
                marker.Name = "Touch_" .. tostring(id)
                marker.AnchorPoint = Vector2.new(0.5, 0.5)
                marker.Size = UDim2.fromOffset(42, 42)
                marker.BackgroundColor3 = Color3.fromRGB(120, 100, 240)
                marker.BackgroundTransparency = 0.55
                marker.BorderSizePixel = 0
                marker.Parent = gui
                local corner = Instance.new("UICorner")
                corner.CornerRadius = UDim.new(1, 0)
                corner.Parent = marker
                markers[id] = marker
                return marker
            end
            local began = UserInputService.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.Touch then
                    local marker = getMarker(input)
                    marker.Position = UDim2.fromOffset(input.Position.X, input.Position.Y)
                end
            end)
            local changed = UserInputService.InputChanged:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.Touch and markers[input] then
                    markers[input].Position = UDim2.fromOffset(input.Position.X, input.Position.Y)
                end
            end)
            local ended = UserInputService.InputEnded:Connect(function(input)
                local marker = markers[input]
                if marker then
                    marker:Destroy()
                    markers[input] = nil
                end
            end)
            return function()
                began:Disconnect()
                changed:Disconnect()
                ended:Disconnect()
                gui:Destroy()
            end
        end,
    })
end

return ShowTouches
