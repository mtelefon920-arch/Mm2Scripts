-- Injector/CoinFarm.lua
-- Автосбор монет в MM2 через firetouchinterest.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

if _G.CoinFarmController and type(_G.CoinFarmController.Cleanup) == "function" then
    pcall(_G.CoinFarmController.Cleanup)
end

local enabled = false
local loopConnection = nil
local collectedCount = 0

local function getHRP()
    local character = LocalPlayer.Character
    if not character then return nil end
    return character:FindFirstChild("HumanoidRootPart")
end

local function findCoins()
    local coins = {}

    local coinContainer = workspace:FindFirstChild("CoinContainer")
    if coinContainer then
        for _, coin in ipairs(coinContainer:GetChildren()) do
            if coin:IsA("BasePart") and coin.Name == "Coin" then
                table.insert(coins, coin)
            end
        end
    else
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("BasePart") and string.lower(obj.Name):find("coin") then
                table.insert(coins, obj)
            end
        end
    end

    return coins
end

local function touchCoin(coin, hrp)
    if not coin or not hrp or not coin.Parent then return end

    -- firetouchinterest: сначала начало касания (0), затем конец (1)
    pcall(function()
        firetouchinterest(hrp, coin, 0)
        firetouchinterest(hrp, coin, 1)
    end)

    collectedCount += 1
end

local function startLoop()
    if loopConnection then
        loopConnection:Disconnect()
        loopConnection = nil
    end

    loopConnection = RunService.Heartbeat:Connect(function()
        if not enabled then return end

        local hrp = getHRP()
        if not hrp then return end

        local coins = findCoins()
        for _, coin in ipairs(coins) do
            if coin.Parent then
                touchCoin(coin, hrp)
            end
        end
    end)
end

local API = {}

function API.SetEnabled(value)
    enabled = value == true
    if enabled then
        startLoop()
    else
        if loopConnection then
            loopConnection:Disconnect()
            loopConnection = nil
        end
    end
end

function API.GetEnabled()
    return enabled
end

function API.GetCollected()
    return collectedCount
end

function API.ResetCounter()
    collectedCount = 0
end

function API.Cleanup()
    enabled = false
    if loopConnection then
        loopConnection:Disconnect()
        loopConnection = nil
    end

    if _G.CoinFarmController == API then
        _G.CoinFarmController = nil
    end
end

_G.CoinFarmController = API

local charConn = LocalPlayer.CharacterAdded:Connect(function()
    task.defer(function()
        task.wait(0.2)
        if enabled then
            startLoop()
        end
    end)
end)

print("CoinFarm controller loaded (firetouchinterest).")