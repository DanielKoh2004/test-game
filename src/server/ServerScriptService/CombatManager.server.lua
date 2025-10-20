-- DebugCombatApply.server.lua
-- CombatManager.server.lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- Require shared modules
local CombatCore = require(ReplicatedStorage.Modules.CombatCore)
local SampleChar = require(ReplicatedStorage.Modules.CharacterDefs.sample_char)
local PlayerStateManager = require(script.Parent.PlayerStateManager)

print("[SERVER] CombatManager starting (tick=" .. tostring(tick()) .. ")")

-- Get the remote event
local PlayerInputEvent = ReplicatedStorage:WaitForChild("RemoteEvents"):WaitForChild("PlayerInputEvent")

PlayerInputEvent.OnServerEvent:Connect(function(player, payload)
    local action = (type(payload) == "table" and payload.action) and payload.action or tostring(payload)
    print(("[SERVER] OnServerEvent fired by %s (action=%s, payload=%s)"):format(player.Name, tostring(action), tostring(payload and payload.id)))

    local attackerState = PlayerStateManager:GetState(player)
    if not attackerState then return end -- Player state not ready

    if action == "attack" then
        if attackerState.state ~= "Idle" then
            print(("[SERVER] %s cannot attack from state: %s"):format(player.Name, attackerState.state))
            return -- Reject the attack if not in a valid state
        end

        -- For now, we use the sample character definition for all players
        local attackData = SampleChar.basicAttacks[1]
        local comboWindow = SampleChar.comboWindow or 0.5
        local maxCombo = 3 -- Number of animations

        -- Combo logic
        if (tick() - attackerState.lastHitTimestamp) > comboWindow then
            attackerState.comboCount = 1 -- Reset combo
        else
            attackerState.comboCount = attackerState.comboCount + 1 -- Continue combo
        end

        if attackerState.comboCount > maxCombo then
            attackerState.comboCount = 1 -- Loop back to the first attack
        end

        attackerState.lastHitTimestamp = tick()
        local animationName = "Slash" .. attackerState.comboCount

        PlayerStateManager:SetState(player, "Attacking", PlayerInputEvent)

        -- Tell the client to play the animation
        PlayerInputEvent:FireClient(player, { cmd = "play_animation", animationName = animationName })

        -- Wait for the animation's "active" frames to apply damage
        delay(attackData.startup, function()
            -- Check if the player is still in the "Attacking" state before dealing damage
            if PlayerStateManager:GetState(player) and PlayerStateManager:GetState(player).state == "Attacking" then
                local targetChar = CombatCore:FindNearestEnemy(player, attackData.range)
                if targetChar then
                    print(("[SERVER] %s attacking target %s with %s"):format(player.Name, targetChar.Name, animationName))
                    CombatCore:ApplyDamageToCharacter(targetChar, attackData.damage, player)
                    CombatCore:ApplyAirborneLaunch(targetChar, SampleChar.baseLaunchHeight)

                    local targetPlayer = Players:GetPlayerFromCharacter(targetChar)
                    if targetPlayer then
                        PlayerStateManager:SetState(targetPlayer, "Airborne", PlayerInputEvent)
                        delay(0.8, function()
                            if PlayerStateManager:GetState(targetPlayer) and PlayerStateManager:GetState(targetPlayer).state == "Airborne" then
                                PlayerStateManager:SetState(targetPlayer, "Idle", PlayerInputEvent)
                            end
                        end)
                    end
                end
            end
        end)

        -- Set state back to Idle after the full animation duration
        local totalAnimTime = attackData.startup + attackData.active + attackData.recovery
        delay(totalAnimTime, function()
            -- Only set back to idle if they haven't started another action
            if PlayerStateManager:GetState(player) and PlayerStateManager:GetState(player).state == "Attacking" then
                PlayerStateManager:SetState(player, "Idle", PlayerInputEvent)
            end
        end)
    elseif action == "dash" then
        if attackerState.state == "Idle" or attackerState.state == "Airborne" then
            PlayerStateManager:SetState(player, "Dashing", PlayerInputEvent)
            CombatCore:ApplyDash(player.Character)
            -- Tell only the local player to play the dash VFX
            PlayerInputEvent:FireClient(player, { cmd = "play_vfx", vfx_name = "Dash", character = player.Character })
            -- Tell only the local player to play the dash SFX
            PlayerInputEvent:FireClient(player, { cmd = "play_sfx", sfx_name = "Dash", character = player.Character })

            -- Return to idle after dash duration
            delay(0.25, function()
                if PlayerStateManager:GetState(player) and PlayerStateManager:GetState(player).state == "Dashing" then
                    PlayerStateManager:SetState(player, "Idle", PlayerInputEvent)
                end
            end)
        else
            print(("[SERVER] %s cannot dash from state: %s"):format(player.Name, attackerState.state))
        end
    elseif action == "double_jump" then
        print(("[SERVER] Received double_jump request from %s."):format(player.Name))
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")

        -- Validation checks
        if attackerState.doubleJumpUsed then
            print(("[SERVER] Rejected double jump for %s: Already used."):format(player.Name))
            PlayerInputEvent:FireClient(player, { cmd = "double_jump_denied", reason = "Already used" })
            return
        end
        if not humanoid or humanoid.Health <= 0 then
            print(("[SERVER] Rejected double jump for %s: No valid humanoid."):format(player.Name))
            return
        end
        if humanoid:GetState() == Enum.HumanoidStateType.Landed then
            print(("[SERVER] Rejected double jump for %s: Player is on the ground."):format(player.Name))
            return
        end

        -- Find a valid root part for applying force (R6/R15 compatible)
        local rootPart = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
        if not rootPart then
            print(("[SERVER] Rejected double jump for %s: No HumanoidRootPart or fallback found."):format(player.Name))
            return
        end

        print(("[SERVER] Accepted double jump for %s."):format(player.Name))
        attackerState.doubleJumpUsed = true

        -- Apply authoritative server impulse
        local desiredHeight = 24 -- Tunable: how high the double jump goes
        -- Use the humanoid's JumpHeight property to match the first jump's height.
        local desiredHeight = humanoid.JumpHeight
        local cleanupTime = 0.28
        local velocityY = math.sqrt(2 * workspace.Gravity * desiredHeight)

        -- Remove any previous velocity controller to prevent conflicts
        local existingBv = rootPart:FindFirstChild("__double_jump_bv")
        if existingBv then existingBv:Destroy() end

        local bv = Instance.new("BodyVelocity")
        bv.Name = "__double_jump_bv"
        bv.MaxForce = Vector3.new(0, 1e5, 0)
        bv.Velocity = Vector3.new(0, velocityY, 0)
        bv.Parent = rootPart
        game:GetService("Debris"):AddItem(bv, cleanupTime)
        print(("[SERVER] Applied BodyVelocity to %s with Velocity.Y = %.2f"):format(player.Name, velocityY))

        -- Tell the client to play local effects for responsiveness
        PlayerInputEvent:FireClient(player, { cmd = "do_double_jump", jumpPower = 50 })
    elseif action == "escape" then
        print("[SERVER] Escape requested by", player.Name)
    end
end)

print("[SERVER] CombatManager initialized.")
