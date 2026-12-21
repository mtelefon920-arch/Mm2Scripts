-- Panel.lua
-- ROLE VISION interface + Speed + Jump + Fly + Noclip + CoinFarm + CoinHighlight

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local function waitController(name, method)
    local ctrl
    for _ = 1, 100 do
        ctrl = _G[name]
        if ctrl and type(ctrl[method]) == "function" then
            return ctrl
        end
        task.wait(0.05)
    end
    warn("Panel.lua: " .. name .. " not found.")
    return nil
end

local controller = waitController("RoleVision", "SetEnabled")
local speedController = waitController("SpeedController", "SetSpeed")
local jumpController = waitController("JumpController", "SetJump")
local flyController = waitController("FlyController", "SetEnabled")
local noclipController = waitController("NoclipController", "SetEnabled")
local coinFarmController = waitController("CoinFarmController", "SetEnabled")

local oldGui = PlayerGui:FindFirstChild("RoleVisionPanel")
if oldGui then
    oldGui:Destroy()
end

local PANEL_WIDTH = 370
local EXPANDED_HEIGHT = 420
local MINIMIZED_HEIGHT = 34

local enabled = controller and controller.GetEnabled() or false
local speedValue = (speedController and speedController.GetSpeed()) or 16
local jumpValue = (jumpController and jumpController.GetJump()) or 50
local flyEnabled = (flyController and flyController.GetEnabled()) or false
local flySpeedValue = (flyController and flyController.GetSpeed()) or 50
local noclipEnabled = (noclipController and noclipController.GetEnabled()) or false
local coinFarmEnabled = (coinFarmController and coinFarmController.GetEnabled()) or false
local coinHighlightEnabled = (coinFarmController and coinFarmController.GetHighlightEnabled and coinFarmController.GetHighlightEnabled()) or false

local minimized = false
local activeSlider = nil

local gui = Instance.new("ScreenGui")
gui.Name = "RoleVisionPanel"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.Parent = PlayerGui

local main = Instance.new("Frame")
main.Name = "Main"
main.Size = UDim2.fromOffset(PANEL_WIDTH, EXPANDED_HEIGHT)
main.Position = UDim2.new(0, 25, 0.3, 0)
main.BackgroundColor3 = Color3.fromRGB(17, 17, 20)
main.BorderSizePixel = 0
main.Active = true
main.Parent = gui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 10)
mainCorner.Parent = main

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = Color3.fromRGB(55, 55, 65)
mainStroke.Thickness = 1
mainStroke.Parent = main

-- Header
local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 34)
header.BackgroundColor3 = Color3.fromRGB(29, 29, 34)
header.BorderSizePixel = 0
header.Parent = main

local headerCorner = Instance.new("UICorner")
headerCorner.CornerRadius = UDim.new(0, 10)
headerCorner.Parent = header

local dragArea = Instance.new("TextButton")
dragArea.Name = "DragArea"
dragArea.Size = UDim2.new(1, -75, 1, 0)
dragArea.BackgroundTransparency = 1
dragArea.Text = ""
dragArea.AutoButtonColor = false
dragArea.Parent = header

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -12, 1, 0)
title.Position = UDim2.fromOffset(12, 0)
title.BackgroundTransparency = 1
title.Text = "ROLE VISION"
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = dragArea

local minimize = Instance.new("TextButton")
minimize.Size = UDim2.fromOffset(30, 25)
minimize.Position = UDim2.new(1, -67, 0, 4)
minimize.BackgroundColor3 = Color3.fromRGB(50, 50, 57)
minimize.Text = "−"
minimize.TextColor3 = Color3.new(1, 1, 1)
minimize.TextSize = 20
minimize.Font = Enum.Font.GothamBold
minimize.Parent = header

local minCorner = Instance.new("UICorner")
minCorner.CornerRadius = UDim.new(0, 6)
minCorner.Parent = minimize

local close = Instance.new("TextButton")
close.Size = UDim2.fromOffset(30, 25)
close.Position = UDim2.new(1, -34, 0, 4)
close.BackgroundColor3 = Color3.fromRGB(50, 50, 57)
close.Text = "×"
close.TextColor3 = Color3.fromRGB(255, 75, 75)
close.TextSize = 20
close.Font = Enum.Font.GothamBold
close.Parent = header

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = close

-- Content
local content = Instance.new("Frame")
content.Name = "Content"
content.Size = UDim2.new(1, 0, 1, -34)
content.Position = UDim2.fromOffset(0, 34)
content.BackgroundTransparency = 1
content.Parent = main

-- Row 1: Role toggle
local settingLabel = Instance.new("TextLabel")
settingLabel.Position = UDim2.fromOffset(14, 10)
settingLabel.Size = UDim2.new(1, -130, 0, 34)
settingLabel.BackgroundTransparency = 1
settingLabel.Text = "Отображение персонажей"
settingLabel.TextColor3 = Color3.fromRGB(245, 245, 245)
settingLabel.Font = Enum.Font.GothamBold
settingLabel.TextSize = 13
settingLabel.TextXAlignment = Enum.TextXAlignment.Left
settingLabel.Parent = content

local toggle = Instance.new("TextButton")
toggle.Name = "Toggle"
toggle.Size = UDim2.fromOffset(88, 30)
toggle.Position = UDim2.new(1, -102, 0, 12)
toggle.BackgroundColor3 = Color3.fromRGB(190, 45, 45)
toggle.Text = ""
toggle.AutoButtonColor = false
toggle.Parent = content

local toggleCorner = Instance.new("UICorner")
toggleCorner.CornerRadius = UDim.new(1, 0)
toggleCorner.Parent = toggle

local toggleText = Instance.new("TextLabel")
toggleText.Size = UDim2.new(1, 0, 1, 0)
toggleText.BackgroundTransparency = 1
toggleText.Text = "ВЫКЛ"
toggleText.TextColor3 = Color3.new(1, 1, 1)
toggleText.Font = Enum.Font.GothamBold
toggleText.TextSize = 10
toggleText.Parent = toggle

local knob = Instance.new("Frame")
knob.Size = UDim2.fromOffset(22, 22)
knob.Position = UDim2.fromOffset(4, 4)
knob.BackgroundColor3 = Color3.new(1, 1, 1)
knob.BorderSizePixel = 0
knob.ZIndex = 3
knob.Parent = toggle

local knobCorner = Instance.new("UICorner")
knobCorner.CornerRadius = UDim.new(1, 0)
knobCorner.Parent = knob

-- Separator 1
local separator1 = Instance.new("Frame")
separator1.Size = UDim2.new(1, -28, 0, 1)
separator1.Position = UDim2.fromOffset(14, 52)
separator1.BackgroundColor3 = Color3.fromRGB(42, 42, 50)
separator1.BorderSizePixel = 0
separator1.Parent = content

-- Row 2: Speed
local speedLabel = Instance.new("TextLabel")
speedLabel.Position = UDim2.fromOffset(14, 62)
speedLabel.Size = UDim2.new(1, -130, 0, 24)
speedLabel.BackgroundTransparency = 1
speedLabel.Text = "Скорость персонажа"
speedLabel.TextColor3 = Color3.fromRGB(245, 245, 245)
speedLabel.Font = Enum.Font.GothamBold
speedLabel.TextSize = 13
speedLabel.TextXAlignment = Enum.TextXAlignment.Left
speedLabel.Parent = content

local speedValueLabel = Instance.new("TextLabel")
speedValueLabel.Position = UDim2.new(1, -102, 0, 62)
speedValueLabel.Size = UDim2.fromOffset(88, 24)
speedValueLabel.BackgroundTransparency = 1
speedValueLabel.Text = tostring(speedValue) .. " / 100"
speedValueLabel.TextColor3 = Color3.fromRGB(210, 210, 220)
speedValueLabel.Font = Enum.Font.GothamBold
speedValueLabel.TextSize = 12
speedValueLabel.TextXAlignment = Enum.TextXAlignment.Right
speedValueLabel.Parent = content

local sliderTrack = Instance.new("TextButton")
sliderTrack.Name = "SpeedTrack"
sliderTrack.Size = UDim2.new(1, -28, 0, 18)
sliderTrack.Position = UDim2.fromOffset(14, 96)
sliderTrack.BackgroundColor3 = Color3.fromRGB(42, 42, 50)
sliderTrack.Text = ""
sliderTrack.AutoButtonColor = false
sliderTrack.Parent = content

local trackCorner = Instance.new("UICorner")
trackCorner.CornerRadius = UDim.new(1, 0)
trackCorner.Parent = sliderTrack

local sliderFill = Instance.new("Frame")
sliderFill.Name = "Fill"
sliderFill.Size = UDim2.new(speedValue / 100, 0, 1, 0)
sliderFill.BackgroundColor3 = Color3.fromRGB(30, 175, 85)
sliderFill.BorderSizePixel = 0
sliderFill.Parent = sliderTrack

local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(1, 0)
fillCorner.Parent = sliderFill

local sliderKnob = Instance.new("Frame")
sliderKnob.Name = "Knob"
sliderKnob.Size = UDim2.fromOffset(22, 22)
sliderKnob.AnchorPoint = Vector2.new(0.5, 0.5)
sliderKnob.Position = UDim2.new(speedValue / 100, 0, 0.5, 0)
sliderKnob.BackgroundColor3 = Color3.new(1, 1, 1)
sliderKnob.BorderSizePixel = 0
sliderKnob.ZIndex = 3
sliderKnob.Parent = sliderTrack

local sliderKnobCorner = Instance.new("UICorner")
sliderKnobCorner.CornerRadius = UDim.new(1, 0)
sliderKnobCorner.Parent = sliderKnob

-- Separator 2
local separator2 = Instance.new("Frame")
separator2.Size = UDim2.new(1, -28, 0, 1)
separator2.Position = UDim2.fromOffset(14, 126)
separator2.BackgroundColor3 = Color3.fromRGB(42, 42, 50)
separator2.BorderSizePixel = 0
separator2.Parent = content

-- Row 3: Jump
local jumpLabel = Instance.new("TextLabel")
jumpLabel.Position = UDim2.fromOffset(14, 136)
jumpLabel.Size = UDim2.new(1, -130, 0, 24)
jumpLabel.BackgroundTransparency = 1
jumpLabel.Text = "Сила прыжка"
jumpLabel.TextColor3 = Color3.fromRGB(245, 245, 245)
jumpLabel.Font = Enum.Font.GothamBold
jumpLabel.TextSize = 13
jumpLabel.TextXAlignment = Enum.TextXAlignment.Left
jumpLabel.Parent = content

local jumpValueLabel = Instance.new("TextLabel")
jumpValueLabel.Position = UDim2.new(1, -102, 0, 136)
jumpValueLabel.Size = UDim2.fromOffset(88, 24)
jumpValueLabel.BackgroundTransparency = 1
jumpValueLabel.Text = tostring(jumpValue) .. " / 200"
jumpValueLabel.TextColor3 = Color3.fromRGB(210, 210, 220)
jumpValueLabel.Font = Enum.Font.GothamBold
jumpValueLabel.TextSize = 12
jumpValueLabel.TextXAlignment = Enum.TextXAlignment.Right
jumpValueLabel.Parent = content

local jumpTrack = Instance.new("TextButton")
jumpTrack.Name = "JumpTrack"
jumpTrack.Size = UDim2.new(1, -28, 0, 18)
jumpTrack.Position = UDim2.fromOffset(14, 170)
jumpTrack.BackgroundColor3 = Color3.fromRGB(42, 42, 50)
jumpTrack.Text = ""
jumpTrack.AutoButtonColor = false
jumpTrack.Parent = content

local jumpTrackCorner = Instance.new("UICorner")
jumpTrackCorner.CornerRadius = UDim.new(1, 0)
jumpTrackCorner.Parent = jumpTrack

local jumpFill = Instance.new("Frame")
jumpFill.Name = "Fill"
jumpFill.Size = UDim2.new(jumpValue / 200, 0, 1, 0)
jumpFill.BackgroundColor3 = Color3.fromRGB(60, 140, 255)
jumpFill.BorderSizePixel = 0
jumpFill.Parent = jumpTrack

local jumpFillCorner = Instance.new("UICorner")
jumpFillCorner.CornerRadius = UDim.new(1, 0)
jumpFillCorner.Parent = jumpFill

local jumpKnob = Instance.new("Frame")
jumpKnob.Name = "Knob"
jumpKnob.Size = UDim2.fromOffset(22, 22)
jumpKnob.AnchorPoint = Vector2.new(0.5, 0.5)
jumpKnob.Position = UDim2.new(jumpValue / 200, 0, 0.5, 0)
jumpKnob.BackgroundColor3 = Color3.new(1, 1, 1)
jumpKnob.BorderSizePixel = 0
jumpKnob.ZIndex = 3
jumpKnob.Parent = jumpTrack

local jumpKnobCorner = Instance.new("UICorner")
jumpKnobCorner.CornerRadius = UDim.new(1, 0)
jumpKnobCorner.Parent = jumpKnob

-- Separator 3
local separator3 = Instance.new("Frame")
separator3.Size = UDim2.new(1, -28, 0, 1)
separator3.Position = UDim2.fromOffset(14, 200)
separator3.BackgroundColor3 = Color3.fromRGB(42, 42, 50)
separator3.BorderSizePixel = 0
separator3.Parent = content

-- Row 4: Fly
local flyCheckbox = Instance.new("TextButton")
flyCheckbox.Name = "FlyCheckbox"
flyCheckbox.Size = UDim2.fromOffset(24, 24)
flyCheckbox.Position = UDim2.fromOffset(14, 212)
flyCheckbox.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
flyCheckbox.Text = ""
flyCheckbox.AutoButtonColor = false
flyCheckbox.Parent = content

local flyCheckCorner = Instance.new("UICorner")
flyCheckCorner.CornerRadius = UDim.new(0, 5)
flyCheckCorner.Parent = flyCheckbox

local flyCheckStroke = Instance.new("UIStroke")
flyCheckStroke.Color = Color3.fromRGB(80, 80, 95)
flyCheckStroke.Thickness = 1
flyCheckStroke.Parent = flyCheckbox

local flyCheckMark = Instance.new("TextLabel")
flyCheckMark.Size = UDim2.new(1, 0, 1, 0)
flyCheckMark.BackgroundTransparency = 1
flyCheckMark.Text = ""
flyCheckMark.TextColor3 = Color3.new(1, 1, 1)
flyCheckMark.Font = Enum.Font.GothamBold
flyCheckMark.TextSize = 16
flyCheckMark.Parent = flyCheckbox

local flyLabel = Instance.new("TextLabel")
flyLabel.Position = UDim2.fromOffset(46, 212)
flyLabel.Size = UDim2.fromOffset(120, 24)
flyLabel.BackgroundTransparency = 1
flyLabel.Text = "Полёт"
flyLabel.TextColor3 = Color3.fromRGB(245, 245, 245)
flyLabel.Font = Enum.Font.GothamBold
flyLabel.TextSize = 13
flyLabel.TextXAlignment = Enum.TextXAlignment.Left
flyLabel.Parent = content

local flySpeedTitle = Instance.new("TextLabel")
flySpeedTitle.Position = UDim2.new(1, -168, 0, 212)
flySpeedTitle.Size = UDim2.fromOffset(86, 24)
flySpeedTitle.BackgroundTransparency = 1
flySpeedTitle.Text = "Скорость:"
flySpeedTitle.TextColor3 = Color3.fromRGB(210, 210, 220)
flySpeedTitle.Font = Enum.Font.Gotham
flySpeedTitle.TextSize = 12
flySpeedTitle.TextXAlignment = Enum.TextXAlignment.Right
flySpeedTitle.Parent = content

local flySpeedBox = Instance.new("TextBox")
flySpeedBox.Name = "FlySpeedBox"
flySpeedBox.Size = UDim2.fromOffset(70, 24)
flySpeedBox.Position = UDim2.new(1, -74, 0, 212)
flySpeedBox.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
flySpeedBox.Text = tostring(flySpeedValue)
flySpeedBox.TextColor3 = Color3.new(1, 1, 1)
flySpeedBox.Font = Enum.Font.GothamBold
flySpeedBox.TextSize = 12
flySpeedBox.ClearTextOnFocus = false
flySpeedBox.Parent = content

local flySpeedBoxCorner = Instance.new("UICorner")
flySpeedBoxCorner.CornerRadius = UDim.new(0, 5)
flySpeedBoxCorner.Parent = flySpeedBox

local flySpeedBoxStroke = Instance.new("UIStroke")
flySpeedBoxStroke.Color = Color3.fromRGB(80, 80, 95)
flySpeedBoxStroke.Thickness = 1
flySpeedBoxStroke.Parent = flySpeedBox

-- Separator 4
local separator4 = Instance.new("Frame")
separator4.Size = UDim2.new(1, -28, 0, 1)
separator4.Position = UDim2.fromOffset(14, 248)
separator4.BackgroundColor3 = Color3.fromRGB(42, 42, 50)
separator4.BorderSizePixel = 0
separator4.Parent = content

-- Row 5: Noclip
local noclipCheckbox = Instance.new("TextButton")
noclipCheckbox.Name = "NoclipCheckbox"
noclipCheckbox.Size = UDim2.fromOffset(24, 24)
noclipCheckbox.Position = UDim2.fromOffset(14, 260)
noclipCheckbox.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
noclipCheckbox.Text = ""
noclipCheckbox.AutoButtonColor = false
noclipCheckbox.Parent = content

local noclipCheckCorner = Instance.new("UICorner")
noclipCheckCorner.CornerRadius = UDim.new(0, 5)
noclipCheckCorner.Parent = noclipCheckbox

local noclipCheckStroke = Instance.new("UIStroke")
noclipCheckStroke.Color = Color3.fromRGB(80, 80, 95)
noclipCheckStroke.Thickness = 1
noclipCheckStroke.Parent = noclipCheckbox

local noclipCheckMark = Instance.new("TextLabel")
noclipCheckMark.Size = UDim2.new(1, 0, 1, 0)
noclipCheckMark.BackgroundTransparency = 1
noclipCheckMark.Text = ""
noclipCheckMark.TextColor3 = Color3.new(1, 1, 1)
noclipCheckMark.Font = Enum.Font.GothamBold
noclipCheckMark.TextSize = 16
noclipCheckMark.Parent = noclipCheckbox

local noclipLabel = Instance.new("TextLabel")
noclipLabel.Position = UDim2.fromOffset(46, 260)
noclipLabel.Size = UDim2.fromOffset(200, 24)
noclipLabel.BackgroundTransparency = 1
noclipLabel.Text = "Проход сквозь стены"
noclipLabel.TextColor3 = Color3.fromRGB(245, 245, 245)
noclipLabel.Font = Enum.Font.GothamBold
noclipLabel.TextSize = 13
noclipLabel.TextXAlignment = Enum.TextXAlignment.Left
noclipLabel.Parent = content

-- Separator 5
local separator5 = Instance.new("Frame")
separator5.Size = UDim2.new(1, -28, 0, 1)
separator5.Position = UDim2.fromOffset(14, 296)
separator5.BackgroundColor3 = Color3.fromRGB(42, 42, 50)
separator5.BorderSizePixel = 0
separator5.Parent = content

-- Row 6: Coin Farm
local coinCheckbox = Instance.new("TextButton")
coinCheckbox.Name = "CoinFarmCheckbox"
coinCheckbox.Size = UDim2.fromOffset(24, 24)
coinCheckbox.Position = UDim2.fromOffset(14, 308)
coinCheckbox.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
coinCheckbox.Text = ""
coinCheckbox.AutoButtonColor = false
coinCheckbox.Parent = content

local coinCheckCorner = Instance.new("UICorner")
coinCheckCorner.CornerRadius = UDim.new(0, 5)
coinCheckCorner.Parent = coinCheckbox

local coinCheckStroke = Instance.new("UIStroke")
coinCheckStroke.Color = Color3.fromRGB(80, 80, 95)
coinCheckStroke.Thickness = 1
coinCheckStroke.Parent = coinCheckbox

local coinCheckMark = Instance.new("TextLabel")
coinCheckMark.Size = UDim2.new(1, 0, 1, 0)
coinCheckMark.BackgroundTransparency = 1
coinCheckMark.Text = ""
coinCheckMark.TextColor3 = Color3.new(1, 1, 1)
coinCheckMark.Font = Enum.Font.GothamBold
coinCheckMark.TextSize = 16
coinCheckMark.Parent = coinCheckbox

local coinLabel = Instance.new("TextLabel")
coinLabel.Position = UDim2.fromOffset(46, 308)
coinLabel.Size = UDim2.fromOffset(200, 24)
coinLabel.BackgroundTransparency = 1
coinLabel.Text = "Авто-сбор монет"
coinLabel.TextColor3 = Color3.fromRGB(245, 245, 245)
coinLabel.Font = Enum.Font.GothamBold
coinLabel.TextSize = 13
coinLabel.TextXAlignment = Enum.TextXAlignment.Left
coinLabel.Parent = content

-- Separator 6
local separator6 = Instance.new("Frame")
separator6.Size = UDim2.new(1, -28, 0, 1)
separator6.Position = UDim2.fromOffset(14, 336)
separator6.BackgroundColor3 = Color3.fromRGB(42, 42, 50)
separator6.BorderSizePixel = 0
separator6.Parent = content

-- Row 7: Coin Highlight
local coinHighlightCheckbox = Instance.new("TextButton")
coinHighlightCheckbox.Name = "CoinHighlightCheckbox"
coinHighlightCheckbox.Size = UDim2.fromOffset(24, 24)
coinHighlightCheckbox.Position = UDim2.fromOffset(14, 348)
coinHighlightCheckbox.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
coinHighlightCheckbox.Text = ""
coinHighlightCheckbox.AutoButtonColor = false
coinHighlightCheckbox.Parent = content

local coinHighlightCorner = Instance.new("UICorner")
coinHighlightCorner.CornerRadius = UDim.new(0, 5)
coinHighlightCorner.Parent = coinHighlightCheckbox

local coinHighlightStroke = Instance.new("UIStroke")
coinHighlightStroke.Color = Color3.fromRGB(80, 80, 95)
coinHighlightStroke.Thickness = 1
coinHighlightStroke.Parent = coinHighlightCheckbox

local coinHighlightMark = Instance.new("TextLabel")
coinHighlightMark.Size = UDim2.new(1, 0, 1, 0)
coinHighlightMark.BackgroundTransparency = 1
coinHighlightMark.Text = ""
coinHighlightMark.TextColor3 = Color3.new(1, 1, 1)
coinHighlightMark.Font = Enum.Font.GothamBold
coinHighlightMark.TextSize = 16
coinHighlightMark.Parent = coinHighlightCheckbox

local coinHighlightLabel = Instance.new("TextLabel")
coinHighlightLabel.Position = UDim2.fromOffset(46, 348)
coinHighlightLabel.Size = UDim2.fromOffset(200, 24)
coinHighlightLabel.BackgroundTransparency = 1
coinHighlightLabel.Text = "Подсветка монет"
coinHighlightLabel.TextColor3 = Color3.fromRGB(245, 245, 245)
coinHighlightLabel.Font = Enum.Font.GothamBold
coinHighlightLabel.TextSize = 13
coinHighlightLabel.TextXAlignment = Enum.TextXAlignment.Left
coinHighlightLabel.Parent = content

-- OPEN PANEL button
local reopen = Instance.new("TextButton")
reopen.Name = "OpenPanel"
reopen.Size = UDim2.fromOffset(120, 36)
reopen.Position = main.Position
reopen.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
reopen.Text = "OPEN PANEL"
reopen.TextColor3 = Color3.new(1, 1, 1)
reopen.Font = Enum.Font.GothamBold
reopen.TextSize = 11
reopen.Visible = false
reopen.Parent = gui

local reopenCorner = Instance.new("UICorner")
reopenCorner.CornerRadius = UDim.new(0, 8)
reopenCorner.Parent = reopen

local reopenStroke = Instance.new("UIStroke")
reopenStroke.Color = Color3.fromRGB(70, 70, 80)
reopenStroke.Thickness = 1
reopenStroke.Parent = reopen

local function renderToggle()
    local color
    local knobPosition

    if enabled then
        color = Color3.fromRGB(30, 175, 85)
        knobPosition = UDim2.new(1, -26, 0, 4)
        toggleText.Text = "ВКЛ"
    else
        color = Color3.fromRGB(190, 45, 45)
        knobPosition = UDim2.fromOffset(4, 4)
        toggleText.Text = "ВЫКЛ"
    end

    TweenService:Create(toggle, TweenInfo.new(0.16, Enum.EasingStyle.Quad), {
        BackgroundColor3 = color,
    }):Play()

    TweenService:Create(knob, TweenInfo.new(0.16, Enum.EasingStyle.Quad), {
        Position = knobPosition,
    }):Play()
end

local function renderSpeedSlider(value)
    local ratio = math.clamp(value / 100, 0, 1)
    sliderFill.Size = UDim2.new(ratio, 0, 1, 0)
    sliderKnob.Position = UDim2.new(ratio, 0, 0.5, 0)
    speedValueLabel.Text = tostring(value) .. " / 100"
end

local function renderJumpSlider(value)
    local ratio = math.clamp(value / 200, 0, 1)
    jumpFill.Size = UDim2.new(ratio, 0, 1, 0)
    jumpKnob.Position = UDim2.new(ratio, 0, 0.5, 0)
    jumpValueLabel.Text = tostring(value) .. " / 200"
end

local function renderFlyCheckbox()
    if flyEnabled then
        flyCheckbox.BackgroundColor3 = Color3.fromRGB(30, 175, 85)
        flyCheckMark.Text = "✓"
    else
        flyCheckbox.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
        flyCheckMark.Text = ""
    end
end

local function renderNoclipCheckbox()
    if noclipEnabled then
        noclipCheckbox.BackgroundColor3 = Color3.fromRGB(30, 175, 85)
        noclipCheckMark.Text = "✓"
    else
        noclipCheckbox.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
        noclipCheckMark.Text = ""
    end
end

local function renderCoinFarmCheckbox()
    if coinFarmEnabled then
        coinCheckbox.BackgroundColor3 = Color3.fromRGB(30, 175, 85)
        coinCheckMark.Text = "✓"
    else
        coinCheckbox.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
        coinCheckMark.Text = ""
    end
end

local function renderCoinHighlightCheckbox()
    if coinHighlightEnabled then
        coinHighlightCheckbox.BackgroundColor3 = Color3.fromRGB(30, 175, 85)
        coinHighlightMark.Text = "✓"
    else
        coinHighlightCheckbox.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
        coinHighlightMark.Text = ""
    end
end

local function setEnabled(value)
    enabled = value == true
    controller = _G.RoleVision or controller
    if controller and type(controller.SetEnabled) == "function" then
        controller.SetEnabled(enabled)
    end
    renderToggle()
end

local function setSpeed(value)
    speedValue = math.clamp(math.floor(value + 0.5), 0, 100)
    renderSpeedSlider(speedValue)
    speedController = _G.SpeedController or speedController
    if speedController and type(speedController.SetSpeed) == "function" then
        speedController.SetSpeed(speedValue)
    end
end

local function setJump(value)
    jumpValue = math.clamp(math.floor(value + 0.5), 0, 200)
    renderJumpSlider(jumpValue)
    jumpController = _G.JumpController or jumpController
    if jumpController and type(jumpController.SetJump) == "function" then
        jumpController.SetJump(jumpValue)
    end
end

local function setFlyEnabled(value)
    flyEnabled = value == true
    flyController = _G.FlyController or flyController
    if flyController and type(flyController.SetEnabled) == "function" then
        flyController.SetEnabled(flyEnabled)
    end
    renderFlyCheckbox()
end

local function setFlySpeed(value)
    local num = tonumber(value) or 50
    flySpeedValue = math.clamp(math.floor(num + 0.5), 1, 500)
    flySpeedBox.Text = tostring(flySpeedValue)
    flyController = _G.FlyController or flyController
    if flyController and type(flyController.SetSpeed) == "function" then
        flyController.SetSpeed(flySpeedValue)
    end
end

local function setNoclipEnabled(value)
    noclipEnabled = value == true
    noclipController = _G.NoclipController or noclipController
    if noclipController and type(noclipController.SetEnabled) == "function" then
        noclipController.SetEnabled(noclipEnabled)
    end
    renderNoclipCheckbox()
end

local function setCoinFarmEnabled(value)
    coinFarmEnabled = value == true
    coinFarmController = _G.CoinFarmController or coinFarmController
    if coinFarmController and type(coinFarmController.SetEnabled) == "function" then
        coinFarmController.SetEnabled(coinFarmEnabled)
    end
    renderCoinFarmCheckbox()
end

local function setCoinHighlightEnabled(value)
    coinHighlightEnabled = value == true
    coinFarmController = _G.CoinFarmController or coinFarmController
    if coinFarmController and type(coinFarmController.SetHighlightEnabled) == "function" then
        coinFarmController.SetHighlightEnabled(coinHighlightEnabled)
    end
    renderCoinHighlightCheckbox()
end

toggle.MouseButton1Click:Connect(function()
    setEnabled(not enabled)
end)

flyCheckbox.MouseButton1Click:Connect(function()
    setFlyEnabled(not flyEnabled)
end)

flySpeedBox.FocusLost:Connect(function()
    setFlySpeed(flySpeedBox.Text)
end)

noclipCheckbox.MouseButton1Click:Connect(function()
    setNoclipEnabled(not noclipEnabled)
end)

coinCheckbox.MouseButton1Click:Connect(function()
    setCoinFarmEnabled(not coinFarmEnabled)
end)

coinHighlightCheckbox.MouseButton1Click:Connect(function()
    setCoinHighlightEnabled(not coinHighlightEnabled)
end)

local function updateSliderFromX(track, maxValue, callback, x)
    local trackPos = track.AbsolutePosition.X
    local trackWidth = track.AbsoluteSize.X
    if trackWidth <= 0 then return end
    local ratio = math.clamp((x - trackPos) / trackWidth, 0, 1)
    callback(ratio * maxValue)
end

sliderTrack.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        activeSlider = "speed"
        updateSliderFromX(sliderTrack, 100, setSpeed, input.Position.X)
    end
end)

jumpTrack.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        activeSlider = "jump"
        updateSliderFromX(jumpTrack, 200, setJump, input.Position.X)
    end
end)

local dragState = nil

local function beginDrag(object, input, clickCallback)
    local inputType = input.UserInputType
    if inputType ~= Enum.UserInputType.MouseButton1
        and inputType ~= Enum.UserInputType.Touch then
        return
    end

    dragState = {
        object = object,
        inputType = inputType,
        startPointer = input.Position,
        startPosition = object.Position,
        moved = false,
        clickCallback = clickCallback,
    }
end

UserInputService.InputChanged:Connect(function(input)
    if activeSlider == "speed" then
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            updateSliderFromX(sliderTrack, 100, setSpeed, input.Position.X)
        end
        return
    elseif activeSlider == "jump" then
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            updateSliderFromX(jumpTrack, 200, setJump, input.Position.X)
        end
        return
    end

    if not dragState then return end

    local mouseMove = dragState.inputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseMovement
    local touchMove = dragState.inputType == Enum.UserInputType.Touch
        and input.UserInputType == Enum.UserInputType.Touch

    if not mouseMove and not touchMove then return end

    local delta = input.Position - dragState.startPointer
    if delta.Magnitude > 4 then
        dragState.moved = true
    end

    local start = dragState.startPosition
    dragState.object.Position = UDim2.new(
        start.X.Scale, start.X.Offset + delta.X,
        start.Y.Scale, start.Y.Offset + delta.Y
    )
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        activeSlider = nil
    end

    if not dragState then return end

    local mouseEnd = dragState.inputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseButton1
    local touchEnd = dragState.inputType == Enum.UserInputType.Touch
        and input.UserInputType == Enum.UserInputType.Touch

    if not mouseEnd and not touchEnd then return end

    local moved = dragState.moved
    local callback = dragState.clickCallback
    dragState = nil

    if not moved and callback then
        callback()
    end
end)

dragArea.InputBegan:Connect(function(input)
    beginDrag(main, input)
end)

local function openPanel()
    main.Position = reopen.Position
    main.Visible = true
    reopen.Visible = false
end

reopen.InputBegan:Connect(function(input)
    beginDrag(reopen, input, openPanel)
end)

minimize.MouseButton1Click:Connect(function()
    minimized = not minimized
    content.Visible = not minimized
    main.Size = UDim2.fromOffset(PANEL_WIDTH, minimized and MINIMIZED_HEIGHT or EXPANDED_HEIGHT)
    minimize.Text = minimized and "+" or "−"
end)

close.MouseButton1Click:Connect(function()
    reopen.Position = main.Position
    main.Visible = false
    reopen.Visible = true
end)

renderToggle()
renderSpeedSlider(speedValue)
renderJumpSlider(jumpValue)
renderFlyCheckbox()
renderNoclipCheckbox()
renderCoinFarmCheckbox()
renderCoinHighlightCheckbox()
print("RoleVision panel loaded (speed + jump + fly + noclip + coin farm + coin highlight).")