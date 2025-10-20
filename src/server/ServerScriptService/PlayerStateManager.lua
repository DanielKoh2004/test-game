-- PlayerStateManager.lua
-- Manages the state of all players in the game (e.g., Idle, Attacking, Airborne).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local PlayerStateManager = {}

local playerStates = {} -- Private table to hold state data for each player

--- Returns the state table for a given player.
-- @param player Player
-- @return table | nil
function PlayerStateManager:GetState(player)
	return playerStates[player]
end

--- Sets the state for a given player.
-- @param player Player
-- @param newState string
function PlayerStateManager:SetState(player, newState, PlayerInputEvent)
	if playerStates[player] and playerStates[player].state ~= newState then
		playerStates[player].state = newState
		print(("[StateManager] %s -> %s"):format(player.Name, newState))
		-- Fire an event to the client to update their UI
		if PlayerInputEvent then
			PlayerInputEvent:FireClient(player, { cmd = "update_state", state = newState })
		end
	end
end

-- Private function to initialize a player's state when they join.
local function onPlayerAdded(player)
	print(("[StateManager] Initializing state for %s"):format(player.Name))
	playerStates[player] = {
		state = "Idle", -- e.g., Idle, Attacking, Hitstun, Airborne
		doubleJumpUsed = false,
		comboCount = 0,
		comboHits = 0,
		lastHitTimestamp = 0,
		escapeCooldown = 0,
	}

	-- Listen for character changes to hook into the humanoid
	player.CharacterAdded:Connect(function(character)
		print(("[StateManager] Character added for %s. Resetting double jump state."):format(player.Name))
		if playerStates[player] then
			playerStates[player].doubleJumpUsed = false
		end

		-- Give the player the sword
		local sword = ReplicatedStorage:FindFirstChild("Katana")
		if sword then
			sword:Clone().Parent = player.Backpack
		end

		local humanoid = character:WaitForChild("Humanoid")
		humanoid.StateChanged:Connect(function(_, newState)
			if newState == Enum.HumanoidStateType.Landed then
				if playerStates[player] and playerStates[player].doubleJumpUsed then
					print(("[StateManager] %s landed. Resetting doubleJumpUsed flag."):format(player.Name))
					playerStates[player].doubleJumpUsed = false
				end
			end
		end)
	end)
end

-- Private function to clean up a player's state when they leave.
local function onPlayerRemoving(player)
	print(("[StateManager] Cleaning up state for %s"):format(player.Name))
	playerStates[player] = nil
end

-- Connect to player events
Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

-- Initialize state for any players who are already in the game when the script runs
for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

return PlayerStateManager