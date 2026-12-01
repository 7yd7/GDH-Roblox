local Storage: any = {}

local MACROS_SUBPATH = "Macros"
local MACRO_EXTENSION = ".re4"
local MACRO_FS_DIR = "GDH/Macros"

local function normalizePath(path: string?): string
    local value = if path ~= nil then tostring(path) else ""
    value = value:gsub("\\+", "/")
    value = value:gsub("^/+", "")
    value = value:gsub("/+$", "")
    while value:find("//", 1, true) ~= nil do
        value = value:gsub("//", "/")
    end
    return value
end

local function splitPath(path: string): { string }
    local parts: { string } = {}
    for _, part in string.split(path, "/") do
        if part ~= "" then
            table.insert(parts, part)
        end
    end
    return parts
end

local function isControlFree(part: string): boolean
    for i = 1, #part do
        local byte = string.byte(part, i)
        if byte < 32 or byte == 127 then
            return false
        end
    end
    return true
end

local function validLeafName(name: string): boolean
    if name == "" or name == "." or name == ".." then
        return false
    end
    if name:find("[/]", 1, false) ~= nil then
        return false
    end
    return isControlFree(name)
end

local function validSegment(part: string): boolean
    if not validLeafName(part) then
        return false
    end
    if part:find("[\\:%*%?\"<>|]", 1, false) ~= nil then
        return false
    end
    return true
end

local function fsDirForPath(path: string?): string
    local normalized = normalizePath(path)
    if normalized == "" then
        return "GDH"
    end
    return "GDH/" .. normalized
end

local function filePathFor(path: string?, name: any): string?
    local leaf = tostring(name)
    if not validLeafName(leaf) then
        return nil
    end
    return fsDirForPath(path) .. "/" .. leaf
end

local function ensureFsDirectory(folderPath: string)
    if typeof(makefolder) ~= "function" or typeof(isfolder) ~= "function" then
        return
    end
    local parts = splitPath(normalizePath(folderPath))
    local current = ""
    for _, part in parts do
        current = if current == "" then part else current .. "/" .. part
        local okIs, isDir = pcall(function()
            return (isfolder :: any)(current)
        end)
        if not okIs or isDir ~= true then
            pcall(makefolder, current)
        end
    end
end

function Storage.Root(): Instance?
    return nil
end

function Storage:Folder(path: string?): Instance?
    return nil
end

function Storage:Has(path: string?): boolean
    if typeof(isfolder) ~= "function" then
        return false
    end
    local ok, exists = pcall(function()
        return (isfolder :: any)(fsDirForPath(path))
    end)
    return ok and exists == true
end

function Storage:Children(path: string?): { Instance }
    return {}
end

function Storage:Names(path: string?): { string }
    return {}
end

function Storage:Clear(path: string?): number
    return 0
end

function Storage:Write(path: string?, name: string, data: string): any?
    local filePath = filePathFor(path, name)
    if filePath == nil or typeof(writefile) ~= "function" then
        return nil
    end
    ensureFsDirectory(fsDirForPath(path))
    local ok = pcall(function()
        (writefile :: any)(filePath, data)
    end)
    return ok and true or nil
end

function Storage:Read(path: string?, name: string): string?
    local filePath = filePathFor(path, name)
    if filePath == nil or typeof(readfile) ~= "function" or typeof(isfile) ~= "function" then
        return nil
    end
    local okIs, exists = pcall(function()
        return (isfile :: any)(filePath)
    end)
    if not okIs or exists ~= true then
        return nil
    end
    local ok, content = pcall(function()
        return (readfile :: any)(filePath)
    end)
    if ok and typeof(content) == "string" then
        return content :: string
    end
    return nil
end

function Storage:Delete(path: string?, name: string): boolean
    local filePath = filePathFor(path, name)
    if filePath == nil or typeof(delfile) ~= "function" or typeof(isfile) ~= "function" then
        return false
    end
    local okIs, exists = pcall(function()
        return (isfile :: any)(filePath)
    end)
    if not okIs or exists ~= true then
        return false
    end
    return pcall(function()
        (delfile :: any)(filePath)
    end)
end

function Storage:Rename(path: string?, oldName: string, newName: string): any?
    local oldPath = filePathFor(path, oldName)
    local newPath = filePathFor(path, newName)
    if oldPath == nil or newPath == nil or typeof(readfile) ~= "function" or typeof(writefile) ~= "function" then
        return nil
    end
    local okRead, content = pcall(function()
        return (readfile :: any)(oldPath)
    end)
    if not okRead or typeof(content) ~= "string" then
        return nil
    end
    local okWrite = pcall(function()
        (writefile :: any)(newPath, content :: string)
    end)
    if not okWrite then
        return nil
    end
    pcall(function()
        if typeof(delfile) == "function" then
            (delfile :: any)(oldPath)
        end
    end)
    return true
end

local function normalizeMacroName(name: string): string
    local macroName = tostring(name)
    if macroName:sub(-#MACRO_EXTENSION) ~= MACRO_EXTENSION then
        macroName = macroName .. MACRO_EXTENSION
    end
    return macroName
end

local function macroIdFromFileName(fileName: string): string
    if fileName:sub(-#MACRO_EXTENSION) == MACRO_EXTENSION then
        return fileName:sub(1, #fileName - #MACRO_EXTENSION)
    end
    return fileName
end

local function macroFileName(name: string): string?
    local macroId = tostring(name)
    if macroId == "" or not validSegment(macroId) then
        return nil
    end
    local macroName = normalizeMacroName(macroId)
    if not validLeafName(macroName) then
        return nil
    end
    return macroName
end

function Storage:MacrosFolder(): Instance?
    return nil
end

function Storage:SaveMacro(name: string, data: string): boolean
    local macroName = macroFileName(name)
    if macroName == nil or typeof(writefile) ~= "function" then
        return false
    end
    local filePath = filePathFor(MACROS_SUBPATH, macroName)
    if filePath == nil then
        return false
    end
    ensureFsDirectory(fsDirForPath(MACROS_SUBPATH))
    return pcall(function()
        (writefile :: any)(filePath, data)
    end)
end

function Storage:LoadMacro(name: string): string?
    local macroName = macroFileName(name)
    if macroName == nil then
        return nil
    end
    return Storage:Read(MACROS_SUBPATH, macroName)
end

function Storage:HasMacro(name: string): boolean
    local macroName = macroFileName(name)
    if macroName == nil or typeof(isfile) ~= "function" then
        return false
    end
    local filePath = filePathFor(MACROS_SUBPATH, macroName)
    if filePath == nil then
        return false
    end
    local ok, exists = pcall(function()
        return (isfile :: any)(filePath)
    end)
    return ok and exists == true
end

function Storage:ListMacros(): { string }
    local ids: { string } = {}
    local seen: { [string]: boolean } = {}
    local listFn = nil
    if typeof(listfolder) == "function" then
        listFn = listfolder
    elseif typeof(listfiles) == "function" then
        listFn = listfiles
    end
    if typeof(listFn) == "function" and typeof(isfolder) == "function" and typeof(isfile) == "function" then
        pcall(function()
            if (isfolder :: any)(MACRO_FS_DIR) then
                for _, entry in (listFn :: any)(MACRO_FS_DIR) do
                    if typeof(entry) == "string" then
                        local normalized = string.gsub(entry :: string, "\\", "/")
                        local slashAt = string.find(normalized, "/[^/]*$")
                        local baseName = normalized
                        if slashAt ~= nil then
                            baseName = string.sub(normalized, slashAt + 1)
                        end
                        local fullPath = if string.find(normalized, "/", 1, true) ~= nil
                            then normalized
                            else MACRO_FS_DIR .. "/" .. baseName
                        local okIs, found = pcall(function()
                            return (isfile :: any)(fullPath)
                        end)
                        if okIs and found == true and baseName ~= "" then
                            local id = macroIdFromFileName(baseName)
                            if id ~= "" and seen[id] ~= true then
                                seen[id] = true
                                table.insert(ids, id)
                            end
                        end
                    end
                end
            end
        end)
    end
    table.sort(ids)
    return ids
end

function Storage:DeleteMacro(name: string): boolean
    local macroName = macroFileName(name)
    if macroName == nil then
        return false
    end
    return Storage:Delete(MACROS_SUBPATH, macroName)
end

return Storage
