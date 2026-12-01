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

local InfiniteJump = {}

function InfiniteJump.Setup(window)
    if not F then
        return
    end
    F.Toggle(window, {
        Name = "Infinite Jump",
        Default = false,
        Cheating = true,
        Description = "The native jump gates are reopened on every frame instead of replaying input",

        OnEnable = function()
            return {
                F.HookPlayer("isGrounded", "dw_infinitejump_grounded", function()
                    return true
                end),
                F.ApplyToPlayers({
                    didJump = false,
                    jumpedDuringFrame = false,
                    isGroundGrip = true,
                    isOnGround = true,
                    jumpsInRow = 0,
                    robotJumpTimeElapsed = 0,
                    didRobotInitiate = false,
                }),
            }
        end,
    })
end

return InfiniteJump
