-- Injector/Speed.lua
-- Управление скоростью персонажа (0..100) с сохранением после респавна.

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

if _G.SpeedController and type(_G.SpeedController.Cleanup) == "function" then
    pcall(_G.SpeedController.Cleanup)
end

local currentSpeed = 16
local connections = {}

local function getHumanoid()
    local character = LocalPlayer.Character
    if not character then
        return nil
    end
    return character:FindFirstChildOfClass("Humanoid")
end

local function applySpeed()
    local humanoid = getHumanoid()
    if humanoid then
        humanoid.WalkSpeed = currentSpeed
    end
end

local API = {}

function API.SetSpeed(value)
    local num = tonumber(value) or 16
    num = math.clamp(math.floor(num + 0.5), 0, 100)
    currentSpeed = num
    applySpeed()
end

function API.GetSpeed()
    return currentSpeed
end

function API.Refresh()
    applySpeed()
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
        humanoid.WalkSpeed = 16
    end

    if _G.SpeedController == API then
        _G.SpeedController = nil
    end
end

_G.SpeedController = API

local charConn = LocalPlayer.CharacterAdded:Connect(function()
    task.defer(function()
        task.wait(0.2)
        applySpeed()
    end)
end)
table.insert(connections, charConn)

if LocalPlayer.Character then
    applySpeed()
end

print("Speed controller loaded (0..100).")