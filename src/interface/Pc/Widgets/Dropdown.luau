local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local function importPcModule(name: string)
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or {}
    local Import = genv.Import
    if Import then
        local module = Import("interface/Pc/" .. name)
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

local function importWidget(name: string)
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or {}
    local Import = genv.Import
    if Import then
        local module = Import("interface/Pc/Widgets/" .. name)
        if module ~= nil then
            return module
        end
    end
    local parent = script.Parent
    if parent.Name ~= "Widgets" then
        parent = parent:FindFirstChild("Widgets") or parent
    end
    return require(parent[name])
end

local Theme = nil
local Animate = nil

local function init()
    if not Theme then
        Theme = importPcModule("Theme")
    end
    if not Animate then
        Animate = importPcModule("Animate")
    end
end

local measureTextWidth = importWidget("Measure")
local _rowApis = setmetatable({}, { __mode = "k" })

local moduleGenv = (typeof(getgenv) == "function" and getgenv())
    or (typeof(_G) == "table" and _G)
    or {}
moduleGenv.GDH_DropdownRowApis = _rowApis

local _dropdowns = setmetatable({}, { __mode = "k" })
local _layers = setmetatable({}, { __mode = "k" })
local MAX_VISIBLE_ITEMS = 8

local function ensureLayer(box: TextButton): Frame?
    local host = box:FindFirstAncestorWhichIsA("ScreenGui")
    if host == nil and typeof(moduleGenv.GDH_PC_SCREEN_GUI) == "Instance" then
        local candidate = moduleGenv.GDH_PC_SCREEN_GUI
        if candidate:IsA("ScreenGui") and candidate:IsDescendantOf(game) then
            host = candidate
        end
    end
    if host == nil then
        return nil
    end
    local layer = _layers[host]
    if typeof(layer) == "Instance" and layer.Parent == host then
        return layer :: Frame
    end
    layer = Instance.new("Frame")
    layer.Name = "GDH_DropdownLayer"
    layer.BackgroundTransparency = 1
    layer.BorderSizePixel = 0
    layer.Size = UDim2.fromScale(1, 1)
    layer.Position = UDim2.fromOffset(0, 0)
    layer.ZIndex = 10000
    layer.ClipsDescendants = false
    layer.Active = false
    layer.Parent = host
    _layers[host] = layer
    return layer
end

export type DropdownConfig = {
    Label: string?,
    Options: { string },
    Default: number?,
    Width: number?,
    LayoutOrder: number?,
    Callback: ((number, string) -> ())?,
}

_dropdowns = _dropdowns or setmetatable({}, { __mode = "k" })

local function Dropdown(config: DropdownConfig): Frame
    init()

    local options = config.Options or {}
    local value = math.clamp(config.Default or 1, 1, math.max(1, #options))

    local row = Instance.new("Frame")
    row.Name = "Dropdown" .. (config.Label or "")
    row.BackgroundTransparency = 1
    row.BorderSizePixel = 0
    row.Size = UDim2.new(1, 0, 0, Theme.Layout.RowHeight)
    row.LayoutOrder = config.LayoutOrder or 0

    local boxH = Theme.Layout.ComboHeight
    local labelReserve = 0
    if config.Label and config.Label ~= "" then
        labelReserve = 4 + measureTextWidth(config.Label, Theme.Font.Small)
    end
    local box = Instance.new("TextButton")
    box.Name = "ValueBox"
    box.Text = ""
    box.AutoButtonColor = false

    box.BackgroundTransparency = 1
    box.BorderSizePixel = 0
    box.Position = UDim2.fromOffset(0, math.floor((Theme.Layout.RowHeight - boxH) / 2 + 0.5))

    box.Size = UDim2.new(1, -labelReserve, 0, boxH)
    box.Parent = row

    local background = Instance.new("Frame")
    background.Name = "Background"
    background.BackgroundColor3 = Theme.Colors.ComboBG
    background.BackgroundTransparency = 0
    background.BorderSizePixel = 0
    background.Size = UDim2.fromScale(1, 1)
    background.ZIndex = 1
    local backgroundCorner = Instance.new("UICorner")
    backgroundCorner.CornerRadius = UDim.new(0, Theme.Layout.DroplistCorner)
    backgroundCorner.Parent = background
    background.Parent = box

    local arrow = Instance.new("ImageLabel")
    arrow.Name = "Arrow"
    arrow.BackgroundTransparency = 1
    arrow.BorderSizePixel = 0

    arrow.AnchorPoint = Vector2.new(1, 0.5)
    arrow.Position = UDim2.new(1, -6, 0.5, 0)
    arrow.Size = UDim2.new(0, 11, 0, 11)
    arrow.Image = Theme.Colors.DroplistArrow
    arrow.ZIndex = 2
    arrow.Parent = background

   	local valueText = Instance.new("TextLabel")
	valueText.Name = "Value"
	valueText.BackgroundTransparency = 1
	valueText.BorderSizePixel = 0
	valueText.Position = UDim2.new(0, 4, 0, 0)
	valueText.Size = UDim2.new(1, -22, 1, 0)
	valueText.FontFace = Theme.GetFontFace()
	valueText.Text = options[value] or ""
	valueText.TextColor3 = Theme.Colors.TextPrimary
	valueText.TextSize = 16
	valueText.TextXAlignment = Enum.TextXAlignment.Left
	valueText.TextYAlignment = Enum.TextYAlignment.Center
	valueText.TextTruncate = Enum.TextTruncate.AtEnd
	valueText.ZIndex = 3
	valueText.Parent = box

    if config.Label and config.Label ~= "" then
        local label = Instance.new("TextLabel")
        label.Name = "Label"
        label.BackgroundTransparency = 1
        label.BorderSizePixel = 0
        label.AnchorPoint = Vector2.new(1, 0)
        label.Position = UDim2.new(1, 0, 0, 3)
        label.Size = UDim2.fromOffset(math.max(0, labelReserve - 4), 15)
        label.FontFace = Theme.GetFontFace()
        label.Text = config.Label
        label.TextColor3 = Theme.Colors.TextSecondary
        label.TextSize = Theme.Font.Small
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.Parent = row
    end

    local hovering = false
    local function setBoxFeedback(state: string)
        if state == "held" then
            background.BackgroundColor3 = Theme.Colors.ComboBGActive
        elseif state == "hover" then
            background.BackgroundColor3 = Theme.Colors.ComboBGHover
        else
            background.BackgroundColor3 = Theme.Colors.ComboBG
        end
    end

    local ITEM_H = Theme.Layout.ComboItemHeight

    local ITEM_GAP = 0
    local padY = Theme.Layout.DroplistPopupPadY
    local scrollable = #options > MAX_VISIBLE_ITEMS
    local popupH = padY * 2 + math.min(#options, MAX_VISIBLE_ITEMS) * ITEM_H
    local canvasH = padY * 2 + #options * ITEM_H
    local popup = Instance.new("ScrollingFrame")
    popup.Name = "ComboPopup"
    popup.BackgroundColor3 = Theme.Colors.DroplistBG
    popup.BackgroundTransparency = 0
    popup.BorderSizePixel = 0
    popup.CanvasSize = UDim2.new(0, 0, 0, canvasH)
    popup.AutomaticCanvasSize = Enum.AutomaticSize.None
    popup.ScrollingEnabled = scrollable
    popup.ScrollBarThickness = scrollable and 4 or 0
    popup.ScrollBarImageColor3 = Theme.Colors.DroplistStroke
    popup.ScrollBarImageTransparency = 0.2
    popup.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar

    popup.Position = UDim2.new(0, 0, 1, 0)
    popup.Size = UDim2.new(1, 0, 0, popupH)
    popup.Visible = false
    popup.ZIndex = 5
    popup.Parent = box

    local popupCorner = Instance.new("UICorner")
    popupCorner.CornerRadius = UDim.new(0, Theme.Layout.DroplistCorner)
    popupCorner.Parent = popup

    local popupStroke = Instance.new("UIStroke")
    popupStroke.Color = Theme.Colors.DroplistStroke
    popupStroke.Thickness = 1
    popupStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    popupStroke.Parent = popup
    local popupLayout = Instance.new("UIListLayout")
    popupLayout.Padding = UDim.new(0, ITEM_GAP)
    popupLayout.SortOrder = Enum.SortOrder.LayoutOrder
    popupLayout.Parent = popup

    local popupPad = Instance.new("UIPadding")
    popupPad.PaddingTop = UDim.new(0, padY)
    popupPad.PaddingBottom = UDim.new(0, padY)
    popupPad.Parent = popup

    local itemButtons: { TextButton } = {}
    local hoveredIdx, pressedIdx = {}, {}

    local function styleItem(i: number)
        local btn = itemButtons[i]
        if not btn then
            return
        end
        if i == value or pressedIdx[i] then
            btn.BackgroundColor3 = Theme.Colors.PopupSelected
            btn.BackgroundTransparency = 0
        elseif hoveredIdx[i] then
            btn.BackgroundColor3 = Theme.Colors.PopupRowHover
            btn.BackgroundTransparency = 0
        else
            btn.BackgroundTransparency = 1
        end
    end

    local function refreshItems()
        for i, btn in itemButtons do
            btn:SetAttribute("Index", i)
            styleItem(i)
        end
    end

    for i, optionText in options do
        local item = Instance.new("TextButton")
        item.Name = "Item" .. i
        item.Text = ""
        item.AutoButtonColor = false
        item.BackgroundTransparency = 1
        item.BackgroundColor3 = Theme.Colors.PopupRowHover
        item.BorderSizePixel = 0
        item.Size = UDim2.new(1, 0, 0, ITEM_H)
        item.LayoutOrder = i

        item.Parent = popup

        local itemText = Instance.new("TextLabel")
        itemText.Name = "Text"
        itemText.BackgroundTransparency = 1
        itemText.BorderSizePixel = 0
        itemText.Size = UDim2.new(1, -10, 1, 0)
        itemText.Position = UDim2.fromOffset(5, 0)
        itemText.FontFace = Theme.GetFontFace()
        itemText.Text = optionText
        itemText.TextColor3 = Theme.Colors.TextPrimary
        itemText.TextSize = 14
        itemText.TextXAlignment = Enum.TextXAlignment.Left
        itemText.TextYAlignment = Enum.TextYAlignment.Center
        itemText.TextTruncate = Enum.TextTruncate.AtEnd
        itemText.Parent = item

        item.MouseEnter:Connect(function()
            hoveredIdx[i] = true
            styleItem(i)
        end)
        item.MouseLeave:Connect(function()
            hoveredIdx[i] = nil
            pressedIdx[i] = nil
            styleItem(i)
        end)
        item.MouseButton1Down:Connect(function()
            pressedIdx[i] = true
            styleItem(i)
        end)
        item.MouseButton1Up:Connect(function()
            pressedIdx[i] = nil
            styleItem(i)
        end)

        table.insert(itemButtons, item)
    end

    local open = false
    local outsideConn: RBXScriptConnection? = nil
    local escConn: RBXScriptConnection? = nil
    local rowBaseZ = 1
    local lastInsideInput: InputObject? = nil

    box.InputBegan:Connect(function(input: InputObject)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            lastInsideInput = input
        end
    end)
    popup.InputBegan:Connect(function(input: InputObject)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            lastInsideInput = input
        end
    end)
    for _, btn in itemButtons do
        btn.InputBegan:Connect(function(input: InputObject)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                lastInsideInput = input
            end
        end)
    end

    local function closePopup(_instant: boolean?)
        if not open then
            return
        end
        open = false
        if outsideConn then
            outsideConn:Disconnect()
            outsideConn = nil
        end
        if escConn then
            escConn:Disconnect()
            escConn = nil
        end
        popup.Visible = false
        row.ZIndex = rowBaseZ
    end

    local function openPopup()
        if open then
            return
        end

        for otherBox, otherApi in _dropdowns do
            if otherBox ~= box then
                (otherApi :: { Close: () -> () }).Close()
            end
        end
        open = true
        refreshItems()

        local layer = ensureLayer(box)
        if layer then
            popup.Parent = layer
            popup.ZIndex = 10001
        else
            popup.Parent = box
            popup.ZIndex = 5
        end

        local camera = workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize or Vector2.new(1920, 1080)
        local screenBottom = math.max(1, viewport.Y)
        local screenRight = math.max(1, viewport.X)
        local boxTop = box.AbsolutePosition.Y
        local boxBot = boxTop + box.AbsoluteSize.Y
        local popupWidth = box.AbsoluteSize.X

        if layer then
            local layerPos = layer.AbsolutePosition
            local layerSize = layer.AbsoluteSize
            local maxBottom = if layerSize.Y > 0 then (layerPos.Y + layerSize.Y) else screenBottom
            local maxRight = if layerSize.X > 0 then (layerPos.X + layerSize.X) else screenRight
            local minTop = layerPos.Y
            local minLeft = layerPos.X
            local belowFits = boxBot + 2 + popupH <= maxBottom
            local aboveFits = boxTop - 2 - popupH >= minTop
            local popupY
            if belowFits then
                popupY = boxBot + 2
            elseif aboveFits then
                popupY = boxTop - 2 - popupH
            else
                popupY = math.clamp(boxBot + 2, minTop, math.max(minTop, maxBottom - popupH))
            end
            local popupX = math.clamp(box.AbsolutePosition.X, minLeft, math.max(minLeft, maxRight - popupWidth))
            popup.Position = UDim2.fromOffset(popupX - layerPos.X, popupY - layerPos.Y)
            popup.Size = UDim2.fromOffset(popupWidth, popupH)
        else
            local clipTop, clipBottom = nil, nil
            local anc = box.Parent
            while anc ~= nil do
                local clips = false
                if anc:IsA("GuiObject") then
                    clips = anc.ClipsDescendants or anc:IsA("ScrollingFrame")
                end
                if clips then
                    local top = anc.AbsolutePosition.Y
                    local bottom = top + anc.AbsoluteSize.Y
                    if clipBottom == nil or bottom < clipBottom then
                        clipBottom = bottom
                    end
                    if clipTop == nil or top > clipTop then
                        clipTop = top
                    end
                end
                anc = anc.Parent
            end
            local belowFits = clipBottom == nil or (boxBot + 2 + popupH <= clipBottom)
            local aboveFits = clipTop == nil or (clipTop + 2 <= boxTop - popupH)
            if not belowFits and aboveFits then
                popup.Position = UDim2.new(0, 0, 0, -popupH)
            else
                popup.Position = UDim2.new(0, 0, 1, 0)
            end
            popup.Size = UDim2.new(1, 0, 0, popupH)
        end

        rowBaseZ = row.ZIndex
        row.ZIndex = 10

        popup.Visible = true

        outsideConn = UserInputService.InputBegan:Connect(function(input: InputObject)
            local isMain = input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch
            if not isMain then
                return
            end
            task.defer(function()
                if not open then
                    return
                end

                local pt = input.Position
                local margin = 6
                local function inside(obj: GuiObject?): boolean
                    if obj == nil then
                        return false
                    end
                    local p, s = obj.AbsolutePosition, obj.AbsoluteSize
                    return pt.X >= p.X - margin and pt.X <= p.X + s.X + margin
                        and pt.Y >= p.Y - margin and pt.Y <= p.Y + s.Y + margin
                end
                if inside(box) or inside(popup) then
                    return
                end
                closePopup()
            end)
        end)

        escConn = UserInputService.InputBegan:Connect(function(input: InputObject)
            if input.KeyCode == Enum.KeyCode.Escape then
                closePopup()
            end
        end)
    end

    local function setValue(i: number, fire: boolean)
        value = math.clamp(i, 1, math.max(1, #options))
        valueText.Text = options[value] or ""
        row:SetAttribute("Value", value)
        row:SetAttribute("ValueText", options[value] or "")
        refreshItems()
        if fire and config.Callback then
            config.Callback(value, options[value] or "")
        end
    end

    local api = { Close = closePopup }
    function api.SetValue(i: number)
        setValue(i, true)
    end
    function api.GetValue(): number
        return value
    end

    local function togglePopup()
        if open then
            closePopup()
        else
            openPopup()
        end
    end

    box.Activated:Connect(togglePopup)

    box.MouseEnter:Connect(function()
        hovering = true
        setBoxFeedback("hover")
    end)
    box.MouseLeave:Connect(function()
        hovering = false
        setBoxFeedback("idle")
    end)
    box.MouseButton1Down:Connect(function()
        setBoxFeedback("held")
    end)
    box.MouseButton1Up:Connect(function()
        setBoxFeedback(if hovering then "hover" else "idle")
    end)

    for i, item in itemButtons do
        item.Activated:Connect(function()
            setValue(i, true)
            closePopup()
        end)
    end

    row.Destroying:Connect(function()
        closePopup(true)
        _dropdowns[box] = nil
        pcall(function()
            popup:Destroy()
        end)
    end)
    _dropdowns[box] = api

    row:SetAttribute("Value", value)
    row:SetAttribute("ValueText", options[value] or "")
    row:SetAttribute("WidgetType", "Dropdown")
    _rowApis[row] = api
    return row
end

local function CloseAllDropdowns()

    if not _dropdowns then
        return
    end
    for _, api in _dropdowns do
        if api ~= nil then
            pcall(function()
                (api :: { Close: (boolean?) -> () }).Close(true)
            end)
        end
    end
end

return {
    Dropdown = Dropdown,
    CloseAllDropdowns = CloseAllDropdowns,
}
