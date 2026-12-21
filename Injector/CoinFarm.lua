-- Injector/CoinFarm.lua
-- Строгий поиск Snow Tokens, прямой полёт с ретаргетом на ближайшую цель, лёгкая подсветка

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

local cachedTokens = {}
local tokenDebounce = {}
local lastScan = 0
local lastHighlight = 0
local lastRetarget = 0
local collectedCount = 0

local currentTarget = nil
local activeTween = nil
local loopConn = nil

local FLY_SPEED = 70
local SCAN_INTERVAL = 0.7
local HIGHLIGHT_INTERVAL = 1.0
local RETARGET_INTERVAL = 0.05
local TOUCH_DISTANCE = 5

local adornGui = nil
local adornments = {}

local function getHRP()
    local char = LocalPlayer.Character
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart")
end

-- Строгий фильтр: только настоящие токены/монеты
local function isTokenPart(part)
    if not part or not part:IsA("BasePart") then return false end
    if part:IsDescendantOf(workspace.Terrain) then return false end
    if LocalPlayer.Character and part:IsDescendantOf(LocalPlayer.Character) then return false end

    -- Отсекаем декор и крупные объекты
    local size = part.Size
    local maxDim = math.max(size.X, size.Y, size.Z)
    if maxDim > 10 or maxDim < 0.3 then return false end

    local name = string.lower(part.Name)
    if name:find("snowman") or name:find("snowball") or name:find("roof")
        or name:find("tree") or name:find("gift") or name:find("present")
        or name:find("ice") or name:find("door") or name:find("knife") or name:find("gun") then
        return false
    end

    -- Основной признак: токены обычно имеют TouchInterest или ProximityPrompt
    local hasTouch = part:FindFirstChildOfClass("TouchInterest") ~= nil
    local hasPrompt = part:FindFirstChildOfClass("ProximityPrompt") ~= nil
    if not hasTouch and not hasPrompt then
        return false
    end

    -- Имя должно явно указывать на токен/монету
    if name:find("token") or name:find("coin") or name:find("flake") then
        return true
    end

    -- Если имя "snow", но есть TouchInterest и часть маленькая — это может быть токен
    if name:find("snow") and hasTouch then
        return true
    end

    -- Обобщённые имена (Collect, Loot и т.п.)
    if name:find("collect") or name:find("loot") then
        return true
    end

    return false
end

local function scanTokens()
    local list = {}
    for _, obj in ipairs(workspace:GetDescendants()) do
        if isTokenPart(obj) then
            table.insert(list, obj)
        end
    end
    cachedTokens = list
end

local function getNearestToken(hrp)
    local nearest, minDist = nil, math.huge
    for _, token in ipairs(cachedTokens) do
        if token and token.Parent then
            local dist = (hrp.Position - token.Position).Magnitude
            if dist < minDist then
                minDist = dist
                nearest = token
            end
        end
    end
    return nearest, minDist
end

-- Лёгкая подсветка через BoxHandleAdornment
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
    for token, adorn in pairs(adornments) do
        if adorn then
            pcall(function() adorn:Destroy() end)
        end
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
    local limit = 40
    local count = 0

    for _, token in ipairs(cachedTokens) do
        if token and token.Parent and count < limit then
            count += 1
            active[token] = true

            if not adornments[token] then
                local adorn = Instance.new("BoxHandleAdornment")
                adorn.Name = "TokenBox"
                adorn.Adornee = token
                adorn.AlwaysOnTop = true
                adorn.ZIndex = 5
                adorn.Transparency = 0.25
                adorn.Color3 = Color3.fromRGB(80, 210, 255)
                adorn.Size = token.Size + Vector3.new(1, 1, 1)
                adorn.Parent = gui
                adornments[token] = adorn
            end
        end
    end

    for token, adorn in pairs(adornments) do
        if not active[token] or not token.Parent then
            pcall(function() adorn:Destroy() end)
            adornments[token] = nil
        end
    end
end

-- Сбор токена
local function touchToken(token, hrp)
    if not token or not hrp or not token.Parent then return false end

    local now = tick()
    if tokenDebounce[token] and (now - tokenDebounce[token]) < 0.4 then
        return false
    end
    tokenDebounce[token] = now

    pcall(function()
        firetouchinterest(hrp, token, 0)
        firetouchinterest(hrp, token, 1)
    end)

    -- Дополнительно: ClickDetector / ProximityPrompt, если есть
    local cd = token:FindFirstChildOfClass("ClickDetector")
    if cd then pcall(function() fireclickdetector(cd) end) end

    local prompt = token:FindFirstChildOfClass("ProximityPrompt")
    if not prompt and token.Parent then
        prompt = token.Parent:FindFirstChildOfClass("ProximityPrompt")
    end
    if prompt then pcall(function() fireproximityprompt(prompt) end) end

    return true
end

-- Прямой полёт с динамической сменой цели
local function cancelCurrentTween()
    if activeTween then
        pcall(function() activeTween:Cancel() end)
        activeTween = nil
    end
    currentTarget = nil
end

local function startTweenTo(token, hrp, dist)
    cancelCurrentTween()
    currentTarget = token

    local duration = math.clamp(dist / FLY_SPEED, 0.08, 1.2)
    local goal = { CFrame = CFrame.new(token.Position) }
    local tween = TweenService:Create(hrp, TweenInfo.new(duration, Enum.EasingStyle.Linear), goal)

    activeTween = tween
    tween:Play()

    tween.Completed:Connect(function(state)
        if activeTween == tween then
            activeTween = nil
        end
        if state == Enum.PlaybackState.Completed and token and token.Parent then
            if touchToken(token, hrp) then
                collectedCount += 1
            end
        end
    end)
end

local function ensureLoop()
    if loopConn then return end

    loopConn = RunService.Heartbeat:Connect(function()
        local now = tick()

        if now - lastScan >= SCAN_INTERVAL then
            lastScan = now
            scanTokens()
        end

        if highlightEnabled and (now - lastHighlight >= HIGHLIGHT_INTERVAL) then
            lastHighlight = now
            updateHighlights()
        end

        if not enabled then
            cancelCurrentTween()
            return
        end

        local hrp = getHRP()
        if not hrp then
            cancelCurrentTween()
            return
        end

        if now - lastRetarget >= RETARGET_INTERVAL then
            lastRetarget = now

            local nearest, dist = getNearestToken(hrp)
            if nearest then
                if dist <= TOUCH_DISTANCE then
                    if touchToken(nearest, hrp) then
                        collectedCount += 1
                    end
                    if currentTarget == nearest then
                        cancelCurrentTween()
                    end
                else
                    if nearest ~= currentTarget then
                        startTweenTo(nearest, hrp, dist)
                    end
                end
            else
                cancelCurrentTween()
            end
        end
    end)
end

local function stopLoopIfIdle()
    if not enabled and not highlightEnabled and loopConn then
        loopConn:Disconnect()
        loopConn = nil
        cancelCurrentTween()
    end
end

local API = {}

function API.SetEnabled(value)
    enabled = value == true
    if enabled then
        scanTokens()
        ensureLoop()
    else
        cancelCurrentTween()
        stopLoopIfIdle()
    end
end

function API.GetEnabled()
    return enabled
end

function API.SetHighlightEnabled(value)
    highlightEnabled = value == true
    if highlightEnabled then
        scanTokens()
        updateHighlights()
        ensureLoop()
    else
        clearAdornments()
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
    cancelCurrentTween()
    clearAdornments()
    if loopConn then
        loopConn:Disconnect()
        loopConn = nil
    end
    if adornGui then
        pcall(function() adornGui:Destroy() end)
        adornGui = nil
    end
    if _G.CoinFarmController == API then
        _G.CoinFarmController = nil
    end
end

_G.CoinFarmController = API

print("CoinFarm v4 loaded: strict token filter (TouchInterest/Prompt) + direct flight + light adornment.")