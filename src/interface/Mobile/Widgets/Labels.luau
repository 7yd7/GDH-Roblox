local UserInputService = game:GetService("UserInputService")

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
local Animate = nil
local PressFlow = nil
local FitText = nil

local function init()
    if not Theme then
        Theme = importMobileModule("Theme")
    end
    if not Animate then
        Animate = importMobileModule("Animate")
    end
    if not PressFlow then
        PressFlow = importMobileModule("PressFlow")
    end
    if not FitText then
        FitText = importMobileModule("FitText")
    end
end

local activeClose: any? = nil

export type LabelsTabConfig = {
    List: Instance,
    Overlay: any?,
    Root: Instance?,
    Fit: any?,
    Notify: any?,
    Refresh: (() -> ())?,
}

local function LabelsTab(config: LabelsTabConfig)
    init()

    local layout = Theme.Layout
    local colors = Theme.Colors
    local list = config.List
    if typeof(list) ~= "Instance" then
        return
    end

    local api = genv.GDH_Labels
    if typeof(api) ~= "table" then
        local empty = Instance.new("TextLabel")
        empty.BackgroundTransparency = 1
        empty.Size = UDim2.fromOffset(layout.ListW, 40)
        empty.FontFace = Theme.GetFace()
        empty.Text = "Labels unavailable"
        empty.TextColor3 = colors.TextPrimary
        empty.TextSize = layout.EmptySize
        empty.Parent = list
        return
    end

    local assets = Theme.GetAssets()
    local rowOrder = 0

    local function nextOrder(): number
        rowOrder += 1
        return rowOrder
    end

    local function makeFullRow(height: number?): Frame
        local frame = Instance.new("Frame")
        frame.Name = "LabelsRow" .. nextOrder()
        frame.BackgroundTransparency = 1
        frame.BorderSizePixel = 0
        frame.Size = UDim2.new(1, 0, 0, height or layout.RowH)
        frame.LayoutOrder = rowOrder
        frame.Parent = list
        return frame
    end

    local function bindPillFeedback(btn: GuiObject, targetNode: GuiObject?, onClick: () -> ())
        local node = targetNode or btn
        local feedback = Animate.HoldFeedback(btn, node, {
            Grow = 1.08,
            GrowTime = 0.14,
            ReleaseTime = 0.5,
            ReleaseStyle = Enum.EasingStyle.Elastic,
        })
        local target = {
            Node = btn,
            Activate = onClick,
            PressIn = feedback.Press,
            PressOut = feedback.Reverse,
            Release = feedback.Release,
        }
        PressFlow.Register(target)

        local pressStart: Vector3? = nil
        local pressTime = 0
        btn.InputBegan:Connect(function(input: InputObject)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch
            then
                pressStart = input.Position
                pressTime = os.clock()
                PressFlow.Begin(target, input)
            end
        end)
        btn.InputEnded:Connect(function(input: InputObject)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch
            then
                if pressStart ~= nil then
                    local dist = (input.Position - pressStart).Magnitude
                    local elapsed = os.clock() - pressTime
                    pressStart = nil
                    if dist <= 14 and elapsed <= 0.45 then
                        onClick()
                    end
                end
            end
        end)
    end

    local function makePillButton(parent: Instance, text: string, w: number, h: number, onClick: () -> (), filled: boolean?): TextButton
        local btn = Instance.new("TextButton")
        btn.Name = text
        btn.AutoButtonColor = false
        btn.BackgroundColor3 = if filled then colors.SwitchTrackOn else colors.InputBG
        btn.BorderSizePixel = 0
        btn.Size = UDim2.fromOffset(w, h)
        btn.FontFace = Theme.GetFace()
        btn.Text = text
        btn.TextColor3 = if filled then colors.MenuBG else colors.TextPrimary
        btn.TextSize = math.floor(layout.LabelSize * 0.85 + 0.5)
        btn.ZIndex = (if parent:IsA("GuiObject") then parent.ZIndex else 1) + 1
        btn.Parent = parent

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(1, 0)
        corner.Parent = btn

        local stroke = Instance.new("UIStroke")
        stroke.Color = colors.MenuStroke
        stroke.Thickness = 1.5
        stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        stroke.Parent = btn

        bindPillFeedback(btn, btn, onClick)
        return btn
    end

    local function makeToggle(parent: Instance, initial: boolean, onToggle: (boolean) -> ()): (GuiObject, (boolean) -> ())
        local state = initial == true
        local switchNode: GuiObject
        local applyState: (boolean) -> ()

        if assets.TogglerOn ~= nil and assets.TogglerOff ~= nil then
            local img = Instance.new("ImageButton")
            img.Name = "Switch"
            img.AutoButtonColor = false
            img.BackgroundTransparency = 1
            img.BorderSizePixel = 0
            img.Size = UDim2.fromOffset(layout.SwitchW, layout.SwitchH)
            img.Parent = parent
            switchNode = img
            applyState = function(on: boolean)
                img.Image = if on then assets.TogglerOn :: string else assets.TogglerOff :: string
            end
        else
            local track = Instance.new("TextButton")
            track.Name = "Switch"
            track.Text = ""
            track.AutoButtonColor = false
            track.BackgroundColor3 = colors.SwitchTrackOff
            track.BorderSizePixel = 0
            track.Size = UDim2.fromOffset(layout.SwitchW, layout.SwitchH)
            local trackCorner = Instance.new("UICorner")
            trackCorner.CornerRadius = UDim.new(1, 0)
            trackCorner.Parent = track
            local inset = 3
            local knob = Instance.new("Frame")
            knob.Name = "Knob"
            knob.BackgroundColor3 = colors.SwitchKnobOff
            knob.BorderSizePixel = 0
            knob.Position = UDim2.fromOffset(inset, inset)
            knob.Size = UDim2.fromOffset(layout.SwitchH - inset * 2, layout.SwitchH - inset * 2)
            local knobCorner = Instance.new("UICorner")
            knobCorner.CornerRadius = UDim.new(1, 0)
            knobCorner.Parent = knob
            knob.Parent = track
            track.Parent = parent
            switchNode = track
            applyState = function(on: boolean)
                local targetX = if on then layout.SwitchW - layout.SwitchH + inset else inset
                Animate.Tween(track, 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, {
                    BackgroundColor3 = if on then colors.SwitchTrackOn else colors.SwitchTrackOff,
                })
                Animate.Tween(knob, 0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out, {
                    Position = UDim2.fromOffset(targetX, inset),
                    BackgroundColor3 = if on then colors.SwitchKnobOn else colors.SwitchKnobOff,
                })
            end
        end

        applyState(state)
        bindPillFeedback(switchNode, switchNode, function()
            state = not state
            applyState(state)
            onToggle(state)
        end)
        return switchNode, function(v: boolean)
            state = v == true
            applyState(state)
        end
    end

    local function makeNumberBox(parent: Instance, initial: number, precision: number, minV: number, maxV: number, w: number, h: number, onCommit: (number) -> ()): TextBox
        local box = Instance.new("TextBox")
        box.Name = "NumBox"
        box.BackgroundColor3 = colors.InputBG
        box.BorderSizePixel = 0
        box.Size = UDim2.fromOffset(w, h)
        box.ClearTextOnFocus = false
        box.FontFace = Theme.GetFace()
        box.Text = string.format("%." .. tostring(precision) .. "f", initial)
        box.TextColor3 = colors.TextPrimary
        box.TextSize = math.floor(layout.LabelSize * 0.85 + 0.5)
        box.TextXAlignment = Enum.TextXAlignment.Center
        box.Parent = parent

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 10)
        corner.Parent = box

        box.FocusLost:Connect(function()
            local n = tonumber(box.Text)
            if n == nil then
                box.Text = string.format("%." .. tostring(precision) .. "f", initial)
                return
            end
            n = math.clamp(n, minV, maxV)
            initial = n
            box.Text = string.format("%." .. tostring(precision) .. "f", n)
            onCommit(n)
        end)
        return box
    end

    local function makeArrowButton(parent: Instance, rotation: number, sizePx: number, onClick: () -> ()): GuiObject
        if typeof(assets.Arrow) == "string" and (assets.Arrow :: string) ~= "" then
            local img = Instance.new("ImageButton")
            img.Name = "Arrow"
            img.AutoButtonColor = false
            img.BackgroundTransparency = 1
            img.BorderSizePixel = 0
            img.Size = UDim2.fromOffset(sizePx, sizePx)
            img.Image = assets.Arrow :: string
            img.ScaleType = Enum.ScaleType.Fit
            img.Rotation = rotation
            img.Parent = parent
            bindPillFeedback(img, img, onClick)
            return img
        end
        local txt = Instance.new("TextButton")
        txt.Name = "Arrow"
        txt.AutoButtonColor = false
        txt.BackgroundTransparency = 1
        txt.BorderSizePixel = 0
        txt.Size = UDim2.fromOffset(sizePx, sizePx)
        txt.FontFace = Theme.GetFace()
        txt.Text = if rotation == 180 then ">" elseif rotation == 90 then "^" elseif rotation == -90 then "v" else "<"
        txt.TextColor3 = colors.SwitchTrackOn
        txt.TextSize = layout.LabelSize
        txt.Parent = parent
        bindPillFeedback(txt, txt, onClick)
        return txt
    end

    local function openAnimatedPopup(titleText: string, popW: number, popH: number)
        if typeof(activeClose) == "function" then
            pcall(activeClose)
            activeClose = nil
        end
        local previousClose = genv.GDH_MOBILE_POPUP_CLOSE
        if typeof(previousClose) == "function" then
            pcall(previousClose :: any)
        end

        local host: Instance = list
        if typeof(config.Root) == "Instance" then
            host = config.Root :: Instance
        elseif typeof(config.Overlay) == "Instance" then
            host = config.Overlay :: Instance
        end

        local container = Instance.new("Frame")
        container.Name = "GDHMobileLabelsPopup"
        container.Active = true
        container.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
        container.BackgroundTransparency = 0.45
        container.BorderSizePixel = 0
        container.Position = UDim2.fromScale(0, 0)
        container.Size = UDim2.fromScale(1, 1)
        container.ZIndex = 60
        container.Parent = host

        PressFlow.Register({
            Node = container,
        })

        local panel = Instance.new("Frame")
        panel.Name = "Panel"
        panel.Active = true
        panel.AnchorPoint = Vector2.new(0.5, 0.5)
        panel.Position = UDim2.new(0.5, 0, 0.5, 0)
        panel.BackgroundColor3 = colors.MenuBG
        panel.BorderSizePixel = 0
        panel.Size = UDim2.fromOffset(popW, popH)
        panel.ZIndex = 61
        panel.Parent = container

        local panelCorner = Instance.new("UICorner")
        panelCorner.CornerRadius = UDim.new(0, math.floor(layout.BgCorner * (popW / layout.BgW) + 0.5))
        panelCorner.Parent = panel

        local panelStroke = Instance.new("UIStroke")
        panelStroke.Color = colors.MenuStroke
        panelStroke.Thickness = layout.BgStroke
        panelStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        panelStroke.Parent = panel

        local fitNode = config.Fit
        local fitValue = 1
        if typeof(fitNode) == "Instance" and (fitNode :: Instance):IsA("UIScale") then
            fitValue = (fitNode :: UIScale).Scale
        end

        local popScale = Instance.new("UIScale")
        popScale.Scale = fitValue * 0.55
        popScale.Parent = panel
        Animate.Tween(popScale, 0.8, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out, {
            Scale = fitValue,
        })

        local closeW = math.floor(119 * (popW / 1010) + 0.5)
        local closeH = math.floor(closeW / 0.96748 + 0.5)
        local closeX = -math.floor(popW * 0.05158 + 0.5)
        local closeY = -math.floor(popH * 0.07281 + 0.5)

        local closed = false
        local function closePopup()
            if closed then return end
            closed = true
            if activeClose == closePopup then
                activeClose = nil
            end
            if genv.GDH_MOBILE_POPUP_CLOSE == closePopup then
                genv.GDH_MOBILE_POPUP_CLOSE = nil
            end
            if container.Parent ~= nil then
                pcall(function()
                    container:Destroy()
                end)
            end
        end
        activeClose = closePopup
        genv.GDH_MOBILE_POPUP_CLOSE = closePopup

        local closeBtn: GuiObject
        if typeof(assets.Close) == "string" and (assets.Close :: string) ~= "" then
            local closeImage = Instance.new("ImageButton")
            closeImage.Name = "Close"
            closeImage.AutoButtonColor = false
            closeImage.BackgroundTransparency = 1
            closeImage.BorderSizePixel = 0
            closeImage.Position = UDim2.fromOffset(closeX, closeY)
            closeImage.Size = UDim2.fromOffset(closeW, closeH)
            closeImage.Image = assets.Close :: string
            closeImage.ScaleType = Enum.ScaleType.Fit
            closeImage.ZIndex = 64
            closeImage.Parent = panel
            closeBtn = closeImage
        else
            local closeText = Instance.new("TextButton")
            closeText.Name = "Close"
            closeText.AutoButtonColor = false
            closeText.BackgroundColor3 = colors.SwitchTrackOff
            closeText.BorderSizePixel = 0
            closeText.Position = UDim2.fromOffset(closeX, closeY)
            closeText.Size = UDim2.fromOffset(closeW, closeH)
            closeText.FontFace = Theme.GetFace()
            closeText.Text = "✕"
            closeText.TextColor3 = colors.TextPrimary
            closeText.TextSize = layout.LabelSize
            closeText.ZIndex = 64
            closeText.Parent = panel
            local closeCorner = Instance.new("UICorner")
            closeCorner.CornerRadius = UDim.new(1, 0)
            closeCorner.Parent = closeText
            closeBtn = closeText
        end

        local closeFeedback = Animate.HoldFeedback(closeBtn, closeBtn, {
            Grow = 1.18,
            GrowTime = 0.15,
            ReleaseTime = 0.6,
            ReleaseStyle = Enum.EasingStyle.Elastic,
        })
        local closeTarget = {
            Node = closeBtn,
            PressIn = closeFeedback.Press,
            PressOut = closeFeedback.Reverse,
            Release = closeFeedback.Release,
        }
        PressFlow.Register(closeTarget)
        closeBtn.InputBegan:Connect(function(input: InputObject)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch
            then
                PressFlow.Begin(closeTarget, input)
            end
        end)
        local closeActivated = (closeBtn :: TextButton).Activated
        closeActivated:Connect(closePopup)

        local titleSize = math.floor(popH * 0.10 + 0.5)
        local titleLabel = Instance.new("TextLabel")
        titleLabel.Name = "Title"
        titleLabel.BackgroundTransparency = 1
        titleLabel.BorderSizePixel = 0
        titleLabel.Position = UDim2.fromOffset(0, 14)
        titleLabel.Size = UDim2.new(1, 0, 0, titleSize + 8)
        titleLabel.FontFace = Theme.GetFace()
        titleLabel.Text = titleText
        titleLabel.TextColor3 = colors.TextPrimary
        titleLabel.TextSize = titleSize
        titleLabel.TextXAlignment = Enum.TextXAlignment.Center
        titleLabel.ZIndex = 62
        titleLabel.Parent = panel

        return panel, closePopup, titleSize + 28
    end

    local function openAddLabelPopup()
        local popW = 516
        local popH = 477
        local panel, closePopup, contentTop = openAnimatedPopup("Add Label", popW, popH)

        local scroll = Instance.new("ScrollingFrame")
        scroll.Name = "Items"
        scroll.BackgroundTransparency = 1
        scroll.BorderSizePixel = 0
        scroll.Position = UDim2.fromOffset(24, contentTop + 6)
        scroll.Size = UDim2.new(1, -48, 1, -(contentTop + 26))
        scroll.ScrollBarThickness = 0
        scroll.ScrollBarImageTransparency = 1
        scroll.ScrollingDirection = Enum.ScrollingDirection.Y
        scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
        scroll.CanvasSize = UDim2.fromScale(0, 0)
        scroll.ZIndex = 62
        scroll.Parent = panel

        local scrollLayout = Instance.new("UIListLayout")
        scrollLayout.SortOrder = Enum.SortOrder.LayoutOrder
        scrollLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
        scrollLayout.Padding = UDim.new(0, 10)
        scrollLayout.Parent = scroll

        local templates = api.GetTemplates()
        for idx, template in ipairs(templates) do
            local pill = makePillButton(scroll, template.Name, popW - 60, 44, function()
                api.AddFromTemplate(template)
                closePopup()
                if typeof(config.Refresh) == "function" then
                    config.Refresh()
                end
            end, false)
            pill.LayoutOrder = idx
            pill.ZIndex = 63
        end
    end

    local function openEditLabelPopup(record: any)
        local rType = record.Type or "Text"
        local popW = 516
        local popH = if rType == "Text" then 477 else 340
        local panel, closePopup, contentTop = openAnimatedPopup("Edit Label", popW, popH)

        local body = Instance.new("Frame")
        body.Name = "Body"
        body.BackgroundTransparency = 1
        body.Position = UDim2.fromOffset(28, contentTop + 8)
        body.Size = UDim2.new(1, -56, 1, -(contentTop + 26))
        body.ZIndex = 62
        body.Parent = panel

        local bodyLayout = Instance.new("UIListLayout")
        bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
        bodyLayout.Padding = UDim.new(0, 14)
        bodyLayout.Parent = body

        local enRow = Instance.new("Frame")
        enRow.BackgroundTransparency = 1
        enRow.Size = UDim2.new(1, 0, 0, layout.RowH)
        enRow.LayoutOrder = 1
        enRow.ZIndex = 62
        enRow.Parent = body

        local sw = makeToggle(enRow, record.Enabled, function(on: boolean)
            record.Enabled = on
            api.ApplyRecord(record)
        end)
        sw.Position = UDim2.fromOffset(0, math.floor((layout.RowH - layout.SwitchH) / 2))
        sw.ZIndex = 63

        local enLabel = Instance.new("TextLabel")
        enLabel.BackgroundTransparency = 1
        enLabel.Position = UDim2.fromOffset(layout.SwitchW + 14, 0)
        enLabel.Size = UDim2.new(1, -(layout.SwitchW + 14), 1, 0)
        enLabel.FontFace = Theme.GetFace()
        enLabel.Text = "Enabled"
        enLabel.TextColor3 = colors.TextPrimary
        enLabel.TextSize = layout.LabelSize
        enLabel.TextXAlignment = Enum.TextXAlignment.Left
        enLabel.ZIndex = 62
        enLabel.Parent = enRow

        if rType == "Text" then

            local textInput = Instance.new("TextBox")
            textInput.BackgroundColor3 = colors.InputBG
            textInput.BorderSizePixel = 0
            textInput.Size = UDim2.new(1, 0, 0, 48)
            textInput.LayoutOrder = 2
            textInput.ClearTextOnFocus = false
            textInput.FontFace = Theme.GetFace()
            textInput.Text = record.RawText or ""
            textInput.PlaceholderText = "Label Text"
            textInput.TextColor3 = colors.TextPrimary
            textInput.TextSize = math.floor(layout.LabelSize * 0.85 + 0.5)
            textInput.TextXAlignment = Enum.TextXAlignment.Center
            textInput.ZIndex = 63
            textInput.Parent = body

            local tc = Instance.new("UICorner")
            tc.CornerRadius = UDim.new(0, 12)
            tc.Parent = textInput

            textInput.FocusLost:Connect(function()
                record.RawText = textInput.Text
                api.ApplyRecord(record)
            end)

            local sizeRow = Instance.new("Frame")
            sizeRow.BackgroundTransparency = 1
            sizeRow.Size = UDim2.new(1, 0, 0, 46)
            sizeRow.LayoutOrder = 3
            sizeRow.ZIndex = 62
            sizeRow.Parent = body

            local sizeLbl = Instance.new("TextLabel")
            sizeLbl.BackgroundTransparency = 1
            sizeLbl.Position = UDim2.fromOffset(0, 0)
            sizeLbl.Size = UDim2.fromOffset(80, 46)
            sizeLbl.FontFace = Theme.GetFace()
            sizeLbl.Text = "Size:"
            sizeLbl.TextColor3 = colors.TextPrimary
            sizeLbl.TextSize = layout.LabelSize
            sizeLbl.TextXAlignment = Enum.TextXAlignment.Left
            sizeLbl.ZIndex = 62
            sizeLbl.Parent = sizeRow

            local sizeBox = makeNumberBox(sizeRow, record.Size or 0.35, 2, 0.1, 4.0, 120, 44, function(v: number)
                record.Size = v
                api.ApplyRecord(record)
            end)
            sizeBox.Position = UDim2.fromOffset(92, 1)
            sizeBox.ZIndex = 63

            local actRow = Instance.new("Frame")
            actRow.BackgroundTransparency = 1
            actRow.Size = UDim2.new(1, 0, 0, layout.RowH)
            actRow.LayoutOrder = 4
            actRow.ZIndex = 62
            actRow.Parent = body

            local actLayout = Instance.new("UIListLayout")
            actLayout.FillDirection = Enum.FillDirection.Horizontal
            actLayout.Padding = UDim.new(0, 18)
            actLayout.SortOrder = Enum.SortOrder.LayoutOrder
            actLayout.Parent = actRow

            for idx, key in ipairs({ "Rainbow", "CPS", "Noclip" }) do
                local cell = Instance.new("Frame")
                cell.BackgroundTransparency = 1
                cell.Size = UDim2.new(0, 0, 1, 0)
                cell.AutomaticSize = Enum.AutomaticSize.X
                cell.LayoutOrder = idx
                cell.ZIndex = 62
                cell.Parent = actRow

                local tgl = makeToggle(cell, record[key] == true, function(on: boolean)
                    record[key] = on
                    api.ApplyRecord(record)
                end)
                tgl.Position = UDim2.fromOffset(0, math.floor((layout.RowH - layout.SwitchH) / 2))
                tgl.ZIndex = 63

                local lbl = Instance.new("TextLabel")
                lbl.BackgroundTransparency = 1
                lbl.Position = UDim2.fromOffset(layout.SwitchW + 8, 0)
                lbl.Size = UDim2.new(0, 0, 1, 0)
                lbl.AutomaticSize = Enum.AutomaticSize.X
                lbl.FontFace = Theme.GetFace()
                lbl.Text = key
                lbl.TextColor3 = colors.TextPrimary
                lbl.TextSize = math.floor(layout.LabelSize * 0.78 + 0.5)
                lbl.ZIndex = 62
                lbl.Parent = cell
            end
        elseif rType == "CheatIndicator" then
            local sizeRow = Instance.new("Frame")
            sizeRow.BackgroundTransparency = 1
            sizeRow.Size = UDim2.new(1, 0, 0, 46)
            sizeRow.LayoutOrder = 2
            sizeRow.ZIndex = 62
            sizeRow.Parent = body

            local sizeLbl = Instance.new("TextLabel")
            sizeLbl.BackgroundTransparency = 1
            sizeLbl.Size = UDim2.fromOffset(80, 46)
            sizeLbl.FontFace = Theme.GetFace()
            sizeLbl.Text = "Size:"
            sizeLbl.TextColor3 = colors.TextPrimary
            sizeLbl.TextSize = layout.LabelSize
            sizeLbl.TextXAlignment = Enum.TextXAlignment.Left
            sizeLbl.ZIndex = 62
            sizeLbl.Parent = sizeRow

            local sizeBox = makeNumberBox(sizeRow, record.Size or 0.35, 2, 0.1, 4.0, 110, 44, function(v: number)
                record.Size = v
                api.ApplyRecord(record)
            end)
            sizeBox.Position = UDim2.fromOffset(86, 1)
            sizeBox.ZIndex = 63

            local opLbl = Instance.new("TextLabel")
            opLbl.BackgroundTransparency = 1
            opLbl.Position = UDim2.fromOffset(220, 0)
            opLbl.Size = UDim2.fromOffset(110, 46)
            opLbl.FontFace = Theme.GetFace()
            opLbl.Text = "Opacity:"
            opLbl.TextColor3 = colors.TextPrimary
            opLbl.TextSize = layout.LabelSize
            opLbl.TextXAlignment = Enum.TextXAlignment.Left
            opLbl.ZIndex = 62
            opLbl.Parent = sizeRow

            local opBox = makeNumberBox(sizeRow, 1 - ((record.Transparency or 0) / 255), 2, 0, 1, 110, 44, function(v: number)
                record.Transparency = math.clamp(math.floor((1 - v) * 255 + 0.5), 0, 255)
                api.ApplyRecord(record)
            end)
            opBox.Position = UDim2.fromOffset(336, 1)
            opBox.ZIndex = 63
        else
            local spRow = Instance.new("Frame")
            spRow.BackgroundTransparency = 1
            spRow.Size = UDim2.new(1, 0, 0, 46)
            spRow.LayoutOrder = 2
            spRow.ZIndex = 62
            spRow.Parent = body

            local spLbl = Instance.new("TextLabel")
            spLbl.BackgroundTransparency = 1
            spLbl.Size = UDim2.fromOffset(140, 46)
            spLbl.FontFace = Theme.GetFace()
            spLbl.Text = "Spacing (px):"
            spLbl.TextColor3 = colors.TextPrimary
            spLbl.TextSize = layout.LabelSize
            spLbl.TextXAlignment = Enum.TextXAlignment.Left
            spLbl.ZIndex = 62
            spLbl.Parent = spRow

            local spBox = makeNumberBox(spRow, record.Size or 10, 1, 0, 150, 130, 44, function(v: number)
                record.Size = v
                api.ApplyRecord(record)
            end)
            spBox.Position = UDim2.fromOffset(152, 1)
            spBox.ZIndex = 63
        end

        local footer = Instance.new("Frame")
        footer.BackgroundTransparency = 1
        footer.Size = UDim2.new(1, 0, 0, 50)
        footer.LayoutOrder = 10
        footer.ZIndex = 62
        footer.Parent = body

        local upArrow = makeArrowButton(footer, 90, 40, function()
            if api.MoveRecord(record, -1) and typeof(config.Refresh) == "function" then
                config.Refresh()
            end
        end)
        upArrow.Position = UDim2.fromOffset(12, 5)
        upArrow.ZIndex = 63

        local downArrow = makeArrowButton(footer, -90, 40, function()
            if api.MoveRecord(record, 1) and typeof(config.Refresh) == "function" then
                config.Refresh()
            end
        end)
        downArrow.Position = UDim2.fromOffset(78, 5)
        downArrow.ZIndex = 63

        local delBtn = makePillButton(footer, "Delete", 160, 44, function()
            api.DeleteRecord(record)
            closePopup()
            if typeof(config.Refresh) == "function" then
                config.Refresh()
            end
        end, false)
        delBtn.Position = UDim2.new(1, -160, 0, 3)
        delBtn.ZIndex = 63
    end

    local disableRow = makeFullRow(layout.RowH)
    local disableWrap = Instance.new("Frame")
    disableWrap.BackgroundTransparency = 1
    disableWrap.AnchorPoint = Vector2.new(0.5, 0)
    disableWrap.Position = UDim2.fromScale(0.5, 0)
    disableWrap.Size = UDim2.new(0, 0, 1, 0)
    disableWrap.AutomaticSize = Enum.AutomaticSize.X
    disableWrap.Parent = disableRow

    local disSw = makeToggle(disableWrap, api.GetDisabled(), function(on: boolean)
        api.SetDisabled(on)
    end)
    disSw.Position = UDim2.fromOffset(0, math.floor((layout.RowH - layout.SwitchH) / 2))

    local disLbl = Instance.new("TextLabel")
    disLbl.BackgroundTransparency = 1
    disLbl.Position = UDim2.fromOffset(layout.SwitchW + 12, 0)
    disLbl.Size = UDim2.new(0, 0, 1, 0)
    disLbl.AutomaticSize = Enum.AutomaticSize.X
    disLbl.FontFace = Theme.GetFace()
    disLbl.Text = "Disable All"
    disLbl.TextColor3 = colors.TextPrimary
    disLbl.TextSize = layout.LabelSize
    disLbl.Parent = disableWrap

    local padRow = makeFullRow(46)
    local padWrap = Instance.new("Frame")
    padWrap.BackgroundTransparency = 1
    padWrap.AnchorPoint = Vector2.new(0.5, 0)
    padWrap.Position = UDim2.fromScale(0.5, 0)
    padWrap.Size = UDim2.new(0, 520, 1, 0)
    padWrap.Parent = padRow

    local cPadLbl = Instance.new("TextLabel")
    cPadLbl.BackgroundTransparency = 1
    cPadLbl.Position = UDim2.fromOffset(0, 0)
    cPadLbl.Size = UDim2.fromOffset(155, 46)
    cPadLbl.FontFace = Theme.GetFace()
    cPadLbl.Text = "Corner Pad:"
    cPadLbl.TextColor3 = colors.TextPrimary
    cPadLbl.TextSize = layout.LabelSize
    cPadLbl.TextXAlignment = Enum.TextXAlignment.Left
    cPadLbl.Parent = padWrap

    local cPadBox = makeNumberBox(padWrap, api.GetCornerPadding(), 1, 0, 256, 96, 40, function(v: number)
        api.SetCornerPadding(v)
    end)
    cPadBox.Position = UDim2.fromOffset(160, 3)

    local mPadLbl = Instance.new("TextLabel")
    mPadLbl.BackgroundTransparency = 1
    mPadLbl.Position = UDim2.fromOffset(278, 0)
    mPadLbl.Size = UDim2.fromOffset(125, 46)
    mPadLbl.FontFace = Theme.GetFace()
    mPadLbl.Text = "Mid Pad:"
    mPadLbl.TextColor3 = colors.TextPrimary
    mPadLbl.TextSize = layout.LabelSize
    mPadLbl.TextXAlignment = Enum.TextXAlignment.Left
    mPadLbl.Parent = padWrap

    local mPadBox = makeNumberBox(padWrap, api.GetMidPadding(), 1, 0, 256, 96, 40, function(v: number)
        api.SetMidPadding(v)
    end)
    mPadBox.Position = UDim2.fromOffset(408, 3)

    local sepRow = makeFullRow(6)
    local sepLine = Instance.new("Frame")
    sepLine.BackgroundColor3 = colors.MenuStroke
    sepLine.BackgroundTransparency = 0.35
    sepLine.BorderSizePixel = 0
    sepLine.Position = UDim2.fromOffset(0, 2)
    sepLine.Size = UDim2.new(1, 0, 0, 2)
    sepLine.Parent = sepRow

    local navRow = makeFullRow(46)
    local corners = api.GetCorners()
    local curCorner = api.GetCorner()

    local leftArrow = makeArrowButton(navRow, 0, 34, function()
        local idx = table.find(corners, api.GetCorner()) or 1
        local nextIdx = ((idx - 2) % #corners) + 1
        api.SetCorner(corners[nextIdx])
        if typeof(config.Refresh) == "function" then
            config.Refresh()
        end
    end)
    leftArrow.Position = UDim2.fromOffset(12, 6)

    local cornerLbl = Instance.new("TextLabel")
    cornerLbl.BackgroundTransparency = 1
    cornerLbl.Position = UDim2.fromOffset(54, 0)
    cornerLbl.Size = UDim2.fromOffset(190, 46)
    cornerLbl.FontFace = Theme.GetFace()
    cornerLbl.Text = curCorner
    cornerLbl.TextColor3 = colors.TextPrimary
    cornerLbl.TextSize = math.floor(layout.LabelSize * 0.85 + 0.5)
    cornerLbl.TextXAlignment = Enum.TextXAlignment.Center
    cornerLbl.Parent = navRow

    local rightArrow = makeArrowButton(navRow, 180, 34, function()
        local idx = table.find(corners, api.GetCorner()) or 1
        local nextIdx = (idx % #corners) + 1
        api.SetCorner(corners[nextIdx])
        if typeof(config.Refresh) == "function" then
            config.Refresh()
        end
    end)
    rightArrow.Position = UDim2.fromOffset(252, 6)

    local addBtn = makePillButton(navRow, "Add Label", 160, 40, openAddLabelPopup, false)
    addBtn.Position = UDim2.new(1, -166, 0, 3)

    if FitText ~= nil and type(FitText.fit) == "function" then
        FitText.fit(cornerLbl, { Base = math.floor(layout.LabelSize * 0.85 + 0.5), Min = layout.LabelMinSize })
    end

    local sepRow2 = makeFullRow(6)
    local sepLine2 = Instance.new("Frame")
    sepLine2.BackgroundColor3 = colors.MenuStroke
    sepLine2.BackgroundTransparency = 0.35
    sepLine2.BorderSizePixel = 0
    sepLine2.Position = UDim2.fromOffset(0, 2)
    sepLine2.Size = UDim2.new(1, 0, 0, 2)
    sepLine2.Parent = sepRow2

    for _, record in ipairs(api.Items) do
        if record.Corner == curCorner then
            local itemRow = makeFullRow(44)
            local editBtn = makePillButton(itemRow, "Edit", 78, 36, function()
                openEditLabelPopup(record)
            end, false)
            editBtn.Position = UDim2.fromOffset(6, 4)

            local rType = record.Type or "Text"
            local displayText
            if rType == "CheatIndicator" then
                displayText = string.format("Cheat Indicator: %.2fpx", record.Size or 0.35)
            elseif rType == "Spacing" then
                displayText = string.format("Spacing: %.1fpx", record.Size or 10)
            else
                displayText = tostring(record.RawText or "")
            end

            local textLbl = Instance.new("TextLabel")
            textLbl.BackgroundTransparency = 1
            textLbl.Position = UDim2.fromOffset(98, 0)
            textLbl.Size = UDim2.new(1, -104, 1, 0)
            textLbl.FontFace = Theme.GetFace()
            textLbl.Text = displayText
            textLbl.TextColor3 = colors.TextPrimary
            textLbl.TextSize = layout.LabelSize
            textLbl.TextXAlignment = Enum.TextXAlignment.Left
            textLbl.Parent = itemRow
            if FitText ~= nil and type(FitText.fit) == "function" then
                FitText.fit(textLbl, { Base = layout.LabelSize, Min = layout.LabelMinSize })
            end
        end
    end
end

return LabelsTab
