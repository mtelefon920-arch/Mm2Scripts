-- Injector/CoinFarm.lua
-- Универсальный автофарм монет для MM2 (поддержка нового MapID пути)

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

if _G.CoinFarmController and type(_G.CoinFarmController.Cleanup) == "function" then
    pcall(_G.CoinFarmController.Cleanup)
end

local enabled = false
local highlightEnabled = false
local flyingToCoin = false
local activeTween = nil
local lastFarmTime = 0
local lastHighlightTime = 0
local loopConnection = nil
local collectedCount = 0
local coinHighlights = {}

local FLY_SPEED = 25
local FARM_INTERVAL = 0.25
local HIGHLIGHT_INTERVAL = 0.5
local SEARCH_RADIUS = 1000

local function getHRP()
    local character = LocalPlayer.Character
    if not character then return nil end
    return character:FindFirstChild("HumanoidRootPart")
end

-- Универсальный поиск контейнера с монетами
local function getCoinContainer()
    -- 1. Новый путь: объект карты с атрибутом MapID
    for _, obj in ipairs(workspace:GetChildren()) do
        if obj:GetAttribute("MapID") then
            local cc = obj:FindFirstChild("CoinContainer")
            if cc then return cc end
        end
    end

    -- 2. Прямой потомок workspace
    local cc = workspace:FindFirstChild("CoinContainer")
    if cc then return cc end

    -- 3. Глубокий поиск по всем потомкам
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == "CoinContainer" and obj:IsA("Folder") then
            return obj
        end
    end

    return nil
end

local function getCoinParts()
    local container = getCoinContainer()
    if not container then return {} end

    local coins = {}
    for _, child in ipairs(container:GetChildren()) do
        if child:IsA("BasePart") then
            local name = string.lower(child.Name)
            if name:find("coin") or name:find("snow") or name:find("flake") then
                table.insert(coins, child)
            end
        end
    end
    return coins
end

local function getNearestCoin(hrp)
    local coins = getCoinParts()
    local nearest, minDist = nil, SEARCH_RADIUS

    for _, coin in ipairs(coins) do
        if coin.Parent then
            local dist = (hrp.Position - coin.Position).Magnitude
            if dist < minDist then
                minDist = dist
                nearest = coin
            end
        end
    end

    return nearest, minDist
end

local function clearHighlights()
    for coin, hl in pairs(coinHighlights) do
        if hl then
            pcall(function() hl:Destroy() end)
        end
    end
    table.clear(coinHighlights)
end

local function updateHighlights()
    if not highlightEnabled then
        clearHighlights()
        return
    end

    local coins = getCoinParts()
    local activeSet = {}

    for _, coin in ipairs(coins) do
        activeSet[coin] = true
        if not coinHighlights[coin] then
            local hl = Instance.new("Highlight")
            hl.Name = "CoinFarmHighlight"
            hl.Adornee = coin
            hl.FillColor = Color3.fromRGB(255, 220, 50)
            hl.OutlineColor = Color3.fromRGB(255, 255, 255)
            hl.FillTransparency = 0.4
            hl.OutlineTransparency = 0
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Parent = coin
            coinHighlights[coin] = hl
        end
    end

    for coin, hl in pairs(coinHighlights) do
        if not activeSet[coin] or not coin.Parent then
            pcall(function() hl:Destroy() end)
            coinHighlights[coin] = nil
        end
    end
end

local function touchCoin(coin, hrp)
    if not coin or not hrp or not coin.Parent then return end

    -- Используем TouchInterest, если он есть
    local touchInterest = coin:FindFirstChild("TouchInterest")
    if touchInterest then
        pcall(function()
            firetouchinterest(hrp, coin, 0)
            firetouchinterest(hrp, coin, 1)
        end)
    else
        pcall(function()
            firetouchinterest(hrp, coin, 0)
            firetouchinterest(hrp, coin, 1)
        end)
    end
end

local function flyToCoin(coin, hrp)
    if flyingToCoin or not coin or not hrp then return end

    flyingToCoin = true
    local dist = (hrp.Position - coin.Position).Magnitude

    if dist < 2 then
        touchCoin(coin, hrp)
        collectedCount += 1
        flyingToCoin = false
        return
    end

    local duration = math.clamp(dist / FLY_SPEED, 0.15, 2)
    local goal = { CFrame = CFrame.new(coin.Position) }

    activeTween = TweenService:Create(
        hrp,
        TweenInfo.new(duration, Enum.EasingStyle.Linear),
        goal
    )

    activeTween:Play()
    activeTween.Completed:Connect(function()
        if coin and coin.Parent then
            touchCoin(coin, hrp)
            collectedCount += 1
        end
        flyingToCoin = false
        activeTween = nil
    end)
end

local function startLoop()
    if loopConnection then
        loopConnection:Disconnect()
        loopConnection = nil
    end

    loopConnection = RunService.Heartbeat:Connect(function()
        local now = tick()

        -- Обновление подсветки реже, чтобы не грузить FPS
        if highlightEnabled and (now - lastHighlightTime >= HIGHLIGHT_INTERVAL) then
            lastHighlightTime = now
            updateHighlights()
        end

        if not enabled then return end

        if now - lastFarmTime < FARM_INTERVAL then return end
        lastFarmTime = now

        local hrp = getHRP()
        if not hrp then return end
        if flyingToCoin then return end

        local coin = getNearestCoin(hrp)
        if coin then
            flyToCoin(coin, hrp)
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
        if activeTween then
            activeTween:Cancel()
            activeTween = nil
        end
        flyingToCoin = false
    end
end

function API.GetEnabled()
    return enabled
end

function API.SetHighlightEnabled(value)
    highlightEnabled = value == true
    if not highlightEnabled then
        clearHighlights()
    else
        updateHighlights()
    end
end

function API.GetHighlightEnabled()
    return highlightEnabled
end

function API.GetCollected()
    return collectedCount
end

function API.ResetCounter()
    collectedCount = 0
end

function API.Cleanup()
    API.SetEnabled(false)
    API.SetHighlightEnabled(false)
    if _G.CoinFarmController == API then
        _G.CoinFarmController = nil
    end
end

_G.CoinFarmController = API

print("CoinFarm controller loaded (universal path + TouchInterest + tween + highlight).")