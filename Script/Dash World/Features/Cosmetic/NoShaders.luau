local Lighting = game:GetService("Lighting")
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

local NoShaders = {}

local neutral = {
    ccSat = 0,
    ccContr = 0,
    ccBright = 0,
    ccTint = Color3.new(1, 1, 1),
    bInt = 1,
    bSize = 0,
    bThres = 4,
    blSize = 0,
}

local lightingFields = {
    { neutral.ccSat, function() return Lighting.ColorCorrection.Saturation end, function(value) Lighting.ColorCorrection.Saturation = value end },
    { neutral.ccContr, function() return Lighting.ColorCorrection.Contrast end, function(value) Lighting.ColorCorrection.Contrast = value end },
    { neutral.ccBright, function() return Lighting.ColorCorrection.Brightness end, function(value) Lighting.ColorCorrection.Brightness = value end },
    { neutral.ccTint, function() return Lighting.ColorCorrection.TintColor end, function(value) Lighting.ColorCorrection.TintColor = value end },
    { neutral.bInt, function() return Lighting.Bloom.Intensity end, function(value) Lighting.Bloom.Intensity = value end },
    { neutral.bSize, function() return Lighting.Bloom.Size end, function(value) Lighting.Bloom.Size = value end },
    { neutral.bThres, function() return Lighting.Bloom.Threshold end, function(value) Lighting.Bloom.Threshold = value end },
    { neutral.blSize, function() return Lighting.Blur.Size end, function(value) Lighting.Blur.Size = value end },
}

function NoShaders.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No Shaders",
        Default = false,
        Description = "Bloom, blur and color correction are held at neutral values",
        Cheating = false,
        OnEnable = function()
            local saved = setmetatable({}, { __mode = "k" })
            local savedLighting = {}
            for index, field in ipairs(lightingFields) do
                savedLighting[index] = U.Safe(field[2])
            end
            local hooks = {}
            local function applyNeutral()
                for _, field in ipairs(lightingFields) do
                    pcall(field[3], field[1])
                end
            end
            local function remember(level)
                if type(level) ~= "table" or type(level.ShaderManager) ~= "table" then
                    return
                end
                local manager = level.ShaderManager
                if saved[level] == nil and type(manager.getShaderState) == "function" then
                    local ok, state = pcall(function()
                        return manager:getShaderState()
                    end)
                    if ok and type(state) == "table" then
                        saved[level] = table.clone(state)
                    end
                end
                applyNeutral()
            end
            hooks[#hooks + 1] = function()
                for index, field in ipairs(lightingFields) do
                    local value = savedLighting[index]
                    if value ~= nil then
                        pcall(field[3], value)
                    end
                end
                table.clear(savedLighting)
                for level, state in pairs(saved) do
                    local manager = type(level) == "table" and level.ShaderManager or nil
                    if type(manager) == "table" and type(manager.loadShaderState) == "function" then
                        pcall(function()
                            manager:loadShaderState(state)
                        end)
                    end
                end
                table.clear(saved)
            end
            hooks[#hooks + 1] = U.WatchLevel(remember)
            for _, name in ipairs({ "updateBloom", "updateBlur", "updateColorCorrection" }) do
                hooks[#hooks + 1] = F.HookShader(name, "dw_noshader_" .. name, function()
                    return U.BLOCK
                end)
            end
            hooks[#hooks + 1] = F.ApplyToLevel({ isBgEffectEnabled = false })
            return hooks
        end,
    })
end

return NoShaders
