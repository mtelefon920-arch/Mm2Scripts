-- RoleVision.lua
-- Visual layer for a Roblox experience that exposes each player's role
-- through a Player Attribute named "Role" or a StringValue named "Role".

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

-- Clean up a previous copy if this file is executed again.
if _G.RoleVision and type(_G.RoleVision.Cleanup) == "function" then
    pcall(_G.RoleVision.Cleanup)
end

local ROLE_COLORS = {
    Innocent = Color3.fromRGB(0, 255, 0),
    Murderer = Color3.fromRGB(255, 0, 0),
    Sheriff = Color3.fromRGB(0, 100, 255),
}

local HIGHLIGHT_NAME = "RoleVisionHighlight"
local enabled = false
local connections = {}
local playerConnections = {}

local function trackConnection(connection, bucket)
    table.insert(bucket or connections, connection)
    return connection
end

local function normalizeRole(value)
    if type(value) ~= "string" then
        return nil
    end

    local role = string.lower(value)
    if role == "innocent" or role == "невинный" or role == "невинные" then
        return "Innocent"
    elseif role == "murderer" or role == "killer" or role == "убийца" then
        return "Murderer"
    elseif role == "sheriff" or role == "шериф" then
        return "Sheriff"
    end

    return nil
end

local function getRole(player)
    local attribute = player:GetAttribute("Role")
    local role = normalizeRole(attribute)
    if role then
        return role
    end

    local roleValue = player:FindFirstChild("Role")
    if roleValue and roleValue:IsA("StringValue") then
        return normalizeRole(roleValue.Value)
    end

    return nil
end

local function getHighlight(character)
    local highlight = character:FindFirstChild(HIGHLIGHT_NAME)
    if highlight and highlight:IsA("Highlight") then
        return highlight
    end
    return nil
end

local function updatePlayer(player)
    if player == LocalPlayer then
        return
    end

    local character = player.Character
    if not character then
        return
    end

    local highlight = getHighlight(character)

    if not enabled then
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
        highlight.Name = HIGHLIGHT_NAME
        highlight.Adornee = character
        highlight.Parent = character
    end

    highlight.Enabled = true
    highlight.FillColor = color
    highlight.OutlineColor = color
    highlight.FillTransparency = 0.4
    highlight.OutlineTransparency = 0
    -- AlwaysOnTop draws through geometry. Use only in your own experience
    -- where this display is intended and role information is authorized.
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
end

local function refreshAll()
    for _, player in ipairs(Players:GetPlayers()) do
        updatePlayer(player)
    end
end

local function disconnectPlayerConnections(player)
    local bucket = playerConnections[player]
    if bucket then
        for _, connection in ipairs(bucket) do
            pcall(function()
                connection:Disconnect()
            end)
        end
        playerConnections[player] = nil
    end
end

local function watchPlayer(player)
    disconnectPlayerConnections(player)
    local bucket = {}
    playerConnections[player] = bucket

    trackConnection(player.CharacterAdded:Connect(function()
        task.defer(updatePlayer, player)
    end), bucket)

    trackConnection(player:GetAttributeChangedSignal("Role"):Connect(function()
        updatePlayer(player)
    end), bucket)

    trackConnection(player.ChildAdded:Connect(function(child)
        if child.Name == "Role" then
            if child:IsA("StringValue") then
                trackConnection(child:GetPropertyChangedSignal("Value"):Connect(function()
                    updatePlayer(player)
                end), bucket)
            end
            updatePlayer(player)
        end
    end), bucket)

    trackConnection(player.ChildRemoved:Connect(function(child)
        if child.Name == "Role" then
            updatePlayer(player)
        end
    end), bucket)

    local existingRole = player:FindFirstChild("Role")
    if existingRole and existingRole:IsA("StringValue") then
        trackConnection(existingRole:GetPropertyChangedSignal("Value"):Connect(function()
            updatePlayer(player)
        end), bucket)
    end

    updatePlayer(player)
end

local API = {}

function API.SetEnabled(value)
    enabled = value == true
    refreshAll()
end

function API.GetEnabled()
    return enabled
end

function API.Refresh()
    refreshAll()
end

function API.Cleanup()
    enabled = false

    for player in pairs(playerConnections) do
        disconnectPlayerConnections(player)
    end

    for _, connection in ipairs(connections) do
        pcall(function()
            connection:Disconnect()
        end)
    end
    table.clear(connections)

    for _, player in ipairs(Players:GetPlayers()) do
        local character = player.Character
        if character then
            local highlight = character:FindFirstChild(HIGHLIGHT_NAME)
            if highlight then
                highlight:Destroy()
            end
        end
    end

    if _G.RoleVision == API then
        _G.RoleVision = nil
    end
end

_G.RoleVision = API

for _, player in ipairs(Players:GetPlayers()) do
    watchPlayer(player)
end

trackConnection(Players.PlayerAdded:Connect(watchPlayer))
trackConnection(Players.PlayerRemoving:Connect(function(player)
    disconnectPlayerConnections(player)
end))

print("RoleVision visual module loaded. Role info must be available to the client.")