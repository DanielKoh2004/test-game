-- StateDisplay.client.lua
-- Creates and manages a simple UI to show the player's current state and health.

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local player = Players.LocalPlayer

-- Create the UI elements
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "StateDisplayGui"
screenGui.ResetOnSpawn = false
screenGui.Parent = player:WaitForChild("PlayerGui")

-- A table to keep track of UI elements for each player
local playerUIs = {}

-- Get RemoteEvent
local PlayerInputEvent = ReplicatedStorage:WaitForChild("RemoteEvents"):WaitForChild("PlayerInputEvent")

-- This function creates the UI for a specific player
local function createPlayerUI(targetPlayer)
	local isLocalPlayer = (targetPlayer == player)
	local displayOrder = isLocalPlayer and 1 or 2

	-- Main container frame
	local mainFrame = Instance.new("Frame")
	mainFrame.Name = targetPlayer.Name .. "Frame"
	mainFrame.Size = UDim2.new(0, 300, 0, 60)
	mainFrame.Position = isLocalPlayer and UDim2.new(0, 20, 0, 20) or UDim2.new(1, -320, 0, 20)
	mainFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	mainFrame.BackgroundTransparency = 0.2
	mainFrame.LayoutOrder = displayOrder
	mainFrame.Parent = screenGui

	Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 8)
	local uiStroke = Instance.new("UIStroke", mainFrame)
	uiStroke.Color = isLocalPlayer and Color3.fromRGB(100, 180, 255) or Color3.fromRGB(255, 100, 100)
	uiStroke.Transparency = 0.5

	-- Character Icon
	local iconImage = Instance.new("ImageLabel", mainFrame)
	iconImage.Name = "IconImage"
	iconImage.Size = UDim2.new(0, 48, 0, 48)
	iconImage.Position = UDim2.new(0, 6, 0.5, 0)
	iconImage.AnchorPoint = Vector2.new(0, 0.5)
	iconImage.BackgroundTransparency = 1
	Instance.new("UICorner", iconImage).CornerRadius = UDim.new(0, 6)

	-- Right-side container for text and health bar
	local infoFrame = Instance.new("Frame", mainFrame)
	infoFrame.Name = "InfoFrame"
	infoFrame.Size = UDim2.new(1, -65, 1, -12)
	infoFrame.Position = UDim2.new(0, 60, 0.5, 0)
	infoFrame.AnchorPoint = Vector2.new(0, 0.5)
	infoFrame.BackgroundTransparency = 1

	-- Player Name Label
	local nameLabel = Instance.new("TextLabel", infoFrame)
	nameLabel.Name = "NameLabel"
	nameLabel.Size = UDim2.new(1, 0, 0.5, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.SourceSansBold
	nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameLabel.TextSize = 18
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Text = targetPlayer.DisplayName

	-- Health Bar
	local healthBarBackground = Instance.new("Frame", infoFrame)
	healthBarBackground.Name = "HealthBarBackground"
	healthBarBackground.Size = UDim2.new(1, 0, 0, 8)
	healthBarBackground.Position = UDim2.new(0, 0, 1, 0)
	healthBarBackground.AnchorPoint = Vector2.new(0, 1)
	healthBarBackground.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
	healthBarBackground.BackgroundTransparency = 0.5
	Instance.new("UICorner", healthBarBackground).CornerRadius = UDim.new(0, 4)

	local healthBar = Instance.new("Frame", healthBarBackground)
	healthBar.Name = "HealthBar"
	healthBar.Size = UDim2.new(1, 0, 1, 0)
	healthBar.BackgroundColor3 = isLocalPlayer and Color3.fromRGB(75, 180, 75) or Color3.fromRGB(200, 75, 75)

	-- Store references to the UI elements
	playerUIs[targetPlayer] = {
		mainFrame = mainFrame,
		healthBar = healthBar,
	}

	-- State Text Label (ONLY for the local player)
	if isLocalPlayer then
		local stateLabel = Instance.new("TextLabel", infoFrame)
		stateLabel.Name = "StateTextLabel"
		stateLabel.Size = UDim2.new(1, 0, 0.5, 0)
		stateLabel.Position = UDim2.new(0, 0, 0.5, 0)
		stateLabel.BackgroundTransparency = 1
		stateLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
		stateLabel.Font = Enum.Font.SourceSansSemibold
		stateLabel.TextSize = 14
		stateLabel.TextXAlignment = Enum.TextXAlignment.Left
		stateLabel.Text = "State: Idle"
		playerUIs[targetPlayer].stateLabel = stateLabel
	end

	-- Fetch and set the player's character thumbnail
	local success, content = pcall(function()
		return Players:GetUserThumbnailAsync(targetPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
	end)
	if success then
		iconImage.Image = content
	end

	-- Handle character loading and health updates
	local function onCharacterAdded(character)
		local humanoid = character:WaitForChild("Humanoid")
		local maxHealth = humanoid.MaxHealth

		local function updateHealthBar(newHealth)
			local healthPercent = math.clamp(newHealth / maxHealth, 0, 1)
			local goalSize = UDim2.new(healthPercent, 0, 1, 0)
			local tweenInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			local tween = TweenService:Create(healthBar, tweenInfo, { Size = goalSize })
			tween:Play()
		end

		updateHealthBar(humanoid.Health)
		humanoid.HealthChanged:Connect(updateHealthBar)

		humanoid.Died:Connect(function()
			if playerUIs[targetPlayer] and playerUIs[targetPlayer].stateLabel then
				playerUIs[targetPlayer].stateLabel.Text = "State: Defeated"
			end
		end)
	end

	targetPlayer.CharacterAdded:Connect(onCharacterAdded)
	if targetPlayer.Character then
		onCharacterAdded(targetPlayer.Character)
	end
end

-- Listen for state updates from the server (only affects local player's UI)
PlayerInputEvent.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" and payload.cmd == "update_state" then
		if playerUIs[player] and playerUIs[player].stateLabel then
			playerUIs[player].stateLabel.Text = "State: " .. payload.state
		end
	end
end)

-- Create UI for all players currently in the game
for _, p in ipairs(Players:GetPlayers()) do
	createPlayerUI(p)
end

-- Create UI for new players who join
Players.PlayerAdded:Connect(createPlayerUI)

-- Remove UI for players who leave
Players.PlayerRemoving:Connect(function(leavingPlayer)
	if playerUIs[leavingPlayer] then
		playerUIs[leavingPlayer].mainFrame:Destroy()
		playerUIs[leavingPlayer] = nil
	end
end)

print("[CLIENT] StateDisplay UI initialized.")