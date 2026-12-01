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

local SmoothEditorTrail = {}

function SmoothEditorTrail.Setup(window)
    if not U or not F then
        return
    end
    F.Toggle(window, {
        Name = "Smooth Editor Trail",
        Default = false,
        Description = "Interpolates editor trail samples for smoother rendering",
        OnEnable = function()
            local ok, trail = pcall(function()
                return require(game.ReplicatedStorage.Shared.Classes.Level.PlayerHitboxTrail)
            end)
            if not ok or type(trail) ~= "table" or type(trail.record) ~= "function" then
                return function() end
            end

            local states = setmetatable({}, { __mode = "k" })

            local function lerpVector(from, to, alpha)
                if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
                    return to
                end
                return from:Lerp(to, alpha)
            end

            local function lerpNumber(from, to, alpha)
                if type(from) ~= "number" or type(to) ~= "number" then
                    return to or 0
                end
                return from + (to - from) * alpha
            end

            local function readSize(entry)
                if type(entry) ~= "table" then
                    return nil
                end
                local success, size = pcall(function()
                    return entry:GetSize()
                end)
                if success and typeof(size) == "Vector3" then
                    return size
                end
                return nil
            end

            local function readRotation(entry)
                if type(entry) ~= "table" then
                    return 0
                end
                if type(entry.getWorldRotation) == "function" then
                    local success, rotation = pcall(function()
                        return entry:getWorldRotation()
                    end)
                    if success and type(rotation) == "number" then
                        return rotation
                    end
                end
                return type(entry.rotation) == "number" and entry.rotation or 0
            end

            local function proxy(entry, position, rotation, size)
                local copy = table.clone(entry)
                copy.position = position
                copy.rotation = rotation
                copy.getWorldRotation = function()
                    return rotation
                end
                copy.GetSize = function()
                    return size
                end
                return copy
            end

            local unhook = U.Hook(trail, "record", "dw_creator_smooth_trail", function(nextHook, self, players, tick, views, isPlayer)
                local level = U.GetLevel()
                if type(level) ~= "table" or level.__is_editing ~= true
                    or type(tick) ~= "number" or type(players) ~= "table" then
                    return nextHook(self, players, tick, views, isPlayer)
                end

                local current = states[self]
                if type(current) ~= "table" then
                    current = {}
                    states[self] = current
                end

                local frames = {}
                for index = 1, 2 do
                    local entry = players[index]
                    local view = type(views) == "table" and views[index] or nil
                    if type(entry) == "table" and entry.object_ptr ~= nil
                        and type(view) == "table" and type(view.root) == "table"
                        and view.root.Parent == entry.object_ptr then
                        local size = readSize(entry)
                        local rotation = readRotation(entry)
                        local previous = current[index]
                        if type(previous) == "table" and previous.object_ptr == entry.object_ptr
                            and tick > previous.tick and tick - previous.tick <= 8
                            and typeof(entry.position) == "Vector3" and size ~= nil and previous.size ~= nil then
                            local span = tick - previous.tick
                            for step = 1, span - 1 do
                                local frameTick = previous.tick + step
                                local alpha = step / span
                                local frame = frames[frameTick]
                                if type(frame) ~= "table" then
                                    frame = {}
                                    frames[frameTick] = frame
                                end
                                frame[index] = proxy(
                                    entry,
                                    lerpVector(previous.position, entry.position, alpha),
                                    lerpNumber(previous.rotation, rotation, alpha),
                                    lerpVector(previous.size, size, alpha)
                                )
                            end
                        end
                        current[index] = {
                            tick = tick,
                            object_ptr = entry.object_ptr,
                            position = entry.position,
                            rotation = rotation,
                            size = size,
                        }
                    else
                        current[index] = nil
                    end
                end

                local ticks = {}
                for frameTick in pairs(frames) do
                    ticks[#ticks + 1] = frameTick
                end
                table.sort(ticks)
                for _, frameTick in ipairs(ticks) do
                    local sample = table.clone(players)
                    for index, value in pairs(frames[frameTick]) do
                        sample[index] = value
                    end
                    nextHook(self, sample, frameTick, views, isPlayer)
                end
                return nextHook(self, players, tick, views, isPlayer)
            end)

            return function()
                unhook()
                table.clear(states)
            end
        end,
    })
end

return SmoothEditorTrail
