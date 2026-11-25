--[[
    URUS UI  ·  glass panels / wheel navigation / smooth animations
    ------------------------------------------------------------------
    local URUS = loadstring(game:HttpGet("https://raw.githubusercontent.com/n1xvare/URUS-UI/main/URUS.lua"))()
    local Window = URUS:CreateWindow({ AssetsURL = "https://raw.githubusercontent.com/n1xvare/URUS-UI/main/assets/" })

    Images / GIFs are downloaded once from GitHub (HttpGet -> writefile -> getcustomasset)
    and cached in the executor workspace folder  URUS/assets/v<version>/
]]

local URUS = {
    Version = "1.0.5",
    Flags = {},
    Options = {},
    Windows = {},
    History = {},
}

------------------------------------------------------------------------
-- services
------------------------------------------------------------------------
local cloneref = cloneref or function(x) return x end
local function Service(name) return cloneref(game:GetService(name)) end

local Players          = Service("Players")
local TweenService     = Service("TweenService")
local UserInputService = Service("UserInputService")
local RunService       = Service("RunService")
local TextService      = Service("TextService")
local HttpService      = Service("HttpService")
local Lighting         = Service("Lighting")
local CoreGui          = Service("CoreGui")
local LocalPlayer      = Players.LocalPlayer

------------------------------------------------------------------------
-- theme
------------------------------------------------------------------------
local rgb = Color3.fromRGB
local Theme = {
    Accent      = rgb(180, 110, 236),   -- toggles, sliders, chip icons
    AccentSoft  = rgb(170, 122, 206),   -- nav pill, tab pill, nav dash
    AccentLight = rgb(209, 166, 240),   -- checkbox fill
    ChipText    = rgb(186, 136, 234),
    OnAccent    = rgb(38, 20, 56),      -- icon on top of the nav pill / check mark
    Danger      = rgb(255, 110, 108),
    DangerText  = rgb(255, 128, 124),

    Window      = rgb(19, 19, 23),   WindowT = 0.3,   -- with acrylic
    WindowSolidT = 0.08,                               -- without acrylic
    Bar         = rgb(6, 6, 8),      BarT = 0.72,
    Card        = rgb(68, 68, 76),   CardT = 0.6,  CardHoverT = 0.52,
    Field       = rgb(6, 6, 8),      FieldT = 0.45,
    Track       = rgb(6, 6, 8),      TrackT = 0.3,
    Popup       = rgb(20, 20, 24),   PopupT = 0.03,

    Text        = rgb(238, 238, 242),
    SubText     = rgb(168, 169, 178),
    Muted       = rgb(128, 130, 138),
    NavIdle     = rgb(196, 196, 202),
    KnobOff     = rgb(176, 171, 168),
    White       = rgb(255, 255, 255),
    Black       = rgb(0, 0, 0),
}
URUS.Theme = Theme

local FontFamily = "rbxasset://fonts/families/GothamSSm.json"
local FW = Enum.FontWeight

------------------------------------------------------------------------
-- small helpers
------------------------------------------------------------------------
local function New(class, props, children)
    local o = Instance.new(class)
    local parent
    if props then
        for k, v in pairs(props) do
            if k == "Parent" then parent = v else o[k] = v end
        end
    end
    if children then for _, c in ipairs(children) do c.Parent = o end end
    if parent then o.Parent = parent end
    return o
end

local function Tween(o, t, props, style, dir, delay)
    local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out, 0, false, delay or 0), props)
    tw:Play()
    return tw
end

local function Corner(p, r)
    return New("UICorner", { CornerRadius = type(r) == "number" and UDim.new(0, r) or (r or UDim.new(0, 8)), Parent = p })
end

-- stroke that stays inside the parent (so CanvasGroups never clip it)
local function InnerStroke(p, radius, color, transparency)
    local f = New("Frame", {
        Name = "Border", BackgroundTransparency = 1,
        Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), Parent = p,
    })
    Corner(f, math.max(0, radius - 1))
    New("UIStroke", { Color = color or Theme.White, Transparency = transparency or 0.92, Thickness = 1, Parent = f })
    return f
end

local function MakeFont(weight) return Font.new(FontFamily, weight or FW.Regular) end

local function Label(parent, text, size, color, weight, props)
    local l = New("TextLabel", {
        BackgroundTransparency = 1,
        FontFace = MakeFont(weight),
        Text = text or "",
        TextSize = size or 12,
        TextColor3 = color or Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        Parent = parent,
    })
    if props then for k, v in pairs(props) do l[k] = v end end
    return l
end

local function Button(parent, props)
    local b = New("TextButton", {
        BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = parent,
    })
    if props then for k, v in pairs(props) do b[k] = v end end
    return b
end

local function MeasureText(text, size, width, bold)
    local ok, v = pcall(function()
        return TextService:GetTextSize(text, size, bold and Enum.Font.GothamMedium or Enum.Font.Gotham, Vector2.new(width or 10000, 10000))
    end)
    if ok and v then return v end
    return Vector2.new(#text * size * 0.55, size)
end

local function LineCount(text, size, width)
    if not text or text == "" then return 0 end
    local one = MeasureText("Ag", size).Y
    local h = MeasureText(text, size, width).Y
    return math.max(1, math.floor(h / math.max(one, 1) + 0.5))
end

local function SafeCall(fn, ...)
    if not fn then return end
    local args = table.pack and table.pack(...) or { n = select("#", ...), ... }
    task.spawn(function()
        local ok, err = pcall(fn, table.unpack(args, 1, args.n))
        if not ok then warn("[URUS] callback error: " .. tostring(err)) end
    end)
end

local function IsClick(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function IsMove(input)
    return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

local function Round(n, step)
    step = step or 1
    return math.floor(n / step + 0.5) * step
end

------------------------------------------------------------------------
-- assets  (GitHub -> workspace file -> getcustomasset)
------------------------------------------------------------------------
local Assets = {
    BaseURL = nil,          -- "https://raw.githubusercontent.com/n1xvare/URUS-UI/main/assets/"
    Folder = "URUS",
    Version = "1",
    Override = {},          -- ["icons.png"] = "rbxassetid://123"  (optional, if you upload to Roblox)
    Cache = {},
    Pending = {},
}
URUS.Assets = Assets

local fs = {
    writefile = writefile, isfile = isfile, isfolder = isfolder, makefolder = makefolder,
    getcustomasset = getcustomasset or getsynasset,
}

local function HttpGet(url)
    local ok, res = pcall(function() return game:HttpGet(url) end)
    if ok and type(res) == "string" then return res end
    local req = (syn and syn.request) or (http and http.request) or http_request or request
    if req then
        local ok2, r = pcall(req, { Url = url, Method = "GET" })
        if ok2 and r and r.Body then return r.Body end
    end
    return nil
end

function Assets.CanUse()
    return fs.writefile and fs.isfile and fs.isfolder and fs.makefolder and fs.getcustomasset and true or false
end

local function EnsureFolder(path)
    local acc = ""
    for part in string.gmatch(path, "[^/]+") do
        acc = acc == "" and part or (acc .. "/" .. part)
        if not fs.isfolder(acc) then fs.makefolder(acc) end
    end
end

function Assets.Get(path)
    if path == nil or path == "" then return "" end
    if type(path) == "number" or string.match(path, "^%d+$") then return "rbxassetid://" .. path end
    if string.find(path, "^rbx") then return path end
    if Assets.Override[path] then return Assets.Override[path] end
    local cached = Assets.Cache[path]
    if cached then return cached end
    if not Assets.CanUse() then Assets.Cache[path] = ""; return "" end

    local url = string.find(path, "^https?://") and path or (Assets.BaseURL and (Assets.BaseURL .. path))
    if not url then return "" end

    while Assets.Pending[path] do task.wait() end
    if Assets.Cache[path] then return Assets.Cache[path] end
    Assets.Pending[path] = true

    local name = string.gsub(string.gsub(path, "^https?://", ""), "[^%w%._/%-]", "_")
    local file = Assets.Folder .. "/assets/v" .. Assets.Version .. "/" .. name
    local ok = pcall(function()
        if not fs.isfile(file) then
            EnsureFolder(string.match(file, "^(.*)/[^/]+$"))
            local data = HttpGet(url)
            if not data or #data == 0 or (#data < 64 and string.find(data, "404")) then error("download failed: " .. url) end
            fs.writefile(file, data)
        end
    end)
    local id = ""
    if ok then
        local ok2, res = pcall(fs.getcustomasset, file)
        if ok2 and res then id = res end
    end
    Assets.Cache[path] = id
    Assets.Pending[path] = nil
    return id
end

function Assets.Preload(list, timeout)
    local left = #list
    for _, p in ipairs(list) do
        task.spawn(function() pcall(Assets.Get, p); left = left - 1 end)
    end
    local t0 = os.clock()
    while left > 0 and os.clock() - t0 < (timeout or 8) do task.wait() end
end

------------------------------------------------------------------------
-- icons (assets/icons.png, 48px cells)
------------------------------------------------------------------------
local ICON_CELL = 48
local IconMap = {["keyboard"]={0,0}, ["crosshair"]={1,0}, ["zap"]={2,0}, ["eye"]={3,0}, ["run"]={4,0}, ["folder"]={5,0}, ["gear"]={6,0}, ["bell"]={7,0}, ["help"]={0,1}, ["search"]={1,1}, ["filter"]={2,1}, ["warning"]={3,1}, ["trend"]={4,1}, ["range"]={5,1}, ["mouse"]={6,1}, ["grid"]={7,1}, ["priority"]={0,2}, ["clock"]={1,2}, ["cog"]={2,2}, ["headphones"]={3,2}, ["youtube"]={4,2}, ["discord"]={5,2}, ["tiktok"]={6,2}, ["chevron-down"]={7,2}, ["check"]={0,3}, ["plus"]={1,3}, ["x"]={2,3}, ["pipette"]={3,3}, ["user"]={4,3}, ["heart"]={5,3}, ["shield"]={6,3}, ["target"]={7,3}, ["layers"]={0,4}, ["star"]={1,4}, ["sliders"]={2,4}, ["minus"]={3,4}, ["home"]={4,4}, ["list"]={5,4}, ["sparkles"]={6,4}, ["palette"]={7,4}, ["refresh"]={0,5}, ["lock"]={1,5}, ["info"]={2,5}, ["bookmark"]={3,5}, ["image"]={4,5}, ["play"]={5,5}, ["chevron-right"]={6,5}, ["chevron-up"]={7,5}, ["dot"]={0,6}, ["scale"]={1,6}, ["ghost"]={2,6}, ["swords"]={3,6}}
URUS.Icons = IconMap

local function SetIcon(img, name)
    local cell = IconMap[name or "dot"]
    if cell then
        img.Image = Assets.Get("icons.png")
        img.ImageRectSize = Vector2.new(ICON_CELL, ICON_CELL)
        img.ImageRectOffset = Vector2.new(cell[1] * ICON_CELL, cell[2] * ICON_CELL)
    else -- custom image (asset path, url or roblox id)
        img.Image = Assets.Get(name)
        img.ImageRectSize = Vector2.new(0, 0)
        img.ImageRectOffset = Vector2.new(0, 0)
    end
end

local function Icon(parent, name, size, color, props)
    local img = New("ImageLabel", {
        Name = "Icon", BackgroundTransparency = 1,
        Size = UDim2.fromOffset(size, size), ImageColor3 = color or Theme.Text,
        ScaleType = Enum.ScaleType.Fit, Parent = parent,
    })
    if props then for k, v in pairs(props) do img[k] = v end end
    SetIcon(img, name)
    return img
end
URUS.SetIcon = SetIcon

------------------------------------------------------------------------
-- GIF engine (spritesheets)
------------------------------------------------------------------------
local Gifs = {}
local GifConn
local function EnsureGifLoop()
    if GifConn then return end
    GifConn = RunService.Heartbeat:Connect(function(dt)
        for img, g in pairs(Gifs) do
            if not img.Parent then
                Gifs[img] = nil
            elseif img.Visible then
                g.t = g.t + dt
                local f = math.floor(g.t * g.fps) % g.frames
                if f ~= g.i then
                    g.i = f
                    img.ImageRectOffset = Vector2.new((f % g.cols) * g.w, math.floor(f / g.cols) * g.h)
                end
            end
        end
    end)
end

--[[ URUS:PlayGif(imageLabel, {Image="gif/orb.png", Frames=30, Columns=6, FrameSize=128, FPS=30})
     FrameSize may be a number or Vector2. Returns a stop function. ]]
function URUS:PlayGif(img, o)
    local size = o.FrameSize or 128
    local w = typeof(size) == "Vector2" and size.X or size
    local h = typeof(size) == "Vector2" and size.Y or size
    img.Image = Assets.Get(o.Image)
    img.ImageRectSize = Vector2.new(w, h)
    img.ImageRectOffset = Vector2.new(0, 0)
    Gifs[img] = { t = 0, i = 0, fps = o.FPS or 24, frames = o.Frames or 1, cols = o.Columns or 1, w = w, h = h }
    EnsureGifLoop()
    return function() Gifs[img] = nil end
end

------------------------------------------------------------------------
-- acrylic blur (glass part + depth of field, same trick Fluent uses)
------------------------------------------------------------------------
local Acrylic = {}
Acrylic.__index = Acrylic

function Acrylic.new(frame, radius, scaleFn, ref)
    local self = setmetatable({ Frame = frame, Radius = radius, ScaleFn = scaleFn, Ref = ref, Enabled = true, Parts = {} }, Acrylic)
    local cam = workspace.CurrentCamera
    self.DOF = New("DepthOfFieldEffect", {
        Name = "URUS_Blur", FarIntensity = 0, FocusDistance = 51.6, InFocusRadius = 50, NearIntensity = 1, Parent = Lighting,
    })
    self.Folder = New("Folder", { Name = "URUS_Acrylic", Parent = cam })
    local function part(meshType)
        local p = Instance.new("Part")
        -- order matters: CanQuery can only be disabled after CanCollide
        p.Anchored = true
        p.CanCollide = false
        p.CanQuery = false
        p.CanTouch = false
        p.CastShadow = false
        p.Locked = true
        p.Material = Enum.Material.Glass
        p.Transparency = 0.98
        p.Color = Theme.Black
        p.Size = Vector3.new(1, 1, 1)
        p.Parent = self.Folder
        local m = New("SpecialMesh", { MeshType = meshType, Parent = p })
        table.insert(self.Parts, { p = p, m = m })
        return p, m
    end
    -- one flat glass plane right in front of the camera (same setup as Fluent's acrylic)
    self.Body, self.Mesh = part(Enum.MeshType.Brick)
    self.Body.Size = Vector3.new(1, 1, 0)
    self.Mesh.Offset = Vector3.new(0, 0, -0.000001)

    -- run right AFTER the camera has moved this frame, otherwise the glass lags one frame behind
    -- the camera and slides off the window
    self.BindName = "URUS_Acrylic_" .. tostring(math.random(1, 1e6))
    local prio = ((Enum.RenderPriority.Camera.Value) or 200) + 1
    local ok = pcall(function()
        RunService:BindToRenderStep(self.BindName, prio, function() self:Update() end)
    end)
    if not ok then
        self.BindName = nil
        self.Conn = RunService.RenderStepped:Connect(function() self:Update() end)
    end
    return self
end

function Acrylic:SetEnabled(v)
    self.Enabled = v
    self.DOF.Enabled = v and not self.Debug
    for _, x in ipairs(self.Parts) do x.p.Transparency = v and (self.Debug and 0.5 or 0.98) or 1 end
end

-- debug: paint the glass plane red so you can see exactly where the blur is placed
function Acrylic:SetDebug(v)
    self.Debug = v
    for _, x in ipairs(self.Parts) do
        x.p.Material = v and Enum.Material.SmoothPlastic or Enum.Material.Glass
        x.p.Color = v and Color3.fromRGB(255, 0, 0) or Theme.Black
    end
    self:SetEnabled(self.Enabled)
end

function Acrylic:Update()
    if not self.Enabled then return end
    local cam = workspace.CurrentCamera
    if not cam then return end
    if self.Folder.Parent ~= cam then self.Folder.Parent = cam end
    local pos, size = self.Frame.AbsolutePosition, self.Frame.AbsoluteSize
    if size.X < 4 or size.Y < 4 then return end
    -- AbsolutePosition is ALWAYS measured from below the Roblox top bar, even with IgnoreGuiInset = true
    -- (an element at the very top reads Y = -36 / -58). ScreenPointToRay uses exactly that space,
    -- so no manual inset maths here (ViewportPointToRay shifted the blur up by the top-bar height).
    local shrink = 3 -- keep the glass strictly inside the window edge (corners are rounded)
    pos = Vector2.new(pos.X + shrink, pos.Y + shrink)
    size = Vector2.new(size.X - shrink * 2, size.Y - shrink * 2)
    local dist = 0.001
    local function W(x, y)
        local ray = cam:ScreenPointToRay(x, y, 0)
        return ray.Origin + ray.Direction * dist
    end
    local tl, tr, br = W(pos.X, pos.Y), W(pos.X + size.X, pos.Y), W(pos.X + size.X, pos.Y + size.Y)
    local width, height = (tr - tl).Magnitude, (tr - br).Magnitude
    local center = (tl + br) / 2
    local cf = cam.CFrame
    self.Body.CFrame = CFrame.fromMatrix(center, cf.XVector, cf.YVector, cf.ZVector)
    self.Mesh.Scale = Vector3.new(width, height, 0)
end

function Acrylic:Destroy()
    if self.Conn then self.Conn:Disconnect() end
    if self.BindName then pcall(function() RunService:UnbindFromRenderStep(self.BindName) end) end
    self.Folder:Destroy()
    self.DOF:Destroy()
end

------------------------------------------------------------------------
-- layout constants (measured from the reference video, 820x552 window)
------------------------------------------------------------------------
local L = {
    W = 820, H = 552, Radius = 14,
    TopH = 44, FootH = 40,
    ContentX = 221, ContentY = 97, ContentW = 580, ScrollW = 588,
    CardGap = 12, CardVGap = 10, CardTopPad = 18, CardRadius = 10,
    NavCX = 108, NavCY = 228, NavSpacing = 65.6, NavK = 0.00115,
    NavPillW = 47, NavPillH = 33,
    ArcA = Vector2.new(178, 55), ArcB = Vector2.new(142, 228), ArcC = Vector2.new(205, 454),
    ElemPad = 20, ElemGap = 24,
}
URUS.Layout = L

------------------------------------------------------------------------
-- reusable widgets
------------------------------------------------------------------------
local function MakeToggle(parent, value, colorFn, onChange)
    local t = { Value = value }
    local track = New("Frame", {
        Name = "Toggle", AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(28, 16),
        BackgroundColor3 = value and colorFn() or Theme.Track, BackgroundTransparency = value and 0.08 or Theme.TrackT,
        Parent = parent,
    })
    Corner(track, 8)
    local knob = New("Frame", {
        AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(11, 11),
        Position = UDim2.new(0, value and 14.5 or 2.5, 0.5, 0),
        BackgroundColor3 = value and Theme.White or Theme.KnobOff, Parent = track,
    })
    Corner(knob, 6)
    local btn = Button(track, { Size = UDim2.new(1, 8, 1, 8), Position = UDim2.fromOffset(-4, -4) })
    t.Frame, t.Knob, t.Button = track, knob, btn

    function t:Set(v, silent)
        self.Value = v and true or false
        Tween(track, 0.25, { BackgroundColor3 = self.Value and colorFn() or Theme.Track, BackgroundTransparency = self.Value and 0.08 or Theme.TrackT })
        Tween(knob, 0.3, { Position = UDim2.new(0, self.Value and 14.5 or 2.5, 0.5, 0), BackgroundColor3 = self.Value and Theme.White or Theme.KnobOff })
        Tween(knob, 0.12, { Size = UDim2.fromOffset(13, 11) })
        task.delay(0.12, function() Tween(knob, 0.18, { Size = UDim2.fromOffset(11, 11) }) end)
        if not silent and onChange then onChange(self.Value) end
    end
    btn.MouseButton1Click:Connect(function() t:Set(not t.Value) end)
    return t
end

------------------------------------------------------------------------
-- Window / Page / Tab / Card classes
------------------------------------------------------------------------
local Window = {}; Window.__index = Window
local Page = {};   Page.__index = Page
local Tab = {};    Tab.__index = Tab
local Card = {};   Card.__index = Card

local function GuiParent(gui)
    local ok = pcall(function()
        if protectgui then protectgui(gui) elseif syn and syn.protect_gui then syn.protect_gui(gui) end
    end)
    local target = (gethui and gethui()) or CoreGui
    ok = pcall(function() gui.Parent = target end)
    if not ok or not gui.Parent then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
end

function URUS:CreateWindow(o)
    o = o or {}
    local self = setmetatable({}, Window)
    table.insert(URUS.Windows, self)
    URUS._Active = self

    self.Pages, self.Connections, self.Cards = {}, {}, {}
    self.ToggleKey = o.ToggleKey or Enum.KeyCode.RightShift
    self.Root = o.Title or "Features"
    self.Visible = true
    if o.AssetsURL then Assets.BaseURL = o.AssetsURL end
    if o.Folder then Assets.Folder = o.Folder end
    if o.AssetsVersion then Assets.Version = tostring(o.AssetsVersion) end
    if o.Theme then for k, v in pairs(o.Theme) do Theme[k] = v end end
    if o.Accent then Theme.Accent = o.Accent end

    Assets.Preload({ "icons.png", "stripes.png", "glow.png", "shadow.png", "checker.png", "arc.png" })

    local acrylicOn = o.Acrylic ~= false and not URUS.Headless

    -------------------------------------------------- root
    local gui = New("ScreenGui", {
        Name = "URUS_" .. string.sub(HttpService:GenerateGUID(false), 1, 8),
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ResetOnSpawn = false,
        IgnoreGuiInset = true, DisplayOrder = 9999,
    })
    GuiParent(gui)
    self.Gui = gui

    local holder = New("Frame", {
        Name = "Holder", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(L.W, L.H), BackgroundTransparency = 1, ZIndex = 1, Parent = gui,
    })
    self.Holder = holder
    self.UIScale = New("UIScale", { Parent = holder })
    self.BaseScale = o.Scale or 1
    self.AnimScale = New("NumberValue", { Value = 1 })
    local function applyScale() self.UIScale.Scale = self.BaseScale * self.AnimScale.Value end
    self.AnimScale.Changed:Connect(applyScale)
    applyScale()

    self.Shadow = New("ImageLabel", {
        Name = "Shadow", BackgroundTransparency = 1, Image = Assets.Get("shadow.png"),
        ImageColor3 = Theme.Black, ImageTransparency = 0.3,
        ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(64, 64, 96, 96),
        Position = UDim2.fromOffset(-40, -34), Size = UDim2.new(1, 80, 1, 80), Parent = holder,
    })

    local main = New("CanvasGroup", {
        Name = "Main", Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Theme.Window, BackgroundTransparency = acrylicOn and Theme.WindowT or Theme.WindowSolidT,
        Parent = holder,
    })
    Corner(main, L.Radius)
    self.Main = main

    if o.Background then -- optional photo / gif behind everything
        local bg = New("ImageLabel", {
            Name = "Background", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
            ScaleType = Enum.ScaleType.Crop, ImageTransparency = o.Background.Transparency or 0.85, Parent = main,
        })
        if o.Background.Gif then URUS:PlayGif(bg, o.Background) else bg.Image = Assets.Get(o.Background.Image) end
        self.BackgroundImage = bg
    end

    -------------------------------------------------- top bar
    local top = New("Frame", {
        Name = "Topbar", Size = UDim2.new(1, 0, 0, L.TopH), BackgroundColor3 = Theme.Bar,
        BackgroundTransparency = Theme.BarT, Active = true, Parent = main,
    })
    New("Frame", { Name = "Line", Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Theme.White, BackgroundTransparency = 0.95, BorderSizePixel = 0, Parent = top })
    self.Topbar = top

    local crumbRoot = Label(top, self.Root .. "  /", 13, Theme.SubText, FW.Regular, {
        Position = UDim2.fromOffset(25, 0), Size = UDim2.new(0, 200, 1, 0),
    })
    local rootW = MeasureText(self.Root .. "  /", 13).X
    self.Crumb = Label(top, "", 13, Theme.Text, FW.Medium, {
        Position = UDim2.fromOffset(25 + rootW + 8, 0), Size = UDim2.new(0, 260, 1, 0),
    })
    self.CrumbX = 25 + rootW + 8
    crumbRoot.Name = "CrumbRoot"

    local search = New("Frame", {
        Name = "Search", Position = UDim2.fromOffset(527, 8), Size = UDim2.fromOffset(204, 28),
        BackgroundColor3 = Theme.Field, BackgroundTransparency = 0.5, Parent = top,
    })
    Corner(search, 14)
    local searchStroke = InnerStroke(search, 14, Theme.White, 0.94)
    Icon(search, "search", 11, Theme.SubText, { Position = UDim2.fromOffset(11, 8.5) })
    local box = New("TextBox", {
        Name = "Input", BackgroundTransparency = 1, Position = UDim2.fromOffset(29, 0), Size = UDim2.new(1, -36, 1, 0),
        FontFace = MakeFont(FW.Regular), TextSize = 12, Text = "", PlaceholderText = o.SearchPlaceholder or "Search everything...",
        PlaceholderColor3 = rgb(176, 176, 182), TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false, Parent = search,
    })
    self.SearchBox = box
    box.Focused:Connect(function() Tween(searchStroke.UIStroke, 0.2, { Transparency = 0.75, Color = Theme.AccentSoft }) end)
    box.FocusLost:Connect(function() Tween(searchStroke.UIStroke, 0.2, { Transparency = 0.94, Color = Theme.White }) end)
    local searchToken = 0
    box:GetPropertyChangedSignal("Text"):Connect(function()
        searchToken = searchToken + 1
        local my = searchToken
        task.delay(0.18, function() if my == searchToken then self:Search(box.Text) end end)
    end)

    local function circleButton(x, iconName)
        local b = New("TextButton", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, 22), Size = UDim2.fromOffset(28, 28),
            BackgroundColor3 = Theme.Field, BackgroundTransparency = 0.5, Text = "", AutoButtonColor = false, Parent = top,
        })
        Corner(b, 14)
        local ic = Icon(b, iconName, 12, rgb(186, 186, 192), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
        b.MouseEnter:Connect(function() Tween(b, 0.2, { BackgroundTransparency = 0.3 }); Tween(ic, 0.2, { ImageColor3 = Theme.White }) end)
        b.MouseLeave:Connect(function() Tween(b, 0.2, { BackgroundTransparency = 0.5 }); Tween(ic, 0.2, { ImageColor3 = rgb(186, 186, 192) }) end)
        return b, ic
    end
    self.BellButton = circleButton(754, "bell")
    self.HelpButton = circleButton(788, "help")
    self.BellDot = New("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(19, 8), Size = UDim2.fromOffset(6, 6),
        BackgroundColor3 = Theme.Accent, Visible = false, Parent = self.BellButton,
    })
    Corner(self.BellDot, 3)
    self.BellButton.MouseButton1Click:Connect(function() self:_ToggleBell() end)
    self.HelpButton.MouseButton1Click:Connect(function()
        URUS:Notify({ Title = "Help", Content = "Press " .. self.ToggleKey.Name .. " to hide / show the menu. Scroll over the left wheel to switch pages.", Icon = "help" })
    end)

    -------------------------------------------------- footer
    local foot = New("Frame", {
        Name = "Footer", Position = UDim2.new(0, 0, 1, -L.FootH), Size = UDim2.new(1, 0, 0, L.FootH),
        BackgroundColor3 = Theme.Bar, BackgroundTransparency = Theme.BarT, Parent = main,
    })
    New("Frame", { Name = "Line", Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Theme.White,
        BackgroundTransparency = 0.95, BorderSizePixel = 0, Parent = foot })
    local links = o.Links or {
        { Icon = "headphones", Text = "Support" }, { Icon = "youtube", Text = "YouTube" },
        { Icon = "discord", Text = "Discord" }, { Icon = "tiktok", Text = "TikTok" },
    }
    local fx = 27
    for _, lk in ipairs(links) do
        local tw = MeasureText(lk.Text, 13).X
        local item = Button(foot, { Position = UDim2.fromOffset(fx, 0), Size = UDim2.new(0, tw + 20, 1, 0) })
        local ic = Icon(item, lk.Icon, 11, rgb(196, 196, 202), { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0) })
        local tx = Label(item, lk.Text, 13, rgb(196, 196, 202), FW.Regular, { Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -18, 1, 0) })
        item.MouseEnter:Connect(function() Tween(tx, 0.2, { TextColor3 = Theme.White }); Tween(ic, 0.2, { ImageColor3 = Theme.AccentLight }) end)
        item.MouseLeave:Connect(function() Tween(tx, 0.2, { TextColor3 = rgb(196, 196, 202) }); Tween(ic, 0.2, { ImageColor3 = rgb(196, 196, 202) }) end)
        item.MouseButton1Click:Connect(function()
            if lk.Url and setclipboard then pcall(setclipboard, lk.Url); URUS:Notify({ Title = lk.Text, Content = "Link copied to clipboard.", Icon = lk.Icon }) end
            SafeCall(lk.Callback)
        end)
        fx = fx + tw + 18 + 30
    end
    Label(foot, o.VersionText or "v1.0", 13, rgb(170, 170, 176), FW.Regular, {
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0, 80, 1, 0),
        TextXAlignment = Enum.TextXAlignment.Right,
    })

    -------------------------------------------------- wheel navigation
    self:_BuildArc()
    New("Frame", {
        Name = "NavDash", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(142, L.NavCY),
        Size = UDim2.fromOffset(16, 4), BackgroundColor3 = Theme.AccentSoft, Parent = main,
    }, { New("UICorner", { CornerRadius = UDim.new(0, 2) }) })
    self.NavLayer = New("Frame", { Name = "Nav", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = main })
    self.WheelRot = New("NumberValue", { Value = 0 })
    self.WheelRot.Changed:Connect(function() self:_UpdateWheel() end)
    local navZone = New("Frame", {
        Name = "NavZone", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, L.TopH),
        Size = UDim2.new(0, L.ContentX - 10, 1, -(L.TopH + L.FootH)), Parent = main,
    })
    local lastWheel = 0
    navZone.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseWheel and os.clock() - lastWheel > 0.22 and self.Current then
            lastWheel = os.clock()
            local n = #self.Pages
            local dir = input.Position.Z > 0 and -1 or 1
            self:SelectPage(self.Pages[((self.Current.Index - 1 + dir) % n) + 1])
        end
    end)

    -------------------------------------------------- header
    self.TitleLbl = Label(main, "", 21, Theme.Text, FW.Medium, {
        Name = "Title", Position = UDim2.fromOffset(L.ContentX, 55), Size = UDim2.fromOffset(330, 24),
    })
    self.SubLbl = Label(main, "", 12, Theme.SubText, FW.Regular, {
        Name = "Subtitle", Position = UDim2.fromOffset(L.ContentX, 81), Size = UDim2.fromOffset(330, 14),
    })
    self.TabBarHolder = New("Frame", {
        Name = "TabBars", BackgroundTransparency = 1, Position = UDim2.fromOffset(L.ContentX + 330, 64),
        Size = UDim2.fromOffset(L.ContentW - 330 - 1, 24), Parent = main,
    })

    -------------------------------------------------- content
    self.Content = New("Frame", {
        Name = "Content", BackgroundTransparency = 1, Position = UDim2.fromOffset(L.ContentX, L.ContentY),
        Size = UDim2.fromOffset(L.ScrollW, L.H - L.FootH - L.ContentY), ClipsDescendants = true, Parent = main,
    })
    self.Results = setmetatable({ Window = self, Cards = {}, IsResults = true }, Tab)
    self.Results.Scroller = self:_MakeScroller("Results")

    InnerStroke(main, L.Radius, Theme.White, 0.9)

    -------------------------------------------------- overlay (popups, notifications)
    self.Overlay = New("Frame", { Name = "Overlay", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 10, Parent = gui })
    self.Catcher = Button(self.Overlay, { Name = "Catcher", Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 1 })
    self.Catcher.MouseButton1Down:Connect(function() self:ClosePopups() end)
    self.Catcher.MouseButton2Down:Connect(function() self:ClosePopups() end)

    -------------------------------------------------- dragging
    local dragging, dragStart, startPos
    top.InputBegan:Connect(function(input)
        if IsClick(input) then
            dragging, dragStart, startPos = true, input.Position, holder.Position
            self:ClosePopups()
        end
    end)
    table.insert(self.Connections, UserInputService.InputChanged:Connect(function(input)
        if dragging and IsMove(input) then
            local d = input.Position - dragStart
            Tween(holder, 0.16, { Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y) })
        end
    end))
    table.insert(self.Connections, UserInputService.InputEnded:Connect(function(input)
        if IsClick(input) then dragging = false end
    end))

    -------------------------------------------------- toggle key + mobile button
    table.insert(self.Connections, UserInputService.InputBegan:Connect(function(input, gp)
        if not gp and input.KeyCode == self.ToggleKey then self:Toggle() end
    end))
    if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then self:_MobileButton() end

    -------------------------------------------------- acrylic
    if acrylicOn then
        local ok, acr = pcall(Acrylic.new, main, L.Radius, function() return self.UIScale.Scale end, self.Overlay)
        if ok then self.Acrylic = acr else main.BackgroundTransparency = Theme.WindowSolidT end
    end

    -------------------------------------------------- open animation
    main.GroupTransparency = 1
    self.Shadow.ImageTransparency = 1
    self.AnimScale.Value = 0.94
    task.defer(function()
        Tween(main, 0.45, { GroupTransparency = 0 })
        Tween(self.Shadow, 0.6, { ImageTransparency = 0.3 })
        Tween(self.AnimScale, 0.6, { Value = 1 }, Enum.EasingStyle.Back)
    end)

    -- auto-fit on small screens
    local cam = workspace.CurrentCamera
    if cam and not o.Scale then
        local vp = cam.ViewportSize
        local fit = math.min(1, (vp.X - 30) / L.W, (vp.Y - 30) / L.H)
        if fit > 0.2 then self.BaseScale = fit; applyScale() end
    end
    return self
end

------------------------------------------------------------------------
-- wheel / arc
------------------------------------------------------------------------
function Window:_BuildArc()
    local A, B, C = L.ArcA, L.ArcB, L.ArcC
    local d = 2 * (A.X * (B.Y - C.Y) + B.X * (C.Y - A.Y) + C.X * (A.Y - B.Y))
    local ux = ((A.X ^ 2 + A.Y ^ 2) * (B.Y - C.Y) + (B.X ^ 2 + B.Y ^ 2) * (C.Y - A.Y) + (C.X ^ 2 + C.Y ^ 2) * (A.Y - B.Y)) / d
    local uy = ((A.X ^ 2 + A.Y ^ 2) * (C.X - B.X) + (B.X ^ 2 + B.Y ^ 2) * (A.X - C.X) + (C.X ^ 2 + C.Y ^ 2) * (B.X - A.X)) / d
    local r = math.sqrt((A.X - ux) ^ 2 + (A.Y - uy) ^ 2)
    -- smooth pre-rendered arc (assets/arc.png, 2x density) – rotated frames look jagged in Roblox
    local img = Assets.Get("arc.png")
    if img ~= "" then
        New("ImageLabel", {
            Name = "Arc", BackgroundTransparency = 1, Image = img, ScaleType = Enum.ScaleType.Stretch,
            Position = UDim2.fromOffset(139, 52), Size = UDim2.fromOffset(106, 454), Parent = self.Main,
        })
        return
    end
    local arc = New("Frame", { Name = "Arc", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = self.Main })
    local y0, y1, N = L.TopH + 8, L.H - L.FootH - 6, 56
    local function pt(y)
        local dy = y - uy
        return Vector2.new(ux - math.sqrt(math.max(0, r * r - dy * dy)), y)
    end
    for i = 0, N - 1 do
        local p1, p2 = pt(y0 + (y1 - y0) * i / N), pt(y0 + (y1 - y0) * (i + 1) / N)
        local m, v = (p1 + p2) / 2, p2 - p1
        local t = math.abs(m.Y - L.NavCY) / 260
        New("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(m.X, m.Y),
            Size = UDim2.fromOffset(1, v.Magnitude + 0.6), Rotation = math.deg(math.atan2(v.Y, v.X)) - 90,
            BackgroundColor3 = Theme.White, BackgroundTransparency = math.min(1, 0.62 + 0.38 * t * t),
            BorderSizePixel = 0, Parent = arc,
        })
    end
end

function Window:_NavOffset(index)
    local n = #self.Pages
    local lo = math.floor((n - 1) / 2)
    return ((index - 1) - self.WheelRot.Value + lo + 0.5) % n - lo - 0.5
end

function Window:_UpdateWheel()
    for _, p in ipairs(self.Pages) do
        local o = self:_NavOffset(p.Index)
        local dy = o * L.NavSpacing
        p.Nav.Position = UDim2.fromOffset(L.NavCX + L.NavK * dy * dy, L.NavCY + dy)
        local fade = 0
        if o < -2 then fade = (-2 - o) / 0.5 elseif o > 3 then fade = (o - 3) / 0.5 end
        fade = math.clamp(fade, 0, 1)
        p.NavFade = fade
        p.NavLabel.TextTransparency = fade
        p.NavIcon.ImageTransparency = fade
        p.NavButton.Visible = fade < 0.9
        if p.NavPillVisible then p.NavPill.BackgroundTransparency = math.max(p.NavPillT, fade) end
    end
end

function Window:_SetNavActive(p, active)
    p.NavPillVisible = true
    p.NavLabel.FontFace = MakeFont(active and FW.Medium or FW.Regular)
    Tween(p.NavLabel, 0.35, { TextColor3 = active and Theme.White or Theme.NavIdle, Position = UDim2.new(0, active and -9 or -2, 0.5, 0) })
    Tween(p.NavIcon, 0.35, { ImageColor3 = active and Theme.OnAccent or Theme.NavIdle })
    local holder = New("NumberValue", { Value = p.NavPillT or 1 })
    holder.Changed:Connect(function(v)
        p.NavPillT = v
        p.NavPill.BackgroundTransparency = math.max(v, p.NavFade or 0)
    end)
    Tween(holder, 0.4, { Value = active and 0 or 1 })
    Tween(p.NavPill, 0.45, { Size = active and UDim2.fromOffset(L.NavPillW, L.NavPillH) or UDim2.fromOffset(30, 22) }, Enum.EasingStyle.Back)
    task.delay(0.5, function() holder:Destroy() end)
end

------------------------------------------------------------------------
-- pages
------------------------------------------------------------------------
function Window:Page(o)
    o = o or {}
    local p = setmetatable({
        Window = self, Title = o.Title or "Page", Description = o.Description or "", IconName = o.Icon or "dot",
        Tabs = {}, Index = #self.Pages + 1, NavPillT = 1, NavFade = 0,
    }, Page)
    table.insert(self.Pages, p)

    local nav = New("Frame", {
        Name = "Nav_" .. p.Title, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(L.NavPillW, L.NavPillH),
        BackgroundTransparency = 1, Parent = self.NavLayer,
    })
    p.NavPill = New("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(30, 22),
        BackgroundColor3 = Theme.AccentSoft, BackgroundTransparency = 1, Parent = nav,
    })
    Corner(p.NavPill, 14)
    p.NavIcon = Icon(nav, p.IconName, 14, Theme.NavIdle, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
    local labelHolder = New("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(0, -1, 0.5, 0), Size = UDim2.fromOffset(150, 20), Parent = nav })
    p.NavLabel = Label(labelHolder, p.Title, 13, Theme.NavIdle, FW.Regular, {
        AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -2, 0.5, 0), Size = UDim2.fromScale(1, 1),
        TextXAlignment = Enum.TextXAlignment.Right,
    })
    p.NavButton = Button(nav, { Position = UDim2.fromOffset(-140, -4), Size = UDim2.new(1, 144, 1, 8) })
    p.Nav = nav
    p.NavButton.MouseEnter:Connect(function() if self.Current ~= p then Tween(p.NavLabel, 0.2, { TextColor3 = Theme.White }) end end)
    p.NavButton.MouseLeave:Connect(function() if self.Current ~= p then Tween(p.NavLabel, 0.2, { TextColor3 = Theme.NavIdle }) end end)
    p.NavButton.MouseButton1Click:Connect(function() self:SelectPage(p) end)

    -- tab bar (one per page)
    p.TabBar = New("CanvasGroup", {
        Name = "TabBar_" .. p.Title, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        GroupTransparency = 1, Visible = false, Parent = self.TabBarHolder,
    })
    p.TabPill = New("Frame", { Name = "Pill", BackgroundColor3 = Theme.AccentSoft, Size = UDim2.fromOffset(0, 24), Parent = p.TabBar })
    Corner(p.TabPill, 12)

    self:_UpdateWheel()
    if not self.Current then
        self.WheelRot.Value = p.Index - 1
        task.defer(function() if not self.Current then self:SelectPage(p) end end)
    end
    return p
end

function Window:_MakeScroller(name)
    local s = New("ScrollingFrame", {
        Name = name, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
        CanvasSize = UDim2.fromOffset(0, 0), ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.White,
        ScrollBarImageTransparency = 0.65, ScrollingDirection = Enum.ScrollingDirection.Y,
        VerticalScrollBarInset = Enum.ScrollBarInset.None, Visible = false, Parent = self.Content,
    })
    s:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
        if self.ActivePopup and self.ActivePopup.Scroll ~= false then self:ClosePopups() end
    end)
    return s
end

function Page:Tab(name)
    local w = self.Window
    local t = setmetatable({ Window = w, Page = self, Name = name or "General", Cards = {} }, Tab)
    t.Index = #self.Tabs + 1
    table.insert(self.Tabs, t)
    t.Scroller = w:_MakeScroller(self.Title .. "_" .. t.Name)

    t.TabButton = Button(self.TabBar, { Size = UDim2.fromOffset(60, 24) })
    t.TabLabel = Label(t.TabButton, t.Name, 12, rgb(150, 151, 160), FW.Regular, {
        Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center,
    })
    t.TabButton.MouseEnter:Connect(function() if self.CurrentTab ~= t then Tween(t.TabLabel, 0.2, { TextColor3 = Theme.Text }) end end)
    t.TabButton.MouseLeave:Connect(function() if self.CurrentTab ~= t then Tween(t.TabLabel, 0.2, { TextColor3 = rgb(150, 151, 160) }) end end)
    t.TabButton.MouseButton1Click:Connect(function() self:SelectTab(t) end)
    self:_LayoutTabBar()
    if not self.CurrentTab then
        self.CurrentTab = t
        t.TabLabel.TextColor3 = Theme.White
        self:_MoveTabPill(false)
    end
    return t
end

function Page:_LayoutTabBar()
    local x = self.Window.TabBarHolder.Size.X.Offset
    for i = #self.Tabs, 1, -1 do
        local t = self.Tabs[i]
        local w = MeasureText(t.Name, 12).X + 30
        x = x - w
        t.TabButton.Position = UDim2.fromOffset(x, 0)
        t.TabButton.Size = UDim2.fromOffset(w, 24)
        x = x - 4
    end
    self:_MoveTabPill(false)
end

function Page:_MoveTabPill(animate)
    local t = self.CurrentTab
    if not t then return end
    local props = { Position = t.TabButton.Position, Size = t.TabButton.Size }
    if animate then Tween(self.TabPill, 0.4, props) else self.TabPill.Position, self.TabPill.Size = props.Position, props.Size end
end

function Page:SelectTab(t)
    if self.CurrentTab == t then return end
    local w = self.Window
    local old = self.CurrentTab
    self.CurrentTab = t
    if old then Tween(old.TabLabel, 0.25, { TextColor3 = rgb(150, 151, 160) }) end
    Tween(t.TabLabel, 0.25, { TextColor3 = Theme.White })
    self:_MoveTabPill(true)
    if w.Current == self and not w.SearchActive then
        w:ClosePopups()
        if old then old:Hide() end
        t:Show(true)
    end
end

function Window:SelectPage(p)
    if type(p) == "number" then p = self.Pages[p] end
    if not p or self.Current == p then return end
    self:ClosePopups()
    if self.SearchActive then self.SearchBox.Text = ""; self:Search("") end
    local prev = self.Current
    self.Current = p

    -- wheel rotation (shortest way round)
    local n = #self.Pages
    local cur = self.WheelRot.Value
    local delta = ((p.Index - 1) - cur + n / 2) % n - n / 2
    if prev then Tween(self.WheelRot, 0.6, { Value = cur + delta }) else self.WheelRot.Value = cur + delta end
    if prev then self:_SetNavActive(prev, false) end
    self:_SetNavActive(p, true)

    -- header + breadcrumb
    self:_SwapHeader(p.Title, p.Description, p.Title, p.TabBar, prev and prev.TabBar)

    -- content
    if prev and prev.CurrentTab then prev.CurrentTab:Hide() end
    if p.CurrentTab then
        if prev then
            task.delay(0.12, function() if self.Current == p then p.CurrentTab:Show(true) end end)
        else
            p.CurrentTab:Show(true)
        end
    end
end

function Window:_SwapHeader(title, sub, crumb, newBar, oldBar)
    local token = {}
    self._hdr = token
    local first = self.TitleLbl.Text == ""
    local dur = first and 0 or 0.12
    Tween(self.TitleLbl, dur, { TextTransparency = 1 })
    Tween(self.SubLbl, dur, { TextTransparency = 1 })
    Tween(self.Crumb, dur, { TextTransparency = 1 })
    if oldBar and oldBar ~= newBar then
        Tween(oldBar, 0.15, { GroupTransparency = 1 })
        task.delay(0.15, function() if self._hdr == token or oldBar.GroupTransparency > 0.95 then oldBar.Visible = false end end)
    end
    task.delay(dur, function()
        if self._hdr ~= token then return end
        self.TitleLbl.Text, self.SubLbl.Text, self.Crumb.Text = title, sub, crumb
        self.TitleLbl.Position = UDim2.fromOffset(L.ContentX + 10, 55)
        self.SubLbl.Position = UDim2.fromOffset(L.ContentX + 10, 81)
        self.Crumb.Position = UDim2.fromOffset(self.CrumbX, 6)
        Tween(self.TitleLbl, 0.5, { TextTransparency = 0, Position = UDim2.fromOffset(L.ContentX, 55) })
        Tween(self.SubLbl, 0.5, { TextTransparency = 0, Position = UDim2.fromOffset(L.ContentX, 81) }, nil, nil, 0.05)
        Tween(self.Crumb, 0.4, { TextTransparency = 0, Position = UDim2.fromOffset(self.CrumbX, 0) })
        if newBar then
            newBar.Visible = true
            newBar.Position = UDim2.fromOffset(12, 0)
            Tween(newBar, 0.45, { GroupTransparency = 0, Position = UDim2.fromOffset(0, 0) }, nil, nil, 0.08)
        end
    end)
end

------------------------------------------------------------------------
-- tab: layout & reveal
------------------------------------------------------------------------
function Tab:_Order()
    -- expanded cards take a full row; if the card before it was the left half of a pair,
    -- the expanded card jumps in front so it stays on that row (same as the reference)
    local src, out = {}, {}
    for _, c in ipairs(self.Cards) do if not c.Hidden then table.insert(src, c) end end
    local k = 0
    for _, c in ipairs(src) do
        if c.Expanded then
            local prev = out[#out]
            if prev and not prev.Expanded and (k % 2) == 1 then
                out[#out] = c
                table.insert(out, prev)
                k = 1
            else
                table.insert(out, c)
                k = 0
            end
        else
            table.insert(out, c)
            k = k + 1
        end
    end
    return out
end

function Tab:Layout(animate)
    local W = L.ContentW
    local colW = (W - L.CardGap) / 2
    local colY = { L.CardTopPad, L.CardTopPad }
    local k = 0
    for _, c in ipairs(self:_Order()) do
        local x, y, w
        if c.Expanded then
            y = math.max(colY[1], colY[2]); x, w = 0, W
            local h = c:_Height(w)
            colY[1], colY[2] = y + h + L.CardVGap, y + h + L.CardVGap
            k = 0
        else
            local col = (k % 2) + 1
            k = k + 1
            x, y, w = (col - 1) * (colW + L.CardGap), colY[col], colW
            colY[col] = y + c:_Height(w) + L.CardVGap
        end
        local h = c:_Height(w)
        c.LayoutW, c.LayoutH = w, h
        local pos, size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
        c:_ApplyWidth(w)
        if animate and c.Placed then
            Tween(c.Slot, 0.45, { Position = pos, Size = size })
        else
            c.Slot.Position, c.Slot.Size = pos, size
        end
        c.Placed = true
    end
    local total = math.max(colY[1], colY[2]) + 8
    self.Scroller.CanvasSize = UDim2.fromOffset(0, total)
end

function Tab:Show(reveal)
    self.ShowToken = {}
    local token = self.ShowToken
    self.Scroller.Visible = true
    self.Scroller.CanvasPosition = Vector2.new(0, 0)
    self:Layout(false)
    local order = self:_Order()
    table.sort(order, function(a, b)
        local ay, by = a.Slot.Position.Y.Offset, b.Slot.Position.Y.Offset
        if ay ~= by then return ay < by end
        return a.Slot.Position.X.Offset < b.Slot.Position.X.Offset
    end)
    for i, c in ipairs(order) do
        if reveal then c:_Reveal((i - 1) * 0.05, token, self) else c.Clip.GroupTransparency = 0 end
    end
end

function Tab:Hide()
    self.ShowToken = {}
    local token = self.ShowToken
    for _, c in ipairs(self.Cards) do Tween(c.Clip, 0.14, { GroupTransparency = 1 }) end
    task.delay(0.15, function() if self.ShowToken == token then self.Scroller.Visible = false end end)
end

------------------------------------------------------------------------
-- cards
------------------------------------------------------------------------
function Tab:Module(o)
    o = o or {}
    local w = self.Window
    local c = setmetatable({
        Window = w, Tab = self, Host = self,
        Title = o.Title or "Module", Description = o.Description or "", TagText = o.Tag, TagIcon = o.TagIcon or "filter",
        IconName = o.Icon or "dot", Danger = o.Danger, Flag = o.Flag, Callback = o.Callback,
        Expanded = false, Sections = {}, Elements = {}, HasToggle = o.Toggle ~= false,
    }, Card)
    table.insert(self.Cards, c)
    table.insert(w.Cards, c)
    local accent = c:_Accent()

    c.Slot = New("Frame", { Name = c.Title, BackgroundTransparency = 1, Size = UDim2.fromOffset(284, 103), Parent = self.Scroller })
    c.Clip = New("CanvasGroup", {
        Name = "Clip", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
        Size = UDim2.fromScale(1, 1), Parent = c.Slot,
    })
    Corner(c.Clip, L.CardRadius)
    c.Body = New("Frame", {
        Name = "Body", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Theme.Card, BackgroundTransparency = Theme.CardT, Parent = c.Clip,
    })
    Corner(c.Body, L.CardRadius)

    -- decoration: corner glow + diagonal stripes
    c.Glow = New("ImageLabel", {
        Name = "Glow", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
        Size = UDim2.fromOffset(250, 80), Image = Assets.Get("glow.png"), ImageColor3 = accent, ImageTransparency = 0.8, Parent = c.Body,
    })
    c.Stripes = New("ImageLabel", {
        Name = "Stripes", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
        Size = UDim2.fromOffset(160, 48), Image = Assets.Get("stripes.png"), ImageColor3 = accent, ImageTransparency = 0.42, Parent = c.Body,
    })
    if c.Stripes.Image == "" then c:_FallbackStripes(accent) end
    InnerStroke(c.Body, L.CardRadius, Theme.White, 0.965)

    -- click area (expands)
    c.Hit = Button(c.Body, { Name = "Hit", Size = UDim2.new(1, 0, 0, 103) })
    c.Hit.MouseEnter:Connect(function() c:_Hover(true) end)
    c.Hit.MouseLeave:Connect(function() c:_Hover(false) end)
    c.Hit.MouseButton1Click:Connect(function() c:SetExpanded(not c.Expanded) end)

    -- header
    c.IconImg = Icon(c.Body, c.IconName, 14, accent, { Position = UDim2.fromOffset(17, 18) })
    c.TitleLbl = Label(c.Body, c.Title, 13, Theme.Text, FW.Medium, {
        Name = "Title", Position = UDim2.fromOffset(41, 17), Size = UDim2.new(1, -125, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd,
    })
    if c.TagText then
        local tw = MeasureText(c.TagText, 11).X
        c.Chip = New("Frame", {
            Name = "Chip", Position = UDim2.fromOffset(16, 45), Size = UDim2.fromOffset(tw + 29, 19),
            BackgroundColor3 = accent, BackgroundTransparency = 0.88, Parent = c.Body,
        })
        Corner(c.Chip, 5)
        c.ChipIcon = Icon(c.Chip, c.TagIcon, 9, c:_ChipText(), { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0) })
        c.ChipLbl = Label(c.Chip, c.TagText, 11, c:_ChipText(), FW.Regular, { Position = UDim2.fromOffset(20, 0), Size = UDim2.new(1, -20, 1, 0) })
    end
    c.DescTop = c.TagText and 72 or 46
    c.DescLbl = Label(c.Body, c.Description, 11, Theme.SubText, FW.Regular, {
        Name = "Description", Position = UDim2.fromOffset(16, c.DescTop), Size = UDim2.new(1, -32, 0, 13),
        TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 1.08,
    })
    c.Gear = New("ImageButton", {
        Name = "Gear", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
        Position = c.HasToggle and UDim2.new(1, -56, 0, 25) or UDim2.new(1, -22, 0, 25), Size = UDim2.fromOffset(12, 12),
        ImageColor3 = rgb(176, 176, 184), AutoButtonColor = false, Parent = c.Body,
    })
    SetIcon(c.Gear, "gear")
    c.Gear.MouseButton1Click:Connect(function() c:SetExpanded(not c.Expanded) end)
    c.Gear.MouseEnter:Connect(function() Tween(c.Gear, 0.2, { ImageColor3 = Theme.White }) end)
    c.Gear.MouseLeave:Connect(function() Tween(c.Gear, 0.2, { ImageColor3 = rgb(176, 176, 184) }) end)

    if c.HasToggle then
        c.Value = o.Default and true or false
        c.ToggleObj = MakeToggle(c.Body, c.Value, function() return c:_Accent() end, function(v)
            c.Value = v
            if c.Flag then URUS.Flags[c.Flag] = v end
            SafeCall(c.Callback, v)
        end)
        c.ToggleObj.Frame.Position = UDim2.new(1, -14, 0, 25)
        if c.Flag then URUS.Flags[c.Flag] = c.Value; URUS.Options[c.Flag] = c end
    end

    -- settings area (shown when expanded)
    c.Settings = New("CanvasGroup", {
        Name = "Settings", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 103),
        Size = UDim2.fromOffset(L.ContentW, 10), GroupTransparency = 1, Visible = false, Parent = c.Body,
    })
    c.SettingsH = 0

    c.Clip.GroupTransparency = 1
    if self.Page and self.Page.Window.Current == self.Page and self.Page.CurrentTab == self and self.Scroller.Visible then
        self:Layout(false)
        c:_Reveal(0, self.ShowToken, self)
    else
        self:Layout(false)
    end
    return c
end
Tab.Card = Tab.Module
Tab.AddModule = Tab.Module

function Card:_Accent() return self.Danger and Theme.Danger or Theme.Accent end
function Card:_ChipText() return self.Danger and Theme.DangerText or Theme.ChipText end

function Card:_FallbackStripes(accent)
    -- procedural stripes if images are unavailable (no getcustomasset)
    local g = New("CanvasGroup", {
        Name = "StripesFallback", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
        Size = UDim2.fromOffset(160, 48), GroupTransparency = 0.45, Parent = self.Body,
    })
    New("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 0.55), NumberSequenceKeypoint.new(1, 0) }), Parent = g })
    for i = 0, 26 do
        New("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(i * 8 - 20, 24), Size = UDim2.fromOffset(2, 90),
            Rotation = 45, BackgroundColor3 = accent, BorderSizePixel = 0, Parent = g,
        })
    end
    self.StripesFallback = g
end

function Card:_Hover(v)
    Tween(self.Body, 0.25, { BackgroundTransparency = v and Theme.CardHoverT or Theme.CardT })
    Tween(self.Stripes, 0.25, { ImageTransparency = v and 0.2 or 0.42 })
    Tween(self.Glow, 0.25, { ImageTransparency = v and 0.7 or 0.8 })
end

function Card:_CollapsedH(width)
    local lines = LineCount(self.Description, 11, width - 32)
    self.DescLines = lines
    return self.DescTop + lines * 13 + (lines > 0 and 18 or 4)
end

function Card:_Height(width)
    local ch = self:_CollapsedH(width)
    if self.Expanded then return ch + 4 + self.SettingsH + 12 end
    return ch
end

function Card:_ApplyWidth(width)
    local ch = self:_CollapsedH(width)
    self.DescLbl.Size = UDim2.new(1, -32, 0, self.DescLines * 13)
    self.Hit.Size = UDim2.new(1, 0, 0, ch)
    self.Settings.Position = UDim2.fromOffset(0, ch + 4)
end

function Card:_Reveal(delay, token, tab)
    -- wipe from the right edge + fade, staggered by the caller
    local w, h = self.LayoutW or 284, self.LayoutH or 103
    self.Clip.Size = UDim2.new(0, 0, 1, 0)
    self.Clip.GroupTransparency = 0.5
    self.Body.Size = UDim2.fromOffset(w, h)
    task.delay(delay, function()
        if tab and tab.ShowToken ~= token then return end
        Tween(self.Clip, 0.55, { Size = UDim2.fromScale(1, 1), GroupTransparency = 0 })
        task.delay(0.56, function()
            if tab and tab.ShowToken ~= token then return end
            self.Body.Size = UDim2.fromScale(1, 1)
        end)
    end)
end

function Card:SetExpanded(v)
    if self.Expanded == v then return end
    if v and #self.Elements == 0 then
        -- nothing to show: little bounce on the gear
        Tween(self.Gear, 0.15, { Rotation = 45 })
        task.delay(0.15, function() Tween(self.Gear, 0.3, { Rotation = 0 }) end)
        return
    end
    self.Window:ClosePopups()
    self.Expanded = v
    Tween(self.Gear, 0.45, { Rotation = v and 90 or 0 })
    if v then
        self.Settings.Visible = true
        Tween(self.Settings, 0.4, { GroupTransparency = 0 }, nil, nil, 0.1)
    else
        Tween(self.Settings, 0.15, { GroupTransparency = 1 })
        task.delay(0.16, function() if not self.Expanded then self.Settings.Visible = false end end)
    end
    self.Body.Size = UDim2.fromScale(1, 1)
    self.Clip.Size = UDim2.fromScale(1, 1)
    self.Host:Layout(true)
end

function Card:Set(v)
    if self.ToggleObj then self.ToggleObj:Set(v) end
end
function Card:Get() return self.Value end

------------------------------------------------------------------------
-- card settings: sections & element placement
------------------------------------------------------------------------
function Card:Section(title)
    local s = { Title = title, Elements = {} }
    if title then
        s.Label = Label(self.Settings, title, 12, Theme.Muted, FW.Regular, { Size = UDim2.fromOffset(300, 16) })
    end
    table.insert(self.Sections, s)
    self.CurrentSection = s
    self:_Reflow()
    return self
end

function Card:_Element(height, side, full)
    if not self.CurrentSection then self:Section(nil) end
    local el = {
        Card = self, Height = height, Side = side, Full = full,
        Frame = New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(258, height), Parent = self.Settings }),
    }
    table.insert(self.CurrentSection.Elements, el)
    table.insert(self.Elements, el)
    return el
end

function Card:_Reflow()
    local W = L.ContentW
    local colW = (W - L.ElemPad * 2 - L.ElemGap) / 2
    local xs = { L.ElemPad, L.ElemPad + colW + L.ElemGap }
    local y = 4
    for _, s in ipairs(self.Sections) do
        if s.Label then
            if #s.Elements > 0 or s.Title then
                y = y + 6
                s.Label.Position = UDim2.fromOffset(L.ElemPad - 4, y)
                y = y + 24
            end
        end
        local cy = { y, y }
        local auto = 0
        for _, el in ipairs(s.Elements) do
            if el.Full then
                local yy = math.max(cy[1], cy[2])
                el.Frame.Position = UDim2.fromOffset(xs[1], yy)
                el.Frame.Size = UDim2.fromOffset(W - L.ElemPad * 2, el.Height)
                cy[1], cy[2] = yy + el.Height, yy + el.Height
                auto = 0
            else
                local side
                if el.Side == "Left" then side = 1 elseif el.Side == "Right" then side = 2 else side = (auto % 2) + 1 end
                auto = auto + 1
                el.Frame.Position = UDim2.fromOffset(xs[side], cy[side])
                el.Frame.Size = UDim2.fromOffset(colW, el.Height)
                cy[side] = cy[side] + el.Height
            end
        end
        y = math.max(cy[1], cy[2])
    end
    self.SettingsH = y
    self.Settings.Size = UDim2.fromOffset(W, y + 4)
    if self.Expanded then self.Host:Layout(true) end
end

local function RegisterFlag(el, flag, value)
    if flag then
        URUS.Flags[flag] = value
        URUS.Options[flag] = el
    end
end

------------------------------------------------------------------------
-- element: checkbox
------------------------------------------------------------------------
function Card:Checkbox(o)
    o = o or {}
    local el = self:_Element(28, o.Side)
    local f = el.Frame
    el.Value = o.Default and true or false
    local box = New("Frame", {
        Position = UDim2.fromOffset(1, 7), Size = UDim2.fromOffset(14, 14),
        BackgroundColor3 = Theme.Field, BackgroundTransparency = 0.35, Parent = f,
    })
    Corner(box, 4)
    local fill = New("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = el.Value and UDim2.fromScale(1, 1) or UDim2.fromScale(0.4, 0.4),
        BackgroundColor3 = self.Danger and Theme.Danger or Theme.AccentLight, BackgroundTransparency = el.Value and 0 or 1, Parent = box,
    })
    Corner(fill, 4)
    local tick = Icon(box, "check", 10, Theme.OnAccent, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ImageTransparency = el.Value and 0 or 1,
    })
    local lbl = Label(f, o.Title or "Checkbox", 12, Theme.Text, FW.Regular, { Position = UDim2.fromOffset(23, 0), Size = UDim2.new(1, -23, 1, 0) })
    local btn = Button(f, { Size = UDim2.fromScale(1, 1) })
    btn.MouseEnter:Connect(function() if not el.Value then Tween(box, 0.2, { BackgroundTransparency = 0.15 }) end end)
    btn.MouseLeave:Connect(function() Tween(box, 0.2, { BackgroundTransparency = 0.35 }) end)

    function el:Set(v, silent)
        el.Value = v and true or false
        Tween(fill, 0.3, { BackgroundTransparency = el.Value and 0 or 1, Size = el.Value and UDim2.fromScale(1, 1) or UDim2.fromScale(0.4, 0.4) }, Enum.EasingStyle.Back)
        Tween(tick, 0.25, { ImageTransparency = el.Value and 0 or 1 })
        tick.Size = UDim2.fromOffset(4, 4)
        Tween(tick, 0.35, { Size = UDim2.fromOffset(10, 10) }, Enum.EasingStyle.Back)
        if o.Flag then URUS.Flags[o.Flag] = el.Value end
        if not silent then SafeCall(o.Callback, el.Value) end
    end
    function el:Get() return el.Value end
    btn.MouseButton1Click:Connect(function() el:Set(not el.Value) end)
    el.Label = lbl
    RegisterFlag(el, o.Flag, el.Value)
    self:_Reflow()
    return el
end
Card.Toggle = Card.Checkbox

------------------------------------------------------------------------
-- element: slider
------------------------------------------------------------------------
function Card:Slider(o)
    o = o or {}
    local el = self:_Element(44, o.Side)
    local f = el.Frame
    local min, max, step = o.Min or 0, o.Max or 100, o.Increment or 1
    el.Value = math.clamp(o.Default or min, min, max)
    local suffix = o.Suffix or ""
    if o.Suffix == nil and min == 0 and max == 100 then suffix = "%" end

    Label(f, o.Title or "Slider", 12, Theme.Text, FW.Regular, { Size = UDim2.new(1, -50, 0, 16) })
    local val = Label(f, "", 12, Theme.SubText, FW.Regular, {
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(60, 16),
        TextXAlignment = Enum.TextXAlignment.Right,
    })
    local track = New("Frame", {
        Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 4),
        BackgroundColor3 = Theme.Track, BackgroundTransparency = Theme.TrackT, Parent = f,
    })
    Corner(track, 2)
    local color = self.Danger and Theme.Danger or Theme.Accent
    local fill = New("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = color, Parent = track })
    Corner(fill, 2)
    local knob = New("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(10, 10),
        BackgroundColor3 = Theme.White, Parent = track,
    })
    Corner(knob, 5)
    local hit = Button(f, { Position = UDim2.fromOffset(-4, 14), Size = UDim2.new(1, 8, 0, 24) })

    local function fmt(v)
        if o.Format then return o.Format(v) end
        local s = (step % 1 == 0) and tostring(math.floor(v + 0.5)) or string.format("%." .. tostring(math.max(1, #tostring(step) - 2)) .. "f", v)
        return s .. suffix
    end
    function el:Set(v, silent, instant)
        v = math.clamp(Round(v, step), min, max)
        el.Value = v
        local a = (max == min) and 0 or (v - min) / (max - min)
        if instant then
            fill.Size = UDim2.fromScale(a, 1); knob.Position = UDim2.fromScale(a, 0.5)
        else
            Tween(fill, 0.18, { Size = UDim2.fromScale(a, 1) })
            Tween(knob, 0.18, { Position = UDim2.fromScale(a, 0.5) })
        end
        val.Text = fmt(v)
        if o.Flag then URUS.Flags[o.Flag] = v end
        if not silent then SafeCall(o.Callback, v) end
    end
    function el:Get() return el.Value end

    local dragging = false
    local function update(x)
        local a = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
        el:Set(min + (max - min) * a)
    end
    hit.InputBegan:Connect(function(input)
        if IsClick(input) then
            dragging = true
            Tween(knob, 0.2, { Size = UDim2.fromOffset(13, 13) })
            update(input.Position.X)
        end
    end)
    hit.MouseEnter:Connect(function() Tween(track, 0.2, { Size = UDim2.new(1, 0, 0, 5) }) end)
    hit.MouseLeave:Connect(function() Tween(track, 0.2, { Size = UDim2.new(1, 0, 0, 4) }) end)
    table.insert(self.Window.Connections, UserInputService.InputChanged:Connect(function(input)
        if dragging and IsMove(input) then update(input.Position.X) end
    end))
    table.insert(self.Window.Connections, UserInputService.InputEnded:Connect(function(input)
        if dragging and IsClick(input) then dragging = false; Tween(knob, 0.2, { Size = UDim2.fromOffset(10, 10) }) end
    end))

    el:Set(el.Value, true, true)
    RegisterFlag(el, o.Flag, el.Value)
    self:_Reflow()
    return el
end

------------------------------------------------------------------------
-- element: dropdown (single / multi)
------------------------------------------------------------------------
local function OptText(opt) return type(opt) == "table" and (opt.Text or opt[1]) or tostring(opt) end
local function OptIcon(opt) return type(opt) == "table" and opt.Icon or nil end

function Card:Dropdown(o)
    o = o or {}
    local el = self:_Element(54, o.Side)
    local f = el.Frame
    local w = self.Window
    el.Options = o.Options or {}
    el.Multi = o.Multi
    if el.Multi then
        el.Value = {}
        for _, v in ipairs(o.Default or {}) do el.Value[v] = true end
    else
        el.Value = o.Default or (el.Options[1] and OptText(el.Options[1])) or ""
    end

    Label(f, o.Title or "Dropdown", 12, Theme.Text, FW.Regular, { Size = UDim2.new(1, 0, 0, 16) })
    local box = New("Frame", {
        Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 24),
        BackgroundColor3 = Theme.Field, BackgroundTransparency = Theme.FieldT, Parent = f,
    })
    Corner(box, 5)
    local txt = Label(box, "", 11, rgb(226, 226, 232), FW.Regular, {
        Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -36, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local chev = Icon(box, "chevron-down", 10, Theme.SubText, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -16, 0.5, 0) })
    local btn = Button(box, { Size = UDim2.fromScale(1, 1) })
    btn.MouseEnter:Connect(function() Tween(box, 0.2, { BackgroundTransparency = 0.3 }) end)
    btn.MouseLeave:Connect(function() Tween(box, 0.2, { BackgroundTransparency = Theme.FieldT }) end)

    local function display()
        if el.Multi then
            local t = {}
            for _, opt in ipairs(el.Options) do if el.Value[OptText(opt)] then table.insert(t, OptText(opt)) end end
            txt.Text = #t > 0 and table.concat(t, ", ") or (o.Placeholder or "None")
        else
            txt.Text = el.Value ~= "" and el.Value or (o.Placeholder or "Select...")
        end
    end

    function el:Get()
        if el.Multi then
            local t = {}
            for _, opt in ipairs(el.Options) do if el.Value[OptText(opt)] then table.insert(t, OptText(opt)) end end
            return t
        end
        return el.Value
    end
    function el:Set(v, silent)
        if el.Multi then
            el.Value = {}
            for _, x in ipairs(v or {}) do el.Value[x] = true end
        else
            el.Value = v
        end
        display()
        if o.Flag then URUS.Flags[o.Flag] = el:Get() end
        if el.Refresh then el.Refresh() end
        if not silent then SafeCall(o.Callback, el:Get()) end
    end
    function el:SetOptions(list) el.Options = list; display() end

    local function open()
        local hasIcons = false
        for _, opt in ipairs(el.Options) do if OptIcon(opt) then hasIcons = true end end
        local itemH, n = 24, #el.Options
        local maxH = math.min(n, 8) * itemH + 8
        local scale = w.UIScale.Scale
        local ap, as = w:_Rel(box), box.AbsoluteSize
        local pop = New("CanvasGroup", {
            Name = "DropdownPopup", Position = UDim2.fromOffset(ap.X, ap.Y + as.Y + 4 * scale), Size = UDim2.fromOffset(as.X / scale, 0),
            BackgroundColor3 = Theme.Popup, BackgroundTransparency = Theme.PopupT, GroupTransparency = 1, ZIndex = 5, Parent = w.Overlay,
        })
        New("UIScale", { Scale = scale, Parent = pop })
        Corner(pop, 7)
        InnerStroke(pop, 7, Theme.White, 0.92)
        local list = New("ScrollingFrame", {
            BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 1, -8),
            CanvasSize = UDim2.fromOffset(0, n * itemH), ScrollBarThickness = 2, ScrollBarImageTransparency = 0.6, Parent = pop,
        })
        local rows = {}
        for i, opt in ipairs(el.Options) do
            local name = OptText(opt)
            local row = Button(list, { Position = UDim2.fromOffset(4, (i - 1) * itemH), Size = UDim2.new(1, -8, 0, itemH),
                BackgroundColor3 = Theme.White, BackgroundTransparency = 1 })
            Corner(row, 5)
            local x = 10
            if hasIcons then
                Icon(row, OptIcon(opt) or "dot", 11, self:_Accent(), { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0) })
                x = 28
            end
            local lbl = Label(row, name, 12, Theme.Text, FW.Regular, { Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x - 24, 1, 0) })
            local mark = Icon(row, "check", 10, self:_Accent(), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0) })
            rows[i] = { row = row, lbl = lbl, mark = mark, name = name }
            row.MouseEnter:Connect(function() Tween(row, 0.15, { BackgroundTransparency = 0.94 }) end)
            row.MouseLeave:Connect(function() Tween(row, 0.15, { BackgroundTransparency = 1 }) end)
            row.MouseButton1Click:Connect(function()
                if el.Multi then
                    el.Value[name] = not el.Value[name] or nil
                    el:Set(el:Get())
                else
                    el:Set(name)
                    w:ClosePopups()
                end
            end)
        end
        el.Refresh = function()
            for _, r in ipairs(rows) do
                local sel = el.Multi and el.Value[r.name] or (not el.Multi and el.Value == r.name)
                r.mark.ImageTransparency = sel and 0 or 1
                r.lbl.TextColor3 = sel and Theme.White or rgb(214, 214, 220)
            end
        end
        el.Refresh()
        Tween(pop, 0.35, { Size = UDim2.fromOffset(as.X / scale, maxH), GroupTransparency = 0 })
        Tween(chev, 0.3, { Rotation = 180 })
        w:_OpenPopup({
            Frame = pop,
            Close = function()
                el.Refresh = nil
                Tween(chev, 0.3, { Rotation = 0 })
                Tween(pop, 0.18, { Size = UDim2.fromOffset(as.X / scale, 0), GroupTransparency = 1 })
                task.delay(0.2, function() pop:Destroy() end)
            end,
        })
    end
    btn.MouseButton1Click:Connect(function()
        if w.ActivePopup and w.ActivePopup.Owner == el then w:ClosePopups() return end
        open()
        w.ActivePopup.Owner = el
    end)

    display()
    RegisterFlag(el, o.Flag, el:Get())
    self:_Reflow()
    return el
end

------------------------------------------------------------------------
-- element: keybind (+ Hold / Toggle segmented control)
------------------------------------------------------------------------
local ShortKeys = {
    LeftShift = "LShift", RightShift = "RShift", LeftControl = "LCtrl", RightControl = "RCtrl",
    LeftAlt = "LAlt", RightAlt = "RAlt", MouseButton1 = "MB1", MouseButton2 = "MB2", MouseButton3 = "MB3",
    Return = "Enter", Backspace = "Back", CapsLock = "Caps",
}
local function KeyName(k)
    if not k then return "..." end
    return ShortKeys[k.Name] or k.Name
end

function Card:Keybind(o)
    o = o or {}
    local el = self:_Element(50, o.Side)
    local f = el.Frame
    el.Key = o.Default
    el.Mode = o.Mode or "Hold"
    el.State = false

    Label(f, o.Title or "Keybind", 12, Theme.Text, FW.Regular, { Size = UDim2.new(1, 0, 0, 16) })
    local keyBox = New("TextButton", {
        Position = UDim2.fromOffset(0, 20), Size = UDim2.fromOffset(40, 22), BackgroundColor3 = Theme.Field,
        BackgroundTransparency = Theme.FieldT, Text = "", AutoButtonColor = false, Parent = f,
    })
    Corner(keyBox, 5)
    local keyLbl = Label(keyBox, KeyName(el.Key), 11, Theme.SubText, FW.Medium, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
    local seg = New("Frame", {
        Position = UDim2.fromOffset(46, 20), Size = UDim2.fromOffset(104, 22), BackgroundColor3 = Theme.Field,
        BackgroundTransparency = Theme.FieldT, Parent = f,
    })
    Corner(seg, 5)
    local segPill = New("Frame", { Position = UDim2.fromOffset(2, 2), Size = UDim2.fromOffset(48, 18), BackgroundColor3 = self:_Accent(), BackgroundTransparency = 0.25, Parent = seg })
    Corner(segPill, 4)
    local modes, segLbls = { "Hold", "Toggle" }, {}
    for i, m in ipairs(modes) do
        local b = Button(seg, { Position = UDim2.fromOffset(2 + (i - 1) * 50, 2), Size = UDim2.fromOffset(50, 18) })
        segLbls[m] = Label(b, m, 11, Theme.SubText, FW.Regular, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
        b.MouseButton1Click:Connect(function() el:SetMode(m) end)
    end
    function el:SetMode(m, silent)
        el.Mode = m
        local idx = m == "Toggle" and 2 or 1
        Tween(segPill, 0.3, { Position = UDim2.fromOffset(2 + (idx - 1) * 50, 2) })
        for name, lbl in pairs(segLbls) do Tween(lbl, 0.25, { TextColor3 = name == m and Theme.White or Theme.SubText }) end
        if o.Flag then URUS.Flags[o.Flag .. "_Mode"] = m end
        if not silent then SafeCall(o.ModeChanged, m) end
    end
    function el:Set(key)
        el.Key = key
        keyLbl.Text = KeyName(key)
        Tween(keyBox, 0.2, { Size = UDim2.fromOffset(math.max(40, MeasureText(keyLbl.Text, 11).X + 18), 22) })
        if o.Flag then URUS.Flags[o.Flag] = key and key.Name or nil end
        SafeCall(o.Changed, key)
    end
    function el:Get() return el.Key, el.Mode, el.State end

    local listening = false
    keyBox.MouseButton1Click:Connect(function()
        listening = true
        keyLbl.Text = "..."
        Tween(keyBox, 0.2, { BackgroundColor3 = self:_Accent(), BackgroundTransparency = 0.7 })
    end)
    table.insert(self.Window.Connections, UserInputService.InputBegan:Connect(function(input, gp)
        if listening then
            local key
            if input.UserInputType == Enum.UserInputType.Keyboard then key = input.KeyCode
            elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.MouseButton3 then key = input.UserInputType end
            if key then
                listening = false
                if key == Enum.KeyCode.Escape or key == Enum.KeyCode.Backspace then key = nil end
                el:Set(key)
                Tween(keyBox, 0.2, { BackgroundColor3 = Theme.Field, BackgroundTransparency = Theme.FieldT })
            end
            return
        end
        if gp or not el.Key then return end
        if input.KeyCode == el.Key or input.UserInputType == el.Key then
            if el.Mode == "Toggle" then el.State = not el.State else el.State = true end
            SafeCall(o.Callback, el.State)
        end
    end))
    table.insert(self.Window.Connections, UserInputService.InputEnded:Connect(function(input)
        if el.Mode == "Hold" and el.Key and (input.KeyCode == el.Key or input.UserInputType == el.Key) and el.State then
            el.State = false
            SafeCall(o.Callback, false)
        end
    end))
    el:SetMode(el.Mode, true)
    if el.Key then keyBox.Size = UDim2.fromOffset(math.max(40, MeasureText(KeyName(el.Key), 11).X + 18), 22) end
    RegisterFlag(el, o.Flag, el.Key and el.Key.Name)
    self:_Reflow()
    return el
end

------------------------------------------------------------------------
-- element: color picker
------------------------------------------------------------------------
local Presets = { rgb(255, 107, 94), rgb(255, 138, 112), rgb(255, 170, 140), rgb(180, 110, 236), rgb(236, 72, 153) }
URUS.SavedColors = {}

function Card:ColorPicker(o)
    o = o or {}
    local el = self:_Element(28, o.Side)
    local f = el.Frame
    local w = self.Window
    local h, s, v = (o.Default or Theme.Accent):ToHSV()
    el.H, el.S, el.V, el.A = h, s, v, o.Transparency or 0
    el.Value = Color3.fromHSV(h, s, v)

    Label(f, o.Title or "Color", 12, Theme.Text, FW.Regular, { Size = UDim2.new(1, -30, 1, 0) })
    local sw = New("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -2, 0.5, 0), Size = UDim2.fromOffset(15, 15),
        BackgroundColor3 = el.Value, Text = "", AutoButtonColor = false, Parent = f,
    })
    Corner(sw, 4)
    InnerStroke(sw, 4, Theme.White, 0.75)
    sw.MouseEnter:Connect(function() Tween(sw, 0.2, { Size = UDim2.fromOffset(17, 17) }) end)
    sw.MouseLeave:Connect(function() Tween(sw, 0.2, { Size = UDim2.fromOffset(15, 15) }) end)

    local ui = {}
    local function refresh()
        el.Value = Color3.fromHSV(el.H, el.S, el.V)
        sw.BackgroundColor3 = el.Value
        if ui.sv then
            ui.sv.BackgroundColor3 = Color3.fromHSV(el.H, 1, 1)
            ui.svCursor.Position = UDim2.fromScale(el.S, 1 - el.V)
            ui.svCursor.BackgroundColor3 = el.Value
            ui.hueKnob.Position = UDim2.fromScale(el.H, 0.5)
            ui.alphaFill.BackgroundColor3 = el.Value
            ui.alphaKnob.Position = UDim2.fromScale(1 - el.A, 0.5)
        end
    end
    function el:Set(color, transparency, silent)
        el.H, el.S, el.V = color:ToHSV()
        if transparency then el.A = transparency end
        refresh()
        if o.Flag then URUS.Flags[o.Flag] = el.Value end
        if not silent then SafeCall(o.Callback, el.Value, el.A) end
    end
    function el:Get() return el.Value, el.A end
    local function changed()
        refresh()
        if o.Flag then URUS.Flags[o.Flag] = el.Value end
        SafeCall(o.Callback, el.Value, el.A)
    end

    local function open()
        local scale = w.UIScale.Scale
        local ap, as = w:_Rel(sw), sw.AbsoluteSize
        local vp = w.Gui.AbsoluteSize
        local PW, PH = 184, 252
        local x = ap.X + as.X + 12 * scale
        if x + PW * scale > vp.X - 6 then x = ap.X - (PW + 12) * scale end
        local y = math.clamp(ap.Y - 14 * scale, 6, math.max(6, vp.Y - PH * scale - 6))
        local pop = New("CanvasGroup", {
            Name = "ColorPopup", Position = UDim2.fromOffset(x, y + 8), Size = UDim2.fromOffset(PW, PH),
            BackgroundColor3 = Theme.Popup, BackgroundTransparency = Theme.PopupT, GroupTransparency = 1, ZIndex = 5, Parent = w.Overlay,
        })
        New("UIScale", { Scale = scale, Parent = pop })
        Corner(pop, 9)
        InnerStroke(pop, 9, Theme.White, 0.9)

        -- saturation / value square
        local sv = New("TextButton", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(PW - 20, 116), Text = "", AutoButtonColor = false, Parent = pop })
        Corner(sv, 6)
        local white = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.White, Parent = sv })
        Corner(white, 6)
        New("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = white })
        local black = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Black, Parent = sv })
        Corner(black, 6)
        New("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = black })
        local cur = New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(11, 11), Parent = sv })
        Corner(cur, 6)
        New("UIStroke", { Color = Theme.White, Thickness = 2, Parent = cur })

        -- hue bar + pipette
        local pip = New("ImageButton", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 135), Size = UDim2.fromOffset(12, 12),
            ImageColor3 = Theme.SubText, AutoButtonColor = false, Parent = pop })
        SetIcon(pip, "pipette")
        local hue = New("TextButton", { Position = UDim2.fromOffset(30, 136), Size = UDim2.fromOffset(PW - 40, 10), Text = "",
            AutoButtonColor = false, BackgroundColor3 = Theme.White, Parent = pop })
        Corner(hue, 5)
        local keys = {}
        for i = 0, 6 do table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((i / 6) % 1, 1, 1))) end
        New("UIGradient", { Color = ColorSequence.new(keys), Parent = hue })
        local hueKnob = New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = Theme.White, Parent = hue })
        Corner(hueKnob, 6)

        -- alpha bar
        local alpha = New("TextButton", { Position = UDim2.fromOffset(10, 156), Size = UDim2.fromOffset(PW - 20, 10), Text = "",
            AutoButtonColor = false, BackgroundColor3 = rgb(200, 200, 205), Parent = pop })
        Corner(alpha, 5)
        local checker = New("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = Assets.Get("checker.png"),
            ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(10, 10), Parent = alpha })
        Corner(checker, 5)
        local alphaFill = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = el.Value, Parent = alpha })
        Corner(alphaFill, 5)
        New("UIGradient", { Transparency = NumberSequence.new(1, 0), Parent = alphaFill })
        local alphaKnob = New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = Theme.White, Parent = alpha })
        Corner(alphaKnob, 6)

        -- swatches
        local function swatch(parent, x, y, color, onClick)
            local b = New("TextButton", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = color,
                Text = "", AutoButtonColor = false, Parent = parent })
            Corner(b, 12)
            b.MouseEnter:Connect(function() Tween(b, 0.15, { Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(x - 1, y - 1) }) end)
            b.MouseLeave:Connect(function() Tween(b, 0.15, { Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(x, y) }) end)
            b.MouseButton1Click:Connect(onClick)
            return b
        end
        for i, c in ipairs(Presets) do swatch(pop, 10 + (i - 1) * 34, 178, c, function() el:Set(c) end) end
        local savedRow = New("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 212), Size = UDim2.new(1, 0, 0, 30), Parent = pop })
        local function buildSaved()
            savedRow:ClearAllChildren()
            local i = 0
            for idx = math.max(1, #URUS.SavedColors - 3), #URUS.SavedColors do
                local c = URUS.SavedColors[idx]
                swatch(savedRow, 10 + i * 34, 0, c, function() el:Set(c) end)
                i = i + 1
            end
            local add = New("TextButton", { Position = UDim2.fromOffset(10 + i * 34, 0), Size = UDim2.fromOffset(24, 24),
                BackgroundColor3 = Theme.Field, BackgroundTransparency = 0.4, Text = "", AutoButtonColor = false, Parent = savedRow })
            Corner(add, 12)
            Icon(add, "plus", 10, Theme.SubText, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
            add.MouseButton1Click:Connect(function()
                table.insert(URUS.SavedColors, el.Value)
                buildSaved()
            end)
        end
        buildSaved()

        ui = { sv = sv, svCursor = cur, hueKnob = hueKnob, alphaFill = alphaFill, alphaKnob = alphaKnob }
        refresh()

        -- dragging
        local mode
        local function apply(pos)
            if mode == "sv" then
                el.S = math.clamp((pos.X - sv.AbsolutePosition.X) / sv.AbsoluteSize.X, 0, 1)
                el.V = 1 - math.clamp((pos.Y - sv.AbsolutePosition.Y) / sv.AbsoluteSize.Y, 0, 1)
            elseif mode == "hue" then
                el.H = math.clamp((pos.X - hue.AbsolutePosition.X) / hue.AbsoluteSize.X, 0, 0.999)
            elseif mode == "alpha" then
                el.A = 1 - math.clamp((pos.X - alpha.AbsolutePosition.X) / alpha.AbsoluteSize.X, 0, 1)
            end
            changed()
        end
        local function hook(obj, m)
            obj.InputBegan:Connect(function(input)
                if IsClick(input) then mode = m; apply(input.Position) end
            end)
        end
        hook(sv, "sv"); hook(hue, "hue"); hook(alpha, "alpha")
        local c1 = UserInputService.InputChanged:Connect(function(input) if mode and IsMove(input) then apply(input.Position) end end)
        local c2 = UserInputService.InputEnded:Connect(function(input) if IsClick(input) then mode = nil end end)
        pip.MouseButton1Click:Connect(function() el:Set(o.Default or Theme.Accent, 0) end)

        Tween(pop, 0.35, { GroupTransparency = 0, Position = UDim2.fromOffset(x, y) })
        w:_OpenPopup({
            Frame = pop, Owner = el,
            Close = function()
                c1:Disconnect(); c2:Disconnect()
                ui = {}
                Tween(pop, 0.18, { GroupTransparency = 1, Position = UDim2.fromOffset(x, y + 8) })
                task.delay(0.2, function() pop:Destroy() end)
            end,
        })
    end
    sw.MouseButton1Click:Connect(function()
        if w.ActivePopup and w.ActivePopup.Owner == el then w:ClosePopups() return end
        open()
    end)
    RegisterFlag(el, o.Flag, el.Value)
    self:_Reflow()
    return el
end

------------------------------------------------------------------------
-- element: note / label / button / input / media(image, gif)
------------------------------------------------------------------------
function Card:Note(o)
    if type(o) == "string" then o = { Text = o } end
    o = o or {}
    local colW = (L.ContentW - L.ElemPad * 2 - L.ElemGap) / 2
    local width = o.Full and (L.ContentW - L.ElemPad * 2) or colW
    local lines = LineCount(o.Text or "", 12, width)
    local el = self:_Element(lines * 15 + 12, o.Side, o.Full)
    local danger = o.Danger
    if danger == nil then danger = self.Danger end
    el.Label = Label(el.Frame, o.Text or "", 12, danger and Theme.DangerText or Theme.SubText, FW.Regular, {
        Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 1, -6), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
    })
    function el:Set(t) el.Label.Text = t end
    self:_Reflow()
    return el
end
Card.Label = Card.Note

function Card:Button(o)
    o = o or {}
    local el = self:_Element(36, o.Side, o.Full)
    local b = New("TextButton", {
        Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = self:_Accent(),
        BackgroundTransparency = 0.8, Text = "", AutoButtonColor = false, Parent = el.Frame,
    })
    Corner(b, 6)
    local lbl = Label(b, o.Title or "Button", 12, Theme.Text, FW.Medium, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
    b.MouseEnter:Connect(function() Tween(b, 0.2, { BackgroundTransparency = 0.6 }) end)
    b.MouseLeave:Connect(function() Tween(b, 0.2, { BackgroundTransparency = 0.8 }) end)
    b.MouseButton1Click:Connect(function()
        Tween(b, 0.08, { BackgroundTransparency = 0.35 })
        task.delay(0.08, function() Tween(b, 0.3, { BackgroundTransparency = 0.6 }) end)
        SafeCall(o.Callback)
    end)
    el.Button, el.Label = b, lbl
    self:_Reflow()
    return el
end

function Card:Input(o)
    o = o or {}
    local el = self:_Element(54, o.Side, o.Full)
    Label(el.Frame, o.Title or "Input", 12, Theme.Text, FW.Regular, { Size = UDim2.new(1, 0, 0, 16) })
    local holder = New("Frame", { Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = Theme.Field,
        BackgroundTransparency = Theme.FieldT, Parent = el.Frame })
    Corner(holder, 5)
    local box = New("TextBox", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0),
        FontFace = MakeFont(FW.Regular), TextSize = 11, Text = o.Default or "", PlaceholderText = o.Placeholder or "",
        PlaceholderColor3 = Theme.Muted, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false, Parent = holder })
    el.Value = box.Text
    box.FocusLost:Connect(function(enter)
        el.Value = box.Text
        if o.Flag then URUS.Flags[o.Flag] = el.Value end
        SafeCall(o.Callback, el.Value, enter)
    end)
    function el:Set(t) box.Text = t; el.Value = t; if o.Flag then URUS.Flags[o.Flag] = t end end
    function el:Get() return el.Value end
    RegisterFlag(el, o.Flag, el.Value)
    self:_Reflow()
    return el
end

--[[ Card:Media({ Image = "gif/orb.png", Height = 120, Gif = true, Frames = 30, Columns = 6, FrameSize = 128, FPS = 30, Side = "Left" })
     Image can be a path inside the assets folder, a full URL or a Roblox asset id. ]]
function Card:Media(o)
    o = o or {}
    local el = self:_Element((o.Height or 120) + 10, o.Side, o.Full ~= false and o.Side == nil)
    local frame = New("Frame", { Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 1, -10), BackgroundColor3 = Theme.Field,
        BackgroundTransparency = 0.6, ClipsDescendants = true, Parent = el.Frame })
    Corner(frame, 8)
    local img = New("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = o.ScaleType or Enum.ScaleType.Fit, Parent = frame })
    if o.Gif then URUS:PlayGif(img, o) else img.Image = Assets.Get(o.Image) end
    el.Image = img
    self:_Reflow()
    return el
end
Card.Image = Card.Media
Card.Gif = function(self, o) o = o or {}; o.Gif = true; return self:Media(o) end

------------------------------------------------------------------------
-- popups
------------------------------------------------------------------------
-- position of a GUI object inside the overlay layer (AbsolutePosition carries the top-bar offset,
-- subtracting the overlay's own AbsolutePosition cancels it out)
function Window:_Rel(obj)
    return obj.AbsolutePosition - self.Overlay.AbsolutePosition
end

function Window:_OpenPopup(p)
    self:ClosePopups()
    self.ActivePopup = p
    self.Catcher.Visible = true
end

function Window:ClosePopups()
    local p = self.ActivePopup
    if not p then return end
    self.ActivePopup = nil
    self.Catcher.Visible = false
    if p.Close then p.Close() end
end

function Window:_ToggleBell()
    if self.ActivePopup and self.ActivePopup.Owner == "bell" then self:ClosePopups() return end
    self.BellDot.Visible = false
    local scale = self.UIScale.Scale
    local ap, as = self:_Rel(self.BellButton), self.BellButton.AbsoluteSize
    local PW = 260
    local items = {}
    for i = #URUS.History, math.max(1, #URUS.History - 4), -1 do table.insert(items, URUS.History[i]) end
    local PH = 40 + math.max(1, #items) * 46
    local x, y = ap.X + as.X - PW * scale, ap.Y + as.Y + 8 * scale
    local pop = New("CanvasGroup", {
        Name = "BellPopup", Position = UDim2.fromOffset(x, y + 6), Size = UDim2.fromOffset(PW, PH), BackgroundColor3 = Theme.Popup,
        BackgroundTransparency = Theme.PopupT, GroupTransparency = 1, ZIndex = 5, Parent = self.Overlay,
    })
    New("UIScale", { Scale = scale, Parent = pop })
    Corner(pop, 9)
    InnerStroke(pop, 9, Theme.White, 0.9)
    Label(pop, "Notifications", 12, Theme.Text, FW.Medium, { Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(200, 18) })
    if #items == 0 then
        Label(pop, "Nothing here yet.", 11, Theme.SubText, FW.Regular, { Position = UDim2.fromOffset(14, 40), Size = UDim2.fromOffset(220, 30) })
    end
    for i, n in ipairs(items) do
        local row = New("Frame", { Position = UDim2.fromOffset(8, 34 + (i - 1) * 46), Size = UDim2.fromOffset(PW - 16, 42),
            BackgroundColor3 = Theme.White, BackgroundTransparency = 0.96, Parent = pop })
        Corner(row, 6)
        Icon(row, n.Icon or "bell", 12, Theme.Accent, { Position = UDim2.fromOffset(10, 8) })
        Label(row, n.Title or "", 12, Theme.Text, FW.Medium, { Position = UDim2.fromOffset(30, 5), Size = UDim2.new(1, -36, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
        Label(row, n.Content or "", 11, Theme.SubText, FW.Regular, { Position = UDim2.fromOffset(30, 21), Size = UDim2.new(1, -36, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
    end
    Tween(pop, 0.3, { GroupTransparency = 0, Position = UDim2.fromOffset(x, y) })
    self:_OpenPopup({ Frame = pop, Owner = "bell", Scroll = false, Close = function()
        Tween(pop, 0.15, { GroupTransparency = 1, Position = UDim2.fromOffset(x, y + 6) })
        task.delay(0.16, function() pop:Destroy() end)
    end })
end

------------------------------------------------------------------------
-- search (all pages)
------------------------------------------------------------------------
function Window:Search(q)
    q = string.lower(string.gsub(q or "", "^%s+", ""))
    local results = self.Results
    if q == "" then
        if not self.SearchActive then return end
        self.SearchActive = false
        for _, c in ipairs(self.Cards) do
            if c.Host ~= c.Tab then c.Slot.Parent = c.Tab.Scroller; c.Host = c.Tab; c.Placed = false end
        end
        results.Cards = {}
        results:Hide()
        local p = self.Current
        if p then
            for _, t in ipairs(p.Tabs) do t:Layout(false) end
            self:_SwapHeader(p.Title, p.Description, p.Title, p.TabBar, nil)
            if p.CurrentTab then task.delay(0.1, function() if not self.SearchActive then p.CurrentTab:Show(true) end end) end
        end
        return
    end
    self:ClosePopups()
    if not self.SearchActive then
        self.SearchActive = true
        if self.Current and self.Current.CurrentTab then self.Current.CurrentTab:Hide() end
        if self.Current then
            local bar = self.Current.TabBar
            Tween(bar, 0.15, { GroupTransparency = 1 })
            task.delay(0.15, function() if self.SearchActive then bar.Visible = false end end)
        end
    end
    local found = {}
    for _, c in ipairs(self.Cards) do
        local hay = string.lower(c.Title .. " " .. c.Description .. " " .. (c.TagText or "") .. " " .. (c.Tab.Page and c.Tab.Page.Title or ""))
        if string.find(hay, q, 1, true) then
            table.insert(found, c)
            c.Slot.Parent = results.Scroller
            c.Host = results
            c.Placed = false
        elseif c.Host == results then
            c.Slot.Parent = c.Tab.Scroller
            c.Host = c.Tab
            c.Placed = false
        end
    end
    results.Cards = found
    self:_SwapHeader("Search", #found .. (#found == 1 and " result" or " results") .. " for \"" .. q .. "\"", "Search", nil, nil)
    task.delay(0.12, function() if self.SearchActive then results:Show(true) end end)
end

------------------------------------------------------------------------
-- notifications
------------------------------------------------------------------------
function URUS:Notify(o)
    o = o or {}
    local w = URUS._Active
    table.insert(URUS.History, { Title = o.Title, Content = o.Content, Icon = o.Icon, Time = os.time() })
    if not w then print("[URUS]", o.Title, o.Content) return end
    if w.BellDot and not (w.ActivePopup and w.ActivePopup.Owner == "bell") then w.BellDot.Visible = true end
    w.Toasts = w.Toasts or {}
    if not w.ToastHolder then
        w.ToastHolder = New("Frame", { Name = "Toasts", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, -18, 1, -18), Size = UDim2.fromOffset(290, 10), ZIndex = 20, Parent = w.Gui })
    end
    local TW = 290
    local lines = LineCount(o.Content or "", 11, TW - 66)
    local th = 44 + lines * 14
    local t = New("CanvasGroup", { Size = UDim2.fromOffset(TW, th), Position = UDim2.fromOffset(TW + 30, 0),
        BackgroundColor3 = Theme.Popup, BackgroundTransparency = 0.06, GroupTransparency = 1, Parent = w.ToastHolder })
    Corner(t, 10)
    InnerStroke(t, 10, Theme.White, 0.9)
    local accent = o.Danger and Theme.Danger or Theme.Accent
    local badge = New("Frame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = accent,
        BackgroundTransparency = 0.8, Parent = t })
    Corner(badge, 8)
    Icon(badge, o.Icon or "bell", 13, accent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
    Label(t, o.Title or "Notification", 13, Theme.Text, FW.Medium, { Position = UDim2.fromOffset(52, 12), Size = UDim2.new(1, -62, 0, 16) })
    Label(t, o.Content or "", 11, Theme.SubText, FW.Regular, { Position = UDim2.fromOffset(52, 30), Size = UDim2.new(1, -62, 0, lines * 14),
        TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
    local bar = New("Frame", { Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = accent, BorderSizePixel = 0, Parent = t })
    local entry = { Frame = t, H = th }
    table.insert(w.Toasts, 1, entry)
    local function restack()
        local y = 0
        for _, e in ipairs(w.Toasts) do
            y = y - e.H
            e.Y = y
            if e.Shown then Tween(e.Frame, 0.4, { Position = UDim2.fromOffset(0, y) }) end
            y = y - 8
        end
    end
    restack()
    t.Position = UDim2.fromOffset(TW + 30, entry.Y)
    entry.Shown = true
    Tween(t, 0.5, { Position = UDim2.fromOffset(0, entry.Y), GroupTransparency = 0 })
    local dur = o.Duration or 5
    Tween(bar, dur, { Size = UDim2.new(0, 0, 0, 2) }, Enum.EasingStyle.Linear)
    task.delay(dur, function()
        Tween(t, 0.35, { Position = UDim2.fromOffset(TW + 30, entry.Y), GroupTransparency = 1 })
        task.delay(0.36, function()
            for i, e in ipairs(w.Toasts) do if e == entry then table.remove(w.Toasts, i) break end end
            t:Destroy()
            restack()
        end)
    end)
end
function Window:Notify(o) return URUS:Notify(o) end

------------------------------------------------------------------------
-- show / hide / destroy / mobile
------------------------------------------------------------------------
function Window:SetVisible(v)
    self.Visible = v
    self:ClosePopups()
    if v then
        self.Holder.Visible = true
        if self.Acrylic and self.AcrylicOn ~= false then self.Acrylic:SetEnabled(true) end
        Tween(self.Main, 0.35, { GroupTransparency = 0 })
        Tween(self.Shadow, 0.45, { ImageTransparency = 0.3 })
        Tween(self.AnimScale, 0.5, { Value = 1 }, Enum.EasingStyle.Back)
    else
        Tween(self.Main, 0.22, { GroupTransparency = 1 })
        Tween(self.Shadow, 0.2, { ImageTransparency = 1 })
        Tween(self.AnimScale, 0.25, { Value = 0.94 })
        task.delay(0.24, function()
            if not self.Visible then
                self.Holder.Visible = false
                if self.Acrylic then self.Acrylic:SetEnabled(false) end
            end
        end)
    end
end
function Window:Toggle() self:SetVisible(not self.Visible) end

-- turn the glass blur on/off at runtime
function Window:SetAcrylic(v)
    if v and not self.Acrylic then
        local ok, acr = pcall(Acrylic.new, self.Main, L.Radius, function() return self.UIScale.Scale end, self.Overlay)
        if ok then self.Acrylic = acr else warn("[URUS] acrylic failed: " .. tostring(acr)) return end
    end
    if self.Acrylic then self.Acrylic:SetEnabled(v and self.Visible) end
    self.AcrylicOn = v
    Tween(self.Main, 0.3, { BackgroundTransparency = v and Theme.WindowT or Theme.WindowSolidT })
end

function Window:SetAcrylicDebug(v)
    if self.Acrylic then self.Acrylic:SetDebug(v) end
end

function Window:_MobileButton()
    local b = New("TextButton", { Name = "MobileToggle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 48, 0, 90),
        Size = UDim2.fromOffset(44, 44), BackgroundColor3 = Theme.Popup, BackgroundTransparency = 0.1, Text = "", AutoButtonColor = false, Parent = self.Gui })
    Corner(b, 22)
    InnerStroke(b, 22, Theme.AccentSoft, 0.4)
    Icon(b, "zap", 18, Theme.Accent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
    local moved, start, startPos = false, nil, nil
    b.InputBegan:Connect(function(input) if IsClick(input) then start, startPos, moved = input.Position, b.Position, false end end)
    b.InputChanged:Connect(function(input)
        if start and IsMove(input) then
            local d = input.Position - start
            if d.Magnitude > 6 then moved = true end
            b.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
    b.InputEnded:Connect(function(input)
        if IsClick(input) then
            if not moved then self:Toggle() end
            start = nil
        end
    end)
end

function Window:Destroy()
    for _, c in ipairs(self.Connections) do pcall(function() c:Disconnect() end) end
    if self.Acrylic then self.Acrylic:Destroy() end
    self.Gui:Destroy()
end

------------------------------------------------------------------------
-- config save / load
------------------------------------------------------------------------
local function Encode(v)
    local t = typeof(v)
    if t == "Color3" then return { __c = { v.R, v.G, v.B } } end
    if t == "EnumItem" then return { __e = tostring(v) } end
    return v
end
local function Decode(v)
    if type(v) == "table" and v.__c then return Color3.new(v.__c[1], v.__c[2], v.__c[3]) end
    if type(v) == "table" and v.__e then
        local enumType, item = string.match(v.__e, "^Enum%.(%w+)%.(%w+)$")
        return enumType and Enum[enumType][item]
    end
    return v
end

function URUS:SaveConfig(name)
    if not fs.writefile then return false end
    local data = {}
    for flag, el in pairs(URUS.Options) do
        local ok, val = pcall(function() return el:Get() end)
        if ok then data[flag] = Encode(val) end
    end
    EnsureFolder(Assets.Folder .. "/configs")
    fs.writefile(Assets.Folder .. "/configs/" .. (name or "default") .. ".json", HttpService:JSONEncode(data))
    return true
end

function URUS:LoadConfig(name)
    local path = Assets.Folder .. "/configs/" .. (name or "default") .. ".json"
    if not (fs.isfile and fs.isfile(path) and readfile) then return false end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
    if not ok then return false end
    for flag, raw in pairs(data) do
        local el = URUS.Options[flag]
        if el and el.Set then pcall(function() el:Set(Decode(raw)) end) end
    end
    return true
end

print("[URUS] loaded v" .. URUS.Version)
return URUS
