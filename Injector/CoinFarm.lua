-- Injector/CoinFarm.lua
-- Автофарм Snow Tokens (ServerCoinPart / CoinVisual)
-- Прямой полёт к монете, без сброса курса, фильтр улетающих/новых монет, ресет каждые 50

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
local ignoredCoins = {}      -- [part] = true (навсегда, пока монета существует)
local coinFirstSeen = {}     -- [part] = tick()
local coinInitialY = {}      -- [part] = number
local coinDebounce = {}
local lastHighlight = 0
local collectedCount = 0
local resetting = false

local currentTarget = nil
local flying = false
local loopConn = nil
local renderConn = nil
local addedConn = nil
local removedConn = nil
local charConn = nil

local FLY_SPEED = 20
local HIGHLIGHT_INTERVAL = 0.5
local RESET_AFTER = 50
local SPAWN_DELAY = 0.6      -- ждём появления/приземления новой монеты
local ARRIVE_DISTANCE = 4
local MAX_DISTANCE = 300
local UPWARD_LIMIT = 4       -- если монета поднялась выше начальной Y на 4+ — она уже собрана (анимация)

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

local function registerCoin(part)
    if not part or not part:IsA("BasePart") then return end
    if not coinFirstSeen[part] then
        coinFirstSeen[part] = tick()
        coinInitialY[part] = part.Position.Y
    end
end

local function refreshCoins()
    local list = {}
    for _, part in ipairs(CollectionService:GetTagged("ServerCoinPart")) do
        if part and part:IsA("BasePart") and part.Parent then
            registerCoin(part)
            if not ignoredCoins[part] then
                table.insert(list, part)
            end
        end
    end
    coins = list
end

-- Проверка: можно ли ещё собирать эту монету
local function isCoinValid(coin)
    if not coin or not coin.Parent then return false end
    if ignoredCoins[coin] then return false end

    local visual = getVisual(coin)
    if not visual or not visual.Parent then return false end
    if ignoredCoins[visual] then return false end

    -- 1. Задержка для только что заспавнившейся монеты
    local seen = coinFirstSeen[coin]
    if seen and (tick() - seen) < SPAWN_DELAY then
        return false
    end

    -- 2. Монета улетает вверх (уже собрана / анимация)
    local initY = coinInitialY[coin]
    if initY and coin.Position.Y > initY + UPWARD_LIMIT then
        ignoredCoins[coin] = true
        ignoredCoins[visual] = true
        return false
    end

    local vel = coin.AssemblyLinearVelocity
    if vel and vel.Y > 8 then
        ignoredCoins[coin] = true
        ignoredCoins[visual] = true
        return false
    end

    return true
end

local function getNearestCoin(hrp)
    local nearest, minDist = nil, math.huge
    for _, coin in ipairs(coins) do
        if isCoinValid(coin) then
            local dist = (hrp.Position - coin.Position).Magnitude
            if dist < minDist then
                minDist = dist
                nearest = coin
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
        if isCoinValid(coin) then
            local visual = getVisual(coin)
            if visual and visual.Parent then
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
-- ПОЛЁТ И СБОР
-- =========================================

local function stopFlight(unanchor)
    flying = false
    currentTarget = nil

    if unanchor then
        local hrp = getHRP()
        if hrp then hrp.Anchored = false end
        local hum = getHumanoid()
        if hum then hum.PlatformStand = false end
    end
end

local function clearMemory()
    table.clear(ignoredCoins)
    table.clear(coinDebounce)
    table.clear(coinFirstSeen)
    table.clear(coinInitialY)
    currentTarget = nil
    refreshCoins()
end

local function doReset()
    if resetting then return end
    resetting = true

    stopFlight(true)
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
            clearMemory()
            if enabled then ensureLoop() end
        end
    end)
end

local function collectCoin(coin, hrp)
    if not coin or not hrp or not coin.Parent then return false end
    if ignoredCoins[coin] then return false end

    local now = tick()
    if coinDebounce[coin] and (now - coinDebounce[coin]) < 0.3 then
        return false
    end
    coinDebounce[coin] = now

    local visual = getVisual(coin)

    -- Сразу помечаем собранной навсегда, чтобы не гнаться за анимацией
    ignoredCoins[coin] = true
    if visual then ignoredCoins[visual] = true end

    -- Оказываемся точно в хитбоксе монеты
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

    if visual and adornments[visual] then
        pcall(function() adornments[visual]:Destroy() end)
        adornments[visual] = nil
    end

    collectedCount += 1

    -- Сбрасываем текущую цель, но физику (Anchored/PlatformStand) оставляем включённой,
    -- чтобы сразу без падения перейти к следующей монете
    flying = false
    currentTarget = nil

    if collectedCount >= RESET_AFTER then
        doReset()
    end

    return true
end

local function startFlightLoop()
    if renderConn and renderConn.Connected then return end

    renderConn = RunService.RenderStepped:Connect(function(dt)
        if resetting then return end

        if not enabled then
            if flying then stopFlight(true) end
            return
        end

        if not currentTarget then
            return
        end

        -- Если цель исчезла или оказалась уже собранной (улетела) — бросаем её
        if not currentTarget.Parent or ignoredCoins[currentTarget] then
            stopFlight(false)
            return
        end

        -- Если цель начала улетать вверх (кто-то собрал раньше) — бросаем
        local initY = coinInitialY[currentTarget]
        if initY and currentTarget.Position.Y > initY + UPWARD_LIMIT then
            ignoredCoins[currentTarget] = true
            stopFlight(false)
            return
        end

        local hrp = getHRP()
        if not hrp then
            stopFlight(true)
            return
        end

        if isInLobby() then
            stopFlight(true)
            return
        end

        local hum = getHumanoid()
        local visual = getVisual(currentTarget)
        if not visual or not visual.Parent then
            stopFlight(false)
            return
        end

        if not flying then
            flying = true
            hrp.Anchored = true
            if hum then hum.PlatformStand = true end
        end

        local targetPos = visual.Position
        local diff = targetPos - hrp.Position
        local dist = diff.Magnitude

        if dist <= ARRIVE_DISTANCE then
            collectCoin(currentTarget, hrp)
            return
        end

        -- Прямой плавный полёт к монете со скоростью FLY_SPEED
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
                if flying then stopFlight(true) end
                return
            end

            if isInLobby() then
                if flying then stopFlight(true) end
                return
            end

            local hrp = getHRP()
            if not hrp then
                if flying then stopFlight(true) end
                return
            end

            -- Выбираем новую цель ТОЛЬКО если сейчас никуда не летим
            -- (курс в полёте не сбрасывается)
            if not currentTarget and not flying then
                local nearest = getNearestCoin(hrp)
                if nearest then
                    currentTarget = nearest
                    flying = true
                    hrp.Anchored = true
                    local hum = getHumanoid()
                    if hum then hum.PlatformStand = true end
                    startFlightLoop()
                else
                    -- Монет рядом нет — возвращаем физику
                    if hrp.Anchored then hrp.Anchored = false end
                    local hum = getHumanoid()
                    if hum then hum.PlatformStand = false end
                end
            end
        end)
    end

    startFlightLoop()
end

local function stopLoopIfIdle()
    if not enabled and not highlightEnabled then
        if flying then stopFlight(true) end
        if loopConn and loopConn.Connected then loopConn:Disconnect() end
        loopConn = nil
        if renderConn and renderConn.Connected then renderConn:Disconnect() end
        renderConn = nil
    end
end

-- Слушаем CollectionService
addedConn = CollectionService:GetInstanceAddedSignal("ServerCoinPart"):Connect(function(part)
    registerCoin(part)
    refreshCoins()
end)

removedConn = CollectionService:GetInstanceRemovedSignal("ServerCoinPart"):Connect(function(part)
    ignoredCoins[part] = nil
    coinFirstSeen[part] = nil
    coinInitialY[part] = nil
    coinDebounce[part] = nil
    refreshCoins()
end)

-- После респавна сбрасываем память и продолжаем сбор
charConn = LocalPlayer.CharacterAdded:Connect(function()
    stopFlight(true)
    task.defer(function()
        task.wait(0.2)
        resetting = false
        clearMemory()
        if enabled then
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
        stopFlight(true)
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
    clearMemory()
end

function API.Cleanup()
    enabled = false
    highlightEnabled = false
    resetting = false
    stopFlight(true)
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

print("CoinFarm v11 loaded: direct flight, locked course, filters flying/spawning coins, 50 reset.")