--[[
    URUS — demo that reproduces the reference menu.
    Repository: github.com/n1xvare/URUS-UI
    Callbacks only print values: wire them to your own code.
]]
local REPO = "https://raw.githubusercontent.com/n1xvare/URUS-UI/main/"

-- "?t=" skips the 5-minute GitHub raw cache, so the newest version is always loaded
local URUS = loadstring(game:HttpGet(REPO .. "URUS.lua?t=" .. tostring(os.time())))()

local Window = URUS:CreateWindow({
    Title = "Features",
    AssetsURL = REPO .. "assets/",
    ToggleKey = Enum.KeyCode.RightShift,
    Acrylic = true,                  -- glass blur behind the window
    VersionText = "v1.0",
    Links = {
        { Icon = "headphones", Text = "Support", Url = "https://discord.gg/yourserver" },
        { Icon = "youtube",    Text = "YouTube", Url = "https://youtube.com/@you" },
        { Icon = "discord",    Text = "Discord", Url = "https://discord.gg/yourserver" },
        { Icon = "tiktok",     Text = "TikTok",  Url = "https://tiktok.com/@you" },
    },
})

local function log(name) return function(...) print("[URUS]", name, ...) end end

-- page order = order on the wheel
local Aimbot     = Window:Page({ Title = "Aimbot",     Icon = "crosshair", Description = "Aim assistance and target selection." })
local Triggerbot = Window:Page({ Title = "Triggerbot", Icon = "zap",       Description = "Control fire assistance and activation." })
local Visuals    = Window:Page({ Title = "Visuals",    Icon = "eye",       Description = "Player overlays and visual features." })
local Movement   = Window:Page({ Title = "Movement",   Icon = "run",       Description = "Movement helpers and input smoothing." })
local Profiles   = Window:Page({ Title = "Profiles",   Icon = "folder",    Description = "Manage features for each profile." })
local Hotkeys    = Window:Page({ Title = "Hotkeys",    Icon = "keyboard",  Description = "Configure activation keys and input behavior." })

local EngagementRules = {
    { Text = "Crosshair proximity", Icon = "crosshair" },
    { Text = "Lowest health",       Icon = "heart" },
    { Text = "Nearest distance",    Icon = "user" },
    { Text = "Threat priority",     Icon = "warning" },
    { Text = "Visible first",       Icon = "eye" },
    { Text = "Balanced selection",  Icon = "cog" },
}

local function limits(card, d)
    card:Section("Limits")
    card:Checkbox({ Title = "Use custom limits", Default = d[1] })
    card:Checkbox({ Title = "Use profile defaults", Default = d[2] })
    card:Slider({ Title = "Minimum distance", Default = d[3] })
    card:Slider({ Title = "Maximum distance", Default = d[4] })
    card:Slider({ Title = "Near threshold", Default = d[5] })
    card:Slider({ Title = "Far threshold", Default = d[6] })
    card:Checkbox({ Title = "Clamp to valid range", Default = d[7] })
    card:Checkbox({ Title = "Apply range hysteresis", Default = d[8] })
    card:Checkbox({ Title = "Scale by distance", Default = d[9] })
    card:Checkbox({ Title = "Invert distance test", Default = d[10] })
end

local function binding(card)
    card:Keybind({ Title = "Activation key", Mode = "Hold", Flag = card.Title .. "_Key", Callback = log("key") })
    card:Checkbox({ Title = "Respect weapon cooldown", Default = true })
    card:Checkbox({ Title = "Use activation binding", Default = true })
    card:Dropdown({ Title = "Weapon groups", Multi = true,
        Options = { "Sniper rifles", "Submachine guns", "Pistols", "Shotguns", "Assault rifles" },
        Default = { "Sniper rifles", "Submachine guns", "Pistols" }, Callback = log("groups") })
    card:Section("Activation")
    card:Checkbox({ Title = "While activation is held", Default = true })
    card:Checkbox({ Title = "Reset on release", Default = true })
    card:Slider({ Title = "Activation delay", Default = 85 })
    card:Slider({ Title = "Release window", Default = 50 })
    card:Checkbox({ Title = "Ignore repeated input", Default = true })
end

------------------------------------------------------------------ Triggerbot
do
    local G = Triggerbot:Tab("General")
    local c
    c = G:Module({ Title = "Enable module", Icon = "zap", Tag = "Primary module", TagIcon = "filter", Default = true,
        Description = "Enable and configure this module for the current profile.", Flag = "trig_enabled", Callback = log("trig") })
    c:Dropdown({ Title = "Fire mode", Options = { "Single", "Burst", "Automatic" }, Default = "Single" })
    c:Slider({ Title = "Reaction time", Default = 35 })

    c = G:Module({ Title = "Adaptive delay", Icon = "trend", Tag = "Adaptive", TagIcon = "trend", Default = true,
        Description = "Tune the delay and respect weapon cooldown." })
    c:Slider({ Title = "Base delay", Default = 40 })
    c:Slider({ Title = "Variance", Default = 20 })

    c = G:Module({ Title = "Confirm target visibility", Icon = "eye", Tag = "Filter", TagIcon = "filter", Default = true,
        Description = "Choose the conditions this module checks before running." })
    c:Checkbox({ Title = "Ignore smoke", Default = true })
    c:Checkbox({ Title = "Ignore flashed", Default = false })

    c = G:Module({ Title = "Prioritize headshots", Icon = "warning", Tag = "Use with caution", TagIcon = "warning", Danger = true,
        Default = false, Description = "Headshot priority narrows target selection." })
    c:Checkbox({ Title = "Prioritize headshots", Default = false })
    c:Note({ Text = "Headshot priority narrows target selection." })
    c:Dropdown({ Title = "Engagement rule", Options = EngagementRules, Default = "Visible first", Callback = log("rule") })
    c:Checkbox({ Title = "Allow fallback profile", Default = false })
    c:Checkbox({ Title = "Prefer stationary targets", Default = false })
    c:Slider({ Title = "Grace period", Default = 85 })
    c:Checkbox({ Title = "Skip shielded targets", Default = false })
    c:Checkbox({ Title = "Confirm profile changes", Default = false })

    c = G:Module({ Title = "Distance filter", Icon = "range", Tag = "Range", TagIcon = "range", Default = true,
        Description = "Set the maximum distance for assistance." })
    c:Slider({ Title = "Maximum distance", Default = 64 })
    c:Slider({ Title = "Minimum distance", Default = 5 })

    c = G:Module({ Title = "Activation binding", Icon = "mouse", Tag = "Input", TagIcon = "keyboard", Default = true,
        Description = "Assign the key and select Hold or Toggle." })
    binding(c)

    c = G:Module({ Title = "Burst timing", Icon = "trend", Tag = "Timing", TagIcon = "trend", Default = true,
        Description = "Adjust spacing between activations during a burst." })
    c:Slider({ Title = "Shots per burst", Min = 1, Max = 10, Default = 3, Suffix = "" })
    c:Slider({ Title = "Burst spacing", Default = 45 })

    G:Module({ Title = "Cooldown window", Icon = "cog", Tag = "Timing", TagIcon = "cog", Default = true,
        Description = "Set a minimum pause after each activation before the next one can begin." })

    local T = Triggerbot:Tab("Timing")
    c = T:Module({ Title = "Reaction delay", Icon = "clock", Tag = "Timing", TagIcon = "clock", Default = true,
        Description = "Delay before the first activation." })
    c:Slider({ Title = "Delay", Default = 30 })
    c:Slider({ Title = "Jitter", Default = 12 })
    T:Module({ Title = "Hold duration", Icon = "trend", Tag = "Timing", TagIcon = "trend", Default = false,
        Description = "How long the activation is held." })
    T:Module({ Title = "Randomize timing", Icon = "sparkles", Tag = "Adaptive", TagIcon = "trend", Default = true,
        Description = "Add natural variance between activations." })

    local M = Triggerbot:Tab("Misc")
    M:Module({ Title = "Debug overlay", Icon = "info", Tag = "Visual", TagIcon = "eye", Default = false,
        Description = "Show module state on screen." })
    M:Module({ Title = "Sound feedback", Icon = "bell", Tag = "Feedback", TagIcon = "bell", Default = false,
        Description = "Play a short sound when the module fires." })
end

------------------------------------------------------------------ Hotkeys
do
    local G = Hotkeys:Tab("General")
    local c = G:Module({ Title = "Quick activation", Icon = "keyboard", Tag = "Activation", TagIcon = "filter", Default = true,
        Description = "Choose when shortcuts are active." })
    c:Dropdown({ Title = "Activation mode", Default = "While aiming", Options = {
        { Text = "Hold key", Icon = "keyboard" }, { Text = "Toggle key", Icon = "keyboard" }, { Text = "Always active", Icon = "zap" },
        { Text = "While aiming", Icon = "crosshair" }, { Text = "Primary fire", Icon = "mouse" }, { Text = "Secondary fire", Icon = "mouse" } } })
    c:Dropdown({ Title = "Active modules", Multi = true, Options = { "Aim assistance", "Player overlay", "Movement", "Triggerbot" },
        Default = { "Aim assistance", "Player overlay", "Movement" } })
    c:Checkbox({ Title = "Prevent repeated actions", Default = true })
    c:Checkbox({ Title = "Check input state", Default = false })
    limits(c, { true, true, 18, 50, 60, 81, false, false, false, true })

    c = G:Module({ Title = "Hold response", Icon = "trend", Tag = "Response", TagIcon = "trend", Default = true,
        Description = "Adjust how the interface responds to held input." })
    c:Slider({ Title = "Response curve", Default = 55 })
    c:Slider({ Title = "Hold threshold", Default = 30 })

    G:Module({ Title = "Check input state", Icon = "eye", Tag = "Filter", TagIcon = "filter", Default = false,
        Description = "Choose which modules accept shortcut input." })
    G:Module({ Title = "Prefer primary binding", Icon = "grid", Tag = "Priority", TagIcon = "priority", Default = true,
        Description = "Set which input takes precedence when bindings overlap." })
    c = G:Module({ Title = "Activation threshold", Icon = "range", Tag = "Input", TagIcon = "range", Default = true,
        Description = "Set the threshold for analog input." })
    c:Slider({ Title = "Threshold", Default = 40 })
    c = G:Module({ Title = "Activation binding", Icon = "mouse", Tag = "Keybind", TagIcon = "keyboard", Default = true,
        Description = "Assign the key and select Hold or Toggle." })
    binding(c)
    G:Module({ Title = "Key repeat", Icon = "trend", Tag = "Timing", TagIcon = "trend", Default = false,
        Description = "Control how held keys repeat." })
    G:Module({ Title = "Chord window", Icon = "cog", Tag = "Timing", TagIcon = "cog", Default = true,
        Description = "Set the time window for multi-key shortcuts." })

    local B = Hotkeys:Tab("Bindings")
    c = B:Module({ Title = "Menu key", Icon = "keyboard", Tag = "Keybind", TagIcon = "keyboard", Toggle = false,
        Description = "Key that opens and closes this menu." })
    c:Keybind({ Title = "Toggle menu", Default = Enum.KeyCode.RightShift, Mode = "Toggle",
        Changed = function(k) if k then Window.ToggleKey = k end end })
    Hotkeys:Tab("Misc")
end

------------------------------------------------------------------ Visuals
do
    local G = Visuals:Tab("General")
    local c = G:Module({ Title = "Player overlay", Icon = "cog", Tag = "Primary module", TagIcon = "filter", Default = true,
        Description = "Choose what the player overlay displays." })
    c:Dropdown({ Title = "Overlay layout", Options = { "Competitive", "Minimal", "Detailed" }, Default = "Competitive" })
    c:Dropdown({ Title = "Player information", Multi = true, Options = { "Nickname", "Distance", "Health", "Ammo", "Tags" },
        Default = { "Nickname", "Distance", "Health", "Ammo", "Tags" } })
    c:Checkbox({ Title = "Hide dormant players", Default = true })
    limits(c, { true, true, 20, 75, 40, 90, true, false, false, true })

    c = G:Module({ Title = "Adaptive sizing", Icon = "trend", Tag = "Adaptive", TagIcon = "trend", Default = true,
        Description = "Tune overlay appearance as targets move." })
    c:Slider({ Title = "Fade speed", Default = 72 })
    c:ColorPicker({ Title = "Overlay tint", Default = Color3.fromRGB(236, 72, 120), Callback = log("tint") })
    c:Slider({ Title = "Overlay opacity", Default = 73 })
    c:Section("Response")
    c:Slider({ Title = "Ramp-in time", Default = 69 })
    c:Slider({ Title = "Ramp-out time", Default = 33 })
    c:Slider({ Title = "Minimum response", Default = 22 })
    c:Slider({ Title = "Maximum response", Default = 33 })
    c:Checkbox({ Title = "Smooth transitions", Default = true })
    c:Checkbox({ Title = "Keep last stable value", Default = false })
    c:Slider({ Title = "Acceleration", Default = 87 })
    c:Slider({ Title = "Deceleration", Default = 42 })

    G:Module({ Title = "Visible players only", Icon = "eye", Tag = "Filter", TagIcon = "filter", Default = true,
        Description = "Choose the conditions this module checks before running." })
    G:Module({ Title = "Highlight local target", Icon = "grid", Tag = "Priority", TagIcon = "priority", Default = false,
        Description = "Configure which targets, weapons or profiles take precedence." })
    c = G:Module({ Title = "Render limit", Icon = "range", Tag = "Range", TagIcon = "range", Default = true,
        Description = "Set how far the player overlay reaches." })
    c:Slider({ Title = "Render distance", Default = 13 })
    c:Slider({ Title = "Fade speed", Default = 72 })
    c:Checkbox({ Title = "Render limit", Default = true })
    limits(c, { false, false, 57, 40, 84, 72, true, true, false, false })
    c = G:Module({ Title = "Activation binding", Icon = "mouse", Tag = "Input", TagIcon = "keyboard", Default = false,
        Description = "Assign the key and select Hold or Toggle." })
    binding(c)
    G:Module({ Title = "Label scale", Icon = "trend", Tag = "Adaptive", TagIcon = "trend", Default = true,
        Description = "Scale labels with distance to the target." })
    G:Module({ Title = "Health bar size", Icon = "cog", Tag = "Range", TagIcon = "range", Default = true,
        Description = "Adjust the thickness of health bars." })

    local O = Visuals:Tab("Overlay")
    c = O:Module({ Title = "Box style", Icon = "grid", Tag = "Visual", TagIcon = "eye", Default = true,
        Description = "Corner boxes, full boxes or none." })
    c:Dropdown({ Title = "Style", Options = { "Corners", "Full", "None" }, Default = "Corners" })
    c:ColorPicker({ Title = "Box color", Default = Color3.fromRGB(180, 110, 236) })
    Visuals:Tab("Misc")
end

------------------------------------------------------------------ Profiles
do
    local G = Profiles:Tab("General")
    local c = G:Module({ Title = "Profile automation", Icon = "dot", Tag = "Primary module", TagIcon = "filter", Default = true,
        Description = "Choose a profile and the modules it includes." })
    c:Dropdown({ Title = "Active profile", Options = { "Competitive", "Balanced", "Close quarters", "Long range", "Streaming" }, Default = "Competitive" })
    c:Checkbox({ Title = "Remember last profile", Default = true })
    G:Module({ Title = "Automatic switching", Icon = "trend", Tag = "Adaptive", TagIcon = "trend", Default = false,
        Description = "Tune how the module responds as conditions change." })
    G:Module({ Title = "Remember last profile", Icon = "eye", Tag = "Filter", TagIcon = "filter", Default = true,
        Description = "Restore the last profile and confirm resets." })
    G:Module({ Title = "Favorite profiles first", Icon = "grid", Tag = "Priority", TagIcon = "priority", Default = true,
        Description = "Configure which targets, weapons or profiles take precedence." })
    G:Module({ Title = "Profile priority", Icon = "range", Tag = "Range", TagIcon = "range", Default = true,
        Description = "Set the priority of this profile." })
    c = G:Module({ Title = "Activation binding", Icon = "mouse", Tag = "Keybind", TagIcon = "keyboard", Default = true,
        Description = "Assign the key and select Hold or Toggle." })
    binding(c)
    G:Module({ Title = "Switch delay", Icon = "trend", Tag = "Timing", TagIcon = "trend", Default = false,
        Description = "Wait before switching to another profile." })
    G:Module({ Title = "Profile bounding", Icon = "cog", Tag = "Timing", TagIcon = "cog", Default = true,
        Description = "Keep settings inside the profile limits." })

    Profiles:Tab("Switching")
    local M = Profiles:Tab("Misc")
    c = M:Module({ Title = "Profile avatar", Icon = "image", Tag = "Media", TagIcon = "image", Toggle = false,
        Description = "Images and GIFs are loaded from GitHub." })
    c:Gif({ Image = "gif/orb.png", Frames = 30, Columns = 6, FrameSize = 128, FPS = 30, Height = 130 })
    c = M:Module({ Title = "Glass blur", Icon = "sparkles", Tag = "Window", TagIcon = "layers", Default = true,
        Description = "Blur the game behind the window.", Callback = function(on) Window:SetAcrylic(on) end })
    c:Checkbox({ Title = "Show blur area (debug)", Default = false, Callback = function(on) Window:SetAcrylicDebug(on) end })
    c:Note({ Text = "Debug paints the blur area red: it must match the window exactly." })
    c = M:Module({ Title = "Config", Icon = "bookmark", Tag = "Storage", TagIcon = "folder", Toggle = false,
        Description = "Save or load every setting." })
    c:Button({ Title = "Save config", Callback = function() URUS:SaveConfig("default"); URUS:Notify({ Title = "Config", Content = "Saved.", Icon = "check" }) end })
    c:Button({ Title = "Load config", Callback = function() URUS:LoadConfig("default"); URUS:Notify({ Title = "Config", Content = "Loaded.", Icon = "refresh" }) end })
end

------------------------------------------------------------------ Aimbot / Movement
do
    local G = Aimbot:Tab("General")
    local c = G:Module({ Title = "Distance filter", Icon = "range", Tag = "Range", TagIcon = "range", Default = true,
        Description = "Set the maximum distance for assistance." })
    c:Slider({ Title = "Maximum distance", Default = 70 })
    c = G:Module({ Title = "Activation binding", Icon = "mouse", Tag = "Input", TagIcon = "keyboard", Default = true,
        Description = "Assign the key and select Hold or Toggle." })
    binding(c)
    c = G:Module({ Title = "Smoothing", Icon = "trend", Tag = "Adaptive", TagIcon = "trend", Default = true,
        Description = "Make aim adjustments feel natural." })
    c:Slider({ Title = "Smoothness", Default = 60 })
    c = G:Module({ Title = "Target selection", Icon = "target", Tag = "Priority", TagIcon = "priority", Default = true,
        Description = "Choose which target is preferred." })
    c:Dropdown({ Title = "Engagement rule", Options = EngagementRules, Default = "Crosshair proximity" })
    Aimbot:Tab("Timing")
    Aimbot:Tab("Misc")

    local M = Movement:Tab("General")
    M:Module({ Title = "Input smoothing", Icon = "run", Tag = "Adaptive", TagIcon = "trend", Default = true,
        Description = "Smooth out sudden movement input." })
    M:Module({ Title = "Auto sprint", Icon = "zap", Tag = "Input", TagIcon = "keyboard", Default = false,
        Description = "Keep sprinting while moving forward." })
    Movement:Tab("Timing")
    Movement:Tab("Misc")
end

Window:SelectPage(Triggerbot)
URUS:Notify({ Title = "URUS loaded", Content = "Press RightShift to hide or show the menu.", Icon = "sparkles" })
