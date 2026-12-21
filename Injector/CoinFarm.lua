-- Injector/CoinFarm.lua
-- Автофарм Snow Tokens (ServerCoinPart / CoinVisual)
-- Полёт под картой (20 studs ниже), телепорт в хитбокс на 1 кадр для сбора
-- Скорость 20 studs/sec, ресет каждые 50 монет, продолжение после респавна

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

if _G.CoinFarmController and type(_G.CoinFarmController.Cleanup) == "function" then
    pcall(_G.CoinFarmController.Cleanup)
end

local enabled = false
local highlightEnabled = false

local coins = {}
local ignoredCoins = {}
local coinDebounce = {}
local lastHighlight = 0
local lastRetarget = 0
local collectedCount = 0
local resetting = false

local currentTarget = nil
local flying = false
local savedAnchored = false
local loopConn = nil
local renderConn = nil
local addedConn = nil
local removedConn = nil
local charConn = nil

local FLY_SPEED = 20
local HIGHLIGHT_INTERVAL = 0.5
local RETARGET_INTERVAL = 0.05
local RESET_AFTER = 50
local IGNORE_TIME = 1.5
local MAX_DISTANCE = 300
local UNDER_OFFSET = 20      -- на сколько studs ниже монеты летим (под карту)
local ARRIVE_DISTANCE = 3    -- когда считаем, что долетели до safePos

local adornGui = nil
local adornments = {}

local function getHRP()
    local char = LocalPlayer.Character
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
    local char = LocalPlayer.Character
    if not char then return nil end
    return char:FindFirstChildOfClass("Humanoid")
end

local function isInLobby()
    local hrp = getHRP()
    if not hrp then return true end
    local lobby = workspace:FindFirstChild("Lobby")
    if lobby and hrp:IsDescendantOf(lobby) then
        return true
    end
    return false
end

local function isIgnored(part)
    local t = ignoredCoins[part]
    if not t then return false end
    if tick() - t >= IGNORE_TIME then
        ignoredCoins[part] = nil
        return false
    end
    return true
end

local function refreshCoins()
    local list = {}
    for _, part in ipairs(CollectionService:GetTagged("ServerCoinPart")) do
        if part and part:IsA("BasePart") and part.Parent and not isIgnored(part) then
            table.insert(list, part)
        end
    end
    coins = list
end

local function getVisual(coinPart)
    local visual = coinPart:FindFirstChild("CoinVisual")
    if visual and visual:IsA("BasePart") then
        return visual
    end
    for _, d in ipairs(coinPart:GetDescendants()) do
        if d:IsA("BasePart") and CollectionService:HasTag(d, "CoinVisual") then
            return d
        end
    end
    return coinPart
end

local function getNearestCoin(hrp)
    local nearest, minDist = nil, math.huge
    for _, coin in ipairs(coins) do
        if coin and coin.Parent and not isIgnored(coin) then
            local visual = getVisual(coin)
            if visual and not isIgnored(visual) then
                local dist = (hrp.Position - coin.Position).Magnitude
                if dist < minDist then
                    minDist = dist
                    nearest = coin
                end
            end
        end
    end
    if minDist > MAX_DISTANCE then
        return nil, math.huge
    end
    return nearest, minDist
end

-- =========================================
-- ПОДСВЕТКА
-- =========================================

local function getAdornGui()
    if adornGui and adornGui.Parent then return adornGui end
    local old = PlayerGui:FindFirstChild("TokenHighlightGui")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "TokenHighlightGui"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.Parent = PlayerGui

    adornGui = gui
    return gui
end

local function clearAdornments()
    for visual, adorn in pairs(adornments) do
        if adorn then pcall(function() adorn:Destroy() end) end
    end
    table.clear(adornments)
end

local function updateHighlights()
    if not highlightEnabled then
        clearAdornments()
        return
    end

    local gui = getAdornGui()
    local active = {}

    for _, coin in ipairs(coins) do
        if coin and coin.Parent and not isIgnored(coin) then
            local visual = getVisual(coin)
            if visual and visual.Parent and not isIgnored(visual) then
                active[visual] = true
                if not adornments[visual] then
                    local adorn = Instance.new("BoxHandleAdornment")
                    adorn.Name = "TokenBox"
                    adorn.Adornee = visual
                    adorn.AlwaysOnTop = true
                    adorn.ZIndex = 5
                    adorn.Transparency = 0.15
                    adorn.Color3 = Color3.fromRGB(80, 210, 255)
                    adorn.Size = visual.Size + Vector3.new(1.2, 1.2, 1.2)
                    adorn.Parent = gui
                    adornments[visual] = adorn
                end
            end
        end
    end

    for visual, adorn in pairs(adornments) do
        if not active[visual] or not visual.Parent then
            pcall(function() adorn:Destroy() end)
            adornments[visual] = nil
        end
    end
end

-- =========================================
-- СБОР + РЕСЕТ
-- =========================================

local function stopFlight()
    flying = false
    currentTarget = nil
    local hrp = getHRP()
    if hrp then
        hrp.Anchored = savedAnchored
    end
    local hum = getHumanoid()
    if hum then
        hum.PlatformStand = false
    end
end

local function clearCombatMemory()
    table.clear(ignoredCoins)
    table.clear(coinDebounce)
    currentTarget = nil
    refreshCoins()
end

local function doReset()
    if resetting then return end
    resetting = true

    stopFlight()
    collectedCount = 0

    task.spawn(function()
        task.wait(0.15)
        local hum = getHumanoid()
        local char = LocalPlayer.Character
        if hum then
            pcall(function() hum.Health = 0 end)
        elseif char then
            pcall(function() char:BreakJoints() end)
        end

        task.wait(3)
        if resetting then
            resetting = false
            clearCombatMemory()
            if enabled then ensureLoop() end
        end
    end)
end

-- Телепорт в хитбокс -> касание -> возврат под карту
local function touchCoin(coin, hrp)
    if not coin or not hrp or not coin.Parent then return false end
    if isIgnored(coin) then return false end

    local now = tick()
    if coinDebounce[coin] and (now - coinDebounce[coin]) < 0.4 then
        return false
    end
    coinDebounce[coin] = now

    local visual = getVisual(coin)
    ignoredCoins[coin] = now
    if visual then ignoredCoins[visual] = now end

    local safePos = coin.Position - Vector3.new(0, UNDER_OFFSET, 0)
    local wasAnchored = hrp.Anchored

    -- На 1 кадр оказываемся в хитбоксе
    hrp.Anchored = true
    hrp.CFrame = CFrame.new(coin.Position)

    pcall(function()
        firetouchinterest(hrp, coin, 0)
        firetouchinterest(hrp, coin, 1)
        if visual and visual ~= coin then
            firetouchinterest(hrp, visual, 0)
            firetouchinterest(hrp, visual, 1)
        end
    end)

    -- Возврат под карту
    hrp.CFrame = CFrame.new(safePos)
    hrp.Anchored = wasAnchored

    if visual and adornments[visual] then
        pcall(function() adornments[visual]:Destroy() end)
        adornments[visual] = nil
    end

    collectedCount += 1
    stopFlight()

    if collectedCount >= RESET_AFTER then
        doReset()
    end

    return true
end

local function startFlightLoop()
    if renderConn and renderConn.Connected then return end

    renderConn = RunService.RenderStepped:Connect(function(dt)
        if resetting then return end

        if not enabled or not currentTarget or not currentTarget.Parent or isIgnored(currentTarget) then
            if flying then stopFlight() end
            return
        end

        local hrp = getHRP()
        if not hrp then stopFlight() return end
        if isInLobby() then stopFlight() return end

        local hum = getHumanoid()
        local visual = getVisual(currentTarget)
        if not visual or not visual.Parent then stopFlight() return end

        if not flying then
            flying = true
            savedAnchored = hrp.Anchored
            hrp.Anchored = true
            if hum then hum.PlatformStand = true end
        end

        -- Цель — точка под монетой (под картой)
        local safePos = currentTarget.Position - Vector3.new(0, UNDER_OFFSET, 0)
        local diff = safePos - hrp.Position
        local dist = diff.Magnitude

        if dist <= ARRIVE_DISTANCE then
            -- Долетели под монету -> собираем (телепорт в хитбокс и обратно)
            touchCoin(currentTarget, hrp)
            return
        end

        -- Плавное движение ровно со скоростью FLY_SPEED studs/sec
        local step = math.min(dist, FLY_SPEED * dt)
        local newPos = hrp.Position + diff.Unit * step
        hrp.CFrame = CFrame.new(newPos, newPos + hrp.CFrame.LookVector)
    end)
end

local function ensureLoop()
    if not (loopConn and loopConn.Connected) then
        loopConn = RunService.Heartbeat:Connect(function()
            if resetting then return end
            local now = tick()

            if highlightEnabled and (now - lastHighlight >= HIGHLIGHT_INTERVAL) then
                lastHighlight = now
                updateHighlights()
            end

            if not enabled then
                if flying then stopFlight() end
                return
            end

            if isInLobby() then
                if flying then stopFlight() end
                return
            end

            local hrp = getHRP()
            if not hrp then
                if flying then stopFlight() end
                return
            end

            if now - lastRetarget >= RETARGET_INTERVAL then
                lastRetarget = now

                local nearest, dist = getNearestCoin(hrp)
                if nearest then
                    if nearest ~= currentTarget then
                        currentTarget = nearest
                        if not flying then
                            startFlightLoop()
                        end
                    end
                else
                    if flying then stopFlight() end
                end
            end
        end)
    end

    startFlightLoop()
end

local function stopLoopIfIdle()
    if not enabled and not highlightEnabled then
        if flying then stopFlight() end
        if loopConn and loopConn.Connected then loopConn:Disconnect() end
        loopConn = nil
        if renderConn and renderConn.Connected then renderConn:Disconnect() end
        renderConn = nil
    end
end

-- События CollectionService
addedConn = CollectionService:GetInstanceAddedSignal("ServerCoinPart"):Connect(function()
    refreshCoins()
end)
removedConn = CollectionService:GetInstanceRemovedSignal("ServerCoinPart"):Connect(function(part)
    ignoredCoins[part] = nil
    refreshCoins()
end)

-- После респавна: под карту и продолжаем
charConn = LocalPlayer.CharacterAdded:Connect(function()
    stopFlight()
    task.defer(function()
        task.wait(0.2)
        resetting = false
        clearCombatMemory()
        if enabled then
            local hrp = getHRP()
            local hum = getHumanoid()
            if hrp then
                hrp.Anchored = true
                hrp.CFrame = hrp.CFrame - Vector3.new(0, UNDER_OFFSET, 0)
            end
            if hum then
                hum.PlatformStand = true
            end
            ensureLoop()
        end
    end)
end)

refreshCoins()

-- =========================================
-- API
-- =========================================

local API = {}

function API.SetEnabled(value)
    enabled = value == true
    if enabled then
        refreshCoins()
        ensureLoop()
    else
        stopFlight()
        stopLoopIfIdle()
    end
end

function API.GetEnabled() return enabled end

function API.SetHighlightEnabled(value)
    highlightEnabled = value == true
    if highlightEnabled then
        refreshCoins()
        updateHighlights()
        ensureLoop()
    else
        clearAdornments()
        stopLoopIfIdle()
    end
end

function API.GetHighlightEnabled() return highlightEnabled end
function API.GetCollected() return collectedCount end

function API.ResetCounter()
    collectedCount = 0
    clearCombatMemory()
end

function API.Cleanup()
    enabled = false
    highlightEnabled = false
    resetting = false
    stopFlight()
    clearAdornments()
    if loopConn and loopConn.Connected then loopConn:Disconnect() end
    loopConn = nil
    if renderConn and renderConn.Connected then renderConn:Disconnect() end
    renderConn = nil
    if addedConn then addedConn:Disconnect() addedConn = nil end
    if removedConn then removedConn:Disconnect() removedConn = nil end
    if charConn then charConn:Disconnect() charConn = nil end
    if adornGui then pcall(function() adornGui:Destroy() end) adornGui = nil end
    if _G.CoinFarmController == API then _G.CoinFarmController = nil end
end

_G.CoinFarmController = API

print("CoinFarm v10 loaded: under-map flight (20 studs below), touch teleport, 50 reset.")