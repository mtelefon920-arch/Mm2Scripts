-- Injector/Noclip.lua
-- Проход сквозь стены: отключаем коллизию у частей персонажа.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

if _G.NoclipController and type(_G.NoclipController.Cleanup) == "function" then
    pcall(_G.NoclipController.Cleanup)
end

local noclipEnabled = false
local steppedConnection = nil

local function applyNoclip()
    local character = LocalPlayer.Character
    if not character then
        return
    end

    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") then
            part.CanCollide = false
        end
    end
end

local function startNoclipLoop()
    if steppedConnection then
        steppedConnection:Disconnect()
        steppedConnection = nil
    end

    steppedConnection = RunService.Stepped:Connect(function()
        if noclipEnabled then
            applyNoclip()
        end
    end)
end

local function stopNoclipLoop()
    if steppedConnection then
        steppedConnection:Disconnect()
        steppedConnection = nil
    end
end

local API = {}

function API.SetEnabled(value)
    noclipEnabled = value == true

    if noclipEnabled then
        startNoclipLoop()
        applyNoclip()
    else
        stopNoclipLoop()
    end
end

function API.GetEnabled()
    return noclipEnabled
end

function API.Refresh()
    if noclipEnabled then
        applyNoclip()
    end
end

function API.Cleanup()
    noclipEnabled = false
    stopNoclipLoop()

    if _G.NoclipController == API then
        _G.NoclipController = nil
    end
end

_G.NoclipController = API

local charConn = LocalPlayer.CharacterAdded:Connect(function()
    task.defer(function()
        task.wait(0.15)
        if noclipEnabled then
            startNoclipLoop()
            applyNoclip()
        end
    end)
end)

print("Noclip controller loaded (CanCollide = false on character parts).")