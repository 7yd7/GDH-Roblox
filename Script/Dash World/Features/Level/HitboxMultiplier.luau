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

local HitboxMultiplier = {}

function HitboxMultiplier.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Hitbox Multiplier",
        Default = false,
        Cheating = true,
        Description = "Scales hitbox collisions, including spikes and other hazards",

        Settings = {
            { Kind = "Float", Text = "Solid Multiplier", Key = "solid_multiplier", Min = 0, Max = 10, Default = 1, Increment = 0.05, Precision = 2, Suffix = "x" },
            { Kind = "Float", Text = "Hazard Multiplier", Key = "hazard_multiplier", Min = 0, Max = 10, Default = 1, Increment = 0.05, Precision = 2, Suffix = "x" },
        },
        OnEnable = function()
            local function read()
                return {
                    solid = math.clamp(U.GetSetting("Hitbox Multiplier", "solid_multiplier", 1), 0, 10),
                    hazard = math.clamp(U.GetSetting("Hitbox Multiplier", "hazard_multiplier", 1), 0, 10),
                }
            end
            local current = read()
            local hazards = {}
            local scaleFor
            local renderSizes = setmetatable({}, { __mode = "k" })
            local partSizes = setmetatable({}, { __mode = "k" })
            local readyLevel = nil
            local readyAt = 0
            local scannedLevel = nil

            local function beginLoad(level)
                if readyLevel ~= level then
                    readyLevel = level
                    readyAt = os.clock() + 0.4
                    scannedLevel = nil
                end
            end

            local function isReady(level)
                return readyLevel == level and os.clock() >= readyAt
            end

            local function restoreRender()
                for state, original in pairs(renderSizes) do
                    if type(state) == "table" and typeof(original) == "Vector3" then
                        pcall(function()
                            state.size = original
                        end)
                    end
                end
                for part, size in pairs(partSizes) do
                    if typeof(part) == "Instance" and typeof(size) == "Vector3" then
                        pcall(function()
                            part.Size = size
                        end)
                    end
                end
                table.clear(renderSizes)
                table.clear(partSizes)
            end

            local function scaleRender(level, object)
                if type(level) ~= "table" or type(level._hitboxRenderState) ~= "table" then
                    return
                end
                local state = level._hitboxRenderState[object]
                if type(state) ~= "table" then
                    return
                end
                local hitbox = level._objectHitboxes[object]
                local data = hitbox and level._hitboxData[hitbox] or nil
                local scale = scaleFor(data)
                local target = nil
                if type(data) == "table" then
                    local ok, size = pcall(function()
                        return data:GetSize()
                    end)
                    if ok and typeof(size) == "Vector3" then
                        target = size
                    end
                end
                if target == nil and hitbox and typeof(hitbox.Size) == "Vector3" then
                    target = Vector3.new(hitbox.Size.X * scale, hitbox.Size.Y * scale, hitbox.Size.Z)
                end
                if target == nil then
                    return
                end
                if renderSizes[state] == nil and typeof(state.size) == "Vector3" then
                    renderSizes[state] = state.size
                end
                state.size = target
                local part = state.part
                if typeof(part) == "Instance" then
                    if partSizes[part] == nil then
                        local ok, size = pcall(function()
                            return part.Size
                        end)
                        if ok and typeof(size) == "Vector3" then
                            partSizes[part] = size
                        end
                    end
                    pcall(function()
                        part.Size = target
                    end)
                end
            end

            local function getObject()
                local level = U.GetLevel()
                if type(level) ~= "table" or type(level.GameObjects) ~= "table" then
                    return nil
                end
                for _, data in pairs(level.GameObjects) do
                    if type(data) == "table" and type(data.HasTag) == "function" then
                        local ok, tagged = pcall(function()
                            return data:HasTag("HasHitbox")
                        end)
                        if ok and tagged then
                            return data
                        end
                    end
                end
                return nil
            end

            local rawGetSize = nil
            local source = getObject()
            local proto = source and U.Proto(source) or nil
            if type(proto) == "table" and type(proto.GetSize) == "function" then
                rawGetSize = proto.GetSize
            end

            local function originalSize(object)
                if type(rawGetSize) == "function" then
                    local ok, size = pcall(rawGetSize, object)
                    if ok and typeof(size) == "Vector3" then
                        return size
                    end
                end
                local ok, size = pcall(function()
                    return object:GetSize()
                end)
                if ok and typeof(size) == "Vector3" then
                    return size
                end
                return nil
            end

            scaleFor = function(object)
                if type(object) == "table" and type(object.HasTag) == "function" then
                    local ok, tagged = pcall(function()
                        return object:HasTag("Hazard")
                    end)
                    if ok and tagged then
                        return current.hazard
                    end
                end
                return current.solid
            end

            local function scaledSize(size, scale)
                if typeof(size) ~= "Vector3" then
                    return size
                end
                return Vector3.new(size.X * scale, size.Y * scale, size.Z)
            end

            local function scanLevel(level)
                if scannedLevel == level then
                    return
                end
                table.clear(hazards)
                if type(level) ~= "table" or type(level._hitboxData) ~= "table" or type(level._hitboxGeometry) ~= "table" then
                    return
                end
                local ticks = rawget(level, "runtimeTicks") or rawget(level, "ticks") or 0
                if type(ticks) ~= "number" or ticks <= 0 then
                    if readyLevel == level then
                        readyAt = os.clock() + 0.4
                    end
                    return
                end
                if readyLevel ~= level then
                    beginLoad(level)
                end
                if not isReady(level) then
                    return
                end
                for hitbox, object in pairs(level._hitboxData) do
                    if type(object) == "table" and type(object.HasTag) == "function" then
                        local ok, tagged = pcall(function()
                            return object:HasTag("Hazard")
                        end)
                        if ok and tagged then
                            local geometry = level._hitboxGeometry[hitbox]
                            if type(geometry) == "table" and typeof(geometry[1]) == "Vector3" then
                                local size = originalSize(object)
                                if size then
                                    hazards[#hazards + 1] = {
                                        geometry = geometry,
                                        size = size,
                                    }
                                end
                            end
                        end
                    end
                end
                scannedLevel = level
            end

            local unhookSize = F.HookObject(getObject, "GetSize", "dw_hbm_get_size", function(nextHook, object, ...)
                local result = table.pack(nextHook(object, ...))
                if not isReady(U.GetLevel()) then
                    return table.unpack(result, 1, result.n)
                end
                if typeof(result[1]) == "Vector3" then
                    result[1] = scaledSize(result[1], scaleFor(object))
                end
                return table.unpack(result, 1, result.n)
            end)

            local unhookVisual = U.HookLevel("updateHitbox", "dw_hbm_update_hitbox", function(nextHook, self, object, ...)
                local results = table.pack(nextHook(self, object, ...))
                if isReady(self) then
                    scaleRender(self, object)
                end
                return table.unpack(results, 1, results.n)
            end)

            local unwatch = U.WatchLevel(function(level)
                beginLoad(level)
                scanLevel(level)
            end)
            local unreset = U.OnReset(function(level)
                readyLevel = nil
                scannedLevel = nil
                scanLevel(level)
            end)
            local unresetOptions = U.HookLevel("resetOptions", "dw_hbm_reset_options", function(nextHook, self, ...)
                local results = table.pack(nextHook(self, ...))
                readyLevel = nil
                scannedLevel = nil
                scanLevel(self)
                return table.unpack(results, 1, results.n)
            end)

            local nextCheck = 0
            local heartbeat = F.Heartbeat(function()
                scanLevel(U.GetLevel())
                local wanted = read()
                if wanted.solid ~= current.solid or wanted.hazard ~= current.hazard then
                    current = wanted
                end
                local now = os.clock()
                if now < nextCheck then
                    return
                end
                nextCheck = now + 0.03
                local player = U.GetPlayer()
                if type(player) ~= "table" or player.died then
                    return
                end
                local okPosition, position = pcall(function()
                    return player:getWorldPosition()
                end)
                if not okPosition or typeof(position) ~= "Vector3" then
                    return
                end
                local okPlayerSize, playerSize = pcall(function()
                    return player:GetSize()
                end)
                if not okPlayerSize or type(playerSize) ~= "number" then
                    playerSize = 1
                end
                local scale = current.hazard
                for index = 1, #hazards do
                    local hazard = hazards[index]
                    local center = hazard.geometry[1]
                    local size = hazard.size
                    local halfWidth = size.X * scale * 0.5 + playerSize * 0.5
                    local halfHeight = size.Y * scale * 0.5 + playerSize * 0.5
                    if math.abs(position.X - center.X) <= halfWidth and math.abs(position.Y - center.Y) <= halfHeight then
                        pcall(function()
                            player:kill()
                        end)
                        return
                    end
                end
            end)

            local level = U.GetLevel()
            beginLoad(level)
            scanLevel(level)
            return {
                restoreRender,
                unhookSize,
                unhookVisual,
                unwatch,
                unreset,
                unresetOptions,
                heartbeat,
            }
        end,
    })
end

return HitboxMultiplier
