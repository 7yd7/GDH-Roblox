local U = nil
local F = nil
local function load()
    local genv = (typeof(getgenv) == "function" and getgenv())
        or (typeof(_G) == "table" and _G)
        or (typeof(shared) == "table" and shared)
        or {}
    local import = genv.Import
    U = import and import("Dash World/Features/DWUtil.luau") or U
    F = import and import("Dash World/Features/DWFactory.luau") or F
end
load()

local MusicCustomizer = {}

function MusicCustomizer.Setup(window)
    F.Toggle(window, {
        Name = "Music Customizer",
        Default = false,
        Description = "Forces the chosen song id through the game's own song library",
        Settings = {
            {
                Kind = "Int",
                Text = "Song Id",
                Key = "songId",
                Min = 1,
                Max = 1000000000,
                Default = 5852672,
                Increment = 1,
            },
        },
        OnEnable = function()
            local function getSongId()
                local value = U.GetSetting("Music Customizer", "songId", 5852672)
                if type(value) ~= "number" or value < 1 then
                    return 5852672
                end
                return math.floor(value)
            end
            local library = U.Safe(function()
                return require(game.ReplicatedStorage.Shared.Singletons.SongLibrary)
            end)
            local savedSongs = setmetatable({}, { __mode = "k" })
            local restore = function()
                for level, id in pairs(savedSongs) do
                    if type(level) == "table" and type(level.levelSettings) == "table" then
                        level.levelSettings.songId = id
                    end
                end
                table.clear(savedSongs)
            end
            local hooks = {}
            if type(library) == "table" then
                for _, name in ipairs({ "getSongInfoNoFetch", "getSongInfo", "getOfficialSongInfo", "getCustomSongInfo" }) do
                    if type(library[name]) == "function" then
                        hooks[#hooks + 1] = U.Hook(library, name, "dw_music_" .. name, function(original, self, id, ...)
                            local currentId = getSongId()
                            if id == currentId or id == nil then
                                local info = U.CustomSongInfo(currentId)
                                if name == "getSongInfo" or name == "getSongInfoNoFetch" then
                                    return info.songName, info.creatorName, true
                                end
                                return info.songName, info.creatorName
                            end
                            return original(self, id, ...)
                        end)
                    end
                end
            end
            hooks[#hooks + 1] = F.HookLevel("playMusic", "dw_music_play", function(original, level, ...)
                local currentId = getSongId()
                if type(level) == "table" and type(level.levelSettings) == "table" then
                    if savedSongs[level] == nil then
                        savedSongs[level] = level.levelSettings.songId
                    end
                    level.levelSettings.songId = currentId
                end
                return original(level, currentId, ...)
            end)
            return restore, hooks
        end,
    })
end

return MusicCustomizer
