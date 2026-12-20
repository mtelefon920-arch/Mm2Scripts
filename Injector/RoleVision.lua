
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- =========================================
-- НАСТРОЙКИ
-- =========================================

local ENABLED = false
local MINIMIZED = false

local ROLE_COLORS = {
    Innocent = Color3.fromRGB(0, 255, 0),
    Murderer = Color3.fromRGB(255, 0, 0),
    Sheriff = Color3.fromRGB(0, 100, 255)
}

-- =========================================
-- ОЧИСТКА СТАРОГО GUI
-- =========================================

local oldGui = PlayerGui:FindFirstChild("RoleHighlightPanel")
if oldGui then
    oldGui:Destroy()
end

-- =========================================
-- СОЗДАНИЕ GUI
-- =========================================

local Gui = Instance.new("ScreenGui")
Gui.Name = "RoleHighlightPanel"
Gui.ResetOnSpawn = false
Gui.Parent = PlayerGui

local Main = Instance.new("Frame")
Main.Name = "Main"
Main.Size = UDim2.fromOffset(370, 96)
Main.Position = UDim2.new(0, 25, 0.3, 0)
Main.BackgroundColor3 = Color3.fromRGB(17, 17, 20)
Main.BorderSizePixel = 0
Main.Parent = Gui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 10)
MainCorner.Parent = Main

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(55, 55, 65)
MainStroke.Thickness = 1
MainStroke.Parent = Main

-- =========================================
-- ЗАГОЛОВОК
-- =========================================

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 34)
Header.BackgroundColor3 = Color3.fromRGB(29, 29, 34)
Header.BorderSizePixel = 0
Header.Parent = Main

local HeaderCorner = Instance.new("UICorner")
HeaderCorner.CornerRadius = UDim.new(0, 10)
HeaderCorner.Parent = Header

local DragArea = Instance.new("TextButton")
DragArea.Size = UDim2.new(1, -75, 1, 0)
DragArea.BackgroundTransparency = 1
DragArea.Text = ""
DragArea.Parent = Header

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -12, 1, 0)
Title.Position = UDim2.fromOffset(12, 0)
Title.BackgroundTransparency = 1
Title.Text = "ROLE VISION"
Title.TextColor3 = Color3.new(1, 1, 1)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = DragArea

-- Свернуть
local Minimize = Instance.new("TextButton")
Minimize.Size = UDim2.fromOffset(30, 25)
Minimize.Position = UDim2.new(1, -67, 0, 4)
Minimize.BackgroundColor3 = Color3.fromRGB(50, 50, 57)
Minimize.Text = "−"
Minimize.TextColor3 = Color3.new(1, 1, 1)
Minimize.TextSize = 20
Minimize.Font = Enum.Font.GothamBold
Minimize.Parent = Header

local MinCorner = Instance.new("UICorner")
MinCorner.CornerRadius = UDim.new(0, 6)
MinCorner.Parent = Minimize

-- Закрыть
local Close = Instance.new("TextButton")
Close.Size = UDim2.fromOffset(30, 25)
Close.Position = UDim2.new(1, -34, 0, 4)
Close.BackgroundColor3 = Color3.fromRGB(50, 50, 57)
Close.Text = "×"
Close.TextColor3 = Color3.fromRGB(255, 75, 75)
Close.TextSize = 20
Close.Font = Enum.Font.GothamBold
Close.Parent = Header

local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 6)
CloseCorner.Parent = Close

-- =========================================
-- ОСНОВНАЯ НАСТРОЙКА
-- =========================================

local Content = Instance.new("Frame")
Content.Size = UDim2.new(1, 0, 1, -34)
Content.Position = UDim2.fromOffset(0, 34)
Content.BackgroundTransparency = 1
Content.Parent = Main

-- Текст слева
local Heading = Instance.new("TextLabel")
Heading.Position = UDim2.fromOffset(14, 10)
Heading.Size = UDim2.new(1, -130, 0, 38)
Heading.BackgroundTransparency = 1
Heading.Text = "Отображение персонажей"
Heading.TextColor3 = Color3.fromRGB(245, 245, 245)
Heading.Font = Enum.Font.GothamBold
Heading.TextSize = 13
Heading.TextXAlignment = Enum.TextXAlignment.Left
Heading.Parent = Content

-- Переключатель справа
local Switch = Instance.new("TextButton")
Switch.Size = UDim2.fromOffset(88, 30)
Switch.Position = UDim2.new(1, -102, 0, 13)
Switch.BackgroundColor3 = Color3.fromRGB(190, 45, 45)
Switch.Text = ""
Switch.AutoButtonColor = false
Switch.Parent = Content

local SwitchCorner = Instance.new("UICorner")
SwitchCorner.CornerRadius = UDim.new(1, 0)
SwitchCorner.Parent = Switch

-- Текст внутри переключателя
local SwitchText = Instance.new("TextLabel")
SwitchText.Size = UDim2.new(1, 0, 1, 0)
SwitchText.BackgroundTransparency = 1
SwitchText.Text = "ВЫКЛ"
SwitchText.TextColor3 = Color3.new(1, 1, 1)
SwitchText.Font = Enum.Font.GothamBold
SwitchText.TextSize = 10
SwitchText.Parent = Switch

-- Белый ползунок
local Knob = Instance.new("Frame")
Knob.Size = UDim2.fromOffset(22, 22)
Knob.Position = UDim2.fromOffset(4, 4)
Knob.BackgroundColor3 = Color3.new(1, 1, 1)
Knob.BorderSizePixel = 0
Knob.ZIndex = 3
Knob.Parent = Switch

local KnobCorner = Instance.new("UICorner")
KnobCorner.CornerRadius = UDim.new(1, 0)
KnobCorner.Parent = Knob

-- =========================================
-- ОПРЕДЕЛЕНИЕ РОЛЕЙ
-- =========================================

local function getRole(player)

    local role = player:GetAttribute("Role")

    if typeof(role) ~= "string" then
        local value = player:FindFirstChild("Role")

        if value and value:IsA("StringValue") then
            role = value.Value
        end
    end

    if typeof(role) ~= "string" then
        return nil
    end

    role = string.lower(role)

    if role == "innocent"
        or role == "невинный"
        or role == "невинные" then

        return "Innocent"

    elseif role == "murderer"
        or role == "killer"
        or role == "убийца" then

        return "Murderer"

    elseif role == "sheriff"
        or role == "шериф" then

        return "Sheriff"
    end

    return nil
end

-- =========================================
-- ПОДСВЕТКА
-- =========================================

local function updatePlayer(player)

    if player == LocalPlayer then
        return
    end

    local character = player.Character
    if not character then
        return
    end

    local highlight = character:FindFirstChild("RoleHighlight")

    if not ENABLED then
        if highlight then
            highlight.Enabled = false
        end
        return
    end

    local role = getRole(player)
    local color = role and ROLE_COLORS[role]

    if not color then
        if highlight then
            highlight.Enabled = false
        end
        return
    end

    if not highlight then
        highlight = Instance.new("Highlight")
        highlight.Name = "RoleHighlight"
        highlight.Parent = character
    end

    highlight.Enabled = true
    highlight.FillColor = color
    highlight.OutlineColor = color
    highlight.FillTransparency = 0.4
    highlight.OutlineTransparency = 0

    -- Видимость сквозь стены
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
end

local function updateAllPlayers()

    for _, player in ipairs(Players:GetPlayers()) do
        updatePlayer(player)
    end
end

-- =========================================
-- ПЕРЕКЛЮЧАТЕЛЬ
-- =========================================

local function updateSwitch()

    local background
    local knobPosition

    if ENABLED then

        background = Color3.fromRGB(30, 175, 85)
        knobPosition = UDim2.new(1, -26, 0, 4)
        SwitchText.Text = "ВКЛ"

    else

        background = Color3.fromRGB(190, 45, 45)
        knobPosition = UDim2.fromOffset(4, 4)
        SwitchText.Text = "ВЫКЛ"
    end

    TweenService:Create(
        Switch,
        TweenInfo.new(0.18, Enum.EasingStyle.Quad),
        {BackgroundColor3 = background}
    ):Play()

    TweenService:Create(
        Knob,
        TweenInfo.new(0.18, Enum.EasingStyle.Quad),
        {Position = knobPosition}
    ):Play()

    updateAllPlayers()
end

Switch.MouseButton1Click:Connect(function()
    ENABLED = not ENABLED
    updateSwitch()
end)

-- =========================================
-- ОТСЛЕЖИВАНИЕ ИГРОКОВ
-- =========================================

local function setupPlayer(player)

    player.CharacterAdded:Connect(function()
        task.wait(0.3)
        updatePlayer(player)
    end)

    player:GetAttributeChangedSignal("Role"):Connect(function()
        updatePlayer(player)
    end)

    local function watchRole(value)

        if value:IsA("StringValue") then
            value:GetPropertyChangedSignal("Value"):Connect(function()
                updatePlayer(player)
            end)
        end

        updatePlayer(player)
    end

    player.ChildAdded:Connect(function(child)
        if child.Name == "Role" then
            watchRole(child)
        end
    end)

    player.ChildRemoved:Connect(function(child)
        if child.Name == "Role" then
            updatePlayer(player)
        end
    end)

    local existingRole = player:FindFirstChild("Role")
    if existingRole then
        watchRole(existingRole)
    end

    if player.Character then
        updatePlayer(player)
    end
end

for _, player in ipairs(Players:GetPlayers()) do
    setupPlayer(player)
end

Players.PlayerAdded:Connect(setupPlayer)

-- =========================================
-- ПЕРЕТАСКИВАНИЕ
-- =========================================

local activeDrag = nil

local function beginDrag(object, input, callback)

    if input.UserInputType ~= Enum.UserInputType.MouseButton1
        and input.UserInputType ~= Enum.UserInputType.Touch then
        return
    end

    activeDrag = {
        object = object,
        inputType = input.UserInputType,
        startPointer = input.Position,
        startPosition = object.Position,
        moved = false,
        callback = callback
    }
end

UIS.InputChanged:Connect(function(input)

    if not activeDrag then
        return
    end

    local mouseMove =
        activeDrag.inputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseMovement

    local touchMove =
        activeDrag.inputType == Enum.UserInputType.Touch
        and input.UserInputType == Enum.UserInputType.Touch

    if not mouseMove and not touchMove then
        return
    end

    local delta = input.Position - activeDrag.startPointer

    if delta.Magnitude > 4 then
        activeDrag.moved = true
    end

    local start = activeDrag.startPosition

    activeDrag.object.Position = UDim2.new(
        start.X.Scale,
        start.X.Offset + delta.X,
        start.Y.Scale,
        start.Y.Offset + delta.Y
    )
end)

UIS.InputEnded:Connect(function(input)

    if not activeDrag then
        return
    end

    local mouseEnd =
        activeDrag.inputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseButton1

    local touchEnd =
        activeDrag.inputType == Enum.UserInputType.Touch
        and input.UserInputType == Enum.UserInputType.Touch

    if not mouseEnd and not touchEnd then
        return
    end

    local moved = activeDrag.moved
    local callback = activeDrag.callback

    activeDrag = nil

    if not moved and callback then
        callback()
    end
end)

DragArea.InputBegan:Connect(function(input)
    beginDrag(Main, input)
end)

-- =========================================
-- OPEN PANEL
-- =========================================

local Reopen = Instance.new("TextButton")
Reopen.Name = "OpenPanel"
Reopen.Size = UDim2.fromOffset(120, 36)
Reopen.Position = Main.Position
Reopen.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
Reopen.Text = "OPEN PANEL"
Reopen.TextColor3 = Color3.new(1, 1, 1)
Reopen.Font = Enum.Font.GothamBold
Reopen.TextSize = 11
Reopen.Visible = false
Reopen.Parent = Gui

local ReopenCorner = Instance.new("UICorner")
ReopenCorner.CornerRadius = UDim.new(0, 8)
ReopenCorner.Parent = Reopen

local ReopenStroke = Instance.new("UIStroke")
ReopenStroke.Color = Color3.fromRGB(70, 70, 80)
ReopenStroke.Parent = Reopen

local function openPanel()
    Main.Position = Reopen.Position
    Main.Visible = true
    Reopen.Visible = false
end

Reopen.InputBegan:Connect(function(input)
    beginDrag(Reopen, input, openPanel)
end)

-- =========================================
-- СВЕРНУТЬ / РАЗВЕРНУТЬ
-- =========================================

Minimize.MouseButton1Click:Connect(function()

    MINIMIZED = not MINIMIZED
    Content.Visible = not MINIMIZED

    Main.Size = UDim2.fromOffset(
        370,
        MINIMIZED and 34 or 96
    )

    Minimize.Text = MINIMIZED and "+" or "−"
end)

-- =========================================
-- ЗАКРЫТЬ
-- =========================================

Close.MouseButton1Click:Connect(function()
    Reopen.Position = Main.Position
    Main.Visible = false
    Reopen.Visible = true
end)

-- =========================================
-- ЗАПУСК
-- =========================================

updateSwitch()

print("ROLE VISION LOADED")
