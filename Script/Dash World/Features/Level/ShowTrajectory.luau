local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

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

local ShowTrajectory = {}

local SHARED_PLAYER_TABLES = {
    level_ptr = true,
    icon_system = true,
    animator = true,
    animationStateManager = true,
    streakTrails = true,
    dash_particles = true,
    fire_particles = true,
    dartTrail = true,
}

local JUMP_COLOR = Color3.fromRGB(233, 0, 255)
local NORMAL_COLOR = Color3.fromRGB(0, 255, 255)
local OUTER_HITBOX_COLOR = Color3.fromRGB(255, 0, 0)
local INNER_HITBOX_COLOR = Color3.fromRGB(0, 63, 255)
local LINE_THICKNESS = 2
local MERGE_ANGLE_COS = math.cos(math.rad(1.0))

local function getPhysicsModule()
    local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
    local classes = sharedFolder and sharedFolder:FindFirstChild("Classes")
    local levelFolder = classes and classes:FindFirstChild("Level")
    local physicsMod = levelFolder and levelFolder:FindFirstChild("Physics")
    if physicsMod and physicsMod:IsA("ModuleScript") then
        local ok, mod = pcall(require, physicsMod)
        if ok and type(mod) == "table" then
            return mod
        end
    end
    return nil
end

local function copyPlayerInto(src, dst, proxyLevel)
    local mt = getmetatable(src)
    if mt and getmetatable(dst) ~= mt then
        setmetatable(dst, mt)
    end
    for k, v in pairs(src) do
        local tv = typeof(v)
        if tv == "table" then
            if SHARED_PLAYER_TABLES[k] then
                dst[k] = v
            else
                local existing = dst[k]
                if type(existing) == "table" then
                    table.clear(existing)
                    for tk, tvVal in pairs(v) do
                        existing[tk] = tvVal
                    end
                else
                    dst[k] = table.clone(v)
                end
            end
        elseif tv ~= "function" then
            dst[k] = v
        end
    end
    dst.level_ptr = proxyLevel
    dst.isHidden = true
    dst.dartTrail = nil
    dst.streakTrails = nil
    dst._inGameplayFrame = false
    dst.died = false
end

local function noop() end

local function updateProxyLevel(proxy, realLevel, stepMultiplier: number)
    local baseTick = tonumber(realLevel.tick_rate) or (1 / 240)
    proxy._isHeadless = true
    proxy.ignoreDamage = false
    proxy.tick_rate = baseTick * stepMultiplier
    proxy.noteGhostInputChange = noop
    proxy.died = noop
    proxy.complete = noop
    proxy.destroyObject = noop
    proxy.triggerObject = noop
    local mt = getmetatable(proxy)
    if not mt or mt.__index ~= realLevel then
        setmetatable(proxy, { __index = realLevel })
    end
end

local function stepSimPlayer(sim, proxyLevel, physicsMod, noCollisions: boolean)
    if not sim.isJumping and sim._isDashing then
        if type(sim.StopDash) == "function" then
            sim:StopDash()
        end
    end

    if physicsMod and not sim._inGameplayFrame and (sim.gameplayFrame or 0) ~= 0 then
        physicsMod.setGameplayFrame(sim.gameplayFrame)
        sim.position = physicsMod.toLocalVector3(sim.position)
        sim._inGameplayFrame = true
    end

    sim:TickInput()

    sim.lastSteepness = sim.steepness
    sim.lastIsOnGround = sim.isOnGround
    sim.lastIsHittingHead = sim.isHittingHead
    sim.lastIsSlidingAsDart = sim.isSlidingAsDart
    sim.isBlockingTop = false
    sim.isBlockingBottom = false
    sim.isBlockingLeft = false
    sim.isBlockingRight = false
    sim.isTopMoving = false
    sim.isBottomMoving = false
    sim.isLeftMoving = false
    sim.isRightMoving = false
    sim.steepness = 0
    sim.isGroundGrip = false
    sim.isOnGround = false
    sim.isHittingHead = false
    sim.isSlidingAsDart = false
    sim._groundMaterial = 0
    sim._headMaterial = 0

    local preVelY = (sim.velocityY or 0) * (sim.gravity or 1)
    sim:TickMovement()
    sim._landingVelocity = math.min(preVelY, (sim.velocityY or 0) * (sim.gravity or 1))

    if not noCollisions then
        sim:TickCollision()
    end

    if physicsMod and sim._inGameplayFrame then
        sim.position = physicsMod.toWorldVector3(sim.position)
        physicsMod.setGameplayFrame(0)
        sim._inGameplayFrame = false
    end

    local deathY = proxyLevel.levelYDeathBarrier
    if type(deathY) == "number" and sim.position.Y >= deathY then
        sim:kill()
    end
end

local function createOverlayGui(): ScreenGui
    local gui = Instance.new("ScreenGui")
    gui.Name = "GDH_TrajectoryOverlay"
    gui.IgnoreGuiInset = true
    pcall(function()
        (gui :: any).ScreenInsets = Enum.ScreenInsets.None
    end)
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 1
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

    local okCore, coreGui = pcall(function()
        return game:GetService("CoreGui")
    end)
    if okCore and coreGui then
        local okParent = pcall(function()
            gui.Parent = coreGui
        end)
        if okParent and gui.Parent == coreGui then
            return gui
        end
    end

    local player = Players.LocalPlayer
    local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
    if playerGui then
        gui.Parent = playerGui
    end
    return gui
end

function ShowTrajectory.Setup(window)
    if not F then
        return
    end

    F.Toggle(window, {
        Name = "Show Trajectory",
        Default = false,
        Description = "Draws the predicted paths of the player for holding or releasing jump",
        Cheating = true,
        Settings = {
            {
                Kind = "Int",
                Text = "Iterations",
                Key = "iterations",
                Min = 10,
                Max = 1000,
                Default = 150,
                Increment = 10,
            },
            {
                Kind = "Int",
                Text = "Inaccuracy Multiplier",
                Key = "step_multiplier",
                Min = 1,
                Max = 10,
                Default = 3,
                Increment = 1,
            },
            {
                Kind = "Toggle",
                Text = "Disable Collisions",
                Key = "no_collisions",
                Default = false,
            },
        },
        OnEnable = function()
            local overlay = createOverlayGui()

            local linePool = {}
            local lineUsed = 0

            local boxPool = {}
            local boxUsed = 0

            local function acquireLine(): Frame
                lineUsed += 1
                local frame = linePool[lineUsed]
                if frame then
                    frame.Visible = true
                    return frame
                end

                local f = Instance.new("Frame")
                f.Name = "Seg"
                f.AnchorPoint = Vector2.new(0.5, 0.5)
                f.BorderSizePixel = 0
                f.ZIndex = 1
                f.Parent = overlay
                linePool[lineUsed] = f
                return f
            end

            local overlayOrigin = Vector2.zero

            local function setLine2D(frame: Frame, a: Vector2, b: Vector2, color: Color3)
                local dx = b.X - a.X
                local dy = b.Y - a.Y
                local len = math.sqrt(dx * dx + dy * dy)
                if len < 0.5 then
                    frame.Visible = false
                    return
                end
                frame.Position = UDim2.fromOffset((a.X + b.X) * 0.5 - overlayOrigin.X, (a.Y + b.Y) * 0.5 - overlayOrigin.Y)
                frame.Size = UDim2.fromOffset(len + LINE_THICKNESS, LINE_THICKNESS)
                frame.Rotation = math.deg(math.atan2(dy, dx))
                frame.BackgroundColor3 = color
            end

            local function drawBox2D(cam: Camera, pos: Vector3, worldSize: number, color: Color3)
                if worldSize <= 0 then
                    return
                end
                local half = worldSize * 0.5
                local tl, visA = cam:WorldToViewportPoint(Vector3.new(pos.X - half, pos.Y + half, pos.Z))
                local br, visB = cam:WorldToViewportPoint(Vector3.new(pos.X + half, pos.Y - half, pos.Z))
                if (not visA and not visB) or tl.Z <= 0 or br.Z <= 0 then
                    return
                end

                local w = math.abs(br.X - tl.X)
                local h = math.abs(br.Y - tl.Y)
                if w < 1 or h < 1 then
                    return
                end

                boxUsed += 1
                local entry = boxPool[boxUsed]
                if not entry then
                    local f = Instance.new("Frame")
                    f.Name = "Box"
                    f.AnchorPoint = Vector2.new(0.5, 0.5)
                    f.BackgroundTransparency = 1
                    f.BorderSizePixel = 0
                    f.ZIndex = 2
                    f.Parent = overlay

                    local stroke = Instance.new("UIStroke")
                    stroke.Thickness = 1.5
                    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
                    stroke.Parent = f

                    entry = { frame = f, stroke = stroke }
                    boxPool[boxUsed] = entry
                end

                entry.frame.Visible = true
                entry.frame.Position = UDim2.fromOffset((tl.X + br.X) * 0.5 - overlayOrigin.X, (tl.Y + br.Y) * 0.5 - overlayOrigin.Y)
                entry.frame.Size = UDim2.fromOffset(w, h)
                entry.stroke.Color = color
            end

            local function hideUnused()
                for i = lineUsed + 1, #linePool do
                    linePool[i].Visible = false
                end
                for i = boxUsed + 1, #boxPool do
                    boxPool[i].frame.Visible = false
                end
            end

            local function getSetting(key, default)
                if U and type(U.GetSetting) == "function" then
                    return U.GetSetting("Show Trajectory", key, default)
                end
                return default
            end

            local proxyCache = {}
            local simJumpCache = {}
            local simNormalCache = {}

            local function simulatePath(
                cam: Camera,
                proxy,
                sim,
                srcPlayer,
                isJumpInput: boolean,
                iterations: number,
                noCollisions: boolean,
                lineColor: Color3,
                physicsMod
            )
                copyPlayerInto(srcPlayer, sim, proxy)

                if isJumpInput then
                    sim.isJumping = true
                    sim.jumpsInRow = 0
                else
                    sim.isJumping = false
                    sim.didJump = false
                end

                local points = table.create(iterations + 1)
                points[1] = sim.position
                local count = 1
                local lastDir: Vector3? = nil

                local ok = pcall(function()
                    for _ = 1, iterations do
                        if sim.died then
                            break
                        end
                        local prevPos = sim.position
                        stepSimPlayer(sim, proxy, physicsMod, noCollisions)
                        local nextPos = sim.position
                        local delta = nextPos - prevPos
                        local len = delta.Magnitude
                        if len > 1e-5 then
                            local dir = delta / len
                            if count >= 2 and lastDir and dir:Dot(lastDir) >= MERGE_ANGLE_COS then
                                points[count] = nextPos
                            else
                                count += 1
                                points[count] = nextPos
                                lastDir = dir
                            end
                        end
                    end
                end)

                if not ok then
                    return
                end

                if count >= 2 then
                    local prevScreen, prevVis = cam:WorldToViewportPoint(points[1])
                    for i = 2, count do
                        local curScreen, curVis = cam:WorldToViewportPoint(points[i])
                        if (prevVis or curVis) and prevScreen.Z > 0 and curScreen.Z > 0 then
                            local seg = acquireLine()
                            setLine2D(seg, Vector2.new(prevScreen.X, prevScreen.Y), Vector2.new(curScreen.X, curScreen.Y), lineColor)
                        end
                        prevScreen = curScreen
                        prevVis = curVis
                    end
                end

                local okSize, pSize = pcall(function()
                    return sim:GetSize()
                end)
                local size = if okSize and type(pSize) == "number" then pSize else 1
                if sim.gamemode == 5 then
                    size *= 0.33
                end
                drawBox2D(cam, sim.position, size, OUTER_HITBOX_COLOR)
                drawBox2D(cam, sim.position, size * 0.25, INNER_HITBOX_COLOR)
            end

            local physicsMod = getPhysicsModule()

            local renderConn = RunService.RenderStepped:Connect(function()
                lineUsed = 0
                boxUsed = 0
                overlayOrigin = overlay.AbsolutePosition

                local cam = workspace.CurrentCamera
                if not cam then
                    hideUnused()
                    return
                end

                if not physicsMod then
                    physicsMod = getPhysicsModule()
                end

                local level = U and U.GetLevel and U.GetLevel() or nil
                if type(level) ~= "table"
                    or level._isDestroyed
                    or level._isDestroying
                    or level.dead
                    or level.completed
                    or type(level.Players) ~= "table"
                then
                    hideUnused()
                    return
                end

                local iterations = math.clamp(math.floor(tonumber(getSetting("iterations", 150)) or 150), 10, 1000)
                local stepMult = math.clamp(math.floor(tonumber(getSetting("step_multiplier", 3)) or 3), 1, 10)
                local effectiveIterations = math.max(1, math.floor(iterations / stepMult))
                local noCollisions = getSetting("no_collisions", false) == true

                updateProxyLevel(proxyCache, level, stepMult)

                for _, player in ipairs(level.Players) do
                    if type(player) == "table" and not player.died and not player._isDisappearing and player.object_ptr then
                        simulatePath(cam, proxyCache, simJumpCache, player, true, effectiveIterations, noCollisions, JUMP_COLOR, physicsMod)
                        simulatePath(cam, proxyCache, simNormalCache, player, false, effectiveIterations, noCollisions, NORMAL_COLOR, physicsMod)
                    end
                end

                hideUnused()
            end)

            return {
                function()
                    if renderConn then
                        renderConn:Disconnect()
                        renderConn = nil
                    end
                    if overlay then
                        overlay:Destroy()
                    end
                end,
            }
        end,
    })
end

return ShowTrajectory
