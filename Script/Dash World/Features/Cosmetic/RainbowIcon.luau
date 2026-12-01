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

local RainbowIcon = {}

local function clamp(value, minimum, maximum)
    if type(value) ~= "number" then
        return minimum
    end
    if value < minimum then
        return minimum
    end
    if value > maximum then
        return maximum
    end
    return value
end

local function classifyLabel(name)
    local lower = string.lower(name)
    if string.find(lower, "glow", 1, true) then
        return "glow"
    end
    if lower == "layer2" or string.find(lower, "_2", 1, true) or string.find(lower, "extra", 1, true) then
        return "secondary"
    end
    return "primary"
end

local function readSettings()
    return {
        speed = clamp(U.GetSetting("Rainbow Icon", "speed", 0.25), 0.1, 5),
        saturation = clamp(U.GetSetting("Rainbow Icon", "saturation", 0.7), 0, 1),
        value = clamp(U.GetSetting("Rainbow Icon", "value", 1), 0, 1),
        primary = U.GetSetting("Rainbow Icon", "primary_color", true) ~= false,
        secondary = U.GetSetting("Rainbow Icon", "secondary_color", true) ~= false,
        glow = U.GetSetting("Rainbow Icon", "glow_color", true) ~= false,
        trail = U.GetSetting("Rainbow Icon", "regular_trail", true) ~= false,
        wave = U.GetSetting("Rainbow Icon", "wave_trail", true) ~= false,
    }
end

function RainbowIcon.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Rainbow Icon",
        Default = false,
        Description = "Cycle the player icon layers, trails and waves through a rainbow",
        Cheating = false,
        Settings = {
            { Kind = "Float", Text = "Speed", Key = "speed", Min = 0.1, Max = 5, Default = 0.25, Increment = 0.05, Precision = 2 },
            { Kind = "Float", Text = "Saturation", Key = "saturation", Min = 0, Max = 1, Default = 0.7, Increment = 0.05, Precision = 2 },
            { Kind = "Float", Text = "Value", Key = "value", Min = 0, Max = 1, Default = 1, Increment = 0.05, Precision = 2 },
            { Kind = "Label", Text = "Apply To" },
            { Kind = "Toggle", Text = "Primary Color", Key = "primary_color", Default = true },
            { Kind = "Toggle", Text = "Secondary Color", Key = "secondary_color", Default = true },
            { Kind = "Toggle", Text = "Glow Color", Key = "glow_color", Default = true },
            { Kind = "Toggle", Text = "Regular Trail", Key = "regular_trail", Default = true },
            { Kind = "Toggle", Text = "Wave Trail", Key = "wave_trail", Default = true },
        },
        OnEnable = function()
            local settings = readSettings()
            local phase = 0
            local first = U.Hsv(phase, settings.saturation, settings.value)
            local second = U.Hsv((phase + 0.18) % 1, settings.saturation, settings.value)
            local savedPlayers = setmetatable({}, { __mode = "k" })
            local savedLabels = setmetatable({}, { __mode = "k" })
            local savedTrails = setmetatable({}, { __mode = "k" })
            local savedDarts = setmetatable({}, { __mode = "k" })
            local labelCache = setmetatable({}, { __mode = "k" })
            local trailCache = setmetatable({}, { __mode = "k" })

            local function rememberPlayer(player)
                if type(player) ~= "table" or savedPlayers[player] then
                    return
                end
                savedPlayers[player] = {
                    color1 = player.color1,
                    color2 = player.color2,
                    colorG = player.colorG,
                    dartTrailColor = player.dartTrailColor,
                }
            end

            local function rememberLabel(label)
                if savedLabels[label] == nil then
                    savedLabels[label] = label.ImageColor3
                end
            end

            local function rememberTrail(trail)
                if savedTrails[trail] == nil then
                    savedTrails[trail] = trail.Color
                end
            end

            local function rememberDart(dart)
                if type(dart) ~= "table" or savedDarts[dart] then
                    return
                end
                savedDarts[dart] = {
                    color = dart.color,
                    outerColor = dart.outerColor,
                }
            end

            local function paintIconSystem(iconSystem)
                if type(iconSystem) ~= "table" or typeof(iconSystem.frame) ~= "Instance" then
                    return
                end
                local labels = labelCache[iconSystem]
                if type(labels) ~= "table" then
                    labels = {}
                    for _, label in ipairs(iconSystem.frame:GetDescendants()) do
                        if label:IsA("ImageLabel") then
                            rememberLabel(label)
                            labels[#labels + 1] = {
                                label = label,
                                kind = classifyLabel(label.Name),
                            }
                        end
                    end
                    labelCache[iconSystem] = labels
                end
                for _, entry in ipairs(labels) do
                    local enabled = settings[entry.kind]
                    local color = enabled and (entry.kind == "primary" and first or second) or savedLabels[entry.label]
                    if color ~= nil and entry.label.Parent then
                        entry.label.ImageColor3 = color
                    end
                end
            end

            local function paintDart(dart)
                if type(dart) ~= "table" then
                    return
                end
                rememberDart(dart)
                if settings.wave then
                    dart.color = second
                    dart.outerColor = ColorSequence.new(second)
                else
                    local state = savedDarts[dart]
                    dart.color = state.color
                    dart.outerColor = state.outerColor
                end
            end

            local function paintPlayer(player)
                if type(player) ~= "table" then
                    return
                end
                rememberPlayer(player)
                local state = savedPlayers[player]
                player.color1 = settings.primary and first or state.color1
                player.color2 = settings.secondary and second or state.color2
                player.colorG = settings.glow and second or state.colorG
                player.dartTrailColor = settings.wave and second or state.dartTrailColor

                local trails = trailCache[player]
                if type(trails) ~= "table" then
                    trails = {}
                    if typeof(player.object_ptr) == "Instance" then
                        local root = player.object_ptr:FindFirstChild("Trails")
                        if root then
                            for _, trail in ipairs(root:GetDescendants()) do
                                if trail:IsA("Trail") then
                                    rememberTrail(trail)
                                    trails[#trails + 1] = trail
                                end
                            end
                        end
                    end
                    trailCache[player] = trails
                end
                for _, trail in ipairs(trails) do
                    if trail.Parent then
                        trail.Color = settings.trail and ColorSequence.new(first, second) or savedTrails[trail]
                    end
                end

                if type(player.dartTrail) == "table" then
                    paintDart(player.dartTrail)
                end
                if type(player.fadingDartTrails) == "table" then
                    for _, dart in pairs(player.fadingDartTrails) do
                        paintDart(dart)
                    end
                end
                paintIconSystem(player.icon_system)
            end

            local function findPlayer(iconSystem)
                for _, player in ipairs(U.GetPlayers()) do
                    if type(player) == "table" and player.icon_system == iconSystem then
                        return player
                    end
                end
                return nil
            end

            local function afterVisual(nextHook, iconSystem, ...)
                local result = table.pack(nextHook(iconSystem, ...))
                local player = findPlayer(iconSystem)
                if type(player) == "table" then
                    trailCache[player] = nil
                end
                labelCache[iconSystem] = nil
                paintPlayer(player)
                return table.unpack(result, 1, result.n)
            end

            local function afterPlayerVisual(nextHook, player, ...)
                local result = table.pack(nextHook(player, ...))
                if type(player) == "table" then
                    trailCache[player] = nil
                    if type(player.icon_system) == "table" then
                        labelCache[player.icon_system] = nil
                    end
                end
                paintPlayer(player)
                return table.unpack(result, 1, result.n)
            end

            local function restore()
                for label, color in pairs(savedLabels) do
                    if typeof(label) == "Instance" then
                        pcall(function()
                            label.ImageColor3 = color
                        end)
                    end
                end
                for trail, color in pairs(savedTrails) do
                    if typeof(trail) == "Instance" then
                        pcall(function()
                            trail.Color = color
                        end)
                    end
                end
                for dart, state in pairs(savedDarts) do
                    dart.color = state.color
                    dart.outerColor = state.outerColor
                end
                for player, state in pairs(savedPlayers) do
                    player.color1 = state.color1
                    player.color2 = state.color2
                    player.colorG = state.colorG
                    player.dartTrailColor = state.dartTrailColor
                end
                for player in pairs(savedPlayers) do
                    if type(player.icon_system) == "table" and type(player.icon_system.MakeVisuals) == "function" then
                        pcall(function()
                            player.icon_system:MakeVisuals()
                        end)
                    end
                end
                table.clear(savedPlayers)
                table.clear(savedLabels)
                table.clear(savedTrails)
                table.clear(savedDarts)
                table.clear(labelCache)
                table.clear(trailCache)
            end

            local cleanups = {}
            for index = 1, 2 do
                local function getIconSystem()
                    local player = U.GetPlayer(index)
                    return type(player) == "table" and player.icon_system or nil
                end
                local function getPlayer()
                    return U.GetPlayer(index)
                end
                cleanups[#cleanups + 1] = F.HookObject(getIconSystem, "MakeVisuals", "dw_rainbow_makevisuals_" .. index, afterVisual)
                cleanups[#cleanups + 1] = F.HookObject(getIconSystem, "UpdateImage", "dw_rainbow_updateimage_" .. index, afterVisual)
                cleanups[#cleanups + 1] = F.HookObject(getPlayer, "InitVisuals", "dw_rainbow_initvisuals_" .. index, afterPlayerVisual)
            end

            local accumulated = 0
            local heartbeat = F.Heartbeat(function(dt)
                accumulated += clamp(dt, 0, 0.1)
                if accumulated < 1 / 20 then
                    return
                end
                settings = readSettings()
                phase = (phase + accumulated * settings.speed) % 1
                accumulated = 0
                first = U.Hsv(phase, settings.saturation, settings.value)
                second = U.Hsv((phase + 0.18) % 1, settings.saturation, settings.value)
                for _, player in ipairs(U.GetPlayers()) do
                    paintPlayer(player)
                end
            end)

            for _, player in ipairs(U.GetPlayers()) do
                paintPlayer(player)
            end

            local cleanupsWithRestore = { restore, heartbeat }
            for _, cleanup in ipairs(cleanups) do
                cleanupsWithRestore[#cleanupsWithRestore + 1] = cleanup
            end
            return table.unpack(cleanupsWithRestore)
        end,
    })
end

return RainbowIcon
