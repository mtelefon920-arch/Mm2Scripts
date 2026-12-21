-- Injector/Fly.lua
-- Плавный полёт (WASD + Space/E вверх, LeftControl/Q вниз).

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

if _G.FlyController and type(_G.FlyController.Cleanup) == "function" then
    pcall(_G.FlyController.Cleanup)
end

local flyEnabled = false
local flySpeed = 50
local currentVelocity = Vector3.zero
local connections = {}
local renderConnection = nil

-- Чем больше число, тем быстрее разгон/торможение. 8..12 — плавно и отзывчиво.
local SMOOTHNESS = 10

local function getCharacterParts()
    local character = LocalPlayer.Character
    if not character then
        return nil, nil
    end
    return character:FindFirstChild("HumanoidRootPart"), character:FindFirstChildOfClass("Humanoid")
end

local function stopFlyPhysics()
    if renderConnection then
        renderConnection:Disconnect()
        renderConnection = nil
    end
    currentVelocity = Vector3.zero

    local hrp, humanoid = getCharacterParts()
    if humanoid then
        humanoid.PlatformStand = false
    end
end

local function getMoveDirection()
    local camera = workspace.CurrentCamera
    if not camera then
        return Vector3.zero
    end

    local look = camera.CFrame.LookVector
    local right = camera.CFrame.RightVector
    local move = Vector3.zero

    if UserInputService:IsKeyDown(Enum.KeyCode.W) then move += look end
    if UserInputService:IsKeyDown(Enum.KeyCode.S) then move -= look end
    if UserInputService:IsKeyDown(Enum.KeyCode.D) then move += right end
    if UserInputService:IsKeyDown(Enum.KeyCode.A) then move -= right end

    if UserInputService:IsKeyDown(Enum.KeyCode.Space)
        or UserInputService:IsKeyDown(Enum.KeyCode.E) then
        move += Vector3.new(0, 1, 0)
    end

    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
        or UserInputService:IsKeyDown(Enum.KeyCode.Q) then
        move -= Vector3.new(0, 1, 0)
    end

    return move
end

local function startFlyPhysics()
    if renderConnection then
        renderConnection:Disconnect()
        renderConnection = nil
    end

    local hrp, humanoid = getCharacterParts()
    if humanoid then
        humanoid.PlatformStand = true
    end
    currentVelocity = hrp and hrp.AssemblyLinearVelocity or Vector3.zero

    renderConnection = RunService.RenderStepped:Connect(function(dt)
        if not flyEnabled then
            return
        end

        local root, hum = getCharacterParts()
        if not root or not hum then
            return
        end

        if not hum.PlatformStand then
            hum.PlatformStand = true
        end

        local direction = getMoveDirection()
        local targetVelocity = Vector3.zero

        if direction.Magnitude > 0 then
            targetVelocity = direction.Unit * flySpeed
        end

        -- Плавная интерполяция, не зависящая от FPS
        local alpha = 1 - math.exp(-SMOOTHNESS * math.clamp(dt, 0.001, 0.1))
        currentVelocity = currentVelocity:Lerp(targetVelocity, alpha)

        root.AssemblyLinearVelocity = currentVelocity
    end)
end

local API = {}

function API.SetEnabled(value)
    flyEnabled = value == true
    if flyEnabled then
        startFlyPhysics()
    else
        stopFlyPhysics()
    end
end

function API.GetEnabled()
    return flyEnabled
end

function API.SetSpeed(value)
    local num = tonumber(value) or 50
    flySpeed = math.clamp(math.floor(num + 0.5), 1, 500)
end

function API.GetSpeed()
    return flySpeed
end

function API.Refresh()
    if flyEnabled then
        startFlyPhysics()
    end
end

function API.Cleanup()
    flyEnabled = false
    stopFlyPhysics()

    for _, conn in ipairs(connections) do
        pcall(function()
            conn:Disconnect()
        end)
    end
    table.clear(connections)

    if _G.FlyController == API then
        _G.FlyController = nil
    end
end

_G.FlyController = API

local charConn = LocalPlayer.CharacterAdded:Connect(function()
    task.defer(function()
        task.wait(0.2)
        if flyEnabled then
            startFlyPhysics()
        end
    end)
end)
table.insert(connections, charConn)

print("Smooth fly controller loaded (speed 1..500).")