local function importMobileModule(name: string)
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or {}
    local Import = genv.Import
    if Import then
        local module = Import("interface/Mobile/" .. name)
        if module ~= nil then
            return module
        end
    end
    local parent = script.Parent
    if parent.Name == "Widgets" then
        parent = parent.Parent
    end
    return require(parent[name])
end

local genv = (typeof(getgenv) == "function" and getgenv())
    or (typeof(_G) == "table" and _G)
    or {}

local Theme = nil
local FitText = nil
local Animate = nil
local PressFlow = nil

local function init()
    if not Theme then
        Theme = importMobileModule("Theme")
    end
    if not FitText then
        FitText = importMobileModule("FitText")
    end
    if not Animate then
        Animate = importMobileModule("Animate")
    end
    if not PressFlow then
        PressFlow = importMobileModule("PressFlow")
    end
end

export type DropdownConfig = {
    Parent: Instance,
    Row: any?,
    Options: any?,
    Overlay: any?,
    Fit: any?,
}

local function DropdownCell(config: DropdownConfig): Frame
    init()

    local layout = Theme.Layout
    local colors = Theme.Colors
    local assets = Theme.GetAssets()
    local arrowAsset = assets.Arrow or ""

    local options: { string } = {}
    if typeof(config.Options) == "table" then
        for _, option in config.Options :: { any } do
            table.insert(options, tostring(option))
        end
    end

    local pcApi = nil
    local apis = genv.GDH_DropdownRowApis
    if typeof(apis) == "table" and typeof(config.Row) == "Instance" then
        local api = apis[config.Row :: Instance]
        if typeof(api) == "table" then
            pcApi = api
        end
    end

    local value = 1
    if typeof(pcApi) == "table" and typeof(pcApi.GetValue) == "function" then
        local ok, current = pcall(pcApi.GetValue)
        if ok and typeof(current) == "number" then
            value = current
        end
    end
    if (value < 1 or value > #options) and typeof(config.Row) == "Instance" then
        local attr = (config.Row :: Instance):GetAttribute("Value")
        if typeof(attr) == "number" then
            value = attr
        end
    end
    value = math.clamp(value, 1, math.max(1, #options))

    local row = Instance.new("Frame")
    row.Name = "Dropdown"
    row.BackgroundTransparency = 1
    row.BorderSizePixel = 0
    row.Size = UDim2.new(1, 0, 0, layout.RowH)
    row.Parent = config.Parent

    local valueText = Instance.new("TextLabel")
    valueText.Name = "Value"
    valueText.BackgroundTransparency = 1
    valueText.BorderSizePixel = 0
    valueText.AnchorPoint = Vector2.new(0.5, 0.5)
    valueText.Position = UDim2.fromScale(0.5, 0.5)
    valueText.Size = UDim2.new(0.46, 0, 1, 0)
    valueText.FontFace = Theme.GetFace()
    valueText.TextSize = layout.LabelSize
    valueText.TextColor3 = colors.TextPrimary
    valueText.TextTruncate = Enum.TextTruncate.AtEnd
    valueText.TextXAlignment = Enum.TextXAlignment.Center
    valueText.TextYAlignment = Enum.TextYAlignment.Center
    valueText.Parent = row
    FitText.fit(valueText, {
        Base = layout.LabelSize,
        Min = layout.LabelMinSize,
    })

    local function setValue(i: number, fire: boolean)
        if #options == 0 then
            valueText.Text = ""
            return
        end
        value = math.clamp(i, 1, #options)
        valueText.Text = options[value] or ""
        if fire and typeof(pcApi) == "table" and typeof(pcApi.SetValue) == "function" then
            pcall(pcApi.SetValue, value)
        end
    end

    local function makeArrow(name: string, xScale: number, rotation: number, onActivate: () -> ()): ImageButton
        local btn = Instance.new("ImageButton")
        btn.Name = name
        btn.BackgroundTransparency = 1
        btn.BorderSizePixel = 0
        btn.AutoButtonColor = false
        btn.AnchorPoint = Vector2.new(0.5, 0.5)
        btn.Position = UDim2.new(xScale, 0, 0.5, 0)
        btn.Size = UDim2.fromOffset(44, 44)
        btn.Image = arrowAsset
        btn.ScaleType = Enum.ScaleType.Fit
        btn.Rotation = rotation
        btn.Parent = row

        local feedback = Animate.HoldFeedback(btn, btn, {
            Grow = 1.15,
            GrowTime = 0.15,
            ReleaseTime = 0.6,
            ReleaseStyle = Enum.EasingStyle.Elastic,
        })

        local target = {
            Node = btn,
            Activate = onActivate,
            PressIn = feedback.Press,
            PressOut = feedback.Reverse,
            Release = feedback.Release,
        }
        PressFlow.Register(target)

        btn.InputBegan:Connect(function(input: InputObject)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch
            then
                PressFlow.Begin(target, input)
            end
        end)

        btn.Activated:Connect(onActivate)

        return btn
    end

    makeArrow("LeftArrow", 0.22, 0, function()
        if #options <= 1 then
            return
        end
        local nextIndex = if value <= 1 then #options else value - 1
        setValue(nextIndex, true)
    end)

    makeArrow("RightArrow", 0.78, 180, function()
        if #options <= 1 then
            return
        end
        local nextIndex = if value >= #options then 1 else value + 1
        setValue(nextIndex, true)
    end)

    local attrConn: RBXScriptConnection? = nil
    local visConn: RBXScriptConnection? = nil
    local function syncVisible()
        if typeof(config.Row) ~= "Instance" then
            return
        end
        local pcRow = config.Row :: GuiObject
        local isVisible = pcRow.Visible
        row.Visible = isVisible
        if typeof(config.Parent) == "Instance" and config.Parent:IsA("GuiObject") then
            (config.Parent :: GuiObject).Visible = isVisible
        end
    end

    if typeof(config.Row) == "Instance" then
        local pcRow = config.Row :: GuiObject
        attrConn = pcRow:GetAttributeChangedSignal("Value"):Connect(function()
            local attr = pcRow:GetAttribute("Value")
            if typeof(attr) == "number" and attr ~= value then
                setValue(attr, false)
            end
        end)
        visConn = pcRow:GetPropertyChangedSignal("Visible"):Connect(syncVisible)
        syncVisible()
    end

    row.Destroying:Connect(function()
        if attrConn ~= nil then
            pcall(function()
                attrConn:Disconnect()
            end)
            attrConn = nil
        end
        if visConn ~= nil then
            pcall(function()
                visConn:Disconnect()
            end)
            visConn = nil
        end
    end)

    valueText.Text = options[value] or ""

    return row
end

return DropdownCell
