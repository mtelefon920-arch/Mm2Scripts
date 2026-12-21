-- Injector/CoinFarm.lua
-- Универсальный автофарм Snow Tokens (новогоднее обновление MM2)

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

local FLY_SPEED = 30
local FARM_INTERVAL = 0.2
local HIGHLIGHT_INTERVAL = 0.5
local SEARCH_RADIUS = 1500

local function getHRP()
    local character = LocalPlayer.Character
    if not character then return nil end
    return character:FindFirstChild("HumanoidRootPart")
end

-- Универсальный поиск снежинок по всему workspace
local function getSnowflakeParts()
    local flakes = {}

    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("BasePart") then
            local name = string.lower(obj.Name)
            -- Ищем "snow", "token", "flake", "coin" (на случай возврата монет)
            if name:find("snow") or name:find("token") or name:find("flake") or name:find("coin") then
                table.insert(flakes, obj)
            end
        end
    end

    return flakes
end

local function getNearestSnowflake(hrp)
    local flakes = getSnowflakeParts()
    local nearest, minDist = nil, SEARCH_RADIUS

    for _, flake in ipairs(flakes) do
        if flake.Parent then
            local dist = (hrp.Position - flake.Position).Magnitude
            if dist < minDist then
                minDist = dist
                nearest = flake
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

    local flakes = getSnowflakeParts()
    local activeSet = {}

    for _, flake in ipairs(flakes) do
        activeSet[flake] = true
        if not coinHighlights[flake] then
            local hl = Instance.new("Highlight")
            hl.Name = "SnowflakeHighlight"
            hl.Adornee = flake
            hl.FillColor = Color3.fromRGB(100, 200, 255) -- голубая подсветка
            hl.OutlineColor = Color3.fromRGB(255, 255, 255)
            hl.FillTransparency = 0.3
            hl.OutlineTransparency = 0
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Parent = flake
            coinHighlights[flake] = hl
        end
    end

    for flake, hl in pairs(coinHighlights) do
        if not activeSet[flake] or not flake.Parent then
            pcall(function() hl:Destroy() end)
            coinHighlights[flake] = nil
        end
    end
end

local function touchSnowflake(flake, hrp)
    if not flake or not hrp or not flake.Parent then return end

    pcall(function()
        firetouchinterest(hrp, flake, 0)
        firetouchinterest(hrp, flake, 1)
    end)
end

local function flyToSnowflake(flake, hrp)
    if flyingToCoin or not flake or not hrp then return end

    flyingToCoin = true
    local dist = (hrp.Position - flake.Position).Magnitude

    if dist < 3 then
        touchSnowflake(flake, hrp)
        collectedCount += 1
        flyingToCoin = false
        return
    end

    local duration = math.clamp(dist / FLY_SPEED, 0.1, 1.5)
    local goal = { CFrame = CFrame.new(flake.Position) }

    activeTween = TweenService:Create(
        hrp,
        TweenInfo.new(duration, Enum.EasingStyle.Linear),
        goal
    )

    activeTween:Play()
    activeTween.Completed:Connect(function()
        if flake and flake.Parent then
            touchSnowflake(flake, hrp)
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

        local flake = getNearestSnowflake(hrp)
        if flake then
            flyToSnowflake(flake, hrp)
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

print("SnowTokenFarm loaded (universal search + tween + highlight).")