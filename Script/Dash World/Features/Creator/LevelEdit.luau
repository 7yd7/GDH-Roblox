local ReplicatedStorage = game:GetService("ReplicatedStorage")

local U = nil
local F = nil
local function load()
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
    local import = genv.Import
    U = import and import("Dash World/Features/DWUtil.luau") or U
    F = import and import("Dash World/Features/DWFactory.luau") or F
end
load()

local LevelEdit = {}
local cachedLevelData = nil

local function requireModule(path)
    local ok, module = pcall(function()
        return require(path)
    end)
    if ok and type(module) == "table" then
        return module
    end
    return nil
end

local function findNode(root, id, depth)
    if type(root) ~= "table" or depth <= 0 then
        return nil
    end
    if rawget(root, "_id") == id then
        return root
    end
    for _, child in ipairs(rawget(root, "_children") or {}) do
        local found = findNode(child, id, depth - 1)
        if found ~= nil then
            return found
        end
    end
    return nil
end

local function isValidLevelData(value)
    return type(value) == "table"
        and type(rawget(value, "id")) == "number"
        and rawget(value, "id") > 0
end

local function numberOr(value, fallback)
    if type(value) == "number" then
        return value
    end
    local converted = tonumber(value)
    return converted or fallback
end

local function flag(value)
    return value == true or value == 1
end

local function rememberLevelData(...)
    local count = select("#", ...)
    for index = 1, math.min(count, 4) do
        local value = select(index, ...)
        if isValidLevelData(value) then
            cachedLevelData = value
            return
        end
    end
end

local function fetchLevelData(id)
    local networker = requireModule(ReplicatedStorage.Packages.Networker)
    if type(networker) ~= "table" or type(networker.InvokeServer) ~= "function" then
        return nil
    end
    local ok, response = pcall(function()
        return networker:InvokeServer("GetUserLevel", id)
    end)
    if ok and type(response) == "table" and response.ok == true
        and type(response.body) == "table" and isValidLevelData(response.body.result) then
        return response.body.result
    end
    return nil
end

local function dataFromScene(scene)
    if type(scene) ~= "table" then
        return nil
    end
    local data = rawget(scene, "_levelData")
    if isValidLevelData(data) then
        return data
    end
    local level = rawget(scene, "_level")
    if isValidLevelData(level) then
        return level
    end
    local id = rawget(scene, "_levelId")
    if type(id) == "number" and id > 0 then
        return fetchLevelData(id)
    end
    return nil
end

local function getLevelData()
    local director = requireModule(ReplicatedStorage.Packages.Nodekit.Director)
    if type(director) ~= "table" or type(director.getInstance) ~= "function" then
        return isValidLevelData(cachedLevelData) and cachedLevelData or nil
    end
    local okInstance, instance = pcall(function()
        return director.getInstance()
    end)
    if not okInstance or type(instance) ~= "table" then
        return isValidLevelData(cachedLevelData) and cachedLevelData or nil
    end

    local data = dataFromScene(rawget(instance, "runningScene"))
    if data ~= nil then
        return data
    end

    local stack = rawget(instance, "sceneStack")
    if type(stack) == "table" then
        for _, scene in ipairs(stack) do
            data = dataFromScene(scene)
            if data ~= nil then
                return data
            end
        end
    end

    if type(instance.getRunningScene) == "function" then
        local okScene, scene = pcall(function()
            return instance:getRunningScene()
        end)
        if okScene then
            data = dataFromScene(scene)
            if data ~= nil then
                return data
            end
        end
    end

    return isValidLevelData(cachedLevelData) and cachedLevelData or nil
end

local function clearLevelCache()
    local cache = requireModule(ReplicatedStorage.UserInterface.Cache)
    if cache ~= nil and type(cache.setCache) == "function" then
        pcall(function()
            cache:setCache("custom-levels-menu-levels", nil)
        end)
    end
end

local function saveLevelOnServer(levelData)
    if not isValidLevelData(levelData) or type(rawget(levelData, "data")) ~= "string" then
        return false
    end
    local networker = requireModule(ReplicatedStorage.Packages.Networker)
    if networker == nil or type(networker.InvokeServer) ~= "function" then
        return false
    end

    local levelId = rawget(levelData, "id")
    if type(levelId) ~= "number" or levelId <= 0 then
        local okCreate, created = pcall(function()
            return networker:InvokeServer("CreateUserLevel")
        end)
        if not okCreate or type(created) ~= "table" or created.ok ~= true
            or type(created.body) ~= "table" or type(created.body.result) ~= "table" then
            return false
        end
        levelId = rawget(created.body.result, "id")
        if type(levelId) ~= "number" then
            return false
        end
        rawset(levelData, "id", levelId)
        cachedLevelData = levelData
    end

    local ok, response = pcall(function()
        return networker:InvokeServer(
            "UpdateUserLevel",
            levelId,
            rawget(levelData, "data"),
            numberOr(rawget(levelData, "songId"), 0),
            numberOr(rawget(levelData, "length"), 0),
            numberOr(rawget(levelData, "coinAmount"), 0),
            numberOr(rawget(levelData, "objectCount"), 0),
            numberOr(rawget(levelData, "editorTime"), 0),
            flag(rawget(levelData, "isPlatformer")),
            flag(rawget(levelData, "is2P"))
        )
    end)
    local saved = ok and type(response) == "table" and response.ok == true
    if saved then
        clearLevelCache()
    end
    return saved
end

local function leaveLevelAfterEditor()
    task.spawn(function()
        task.wait(0.05)
        local director = requireModule(ReplicatedStorage.Packages.Nodekit.Director)
        if director == nil or type(director.getInstance) ~= "function" then
            return
        end
        for _ = 1, 4 do
            local okInstance, instance = pcall(function()
                return director.getInstance()
            end)
            if not okInstance or type(instance) ~= "table" then
                return
            end
            local stack = rawget(instance, "sceneStack")
            local scene = rawget(instance, "runningScene")
            if type(scene) ~= "table" and type(stack) == "table" then
                scene = stack[#stack]
            end
            if type(scene) == "table" and rawget(scene, "_levelInstance") ~= nil then
                pcall(function()
                    instance:popScene()
                end)
                return
            end
            task.wait(0.05)
        end
    end)
end

local function openEditor()
    local levelData = getLevelData()
    if levelData == nil then
        return
    end
    local creator = requireModule(ReplicatedStorage.UserInterface.Scenes.CreatorScene)
    local director = requireModule(ReplicatedStorage.Packages.Nodekit.Director)
    if creator == nil or director == nil or type(creator.create) ~= "function"
        or type(director.getInstance) ~= "function" then
        return
    end
    local okScene, scene = pcall(function()
        return creator:create(levelData, function() end)
    end)
    if not okScene or type(scene) ~= "table" then
        return
    end
    pcall(function()
        director.getInstance():pushScene(scene)
    end)
end

function LevelEdit.Setup(window)
    if not U or not F then
        return
    end
    F.Toggle(window, {
        Name = "Level Edit",
        Default = false,
        Description = "Shows edit controls on user levels and opens them in the local editor",
        OnEnable = function()
            local cleanups = {}
            local injected = {}
            local hookedScenes = setmetatable({}, { __mode = "k" })
            local installed = {}
            local active = true

            local function hookScene(scene)
                if type(scene) ~= "table" or hookedScenes[scene] then
                    return
                end
                hookedScenes[scene] = true
                if type(rawget(scene, "setButtonsEnabled")) == "function" then
                    cleanups[#cleanups + 1] = U.Hook(scene, "setButtonsEnabled", "dw_creator_level_edit_buttons", function(nextHook, self)
                        return nextHook(self, true)
                    end)
                end
            end

            local function injectPauseList(list, attempt)
                if not active or type(list) ~= "table" then
                    return
                end
                local attemptNumber = attempt or 0
                local listInstance = rawget(list, "_instance")
                local okParent, gui = pcall(function()
                    return typeof(listInstance) == "Instance"
                        and listInstance:FindFirstAncestorOfClass("PlayerGui") or nil
                end)
                if not okParent or gui == nil then
                    if attemptNumber < 30 then
                        task.defer(injectPauseList, list, attemptNumber + 1)
                    end
                    return
                end
                for _, child in ipairs(rawget(list, "_children") or {}) do
                    if rawget(child, "_id") == "edit-btn" then
                        return
                    end
                end

                local buttonModule = requireModule(ReplicatedStorage.UserInterface.Nodes.DWButton)
                if buttonModule == nil or type(buttonModule.create) ~= "function" then
                    return
                end
                local okButton, button = pcall(function()
                    return buttonModule.create()
                end)
                if not okButton or type(button) ~= "table" then
                    return
                end

                local width = 246
                local height = 258
                local imageWidth = 312
                local imageHeight = 326
                local okConfig = pcall(function()
                    button:setId("edit-btn")
                    button:setCallback(openEditor)
                    rawset(button, "_keepsAspectRatio", false)
                    rawset(button, "_width", imageWidth)
                    rawset(button, "_height", imageHeight)
                    local buttonInstance = rawget(button, "_instance")
                    if typeof(buttonInstance) == "Instance" then
                        buttonInstance:SetAttribute("GDH_DW_LEVEL_EDIT", true)
                    end
                end)
                if not okConfig then
                    pcall(function()
                        button:destroy()
                    end)
                    return
                end

                local function applyNativeButtonStyle()
                    local buttonInstance = rawget(button, "_instance")
                    pcall(function()
                        if typeof(buttonInstance) == "Instance" then
                            buttonInstance:SetAttribute("GDH_DW_LEVEL_EDIT", true)
                            buttonInstance.Size = UDim2.fromScale(0.8, 0.8)
                            buttonInstance.Position = UDim2.fromScale(0, 0)
                            buttonInstance.AnchorPoint = Vector2.new(0, 0)
                            buttonInstance.SizeConstraint = Enum.SizeConstraint.RelativeXY
                            buttonInstance.BackgroundTransparency = 1
                            buttonInstance.BackgroundColor3 = Color3.new(1, 1, 1)
                            buttonInstance.ZIndex = 3
                            buttonInstance.Rotation = 0
                            buttonInstance.LayoutOrder = -1
                            for _, child in ipairs(buttonInstance:GetChildren()) do
                                if child:IsA("UIAspectRatioConstraint") then
                                    child:Destroy()
                                end
                            end
                            local constraint = Instance.new("UIAspectRatioConstraint", buttonInstance)
                            constraint.AspectRatio = width / height
                            constraint.AspectType = Enum.AspectType.FitWithinMaxSize
                            constraint.DominantAxis = Enum.DominantAxis.Width
                        end
                    end)

                    local imageNode = findNode(button, "button", 2)
                    if imageNode == nil then
                        return
                    end
                    local imageInstance = rawget(imageNode, "_instance")
                    pcall(function()
                        if typeof(imageInstance) == "Instance" then
                            imageInstance.Image = "rbxassetid://91119802806712"
                            imageInstance.Size = UDim2.fromScale(1, 1)
                            imageInstance.Position = UDim2.fromScale(0.5, 0.5)
                            imageInstance.AnchorPoint = Vector2.new(0.5, 0.5)
                            imageInstance.SizeConstraint = Enum.SizeConstraint.RelativeXY
                            imageInstance.ImageRectOffset = Vector2.new(0, 0)
                            imageInstance.ImageRectSize = Vector2.new(imageWidth, imageHeight)
                            imageInstance.ScaleType = Enum.ScaleType.Stretch
                            imageInstance.SliceCenter = Rect.new(imageWidth * 0.25, imageHeight * 0.25, imageWidth * 0.75, imageHeight * 0.75)
                            imageInstance.SliceScale = 0.8
                            imageInstance.ImageColor3 = Color3.new(1, 1, 1)
                            imageInstance.ImageTransparency = 0
                            imageInstance.BackgroundTransparency = 1
                            imageInstance.Visible = true
                        else
                            imageNode:setSize(UDim2.fromScale(1, 1))
                            imageNode:setPosition(UDim2.fromScale(0.5, 0.5))
                        end
                    end)
                end

                applyNativeButtonStyle()

                local okAdd = pcall(function()
                    list:addChild(button)
                end)
                if not okAdd then
                    pcall(function()
                        button:destroy()
                    end)
                    return
                end
                applyNativeButtonStyle()
                injected[#injected + 1] = button
            end

            local function injectPauseEdit(layer)
                local list = findNode(layer, "button-list", 6)
                if list ~= nil then
                    injectPauseList(list)
                end
            end

            local function scanPauseLayers()
                local seen = {}
                local function handle(value)
                    if type(value) ~= "table" or seen[value] then
                        return
                    end
                    seen[value] = true
                    if rawget(value, "_popupBackground") ~= nil
                        and rawget(value, "_levelInstance") ~= nil then
                        pcall(injectPauseEdit, value)
                    end
                end
                if typeof(filtergc) == "function" then
                    local ok, matches = pcall(function()
                        return filtergc("table", { Keys = { "_popupBackground", "_levelInstance" } })
                    end)
                    if ok and type(matches) == "table" then
                        for _, value in ipairs(matches) do
                            handle(value)
                        end
                        return
                    end
                end
                if typeof(getgc) ~= "function" then
                    return
                end
                for _, value in pairs(getgc(true) or {}) do
                    handle(value)
                end
            end

            local function installHooks()
                if not installed.node then
                    local nodeModule = requireModule(ReplicatedStorage.Packages.Nodekit.Node)
                    if nodeModule ~= nil and type(nodeModule.addChild) == "function" then
                        cleanups[#cleanups + 1] = U.Hook(nodeModule, "addChild", "dw_creator_level_edit_child", function(nextHook, self, child, ...)
                            local result = nextHook(self, child, ...)
                            if active and rawget(self, "_id") == "button-list" then
                                local root = self
                                local depth = 0
                                while type(root) == "table" and depth < 8 do
                                    if rawget(root, "_popupBackground") ~= nil
                                        and rawget(root, "_levelInstance") ~= nil then
                                        task.defer(function()
                                            if active then
                                                pcall(injectPauseList, self)
                                            end
                                        end)
                                        break
                                    end
                                    root = rawget(root, "_parent")
                                    depth = depth + 1
                                end
                            end
                            return result
                        end)
                        installed.node = true
                    end
                end

                if not installed.custom then
                    local customSceneModule = requireModule(ReplicatedStorage.UserInterface.Scenes.CustomLevelViewScene)
                    if customSceneModule ~= nil and type(customSceneModule.create) == "function" then
                        cleanups[#cleanups + 1] = U.Hook(customSceneModule, "create", "dw_creator_level_edit_create", function(nextHook, self, ...)
                            rememberLevelData(...)
                            local scene = nextHook(self, ...)
                            hookScene(scene)
                            return scene
                        end)
                        installed.custom = true
                    end
                end

                if not installed.level then
                    local levelSceneModule = requireModule(ReplicatedStorage.UserInterface.Scenes.LevelScene)
                    if levelSceneModule ~= nil and type(levelSceneModule.create) == "function" then
                        cleanups[#cleanups + 1] = U.Hook(levelSceneModule, "create", "dw_creator_level_edit_level", function(nextHook, self, ...)
                            rememberLevelData(...)
                            return nextHook(self, ...)
                        end)
                        installed.level = true
                    end
                end

                if not installed.buttons then
                    cleanups[#cleanups + 1] = U.HookLocal("setButtonsEnabled", "CustomLevelViewScene", "dw_creator_level_edit_local", function(_, callNext)
                        return callNext(true)
                    end)
                    installed.buttons = true
                end

                if not installed.pause then
                    local pauseModule = requireModule(ReplicatedStorage.UserInterface.Scenes.LevelScene.Layers.DWPauseLayer)
                    if pauseModule ~= nil and type(pauseModule.create) == "function" then
                        cleanups[#cleanups + 1] = U.Hook(pauseModule, "create", "dw_creator_level_edit_pause", function(nextHook, self, ...)
                            rememberLevelData(...)
                            local layer = nextHook(self, ...)
                            injectPauseEdit(layer)
                            return layer
                        end)
                        installed.pause = true
                    end
                end

                if not installed.save then
                    local creatorModule = requireModule(ReplicatedStorage.UserInterface.Scenes.CreatorScene)
                    if creatorModule ~= nil and type(creatorModule.saveLevelData) == "function" then
                        cleanups[#cleanups + 1] = U.Hook(creatorModule, "saveLevelData", "dw_creator_level_edit_save", function(nextHook, self, ...)
                            local result = nextHook(self, ...)
                            pcall(saveLevelOnServer, rawget(self, "_levelData"))
                            return result
                        end)
                        installed.save = true
                    end
                end

                if not installed.creatorExit then
                    local creatorModule = requireModule(ReplicatedStorage.UserInterface.Scenes.CreatorScene)
                    if creatorModule ~= nil and type(creatorModule.onExit) == "function" then
                        cleanups[#cleanups + 1] = U.Hook(creatorModule, "onExit", "dw_creator_level_edit_exit", function(nextHook, self, ...)
                            local result = nextHook(self, ...)
                            leaveLevelAfterEditor()
                            return result
                        end)
                        installed.creatorExit = true
                    end
                end
            end

            local ok, err = pcall(function()
                installHooks()
                scanPauseLayers()
            end)
            if not ok then
                cleanups[#cleanups + 1] = function() end
            end

            cleanups[#cleanups + 1] = function()
                active = false
                for _, item in ipairs(injected) do
                    pcall(function()
                        if type(item) == "table" and type(item.destroy) == "function" then
                            item:destroy()
                        elseif typeof(item) == "Instance" then
                            item:Destroy()
                        end
                    end)
                end
            end

            local function hasPendingHooks()
                return not installed.node or not installed.custom or not installed.level
                    or not installed.buttons or not installed.pause or not installed.save
                    or not installed.creatorExit
            end

            if hasPendingHooks() then
                task.spawn(function()
                    for _ = 1, 20 do
                        if not active or not hasPendingHooks() then
                            return
                        end
                        task.wait(1)
                        if not active then
                            return
                        end
                        pcall(installHooks)
                    end
                end)
            end

            return cleanups
        end,
    })
end

return LevelEdit
