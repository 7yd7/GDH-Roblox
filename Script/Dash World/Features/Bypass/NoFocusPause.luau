local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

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

local NoFocusPause = {}

function NoFocusPause.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Focus Pause",
        Default = false,
        Description = "The level keeps running when Roblox loses focus",
        Cheating = false,
        OnEnable = function()
            local saved = setmetatable({}, { __mode = "k" })
            local nextCheck = 0

            local function findConnection(scene)
                if typeof(getconnections) ~= "function" then
                    return nil
                end
                local ok, list = pcall(function()
                    return getconnections(UserInputService.WindowFocusReleased)
                end)
                if not ok or type(list) ~= "table" then
                    return nil
                end
                for _, connection in ipairs(list) do
                    local okFn, fn = pcall(function()
                        return connection.Function
                    end)
                    if okFn and type(fn) == "function" then
                        for index = 1, 12 do
                            local okUpvalue, value = pcall(function()
                                return debug.getupvalue(fn, index)
                            end)
                            if okUpvalue and value == scene then
                                return connection
                            end
                        end
                    end
                end
                return nil
            end

            local function apply(scene, disabled)
                if type(scene) ~= "table" then
                    return
                end
                if disabled then
                    local state = saved[scene]
                    if not state then
                        local connection = findConnection(scene)
                        if connection then
                            local ok, enabled = pcall(function()
                                return connection.Enabled
                            end)
                            state = {
                                connection = connection,
                                enabled = ok and enabled or true,
                            }
                            saved[scene] = state
                        end
                    end
                    if state then
                        pcall(function()
                            state.connection:Disable()
                        end)
                    end
                else
                    local state = saved[scene]
                    if state then
                        if state.enabled then
                            pcall(function()
                                state.connection:Enable()
                            end)
                        else
                            pcall(function()
                                state.connection:Disable()
                            end)
                        end
                    end
                    saved[scene] = nil
                end
            end

            local function restore()
                for scene in pairs(saved) do
                    apply(scene, false)
                end
                table.clear(saved)
            end

            local unwatch = U.WatchLevel(function(_, scene)
                apply(scene, true)
            end)
            local heartbeat = RunService.Heartbeat:Connect(function()
                local now = os.clock()
                if now >= nextCheck then
                    nextCheck = now + 0.5
                    apply(U.GetLevelScene(), true)
                end
            end)
            return {
                restore,
                unwatch,
                function()
                    heartbeat:Disconnect()
                end,
            }
        end,
    })
end

return NoFocusPause
