-- Debug ClientInput.client.lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local player = game.Players.LocalPlayer

print("[CLIENT] LocalScript started for player:", player and player.Name)

local success, remoteFolder = pcall(function()
    return ReplicatedStorage:WaitForChild("RemoteEvents", 5)
end)

if not success or not remoteFolder then
    warn("[CLIENT] RemoteEvents folder not found in ReplicatedStorage!")
    return
end

local PlayerInputEvent = remoteFolder:FindFirstChild("PlayerInputEvent")
if not PlayerInputEvent then
    warn("[CLIENT] PlayerInputEvent not found in RemoteEvents!")
else
    print("[CLIENT] Found PlayerInputEvent")
end

-- Cooldowns and state tracking
local lastActionTime = { attack = 0, dash = 0 }
local actionCooldowns = { attack = 0.5, dash = 1.5 }
local canDoubleJump = true
local animationTracks = {} -- Cache for animation tracks
local humanoid -- We will manage this dynamically

-- This function sets up the humanoid reference and its events for the current character.
-- It's crucial for handling respawns correctly.
local function onCharacterAdded(character)
    humanoid = character:WaitForChild("Humanoid")
    canDoubleJump = true -- Reset on new character

    -- This function loads animations from the tool into the character's animator.
    local function loadAnimations(tool)
        local animFolder = tool:FindFirstChild("Animations")
        if not animFolder then return end

        local animator = humanoid:WaitForChild("Animator")
        if not animator then return end

        for _, animAsset in ipairs(animFolder:GetChildren()) do
            local animationToLoad
            if animAsset:IsA("Animation") then
                -- It's a modern Animation object with an ID
                animationToLoad = animAsset
            elseif animAsset:IsA("KeyframeSequence") then
                -- It's an older KeyframeSequence, we need to wrap it in an Animation object
                print(("[CLIENT] Found KeyframeSequence: %s. Wrapping for loading."):format(animAsset.Name))
                animationToLoad = Instance.new("Animation")
                animationToLoad.Name = animAsset.Name
                animationToLoad.AnimationId = animAsset.Name -- This is not an ID, but a reference to the sequence
                animationToLoad.Parent = animAsset.Parent
            end

            if animationToLoad then
                animationTracks[animationToLoad.Name] = animator:LoadAnimation(animationToLoad)
                print(("[CLIENT] Loaded animation: %s"):format(animationToLoad.Name))
            end
        end
    end

    -- Check if the tool is already equipped or in the backpack
    local tool = character:FindFirstChild("Katana") or player.Backpack:FindFirstChild("Katana")
    if tool then
        loadAnimations(tool)
    end
    player.Backpack.ChildAdded:Connect(function(child)
        if child.Name == "Katana" then
            loadAnimations(child)
        end
    end)

    humanoid.StateChanged:Connect(function(_, new)
        if new == Enum.HumanoidStateType.Landed then
            print("[CLIENT] Player landed. Double jump re-enabled.")
            canDoubleJump = true
        end
    end)
end

-- Connect to the CharacterAdded event and also run for the initial character if it exists.
player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
    onCharacterAdded(player.Character)
end

-- Listen for server commands, including the double jump confirmation.
PlayerInputEvent.OnClientEvent:Connect(function(payload)
    if type(payload) ~= "table" or not payload.cmd then return end

    if payload.cmd == "do_double_jump" then
        if humanoid then
            print("[CLIENT] Received double jump confirmation from server. Executing local jump.")
            humanoid.JumpPower = payload.jumpPower or 50
            humanoid.Jump = true

            -- Play Double Jump VFX
            local vfxTemplate = ReplicatedStorage:FindFirstChild("VFX", 1) and ReplicatedStorage.VFX:FindFirstChild("DoubleJumpBurst")
            local rootPart = humanoid.Parent and humanoid.Parent:FindFirstChild("HumanoidRootPart")
            if vfxTemplate and rootPart then
                local burst = vfxTemplate:Clone()
                burst.Parent = rootPart
                burst:Emit(30) -- Emit 30 particles in a burst
                game:GetService("Debris"):AddItem(burst, 2) -- Clean up the emitter instance
            end

            -- Play Double Jump SFX
            local sfxTemplate = ReplicatedStorage:FindFirstChild("SFX", 1) and ReplicatedStorage.SFX:FindFirstChild("DoubleJumpSound")
            if sfxTemplate and rootPart then
                local sfx = sfxTemplate:Clone()
                sfx.Parent = rootPart
                sfx:Play()
                -- Clean up the sound object after it has finished playing
                game:GetService("Debris"):AddItem(sfx, sfx.TimeLength)
            end
        end
    elseif payload.cmd == "double_jump_denied" then
        print(("[CLIENT] Double jump denied by server. Reason: %s"):format(payload.reason))
        -- Re-enable the client's ability to request, as the server rejected it.
        canDoubleJump = true
    elseif payload.cmd == "play_vfx" then
        if payload.vfx_name == "Dash" and payload.character then
            local vfxTemplate = ReplicatedStorage:FindFirstChild("VFX", 1) and ReplicatedStorage.VFX:FindFirstChild("DashTrail")
            local rootPart = payload.character:FindFirstChild("HumanoidRootPart")

            if vfxTemplate and rootPart then
                -- The trail needs two attachments to render
                local att0 = Instance.new("Attachment", rootPart)
                att0.Name = "DashTrailAtt0"
                local att1 = Instance.new("Attachment", rootPart)
                att1.Name = "DashTrailAtt1"
                att1.Position = Vector3.new(0, 0, -2) -- Offset to give the trail length

                local trail = vfxTemplate:Clone()
                trail.Attachment0 = att0
                trail.Attachment1 = att1
                trail.Enabled = true
                trail.Parent = rootPart

                -- Clean up the trail and its attachments after the effect is over
                game:GetService("Debris"):AddItem(trail, 0.5)
                game:GetService("Debris"):AddItem(att0, 0.5)
                game:GetService("Debris"):AddItem(att1, 0.5)
            end
        end
    elseif payload.cmd == "play_sfx" then
        if payload.sfx_name == "Dash" and payload.character then
            local sfxTemplate = ReplicatedStorage:FindFirstChild("SFX", 1) and ReplicatedStorage.SFX:FindFirstChild("DashSound")
            local rootPart = payload.character:FindFirstChild("HumanoidRootPart")

            if sfxTemplate and rootPart then
                local sfx = sfxTemplate:Clone()
                sfx.Parent = rootPart
                sfx:Play()
                game:GetService("Debris"):AddItem(sfx, sfx.TimeLength)
            end
        end
    elseif payload.cmd == "play_animation" then
        local animTrack = animationTracks[payload.animationName]
        if animTrack then
            animTrack:Play()
            print(("[CLIENT] Playing animation: %s"):format(payload.animationName))
        end
    end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.UserInputType == Enum.UserInputType.Keyboard then
        local now = tick()
        if input.KeyCode == Enum.KeyCode.J then
            if PlayerInputEvent and (now - lastActionTime.attack > actionCooldowns.attack) then
                lastActionTime.attack = now
                print("[CLIENT] J pressed -> firing attack event")
                PlayerInputEvent:FireServer({ action = "attack", id = 1, ts = tick() })
            end
        elseif input.KeyCode == Enum.KeyCode.X then
            print("[CLIENT] X pressed -> escape")
            if PlayerInputEvent then
                PlayerInputEvent:FireServer({ action = "escape", ts = tick() })
            end
        elseif input.KeyCode == Enum.KeyCode.K then
            if PlayerInputEvent and (now - lastActionTime.dash > actionCooldowns.dash) then
                lastActionTime.dash = now
                print("[CLIENT] K pressed -> firing dash event")
                PlayerInputEvent:FireServer({ action = "dash" })
            end
        elseif input.KeyCode == Enum.KeyCode.Space and canDoubleJump and humanoid then
            local state = humanoid:GetState()
            if state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping then
                canDoubleJump = false -- Prevent spamming requests
                print("[CLIENT] Space pressed mid-air. Requesting double jump from server.")
                PlayerInputEvent:FireServer({ action = "double_jump" })
            end
        end
    end
end)
