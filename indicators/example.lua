--[[ Exora Indicators — demo. Insert = edit layout (drag widgets, drop near a screen edge to dock). ]]
local HUD = loadstring(game:HttpGet("https://raw.githubusercontent.com/n1xvare/URUS-UI/main/indicators/Indicators.lua?t=" .. tostring(os.time())))()

HUD:Start({
    Title = "Indicators",
    Subtitle = "Discord: exora",
    Accent = Color3.fromRGB(209, 115, 255),   -- #D173FF
    Perspective = true, PerspectiveStrength = 23,
    Blur = true, BlurStrength = 0.7,
    BackgroundOpacity = 0.72,
})

-- active modules (left list)
HUD:AddModule("Thirdperson", "user", "MMB")
HUD:AddModule("Bunnyhop", "hop", "V")
HUD:AddModule("Backtrack", "clockback")
HUD:AddModule("Glow ESP", "glow")
HUD:AddModule("Auto peek", "peek")
HUD:AddModule("Autostrafe", "bolt")
HUD:AddModule("No recoil", "recoil")

-- keybinds
HUD:AddKeybind("Thirdperson", "user", "MMB")
HUD:AddKeybind("Bunnyhop", "hop", "V")

-- cooldowns (any ability / item)
HUD:AddCooldown("HE grenade", "grenade", Color3.fromRGB(255, 96, 96), 6)
HUD:AddCooldown("Smoke grenade", "smoke", Color3.fromRGB(110, 170, 255), 10)
HUD:AddCooldown("Flashbang", "flash", Color3.fromRGB(255, 220, 90), 4)

-- spectators
HUD:AddSpectator("Lyapos", os.clock() - 1563)
HUD:AddSpectator("Spaki3", os.clock() - 377)

-- demo: use grenades and get a short effect from time to time
task.spawn(function()
    local names = { "HE grenade", "Smoke grenade", "Flashbang" }
    while task.wait(5) do
        HUD:TriggerCooldown(names[math.random(1, 3)])
        if math.random() < 0.4 then HUD:AddEffect("Speed boost", "run", 8) end
    end
end)

-- live settings examples:
-- HUD:Set("Accent", Color3.fromRGB(255, 60, 60))
-- HUD:Set("PerspectiveStrength", 30)
-- HUD:Set("Render", "2D")        -- flat mode without perspective
-- HUD:Set("Blur", false)
-- HUD:Show("Radar", false)
-- HUD:SetPlayer({ Weapon = "AK-47", Ammo = "24 / 90", Kills = 18, Deaths = 6, Assists = 7 })
