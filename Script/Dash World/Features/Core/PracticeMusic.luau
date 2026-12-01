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

local PracticeMusic = {}

function PracticeMusic.Setup(window)
    F.Toggle(window, {
        Name = "Practice Music",
        Default = false,
        Description = "Music always resolves from the level's normal song id",
        OnEnable = function()
            return {
                F.HookLevel("playMusic", "dw_practice_music", function(original, level, songId, offset)
                    local settings = type(level) == "table" and level.levelSettings or nil
                    local forced = type(settings) == "table" and settings.songId or songId
                    return original(level, forced, offset)
                end),
            }
        end,
    })
end

return PracticeMusic
