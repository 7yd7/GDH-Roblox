local genv = (typeof(getgenv) == "function" and getgenv())
    or (typeof(_G) == "table" and _G)
    or {}

local UI = genv.GDH_UI
if typeof(UI) ~= "table" then
    return
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local Theme = UI.Theme

local function S(n: number): number
    return math.floor(n * (Theme.ScreenScale or 1) + 0.5)
end

local function uiMsg(text: string, duration: number?)
    local current = genv.GDH_UI
    if typeof(current) == "table" and typeof(current.Notify) == "function" then
        current:Notify(text, duration)
    end
end

local function localPlayer(): Player?
    local player = Players.LocalPlayer
    if player ~= nil then
        return player
    end
    return nil
end

local function getDWUtil(): any
    local U = genv.Import and genv.Import("Dash World/Features/DWUtil.luau") or nil
    return typeof(U) == "table" and U or nil
end

local function getDirectorInst(): any
    local U = getDWUtil()
    if not U or typeof(U.GetDirector) ~= "function" then
        return nil
    end
    local d = U.Safe and U.Safe(U.GetDirector) or nil
    if type(d) ~= "table" then
        return nil
    end
    if typeof(d.getInstance) == "function" then
        local ok, inst = pcall(function()
            return d:getInstance()
        end)
        if ok and type(inst) == "table" then
            return inst
        end
    end
    return d
end

local function getRunningScene(): any
    local d = getDirectorInst()
    if type(d) ~= "table" or typeof(d.getRunningScene) ~= "function" then
        return nil
    end
    local ok, sc = pcall(function()
        return d:getRunningScene()
    end)
    if ok and type(sc) == "table" then
        return sc
    end
    return nil
end

local function openLayerPath(path: string): boolean
    local ok, layerMod = pcall(function()
        local cur: any = ReplicatedStorage
        for seg in string.gmatch(path, "[^%.]+") do
            cur = cur:WaitForChild(seg, 2)
            if cur == nil then
                return nil
            end
        end
        return require(cur)
    end)
    if not ok or type(layerMod) ~= "table" or typeof(layerMod.create) ~= "function" then
        return false
    end
    local sc = getRunningScene()
    if type(sc) ~= "table" then
        return false
    end
    local okL, inst = pcall(function()
        return layerMod:create()
    end)
    if not okL or type(inst) ~= "table" then
        return false
    end
    local added = false
    if typeof(sc.pushLayer) == "function" then
        local okP = pcall(function()
            sc:pushLayer(inst)
        end)
        added = okP
    end
    if not added and typeof(sc.addChild) == "function" then
        local okA = pcall(function()
            sc:addChild(inst)
        end)
        added = okA
    end
    if added and typeof(inst.show) == "function" then
        pcall(function()
            inst:show()
        end)
    end
    return added
end

local function openScenePath(path: string): boolean
    local ok, sceneMod = pcall(function()
        local cur: any = ReplicatedStorage
        for seg in string.gmatch(path, "[^%.]+") do
            cur = cur:WaitForChild(seg, 2)
            if cur == nil then
                return nil
            end
        end
        return require(cur)
    end)
    if not ok or type(sceneMod) ~= "table" or typeof(sceneMod.create) ~= "function" then
        return false
    end
    local d = getDirectorInst()
    if type(d) ~= "table" then
        return false
    end
    local director = d
    if typeof(d.getInstance) == "function" then
        local okI, inst = pcall(function()
            return d:getInstance()
        end)
        if okI and type(inst) == "table" then
            director = inst
        end
    end
    if typeof(director.pushScene) ~= "function" then
        return false
    end
    local okS, scene = pcall(function()
        return sceneMod:create()
    end)
    if not okS or type(scene) ~= "table" then
        return false
    end
    local okPush = pcall(function()
        director:pushScene(scene)
    end)
    return okPush
end

local function killInLevel()
    local U = getDWUtil()
    if not U or typeof(U.Safe) ~= "function" or typeof(U.GetPlayer) ~= "function" then
        return
    end
    local player = U.Safe(U.GetPlayer)
    if type(player) ~= "table" or typeof(player.kill) ~= "function" then
        return
    end
    if player.died == true then
        return
    end
    pcall(function()
        player:kill()
    end)
end

local function togglePracticeMode()
    local U = getDWUtil()
    if not U then
        return
    end
    local scene = typeof(U.GetLevelScene) == "function" and U.Safe(U.GetLevelScene) or nil
    local level = typeof(U.GetLevel) == "function" and U.Safe(U.GetLevel) or nil
    local enableFns = typeof(U.FindFunctions) == "function" and U.FindFunctions("enablePractice", "Scene") or {}
    local disableFns = typeof(U.FindFunctions) == "function" and U.FindFunctions("disablePractice", "Scene") or {}
    local isOn = false
    if type(scene) == "table" then
        isOn = scene._isPracticeEnabled == true or scene.isPracticeEnabled == true
    elseif type(level) == "table" then
        isOn = level.isPracticeEnabled == true or level._isPracticeEnabled == true
    else
        return
    end
    if isOn then
        if type(scene) == "table" then
            if scene._isPracticeEnabled == true then
                for _, fn in ipairs(disableFns) do
                    pcall(fn, scene)
                end
                scene._isPracticeEnabled = false
            end
            if scene.isPracticeEnabled == true then
                if type(scene.disablePractice) == "function" then
                    U.Safe(function()
                        scene:disablePractice()
                    end)
                else
                    for _, fn in ipairs(disableFns) do
                        pcall(fn, scene)
                    end
                end
                scene.isPracticeEnabled = false
            end
        end
        if type(level) == "table" and level.isPracticeEnabled == true and type(level.disablePractice) == "function" then
            U.Safe(function()
                level:disablePractice()
            end)
        end
    else
        if type(scene) == "table" then
            if scene._isPracticeEnabled ~= true then
                for _, fn in ipairs(enableFns) do
                    pcall(fn, scene)
                end
                scene._isPracticeEnabled = true
            end
            if scene.isPracticeEnabled ~= true and type(scene.enablePractice) == "function" then
                U.Safe(function()
                    scene:enablePractice()
                end)
            end
        end
        if type(level) == "table" and level.isPracticeEnabled ~= true and type(level.enablePractice) == "function" then
            U.Safe(function()
                level:enablePractice()
            end)
        end
    end
end

local function uncompleteLevel()
    local U = getDWUtil()
    if not U or typeof(U.Safe) ~= "function" or typeof(U.GetLevelScene) ~= "function" then
        uiMsg("Enter playlayer to uncomplete the level", 4)
        return
    end
    local scene = U.Safe(U.GetLevelScene)
    if type(scene) ~= "table" then
        uiMsg("Enter playlayer to uncomplete the level", 4)
        return
    end
    local progress = rawget(scene, "_levelProgress")
    if type(progress) ~= "table" then
        local data = rawget(scene, "_levelData")
        if type(data) == "table" then
            progress = rawget(data, "progress")
        end
    end
    if type(progress) ~= "table" then
        uiMsg("Enter playlayer to uncomplete the level", 4)
        return
    end
    progress.percentage = 0
    if progress.practicePercentage ~= nil then
        progress.practicePercentage = 0
    end
    local okNet, networker = pcall(function()
        return require(ReplicatedStorage.Packages.Networker)
    end)
    if okNet and type(networker) == "table" and type(networker.InvokeServer) == "function" then
        local data = rawget(scene, "_levelData")
        local levelId = rawget(progress, "levelId") or (type(data) == "table" and rawget(data, "id")) or nil
        local levelData = type(data) == "table" and rawget(data, "data") or nil
        local level = typeof(U.GetLevel) == "function" and U.Safe(U.GetLevel) or nil
        local spent = type(level) == "table" and (tonumber(rawget(level, "timeSpent")) or tonumber(rawget(level, "attemptTimeSpent"))) or 0
        local stars = type(data) == "table" and tonumber(rawget(data, "stars")) or 0
        local function coin(key: string): boolean
            local value = rawget(progress, key)
            return value == 1 or value == true
        end
        if type(levelId) == "number" and type(levelData) == "string" then
            pcall(function()
                networker:InvokeServer(
                    "LevelAttempt_RF",
                    spent or 0,
                    levelId,
                    0,
                    tonumber(rawget(progress, "practicePercentage")) or 0,
                    stars,
                    coin("hasCoin1"),
                    coin("hasCoin2"),
                    coin("hasCoin3"),
                    levelData
                )
            end)
        end
    end
end

local function openAccountStatus()
    local opened = openLayerPath("UserInterface.Layers.DWBanStatusLayer")
    if not opened then
        openLayerPath("UserInterface.Layers.DWProfileLayer")
    end
end

local function openOptions()
    openLayerPath("UserInterface.Scenes.MainScene.Layers.DWSettingsLayer.Layers.DWOptionsLayer")
end

local function openKeybinds()
    openLayerPath("UserInterface.Scenes.MainScene.Layers.DWSettingsLayer.Layers.DWKeybindsLayer")
end

local function openVersus()
    openScenePath("UserInterface.Scenes.VersusScene")
end

local function rejoin()
    task.spawn(function()
        local player = localPlayer()
        if player == nil then
            uiMsg("Rejoin failed: player unavailable", 3)
            return
        end
        local ok, err = pcall(function()
            TeleportService:Teleport(game.PlaceId, player)
        end)
        if not ok then
            uiMsg("Rejoin failed: " .. tostring(err), 4)
        end
    end)
end

local function serverHop()
    task.spawn(function()
        local player = localPlayer()
        if player == nil then
            uiMsg("Server hop failed: player unavailable", 3)
            return
        end
        uiMsg("Finding a new server...", 2)
        local ok, err = pcall(function()
            local req = (typeof(request) == "function" and request)
                or (typeof(http_request) == "function" and http_request)
                or (typeof(syn) == "table" and typeof(syn.request) == "function" and syn.request)
                or nil
            local url = string.format(
                "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100",
                game.PlaceId
            )
            local raw = nil
            if req ~= nil then
                local res = req({ Url = url, Method = "GET" })
                if typeof(res) == "table" then
                    raw = res.Body or res.body
                end
            elseif typeof(game.HttpGet) == "function" then
                raw = game:HttpGet(url)
            end
            if typeof(raw) ~= "string" or raw == "" then
                error("server list unavailable")
            end
            local decoded = HttpService:JSONDecode(raw)
            local servers = if typeof(decoded) == "table" then decoded.data else nil
            if typeof(servers) ~= "table" then
                error("server list unavailable")
            end
            local candidates = {}
            for _, server in servers do
                if typeof(server) == "table" and typeof(server.id) == "string"
                    and server.id ~= "" and server.id ~= game.JobId
                then
                    local playing = tonumber(server.playing)
                    local maxPlayers = tonumber(server.maxPlayers)
                    if playing ~= nil and maxPlayers ~= nil and playing < maxPlayers then
                        table.insert(candidates, server.id)
                    end
                end
            end
            if #candidates == 0 then
                error("no open servers found")
            end
            local pick = candidates[math.random(1, #candidates)]
            TeleportService:TeleportToPlaceInstance(game.PlaceId, pick, player)
        end)
        if not ok then
            uiMsg("Server hop failed: " .. tostring(err), 4)
        end
    end)
end

local function openMobileUI()
    local toggle = genv.GDH_MOBILE_TOGGLE
    if typeof(toggle) ~= "function" then
        uiMsg("Mobile UI is not available", 3)
        return
    end
    local ok, err = pcall(toggle)
    if not ok then
        uiMsg("Mobile UI failed: " .. tostring(err), 4)
    end
end

local function restartScript()
    local restart = genv.GDH_Restart
    if typeof(restart) ~= "function" then
        uiMsg("Restart is not available", 3)
        return
    end
    uiMsg("Restarting GDH...", 2)
    task.defer(restart)
end

local shortcutsWindow = UI:CreateWindow({
    Title = "Shortcuts",
    Order = 9998,
    AutoHeight = true,
    Searchable = false,
    Keybindable = false,
    Size = UDim2.fromOffset(S(160), S(360)),
})

shortcutsWindow:AddButton({
    Text = "Account Status",
    Callback = openAccountStatus,
})

shortcutsWindow:AddButton({
    Text = "Options",
    Callback = openOptions,
})

shortcutsWindow:AddButton({
    Text = "Keybinds",
    Callback = openKeybinds,
})

shortcutsWindow:AddButton({
    Text = "Reset Level",
    Callback = killInLevel,
})

shortcutsWindow:AddButton({
    Text = "Practice Mode",
    Callback = togglePracticeMode,
})

shortcutsWindow:AddButton({
    Text = "Uncomplete Level",
    Callback = uncompleteLevel,
})

shortcutsWindow:AddButton({
    Text = "Versus",
    Callback = openVersus,
})

shortcutsWindow:AddButton({
    Text = "Rejoin",
    Callback = rejoin,
})

shortcutsWindow:AddButton({
    Text = "Server Hop",
    Callback = serverHop,
})

shortcutsWindow:AddButton({
    Text = "Open Mobile UI",
    Callback = openMobileUI,
})

shortcutsWindow:AddButton({
    Text = "Restart Script",
    Callback = restartScript,
})

do
    local actions = genv.GDH_KeybindActions
    if typeof(actions) ~= "table" then
        actions = {}
        genv.GDH_KeybindActions = actions
    end

    local known: { [string]: boolean } = {}
    for _, action in actions do
        if typeof(action) == "table" and typeof(action.Id) == "string" then
            known[action.Id] = true
        end
    end

    local entries = {
        { Id = "ShortcutsDW::AccountStatus", Name = "Account Status", Callback = openAccountStatus },
        { Id = "ShortcutsDW::Options", Name = "Options", Callback = openOptions },
        { Id = "ShortcutsDW::Keybinds", Name = "Keybinds", Callback = openKeybinds },
        { Id = "ShortcutsDW::ResetLevel", Name = "Reset Level", Callback = killInLevel },
        { Id = "ShortcutsDW::PracticeMode", Name = "Practice Mode", Callback = togglePracticeMode },
        { Id = "ShortcutsDW::UncompleteLevel", Name = "Uncomplete Level", Callback = uncompleteLevel },
        { Id = "ShortcutsDW::Versus", Name = "Versus", Callback = openVersus },
        { Id = "ShortcutsDW::Rejoin", Name = "Rejoin", Callback = rejoin },
        { Id = "ShortcutsDW::ServerHop", Name = "Server Hop", Callback = serverHop },
        { Id = "ShortcutsDW::MobileUI", Name = "Open Mobile UI", Callback = openMobileUI },
        { Id = "ShortcutsDW::Restart", Name = "Restart Script", Callback = restartScript },
    }
    for _, entry in entries do
        if known[entry.Id] ~= true then
            known[entry.Id] = true
            table.insert(actions, {
                Id = entry.Id,
                Module = "Shortcuts",
                Name = entry.Name,
                Default = nil,
                Callback = entry.Callback,
            })
        end
    end

    local sync = genv.GDH_KeybindActionsSync
    if typeof(sync) == "function" then
        sync()
    else
        task.defer(function()
            local deferredSync = genv.GDH_KeybindActionsSync
            if typeof(deferredSync) == "function" then
                deferredSync()
            end
        end)
    end
end
