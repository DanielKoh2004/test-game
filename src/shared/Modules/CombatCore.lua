-- CombatCore.lua
local CombatCore = {}

local RunService = game:GetService("RunService")

function CombatCore:ApplyDamageToCharacter(character, damage, attacker)
    if not character or not character:FindFirstChild("Humanoid") then return end
    local humanoid = character.Humanoid
    humanoid:TakeDamage(damage)
    -- optional: record attacker in tag for kill attribution
    local tag = Instance.new("ObjectValue")
    tag.Name = "creator"
    tag.Value = attacker
    tag.Parent = humanoid
    game:GetService("Debris"):AddItem(tag, 1)
end

function CombatCore:ApplyAirborneLaunch(character, height)
    if not character or not character:FindFirstChild("HumanoidRootPart") then return end
    local hrp = character.HumanoidRootPart

    -- Simple vertical velocity impulse using AssemblyLinearVelocity
    -- Create/replace existing AssemblyLinearVelocity
    local av = hrp:FindFirstChild("__air_av")
    if av then av:Destroy() end

    local body = Instance.new("BodyVelocity")
    body.Name = "__air_av"
    body.MaxForce = Vector3.new(0, 1e5, 0)
    body.Velocity = Vector3.new(0, math.sqrt(2 * 196.2 * height), 0) -- convert height -> velocity (g ~196.2)
    body.P = 1250
    body.Parent = hrp

    -- Remove after 0.35s so gravity returns control
    game:GetService("Debris"):AddItem(body, 0.35)
end
function CombatCore:ApplyDash(character)
    if not character or not character:FindFirstChild("HumanoidRootPart") then return end
    local hrp = character.HumanoidRootPart

    local dashVelocity = 75
    local dashDuration = 0.2

    local bv = Instance.new("BodyVelocity")
    bv.Name = "__dash_bv"
    bv.MaxForce = Vector3.new(1e5, 0, 1e5) -- Force on X and Z axes
    bv.Velocity = hrp.CFrame.LookVector * dashVelocity
    bv.Parent = hrp

    game:GetService("Debris"):AddItem(bv, dashDuration)
end

-- Find nearest enemy character within range
function CombatCore:FindNearestEnemy(attackerPlayer, range)
    local best = nil
    local bestDist = range + 1
    local attackerChar = attackerPlayer.Character
    if not attackerChar or not attackerChar:FindFirstChild("HumanoidRootPart") then return nil end
    local origin = attackerChar.HumanoidRootPart.Position

    for _, plr in ipairs(game.Players:GetPlayers()) do
        if plr ~= attackerPlayer and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") then
            local pos = plr.Character.HumanoidRootPart.Position
            local d = (pos - origin).Magnitude
            if d <= range and d < bestDist then
                bestDist = d
                best = plr.Character
            end
        end
    end
    return best
end

return CombatCore
