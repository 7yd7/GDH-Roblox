const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const OUT = path.join(ROOT, 'Loader.luau');
const ENTRY = fs.existsSync(path.join(ROOT, 'src', 'init.luau'))
    ? 'src/init.luau'
    : 'src/interface/Pc/init.luau';

const TEXT_EXTENSIONS = new Set(['.luau', '.lua', '.json']);
const ASSET_EXTENSIONS = new Set(['.png', '.ttf', '.otf']);
const SKIP_DIRS = new Set(['.git', 'node_modules', 'Compilation', 'GDH-main']);
const SKIP_FILES = new Set(['ui.luau', 'orig_Widget.luau']);
const SKIP_ASSETS = new Set(['pc_ui.png', 'mobile_ui.png']);

function walk(dir, root, entries) {
    if (SKIP_DIRS.has(path.basename(dir))) return;
    const items = fs.readdirSync(dir, { withFileTypes: true }).sort((a, b) => a.name.localeCompare(b.name));
    for (const item of items) {
        const full = path.join(dir, item.name);
        const rel = path.relative(root, full).split(path.sep).join('/');
        if (item.isDirectory()) {
            walk(full, root, entries);
        } else {
            if (full === OUT) continue;
            if (SKIP_FILES.has(item.name)) continue;
            if (SKIP_ASSETS.has(item.name)) continue;
            const ext = path.extname(item.name).toLowerCase();
            if (TEXT_EXTENSIONS.has(ext) || ASSET_EXTENSIONS.has(ext)) {
                entries.push({ rel, full, ext, name: item.name });
            }
        }
    }
}

const entries = [];
walk(ROOT, ROOT, entries);
entries.sort((a, b) => a.rel.localeCompare(b.rel));

function luaEscape(str) {
    let out = '"';
    for (const byte of Buffer.from(str, 'utf8')) {
        const ch = String.fromCharCode(byte);
        if (byte === 92) out += '\\\\';
        else if (byte === 34) out += '\\"';
        else if (byte === 10) out += '\\n';
        else if (byte === 13) out += '\\r';
        else if (byte === 9) out += '\\t';
        else if (byte < 32 || byte > 126) out += '\\x' + byte.toString(16).padStart(2, '0');
        else out += ch;
    }
    return out + '"';
}

const BOOTSTRAP = `local genv = (typeof(getgenv) == "function" and getgenv())
    or (typeof(_G) == "table" and _G)
    or (typeof(shared) == "table" and shared)
    or (typeof(getfenv) == "function" and getfenv())
    or {}

local PACKAGE = genv.GDH_PACKAGE or {}
local MODULES = genv.GDH_MODULES or {}
genv.GDH_PACKAGE = PACKAGE
genv.GDH_MODULES = MODULES
`;

const EARLY_SHOW = `local earlyUi = genv.GDH_UI
if genv.GDH_LOADING ~= true and not (earlyUi and earlyUi._screenGui and earlyUi._screenGui.Parent) then
    local importFactory = MODULES["src/Function/Import.luau"]
    local earlyImport = if importFactory then importFactory() else nil
    if earlyImport then
        genv.GDH_EARLY_IMPORT = earlyImport
        local okScreen, LoadingScreen = pcall(earlyImport, "interface/GD/LoadingScreen")
        if okScreen and LoadingScreen and typeof(LoadingScreen.Show) == "function" then
            genv.GDH_EARLY_LOADING = LoadingScreen.Show({
                Name = "GDH_LoadingScreen",
                Title = "Loading",
                Body = "Initializing...",
                ButtonText = "Cancel",
                Width = 0.34,
                Height = 0.40,
                Dim = 0.41,
                PanelWidth = 0.42,
                OnCancel = function()
                    genv.GDH_LOADING = false
                    if typeof(genv.GDH_Kill) == "function" then
                        pcall(genv.GDH_Kill)
                    elseif genv.GDH_UI and genv.GDH_UI._screenGui then
                        pcall(function()
                            genv.GDH_UI._screenGui:Destroy()
                        end)
                        genv.GDH_UI = nil
                    end
                end,
            })
        end
    end
end
task.wait()
`;

const assetEntries = [];
const dataEntries = [];
const moduleEntries = [];

for (const e of entries) {
    const buf = fs.readFileSync(e.full);
    const key = luaEscape(e.rel);
    if (e.ext === '.png' || e.ext === '.ttf' || e.ext === '.otf') {
        const b64 = buf.toString('base64');
        assetEntries.push(`PACKAGE[${key}] = ${luaEscape(b64)}`);
        assetEntries.push(`PACKAGE[${luaEscape(e.name)}] = PACKAGE[${key}]`);
    } else if (e.ext === '.luau' || e.ext === '.lua') {
        const content = buf.toString('utf8');
        if (e.rel.startsWith('Script/')) {
            dataEntries.push(`PACKAGE[${key}] = ${luaEscape(content)}`);
        } else {
            moduleEntries.push(`MODULES[${key}] = function()\n${content}\nend`);
        }
    } else if (e.ext === '.json') {
        const content = buf.toString('utf8');
        dataEntries.push(`PACKAGE[${key}] = ${luaEscape(content)}`);
    }
}

function takeEntry(list, prefix) {
    const index = list.findIndex((entry) => entry.startsWith(prefix));
    if (index === -1) return null;
    return list.splice(index, 1)[0];
}

const earlyEntries = [
    takeEntry(dataEntries, 'PACKAGE["Assets/ids.json"]'),
    takeEntry(assetEntries, 'PACKAGE["Assets/GD/PUSAB___.otf"]'),
    takeEntry(assetEntries, 'PACKAGE["PUSAB___.otf"]'),
    takeEntry(moduleEntries, 'MODULES["src/Function/Import.luau"]'),
    takeEntry(moduleEntries, 'MODULES["src/interface/GD/LoadingScreen.luau"]'),
].filter(Boolean);

let output = BOOTSTRAP.trim() + '\n\n';
output += earlyEntries.join('\n') + '\n\n';
output += EARLY_SHOW.trim() + '\n\n';
output += assetEntries.join('\n') + '\n\n';
output += dataEntries.join('\n') + '\n\n';
output += moduleEntries.join('\n') + '\n\n';
output += `local Import = genv.GDH_EARLY_IMPORT or MODULES["src/Function/Import.luau"]()
genv.GDH_EARLY_IMPORT = nil
if not Import then
    warn("[GDH Compilation] Failed to initialize Import module.")
    return
end

local ok, result = pcall(function()
    return Import(${JSON.stringify(ENTRY)})
end)

if not ok then
    if genv.GDH_EARLY_LOADING then
        pcall(function()
            genv.GDH_EARLY_LOADING.Close()
        end)
        genv.GDH_EARLY_LOADING = nil
    end
    error(result, 0)
end
return result
`;

fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, output);

let totalBytes = 0;
for (const e of entries) totalBytes += fs.statSync(e.full).size;

console.log(`Successfully compiled GDH!`);
console.log(`Bundled ${entries.length} items (${(totalBytes / 1024).toFixed(1)} KiB raw source).`);
console.log(`Output: ${OUT} (${(Buffer.byteLength(output) / 1024).toFixed(1)} KiB standalone bundle).`);
