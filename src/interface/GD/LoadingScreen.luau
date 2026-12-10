--!strict

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local genv = (typeof(getgenv) == "function" and getgenv())
    or (typeof(_G) == "table" and _G)
    or {}

local Import = genv.Import
if not Import then return {} end

local LoadingScreen = {}

export type LoadingConfig = {
    Name: string?,
    Parent: Instance?,
    DisplayOrder: number?,
    Width: number?,
    Height: number?,
    Size: UDim2?,
    PanelWidth: number?,
    PanelHeight: number?,
    PanelSize: UDim2?,
    Title: string?,
    Body: string?,
    ButtonText: string?,
    Dim: number?,
    OnCancel: (() -> ())?,
    OnComplete: (() -> ())?,
}

export type LoadingController = {
    Screen: ScreenGui,
    IsCancelled: () -> boolean,
    SetProgress: (progress: number, statusText: string?) -> (),
    SetStatus: (statusText: string) -> (),
    Close: () -> (),
}

local REFERENCE_X = 1920
local REFERENCE_Y = 1080
local MIN_FIT = 0.62

local function applyResponsive(panel: Instance?)
    if not panel then return end
    local responsive = panel:FindFirstChild("Responsive")
    if not responsive then return end
    local camera = workspace.CurrentCamera
    local vp = camera and camera.ViewportSize or Vector2.new(REFERENCE_X, REFERENCE_Y)
    local designW = panel:GetAttribute("GDHDesignW") or REFERENCE_X * 0.34
    local designH = panel:GetAttribute("GDHDesignH") or REFERENCE_Y * 0.40
    local fit = math.clamp(math.min(vp.X / REFERENCE_X, vp.Y / REFERENCE_Y), MIN_FIT, 1.35)
    fit = math.min(fit, (vp.X - 40) / math.max(designW, 1), (vp.Y - 40) / math.max(designH, 1))
    responsive.Scale = math.max(fit, 0.25)
end

local fontPusab: Font = Font.fromEnum(Enum.Font.GothamBlack)

local fontBody: Font = Font.new("rbxasset://fonts/families/GoogleSans.json", Enum.FontWeight.Regular)

local panelImage = ""
local buttonImage = ""
local sliderAssetImage = ""
local barTileAssetImage = ""
local function resolveGD(name: string, path: string): string
    if typeof(Import) == "table" and typeof(Import.RemoteOrLocal) == "function" then
        local ok, asset = pcall(Import.RemoteOrLocal, "GD", name, path)
        if ok and typeof(asset) == "string" then
            return asset
        end
    end
    local ok, asset = pcall(Import, path)
    if ok and typeof(asset) == "string" then
        return asset
    end
    return ""
end

task.spawn(function()
    panelImage = resolveGD("square01_001-uhd", "Assets/GD/square01_001-uhd.png")
    buttonImage = resolveGD("Button", "Assets/GD/Button.png")
    sliderAssetImage = resolveGD("slider", "Assets/GD/slider.png")
    barTileAssetImage = resolveGD("bar_tile", "Assets/GD/bar_tile.png")
end)

function LoadingScreen.Show(config: LoadingConfig?): LoadingController?
    local cfg = if typeof(config) == "table" then config else {}

    local player = Players.LocalPlayer
    local host: Instance? = cfg.Parent
    if not host then
        local folder = genv.GDH_GUI_FOLDER
        if typeof(folder) == "Instance" and folder.Parent ~= nil then
            host = folder
        end
    end
    if not host then
        local pcGui = genv.GDH_PC_SCREEN_GUI
        if typeof(pcGui) == "Instance" and pcGui.Parent ~= nil then
            host = pcGui.Parent
        end
    end
    if not host then
        host = player and player:FindFirstChildOfClass("PlayerGui")
    end
    if not host then return nil end

    local screenName = (typeof(cfg.Name) == "string" and cfg.Name ~= "" and cfg.Name) or "GDH_LoadingScreen"
    local existing = host:FindFirstChild(screenName)
    if existing then existing:Destroy() end

    local width = if typeof(cfg.Width) == "number" then cfg.Width else 0.34
    local height = if typeof(cfg.Height) == "number" then cfg.Height else 0.40
    local panelScaleX = if typeof(cfg.PanelWidth) == "number" then cfg.PanelWidth else width
    local panelScaleY = if typeof(cfg.PanelHeight) == "number" then cfg.PanelHeight else height
    local dim = if typeof(cfg.Dim) == "number" then cfg.Dim else 0.41

    local titleText = if typeof(cfg.Title) == "string" then cfg.Title else "Loading"
    local bodyText = if typeof(cfg.Body) == "string" then cfg.Body else "Initializing..."
    local buttonText = if typeof(cfg.ButtonText) == "string" then cfg.ButtonText else "Cancel"

    local TITLE_SCALE = 0.10
    local BTN_SCALE_W = 0.36
    local BTN_SCALE_H = 0.215

    local tweenRefs: { Tween } = {}

    local screen = Instance.new("ScreenGui")
    screen.Name = screenName
    screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screen.DisplayOrder = if typeof(cfg.DisplayOrder) == "number" then cfg.DisplayOrder else 999
    screen.ResetOnSpawn = false
    screen.IgnoreGuiInset = true

    local root = Instance.new("Frame")
    root.Name = "Root"
    root.BackgroundTransparency = 1
    root.BorderSizePixel = 0
    root.Size = UDim2.fromScale(1, 1)
    root.Parent = screen

    local overlay = Instance.new("Frame")
    overlay.Name = "Overlay"
    overlay.BackgroundColor3 = Color3.new(0, 0, 0)
    overlay.BackgroundTransparency = 1
    overlay.BorderSizePixel = 0
    overlay.Size = UDim2.fromScale(1, 1)
    overlay.ZIndex = 1
    overlay.Parent = root

    local FALLBACK_PANEL = "rbxassetid://103304293139416"

    local panel = Instance.new("ImageLabel")
    panel.Name = "Panel"
    panel.Active = true
    panel.BackgroundTransparency = 1
    panel.BorderSizePixel = 0
    panel.Image = if panelImage ~= "" then panelImage else FALLBACK_PANEL
    panel.ScaleType = Enum.ScaleType.Slice
    panel.SliceCenter = Rect.new(80, 80, 240, 240)
    panel.SliceScale = 0.667
    panel.AnchorPoint = Vector2.new(0.5, 0.5)
    panel.Position = UDim2.fromScale(0.5, 0.5)
    local backgroundSize = if cfg.PanelSize ~= nil then cfg.PanelSize
        elseif cfg.Size ~= nil then cfg.Size
        else UDim2.fromScale(panelScaleX, panelScaleY)
    local designW = backgroundSize.X.Scale * REFERENCE_X + backgroundSize.X.Offset
    local designH = backgroundSize.Y.Scale * REFERENCE_Y + backgroundSize.Y.Offset
    panel:SetAttribute("GDHDesignW", designW)
    panel:SetAttribute("GDHDesignH", designH)
    panel.Size = UDim2.fromOffset(designW, designH)
    panel.ZIndex = 2
    panel.Parent = root

    local responsive = Instance.new("UIScale")
    responsive.Name = "Responsive"
    responsive.Scale = 1
    responsive.Parent = panel
    applyResponsive(panel)

    local camera = workspace.CurrentCamera
    local resizeConn = nil
    if camera then
        resizeConn = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
            applyResponsive(panel)
        end)
    end

    if panelImage == "" then
        task.spawn(function()
            local waited = 0
            while panelImage == "" and waited < 5 do
                task.wait(0.2)
                waited += 0.2
            end
            if panelImage ~= "" and panel.Parent then
                panel.Image = panelImage
            end
        end)
    end

    local title = Instance.new("TextLabel")
    title.Name = "Title"
    title.BackgroundTransparency = 1
    title.BorderSizePixel = 0
    title.AnchorPoint = Vector2.new(0.5, 0)
    title.Position = UDim2.new(0.5, 0, 0.14, 0)
    title.Size = UDim2.new(0.8, 0, TITLE_SCALE, 0)
    title.FontFace = fontPusab
    title.Text = titleText
    title.TextScaled = true
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.TextXAlignment = Enum.TextXAlignment.Center
    title.TextYAlignment = Enum.TextYAlignment.Center
    title.TextWrapped = true
    title.ZIndex = 3
    title.Parent = panel

    local titleGradient = Instance.new("UIGradient")
    titleGradient.Rotation = 90
    titleGradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(253, 162, 13)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 227, 72)),
    })
    titleGradient.Parent = title

    local titleStroke = Instance.new("UIStroke")
    titleStroke.Color = Color3.new(0, 0, 0)
    titleStroke.Thickness = 3
    titleStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
    titleStroke.Parent = title

    local body = Instance.new("TextLabel")
    body.Name = "Body"
    body.BackgroundTransparency = 1
    body.BorderSizePixel = 0
    body.AnchorPoint = Vector2.new(0.5, 0)
    body.Position = UDim2.new(0.5, 0, 0.30, 0)
    body.Size = UDim2.new(0.86, 0, 0.18, 0)
    body.FontFace = fontBody
    body.RichText = true
    body.Text = bodyText
    body.TextScaled = true
    body.TextColor3 = Color3.fromRGB(255, 255, 255)
    body.TextXAlignment = Enum.TextXAlignment.Center
    body.TextYAlignment = Enum.TextYAlignment.Center
    body.TextWrapped = true
    body.ZIndex = 3
    body.Parent = panel

    local loadingFrame = Instance.new("Frame")
    loadingFrame.Name = "Loading"
    loadingFrame.ZIndex = 3
    loadingFrame.BorderSizePixel = 0
    loadingFrame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    loadingFrame.BackgroundTransparency = 1
    loadingFrame.AnchorPoint = Vector2.new(0.5, 0.5)
    loadingFrame.Size = UDim2.new(0.78, 0, 0.088, 0)
    loadingFrame.Position = UDim2.new(0.5, 0, 0.56, 0)
    loadingFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
    loadingFrame.LayoutOrder = 3
    loadingFrame.Parent = panel

    local barFrame = Instance.new("Frame")
    barFrame.Name = "Bar"
    barFrame.ZIndex = 4
    barFrame.BorderSizePixel = 0
    barFrame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    barFrame.BackgroundTransparency = 1
    barFrame.AnchorPoint = Vector2.new(0, 0.5)
    barFrame.ClipsDescendants = true
    barFrame.Size = UDim2.new(0, 0, 0.425, 0)
    barFrame.Position = UDim2.new(0.01, 0, 0.5, 0)
    barFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
    barFrame.Parent = loadingFrame

    local FALLBACK_BAR_TILE = "rbxassetid://125575063209742"
    local FALLBACK_SLIDER = "rbxassetid://110995216016693"

    local barImage = Instance.new("ImageLabel")
    barImage.Name = "image"
    barImage.ZIndex = 4
    barImage.BorderSizePixel = 0
    barImage.ScaleType = Enum.ScaleType.Tile
    barImage.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    barImage.BackgroundTransparency = 1
    barImage.AnchorPoint = Vector2.new(0, 0.5)
    barImage.Image = if barTileAssetImage ~= "" then barTileAssetImage else FALLBACK_BAR_TILE
    barImage.TileSize = UDim2.new(0.1103, 0, 1, 0)
    barImage.Size = UDim2.new(1, 0, 1.25, 0)
    barImage.Position = UDim2.new(0, 0, 0.4, 0)
    barImage.BorderColor3 = Color3.fromRGB(0, 0, 0)
    barImage.Visible = false
    barImage.Parent = barFrame

    local sliderImage = Instance.new("ImageLabel")
    sliderImage.Name = "slider"
    sliderImage.ZIndex = 5
    sliderImage.BorderSizePixel = 0
    sliderImage.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    sliderImage.BackgroundTransparency = 1
    sliderImage.AnchorPoint = Vector2.new(0.5, 0.5)
    sliderImage.Image = if sliderAssetImage ~= "" then sliderAssetImage else FALLBACK_SLIDER
    sliderImage.Size = UDim2.new(1, 0, 1.497, 0)
    sliderImage.Position = UDim2.new(0.5, 0, 0.5, 0)
    sliderImage.BorderColor3 = Color3.fromRGB(0, 0, 0)
    sliderImage.LayoutOrder = 1
    sliderImage.Parent = loadingFrame

    if barTileAssetImage == "" or sliderAssetImage == "" then
        task.spawn(function()
            local waited = 0
            while (barTileAssetImage == "" or sliderAssetImage == "") and waited < 5 do
                task.wait(0.1)
                waited += 0.1
            end
            if barTileAssetImage ~= "" and barImage.Parent then
                barImage.Image = barTileAssetImage
            end
            if sliderAssetImage ~= "" and sliderImage.Parent then
                sliderImage.Image = sliderAssetImage
            end
        end)
    end

    local barSizeConn = barFrame:GetPropertyChangedSignal("Size"):Connect(function()
        local ratio = barFrame.Size.X.Scale / 0.98
        if ratio <= 0.001 then
            barImage.Visible = false
        else
            barImage.Visible = true
            barImage.Size = UDim2.new(1 / ratio, 0, 1.25, 0)
        end
    end)

    local cancelBtnImage = Instance.new("ImageButton")
    cancelBtnImage.Name = "Cancel"
    cancelBtnImage.BackgroundColor3 = Color3.fromRGB(106, 190, 48)
    cancelBtnImage.BackgroundTransparency = if buttonImage ~= "" then 1 else 0
    cancelBtnImage.BorderSizePixel = 0
    cancelBtnImage.AnchorPoint = Vector2.new(0.5, 1)
    cancelBtnImage.Position = UDim2.new(0.5, 0, 1, -40)
    cancelBtnImage.Size = UDim2.new(BTN_SCALE_W, 0, BTN_SCALE_H, 0)
    cancelBtnImage.Image = if buttonImage ~= "" then buttonImage else ""
    cancelBtnImage.ScaleType = Enum.ScaleType.Slice
    cancelBtnImage.SliceCenter = Rect.new(24, 24, 160, 77)
    cancelBtnImage.ZIndex = 4
    cancelBtnImage.Parent = panel

    if buttonImage == "" then
        task.spawn(function()
            local waited = 0
            while buttonImage == "" and waited < 5 do
                task.wait(0.2)
                waited += 0.2
            end
            if buttonImage ~= "" and cancelBtnImage.Parent then
                cancelBtnImage.Image = buttonImage
                cancelBtnImage.BackgroundTransparency = 1
            end
        end)
    end

    local cancelLabel = Instance.new("TextLabel")
    cancelLabel.Name = "Label"
    cancelLabel.BackgroundTransparency = 1
    cancelLabel.BorderSizePixel = 0
    cancelLabel.AnchorPoint = Vector2.new(0.5, 0.5)
    cancelLabel.Position = UDim2.new(0.5, 0, 0.5, 5)
    cancelLabel.Size = UDim2.new(1, -60, 1, -45)
    cancelLabel.FontFace = fontPusab
    cancelLabel.Text = buttonText
    cancelLabel.TextScaled = true
    cancelLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    cancelLabel.TextXAlignment = Enum.TextXAlignment.Center
    cancelLabel.TextYAlignment = Enum.TextYAlignment.Bottom
    cancelLabel.ZIndex = 5
    cancelLabel.Parent = cancelBtnImage

    local cancelStroke = Instance.new("UIStroke")
    cancelStroke.Color = Color3.new(0, 0, 0)
    cancelStroke.Thickness = 3
    cancelStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
    cancelStroke.Parent = cancelLabel

    local cancelGradient = Instance.new("UIGradient")
    cancelGradient.Rotation = titleGradient.Rotation
    cancelGradient.Color = titleGradient.Color
    cancelGradient.Parent = cancelLabel

    Import.FontAsync("Assets/GD/PUSAB___.otf", "Pusab", function(face)
        fontPusab = face
        if title.Parent then title.FontFace = face end
        if cancelLabel.Parent then cancelLabel.FontFace = face end
    end)

    local activeBarTween: Tween? = nil
    local inputEndedConn: RBXScriptConnection? = nil

    screen.Destroying:Connect(function()
        if resizeConn then resizeConn:Disconnect() end
        if barSizeConn then barSizeConn:Disconnect() end
        if inputEndedConn then inputEndedConn:Disconnect() end
        if activeBarTween then
            pcall(function() activeBarTween:Cancel() end)
        end
        for _, t in tweenRefs do
            pcall(function() t:Cancel() end)
        end
        table.clear(tweenRefs)
    end)

    local baseResponsiveScale = responsive.Scale
    responsive.Scale = baseResponsiveScale * 0.5
    screen.Parent = host

    local openScaleTween = TweenService:Create(responsive,
        TweenInfo.new(0.8, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out),
        { Scale = baseResponsiveScale }
    )
    table.insert(tweenRefs, openScaleTween)
    openScaleTween.Completed:Connect(function(state)
        if state == Enum.PlaybackState.Completed then
            applyResponsive(panel)
        end
    end)
    openScaleTween:Play()

    overlay.BackgroundTransparency = 1
    local overlayTween = TweenService:Create(overlay,
        TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { BackgroundTransparency = dim }
    )
    table.insert(tweenRefs, overlayTween)
    overlayTween:Play()

    local btnScale = Instance.new("UIScale")
    btnScale.Scale = 0.85
    btnScale.Parent = cancelBtnImage

    local btnLabelScale = Instance.new("UIScale")
    btnLabelScale.Scale = 0.85
    btnLabelScale.Parent = cancelLabel

    local btnPopTween = TweenService:Create(btnScale,
        TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
        { Scale = 1 }
    )
    table.insert(tweenRefs, btnPopTween)
    btnPopTween:Play()
    local btnLabelTween = TweenService:Create(btnLabelScale,
        TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
        { Scale = 1 }
    )
    table.insert(tweenRefs, btnLabelTween)
    btnLabelTween:Play()

    local cancelled = false
    local closed = false

    local function closeScreen()
        if closed then return end
        closed = true
        screen:Destroy()
    end

    local function cancel()
        if cancelled or closed then return end
        cancelled = true
        closeScreen()
        if typeof(cfg.OnCancel) == "function" then
            pcall(cfg.OnCancel)
        end
    end
    cancelBtnImage.Activated:Connect(cancel)

    local held = false
    local pressScale = btnScale
    local basePos = cancelBtnImage.Position
    local pivotX = cancelBtnImage.AnchorPoint.X - 0.5
    local pivotY = cancelBtnImage.AnchorPoint.Y - 0.5
    local sizeXScale = cancelBtnImage.Size.X.Scale
    local sizeXOffset = cancelBtnImage.Size.X.Offset
    local sizeYScale = cancelBtnImage.Size.Y.Scale
    local sizeYOffset = cancelBtnImage.Size.Y.Offset

    local function posComp(value: number): UDim2
        local f = value - 1
        return UDim2.new(
            f * sizeXScale * pivotX,
            f * sizeXOffset * pivotX,
            f * sizeYScale * pivotY,
            f * sizeYOffset * pivotY
        )
    end

    local activePressTweens: { Tween } = {}
    local function stopPressTweens()
        for _, t in activePressTweens do
            pcall(function() t:Cancel() end)
        end
        table.clear(activePressTweens)
    end

    local function press()
        if held then return end
        held = true
        pcall(function() btnPopTween:Cancel() end)
        stopPressTweens()
        pressScale.Scale = 1
        cancelBtnImage.Position = basePos

        table.insert(activePressTweens, TweenService:Create(pressScale,
            TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
            { Scale = 1.14 }
        ))
        table.insert(activePressTweens, TweenService:Create(cancelBtnImage,
            TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
            { Position = basePos + posComp(1.14) }
        ))
        for _, t in activePressTweens do t:Play() end
    end

    local function releasePress()
        if not held then return end
        held = false
        stopPressTweens()

        local backScale = TweenService:Create(pressScale,
            TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
            { Scale = 1 }
        )
        table.insert(activePressTweens, backScale)
        table.insert(activePressTweens, TweenService:Create(cancelBtnImage,
            TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
            { Position = basePos }
        ))
        for _, t in activePressTweens do t:Play() end
        backScale.Completed:Connect(function(state)
            if state == Enum.PlaybackState.Completed then
                pressScale.Scale = 1
                cancelBtnImage.Position = basePos
            end
        end)
    end

    local function isClick(input: InputObject): boolean
        return input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
    end

    cancelBtnImage.InputBegan:Connect(function(input)
        if isClick(input) then press() end
    end)
    cancelBtnImage.InputEnded:Connect(function(input)
        if isClick(input) then releasePress() end
    end)
    cancelBtnImage.MouseLeave:Connect(releasePress)
    inputEndedConn = UserInputService.InputEnded:Connect(function(input)
        if isClick(input) then releasePress() end
    end)

    local controller: LoadingController = {
        Screen = screen,
        IsCancelled = function(): boolean
            return cancelled
        end,
        SetStatus = function(statusText: string)
            if closed or not body.Parent then return end
            body.Text = statusText
        end,
        SetProgress = function(progress: number, statusText: string?)
            if closed or not barFrame.Parent then return end
            local p = math.clamp(progress, 0, 1)
            if typeof(statusText) == "string" then
                body.Text = statusText
            end
            if activeBarTween then
                pcall(function() activeBarTween:Cancel() end)
            end
            local currentP = math.clamp(barFrame.Size.X.Scale / 0.98, 0, 1)
            local duration = math.clamp(math.abs(p - currentP) * 0.8, 0.22, 0.45)
            activeBarTween = TweenService:Create(
                barFrame,
                TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                { Size = UDim2.new(0.98 * p, 0, 0.425, 0) }
            )
            if activeBarTween then
                activeBarTween:Play()
            end
        end,
        Close = function()
            if closed then return end
            closeScreen()
            if not cancelled and typeof(cfg.OnComplete) == "function" then
                pcall(cfg.OnComplete)
            end
        end,
    }

    return controller
end

return LoadingScreen
