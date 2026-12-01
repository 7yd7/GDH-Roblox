local F = nil
local function load()
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
    local import = genv.Import
    F = import and import("Dash World/Features/DWFactory.luau") or F
end
load()

local MacroBuff = {}

function MacroBuff.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Macro Buff",
        Default = false,
        Description = "Raises macro size and validation limits",
        OnEnable = function()
            local targets = {}
            local function add(fn, values)
                if type(fn) == "function" and type(values) == "table" then
                    targets[#targets + 1] = { fn = fn, values = values }
                end
            end

            local okDecode, decode = pcall(function()
                return require(game.ReplicatedStorage.UserInterface.util.decodeMacro)
            end)
            if okDecode then
                add(decode, {
                    [11184816] = 55924080,
                    [5592408] = 27962040,
                    [4194304] = 20971520,
                })
            end

            local okValidate, validate = pcall(function()
                return require(game.ReplicatedStorage.Shared.Classes.Level.validateMacro)
            end)
            if okValidate and type(validate) == "function" then
                add(validate, { [4194304] = 20971520 })
                if type(debug) == "table" and type(debug.getupvalue) == "function" then
                    local headers = debug.getupvalue(validate, 1)
                    add(headers, { [1000000] = 5000000 })
                end
            end

            local changed = {}
            for _, entry in ipairs(targets) do
                local okList, constants = pcall(function()
                    return debug.getconstants(entry.fn)
                end)
                if okList and type(constants) == "table" then
                    for index = 1, #constants do
                        local value = constants[index]
                        local replacement = entry.values[value]
                        if type(replacement) == "number" then
                            local okSet = pcall(function()
                                debug.setconstant(entry.fn, index, replacement)
                            end)
                            if okSet then
                                changed[#changed + 1] = {
                                    fn = entry.fn,
                                    index = index,
                                    value = value,
                                }
                            end
                        end
                    end
                end
            end

            return function()
                for index = #changed, 1, -1 do
                    local record = changed[index]
                    pcall(function()
                        debug.setconstant(record.fn, record.index, record.value)
                    end)
                    changed[index] = nil
                end
            end
        end,
    })
end

return MacroBuff
