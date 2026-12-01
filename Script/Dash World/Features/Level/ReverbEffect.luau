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

local ReverbEffect = {}

function ReverbEffect.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Reverb Effect",
        Default = false,
        Description = "Injects a reverb child into the level's sound instances without replacing them",
        Cheating = false,
        OnEnable = function()
            local tagged = setmetatable({}, { __mode = "k" })
            local function apply(sound)
                if typeof(sound) ~= "Instance" or not sound:IsA("Sound") or tagged[sound] then
                    return
                end
                tagged[sound] = true
                local reverb = Instance.new("ReverbSoundEffect")
                reverb.Name = "GDH_DW_Reverb"
                reverb.DecayTime = 1.6
                reverb.Density = 0.6
                reverb.Diffusion = 0.7
                reverb.DryLevel = -4
                reverb.WetLevel = -8
                reverb.Parent = sound
            end
            local watched = setmetatable({}, { __mode = "k" })
            local connections = {}
            local function watch(root)
                if typeof(root) ~= "Instance" or watched[root] then
                    return
                end
                watched[root] = true
                for _, child in ipairs(root:GetDescendants()) do
                    apply(child)
                end
                local ok, connection = pcall(function()
                    return root.DescendantAdded:Connect(function(instance)
                        apply(instance)
                        for _, child in ipairs(instance:GetDescendants()) do
                            apply(child)
                        end
                    end)
                end)
                if ok and connection then
                    connections[#connections + 1] = connection
                end
            end
            local function scan()
                local level = U.GetLevel()
                if type(level) == "table" then
                    watch(level.Folder)
                end
                watch(game:GetService("SoundService"))
            end
            scan()
            local nextScan = 0
            return {
                F.Heartbeat(function()
                    local now = os.clock()
                    if now >= nextScan then
                        nextScan = now + 1
                        scan()
                    end
                end),
                function()
                    for _, connection in ipairs(connections) do
                        pcall(function()
                            connection:Disconnect()
                        end)
                    end
                    table.clear(connections)
                    table.clear(watched)
                end,
                function()
                    for sound in pairs(tagged) do
                        local effect = typeof(sound) == "Instance" and sound:FindFirstChild("GDH_DW_Reverb") or nil
                        if effect then
                            effect:Destroy()
                        end
                    end
                end,
            }
        end,
    })
end

return ReverbEffect
