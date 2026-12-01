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

local AutoPractice = {}

function AutoPractice.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Auto Practice Mode",
        Default = false,
        Description = "Keeps every level instance in practice mode, including after a reset",
        Cheating = false,
        OnEnable = function()
            local saved = setmetatable({}, { __mode = "k" })
            local nextCheck = 0
            local token = {}
            genv.GDH_AUTOPRACTICE_TOKEN = token
            local enableFunctions = U.FindFunctions("enablePractice", "Scene")
            local disableFunctions = U.FindFunctions("disablePractice", "Scene")

            local function remember(object)
                if saved[object] == nil then
                    saved[object] = object._isPracticeEnabled == true or object.isPracticeEnabled == true
                end
            end

            local function apply()
                if genv.GDH_AUTOPRACTICE_TOKEN ~= token then
                    return
                end
                local scene = U.GetLevelScene()
                local level = U.GetLevel()
                if type(scene) == "table" then
                    remember(scene)
                    if scene._isPracticeEnabled ~= true then
                        for _, fn in ipairs(enableFunctions) do
                            pcall(fn, scene)
                        end
                    end
                end
                if type(level) == "table" then
                    remember(level)
                    if level.isPracticeEnabled ~= true and type(level.enablePractice) == "function" then
                        U.Safe(function()
                            level:enablePractice()
                        end)
                    end
                end
            end

            apply()

            local function restoreObject(object, restored)
                if type(object) ~= "table" or restored[object] then
                    return
                end
                restored[object] = true
                if saved[object] == true then
                    return
                end
                if object._isPracticeEnabled == true then
                    for _, fn in ipairs(disableFunctions) do
                        pcall(fn, object)
                    end
                    object._isPracticeEnabled = false
                end
                if object.isPracticeEnabled == true then
                    if type(object.disablePractice) == "function" then
                        U.Safe(function()
                            object:disablePractice()
                        end)
                    else
                        local target = U.GetLevelScene() or object
                        for _, fn in ipairs(disableFunctions) do
                            pcall(fn, target)
                        end
                    end
                    object.isPracticeEnabled = false
                end
            end

            return {
                function()
                    local restored = setmetatable({}, { __mode = "k" })
                    for object in pairs(saved) do
                        restoreObject(object, restored)
                    end
                    restoreObject(U.GetLevelScene(), restored)
                    restoreObject(U.GetLevel(), restored)
                    if genv.GDH_AUTOPRACTICE_TOKEN == token then
                        genv.GDH_AUTOPRACTICE_TOKEN = nil
                    end
                    table.clear(saved)
                end,
                U.WatchLevel(apply),
                U.OnReset(function()
                    apply()
                end),
                F.Heartbeat(function()
                    local now = os.clock()
                    if now >= nextCheck then
                        nextCheck = now + 0.5
                        apply()
                    end
                end),
                function()
                    if genv.GDH_AUTOPRACTICE_TOKEN == token then
                        genv.GDH_AUTOPRACTICE_TOKEN = nil
                    end
                end,
            }
        end,
    })
end

return AutoPractice
