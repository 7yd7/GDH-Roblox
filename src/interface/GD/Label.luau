--!strict

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local genv = (typeof(getgenv) == "function" and getgenv())
    or (typeof(_G) == "table" and _G)
    or {}

local Import = genv.Import
if not Import then return {} end

local Label = {}

export type LabelConfig = {
    Name: string?,
    Parent: Instance?,
    Text: string?,
    TextProvider: (() -> string)?,
    Position: string | UDim2?,
    Corner: string?,
    Padding: number?,
    TextSize: number?,
    Color: Color3?,
    Transparency: number?,
    StrokeColor: Color3?,
    StrokeTransparency: number?,
    StrokeThickness: number?,
    Visible: boolean?,
    UpdateRate: number?,
    DisplayOrder: number?,
}

local corners = {
    ["Top Left"] = { Vector2.new(0, 0), UDim2.new(0, 0, 0, 0), Enum.TextXAlignment.Left, Enum.TextYAlignment.Top },
    ["Top Center"] = { Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 0), Enum.TextXAlignment.Center, Enum.TextYAlignment.Top },
    ["Top Right"] = { Vector2.new(1, 0), UDim2.new(1, 0, 0, 0), Enum.TextXAlignment.Right, Enum.TextYAlignment.Top },
    ["Center Left"] = { Vector2.new(0, 0.5), UDim2.new(0, 0, 0.5, 0), Enum.TextXAlignment.Left, Enum.TextYAlignment.Center },
    ["Center Center"] = { Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, 0), Enum.TextXAlignment.Center, Enum.TextYAlignment.Center },
    ["Center Right"] = { Vector2.new(1, 0.5), UDim2.new(1, 0, 0.5, 0), Enum.TextXAlignment.Right, Enum.TextYAlignment.Center },
    ["Bottom Left"] = { Vector2.new(0, 1), UDim2.new(0, 0, 1, 0), Enum.TextXAlignment.Left, Enum.TextYAlignment.Bottom },
    ["Bottom Center"] = { Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, 0), Enum.TextXAlignment.Center, Enum.TextYAlignment.Bottom },
    ["Bottom Right"] = { Vector2.new(1, 1), UDim2.new(1, 0, 1, 0), Enum.TextXAlignment.Right, Enum.TextYAlignment.Bottom },
}

local function getHost(config: LabelConfig): Instance?
    if config.Parent and config.Parent.Parent then return config.Parent end
    if typeof(genv.GDH_GUI_FOLDER) == "Instance" and genv.GDH_GUI_FOLDER.Parent then
        return genv.GDH_GUI_FOLDER
    end
    if typeof(genv.GDH_PC_SCREEN_GUI) == "Instance" and genv.GDH_PC_SCREEN_GUI.Parent then
        return genv.GDH_PC_SCREEN_GUI
    end
    local player = Players.LocalPlayer
    return player and player:FindFirstChildOfClass("PlayerGui")
end

local function numberValue(value: any, fallback: number): number
    if typeof(value) == "number" then return value end
    if typeof(value) == "string" then
        local parsed = tonumber(value)
        if parsed then return parsed end
    end
    return fallback
end

local function getFont(): Font
    local fallback = Font.fromEnum(Enum.Font.GothamBlack)
    if typeof(Import.Font) ~= "function" then return fallback end
    local ok, face = pcall(Import.Font, "Assets/GD/PUSAB___.otf", "Pusab")
    return if ok and face ~= nil then face else fallback
end

local function getCorner(name: string?): string
    return if name and corners[name] then name else "Top Left"
end

local function applyCorner(textLabel: TextLabel, name: string, _padding: number, _offset: Vector2?)
    local info = corners[getCorner(name)]
    textLabel.TextXAlignment = info[3]
    textLabel.TextYAlignment = info[4]
end

local function getStack(root: Frame, name: string, padding: number): Frame
    local stackName = "GDHStack_" .. name:gsub("%s", "_")
    local stack = root:FindFirstChild(stackName)
    if not stack or not stack:IsA("Frame") then
        stack = Instance.new("Frame")
        stack.Name = stackName
        stack.BackgroundTransparency = 1
        stack.BorderSizePixel = 0
        stack.ClipsDescendants = false
        stack.Size = UDim2.new(1, -padding * 2, 0, 0)
        stack.AutomaticSize = Enum.AutomaticSize.Y
        stack.Parent = root
        local list = Instance.new("UIListLayout")
        list.Name = "Layout"
        list.FillDirection = Enum.FillDirection.Vertical
        list.SortOrder = Enum.SortOrder.LayoutOrder
        list.Parent = stack
    end
    local isCenter = name:sub(1, 6) == "Center"
    local isBottom = name:find("Bottom") ~= nil
    local list = stack:FindFirstChild("Layout")
    stack.AnchorPoint = Vector2.new(0, if isCenter then 0.5 elseif isBottom then 1 else 0)
    stack.Position = UDim2.new(0, padding, if isCenter then 0.5 elseif isBottom then 1 else 0, if isBottom then -padding else padding)
    stack.Size = UDim2.new(1, -padding * 2, 0, 0)
    if list and list:IsA("UIListLayout") then
        list.Padding = UDim.new(0, padding)
        list.HorizontalAlignment = if name:find("Right") then Enum.HorizontalAlignment.Right elseif name:sub(-6) == "Center" then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left
    end
    return stack
end

function Label.Create(config: LabelConfig?): any
    local cfg = if typeof(config) == "table" then config else {}
    local host = getHost(cfg)
    if not host then return nil end

    local screen: ScreenGui
    local root: Frame
    if host:IsA("ScreenGui") then
        screen = host
        root = host:FindFirstChild("GDHLabelsRoot") :: Frame
        if not root then
            root = Instance.new("Frame")
            root.Name = "GDHLabelsRoot"
            root.BackgroundTransparency = 1
            root.Size = UDim2.fromScale(1, 1)
            root.Parent = host
        end
    else
        screen = host:FindFirstChild("GDH Labels") :: ScreenGui
        if not screen then
            screen = Instance.new("ScreenGui")
            screen.Name = "GDH Labels"
            screen.ResetOnSpawn = false
            screen.IgnoreGuiInset = true
            screen.DisplayOrder = numberValue(cfg.DisplayOrder, 150)
            screen:SetAttribute("GDHUI", true)
            screen.Parent = host
        end
        root = screen:FindFirstChild("GDHLabelsRoot") :: Frame
        if not root then
            root = Instance.new("Frame")
            root.Name = "GDHLabelsRoot"
            root.BackgroundTransparency = 1
            root.Size = UDim2.fromScale(1, 1)
            root.Parent = screen
        end
    end

    local textLabel = Instance.new("TextLabel")
    textLabel.Name = cfg.Name or "Label"
    textLabel.BackgroundTransparency = 1
    textLabel.BorderSizePixel = 0
    textLabel.AutomaticSize = Enum.AutomaticSize.XY
    textLabel.Size = UDim2.fromOffset(0, 0)
    textLabel.FontFace = getFont()
    textLabel.Text = cfg.Text or ""
    textLabel.TextSize = numberValue(cfg.TextSize, 24)
    textLabel.LineHeight = 1.25
    textLabel.TextColor3 = cfg.Color or Color3.new(1, 1, 1)
    textLabel.TextTransparency = math.clamp(numberValue(cfg.Transparency, 0.15), 0, 1)
    textLabel.TextWrapped = false
    textLabel.Visible = cfg.Visible ~= false
    textLabel.ZIndex = 2
    textLabel.Parent = root

    local stroke = Instance.new("UIStroke")
    stroke.Name = "Outline"
    stroke.Color = cfg.StrokeColor or Color3.new(0, 0, 0)
    stroke.Transparency = math.clamp(numberValue(cfg.StrokeTransparency, 0), 0, 1)
    stroke.Thickness = numberValue(cfg.StrokeThickness, 2)
    stroke.Parent = textLabel

    local cornerName = getCorner(if typeof(cfg.Position) == "string" then cfg.Position else cfg.Corner)
    local padding = numberValue(cfg.Padding, 12)
    local offset = if typeof(cfg.Offset) == "Vector2" then cfg.Offset else Vector2.zero
    if typeof(cfg.Position) == "UDim2" then
        textLabel.AnchorPoint = Vector2.new(0.5, 0.5)
        textLabel.Position = cfg.Position
        textLabel.TextXAlignment = Enum.TextXAlignment.Center
        textLabel.TextYAlignment = Enum.TextYAlignment.Center
    else
        applyCorner(textLabel, cornerName, padding, offset)
        textLabel.AnchorPoint = Vector2.zero
        textLabel.Position = UDim2.fromOffset(0, 0)
        textLabel.Parent = getStack(root, cornerName, padding)
    end

    local provider = cfg.TextProvider
    local updateRate = math.max(numberValue(cfg.UpdateRate, 0.05), 0.016)
    local elapsed = updateRate
    local connection: RBXScriptConnection? = nil
    local controller = {}

    function controller:SetText(value: string)
        textLabel.Text = tostring(value)
    end
    function controller:GetText(): string
        return textLabel.Text
    end
    function controller:SetPosition(value: string | UDim2, newPadding: number?)
        if typeof(value) == "UDim2" then
            textLabel.AnchorPoint = Vector2.new(0.5, 0.5)
            textLabel.Position = value
        else
            cornerName = getCorner(value)
            padding = numberValue(newPadding, padding)
            applyCorner(textLabel, cornerName, padding, offset)
            textLabel.AnchorPoint = Vector2.zero
            textLabel.Position = UDim2.fromOffset(0, 0)
            textLabel.Parent = getStack(root, cornerName, padding)
        end
    end
    function controller:SetOffset(value: Vector2)
        offset = value
    end
    function controller:SetSpacing(value: number)
        if typeof(cfg.Position) == "UDim2" then return end
        local stack = getStack(root, cornerName, padding)
        local list = stack:FindFirstChild("Layout")
        if list and list:IsA("UIListLayout") then
            list.Padding = UDim.new(0, math.max(0, numberValue(value, 0)))
        end
    end
    function controller:SetVisible(value: boolean)
        textLabel.Visible = value
    end
    function controller:SetOrder(value: number)
        textLabel.LayoutOrder = math.floor(numberValue(value, 0))
    end
    function controller:SetSpacerHeight(px: number)
        textLabel.AutomaticSize = Enum.AutomaticSize.None
        textLabel.Text = ""
        textLabel.Size = UDim2.fromOffset(1, math.max(0, math.floor(numberValue(px, 0) + 0.5)))
        stroke.Enabled = false
    end
    function controller:SetTextSize(value: number)
        textLabel.AutomaticSize = Enum.AutomaticSize.XY
        textLabel.Size = UDim2.fromOffset(0, 0)
        stroke.Enabled = true
        textLabel.TextSize = math.max(numberValue(value, 24), 1)
    end
    function controller:SetColor(value: Color3)
        textLabel.TextColor3 = value
    end
    function controller:SetTransparency(value: number)
        textLabel.TextTransparency = math.clamp(numberValue(value, 0), 0, 1)
    end
    function controller:SetStrokeColor(value: Color3)
        stroke.Color = value
    end
    function controller:SetStrokeTransparency(value: number)
        stroke.Transparency = math.clamp(numberValue(value, 0), 0, 1)
    end
    function controller:SetStrokeThickness(value: number)
        stroke.Thickness = math.max(numberValue(value, 2), 0)
    end
    function controller:SetStrokeVisible(value: boolean)
        stroke.Enabled = value == true
    end
    function controller:GetStrokeColor(): Color3
        return stroke.Color
    end
    function controller:GetStrokeTransparency(): number
        return stroke.Transparency
    end
    function controller:GetStrokeThickness(): number
        return stroke.Thickness
    end
    function controller:Destroy()
        if connection then connection:Disconnect() end
        if textLabel then textLabel:Destroy() end
        if root and #root:GetChildren() == 0 and root ~= host then
            root:Destroy()
        end
    end
    controller.Label = textLabel
    controller.Outline = stroke
    controller.Screen = screen

    if provider then
        connection = RunService.RenderStepped:Connect(function(dt)
            if not textLabel.Parent then
                if connection then connection:Disconnect() end
                return
            end
            elapsed += dt
            if elapsed >= updateRate then
                elapsed = 0
                local ok, value = pcall(provider)
                if ok and typeof(value) == "string" then textLabel.Text = value end
            end
        end)
    end

    return controller
end

Label.New = Label.Create
Label.Positions = corners

return Label
