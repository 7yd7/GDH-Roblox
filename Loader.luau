
local hasFiles = typeof(isfile) == "function"
    and typeof(readfile) == "function"
    and typeof(writefile) == "function"

local ok, body = pcall(function()
    return game:HttpGet("https://raw.githubusercontent.com/7yd7/GDH-Roblox/main/src/info.json", true)
end)
local version = ok and typeof(body) == "string" and body:match('"version"%s*:%s*"([^"]+)"') or nil
local mark = version and ("--GDH " .. version .. "\n") or nil

local function readCache(): string?
    if not hasFiles then
        return nil
    end
    local read, content = pcall(readfile, "GDH/main.luau")
    if not read or typeof(content) ~= "string" then
        return nil
    end
    local header = content:match("^(%-%-GDH [^\n]*\n)")
    if not header or (mark and header ~= mark) then
        return nil
    end
    return content:sub(#header + 1)
end

local function writeCache(source: string)
    if not hasFiles or not mark then
        return
    end
    pcall(function()
        if typeof(makefolder) == "function" and typeof(isfolder) == "function" and not isfolder("GDH") then
            makefolder("GDH")
        end
        writefile("GDH/main.luau", mark .. source)
    end)
end

local function download(): string
    local ok, source = pcall(function()
        return game:HttpGet("https://raw.githubusercontent.com/7yd7/GDH-Roblox/main/Main.luau", true)
    end)
    if not ok or typeof(source) ~= "string" or source == "" or source:sub(1, 1) == "<" then
        error("[GDH] Failed to download the bundle: " .. tostring(source), 0)
    end
    return source
end

local source = readCache()
local chunk, err = nil, nil
if source then
    chunk, err = loadstring(source, "GDH/Main")
    if not chunk then
        source = nil
    end
end
if not source then
    source = download()
    chunk, err = loadstring(source, "GDH/Main")
    if chunk then
        writeCache(source)
    end
end
if not chunk then
    error("[GDH] Failed to load the bundle: " .. tostring(err), 0)
end
return chunk()
