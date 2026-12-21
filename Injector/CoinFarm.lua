-- Injector/CoinFarm.lua
-- Улучшенный автофарм Snow Tokens: полёт дугой (вверх -> вниз), фиксация цели, надёжная подсветка

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

if _G.CoinFarmController and type(_G.CoinFarmController.Cleanup) == "function" then
    pcall(_G.CoinFarmController.Cleanup)
end

local enabled = false
local highlightEnabled = false
local flyingToCoin = false
local currentTarget = nil
local loopConnection = nil
local collectedCount = 0

local cachedTokens = {}
local lastScanTime = 0
local lastHighlightTime = 0

local FLY_SPEED = 35
local SCAN_INTERVAL = 1.0
local HIGHLIGHT_INTERVAL = 0.5
local SEARCH_RADIUS = 1500
local ARC_HEIGHT = 14 -- на сколько studs подниматься вверх перед полётом

local adornFolder = nil
local tokenAdornments = {}

local function getHRP()
    local character = LocalPlayer.Character
    if not character then return nil end
    return character:FindFirstChild("HumanoidRootPart")
end

-- =========================================
-- ПОИСК ТОКЕНОВ (С КЭШЕМ, ЧТОБЫ НЕ ЛАГАЛО)
-- =========================================

local function isTokenPart(obj)
    if not obj:IsA("BasePart") then return false end
    if obj:IsDescendantOf(workspace.Terrain) then return false end

    -- Игнорируем части персонажа
    if LocalPlayer.Character and obj:IsDescendantOf(LocalPlayer.Character) then
        return false
    end

    -- Слишком большие части — это точно геометрия/деревья
    if obj.Size.Magnitude > 25 then return false end

    local name = string.lower(obj.Name)
    local parentName = obj.Parent and string.lower(obj.Parent.Name) or ""

    -- Точные совпадения для токенов/монет
    if name:find("token") or name:find("flake") or name:find("coin") then
        return true
    end

    -- "snow" берём только если это небольшая деталь или лежит в папке коллектаблов
    if name:find("snow") then
        if parentName:find("coin") or parentName:find("token") or parentName:find("collect") then
            return true
        end
        if obj.Size.Magnitude <= 8 then
            return true
        end
    end

    return false
end

local function refreshTokenCache()
    local list = {}
    for _, obj in ipairs(workspace:GetDescendants()) do
        if isTokenPart(obj) then
            table.insert(list, obj)
        end
    end
    cachedTokens = list
end

local function getValidTokens()
    local valid = {}
    for _, part in ipairs(cachedTokens) do
        if part and part.Parent then
            table.insert(valid, part)
        end
    end
    return valid
end

local function getNearestToken(hrp)
    local tokens = getValidTokens()
    local nearest, minDist = nil, SEARCH_RADIUS

    for _, token in ipairs(tokens) do
        local dist = (hrp.Position - token.Position).Magnitude
        if dist < minDist then
            minDist = dist
            nearest = token
        end
    end

    return nearest, minDist
end

-- =========================================
-- ПОДСВЕТКА (BoxHandleAdornment — без лимита 31)
-- =========================================

local function getAdornFolder()
    if adornFolder and adornFolder.Parent then
        return adornFolder
    end

    local old = PlayerGui:FindFirstChild("TokenHighlightGui")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "TokenHighlightGui"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.Parent = PlayerGui

    adornFolder = gui
    return gui
end

local function clearHighlights()
    for token, adorn in pairs(tokenAdornments) do
        if adorn then
            pcall(function() adorn:Destroy() end)
        end
    end
    table.clear(tokenAdornments)
end

local function updateHighlights()
    if not highlightEnabled then
        clearHighlights()
        return
    end

    local gui = getAdornFolder()
    local tokens = getValidTokens()

    -- Ограничиваем количество подсвечиваемых токенов, чтобы не просаживать FPS
    local maxCount = 50
    local activeSet = {}

    local count = 0
    for _, token in ipairs(tokens) do
        if count >= maxCount then break end
        count += 1
        activeSet[token] = true

        if not tokenAdornments[token] then
            local adorn = Instance.new("BoxHandleAdornment")
            adorn.Name = "TokenAdornment"
            adorn.Adornee = token
            adorn.AlwaysOnTop = true
            adorn.ZIndex = 5
            adorn.Transparency = 0.25
            adorn.Color3 = Color3.fromRGB(80, 210, 255)
            adorn.Size = token.Size + Vector3.new(1, 1, 1)
            adorn.Parent = gui
            tokenAdornments[token] = adorn
        end
    end

    for token, adorn in pairs(tokenAdornments) do
        if not activeSet[token] or not token.Parent then
            pcall(function() adorn:Destroy() end)
            tokenAdornments[token] = nil
        end
    end
end

-- =========================================
-- ПОЛЁТ ДУГОЙ: ВВЕРХ -> ПО ГОРИЗОНТАЛИ -> ВНИЗ
-- =========================================

local function touchToken(token, hrp)
    if not token or not hrp or not token.Parent then return end
    pcall(function()
        firetouchinterest(hrp, token, 0)
        firetouchinterest(hrp, token, 1)
    end)
end

local function tweenPartTo(part, targetPos, duration)
    local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local goal = { CFrame = CFrame.new(targetPos) }
    local tween = TweenService:Create(part, info, goal)

    local done = false
    local completedConn
    completedConn = tween.Completed:Connect(function()
        done = true
    end)

    tween:Play()

    -- Ждём завершения или отмены
    while not done do
        if not enabled or not part or not part.Parent then
            tween:Cancel()
            if completedConn then completedConn:Disconnect() end
            return false
        end
        task.wait(0.03)
    end

    if completedConn then completedConn:Disconnect() end
    return true
end

local function flyToToken(token)
    if flyingToCoin or not token or not token.Parent then return end

    local hrp = getHRP()
    if not hrp then return end

    flyingToCoin = true
    currentTarget = token

    -- Если включён Fly, временно ставим на паузу, чтобы не конфликтовал
    local flyCtrl = _G.FlyController
    local flyWasEnabled = flyCtrl and type(flyCtrl.GetEnabled) == "function" and flyCtrl.GetEnabled()
    if flyWasEnabled and type(flyCtrl.SetEnabled) == "function" then
        flyCtrl.SetEnabled(false)
    end

    local wasAnchored = hrp.Anchored
    hrp.Anchored = true

    local startPos = hrp.Position
    local targetPos = token.Position

    -- 1. Подъём вверх над препятствиями
    local safeY = math.max(startPos.Y, targetPos.Y) + ARC_HEIGHT
    local upPos = Vector3.new(startPos.X, safeY, startPos.Z)

    local distUp = (upPos - startPos).Magnitude
    local ok = tweenPartTo(hrp, upPos, math.clamp(distUp / FLY_SPEED, 0.08, 0.8))

    -- 2. Полёт по горизонтали над целью
    if ok and token.Parent then
        local overPos = Vector3.new(targetPos.X, safeY, targetPos.Z)
        local distOver = (overPos - upPos).Magnitude
        ok = tweenPartTo(hrp, overPos, math.clamp(distOver / FLY_SPEED, 0.08, 1.5))
    else
        ok = false
    end

    -- 3. Спуск вниз к токену
    if ok and token.Parent then
        local downPos = targetPos + Vector3.new(0, 2.5, 0)
        local distDown = (downPos - hrp.Position).Magnitude
        tweenPartTo(hrp, downPos, math.clamp(distDown / FLY_SPEED, 0.08, 0.8))
    end

    -- Сбор
    if token and token.Parent and enabled then
        touchToken(token, hrp)
        collectedCount += 1
    end

    -- Возвращаем физику
    if hrp and hrp.Parent then
        hrp.Anchored = wasAnchored
    end

    if flyWasEnabled and flyCtrl and type(flyCtrl.SetEnabled) == "function" then
        flyCtrl.SetEnabled(true)
    end

    flyingToCoin = false
    currentTarget = nil
end

-- =========================================
-- ОСНОВНОЙ ЦИКЛ
-- =========================================

local function ensureLoop()
    if (enabled or highlightEnabled) and not loopConnection then
        loopConnection = RunService.Heartbeat:Connect(function()
            local now = tick()

            -- Обновление списка токенов раз в секунду
            if now - lastScanTime >= SCAN_INTERVAL then
                lastScanTime = now
                refreshTokenCache()
            end

            -- Обновление подсветки
            if highlightEnabled and (now - lastHighlightTime >= HIGHLIGHT_INTERVAL) then
                lastHighlightTime = now
                updateHighlights()
            end

            -- Автофарм
            if enabled and not flyingToCoin then
                local hrp = getHRP()
                if hrp then
                    local nearest = getNearestToken(hrp)
                    if nearest then
                        task.spawn(function()
                            flyToToken(nearest)
                        end)
                    end
                end
            end
        end)
    end
end

local function stopLoopIfIdle()
    if not enabled and not highlightEnabled and loopConnection then
        loopConnection:Disconnect()
        loopConnection = nil
    end
end

-- =========================================
-- API
-- =========================================

local API = {}

function API.SetEnabled(value)
    enabled = value == true
    if enabled then
        refreshTokenCache()
        ensureLoop()
    else
        stopLoopIfIdle()
    end
end

function API.GetEnabled()
    return enabled
end

function API.SetHighlightEnabled(value)
    highlightEnabled = value == true
    if highlightEnabled then
        refreshTokenCache()
        updateHighlights()
        ensureLoop()
    else
        clearHighlights()
        stopLoopIfIdle()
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
    enabled = false
    highlightEnabled = false
    if loopConnection then
        loopConnection:Disconnect()
        loopConnection = nil
    end
    clearHighlights()
    if adornFolder then
        pcall(function() adornFolder:Destroy() end)
        adornFolder = nil
    end
    if _G.CoinFarmController == API then
        _G.CoinFarmController = nil
    end
end

_G.CoinFarmController = API

print("CoinFarm v2 loaded (arc flight: up -> over -> down + reliable adornment highlight).")