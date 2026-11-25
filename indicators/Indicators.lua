--[[
    EXORA INDICATORS  ·  HUD widgets with real 3D perspective, glass blur and drag & drop docking
    ---------------------------------------------------------------------------------------------
    local HUD = loadstring(game:HttpGet("https://raw.githubusercontent.com/n1xvare/URUS-UI/main/indicators/Indicators.lua"))()
    HUD:Start({ Title = "Exora", Subtitle = "discord.gg/exora" })

    Widgets: Watermark, Modules (active list), Keybinds, Effects, Player, Cooldowns, Spectators, Radar
    Each widget is drawn on a SurfaceGui plate in front of the camera -> true perspective.
    Insert = edit mode (drag widgets, drop near a screen edge to dock).
]]

local HUD = {
    Version = "1.0.0",
    Widgets = {},
    Order = {},
    Settings = {
        Title = "Indicators",
        Subtitle = "Discord: exora",
        Accent = Color3.fromRGB(209, 115, 255),
        TeamColor = Color3.fromRGB(70, 220, 255),
        BackgroundOpacity = 0.72,
        TextOpacity = 1,
        Blur = true,
        BlurStrength = 0.7,
        Perspective = true,
        PerspectiveStrength = 23,
        Headers = true, Icons = true, Labels = true, Values = true,
        Render = "3D",               -- "3D" (perspective plates) or "2D" (flat ScreenGui)
        EditKey = Enum.KeyCode.Insert,
        Margin = 14, Gap = 8, TopOffset = 64,
        RadarRange = 120, RadarMap = true, RadarGrid = true, RadarRings = true,
        RadarCompass = true, RadarRotate = true, RadarSize = 150,
    },
    _Hooks = {},
}

------------------------------------------------------------------------ services
local cloneref = cloneref or function(x) return x end
local function S(n) return cloneref(game:GetService(n)) end
local Players, RunService, UserInputService = S("Players"), S("RunService"), S("UserInputService")
local TweenService, TextService, HttpService = S("TweenService"), S("TextService"), S("HttpService")
local Lighting, CoreGui, Stats = S("Lighting"), S("CoreGui"), S("Stats")
local LocalPlayer = Players.LocalPlayer
local Set = HUD.Settings

------------------------------------------------------------------------ helpers
local function New(c, p, kids)
    local o = Instance.new(c)
    local parent
    if p then for k, v in pairs(p) do if k == "Parent" then parent = v else o[k] = v end end end
    if kids then for _, k in ipairs(kids) do k.Parent = o end end
    if parent then o.Parent = parent end
    return o
end
local function Tween(o, t, props, style, delay)
    local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, delay or 0), props)
    tw:Play()
    return tw
end
local function Corner(p, r) return New("UICorner", { CornerRadius = UDim.new(0, r), Parent = p }) end
local FONT = "rbxasset://fonts/families/GothamSSm.json"
local W = Enum.FontWeight
local function Text(parent, txt, size, color, weight, props)
    local l = New("TextLabel", { BackgroundTransparency = 1, FontFace = Font.new(FONT, weight or W.Medium), Text = txt or "", TextSize = size,
        TextColor3 = color or Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, Parent = parent })
    if props then for k, v in pairs(props) do l[k] = v end end
    return l
end
local function Measure(txt, size, bold)
    local ok, v = pcall(function() return TextService:GetTextSize(txt, size, bold and Enum.Font.GothamBold or Enum.Font.GothamMedium, Vector2.new(1e4, 1e4)) end)
    return ok and v or Vector2.new(#txt * size * 0.56, size)
end
local function OnTheme(fn) table.insert(HUD._Hooks, fn); fn() end
local function Lighter(c, k) return c:Lerp(Color3.new(1, 1, 1), k or 0.35) end
local function fmtTime(s)
    s = math.max(0, math.floor(s))
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

------------------------------------------------------------------------ assets (GitHub -> workspace -> getcustomasset)
local Assets = { BaseURL = "https://raw.githubusercontent.com/n1xvare/URUS-UI/main/indicators/assets/", Folder = "ExoraHUD", Version = "1", Cache = {} }
HUD.Assets = Assets
local function getAsset(name)
    if Assets.Cache[name] then return Assets.Cache[name] end
    local gca = getcustomasset or getsynasset
    if not (writefile and isfile and isfolder and makefolder and gca) then Assets.Cache[name] = ""; return "" end
    local path = Assets.Folder .. "/v" .. Assets.Version .. "/" .. name
    local ok = pcall(function()
        if not isfolder(Assets.Folder) then makefolder(Assets.Folder) end
        if not isfolder(Assets.Folder .. "/v" .. Assets.Version) then makefolder(Assets.Folder .. "/v" .. Assets.Version) end
        if not isfile(path) then
            local data = game:HttpGet(Assets.BaseURL .. name)
            if not data or #data < 64 then error("bad download") end
            writefile(path, data)
        end
    end)
    local id = ""
    if ok then local ok2, r = pcall(gca, path); if ok2 then id = r end end
    Assets.Cache[name] = id
    return id
end

local CELL = 48
local IconMap = {["logo"]={0,0}, ["monitor"]={1,0}, ["cpu"]={2,0}, ["clock"]={3,0}, ["user"]={4,0}, ["users"]={5,0}, ["eye"]={6,0}, ["keyboard"]={7,0}, ["flask"]={0,1}, ["x"]={1,1}, ["heart"]={2,1}, ["kill"]={3,1}, ["skull"]={4,1}, ["grenade"]={5,1}, ["smoke"]={6,1}, ["flash"]={7,1}, ["bolt"]={0,2}, ["target"]={1,2}, ["sun"]={2,2}, ["clockback"]={3,2}, ["peek"]={4,2}, ["recoil"]={5,2}, ["hop"]={6,2}, ["glow"]={7,2}, ["shield"]={0,3}, ["arrow"]={1,3}, ["run"]={2,3}, ["crosshair"]={3,3}, ["ghost"]={4,3}, ["dot"]={5,3}, ["wifi"]={6,3}, ["gear"]={7,3}}
HUD.Icons = IconMap

-- accent icon with a soft bloom behind it
local function Icon(parent, name, size, color, glow, props)
    local holder = New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), Parent = parent })
    if props then for k, v in pairs(props) do holder[k] = v end end
    local g
    if glow then
        g = New("ImageLabel", { Name = "Glow", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(size * 2.6, size * 2.6), Image = getAsset("glow.png"), ImageColor3 = color, ImageTransparency = 0.55, Parent = holder })
    end
    local img = New("ImageLabel", { Name = "Img", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ImageColor3 = color, ScaleType = Enum.ScaleType.Fit, Parent = holder })
    local c = IconMap[name]
    if c then
        img.Image = getAsset("hud_icons.png"); img.ImageRectSize = Vector2.new(CELL, CELL); img.ImageRectOffset = Vector2.new(c[1] * CELL, c[2] * CELL)
    else
        img.Image = name or ""
    end
    holder:SetAttribute("Icon", true)
    return holder, img, g
end
local function TintIcon(holder, color)
    local img, g = holder:FindFirstChild("Img"), holder:FindFirstChild("Glow")
    if img then img.ImageColor3 = color end
    if g then g.ImageColor3 = color end
end

------------------------------------------------------------------------ base widget
local Widget = {}
Widget.__index = Widget

-- panel with optional header (icon + title + close)
local function Panel(w, title, icon, width)
    local root = w.Canvas
    local bg = New("Frame", { Name = "Bg", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(13, 11, 16), Parent = root })
    Corner(bg, 11)
    local st = New("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.92, Thickness = 1, Parent = bg })
    w.Bg, w.Stroke = bg, st
    if title then
        local head = New("Frame", { Name = "Header", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), Parent = root })
        local ic = Icon(head, icon, 13, Set.Accent, true, { Position = UDim2.fromOffset(12, 11) })
        local t = Text(head, title, 12, nil, W.Bold, { Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -60, 1, 0) })
        local x = Icon(head, "x", 9, Color3.fromRGB(120, 118, 128), false, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0) })
        w.Header, w.HeadIcon, w.HeadTitle, w.Close = head, ic, t, x
        OnTheme(function() TintIcon(ic, Set.Accent) end)
    end
    w.Width = width
end

function Widget:HeaderH() return (self.Header and Set.Headers) and 34 or 6 end

function Widget:Resize(w, h)
    if self.W == w and self.H == h then return end
    self.W, self.H = w, h
    self.Canvas.Size = UDim2.fromOffset(w, h)
    if self.Hit then self.Hit.Size = UDim2.fromOffset(w, h) end
    HUD:_Reflow()
end

function Widget:SetVisible(v)
    self.Visible = v
    HUD:_Reflow()
end

function Widget:ApplyStyle()
    if self.Bg then self.Bg.BackgroundTransparency = 1 - Set.BackgroundOpacity end
    if self.Header then self.Header.Visible = Set.Headers end
    for _, d in ipairs(self.Canvas:GetDescendants()) do
        if d:IsA("TextLabel") and not d:GetAttribute("Dim") then d.TextTransparency = 1 - Set.TextOpacity end
        if d:GetAttribute("Icon") then d.Visible = Set.Icons end
        if d:GetAttribute("Label") then d.Visible = Set.Labels end
        if d:GetAttribute("Value") then d.Visible = Set.Values end
    end
    if self.Style then self:Style() end
end

------------------------------------------------------------------------ host: ScreenGui (2D) or SurfaceGui plates (3D)
local Gui, Folder, DOF, Overlay
local DEPTH = 1.2 -- studs in front of the camera (inside the DOF near range -> glass gets blurred)

local function GuiParent(g)
    pcall(function() if protectgui then protectgui(g) elseif syn and syn.protect_gui then syn.protect_gui(g) end end)
    local ok = pcall(function() g.Parent = (gethui and gethui()) or CoreGui end)
    if not ok or not g.Parent then g.Parent = LocalPlayer:WaitForChild("PlayerGui") end
end

function HUD:_MakeHost(w)
    w.Canvas = New("Frame", { Name = w.Name, BackgroundTransparency = 1, Size = UDim2.fromOffset(10, 10), ClipsDescendants = false })
    -- 3D plate
    local plate = Instance.new("Part")
    plate.Anchored = true; plate.CanCollide = false; plate.CanQuery = false; plate.CanTouch = false; plate.CastShadow = false
    plate.Transparency = 1; plate.Size = Vector3.new(0.1, 0.1, 0.001); plate.Name = "HUD_" .. w.Name
    plate.Parent = Folder
    w.Plate = plate
    w.Surface = New("SurfaceGui", { Name = "Surface", Face = Enum.NormalId.Back, AlwaysOnTop = true, LightInfluence = 0,
        SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 500, ZOffset = #self.Order, ResetOnSpawn = false, Parent = plate })
    -- glass behind the plate = realtime blur inside the DOF near range
    local glass = Instance.new("Part")
    glass.Anchored = true; glass.CanCollide = false; glass.CanQuery = false; glass.CanTouch = false; glass.CastShadow = false
    glass.Material = Enum.Material.Glass; glass.Transparency = 0.98; glass.Color = Color3.new(0, 0, 0)
    glass.Size = Vector3.new(0.1, 0.1, 0.001); glass.Name = "HUD_Glass_" .. w.Name
    glass.Parent = Folder
    w.Glass = glass
    -- 2D holder
    w.Flat = New("Frame", { Name = w.Name, BackgroundTransparency = 1, Size = UDim2.fromOffset(10, 10), Parent = Gui })
    -- drag hit box (edit mode only)
    w.Hit = New("TextButton", { Name = "Hit_" .. w.Name, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Visible = false, ZIndex = 5, Parent = Overlay })
    local outline = New("UIStroke", { Color = Set.Accent, Thickness = 1.5, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = w.Hit })
    Corner(w.Hit, 11)
    OnTheme(function() outline.Color = Set.Accent end)
    self:_BindDrag(w)
    self:_Mount(w)
end

function HUD:_Mount(w)
    if Set.Render == "3D" then w.Canvas.Parent = w.Surface else w.Canvas.Parent = w.Flat end
    w.Canvas.Position = UDim2.fromOffset(0, 0)
end

------------------------------------------------------------------------ layout: docked stacks (left / right) + free widgets
function HUD:_Viewport()
    local cam = workspace.CurrentCamera
    return cam and cam.ViewportSize or Vector2.new(1280, 720)
end

function HUD:_Reflow()
    local vp = self:_Viewport()
    local y = { Left = Set.TopOffset, Right = Set.TopOffset }
    for _, w in ipairs(self.Order) do
        if w.Visible and w.W then
            if w.Dock == "Left" or w.Dock == "Right" then
                local x = w.Dock == "Left" and Set.Margin or (vp.X - Set.Margin - w.W)
                w.Target = Vector2.new(x, y[w.Dock])
                y[w.Dock] = y[w.Dock] + w.H + Set.Gap
            elseif not w.Target then
                w.Target = Vector2.new((vp.X - w.W) / 2, (vp.Y - w.H) / 2)
            end
            if not w.Pos then w.Pos = w.Target end
        end
    end
end

function HUD:_BindDrag(w)
    local dragging, start, startPos
    w.Hit.InputBegan:Connect(function(i)
        if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
        -- top-right corner = close button
        local rel = Vector2.new(i.Position.X, i.Position.Y) - w.Hit.AbsolutePosition
        if w.Close and rel.X > w.W - 24 and rel.Y < 30 then w:SetVisible(false) return end
        dragging, start, startPos = true, i.Position, w.Pos
        w.Dragging = true
        w.Dock = nil
        table.remove(self.Order, table.find(self.Order, w))
        table.insert(self.Order, w)
    end)
    UserInputService.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - start
            w.Target = Vector2.new(startPos.X + d.X, startPos.Y + d.Y)
            w.Pos = w.Target
        end
    end)
    UserInputService.InputEnded:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
            dragging, w.Dragging = false, false
            local vp = self:_Viewport()
            -- dropped near an edge -> dock into that stack (position in the stack by height)
            if w.Pos.X < 70 then w.Dock = "Left" elseif w.Pos.X + w.W > vp.X - 70 then w.Dock = "Right" end
            if w.Dock then
                table.remove(self.Order, table.find(self.Order, w))
                local idx = #self.Order + 1
                for k, o in ipairs(self.Order) do
                    if o.Dock == w.Dock and o.Visible and o.Pos and o.Pos.Y > w.Pos.Y then idx = k break end
                end
                table.insert(self.Order, idx, w)
            end
            self:_Reflow()
        end
    end)
end

------------------------------------------------------------------------ per-frame placement (perspective plates)
function HUD:_Place(dt)
    local cam = workspace.CurrentCamera
    if not cam then return end
    if Folder.Parent ~= cam then Folder.Parent = cam end
    local vp = cam.ViewportSize
    local cf = cam.CFrame
    local look = cf.LookVector
    local s = 2 * DEPTH * math.tan(math.rad(cam.FieldOfView) / 2) / vp.Y -- studs per pixel at DEPTH
    local k = 1 - math.exp(-dt * 14)
    for _, w in ipairs(self.Order) do
        local show = (w.Visible == true) and w.W ~= nil
        if show then
            w.Pos = w.Pos + (w.Target - w.Pos) * k
            local p = w.Pos
            w.Flat.Position = UDim2.fromOffset(p.X, p.Y)
            w.Flat.Size = UDim2.fromOffset(w.W, w.H)
            w.Hit.Position = UDim2.fromOffset(p.X, p.Y)
            local cx, cy = p.X + w.W / 2, p.Y + w.H / 2
            local yaw, pitch = 0, 0
            if Set.Perspective then
                local nx = math.clamp((cx - vp.X / 2) / (vp.X / 2), -1, 1)
                local ny = math.clamp((cy - vp.Y / 2) / (vp.Y / 2), -1, 1)
                -- edges of the screen bend toward the viewer, like a cockpit HUD
                yaw = -math.rad(Set.PerspectiveStrength) * nx
                pitch = -math.rad(Set.PerspectiveStrength) * 0.45 * ny
            end
            w.Canvas:SetAttribute("Yaw", math.deg(yaw))
            w.Canvas:SetAttribute("Pitch", math.deg(pitch))
            if Set.Render ~= "3D" then yaw, pitch = 0, 0 end -- flat mode: glass stays flat too
            if Set.Render == "3D" or Set.Blur then
                local ray = cam:ViewportPointToRay(cx, cy, 0)
                local center = cf.Position + ray.Direction * (DEPTH / ray.Direction:Dot(look))
                local plateCF = CFrame.fromMatrix(center, cf.RightVector, cf.UpVector) * CFrame.Angles(pitch, yaw, 0)
                if Set.Render == "3D" then
                    w.Plate.Size = Vector3.new(w.W * s, w.H * s, 0.001)
                    w.Plate.CFrame = plateCF
                    local pps = 1 / s
                    if math.abs(w.Surface.PixelsPerStud - pps) > 0.5 then w.Surface.PixelsPerStud = pps end
                end
                if Set.Blur and w.Blur ~= false then
                    w.Glass.Transparency = 0.98
                    w.Glass.Size = Vector3.new(math.max(0.001, (w.W - 6) * s), math.max(0.001, (w.H - 6) * s), 0.001)
                    w.Glass.CFrame = plateCF * CFrame.new(0, 0, -0.002)
                else
                    w.Glass.Transparency = 1
                end
            end
        end
        w.Surface.Enabled = show and Set.Render == "3D"
        w.Flat.Visible = show and Set.Render ~= "3D"
        if not show or not Set.Blur then w.Glass.Transparency = 1 end
        w.Hit.Visible = show and HUD.EditMode == true
    end
end

------------------------------------------------------------------------ WIDGETS
local Defs = {}

-- 1. watermark: logo, title, fps / ping / clock segments
Defs.Watermark = function(w)
    local root = w.Canvas
    local bg = New("Frame", { Name = "Bg", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(13, 11, 16), Parent = root })
    Corner(bg, 13)
    New("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.92, Parent = bg })
    w.Bg = bg
    local logo = New("Frame", { Position = UDim2.fromOffset(7, 7), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = Set.Accent, BackgroundTransparency = 0.8, Parent = root })
    Corner(logo, 10)
    local li = Icon(logo, "logo", 18, Set.Accent, true, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
    OnTheme(function() logo.BackgroundColor3 = Set.Accent; TintIcon(li, Set.Accent) end)
    w.Title = Text(root, Set.Title, 13, nil, W.Bold, { Position = UDim2.fromOffset(50, 8), Size = UDim2.fromOffset(200, 16) })
    w.Sub = Text(root, Set.Subtitle, 10, Color3.fromRGB(140, 137, 150), W.Medium, { Position = UDim2.fromOffset(50, 25), Size = UDim2.fromOffset(200, 14) })
    w.Sub:SetAttribute("Label", true)
    w.Segs = {}
    local function seg(icon, unit)
        local f = New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(100, 48), Parent = root })
        local div = New("Frame", { Position = UDim2.fromOffset(0, 14), Size = UDim2.fromOffset(1, 20), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.9, BorderSizePixel = 0, Parent = f })
        local tile = New("Frame", { Position = UDim2.fromOffset(12, 10), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Set.Accent, BackgroundTransparency = 0.85, Parent = f })
        Corner(tile, 8)
        local ic = Icon(tile, icon, 14, Set.Accent, true, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
        OnTheme(function() tile.BackgroundColor3 = Set.Accent; TintIcon(ic, Set.Accent) end)
        local v = Text(f, "", 13, nil, W.Bold, { Position = UDim2.fromOffset(48, 0), Size = UDim2.fromOffset(60, 48) })
        v:SetAttribute("Value", true)
        local u = Text(f, unit, 9, Color3.fromRGB(140, 137, 150), W.Medium, { Position = UDim2.fromOffset(60, -3), Size = UDim2.fromOffset(30, 48) })
        u:SetAttribute("Label", true)
        local sObj = { F = f, V = v, U = u, Div = div, Unit = unit }
        table.insert(w.Segs, sObj)
        return sObj
    end
    w.Fps, w.Ping, w.Clock = seg("monitor", "fps"), seg("wifi", "ms"), seg("clock", "")
    local frames, acc, tick = 0, 0, 1
    function w:Layout()
        local x = 50 + math.max(Measure(self.Title.Text, 13, true).X, Set.Labels and Measure(self.Sub.Text, 10).X or 0) + 16
        for _, sg in ipairs(self.Segs) do
            local vw = Measure(sg.V.Text, 13, true).X
            local uw = (sg.Unit ~= "" and Set.Labels) and Measure(sg.Unit, 9).X + 3 or 0
            sg.F.Position = UDim2.fromOffset(x, 0)
            sg.V.Size = UDim2.fromOffset(vw + 2, 48)
            sg.U.Position = UDim2.fromOffset(48 + vw + 3, 1)
            local width = 48 + vw + uw + 14
            sg.F.Size = UDim2.fromOffset(width, 48)
            x = x + width
        end
        self:Resize(math.floor(x + 2), 48)
    end
    function w:Update(dt)
        frames, acc, tick = frames + 1, acc + dt, tick + dt
        if tick < 0.5 then return end
        self.Fps.V.Text = tostring(math.floor(frames / acc + 0.5))
        frames, acc, tick = 0, 0, 0
        local ping = 0
        pcall(function() ping = math.floor(LocalPlayer:GetNetworkPing() * 1000 + 0.5) end)
        if ping == 0 then pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5) end) end
        self.Ping.V.Text = tostring(ping)
        self.Clock.V.Text = os.date("%H:%M")
        self.Title.Text, self.Sub.Text = Set.Title, Set.Subtitle
        self:Layout()
    end
    w.Fps.V.Text, w.Ping.V.Text, w.Clock.V.Text = "60", "0", os.date("%H:%M")
    w:Layout()
end

-- 2. active modules list: separate pills, slide in / out
Defs.Modules = function(w)
    w.Rows, w.Items = {}, {}
    w.Blur = true
    function w:Layout()
        local y, maxW = 0, 0
        for _, r in ipairs(self.Rows) do
            local tw = Set.Labels and Measure(r.Name, 12).X or 0
            local cw = (r.Key and Set.Values) and (Measure(r.Key, 10, true).X + 12) or 0
            local width = 10 + (Set.Icons and 21 or 0) + tw + (cw > 0 and cw + 10 or 0) + 12
            r.W = width
            maxW = math.max(maxW, width)
        end
        for _, r in ipairs(self.Rows) do
            local x = (self.Dock == "Right") and (maxW - r.W) or 0
            r.TargetY = y
            if r.New then r.F.Position = UDim2.fromOffset(x, y); r.F.Size = UDim2.fromOffset(r.W, 26)
            else Tween(r.F, 0.35, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(r.W, 26) }) end
            r.New = false
            y = y + 30
        end
        self:Resize(math.max(60, math.floor(maxW)), math.max(26, y - 4))
    end
    function w:Add(name, icon, key)
        if self.Items[name] then return end
        local f = New("CanvasGroup", { Name = name, BackgroundColor3 = Color3.fromRGB(13, 11, 16), BackgroundTransparency = 1 - Set.BackgroundOpacity, GroupTransparency = 1, Parent = self.Canvas })
        Corner(f, 8)
        New("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.92, Parent = f })
        local ic = Icon(f, icon or "dot", 13, Set.Accent, true, { Position = UDim2.fromOffset(10, 6.5) })
        OnTheme(function() TintIcon(ic, Set.Accent) end)
        local t = Text(f, name, 12, nil, W.Medium, { Position = UDim2.fromOffset(Set.Icons and 31 or 10, 0), Size = UDim2.new(1, -40, 1, 0) })
        t:SetAttribute("Label", true)
        local r = { F = f, Name = name, Key = key, New = true, Label = t }
        if key then
            local chip = New("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -7, 0.5, 0), Size = UDim2.fromOffset(Measure(key, 10, true).X + 12, 16),
                BackgroundColor3 = Set.Accent, BackgroundTransparency = 0.72, Parent = f })
            Corner(chip, 5)
            chip:SetAttribute("Value", true)
            local kt = Text(chip, key, 10, Lighter(Set.Accent, 0.45), W.Bold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
            OnTheme(function() chip.BackgroundColor3 = Set.Accent; kt.TextColor3 = Lighter(Set.Accent, 0.45) end)
        end
        self.Items[name] = r
        table.insert(self.Rows, r)
        self:Layout()
        local target = f.Position
        f.Position = UDim2.fromOffset(target.X.Offset + (self.Dock == "Right" and 24 or -24), target.Y.Offset)
        Tween(f, 0.45, { Position = target, GroupTransparency = 0 })
    end
    function w:Remove(name)
        local r = self.Items[name]
        if not r then return end
        self.Items[name] = nil
        Tween(r.F, 0.25, { GroupTransparency = 1, Position = UDim2.fromOffset(r.F.Position.X.Offset + (self.Dock == "Right" and 24 or -24), r.F.Position.Y.Offset) })
        task.delay(0.26, function()
            table.remove(self.Rows, table.find(self.Rows, r))
            r.F:Destroy()
            self:Layout()
        end)
    end
    function w:Style() for _, r in ipairs(self.Rows) do r.F.BackgroundTransparency = 1 - Set.BackgroundOpacity end; self:Layout() end
    w:Layout()
end

-- generic list panel used by Keybinds / Effects / Spectators / Cooldowns
local function ListPanel(w, title, icon, width, emptyIcon, emptyText)
    Panel(w, title, icon, width)
    w.Rows, w.Items = {}, {}
    w.Empty = New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), Parent = w.Canvas })
    local ei = Icon(w.Empty, emptyIcon, 12, Set.Accent, false, { Position = UDim2.fromOffset(12, 9) })
    OnTheme(function() TintIcon(ei, Set.Accent) end)
    Text(w.Empty, emptyText, 11, Color3.fromRGB(205, 202, 212), W.Medium, { Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -40, 1, 0) })
    function w:Layout()
        local y = self:HeaderH()
        self.Empty.Visible = #self.Rows == 0
        if #self.Rows == 0 then
            self.Empty.Position = UDim2.fromOffset(0, y + 2)
            y = y + 34
        end
        for _, r in ipairs(self.Rows) do
            if r.New then r.F.Position = UDim2.fromOffset(0, y) else Tween(r.F, 0.3, { Position = UDim2.fromOffset(0, y) }) end
            r.New = false
            y = y + (r.H or 26)
        end
        self:Resize(width, y + 8)
    end
    function w:_Row(name, h)
        local f = New("CanvasGroup", { Name = name, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, h or 26), GroupTransparency = 1, Parent = self.Canvas })
        local r = { F = f, Name = name, H = h or 26, New = true }
        self.Items[name] = r
        table.insert(self.Rows, r)
        self:Layout()
        Tween(f, 0.4, { GroupTransparency = 0 })
        return r
    end
    function w:Remove(name)
        local r = self.Items[name]
        if not r then return end
        self.Items[name] = nil
        Tween(r.F, 0.2, { GroupTransparency = 1 })
        task.delay(0.21, function()
            table.remove(self.Rows, table.find(self.Rows, r))
            r.F:Destroy()
            self:Layout()
        end)
    end
    function w:Clear() for name in pairs(self.Items) do self:Remove(name) end end
end

-- 3. keybinds
Defs.Keybinds = function(w)
    ListPanel(w, "Keybinds", "keyboard", 176, "keyboard", "No active binds")
    function w:Add(name, icon, key)
        if self.Items[name] then return end
        local r = self:_Row(name)
        local ic = Icon(r.F, icon or "dot", 12, Set.Accent, true, { Position = UDim2.fromOffset(12, 7) })
        OnTheme(function() TintIcon(ic, Set.Accent) end)
        Text(r.F, name, 11, nil, W.Medium, { Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -90, 1, 0) }):SetAttribute("Label", true)
        if key then
            local chip = New("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(Measure(key, 10, true).X + 12, 16),
                BackgroundColor3 = Set.Accent, BackgroundTransparency = 0.72, Parent = r.F })
            Corner(chip, 5)
            chip:SetAttribute("Value", true)
            local kt = Text(chip, key, 10, Lighter(Set.Accent, 0.45), W.Bold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
            OnTheme(function() chip.BackgroundColor3 = Set.Accent; kt.TextColor3 = Lighter(Set.Accent, 0.45) end)
        end
    end
    w:Layout()
end

-- 4. effects (timed buffs)
Defs.Effects = function(w)
    ListPanel(w, "Effects", "flask", 176, "flask", "No active effects")
    function w:Add(name, icon, duration, color)
        self:Remove(name)
        task.delay(self.Items[name] and 0.22 or 0, function()
            local r = self:_Row(name, 30)
            r.Ends, r.Dur = os.clock() + (duration or 10), duration or 10
            local c = color or Set.Accent
            Icon(r.F, icon or "flask", 12, c, true, { Position = UDim2.fromOffset(12, 6) })
            Text(r.F, name, 11, nil, W.Medium, { Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -90, 0, 24) }):SetAttribute("Label", true)
            r.T = Text(r.F, "", 10, Lighter(Set.Accent, 0.3), W.Bold, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.fromOffset(50, 24), TextXAlignment = Enum.TextXAlignment.Right })
            r.T:SetAttribute("Value", true)
            local track = New("Frame", { Position = UDim2.fromOffset(32, 24), Size = UDim2.new(1, -44, 0, 2), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.9, BorderSizePixel = 0, Parent = r.F })
            r.Bar = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = c, BorderSizePixel = 0, Parent = track })
        end)
    end
    function w:Update()
        local now = os.clock()
        for name, r in pairs(self.Items) do
            if r.Ends then
                local left = r.Ends - now
                if left <= 0 then self:Remove(name) else
                    r.T.Text = string.format("%.0fs", left)
                    r.Bar.Size = UDim2.fromScale(math.clamp(left / r.Dur, 0, 1), 1)
                end
            end
        end
    end
    w:Layout()
end

-- 5. spectators
Defs.Spectators = function(w)
    ListPanel(w, "Spectators", "eye", 170, "eye", "Nobody is watching")
    function w:Add(name, since)
        if self.Items[name] then return end
        local r = self:_Row(name)
        r.Since = since or os.clock()
        local ic = Icon(r.F, "user", 12, Set.Accent, true, { Position = UDim2.fromOffset(12, 7) })
        OnTheme(function() TintIcon(ic, Set.Accent) end)
        Text(r.F, name, 11, nil, W.Medium, { Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -90, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd }):SetAttribute("Label", true)
        r.T = Text(r.F, "0:00", 10, Lighter(Set.Accent, 0.3), W.Bold, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.fromOffset(50, 26), TextXAlignment = Enum.TextXAlignment.Right })
        r.T:SetAttribute("Value", true)
        OnTheme(function() r.T.TextColor3 = Lighter(Set.Accent, 0.3) end)
    end
    function w:Update()
        for _, r in pairs(self.Items) do if r.T then r.T.Text = fmtTime(os.clock() - r.Since) end end
    end
    w:Layout()
end

-- 6. cooldowns (grenades, abilities...)
Defs.Cooldowns = function(w)
    ListPanel(w, "Cooldowns", "clockback", 222, "clockback", "Nothing on cooldown")
    function w:Add(name, icon, color, duration)
        if self.Items[name] then return end
        local r = self:_Row(name, 28)
        r.Dur, r.Ends = duration or 5, 0
        Icon(r.F, icon or "dot", 12, color or Set.Accent, true, { Position = UDim2.fromOffset(12, 8) })
        Text(r.F, name, 11, nil, W.Medium, { Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -140, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd }):SetAttribute("Label", true)
        r.T = Text(r.F, "Ready", 10, Lighter(Set.Accent, 0.3), W.Bold, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -60, 0, 0), Size = UDim2.fromOffset(46, 28), TextXAlignment = Enum.TextXAlignment.Right })
        r.T:SetAttribute("Value", true)
        local track = New("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(40, 3), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.88, Parent = r.F })
        Corner(track, 2)
        r.Bar = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Set.Accent, Parent = track })
        Corner(r.Bar, 2)
        OnTheme(function() r.Bar.BackgroundColor3 = Set.Accent; if r.Ready ~= false then r.T.TextColor3 = Lighter(Set.Accent, 0.3) end end)
    end
    function w:Trigger(name, duration)
        local r = self.Items[name]
        if not r then return end
        r.Dur = duration or r.Dur
        r.Ends = os.clock() + r.Dur
    end
    function w:Update()
        local now = os.clock()
        for _, r in pairs(self.Items) do
            if r.T then
                local left = r.Ends - now
                if left > 0 then
                    r.Ready = false
                    r.T.Text = string.format("%.1fs", left)
                    r.T.TextColor3 = Color3.fromRGB(235, 233, 240)
                    r.Bar.Size = UDim2.fromScale(1 - left / r.Dur, 1)
                elseif r.Ready == false then
                    r.Ready = true
                    r.T.Text = "Ready"
                    r.T.TextColor3 = Lighter(Set.Accent, 0.3)
                    r.Bar.Size = UDim2.fromScale(1, 1)
                end
            end
        end
    end
    w:Layout()
end

-- 7. player card: weapon, health, ammo, K / D / A
Defs.Player = function(w)
    Panel(w, nil, nil, 250)
    local root = w.Canvas
    local glow = New("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(62, 34), Size = UDim2.fromOffset(150, 90),
        Image = getAsset("glow.png"), ImageColor3 = Set.Accent, ImageTransparency = 0.72, Parent = root })
    w.Weapon = New("ImageLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 14), Size = UDim2.fromOffset(100, 40), ScaleType = Enum.ScaleType.Fit,
        Image = getAsset("weapon.png"), ImageColor3 = Set.Accent, Parent = root })
    w.Name_ = Text(root, LocalPlayer and LocalPlayer.DisplayName or "Player", 12, nil, W.Bold, { Position = UDim2.fromOffset(122, 12), Size = UDim2.fromOffset(56, 16), TextTruncate = Enum.TextTruncate.AtEnd })
    local heart = Icon(root, "heart", 11, Set.Accent, true, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 15) })
    w.HP = Text(root, "100 / 100", 11, Lighter(Set.Accent, 0.3), W.Bold, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 12), Size = UDim2.fromOffset(62, 16), TextXAlignment = Enum.TextXAlignment.Right })
    w.HP:SetAttribute("Value", true)
    local track = New("Frame", { Position = UDim2.fromOffset(122, 33), Size = UDim2.new(1, -134, 0, 3), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.9, Parent = root })
    Corner(track, 2)
    w.Bar = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Set.Accent, Parent = track })
    Corner(w.Bar, 2)
    w.Gun = Text(root, "Unarmed", 10, Color3.fromRGB(150, 147, 160), W.Medium, { Position = UDim2.fromOffset(122, 40), Size = UDim2.new(1, -134, 0, 14), TextTruncate = Enum.TextTruncate.AtEnd })
    w.Gun:SetAttribute("Dim", true)
    w.Stats = {}
    for i, def in ipairs({ { "kill", "Kills" }, { "skull", "Deaths" }, { "users", "Assists" } }) do
        local cx = 250 * (i * 2 - 1) / 6
        local ic = Icon(root, def[1], 12, Set.Accent, true, { Position = UDim2.fromOffset(cx - 16, 68) })
        local v = Text(root, "0", 12, nil, W.Bold, { Position = UDim2.fromOffset(cx + 1, 66), Size = UDim2.fromOffset(30, 16) })
        v:SetAttribute("Value", true)
        local l = Text(root, def[2], 9, Color3.fromRGB(140, 137, 150), W.Medium, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(cx, 88), Size = UDim2.fromOffset(60, 12), TextXAlignment = Enum.TextXAlignment.Center })
        l:SetAttribute("Label", true)
        w.Stats[def[2]] = v
        OnTheme(function() TintIcon(ic, Set.Accent) end)
    end
    OnTheme(function()
        glow.ImageColor3 = Set.Accent; w.Weapon.ImageColor3 = w.CustomWeapon and Color3.new(1, 1, 1) or Set.Accent
        w.Bar.BackgroundColor3 = Set.Accent; w.HP.TextColor3 = Lighter(Set.Accent, 0.3); TintIcon(heart, Set.Accent)
    end)
    w.Override = {}
    local function stat(ls, names)
        if not ls then return nil end
        for _, n in ipairs(names) do local v = ls:FindFirstChild(n); if v and v.Value ~= nil then return v.Value end end
    end
    local t = 0
    function w:Update(dt)
        t = t + dt
        if t < 0.15 then return end
        t = 0
        local o = self.Override
        local char = LocalPlayer and LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local hp, maxHp = o.Health or (hum and hum.Health) or 0, o.MaxHealth or (hum and hum.MaxHealth) or 100
        self.HP.Text = string.format("%d / %d", math.floor(hp + 0.5), math.floor(maxHp + 0.5))
        Tween(self.Bar, 0.3, { Size = UDim2.fromScale(math.clamp(hp / math.max(1, maxHp), 0, 1), 1) })
        local tool = char and char:FindFirstChildOfClass("Tool")
        local gun = o.Weapon or (tool and tool.Name) or "Unarmed"
        local ammo = o.Ammo
        if not ammo and tool then
            local a = tool:GetAttribute("Ammo") or (tool:FindFirstChild("Ammo") and tool.Ammo.Value)
            local m = tool:GetAttribute("MaxAmmo") or tool:GetAttribute("Reserve") or (tool:FindFirstChild("MaxAmmo") and tool.MaxAmmo.Value)
            if a then ammo = tostring(a) .. (m and (" / " .. tostring(m)) or "") end
        end
        self.Gun.Text = gun .. (ammo and ("   " .. ammo) or "")
        local tex = tool and tool.TextureId ~= "" and tool.TextureId
        if tex and tex ~= self.Tex then self.Tex = tex; self.Weapon.Image = tex; self.CustomWeapon = true; self.Weapon.ImageColor3 = Color3.new(1, 1, 1)
        elseif not tex and self.Tex then self.Tex = nil; self.Weapon.Image = getAsset("weapon.png"); self.CustomWeapon = false; self.Weapon.ImageColor3 = Set.Accent end
        local ls = LocalPlayer and LocalPlayer:FindFirstChild("leaderstats")
        self.Stats.Kills.Text = tostring(o.Kills or stat(ls, { "Kills", "KOs", "Eliminations", "Kill" }) or 0)
        self.Stats.Deaths.Text = tostring(o.Deaths or stat(ls, { "Deaths", "Wipeouts", "Death" }) or 0)
        self.Stats.Assists.Text = tostring(o.Assists or stat(ls, { "Assists", "Assist" }) or 0)
        self.Name_.Text = o.Name or (LocalPlayer and LocalPlayer.DisplayName) or "Player"
    end
    w:Resize(250, 108)
end

-- 8. radar: real map outline of nearby buildings, grid, rings, compass, player dots
Defs.Radar = function(w)
    local size = Set.RadarSize
    Panel(w, nil, nil, size)
    w.Bg.Parent = nil
    local clip = New("CanvasGroup", { Name = "Clip", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(13, 11, 16), Parent = w.Canvas })
    Corner(clip, 20)
    New("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.92, Parent = clip })
    w.Bg = clip
    local world = New("Frame", { Name = "World", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size, size), Parent = clip })
    w.World = world
    -- grid
    w.Grid = New("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size * 2, size * 2), Parent = clip })
    for i = -8, 8 do
        New("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, i * 18, 0, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.955, BorderSizePixel = 0, Parent = w.Grid })
        New("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, i * 18), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.955, BorderSizePixel = 0, Parent = w.Grid })
    end
    -- rings
    w.Rings = {}
    for i = 1, 2 do
        local r = New("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size * i / 3, size * i / 3), Parent = clip })
        Corner(r, 999)
        New("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.9, Parent = r })
        w.Rings[i] = r
    end
    w.MapLayer = New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = world })
    w.Dots = New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = clip })
    -- compass
    w.Compass = {}
    for _, d in ipairs({ { "N", 0 }, { "E", 90 }, { "S", 180 }, { "W", 270 } }) do
        local l = Text(clip, d[1], 9, d[1] == "N" and Set.Accent or Color3.fromRGB(150, 147, 160), W.Bold, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12), TextXAlignment = Enum.TextXAlignment.Center })
        l:SetAttribute("Dim", true)
        w.Compass[d[1]] = { L = l, A = d[2] }
    end
    OnTheme(function() w.Compass.N.L.TextColor3 = Set.Accent end)
    -- local player arrow
    local me = Icon(clip, "arrow", 12, Set.Accent, true, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
    w.Me = me
    OnTheme(function() TintIcon(me, Set.Accent) end)
    w.Pool, w.Outlines, w.DotPool = {}, {}, {}
    local refresh = 0
    local function scan(root)
        local list = {}
        local params = OverlapParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        local ex = { workspace.CurrentCamera }
        for _, p in ipairs(Players:GetPlayers()) do if p.Character then ex[#ex + 1] = p.Character end end
        params.FilterDescendantsInstances = ex
        local ok, parts = pcall(function() return workspace:GetPartBoundsInRadius(root.Position, Set.RadarRange * 1.3, params) end)
        if not ok then return list end
        for _, p in ipairs(parts) do
            local sz = p.Size
            local area = sz.X * sz.Z
            if p.Transparency < 0.9 and area >= 6 and math.max(sz.X, sz.Z) < Set.RadarRange * 2.5 and sz.Y > 1.5 then
                list[#list + 1] = { p = p, a = area }
            end
        end
        table.sort(list, function(a, b) return a.a > b.a end)
        while #list > 140 do table.remove(list) end
        return list
    end
    function w:Update(dt)
        local cam = workspace.CurrentCamera
        local char = LocalPlayer and LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not (cam and root) then return end
        local scale = (size / 2) / Set.RadarRange
        local look = cam.CFrame.LookVector
        local camYaw = math.atan2(-look.X, -look.Z) -- 0 = facing north (-Z)
        local rot = Set.RadarRotate and camYaw or 0
        local cr, sr = math.cos(rot), math.sin(rot)
        local function project(pos)
            local d = pos - root.Position
            local x, z = d.X * scale, d.Z * scale
            return x * cr - z * sr, x * sr + z * cr
        end
        -- grid / rings / compass
        self.Grid.Visible, self.Rings[1].Visible, self.Rings[2].Visible = Set.RadarGrid, Set.RadarRings, Set.RadarRings
        self.Grid.Rotation = math.deg(rot)
        for _, c in pairs(self.Compass) do
            c.L.Visible = Set.RadarCompass
            local a = math.rad(c.A) + rot
            c.L.Position = UDim2.new(0.5, math.sin(a) * (size / 2 - 12), 0.5, -math.cos(a) * (size / 2 - 12))
        end
        self.Me.Rotation = Set.RadarRotate and 0 or -math.deg(camYaw)
        -- map outlines (part footprints)
        refresh = refresh - dt
        if refresh <= 0 then refresh = 0.5; self.Outlines = Set.RadarMap and scan(root) or {} end
        for i, o in ipairs(self.Outlines) do
            local f = self.Pool[i]
            if not f then
                f = New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.97, Parent = self.MapLayer })
                New("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.7, Thickness = 1, Parent = f })
                self.Pool[i] = f
            end
            local p = o.p
            if p.Parent then
                local x, y = project(p.Position)
                local _, yaw = p.CFrame:ToOrientation()
                f.Visible = true
                f.Position = UDim2.new(0.5, x, 0.5, y)
                f.Size = UDim2.fromOffset(math.max(2, p.Size.X * scale), math.max(2, p.Size.Z * scale))
                f.Rotation = -math.deg(yaw) + math.deg(rot)
            else f.Visible = false end
        end
        for i = #self.Outlines + 1, #self.Pool do self.Pool[i].Visible = false end
        -- players
        local n = 0
        local myTeam = LocalPlayer.Team
        for _, pl in ipairs(Players:GetPlayers()) do
            local hrp = pl ~= LocalPlayer and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                local x, y = project(hrp.Position)
                if x * x + y * y < (size / 2 - 6) ^ 2 then
                    n = n + 1
                    local d = self.DotPool[n]
                    if not d then
                        d = New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6), Parent = self.Dots })
                        Corner(d, 3)
                        New("ImageLabel", { Name = "Glow", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(22, 22),
                            Image = getAsset("glow.png"), ImageTransparency = 0.35, Parent = d })
                        self.DotPool[n] = d
                    end
                    local team = myTeam ~= nil and pl.Team == myTeam
                    local c = team and Set.TeamColor or Lighter(Set.Accent, 0.25)
                    d.Visible = true
                    d.BackgroundColor3 = Lighter(c, 0.4)
                    d.Glow.ImageColor3 = c
                    d.Position = UDim2.new(0.5, x, 0.5, y)
                end
            end
        end
        for i = n + 1, #self.DotPool do self.DotPool[i].Visible = false end
    end
    w:Resize(size, size)
end

------------------------------------------------------------------------ public API
function HUD:Widget(name)
    return self.Widgets[name]
end

local DEFAULT = {
    { "Modules", "Left" }, { "Effects", "Left" }, { "Keybinds", "Left" }, { "Player", "Left" },
    { "Watermark", "Right" }, { "Cooldowns", "Right" }, { "Spectators", "Right" }, { "Radar", "Right" },
}

function HUD:Start(o)
    if self.Started then return self end
    self.Started = true
    for k, v in pairs(o or {}) do Set[k] = v end
    Gui = New("ScreenGui", { Name = "ExoraHUD", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 50 })
    GuiParent(Gui)
    Overlay = New("Frame", { Name = "Edit", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 10, Parent = Gui })
    Folder = New("Folder", { Name = "ExoraHUD", Parent = workspace.CurrentCamera })
    DOF = New("DepthOfFieldEffect", { Name = "ExoraHUD_Blur", FarIntensity = 0, FocusDistance = 51.6, InFocusRadius = 50, NearIntensity = Set.BlurStrength, Enabled = Set.Blur, Parent = Lighting })
    self.Gui, self.Folder, self.DOF = Gui, Folder, DOF
    for _, d in ipairs(DEFAULT) do
        local w = setmetatable({ Name = d[1], Dock = d[2], Visible = true }, Widget)
        self.Widgets[d[1]] = w
        table.insert(self.Order, w)
        self:_MakeHost(w)
        Defs[d[1]](w)
        w:ApplyStyle()
    end
    self:_Reflow()
    self.Bind = "ExoraHUD_" .. tostring(math.random(1, 1e6))
    local function frame(dt)
        dt = dt or 1 / 60
        for _, w in ipairs(self.Order) do if w.Visible and w.Update then local ok, e = pcall(w.Update, w, dt); if not ok then warn("[HUD] " .. w.Name .. ": " .. tostring(e)) end end end
        self:_Place(dt)
    end
    local last = os.clock()
    local ok = pcall(function()
        RunService:BindToRenderStep(self.Bind, ((Enum.RenderPriority.Camera.Value) or 200) + 1, function()
            local now = os.clock(); local dt = now - last; last = now
            frame(math.min(dt, 0.1))
        end)
    end)
    if not ok then self.Bind = nil; self.Conn = RunService.RenderStepped:Connect(function(dt) frame(math.min(dt, 0.1)) end) end
    self.KeyConn = UserInputService.InputBegan:Connect(function(i, gp)
        if not gp and i.KeyCode == Set.EditKey then self:SetEditMode(not self.EditMode) end
    end)
    print("[Exora HUD] loaded v" .. self.Version .. "  ·  " .. Set.EditKey.Name .. " = edit layout")
    return self
end

function HUD:SetEditMode(v)
    self.EditMode = v
    for _, w in ipairs(self.Order) do w.Hit.Visible = (v == true) and (w.Visible == true) end
end

-- HUD:Set("Accent", Color3) / ("BlurStrength", 0..1) / ("Perspective", bool) / ("Render", "2D") ...
function HUD:Set(key, value)
    Set[key] = value
    if key == "Accent" then for _, fn in ipairs(self._Hooks) do pcall(fn) end end
    if key == "Blur" then DOF.Enabled = value end
    if key == "BlurStrength" then DOF.NearIntensity = value end
    if key == "Render" then for _, w in ipairs(self.Order) do self:_Mount(w) end end
    for _, w in ipairs(self.Order) do w:ApplyStyle(); if w.Layout then w:Layout() end end
    self:_Reflow()
end

function HUD:Show(name, v) local w = self.Widgets[name]; if w then w:SetVisible(v ~= false) end end

-- shortcuts
function HUD:AddModule(name, icon, key) self.Widgets.Modules:Add(name, icon, key) end
function HUD:RemoveModule(name) self.Widgets.Modules:Remove(name) end
function HUD:AddKeybind(name, icon, key) self.Widgets.Keybinds:Add(name, icon, key) end
function HUD:RemoveKeybind(name) self.Widgets.Keybinds:Remove(name) end
function HUD:AddEffect(name, icon, seconds, color) self.Widgets.Effects:Add(name, icon, seconds, color) end
function HUD:AddSpectator(name, since) self.Widgets.Spectators:Add(name, since) end
function HUD:RemoveSpectator(name) self.Widgets.Spectators:Remove(name) end
function HUD:AddCooldown(name, icon, color, seconds) self.Widgets.Cooldowns:Add(name, icon, color, seconds) end
function HUD:TriggerCooldown(name, seconds) self.Widgets.Cooldowns:Trigger(name, seconds) end
function HUD:SetPlayer(t) for k, v in pairs(t) do self.Widgets.Player.Override[k] = v end end

function HUD:SaveLayout(file)
    if not writefile then return end
    local data = {}
    for i, w in ipairs(self.Order) do data[i] = { n = w.Name, d = w.Dock, v = w.Visible, x = w.Pos and w.Pos.X, y = w.Pos and w.Pos.Y } end
    writefile(file or "ExoraHUD/layout.json", HttpService:JSONEncode(data))
end
function HUD:LoadLayout(file)
    file = file or "ExoraHUD/layout.json"
    if not (isfile and isfile(file)) then return end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(file)) end)
    if not ok then return end
    local order = {}
    for _, e in ipairs(data) do
        local w = self.Widgets[e.n]
        if w then
            w.Dock, w.Visible = e.d, e.v ~= false
            if not w.Dock and e.x then w.Target = Vector2.new(e.x, e.y); w.Pos = w.Target end
            order[#order + 1] = w
        end
    end
    for _, w in ipairs(self.Order) do if not table.find(order, w) then order[#order + 1] = w end end
    self.Order = order
    self:_Reflow()
end

function HUD:Destroy()
    if self.Bind then pcall(function() RunService:UnbindFromRenderStep(self.Bind) end) end
    if self.Conn then self.Conn:Disconnect() end
    if self.KeyConn then self.KeyConn:Disconnect() end
    if Gui then Gui:Destroy() end
    if Folder then Folder:Destroy() end
    if DOF then DOF:Destroy() end
    self.Started = false
end

return HUD
