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

local ShowTotalAttempts = {}

function ShowTotalAttempts.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Show Total Attempts",
        Default = false,
        Description = "Shows the level's stored total attempt count instead of the current attempt",
        Cheating = false,
        OnEnable = function()
            local saved = setmetatable({}, { __mode = "k" })
            local labelCache = setmetatable({}, { __mode = "k" })

            local function storedAttempts(scene)
                if type(scene) ~= "table" then
                    return nil
                end
                local progress = scene._levelProgress
                if type(progress) ~= "table" then
                    return nil
                end
                local attempts = progress.totalAttempts
                if type(attempts) ~= "number" then
                    return nil
                end
                return math.floor(attempts)
            end

            local function labelText(scene)
                local value = storedAttempts(scene)
                if value == nil then
                    return nil
                end
                return "Attempt " .. tostring(value)
            end

            local function update(scene, level)
                if type(level) ~= "table" then
                    return
                end
                local text = labelText(scene)
                if text == nil then
                    return
                end
                local sprite = level.attemptsText
                if typeof(sprite) ~= "Instance" then
                    return
                end
                local labels = labelCache[sprite]
                if type(labels) ~= "table" then
                    labels = {}
                    for _, child in ipairs(sprite:GetDescendants()) do
                        if child:IsA("TextLabel") then
                            if saved[child] == nil then
                                saved[child] = child.Text
                            end
                            labels[#labels + 1] = child
                        end
                    end
                    labelCache[sprite] = labels
                end
                for _, child in ipairs(labels) do
                    if child.Text ~= text then
                        pcall(function()
                            child.Text = text
                        end)
                    end
                end
            end

            local nextUpdate = 0
            local heartbeat = F.Heartbeat(function()
                local now = os.clock()
                if now >= nextUpdate then
                    nextUpdate = now + 0.25
                    update(U.GetLevelScene(), U.GetLevel())
                end
            end)

            local function afterAttempts(nextHook, self, ...)
                local result = table.pack(nextHook(self, ...))
                update(U.GetLevelScene(), U.GetLevel())
                return table.unpack(result, 1, result.n)
            end

            local function restore()
                for label, text in pairs(saved) do
                    if typeof(label) == "Instance" then
                        pcall(function()
                            label.Text = text
                        end)
                    end
                end
                table.clear(saved)
                table.clear(labelCache)
            end

            return {
                restore,
                heartbeat,
                U.HookLevel("updateAttemptsTextVisibility", "dw_show_total_attempts_update", afterAttempts),
                U.HookLevel("spawnAttemptsText", "dw_show_total_attempts_spawn", afterAttempts),
            }
        end,
    })
end

return ShowTotalAttempts
