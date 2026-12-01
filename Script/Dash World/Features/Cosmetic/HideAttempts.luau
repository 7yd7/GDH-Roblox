local RunService = game:GetService("RunService")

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

local HideAttempts = {}

function HideAttempts.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Hide Attempts",
        Default = false,
        Description = "Prevents the native attempts sprite from spawning and hides the current one",
        Cheating = false,
        OnEnable = function()
            local saved = setmetatable({}, { __mode = "k" })
            local function hide(level)
                if type(level) ~= "table" then
                    return
                end
                local attempts = level.attemptsText
                if typeof(attempts) ~= "Instance" then
                    return
                end
                local surface = attempts:FindFirstChild("SurfaceGui")
                if surface and surface:IsA("SurfaceGui") then
                    if saved[surface] == nil then
                        saved[surface] = surface.Enabled
                    end
                    pcall(function()
                        surface.Enabled = false
                    end)
                end
            end
            local function restore()
                for surface, enabled in pairs(saved) do
                    if typeof(surface) == "Instance" then
                        pcall(function()
                            surface.Enabled = enabled
                        end)
                    end
                end
                table.clear(saved)
            end
            local unwatch = U.WatchLevel(hide)
            local nextCheck = 0
            local conn = RunService.Heartbeat:Connect(function()
                local now = os.clock()
                if now >= nextCheck then
                    nextCheck = now + 0.5
                    hide(U.GetLevel())
                end
            end)
            return {
                restore,
                function()
                    conn:Disconnect()
                end,
                unwatch,
                F.SetDataSetting("hideAttempts", true),
                F.SetOption("hideAttempts", true),
                F.HookLevel("spawnAttemptsText", "dw_hide_attempts_spawn", function(nextHook, level, ...)
                    local result = table.pack(nextHook(level, ...))
                    hide(level)
                    return table.unpack(result, 1, result.n)
                end),
            }
        end,
    })
end

return HideAttempts
