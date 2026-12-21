-- Injector/Jump.lua
-- Управление силой прыжка (0..200) с сохранением после респавна.

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

if _G.JumpController and type(_G.JumpController.Cleanup) == "function" then
    pcall(_G.JumpController.Cleanup)
end

local currentJump = 50
local connections = {}

local function getHumanoid()
    local character = LocalPlayer.Character
    if not character then
        return nil
    end
    return character:FindFirstChildOfClass("Humanoid")
end

local function applyJump()
    local humanoid = getHumanoid()
    if humanoid then
        humanoid.UseJumpPower = true
        humanoid.JumpPower = currentJump
    end
end

local API = {}

function API.SetJump(value)
    local num = tonumber(value) or 50
    num = math.clamp(math.floor(num + 0.5), 0, 200)
    currentJump = num
    applyJump()
end

function API.GetJump()
    return currentJump
end

function API.Refresh()
    applyJump()
end

function API.Cleanup()
    for _, conn in ipairs(connections) do
        pcall(function()
            conn:Disconnect()
        end)
    end
    table.clear(connections)

    local humanoid = getHumanoid()
    if humanoid then
        humanoid.UseJumpPower = true
        humanoid.JumpPower = 50
    end

    if _G.JumpController == API then
        _G.JumpController = nil
    end
end

_G.JumpController = API

local charConn = LocalPlayer.CharacterAdded:Connect(function()
    task.defer(function()
        task.wait(0.2)
        applyJump()
    end)
end)
table.insert(connections, charConn)

if LocalPlayer.Character then
    applyJump()
end

print("Jump controller loaded (0..200).")