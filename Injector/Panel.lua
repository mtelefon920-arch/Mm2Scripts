-- Panel.lua
-- Compact ROLE VISION interface. Run RoleVision.lua first.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- Wait briefly for the visual module. The UI still opens if it is missing.
local controller
for _ = 1, 100 do
    controller = _G.RoleVision
    if controller and type(controller.SetEnabled) == "function" then
        break
    end
    task.wait(0.1)
end

if not (controller and type(controller.SetEnabled) == "function") then
    warn("Panel.lua: RoleVision.lua was not found. Run RoleVision.lua first.")
end

-- Remove an earlier copy of the panel.
local oldGui = PlayerGui:FindFirstChild("RoleVisionPanel")
if oldGui then
    oldGui:Destroy()
end

local enabled = controller and controller.GetEnabled() or false
local minimized = false

local gui = Instance.new("ScreenGui")
gui.Name = "RoleVisionPanel"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.Parent = PlayerGui

local main = Instance.new("Frame")
main.Name = "Main"
main.Size = UDim2.fromOffset(370, 96)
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

-- Compact setting row
local content = Instance.new("Frame")
content.Name = "Content"
content.Size = UDim2.new(1, 0, 1, -34)
content.Position = UDim2.fromOffset(0, 34)
content.BackgroundTransparency = 1
content.Parent = main

local settingLabel = Instance.new("TextLabel")
settingLabel.Position = UDim2.fromOffset(14, 10)
settingLabel.Size = UDim2.new(1, -130, 0, 38)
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
toggle.Position = UDim2.new(1, -102, 0, 13)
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

local function setEnabled(value)
    enabled = value == true
    controller = _G.RoleVision or controller

    if controller and type(controller.SetEnabled) == "function" then
        controller.SetEnabled(enabled)
    else
        warn("Panel.lua: RoleVision.lua is not running. Run it first.")
    end

    renderToggle()
end

toggle.MouseButton1Click:Connect(function()
    setEnabled(not enabled)
end)

-- Drag handling for both the panel and OPEN button.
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
    if not dragState then
        return
    end

    local mouseMove = dragState.inputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseMovement
    local touchMove = dragState.inputType == Enum.UserInputType.Touch
        and input.UserInputType == Enum.UserInputType.Touch

    if not mouseMove and not touchMove then
        return
    end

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
    if not dragState then
        return
    end

    local mouseEnd = dragState.inputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseButton1
    local touchEnd = dragState.inputType == Enum.UserInputType.Touch
        and input.UserInputType == Enum.UserInputType.Touch

    if not mouseEnd and not touchEnd then
        return
    end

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

-- Minimize / restore
minimize.MouseButton1Click:Connect(function()
    minimized = not minimized
    content.Visible = not minimized
    main.Size = UDim2.fromOffset(370, minimized and 34 or 96)
    minimize.Text = minimized and "+" or "−"
end)

-- Close / reopen
close.MouseButton1Click:Connect(function()
    reopen.Position = main.Position
    main.Visible = false
    reopen.Visible = true
end)

renderToggle()
print("RoleVision panel loaded.")