-- Injector/CoinFarm.lua
-- Автофарм Snow Tokens (ServerCoinPart / CoinVisual)
-- Долетает до самой снежинки, подтверждает сбор (счётчик/исчезновение/взлёт),
-- курс в полёте не сбрасывает, ресет каждые 50 монет.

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
local ignoredCoins = {}      -- [part] = true только после подтверждения/взлёта
local coinFirstSeen = {}
local coinBaseY = {}
local lastHighlight = 0
local collectedCount = 0
local resetting = false

local currentTarget = nil
local flying = false
local touching = false
local touchStart = nil
local touchSnapshot = nil
local touchBaseY = nil
local loopConn = nil
local renderConn = nil
local addedConn = nil
local removedConn = nil
local charConn = nil

local FLY_SPEED = 20
local HIGHLIGHT_INTERVAL = 0.5
local RESET_AFTER = 50
local SPAWN_DELAY = 0.6
local ARRIVE_DISTANCE = 1.5      -- долетаем почти в центр снежинки
local TOUCH_RANGE = 2.5          -- начинаем касаться с этого расстояния
local TOUCH_TIMEOUT = 0.45       -- если не собралось за это время — пробуем ещё
local MAX_DISTANCE = 300
local FLY_UP_IGNORE = 2.5        -- если монета улетела выше базы на 2.5+ — она уже собрана

local adornGui = nil
local adornments = {}

local ensureLoop
local startFlightLoop
local doReset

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

-- =========================================
-- СЧЁТЧИК (атрибуты игрока + leaderstats)
-- =========================================

local function getCounters()
    local result = {}
    local ok, attrs = pcall(function()
        return LocalPlayer:GetAttributes()
    end)
    if ok and type(attrs) == "table" then
        for k, v in pairs(attrs) do
            if type(v) == "number" then
                result["attr:" .. tostring(k)] = v
            end
        end
    end

    local stats = LocalPlayer:FindFirstChild("leaderstats")
    if stats then
        for _, ch in ipairs(stats:GetChildren()) do
            if ch:IsA("IntValue") or ch:IsA("NumberValue") then
                result["stat:" .. ch.Name] = ch.Value
            end
        end
    end

    return result
end

local function counterIncreased(before)
    if not before then return false end
    local now = getCounters()
    for key, val in pairs(now) do
        local old = before[key]
        if old and val > old then
            return true, key, old, val
        end
    end
    return false
end

-- =========================================
-- МОНЕТЫ
-- =========================================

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

local function getTouchParts(coin, visual)
    local parts = {}
    local seen = {}

    local function addPart(p)
        if p and p:IsA("BasePart") and not seen[p] then
            seen[p] = true
            table.insert(parts, p)
        end
    end

    addPart(coin)
    addPart(visual)
    if visual then
        for _, d in ipairs(visual:GetDescendants()) do
            if d:IsA("BasePart") then addPart(d) end
        end
    end
    if coin and coin ~= visual then
        for _, d in ipairs(coin:GetDescendants()) do
            if d:IsA("BasePart") then addPart(d) end
        end
    end

    return parts
end

local function fireTouches(hrp, coin, visual)
    if not hrp then return end
    hrp.CanTouch = true
    local parts = getTouchParts(coin, visual)
    for _, p in ipairs(parts) do
        pcall(function()
            firetouchinterest(hrp, p, 0)
            firetouchinterest(hrp, p, 1)
        end)
    end
end

local function registerCoin(part)
    if not part or not part:IsA("BasePart") then return end
    if not coinFirstSeen[part] then
        coinFirstSeen[part] = tick()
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

local function isFlyingUp(coin, visual)
    local base = coinBaseY[coin]
    if not base then return false end

    local yCoin = coin.Position.Y
    local yVisual = visual and visual.Position.Y or yCoin
    if math.max(yCoin, yVisual) > base + FLY_UP_IGNORE then
        return true
    end

    local v = coin.AssemblyLinearVelocity
    if v and v.Y > 6 then
        return true
    end
    if visual then
        local vv = visual.AssemblyLinearVelocity
        if vv and vv.Y > 6 then
            return true
        end
    end

    return false
end

local function updateBaseY()
    local now = tick()
    for _, coin in ipairs(coins) do
        if coin and coin.Parent and not coinBaseY[coin] and not ignoredCoins[coin] then
            local seen = coinFirstSeen[coin]
            if seen and (now - seen) >= SPAWN_DELAY then
                local visual = getVisual(coin)
                local y = math.min(coin.Position.Y, visual and visual.Position.Y or coin.Position.Y)
                coinBaseY[coin] = y
            end
        end
    end
end

local function isCoinAvailable(coin)
    if not coin or not coin.Parent then return false end
    if ignoredCoins[coin] then return false end

    local visual = getVisual(coin)
    if not visual or not visual.Parent then return false end
    if ignoredCoins[visual] then return false end

    local seen = coinFirstSeen[coin]
    if not seen or (tick() - seen) < SPAWN_DELAY then
        return false
    end

    -- Если монета уже улетает вверх (собрана кем-то) — игнорируем
    if isFlyingUp(coin, visual) then
        ignoredCoins[coin] = true
        ignoredCoins[visual] = true
        return false
    end

    return true
end

local function getNearestCoin(hrp)
    local nearest, minDist = nil, math.huge
    for _, coin in ipairs(coins) do
        if isCoinAvailable(coin) then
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
-- ПОДСВЕТКА (аккуратная, без огромного куба)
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
        if isCoinAvailable(coin) then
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
                    adorn.Size = visual.Size + Vector3.new(0.3, 0.3, 0.3) -- плотно по снежинке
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
-- ПОЛЁТ И СБОР С ПОДТВЕРЖДЕНИЕМ
-- =========================================

local function restorePhysics()
    flying = false
    touching = false
    touchStart = nil
    touchSnapshot = nil
    touchBaseY = nil
    currentTarget = nil

    local hrp = getHRP()
    if hrp then
        hrp.Anchored = false
        hrp.AssemblyLinearVelocity = Vector3.zero
    end
    local hum = getHumanoid()
    if hum then
        hum.PlatformStand = false
    end
end

local function clearMemory()
    table.clear(ignoredCoins)
    table.clear(coinFirstSeen)
    table.clear(coinBaseY)
    currentTarget = nil
    touching = false
    touchStart = nil
    touchSnapshot = nil
    touchBaseY = nil
    refreshCoins()
end

doReset = function()
    if resetting then return end
    resetting = true

    restorePhysics()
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

local function confirmCollected(coin, visual)
    -- 1. Исчезла
    if not coin.Parent or not visual.Parent then
        return true
    end

    -- 2. Улетела вверх после нашего касания
    if touchBaseY and math.max(coin.Position.Y, visual.Position.Y) > touchBaseY + 1.5 then
        return true
    end

    -- 3. Увеличился счётчик (атрибуты/leaderstats)
    if counterIncreased(touchSnapshot) then
        return true
    end

    return false
end

startFlightLoop = function()
    if renderConn and renderConn.Connected then return end

    renderConn = RunService.RenderStepped:Connect(function(dt)
        if resetting then return end

        if not enabled then
            if flying or touching then restorePhysics() end
            return
        end

        if not currentTarget then
            return
        end

        if not currentTarget.Parent or ignoredCoins[currentTarget] then
            restorePhysics()
            return
        end

        local hrp = getHRP()
        if not hrp then
            restorePhysics()
            return
        end

        if isInLobby() then
            restorePhysics()
            return
        end

        local hum = getHumanoid()
        local visual = getVisual(currentTarget)
        if not visual or not visual.Parent then
            restorePhysics()
            return
        end

        local targetPos = visual.Position
        local diff = targetPos - hrp.Position
        local dist = diff.Magnitude

        if dist > TOUCH_RANGE then
            -- Фаза полёта: держим Anchored и летим ровно к снежинке
            touching = false
            touchStart = nil
            touchSnapshot = nil
            touchBaseY = nil

            if not flying then
                flying = true
                hrp.Anchored = true
                if hum then hum.PlatformStand = true end
            end

            local step = math.min(dist, FLY_SPEED * dt)
            local newPos = hrp.Position + diff.Unit * step
            hrp.CFrame = CFrame.new(newPos, newPos + hrp.CFrame.LookVector)
            return
        end

        -- Фаза касания: снимаем Anchored, чтобы сработал физический Touched + firetouchinterest
        flying = false
        if not touching then
            touching = true
            touchStart = tick()
            touchSnapshot = getCounters()
            touchBaseY = math.min(currentTarget.Position.Y, visual.Position.Y)

            hrp.Anchored = false
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            if hum then hum.PlatformStand = false end
        end

        -- Держим персонажа в самой снежинке
        hrp.CFrame = CFrame.new(targetPos)
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero

        -- Прожимаем касание по всем частям (Coin_Server, CoinVisual и её меши)
        fireTouches(hrp, currentTarget, visual)

        -- Проверяем, реально ли собралась монета
        if confirmCollected(currentTarget, visual) then
            ignoredCoins[currentTarget] = true
            ignoredCoins[visual] = true
            collectedCount += 1

            -- Подсветку с собранной убираем
            if adornments[visual] then
                pcall(function() adornments[visual]:Destroy() end)
                adornments[visual] = nil
            end

            -- Сбрасываем цель, чтобы сразу взять следующую
            touching = false
            touchStart = nil
            touchSnapshot = nil
            touchBaseY = nil
            currentTarget = nil

            if collectedCount >= RESET_AFTER then
                doReset()
            else
                -- Остаёмся в воздухе, но снимаем привязку на случай отсутствия монет рядом;
                -- next coin подхватится в Heartbeat
                hrp.Anchored = false
                if hum then hum.PlatformStand = false end
            end
            return
        end

        -- Если долго не собирается (0.45 сек) — не игнорируем, а пробуем ещё:
        -- чуть смещаемся в центр Coin_Server и продолжаем прожимать
        if tick() - touchStart > TOUCH_TIMEOUT then
            touchStart = tick()
            hrp.CFrame = CFrame.new(currentTarget.Position)
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            fireTouches(hrp, currentTarget, visual)
        end
    end)
end

ensureLoop = function()
    if not (loopConn and loopConn.Connected) then
        loopConn = RunService.Heartbeat:Connect(function()
            if resetting then return end

            local now = tick()
            updateBaseY()

            if highlightEnabled and (now - lastHighlight >= HIGHLIGHT_INTERVAL) then
                lastHighlight = now
                updateHighlights()
            end

            if not enabled then
                if flying or touching then restorePhysics() end
                return
            end

            if isInLobby() then
                if flying or touching then restorePhysics() end
                return
            end

            local hrp = getHRP()
            if not hrp then
                if flying or touching then restorePhysics() end
                return
            end

            -- Выбор новой цели ТОЛЬКО если сейчас нет цели.
            -- В полёте курс не сбрасывается.
            if not currentTarget then
                local nearest = getNearestCoin(hrp)
                if nearest then
                    currentTarget = nearest
                    flying = false
                    touching = false
                    touchStart = nil
                    touchSnapshot = nil
                    touchBaseY = nil
                    startFlightLoop()
                else
                    -- Монет нет — возвращаем физику, чтобы персонаж не висел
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
        if flying or touching then restorePhysics() end
        if loopConn and loopConn.Connected then loopConn:Disconnect() end
        loopConn = nil
        if renderConn and renderConn.Connected then renderConn:Disconnect() end
        renderConn = nil
    end
end

-- CollectionService события
addedConn = CollectionService:GetInstanceAddedSignal("ServerCoinPart"):Connect(function(part)
    registerCoin(part)
    refreshCoins()
end)

removedConn = CollectionService:GetInstanceRemovedSignal("ServerCoinPart"):Connect(function(part)
    ignoredCoins[part] = nil
    coinFirstSeen[part] = nil
    coinBaseY[part] = nil
    refreshCoins()
end)

-- Респавн: очищаем память и продолжаем
charConn = LocalPlayer.CharacterAdded:Connect(function()
    restorePhysics()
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
        restorePhysics()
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
    restorePhysics()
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

print("CoinFarm v12 loaded: touch confirm via counter/fly-up/disappear, tight highlight, locked course.")