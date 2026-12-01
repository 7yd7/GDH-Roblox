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

local NoNewBestPopup = {}

local function popupImage()
    local ok, images = pcall(function()
        return require(game.ReplicatedStorage.UserInterface.Images)
    end)
    if ok and type(images) == "table" and type(images.newBestPopup) == "table" then
        local image = images.newBestPopup.image
        if type(image) == "string" and image ~= "" then
            return image
        end
    end
    return "rbxassetid://134134979257642"
end

function NoNewBestPopup.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "No New Best Popup",
        Default = false,
        Description = "Hides the native new-best completion popup, including its CoreGui frame",
        Cheating = false,
        OnEnable = function()
            return {
                F.HideUi("newBestPopup"),
                U.HideImage(popupImage()),
            }
        end,
    })
end

return NoNewBestPopup
