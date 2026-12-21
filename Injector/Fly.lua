-- Injector/Fly.lua
-- Плавный полёт на BodyVelocity + BodyGyro с интерполяцией скорости.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

if _G.FlyController and type(_G.FlyController.Cleanup) == "function" then
    pcall(_G.FlyController.Cleanup)
end

local flyEnabled = false
local flySpeed = 50
local currentVel = Vector3.zero
local bodyVelocity, bodyGyro
local connections = {}
local renderConnection = nil

-- Чем выше easing, тем быстрее разгон/торможение. 6–10 — плавно и отзывчиво.
local EASING = 8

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
    if bodyVelocity then
        bodyVelocity:Destroy()
        bodyVelocity = nil
    end
    if bodyGyro then
        bodyGyro:Destroy()
        bodyGyro = nil
    end
    currentVel = Vector3.zero

    local hrp, humanoid = getCharacterParts()
    if humanoid then
        humanoid.PlatformStand = false
        humanoid.AutoRotate = true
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
    stopFlyPhysics()

    local hrp, humanoid = getCharacterParts()
    if not hrp or not humanoid then
        return
    end

    humanoid.PlatformStand = true
    humanoid.AutoRotate = false

    bodyVelocity = Instance.new("BodyVelocity")
    bodyVelocity.MaxForce = Vector3.new(1e5, 1e5, 1e5)
    bodyVelocity.Velocity = Vector3.zero
    bodyVelocity.Parent = hrp

    bodyGyro = Instance.new("BodyGyro")
    bodyGyro.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
    bodyGyro.P = 9e4
    bodyGyro.CFrame = workspace.CurrentCamera.CFrame
    bodyGyro.Parent = hrp

    renderConnection = RunService.RenderStepped:Connect(function(dt)
        if not flyEnabled then
            return
        end

        local root, hum = getCharacterParts()
        if not root or not hum then
            return
        end

        local camera = workspace.CurrentCamera
        if not camera then
            return
        end

        local direction = getMoveDirection()
        local targetVelocity = Vector3.zero

        if direction.Magnitude > 0 then
            targetVelocity = direction.Unit * flySpeed
        end

        -- Плавная интерполяция, не зависящая от FPS
        currentVel = currentVel:Lerp(targetVelocity, math.clamp(EASING * dt, 0, 1))
        bodyVelocity.Velocity = currentVel

        -- Поворачиваем персонажа в сторону движения или камеры
        local lookDir = currentVel.Magnitude > 0
            and currentVel.Unit
            or camera.CFrame.LookVector

        bodyGyro.CFrame = CFrame.new(root.Position, root.Position + lookDir)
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

print("Smooth fly controller loaded (BodyVelocity + Lerp).")