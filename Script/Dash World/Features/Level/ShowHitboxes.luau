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

local ShowHitboxes = {}

function ShowHitboxes.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Show Hitboxes",
        Default = false,
        Description = "Uses the level's native hitbox renderers for both players and objects",
        Cheating = false,
        OnEnable = function()
            local states = setmetatable({}, { __mode = "k" })
            local shown = setmetatable({}, { __mode = "k" })
            local function save(level)
                if type(level) ~= "table" or states[level] then
                    return
                end
                states[level] = {
                    hitboxes = level.showHitboxes == true,
                    trail = level.showHitboxTrail == true,
                    onDeath = level.showHitboxesOnDeath == true,
                }
            end
            local function apply(level)
                if type(level) ~= "table" then
                    return
                end
                save(level)
                pcall(function()
                    if type(level.setShowHitboxes) == "function" then
                        level:setShowHitboxes(true)
                    end
                    if type(level.setShowHitboxTrail) == "function" then
                        level:setShowHitboxTrail(true)
                    end
                    if type(level.showPlayerHitboxes) == "function" then
                        level:showPlayerHitboxes()
                    end
                end)
            end
            local restore = function()
                for level, state in pairs(states) do
                    if type(level) == "table" then
                        pcall(function()
                            if type(level.setShowHitboxes) == "function" then
                                level:setShowHitboxes(false)
                            end
                            if type(level.setShowHitboxTrail) == "function" then
                                level:setShowHitboxTrail(false)
                            end
                            if type(level.removePlayerHitboxes) == "function" then
                                level:removePlayerHitboxes()
                            end
                            if type(level.clearHitboxTrail) == "function" then
                                level:clearHitboxTrail()
                            end
                            for object in pairs(shown[level] or {}) do
                                if type(object) == "table" and type(level.removeObjectHitbox) == "function" then
                                    level:removeObjectHitbox(object)
                                end
                            end
                            if state.hitboxes and type(level.setShowHitboxes) == "function" then
                                level:setShowHitboxes(true)
                            end
                            if state.trail and type(level.setShowHitboxTrail) == "function" then
                                level:setShowHitboxTrail(true)
                            end
                            level.showHitboxesOnDeath = state.onDeath
                        end)
                    end
                end
                table.clear(states)
                table.clear(shown)
            end
            local nextCheck = 0
            return {
                U.WatchLevel(apply),
                F.Heartbeat(function()
                    local now = os.clock()
                    if now < nextCheck then
                        return
                    end
                    nextCheck = now + 0.25
                    local level = U.GetLevel()
                    if type(level) ~= "table" or type(level.GameObjects) ~= "table" or type(level.showObjectHitbox) ~= "function" then
                        return
                    end
                    save(level)
                    if level.showHitboxes ~= true and type(level.setShowHitboxes) == "function" then
                        pcall(function()
                            level:setShowHitboxes(true)
                        end)
                    end
                    if level.showHitboxTrail ~= true and type(level.setShowHitboxTrail) == "function" then
                        pcall(function()
                            level:setShowHitboxTrail(true)
                        end)
                    end
                    local objects = shown[level]
                    if type(objects) ~= "table" then
                        objects = {}
                        shown[level] = objects
                    end
                    for object, data in pairs(level.GameObjects) do
                        if type(data) == "table" and not objects[object] then
                            local ok, tagged = pcall(function()
                                return type(data) == "table" and type(data.HasTag) == "function" and data:HasTag("HasHitbox")
                            end)
                            if ok and tagged then
                                objects[object] = true
                                pcall(function()
                                    level:showObjectHitbox(object)
                                end)
                            end
                        end
                    end
                end),
                restore,
            }
        end,
    })
end

return ShowHitboxes
