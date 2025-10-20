local Sample = {}

Sample.name = "Sample"
Sample.baseLaunchHeight = 30
Sample.decayPerHit = 0.15
Sample.comboWindow = 0.45

-- one basic attack (data only)
Sample.basicAttacks = {
    { id = 1, name = "Slash", damage = 10, range = 8, startup = 0.05, active = 0.12, recovery = 0.2 }
}

Sample.skills = {
    -- placeholder
}

return Sample
