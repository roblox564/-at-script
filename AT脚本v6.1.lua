--====================================================================
-- ATscrity UI v6.9 · 窗口记忆版
-- 图标细化 · HUD · Binds · Config · Fly / Speed / Noclip / Anti-AFK
--====================================================================
local Svc = {
    Players = game:GetService("Players"),
    Tween = game:GetService("TweenService"),
    Run = game:GetService("RunService"),
    Stats = game:GetService("Stats"),
    UIS = game:GetService("UserInputService"),
    HS = game:GetService("HttpService"),
    VU = game:GetService("VirtualUser"),
}
local P, LP = Svc.Players, Svc.Players.LocalPlayer
local UIS, RS = Svc.UIS, Svc.Run
local ENV = (type(getgenv) == "function" and getgenv()) or _G
local GUARD = "ATscrity_V6"
do
    local old = type(ENV[GUARD]) == "table" and ENV[GUARD].Gui
    if old then pcall(function() old:Destroy() end) end
    local oldBoot = type(ENV[GUARD]) == "table" and ENV[GUARD].Boot
    if oldBoot then pcall(function() oldBoot:Destroy() end) end
end
ENV[GUARD] = { Time = os.clock() }

--==== 启动自检浮层 ====
local BootGui = Instance.new("ScreenGui")
BootGui.Name = "ATscrityBoot"
BootGui.ResetOnSpawn = false
BootGui.DisplayOrder = 9999
local bootParented = pcall(function()
    if type(gethui) == "function" then BootGui.Parent = gethui() else BootGui.Parent = game:GetService("CoreGui") end
end)
if not bootParented or not BootGui.Parent then BootGui.Parent = LP:WaitForChild("PlayerGui") end
local BootLbl = Instance.new("TextLabel")
BootLbl.Size = UDim2.new(1, -20, 0, 60)
BootLbl.Position = UDim2.new(0, 10, 0, 4)
BootLbl.BackgroundTransparency = 1
BootLbl.Text = "ATscrity v6.9 启动中…"
BootLbl.TextColor3 = Color3.new(1, 1, 1)
BootLbl.TextSize = 14
BootLbl.Font = Enum.Font.GothamBold
BootLbl.TextXAlignment = Enum.TextXAlignment.Left
BootLbl.TextYAlignment = Enum.TextYAlignment.Top
BootLbl.Parent = BootGui

local App = { Player = LP, Camera = workspace.CurrentCamera, Lib = {}, State = {}, Registry = {}, UI = {} }
local Lib, State, Reg, UI = App.Lib, App.State, App.Registry, App.UI

--==== 基础 ====
Lib.Conns = {}
function Lib.C(sig, cb) local c = sig:Connect(cb); Lib.Conns[#Lib.Conns+1] = c; return c end
local E, D = Enum.EasingStyle, Enum.EasingDirection
Lib.Anim = {
    Fast   = TweenInfo.new(0.14, E.Quad, D.Out),
    Normal = TweenInfo.new(0.22, E.Quad, D.Out),
    Smooth = TweenInfo.new(0.32, E.Quint, D.Out),
    Bounce = TweenInfo.new(0.42, E.Back, D.Out),
}
function Lib.T(obj, key, props)
    if not obj or not obj.Parent then return end
    local info = type(key) == "table" and key or (Lib.Anim[key] or Lib.Anim.Normal)
    pcall(function() Svc.Tween:Create(obj, info, props):Play() end)
end
function Lib.New(cls, props)
    local i = Instance.new(cls)
    local children = {}
    if props then
        for k, v in pairs(props) do
            if type(k) == "number" then table.insert(children, v)
            elseif k ~= "Parent" then pcall(function() i[k] = v end) end
        end
    end
    for _, c in ipairs(children) do if c then c.Parent = i end end
    if props and props.Parent then i.Parent = props.Parent end
    return i
end
function Lib.Corner(r, p) return Lib.New("UICorner", {CornerRadius = UDim.new(0, r or 10), Parent = p}) end
function Lib.Stroke(c, t, tr, p) return Lib.New("UIStroke", {Color = c or Color3.fromRGB(48,56,78), Thickness = t or 1, Transparency = tr or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = p}) end
function Lib.Pad(t, b, l, r, p) return Lib.New("UIPadding", {PaddingTop = UDim.new(0, t or 0), PaddingBottom = UDim.new(0, b or 0), PaddingLeft = UDim.new(0, l or 0), PaddingRight = UDim.new(0, r or 0), Parent = p}) end

--==== State ====
State.CornerRadius = 12
State.ThemeIndex = 1
State.Minimized = false
State.CurrentMain = "Home"
State.HomePageKey = ""
State.SettingsPageKey = ""
State.Notifs = true
State.NotifPos = "Bottom Right"
State.HUD = { Enabled = false, Style = "Classic", Position = "Bottom Left", Scale = 100, Opacity = 85, FPS = true, Ping = true, Players = false, Time = false }
State.Binds = {}
State.FlySpeed = 50
State.WalkSpeed = 16
State.JumpPower = 50
State.Features = { Fly = false, Speed = false, Jump = false, Noclip = false, AntiAFK = false, ESP = false }
UI.NavButtons = {}
UI.Sections = {}

--==== 主题 ====
Lib.Theme = { Base = Color3.fromRGB(18,18,18), Main = Color3.fromRGB(0,0,0), Card = Color3.fromRGB(15,15,15), Item = Color3.fromRGB(22,22,22) }
Lib.Pal = { Primary = Color3.fromRGB(245,245,245), Secondary = Color3.fromRGB(145,145,145), On = Color3.fromRGB(46,213,115), Off = Color3.fromRGB(38,38,38) }
Lib.Presets = {
    Color3.fromRGB(18,18,18), Color3.fromRGB(225,29,52), Color3.fromRGB(45,125,245),
    Color3.fromRGB(155,100,245), Color3.fromRGB(255,75,75), Color3.fromRGB(46,213,115),
    Color3.fromRGB(255,205,50), Color3.fromRGB(0,225,225), Color3.fromRGB(255,130,200),
    Color3.fromRGB(60,75,105), Color3.fromRGB(75,45,75), Color3.fromRGB(255,255,255),
}
Reg.ThemeElements, Reg.TextRoles, Reg.Switches, Reg.Hooks, Reg.ThemeImg = {}, {}, {}, {}, {}

function Lib.Luma(c) return c.R*0.299 + c.G*0.587 + c.B*0.114 end
function Lib.Derive(spec)
    if typeof(spec) == "Color3" then
        local r,g,b = spec.R, spec.G, spec.B
        local light = r>0.9 and g>0.9 and b>0.9
        local dblk = math.floor(r*255)==18 and math.floor(g*255)==18 and math.floor(b*255)==18
        local o = {Base = spec, Light = light}
        if dblk then o.Main,o.Card,o.Item = Color3.fromRGB(26,28,36),Color3.fromRGB(36,39,50),Color3.fromRGB(48,52,66)
        elseif light then o.Main,o.Card,o.Item = Color3.fromRGB(242,242,244),Color3.fromRGB(255,255,255),Color3.fromRGB(232,234,238)
        else
            local function S(k) return Color3.new(math.clamp(r*k,0,1),math.clamp(g*k,0,1),math.clamp(b*k,0,1)) end
            if Lib.Luma(spec) > 0.65 then o.Main,o.Card,o.Item = S(0.92),S(0.98),S(0.85)
            else o.Main,o.Card,o.Item = S(0.45),S(0.65),S(0.85) end
        end
        o.Primary = light and Color3.fromRGB(15,15,15) or Color3.fromRGB(245,245,245)
        o.Secondary = light and Color3.fromRGB(85,85,85) or Color3.fromRGB(145,145,145)
        o.On = light and Color3.fromRGB(20,20,20) or (dblk and Color3.fromRGB(46,213,115) or spec)
        o.Off = light and Color3.fromRGB(205,205,210) or Color3.fromRGB(56,61,76)
        return o
    end
    return {Base=spec.Background, Main=spec.Background, Card=spec.Surface, Item=spec.Item, Primary=spec.Text, Secondary=spec.Muted, On=spec.Accent, Off=spec.SwitchOff, Light=Lib.Luma(spec.Background)>0.6}
end
function Lib.RegElem(o, prop, factor)
    Reg.ThemeElements[o] = {Prop = prop or "BackgroundColor3", F = factor or 0.5}
    o[prop or "BackgroundColor3"] = factor==0.5 and Lib.Theme.Card or factor==0.7 and Lib.Theme.Item or factor==1 and Lib.Theme.Base or Lib.Theme.Main
    o.Destroying:Connect(function() Reg.ThemeElements[o] = nil end)
end
function Lib.RegText(o, role) Reg.TextRoles[o] = role or "Primary"; o.TextColor3 = Lib.Pal[role or "Primary"]; o.Destroying:Connect(function() Reg.TextRoles[o] = nil end) end
function Lib.RegImg(o)
    Reg.ThemeImg[o] = true
    if o:IsA("ImageLabel") or o:IsA("ImageButton") then o.ImageColor3 = Lib.Pal.Primary end
    o.Destroying:Connect(function() Reg.ThemeImg[o] = nil end)
end
function Lib.RegSwitch(bg, get) Reg.Switches[bg] = {Get = get}; bg.Destroying:Connect(function() Reg.Switches[bg] = nil end) end
function Lib.ApplyTheme(idx, instant)
    local spec = Lib.Presets[idx] or Lib.Presets[1]
    local d = Lib.Derive(spec)
    State.ThemeIndex = idx; State.LightTheme = d.Light
    local T, P = Lib.Theme, Lib.Pal
    T.Base, T.Main, T.Card, T.Item = d.Base, d.Main, d.Card, d.Item
    P.Primary, P.Secondary, P.On, P.Off = d.Primary, d.Secondary, d.On, d.Off
    for o, info in pairs(Reg.ThemeElements) do
        if o.Parent then
            local c = info.F==0.5 and T.Card or info.F==0.7 and T.Item or info.F==1 and T.Base or T.Main
            if instant then o[info.Prop]=c else Lib.T(o,"Normal",{[info.Prop]=c}) end
        end
    end
    for o, role in pairs(Reg.TextRoles) do
        if o.Parent then
            local c = role=="Primary" and P.Primary or P.Secondary
            if instant then o.TextColor3=c else Lib.T(o,"Normal",{TextColor3=c}) end
        end
    end
    for img in pairs(Reg.ThemeImg) do
        if img.Parent then
            pcall(function()
                if instant then img.ImageColor3=P.Primary else Lib.T(img,"Normal",{ImageColor3=P.Primary}) end
            end)
        end
    end
    for bg, sw in pairs(Reg.Switches) do
        if bg.Parent then
            local c = sw.Get() and P.On or P.Off
            if instant then bg.BackgroundColor3=c else Lib.T(bg,"Normal",{BackgroundColor3=c}) end
        end
    end
    if UI.Main and UI.Main.Parent then
        if instant then UI.Main.BackgroundColor3=T.Main else Lib.T(UI.Main,"Smooth",{BackgroundColor3=T.Main}) end
    end
    for _, h in ipairs(Reg.Hooks) do pcall(h) end
    if Lib.AutoSave then pcall(Lib.AutoSave) end
end

--==== 图标（细化版）====
function Lib.Icon(parent, name, size, tint)
    size = size or 14
    local root = Lib.New("Frame", {Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent})
    local th = math.max(1, size * 0.075)
    local c = tint or Lib.Pal.Primary
    local function Bar(x1,y1,x2,y2)
        local dx,dy = (x2-x1)*size, (y2-y1)*size
        local len = math.sqrt(dx*dx+dy*dy); if len < 1 then return end
        local f = Lib.New("Frame", {
            Size = UDim2.fromOffset(len + th*0.4, th),
            Position = UDim2.fromOffset((x1+x2)*0.5*size, (y1+y2)*0.5*size),
            AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = c,
            BorderSizePixel = 0, Rotation = math.deg(math.atan(dy, dx)), Parent = root,
        })
        Lib.Corner(math.floor(th*0.6), f)
    end
    local function Ring(x, y, r, thick)
        local d = r*2*size
        local f = Lib.New("Frame", {Size = UDim2.fromOffset(d, d), Position = UDim2.fromOffset(x*size, y*size), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Parent = root})
        Lib.Corner(math.floor(d*0.5), f)
        Lib.New("UIStroke", {Color = c, Thickness = thick or th, Parent = f})
    end
    local function Dot(x, y, r)
        local d = r*2*size
        local f = Lib.New("Frame", {Size = UDim2.fromOffset(d, d), Position = UDim2.fromOffset(x*size, y*size), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = c, BorderSizePixel = 0, Parent = root})
        Lib.Corner(math.floor(d*0.5), f)
    end
    if name == "x" then Bar(0.28,0.28,0.72,0.72); Bar(0.72,0.28,0.28,0.72)
    elseif name == "minus" then Bar(0.26,0.5,0.74,0.5)
    elseif name == "plus" then Bar(0.26,0.5,0.74,0.5); Bar(0.5,0.26,0.5,0.74)
    elseif name == "gear" then
        Ring(0.5,0.5,0.28); Dot(0.5,0.5,0.1)
        for i = 0, 3 do
            local a = i*math.pi/2 + math.pi/4
            Bar(0.5+math.cos(a)*0.28, 0.5+math.sin(a)*0.28, 0.5+math.cos(a)*0.44, 0.5+math.sin(a)*0.44)
        end
    elseif name == "home" then
        Bar(0.18,0.48,0.5,0.2); Bar(0.5,0.2,0.82,0.48)
        Bar(0.24,0.48,0.24,0.82); Bar(0.76,0.48,0.76,0.82); Bar(0.24,0.82,0.76,0.82)
        Bar(0.42,0.82,0.42,0.62); Bar(0.58,0.82,0.58,0.62)
    elseif name == "user" then
        Ring(0.5,0.3,0.16)
        Bar(0.22,0.85,0.28,0.7); Bar(0.28,0.7,0.72,0.7); Bar(0.72,0.7,0.78,0.85)
    elseif name == "users" then
        Ring(0.34,0.32,0.13); Ring(0.72,0.38,0.1)
        Bar(0.18,0.8,0.24,0.66); Bar(0.24,0.66,0.52,0.66); Bar(0.52,0.66,0.56,0.8)
    elseif name == "palette" then
        Ring(0.5,0.5,0.34); Dot(0.34,0.38,0.055); Dot(0.66,0.38,0.055); Dot(0.42,0.68,0.055)
    elseif name == "layers" then
        Bar(0.2,0.35,0.5,0.22); Bar(0.5,0.22,0.8,0.35)
        Bar(0.2,0.55,0.5,0.42); Bar(0.5,0.42,0.8,0.55)
        Bar(0.2,0.75,0.5,0.62); Bar(0.5,0.62,0.8,0.75)
    elseif name == "bell" then
        Ring(0.5,0.38,0.26); Bar(0.32,0.68,0.68,0.68); Dot(0.5,0.18,0.05)
    elseif name == "music" then
        Dot(0.34,0.72,0.085); Dot(0.72,0.64,0.085)
        Bar(0.43,0.72,0.43,0.32); Bar(0.81,0.64,0.81,0.24); Bar(0.43,0.32,0.81,0.24)
    elseif name == "sliders" then
        Bar(0.16,0.26,0.84,0.26); Dot(0.32,0.26,0.05)
        Bar(0.16,0.5,0.84,0.5); Dot(0.68,0.5,0.05)
        Bar(0.16,0.74,0.84,0.74); Dot(0.48,0.74,0.05)
    elseif name == "play" then
        Bar(0.36,0.26,0.36,0.74); Bar(0.36,0.26,0.72,0.5); Bar(0.36,0.74,0.72,0.5)
    elseif name == "stop" then
        local f = Lib.New("Frame", {Size = UDim2.fromOffset(size*0.46, size*0.46), Position = UDim2.fromOffset(size*0.5, size*0.5), AnchorPoint = Vector2.new(0.5,0.5), BackgroundColor3 = c, BorderSizePixel = 0, Parent = root})
        Lib.Corner(2, f)
    elseif name == "check" then Bar(0.26,0.5,0.44,0.72); Bar(0.44,0.72,0.76,0.28)
    elseif name == "chevron-right" then Bar(0.38,0.26,0.66,0.5); Bar(0.66,0.5,0.38,0.74)
    elseif name == "chevron-down" then Bar(0.26,0.38,0.5,0.66); Bar(0.5,0.66,0.74,0.38)
    elseif name == "trash" then
        Bar(0.28,0.32,0.72,0.32)
        Bar(0.4,0.32,0.4,0.22); Bar(0.6,0.32,0.6,0.22)
        Bar(0.32,0.32,0.34,0.78); Bar(0.68,0.32,0.66,0.78); Bar(0.34,0.78,0.66,0.78)
    elseif name == "flame" then
        Bar(0.5,0.82,0.36,0.56); Bar(0.5,0.82,0.64,0.56)
        Bar(0.36,0.56,0.5,0.28); Bar(0.64,0.56,0.5,0.28)
    elseif name == "shield" then
        Bar(0.3,0.28,0.7,0.28); Bar(0.3,0.28,0.3,0.58); Bar(0.7,0.28,0.7,0.58)
        Bar(0.3,0.58,0.5,0.78); Bar(0.7,0.58,0.5,0.78)
    elseif name == "head" then
        Ring(0.5,0.44,0.24); Bar(0.38,0.7,0.42,0.86); Bar(0.62,0.7,0.58,0.86)
    elseif name == "body" then
        Bar(0.38,0.22,0.62,0.22); Bar(0.5,0.22,0.5,0.52)
        Bar(0.22,0.36,0.78,0.36)
        Bar(0.5,0.52,0.36,0.84); Bar(0.5,0.52,0.64,0.84)
    elseif name == "key" then
        Ring(0.34,0.5,0.14); Bar(0.48,0.5,0.82,0.5); Bar(0.7,0.5,0.7,0.62); Bar(0.78,0.5,0.78,0.6)
    elseif name == "save" then
        Bar(0.26,0.26,0.74,0.26); Bar(0.26,0.26,0.26,0.74); Bar(0.74,0.26,0.74,0.74); Bar(0.26,0.74,0.74,0.74)
        Bar(0.4,0.26,0.4,0.42); Bar(0.6,0.26,0.6,0.42)
    end
    return root
end

--==== 控件 ====
Lib.Control = {}
function Lib.Control.Card(parent, h)
    local c = Lib.New("Frame", {Size = UDim2.new(1, 0, 0, h or 44), BackgroundColor3 = Lib.Theme.Card, BackgroundTransparency = 0.12, BorderSizePixel = 0, Parent = parent})
    Lib.Corner(10, c); Lib.RegElem(c, "BackgroundColor3", 0.5)
    local s = Lib.Stroke(Lib.Pal.Secondary, 1, 0.88, c)
    c.MouseEnter:Connect(function() Lib.T(s, "Normal", {Transparency = 0.55}) end)
    c.MouseLeave:Connect(function() Lib.T(s, "Normal", {Transparency = 0.88}) end)
    return c, s
end
function Lib.Control.Label(parent, text, opts)
    opts = opts or {}
    local l = Lib.New("TextLabel", {
        Size = opts.Size or UDim2.new(1, -28, 1, 0), Position = opts.Position or UDim2.fromOffset(14, 0),
        BackgroundTransparency = 1, Text = text, TextColor3 = Lib.Pal[opts.Role or "Primary"],
        TextSize = opts.Size_ or 13, Font = opts.Bold and Enum.Font.GothamBold or Enum.Font.GothamMedium,
        TextXAlignment = opts.Align or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = parent,
    })
    Lib.RegText(l, opts.Role or "Primary")
    return l
end
-- 按压反馈：按下微缩、松手回弹（触屏与鼠标通用）
function Lib.PressFX(btn, scale, target)
    local sc = Lib.New("UIScale", {Parent = target or btn})
    btn.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
            Lib.T(sc, "Fast", {Scale = scale or 0.94})
        end
    end)
    btn.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
            Lib.T(sc, "Bounce", {Scale = 1})
        end
    end)
    return sc
end
function Lib.Control.Toggle(parent, title, desc, def, onChange)
    local c, s = Lib.Control.Card(parent, desc and 52 or 44)
    Lib.Control.Label(c, title, {Size = UDim2.new(1, -120, 0, 20), Position = UDim2.fromOffset(14, desc and 8 or 12), Bold = true})
    if desc then Lib.Control.Label(c, desc, {Size = UDim2.new(1, -120, 0, 16), Position = UDim2.fromOffset(14, 28), Role = "Secondary", Size_ = 11}) end
    local st = def and true or false
    local bg = Lib.New("TextButton", {Size = UDim2.fromOffset(40, 22), Position = UDim2.new(1, -54, 0.5, -11), BackgroundColor3 = st and Lib.Pal.On or Lib.Pal.Off, Text = "", AutoButtonColor = false, Parent = c})
    Lib.Corner(11, bg)
    local kn = Lib.New("Frame", {Size = UDim2.fromOffset(16, 16), Position = st and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8), BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, Parent = bg})
    Lib.Corner(8, kn); Lib.RegSwitch(bg, function() return st end)
    local function flip()
        st = not st; bg.BackgroundColor3 = st and Lib.Pal.On or Lib.Pal.Off
        Lib.T(kn, "Bounce", {Position = st and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)})
        if onChange then onChange(st) end
    end
    bg.MouseButton1Click:Connect(flip)
    -- 整卡热区：手机上点卡片任意位置都能切换，不用瞄准小开关
    local hitAll = Lib.New("TextButton", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = c})
    hitAll.MouseButton1Click:Connect(flip)
    hitAll.MouseEnter:Connect(function() Lib.T(s, "Normal", {Transparency = 0.55}) end)
    hitAll.MouseLeave:Connect(function() Lib.T(s, "Normal", {Transparency = 0.88}) end)
    Lib.PressFX(hitAll, 0.985, c)
    return c, bg, kn, function() return st end
end
function Lib.Control.Slider(parent, title, min, max, def, onChange, suffix)
    local c = Lib.Control.Card(parent, 50)
    Lib.Control.Label(c, title, {Size = UDim2.new(1, -180, 0, 18), Position = UDim2.fromOffset(14, 6), Bold = true})
    local v = math.clamp(def or min, min, max)
    local valLbl = Lib.Control.Label(c, tostring(math.floor(v+0.5))..(suffix or ""), {Size = UDim2.fromOffset(60, 18), Position = UDim2.new(1, -74, 0, 6), Role = "Secondary", Size_ = 11, Align = Enum.TextXAlignment.Right})
    local track = Lib.New("Frame", {Size = UDim2.new(1, -28, 0, 6), Position = UDim2.fromOffset(14, 34), BackgroundColor3 = Lib.Theme.Item, BorderSizePixel = 0, Parent = c})
    Lib.Corner(3, track); Lib.RegElem(track, "BackgroundColor3", 0.7)
    local rel = (v-min)/math.max(max-min,0.0001)
    local fill = Lib.New("Frame", {Size = UDim2.new(rel,0,1,0), BackgroundColor3 = Lib.Pal.On, BorderSizePixel = 0, Parent = track}); Lib.Corner(3, fill)
    local knob = Lib.New("Frame", {Size = UDim2.fromOffset(14,14), AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.new(rel,0,0.5,0), BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, ZIndex = 2, Parent = track}); Lib.Corner(7, knob)
    local dragging = false
    local function apply(x)
        local r = math.clamp((x - track.AbsolutePosition.X)/math.max(track.AbsoluteSize.X,1), 0, 1)
        local nv = math.floor(min + (max-min)*r + 0.5)
        fill.Size = UDim2.new(r,0,1,0); knob.Position = UDim2.new(r,0,0.5,0)
        valLbl.Text = tostring(nv)..(suffix or "")
        if onChange then onChange(nv) end
    end
    local hit = Lib.New("TextButton", {Size = UDim2.new(1,0,0,30), Position = UDim2.new(0,0,0.5,-15), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = track})
    hit.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = true; apply(i.Position.X) end
    end)
    Lib.C(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then apply(i.Position.X) end
    end)
    Lib.C(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end)
    return c
end
function Lib.Control.Choice(parent, title, options, default, onChange)
    local c = Lib.Control.Card(parent, 46)
    Lib.Control.Label(c, title, {Size = UDim2.new(0.45, 0, 1, 0), Position = UDim2.fromOffset(14, 0), Bold = true})
    local holder = Lib.New("Frame", {Size = UDim2.new(0.55, -14, 1, 0), Position = UDim2.new(0.45, 0, 0, 0), BackgroundTransparency = 1, Parent = c})
    Lib.New("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = holder})
    local cur = default or options[1]
    local pills = {}
    local function paint()
        for k, p in pairs(pills) do
            local sel = (k == cur)
            p.BackgroundColor3 = sel and Lib.Pal.On or Lib.Pal.Off
            p.TextColor3 = sel and Color3.new(1,1,1) or Color3.fromRGB(180,180,180)
        end
    end
    for i, opt in ipairs(options) do
        local pill = Lib.New("TextButton", {
            Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = Lib.Pal.Off, TextColor3 = Color3.fromRGB(180,180,180),
            Text = opt, TextSize = 11, Font = Enum.Font.GothamBold, AutoButtonColor = false, LayoutOrder = i, Parent = holder,
        })
        Lib.Corner(6, pill); Lib.Pad(0, 0, 10, 10, pill)
        Lib.PressFX(pill, 0.92)
        pills[opt] = pill
        pill.MouseButton1Click:Connect(function()
            cur = opt; paint()
            if onChange then onChange(cur) end
        end)
    end
    paint()
    return c
end
function Lib.Control.Input(parent, title, placeholder, default, onChange)
    local c = Lib.Control.Card(parent, 44)
    Lib.Control.Label(c, title, {Size = UDim2.new(0.4, 0, 1, 0), Position = UDim2.fromOffset(14, 0), Bold = true})
    local box = Lib.New("TextBox", {
        Size = UDim2.new(0.6, -14, 0, 26), Position = UDim2.new(0.4, 0, 0.5, -13),
        BackgroundColor3 = Lib.Theme.Item, Text = default or "",
        PlaceholderText = placeholder or "", PlaceholderColor3 = Lib.Pal.Secondary,
        TextColor3 = Lib.Pal.Primary, TextSize = 12, Font = Enum.Font.GothamMedium,
        ClearTextOnFocus = false, Parent = c,
    })
    Lib.Corner(6, box); Lib.RegElem(box, "BackgroundColor3", 0.7); Lib.RegText(box, "Primary")
    box.FocusLost:Connect(function() if onChange then onChange(box.Text) end end)
    return box
end
function Lib.Control.Button(parent, text, opts)
    opts = opts or {}
    local btn = Lib.New("TextButton", {
        Size = opts.Size or UDim2.new(1, 0, 0, 32), Position = opts.Position or UDim2.new(),
        BackgroundColor3 = opts.Primary and Lib.Pal.Primary or Lib.Theme.Item,
        Text = text, TextColor3 = opts.Primary and Lib.Theme.Main or Lib.Pal.Primary,
        TextSize = opts.TextSize or 12, Font = Enum.Font.GothamBold,
        AutoButtonColor = false, Parent = parent,
    })
    Lib.Corner(opts.Radius or 8, btn)
    if not opts.Primary then Lib.RegElem(btn, "BackgroundColor3", 0.7); Lib.RegText(btn, "Primary") end
    local sc = Lib.New("UIScale", {Parent = btn})
    btn.MouseEnter:Connect(function()
        Lib.T(btn, "Fast", {BackgroundColor3 = opts.Primary and Lib.Pal.Primary:Lerp(Lib.Theme.Main, 0.15) or Lib.Theme.Item:Lerp(Lib.Pal.Primary, 0.08)})
    end)
    btn.MouseLeave:Connect(function()
        Lib.T(btn, "Fast", {BackgroundColor3 = opts.Primary and Lib.Pal.Primary or Lib.Theme.Item})
        Lib.T(sc, "Bounce", {Scale = 1})
    end)
    btn.MouseButton1Down:Connect(function() Lib.T(sc, "Fast", {Scale = 0.95}) end)
    btn.MouseButton1Up:Connect(function() Lib.T(sc, "Bounce", {Scale = 1}) end)
    if opts.OnClick then btn.MouseButton1Click:Connect(function() opts.OnClick(btn) end) end
    return btn
end

--==== Tab 系统 ====
function Lib.CreateTabSystem(section, sideScroll, stateKey, onSwitch)
    local views, btns, running = {}, {}, {}
    local marker
    local function MoveMarker(btn, animate)
        if not marker then
            marker = Lib.New("Frame", {Size = UDim2.new(1, -8, 0, 34), BackgroundColor3 = Lib.Pal.Primary, BackgroundTransparency = 0.88, BorderSizePixel = 0, ZIndex = 1, Parent = sideScroll})
            Lib.Corner(7, marker)
        end
        if animate and marker.Visible then Lib.T(marker, "Smooth", {Position = btn.Position})
        else marker.Position = btn.Position; marker.Visible = true end
    end
    local function Switch(name)
        local prev = State[stateKey]
        if prev == name then return end
        State[stateKey] = name
        for n, view in pairs(views) do
            local sel = (n == name)
            if btns[n] then
                Lib.T(btns[n], "Normal", {TextColor3 = sel and Lib.Pal.Primary or Lib.Pal.Secondary})
                local ic = btns[n]:FindFirstChildOfClass("ImageLabel")
                if ic then Lib.T(ic, "Normal", {ImageColor3 = sel and Lib.Pal.Primary or Lib.Pal.Secondary}) end
            end
            if sel then
                view.Visible = true; view.GroupTransparency = 1
                Lib.T(view, "Smooth", {GroupTransparency = 0})
                task.delay(0.5, function()
                    if view.Parent and view.Visible and view.GroupTransparency > 0.9 then
                        view.GroupTransparency = 0
                    end
                end)
                MoveMarker(btns[n], prev ~= nil and prev ~= "")
            elseif view.Visible then
                local old = running[n]; if old then pcall(function() old:Cancel() end) end
                local tw = Svc.Tween:Create(view, Lib.Anim.Normal, {GroupTransparency = 1})
                running[n] = tw
                tw.Completed:Connect(function() if State[stateKey] ~= n then view.Visible = false end end)
                tw:Play()
                task.delay(0.6, function() if State[stateKey] ~= n and view.Visible then view.Visible = false end end)
            end
        end
        if onSwitch then onSwitch(name) end
    end
    local function Make(name, y, iconName)
        local btn = Lib.New("TextButton", {
            Size = UDim2.new(1, -8, 0, 34), Position = UDim2.new(0, 4, 0, y),
            BackgroundColor3 = Color3.new(1,1,1), BackgroundTransparency = 1,
            Text = name, TextColor3 = Lib.Pal.Secondary, TextSize = 13,
            Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Left,
            AutoButtonColor = false, ZIndex = 2, Parent = sideScroll,
        })
        Lib.Pad(0, 0, 32, 0, btn)
        btns[name] = btn
        if iconName then
            local ic = Lib.Icon(btn, iconName, 14, Lib.Pal.Secondary)
            ic.Position = UDim2.new(0, 8, 0.5, -7); ic.ZIndex = 3
            Lib.RegImg(ic)
        end
        local view = Lib.New("CanvasGroup", {Name = name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1, Visible = false, Parent = section})
        views[name] = view
        btn.MouseEnter:Connect(function()
            if State[stateKey] ~= name then
                Lib.T(btn, "Fast", {TextColor3 = Lib.Pal.Primary})
                local ic = btn:FindFirstChildOfClass("ImageLabel")
                if ic then Lib.T(ic, "Fast", {ImageColor3 = Lib.Pal.Primary}) end
            end
        end)
        btn.MouseLeave:Connect(function()
            if State[stateKey] ~= name then
                Lib.T(btn, "Fast", {TextColor3 = Lib.Pal.Secondary})
                local ic = btn:FindFirstChildOfClass("ImageLabel")
                if ic then Lib.T(ic, "Fast", {ImageColor3 = Lib.Pal.Secondary}) end
            end
        end)
        btn.MouseButton1Click:Connect(function() Switch(name) end)
        Lib.PressFX(btn, 0.96)
        return view
    end
    table.insert(Reg.Hooks, function()
        for n, btn in pairs(btns) do
            local sel = State[stateKey] == n
            btn.TextColor3 = sel and Lib.Pal.Primary or Lib.Pal.Secondary
            local ic = btn:FindFirstChildOfClass("ImageLabel")
            if ic then ic.ImageColor3 = sel and Lib.Pal.Primary or Lib.Pal.Secondary end
        end
        if marker then marker.BackgroundColor3 = Lib.Pal.Primary end
    end)
    return Switch, Make
end

--==== 功能：Fly / Speed / Noclip / Anti-AFK ====
local function getHRP() local c = LP.Character; return c and c:FindFirstChild("HumanoidRootPart") end
local function getHum() local c = LP.Character; return c and c:FindFirstChildOfClass("Humanoid") end

local FlyState = { BV = nil, BG = nil, UpBtn = nil, DownBtn = nil, Up = false, Down = false }
-- 手机升降按钮：飞行开启且为触屏设备时出现，按住升/降
local function flyButtonsShow(show)
    if show then
        if FlyState.UpBtn or not UIS.TouchEnabled then return end
        local function mkBtn(offY, isUp)
            local b = Lib.New("TextButton", {Size = UDim2.fromOffset(56, 56), Position = UDim2.new(0, 24, 1, offY), BackgroundColor3 = Lib.Theme.Card, BackgroundTransparency = 0.35, Text = isUp and "▲" or "▼", TextColor3 = Lib.Pal.Primary, TextSize = 20, Font = Enum.Font.GothamBold, BorderSizePixel = 0, Parent = UI.Screen, ZIndex = 60})
            Lib.Corner(28, b)
            b.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then if isUp then FlyState.Up = true else FlyState.Down = true end end end)
            b.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then if isUp then FlyState.Up = false else FlyState.Down = false end end end)
            return b
        end
        FlyState.UpBtn = mkBtn(-150, true)
        FlyState.DownBtn = mkBtn(-86, false)
    else
        if FlyState.UpBtn then pcall(function() FlyState.UpBtn:Destroy() end); FlyState.UpBtn = nil end
        if FlyState.DownBtn then pcall(function() FlyState.DownBtn:Destroy() end); FlyState.DownBtn = nil end
        FlyState.Up, FlyState.Down = false, false
    end
end
local function FlyStart()
    local hrp = getHRP(); local hum = getHum()
    if not hrp or not hum then return end
    hum.PlatformStand = true
    local bv = Instance.new("BodyVelocity", hrp); bv.MaxForce = Vector3.new(1e5,1e5,1e5); bv.Velocity = Vector3.zero; bv.Name = "ATscrity_BV"
    local bg = Instance.new("BodyGyro", hrp); bg.P = 1e4; bg.D = 1e2; bg.MaxTorque = Vector3.new(1e5,1e5,1e5); bg.CFrame = hrp.CFrame; bg.Name = "ATscrity_BG"
    FlyState.BV, FlyState.BG = bv, bg
    flyButtonsShow(true)
end
local function FlyStop()
    local hum = getHum()
    if hum then hum.PlatformStand = false end
    if FlyState.BV then FlyState.BV:Destroy(); FlyState.BV = nil end
    if FlyState.BG then FlyState.BG:Destroy(); FlyState.BG = nil end
    flyButtonsShow(false)
end
Lib.C(RS.Heartbeat, function()
    if not State.Features.Fly then return end
    local bv = FlyState.BV; local hrp = getHRP(); local hum = getHum()
    if not bv or not hrp or not hum then return end
    local cam = workspace.CurrentCamera
    local dir = Vector3.zero
    if UIS:IsKeyDown(Enum.KeyCode.W) then dir = dir + cam.CFrame.LookVector end
    if UIS:IsKeyDown(Enum.KeyCode.S) then dir = dir - cam.CFrame.LookVector end
    if UIS:IsKeyDown(Enum.KeyCode.A) then dir = dir - cam.CFrame.RightVector end
    if UIS:IsKeyDown(Enum.KeyCode.D) then dir = dir + cam.CFrame.RightVector end
    if UIS:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0,1,0) end
    if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.new(0,1,0) end
    -- 手机：摇杆方向（人物移动方向即飞行方向）
    pcall(function()
        local md = hum.MoveDirection
        if md and md.Magnitude > 0.1 then dir = dir + md end
    end)
    if FlyState.Up then dir = dir + Vector3.new(0,1,0) end
    if FlyState.Down then dir = dir - Vector3.new(0,1,0) end
    local targetVel = dir.Magnitude > 0 and dir.Unit * State.FlySpeed or Vector3.zero
    bv.Velocity = bv.Velocity:Lerp(targetVel, 0.25)
    if FlyState.BG then FlyState.BG.CFrame = cam.CFrame end
end)

State.TargetSpeed = nil
local function setSpeed(v)
    State.TargetSpeed = v
    local hum = getHum(); if hum then hum.WalkSpeed = v end
end
local function setJump(v)
    local hum = getHum(); if hum then hum.UseJumpPower = true; hum.JumpPower = v end
end
-- 速度渐变：被游戏重置后也平滑拉回目标值，不出现瞬移式跳变
Lib.C(RS.Heartbeat, function()
    local target = State.TargetSpeed
    if not target then return end
    local hum = getHum(); if not hum then return end
    local cur = hum.WalkSpeed
    if math.abs(cur - target) > 0.5 then hum.WalkSpeed = cur + (target - cur) * 0.2 end
end)

local noclipConn = nil
local function noclipToggle(on)
    if on and not noclipConn then
        noclipConn = Lib.C(RS.Stepped, function()
            local c = LP.Character; if not c then return end
            for _, p in ipairs(c:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
            end
        end)
    elseif not on and noclipConn then
        noclipConn:Disconnect()
        for i, c in ipairs(Lib.Conns) do if c == noclipConn then table.remove(Lib.Conns, i); break end end
        noclipConn = nil
        local c = LP.Character; if c then for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then p.CanCollide = true end end end
    end
end

local antiAfkConn = nil
local function antiAfkToggle(on)
    if on and not antiAfkConn then
        antiAfkConn = Lib.C(LP.Idled, function()
            pcall(function()
                Svc.VU:CaptureController()
                Svc.VU:ClickButton2(Vector2.new())
            end)
        end)
    elseif not on and antiAfkConn then
        antiAfkConn:Disconnect()
        for i, c in ipairs(Lib.Conns) do if c == antiAfkConn then table.remove(Lib.Conns, i); break end end
        antiAfkConn = nil
    end
end

--==== 功能：ESP（透视找人）====
local ESPReg = {}
local ESPColor = Color3.fromRGB(110, 140, 255)
local function espClearChar(c)
    local rec = ESPReg[c]
    if rec then
        if rec.HL then pcall(function() rec.HL:Destroy() end) end
        if rec.BB then pcall(function() rec.BB:Destroy() end) end
        ESPReg[c] = nil
    end
end
local function espAttach(pl, c)
    if not c or pl == LP or ESPReg[c] then return end
    pcall(function()
        local hl = Instance.new("Highlight")
        hl.FillColor = ESPColor; hl.FillTransparency = 0.78
        hl.OutlineColor = ESPColor; hl.OutlineTransparency = 0
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Adornee = c; hl.Parent = c
        local bb = Instance.new("BillboardGui")
        bb.Size = UDim2.new(0, 140, 0, 22); bb.StudsOffset = Vector3.new(0, 3.2, 0)
        bb.AlwaysOnTop = true; bb.Adornee = c
        local head = c:FindFirstChild("Head") or c:FindFirstChildWhichIsA("BasePart")
        if head then bb.Adornee = head; bb.Parent = head else bb.Parent = c end
        local t = Instance.new("TextLabel")
        t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1
        t.Text = pl.DisplayName; t.TextColor3 = Color3.new(1, 1, 1)
        t.TextStrokeTransparency = 0.35; t.TextSize = 12
        t.Font = Enum.Font.GothamBold; t.Parent = bb
        ESPReg[c] = { HL = hl, BB = bb }
    end)
end
local function espScan()
    for _, pl in ipairs(P:GetPlayers()) do
        if pl ~= LP and pl.Character then espAttach(pl, pl.Character) end
    end
    for c in pairs(ESPReg) do
        if not c.Parent then ESPReg[c] = nil end
    end
end
local espConn, espLast = nil, 0
local function espToggle(on)
    if on then
        espScan()
        espConn = Lib.C(RS.Heartbeat, function()
            if not State.Features.ESP then return end
            local now = os.clock()
            if now - espLast < 0.5 then return end
            espLast = now
            espScan()
        end)
    else
        if espConn then
            espConn:Disconnect()
            for i, c in ipairs(Lib.Conns) do if c == espConn then table.remove(Lib.Conns, i); break end end
            espConn = nil
        end
        for c in pairs(ESPReg) do espClearChar(c) end
    end
end

-- 重生自动恢复：角色刷新后已开启的功能自动回来，不用手动重开
Lib.C(LP.CharacterAdded, function()
    task.delay(0.6, function()
        if State.Features.Speed then setSpeed(State.WalkSpeed) end
        if State.Features.Jump then setJump(State.JumpPower) end
        if State.Features.Fly then FlyStop(); FlyStart() end
    end)
end)

local bootOK, bootErr = pcall(function()
--==== 挂载 GUI ====
local Screen = Lib.New("ScreenGui", {Name = "ATscrityV6_" .. tostring(math.random(100000, 999999)), ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999})
pcall(function() if type(gethui) == "function" then Screen.Parent = gethui() else Screen.Parent = game:GetService("CoreGui") end end)
if not Screen.Parent then Screen.Parent = LP:WaitForChild("PlayerGui") end
UI.Screen = Screen; ENV[GUARD].Gui = Screen; ENV[GUARD].Boot = BootGui

local Main = Lib.New("Frame", {Name = "Main", AnchorPoint = Vector2.new(0.5,0.5), Size = UDim2.fromOffset(800, 540), Position = UDim2.fromScale(0.5,0.5), BackgroundColor3 = Lib.Theme.Main, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 5, Parent = Screen})
Lib.Corner(12, Main); Lib.RegElem(Main, "BackgroundColor3", 1)
Lib.Stroke(Lib.Pal.Secondary, 1.2, 0.78, Main)
UI.Main = Main
local vok, vp = pcall(function() return workspace.CurrentCamera.ViewportSize end)
if not vok or not vp or not vp.X then vp = Vector2.new(1280, 720) end
State.FitScale = math.min(1, vp.X / 860, vp.Y / 640)
UI.MainScale = Lib.New("UIScale", {Scale = State.FitScale * 0.88, Parent = Main})
Lib.T(UI.MainScale, "Bounce", {Scale = State.FitScale})

-- 窗口位置钳制：保证标题栏永远留在屏幕内，可随时拖回（须先于窗口按钮定义）
local function clampFor(hAbs)
    local okc, result = pcall(function()
        local okv, vpc = pcall(function() return workspace.CurrentCamera.ViewportSize end)
        if not okv or not vpc or not vpc.X then return Main.Position end
        local fs = (State.FitScale or 1)
        local w = 800 * fs
        local h = (hAbs or 540) * fs
        local p = Main.Position
        local ax = p.X.Scale * vpc.X + p.X.Offset
        local ay = p.Y.Scale * vpc.Y + p.Y.Offset
        if w < vpc.X then ax = math.clamp(ax, w/2, vpc.X - w/2) else ax = vpc.X/2 end
        if h < vpc.Y then ay = math.clamp(ay, h/2, vpc.Y - h/2) else ay = vpc.Y/2 end
        return UDim2.new(0, ax, 0, ay)
    end)
    if okc and result then return result end
    return Main.Position
end

--==== Header ====
local Header = Lib.New("Frame", {Size = UDim2.new(1,0,0,58), BackgroundTransparency = 1, ZIndex = 6, Parent = Main})
local HeaderLine = Lib.New("Frame", {Size = UDim2.new(1,0,0,1), Position = UDim2.new(0,0,1,-1), BackgroundColor3 = Lib.Pal.Secondary, BackgroundTransparency = 0.85, BorderSizePixel = 0, ZIndex = 6, Parent = Header})
Lib.RegElem(HeaderLine, "BackgroundColor3", 0.7)

local LogoIcon = Lib.Icon(Header, "user", 26, Lib.Pal.Primary); LogoIcon.Position = UDim2.fromOffset(16, 16); Lib.RegImg(LogoIcon)
local NameLbl = Lib.New("TextLabel", {Size = UDim2.fromOffset(120,20), Position = UDim2.fromOffset(52,10), BackgroundTransparency = 1, Text = "ATscrity", TextColor3 = Lib.Pal.Primary, TextSize = 14, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, Parent = Header}); Lib.RegText(NameLbl, "Primary")
local VerLbl = Lib.New("TextLabel", {Size = UDim2.fromOffset(120,12), Position = UDim2.fromOffset(52,30), BackgroundTransparency = 1, Text = "v6.9", TextColor3 = Lib.Pal.Secondary, TextSize = 9, Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Left, Parent = Header}); Lib.RegText(VerLbl, "Secondary")

local TopNav = Lib.New("Frame", {Size = UDim2.fromOffset(210,34), AnchorPoint = Vector2.new(0.5,0), Position = UDim2.new(0.5,0,0,12), BackgroundColor3 = Lib.Theme.Item, BackgroundTransparency = 0.4, ZIndex = 7, Parent = Header})
Lib.Corner(9, TopNav); Lib.RegElem(TopNav, "BackgroundColor3", 0.7)
local NAV_ITEMS = {{id = "Home", label = "主页", icon = "home"}, {id = "Settings", label = "设置", icon = "gear"}}
local NAV_W = 96
for i, tab in ipairs(NAV_ITEMS) do
    local btn = Lib.New("TextButton", {Size = UDim2.fromOffset(NAV_W-6, 26), Position = UDim2.fromOffset(4 + (i-1)*NAV_W, 4), BackgroundColor3 = Lib.Pal.Primary, BackgroundTransparency = 1, Text = tab.label, TextColor3 = Lib.Pal.Secondary, TextSize = 12, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = false, Parent = TopNav, ZIndex = 8})
    Lib.Corner(7, btn); Lib.Pad(0,0,30,0,btn)
    local ic = Lib.Icon(btn, tab.icon, 13, Lib.Pal.Secondary); ic.Position = UDim2.new(0, 10, 0.5, -6.5); ic.ZIndex = 9; Lib.RegImg(ic)
    local ind = Lib.New("Frame", {Size = UDim2.fromOffset(24,2), Position = UDim2.new(0.5, -12, 1, -2), BackgroundColor3 = Lib.Pal.Primary, BackgroundTransparency = 1, BorderSizePixel = 0, Parent = btn, ZIndex = 9}); Lib.Corner(1, ind)
    UI.NavButtons[tab.id] = {Btn = btn, Icon = ic, Indicator = ind}
end
function Lib.SwitchMain(id)
    if State.CurrentMain == id then return end
    State.CurrentMain = id
    for bid, rec in pairs(UI.NavButtons) do
        local sel = bid == id
        Lib.T(rec.Btn, "Normal", {TextColor3 = sel and Lib.Pal.Primary or Lib.Pal.Secondary, BackgroundTransparency = sel and 0.88 or 1})
        Lib.T(rec.Icon, "Normal", {ImageColor3 = sel and Lib.Pal.Primary or Lib.Pal.Secondary})
        Lib.T(rec.Indicator, "Normal", {BackgroundTransparency = sel and 0 or 1})
    end
    for sid, sec in pairs(UI.Sections) do sec.Visible = sid == id end
end
for id, rec in pairs(UI.NavButtons) do
    rec.Btn.MouseButton1Click:Connect(function() Lib.SwitchMain(id) end)
    Lib.PressFX(rec.Btn, 0.96)
    rec.Btn.MouseEnter:Connect(function()
        if State.CurrentMain ~= id then Lib.T(rec.Btn, "Fast", {TextColor3 = Lib.Pal.Primary, BackgroundTransparency = 0.92}) end
    end)
    rec.Btn.MouseLeave:Connect(function()
        if State.CurrentMain ~= id then Lib.T(rec.Btn, "Fast", {TextColor3 = Lib.Pal.Secondary, BackgroundTransparency = 1}) end
    end)
end

local WinBtns = Lib.New("Frame", {Size = UDim2.fromOffset(108,30), AnchorPoint = Vector2.new(1,0), Position = UDim2.new(1,-14,0,14), BackgroundTransparency = 1, ZIndex = 7, Parent = Header})
local TopBtnList = {}
local function MakeWinBtn(x, iconName, cb)
    local holder = Lib.New("Frame", {Size = UDim2.fromOffset(28,28), Position = UDim2.fromOffset(x,1), BackgroundColor3 = Lib.Theme.Item, BackgroundTransparency = 0.85, Parent = WinBtns, ZIndex = 8})
    Lib.Corner(7, holder); Lib.RegElem(holder, "BackgroundColor3", 0.7)
    local btn = Lib.New("TextButton", {Size = UDim2.new(1, 8, 1, 8), Position = UDim2.fromOffset(-4, -4), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = holder, ZIndex = 9})
    local ic = Lib.Icon(btn, iconName, 13, Lib.Pal.Secondary); ic.Position = UDim2.new(0.5, -6.5, 0.5, -6.5); ic.ZIndex = 10; Lib.RegImg(ic)
    btn.MouseEnter:Connect(function() Lib.T(holder, "Fast", {BackgroundTransparency = 0.5}) end)
    btn.MouseLeave:Connect(function() Lib.T(holder, "Fast", {BackgroundTransparency = 0.85}) end)
    btn.MouseButton1Click:Connect(cb)
    Lib.PressFX(btn, 0.88, holder)
    table.insert(TopBtnList, holder)
    return btn
end
MakeWinBtn(0,  "minus", function()
    State.Minimized = not State.Minimized
    local hAbs = State.Minimized and 58 or 540
    if UI.Content then UI.Content.Visible = not State.Minimized end
    Lib.T(Main, "Smooth", {Size = UDim2.fromOffset(800, hAbs), Position = clampFor(hAbs)})
end)
MakeWinBtn(38, "gear",  function() Lib.SwitchMain("Settings") end)
MakeWinBtn(76, "x",     function()
    if Lib.AutoSave then pcall(Lib.AutoSave) end
    Lib.T(UI.MainScale, "Fast", {Scale = 0.85})
    ENV[GUARD].Ready = false
    task.delay(0.12, function() pcall(function() Screen:Destroy() end) end)
end)

local Content = Lib.New("Frame", {Size = UDim2.new(1,0,1,-58), Position = UDim2.fromOffset(0,58), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 4, Parent = Main})
UI.Content = Content

-- 拖拽
do
    local handle = Lib.New("Frame", {Size = UDim2.new(1,0,0,58), BackgroundTransparency = 1, Active = true, ZIndex = 1, Parent = Main})
    local dragging, origin, startPos = false, nil, nil
    handle.InputBegan:Connect(function(i)
        if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
        local pos = i.Position
        for _, b in ipairs(TopBtnList) do
            local a, s = b.AbsolutePosition, b.AbsoluteSize
            if pos.X >= a.X and pos.X <= a.X + s.X and pos.Y >= a.Y and pos.Y <= a.Y + s.Y then return end
        end
        for _, rec in pairs(UI.NavButtons) do
            local a, s = rec.Btn.AbsolutePosition, rec.Btn.AbsoluteSize
            if pos.X >= a.X and pos.X <= a.X + s.X and pos.Y >= a.Y and pos.Y <= a.Y + s.Y then return end
        end
        dragging = true; origin = i.Position; startPos = Main.Position
    end)
    Lib.C(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - origin
            Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            Main.Position = clampFor(Main.Size.Y.Offset)
        end
    end)
    Lib.C(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            if dragging then
                dragging = false
                -- v6.9 窗口记忆：松手后记下窗口中心位置，静默保存
                pcall(function()
                    local ap, as = Main.AbsolutePosition, Main.AbsoluteSize
                    State.WindowPos = {X = math.floor(ap.X + as.X / 2 + 0.5), Y = math.floor(ap.Y + as.Y / 2 + 0.5)}
                end)
                if Lib.AutoSave then pcall(Lib.AutoSave) end
            end
        end
    end)
end

-- 右下齿轮
do
    local gear = Lib.New("TextButton", {Size = UDim2.fromOffset(24,24), AnchorPoint = Vector2.new(1,1), Position = UDim2.new(1,-6,1,-6), BackgroundColor3 = Lib.Theme.Item, BackgroundTransparency = 0.5, Text = "", AutoButtonColor = false, Parent = Main, ZIndex = 30})
    Lib.Corner(6, gear); Lib.RegElem(gear, "BackgroundColor3", 0.7); Lib.Stroke(Lib.Pal.Secondary, 1, 0.85, gear)
    local ic = Lib.Icon(gear, "gear", 12, Lib.Pal.Secondary); ic.Position = UDim2.new(0.5,-6,0.5,-6); ic.ZIndex = 31; Lib.RegImg(ic)
    local pop = Lib.New("Frame", {Size = UDim2.fromOffset(190,88), AnchorPoint = Vector2.new(1,1), Position = UDim2.new(1,-6,1,-32), BackgroundColor3 = Lib.Theme.Card, BorderSizePixel = 0, Visible = false, Parent = Main, ZIndex = 31})
    Lib.Corner(10, pop); Lib.RegElem(pop, "BackgroundColor3", 0.5); Lib.Stroke(Lib.Pal.Secondary, 1, 0.7, pop)
    Lib.Control.Label(pop, "窗口大小", {Size = UDim2.new(1,-20,0,16), Position = UDim2.fromOffset(10,8), Bold = true, Size_ = 11})
    local pTrack = Lib.New("Frame", {Size = UDim2.new(1,-20,0,6), Position = UDim2.fromOffset(10,34), BackgroundColor3 = Lib.Theme.Item, BorderSizePixel = 0, Parent = pop, ZIndex = 32})
    Lib.Corner(3, pTrack); Lib.RegElem(pTrack, "BackgroundColor3", 0.7)
    local pFill = Lib.New("Frame", {Size = UDim2.new(0.5,0,1,0), BackgroundColor3 = Lib.Pal.On, BorderSizePixel = 0, Parent = pTrack, ZIndex = 32}); Lib.Corner(3, pFill)
    local pKnob = Lib.New("Frame", {Size = UDim2.fromOffset(14,14), AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.new(0.5,0,0.5,0), BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, Parent = pTrack, ZIndex = 33}); Lib.Corner(7, pKnob)
    Lib.Control.Label(pop, "小 · 中 · 大", {Size = UDim2.new(1,-20,0,14), Position = UDim2.fromOffset(10,60), Role = "Secondary", Size_ = 10, Align = Enum.TextXAlignment.Center})
    local minS, maxS = 0.55, 1.2
    local function applySize(s)
        s = math.clamp(s, minS, maxS); UI.MainScale.Scale = (State.FitScale or 1) * s
        local r = (s - minS)/(maxS - minS)
        pFill.Size = UDim2.new(r, 0, 1, 0); pKnob.Position = UDim2.new(r, 0, 0.5, 0)
        -- v6.9 窗口记忆：记住大小倍率，静默保存
        State.WindowScale = s
        if Lib.AutoSave then pcall(Lib.AutoSave) end
    end
    UI.ApplyWindowSize = applySize
    local pDrag = false
    local pHit = Lib.New("TextButton", {Size = UDim2.new(1,0,0,22), Position = UDim2.new(0,0,0.5,-11), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = pTrack, ZIndex = 34})
    pHit.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            pDrag = true
            local r = math.clamp((i.Position.X - pTrack.AbsolutePosition.X)/math.max(pTrack.AbsoluteSize.X,1), 0, 1)
            applySize(minS + (maxS-minS)*r)
        end
    end)
    Lib.C(UIS.InputChanged, function(i)
        if pDrag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local r = math.clamp((i.Position.X - pTrack.AbsolutePosition.X)/math.max(pTrack.AbsoluteSize.X,1), 0, 1)
            applySize(minS + (maxS-minS)*r)
        end
    end)
    Lib.C(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then pDrag = false end
    end)
    gear.MouseButton1Click:Connect(function() pop.Visible = not pop.Visible end)
end

--==== 通知 ====
do
    local holder = Lib.New("Frame", {Size = UDim2.fromScale(1,1), BackgroundTransparency = 1, ZIndex = 900, Parent = Screen})
    local seq = 0
    function Lib.Notify(opts)
        if not State.Notifs then return end
        opts = opts or {}; seq = seq + 1
        local title, text, dur = opts.Title or "通知", opts.Text or "", opts.Duration or 3.5
        local pos = State.NotifPos or "Bottom Right"
        local right, bottom, center = pos:find("Right") ~= nil, pos:find("Bottom") ~= nil, pos:find("Center") ~= nil
        local ax, ay = center and 0.5 or (right and 1 or 0), bottom and 1 or 0
        local ox, oy = center and 0 or (right and -16 or 16), bottom and -16 or 76
        local card = Lib.New("Frame", {Size = UDim2.fromOffset(260,56), AnchorPoint = Vector2.new(ax,ay), Position = UDim2.new(ax, ox + (right and 40 or -40), ay, oy), BackgroundColor3 = Lib.Theme.Card, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 901, Parent = holder})
        Lib.Corner(10, card)
        local st = Lib.Stroke(Lib.Pal.Secondary, 1, 1, card); Lib.RegElem(card, "BackgroundColor3", 0.5)
        local ic = Lib.Icon(card, "check", 13, Lib.Pal.On); ic.Position = UDim2.new(0, 12, 0.5, -6.5); Lib.RegImg(ic)
        local tl = Lib.New("TextLabel", {Size = UDim2.new(1,-48,0,16), Position = UDim2.fromOffset(32,10), BackgroundTransparency = 1, Text = title, TextColor3 = Lib.Pal.Primary, TextSize = 12, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, TextTransparency = 1, ZIndex = 902, Parent = card}); Lib.RegText(tl, "Primary")
        local ml = Lib.New("TextLabel", {Size = UDim2.new(1,-48,0,14), Position = UDim2.fromOffset(32,28), BackgroundTransparency = 1, Text = text, TextColor3 = Lib.Pal.Secondary, TextSize = 10, Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextTransparency = 1, ZIndex = 902, Parent = card}); Lib.RegText(ml, "Secondary")
        local target = UDim2.new(ax, ox, ay, oy)
        Lib.T(card, "Smooth", {BackgroundTransparency = 0.04, Position = target})
        Lib.T(st, "Smooth", {Transparency = 0.35})
        Lib.T(tl, "Normal", {TextTransparency = 0}); Lib.T(ml, "Normal", {TextTransparency = 0})
        task.delay(dur, function()
            if not card.Parent then return end
            Lib.T(card, "Normal", {BackgroundTransparency = 1, Position = UDim2.new(ax, ox + (right and 32 or -32), ay, oy)})
            Lib.T(st, "Normal", {Transparency = 1}); Lib.T(tl, "Normal", {TextTransparency = 1}); Lib.T(ml, "Normal", {TextTransparency = 1})
            task.wait(0.3); if card.Parent then card:Destroy() end
        end)
    end
end

--==== Section + Tab System ====
local function MakeSection(id, title)
    local sec = Lib.New("CanvasGroup", {Size = UDim2.fromScale(1,1), BackgroundTransparency = 1, Visible = (id == "Home"), Parent = Content})
    UI.Sections[id] = sec
    local tl = Lib.New("TextLabel", {Size = UDim2.new(1,-30,0,26), Position = UDim2.fromOffset(20, 8), BackgroundTransparency = 1, Text = title, TextColor3 = Lib.Pal.Primary, TextSize = 18, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, Parent = sec}); Lib.RegText(tl, "Primary")
    local sideBar = Lib.New("Frame", {Size = UDim2.new(0, 180, 1, -38), Position = UDim2.fromOffset(0, 38), BackgroundTransparency = 1, Parent = sec})
    local tabScroll = Lib.New("ScrollingFrame", {Size = UDim2.new(1,-8,1,-8), Position = UDim2.fromOffset(4, 4), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, ScrollBarImageColor3 = Lib.Pal.Secondary, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = sideBar})
    return sec, sideBar, tabScroll
end
local HomeSec, _, HomeTabs = MakeSection("Home", "主页")
local SetSec, _, SetTabs = MakeSection("Settings", "设置")
local HomeSwitch, HomeMake = Lib.CreateTabSystem(HomeSec, HomeTabs, "HomePageKey")
local SetSwitch, SetMake = Lib.CreateTabSystem(SetSec, SetTabs, "SettingsPageKey")

local function MakeScroll(view)
    local sc = Lib.New("ScrollingFrame", {Size = UDim2.new(1,-200,1,-48), Position = UDim2.fromOffset(190,38), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, ScrollBarImageColor3 = Lib.Pal.Secondary, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = view})
    Lib.New("UIListLayout", {Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = sc})
    Lib.Pad(4, 14, 4, 8, sc)
    return sc
end

--==== HUD 系统 ====
local HudFrame
do
    HudFrame = Lib.New("Frame", {Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = Lib.Theme.Card, BackgroundTransparency = 0.15, BorderSizePixel = 0, Visible = false, ZIndex = 8, Parent = Screen})
    Lib.Corner(8, HudFrame); Lib.RegElem(HudFrame, "BackgroundColor3", 0.5)
    Lib.New("UIListLayout", {Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder, Parent = HudFrame})
    Lib.Pad(8, 8, 12, 12, HudFrame)
    UI.HudLabels = {}
    for i, key in ipairs({"FPS","Ping","Players","Time"}) do
        local l = Lib.New("TextLabel", {Size = UDim2.fromOffset(0,16), AutomaticSize = Enum.AutomaticSize.XY, BackgroundTransparency = 1, Text = "", TextColor3 = Lib.Pal.Primary, TextSize = 13, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = i, ZIndex = 9, Parent = HudFrame})
        Lib.RegText(l, "Primary")
        UI.HudLabels[key] = l
    end
    local hudScale = Lib.New("UIScale", {Scale = 1, Parent = HudFrame})
    UI.HudScale = hudScale

    local function placeHud()
        local pos = State.HUD.Position
        local top, right = pos:find("Top") ~= nil, pos:find("Right") ~= nil
        HudFrame.AnchorPoint = Vector2.new(right and 1 or 0, top and 0 or 1)
        HudFrame.Position = UDim2.new(right and 1 or 0, right and -12 or 12, top and 0 or 1, top and 60 or -12)
    end
    placeHud()

    local frames, lastT = 0, os.clock()
    Lib.C(RS.RenderStepped, function()
        frames = frames + 1
        local t = os.clock()
        if t - lastT < 0.5 then return end
        local fps = math.floor(frames/(t-lastT) + 0.5)
        local okp, ping = pcall(function() return math.floor(Svc.Stats.Network.ServerStatsItem["Data Ping"]:GetValue()) end)
        local plrs = #P:GetPlayers()
        local now = os.date("%H:%M:%S")
        frames, lastT = 0, t
        if not State.HUD.Enabled then return end
        HudFrame.Visible = true
        hudScale.Scale = State.HUD.Scale / 100
        HudFrame.BackgroundTransparency = 1 - State.HUD.Opacity / 100
        UI.HudLabels.FPS.Visible = State.HUD.FPS; UI.HudLabels.FPS.Text = "FPS  " .. fps
        UI.HudLabels.Ping.Visible = State.HUD.Ping; UI.HudLabels.Ping.Text = "Ping  " .. (okp and ping or 0) .. " ms"
        UI.HudLabels.Players.Visible = State.HUD.Players; UI.HudLabels.Players.Text = "Players  " .. plrs
        UI.HudLabels.Time.Visible = State.HUD.Time; UI.HudLabels.Time.Text = now
        placeHud()
    end)
end

--==== Config 系统 ====
local CONFIG_DIR = "ATscrity_Configs"
if makefolder and isfolder and not isfolder(CONFIG_DIR) then pcall(makefolder, CONFIG_DIR) end
local function saveConfig(name)
    if not writefile or not HS then return end
    local data = {
        CornerRadius = State.CornerRadius, ThemeIndex = State.ThemeIndex,
        WindowTransparency = State.WindowTransparency, PanelTransparency = State.PanelTransparency,
        Notifs = State.Notifs, NotifPos = State.NotifPos,
        HUD = State.HUD, Binds = State.Binds,
        FlySpeed = State.FlySpeed, WalkSpeed = State.WalkSpeed, JumpPower = State.JumpPower,
        Features = State.Features,
        WindowScale = State.WindowScale, WindowPos = State.WindowPos,
    }
    pcall(writefile, CONFIG_DIR .. "/" .. name .. ".json", HS:JSONEncode(data))
end
local function loadConfig(name, skipFeatures)
    if not isfile or not readfile or not HS then return false end
    local path = CONFIG_DIR .. "/" .. name .. ".json"
    if not isfile(path) then return false end
    local ok, data = pcall(function() return HS:JSONDecode(readfile(path)) end)
    if not ok or type(data) ~= "table" then return false end
    State.CornerRadius = data.CornerRadius or State.CornerRadius
    State.WindowTransparency = data.WindowTransparency or 0
    State.PanelTransparency = data.PanelTransparency or 0
    State.Notifs = data.Notifs ~= false
    State.NotifPos = data.NotifPos or State.NotifPos
    State.HUD = data.HUD or State.HUD
    State.Binds = data.Binds or {}
    State.FlySpeed = data.FlySpeed or 50
    State.WalkSpeed = data.WalkSpeed or 16
    State.JumpPower = data.JumpPower or 50
    if type(data.WindowScale) == "number" then State.WindowScale = data.WindowScale end
    if type(data.WindowPos) == "table" and type(data.WindowPos.X) == "number" and type(data.WindowPos.Y) == "number" then
        State.WindowPos = data.WindowPos
    end
    if not skipFeatures then State.Features = data.Features or State.Features end
    if data.ThemeIndex and Lib.Presets[data.ThemeIndex] then Lib.ApplyTheme(data.ThemeIndex) end
    return true
end
local function listConfigs()
    local out = {}
    if listfiles and isfolder and isfolder(CONFIG_DIR) then
        for _, f in ipairs(listfiles(CONFIG_DIR)) do
            local name = f:match("([^/\\]+)%.json$")
            if name then table.insert(out, name) end
        end
    end
    return out
end
-- 自动记忆：改动后 1 秒静默保存到 auto 配置
local savePending = false
function Lib.AutoSave()
    if savePending then return end
    savePending = true
    task.delay(1, function()
        savePending = false
        pcall(saveConfig, "auto")
    end)
end

--==== Binds 系统 ====
local bindCapture = nil
Lib.C(UIS.InputBegan, function(input, processed)
    if bindCapture then
        if input.KeyCode == Enum.KeyCode.Backspace then
            State.Binds[bindCapture] = nil
            bindCapture = nil
            Lib.Notify({Title="绑定", Text="已清除"})
            return
        end
        if input.KeyCode ~= Enum.KeyCode.Unknown then
            State.Binds[bindCapture] = input.KeyCode.Name
            bindCapture = nil
            Lib.Notify({Title="绑定", Text="已绑定到 " .. input.KeyCode.Name})
            return
        end
    end
    if processed then return end
    for feat, keyName in pairs(State.Binds) do
        if input.KeyCode.Name == keyName then
            if State.Features[feat] ~= nil then
                State.Features[feat] = not State.Features[feat]
                if feat == "Fly" then if State.Features.Fly then FlyStart() else FlyStop() end
                elseif feat == "Speed" then setSpeed(State.Features.Speed and State.WalkSpeed or 16)
                elseif feat == "Jump" then setJump(State.Features.Jump and State.JumpPower or 50)
                elseif feat == "Noclip" then noclipToggle(State.Features.Noclip)
                elseif feat == "AntiAFK" then antiAfkToggle(State.Features.AntiAFK)
                elseif feat == "ESP" then espToggle(State.Features.ESP) end
                Lib.Notify({Title = feat, Text = State.Features[feat] and "开启" or "关闭"})
            end
        end
    end
end)

--==== Home 页 ====
do
    local view = HomeMake("Overview", 4, "home")
    local sc = MakeScroll(view)
    local title = Lib.New("TextLabel", {Size = UDim2.new(1,0,0,22), BackgroundTransparency = 1, Text = "概览", TextColor3 = Lib.Pal.Primary, TextSize = 16, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, Parent = sc}); Lib.RegText(title, "Primary")
    local statRow = Lib.New("Frame", {Size = UDim2.new(1,0,0,90), BackgroundTransparency = 1, LayoutOrder = 2, Parent = sc})
    Lib.New("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0,8), Parent = statRow})
    local statTitles = {"帧率","延迟","玩家"}; local statIcons = {"flame","bell","users"}; local statLabels = {}
    for i = 1, 3 do
        local c = Lib.Control.Card(statRow, 90); c.Size = UDim2.new(0.333, -6, 0, 90); c.LayoutOrder = i
        Lib.Control.Label(c, statTitles[i], {Size = UDim2.new(1,-30,0,14), Position = UDim2.fromOffset(12,10), Role = "Secondary", Size_ = 11})
        local ic = Lib.Icon(c, statIcons[i], 14, Lib.Pal.Secondary); ic.Position = UDim2.new(1,-26,0,10); Lib.RegImg(ic)
        local v = Lib.New("TextLabel", {Size = UDim2.new(1,-24,0,32), Position = UDim2.fromOffset(12,38), BackgroundTransparency = 1, Text = "—", TextColor3 = Lib.Pal.Primary, TextSize = 24, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, Parent = c}); Lib.RegText(v, "Primary")
        statLabels[i] = v
    end
    local frames, lastT = 0, os.clock()
    Lib.C(RS.RenderStepped, function()
        frames = frames + 1; local t = os.clock()
        if t - lastT >= 0.5 then
            local fps = math.floor(frames/(t-lastT) + 0.5)
            local okp, ping = pcall(function() return math.floor(Svc.Stats.Network.ServerStatsItem["Data Ping"]:GetValue()) end)
            statLabels[1].Text = tostring(fps)
            statLabels[2].Text = tostring(okp and ping or 0) .. " ms"
            statLabels[3].Text = tostring(#P:GetPlayers())
            frames, lastT = 0, t
        end
    end)
    -- 功能开关
    local featHeader = Lib.New("TextLabel", {Size = UDim2.new(1,0,0,22), BackgroundTransparency = 1, Text = "快捷功能", TextColor3 = Lib.Pal.Primary, TextSize = 14, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 3, Parent = sc}); Lib.RegText(featHeader, "Primary")
    local function makeSlider(parent, y, min, max, get, set, suffix, onText)
        local v0 = math.clamp(get(), min, max)
        local valLbl = Lib.Control.Label(parent, tostring(math.floor(v0+0.5))..(suffix or ""), {Size = UDim2.fromOffset(70, 14), Position = UDim2.new(1, -84, 0, y - 17), Role = "Secondary", Size_ = 11, Align = Enum.TextXAlignment.Right})
        local track = Lib.New("Frame", {Size = UDim2.new(1, -28, 0, 6), Position = UDim2.new(0, 14, 0, y), BackgroundColor3 = Lib.Theme.Item, BorderSizePixel = 0, Parent = parent})
        Lib.Corner(3, track); Lib.RegElem(track, "BackgroundColor3", 0.7)
        local rel = (v0 - min)/math.max(max - min, 0.0001)
        local fill = Lib.New("Frame", {Size = UDim2.new(rel, 0, 1, 0), BackgroundColor3 = Lib.Pal.On, BorderSizePixel = 0, Parent = track}); Lib.Corner(3, fill)
        local knob = Lib.New("Frame", {Size = UDim2.fromOffset(14,14), AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.new(rel,0,0.5,0), BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, ZIndex = 2, Parent = track}); Lib.Corner(7, knob)
        local dragging = false
        local function apply(x)
            local r = math.clamp((x - track.AbsolutePosition.X)/math.max(track.AbsoluteSize.X, 1), 0, 1)
            local nv = math.floor(min + (max - min)*r + 0.5)
            fill.Size = UDim2.new(r, 0, 1, 0); knob.Position = UDim2.new(r, 0, 0.5, 0)
            valLbl.Text = tostring(nv)..(suffix or "")
            set(nv)
            if onText then onText(nv) end
            if Lib.AutoSave then pcall(Lib.AutoSave) end
        end
        local hit = Lib.New("TextButton", {Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 0.5, -13), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = track})
        hit.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = true; apply(i.Position.X) end
        end)
        Lib.C(UIS.InputChanged, function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then apply(i.Position.X) end
        end)
        Lib.C(UIS.InputEnded, function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
        end)
    end
    local function addFeature(order, name, desc, iconName, onToggle, slider)
        local c = Lib.Control.Card(sc, slider and 88 or 52); c.LayoutOrder = order
        local ic = Lib.Icon(c, iconName, 16, Lib.Pal.Secondary); ic.Position = UDim2.fromOffset(14, 18); Lib.RegImg(ic)
        Lib.Control.Label(c, name, {Size = UDim2.new(1,-100,0,18), Position = UDim2.fromOffset(40, 8), Bold = true})
        local descLbl = Lib.Control.Label(c, desc, {Size = UDim2.new(1,-100,0,14), Position = UDim2.fromOffset(40, 26), Role = "Secondary", Size_ = 11})
        local st = State.Features[name] or false
        local bg = Lib.New("TextButton", {Size = UDim2.fromOffset(40,22), Position = slider and UDim2.new(1,-54,0,10) or UDim2.new(1,-54,0.5,-11), BackgroundColor3 = st and Lib.Pal.On or Lib.Pal.Off, Text = "", AutoButtonColor = false, Parent = c}); Lib.Corner(11, bg)
        local kn = Lib.New("Frame", {Size = UDim2.fromOffset(16,16), Position = st and UDim2.new(1,-19,0.5,-8) or UDim2.new(0,3,0.5,-8), BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, Parent = bg}); Lib.Corner(8, kn)
        Lib.RegSwitch(bg, function() return State.Features[name] end)
        bg.MouseButton1Click:Connect(function()
            State.Features[name] = not State.Features[name]
            bg.BackgroundColor3 = State.Features[name] and Lib.Pal.On or Lib.Pal.Off
            Lib.T(kn, "Bounce", {Position = State.Features[name] and UDim2.new(1,-19,0.5,-8) or UDim2.new(0,3,0.5,-8)})
            if onToggle then onToggle(State.Features[name]) end
            Lib.Notify({Title = name, Text = State.Features[name] and "开启" or "关闭"})
            if Lib.AutoSave then pcall(Lib.AutoSave) end
        end)
        if slider then
            makeSlider(c, 66, slider.min, slider.max, slider.get, slider.set, slider.suffix or "", function(nv) descLbl.Text = slider.fmt(nv) end)
        end
        return bg, kn
    end
    addFeature(4, "ESP", "透视找人：隔墙高亮所有玩家 + 头顶名字", "body", function(v) espToggle(v) end)
    addFeature(5, "Fly", "自由飞行（电脑WASD / 手机摇杆，▲▼升降）", "flame", function(v) if v then FlyStart() else FlyStop() end end,
        {min = 20, max = 200, get = function() return State.FlySpeed end, set = function(v) State.FlySpeed = v end, fmt = function(v) return "飞行速度 " .. v end})
    addFeature(6, "Speed", "行走速度提升到 " .. State.WalkSpeed, "play", function(v) setSpeed(v and State.WalkSpeed or 16) end,
        {min = 16, max = 200, get = function() return State.WalkSpeed end, set = function(v) State.WalkSpeed = v; if State.Features.Speed then setSpeed(v) end end, fmt = function(v) return "行走速度提升到 " .. v end})
    addFeature(7, "Jump", "跳跃高度提升到 " .. State.JumpPower, "layers", function(v) setJump(v and State.JumpPower or 50) end,
        {min = 50, max = 300, get = function() return State.JumpPower end, set = function(v) State.JumpPower = v; if State.Features.Jump then setJump(v) end end, fmt = function(v) return "跳跃高度提升到 " .. v end})
    addFeature(8, "Noclip", "穿墙", "shield", function(v) noclipToggle(v) end)
    addFeature(9, "AntiAFK", "防掉线", "shield", function(v) antiAfkToggle(v) end)
end

-- Account
do
    local view = HomeMake("Account", 42, "user")
    local sc = MakeScroll(view)
    local function row(title, value)
        local c = Lib.Control.Card(sc, 48)
        Lib.Control.Label(c, title, {Size = UDim2.new(0.5,0,1,0), Position = UDim2.fromOffset(14,0), Role = "Secondary", Size_ = 12})
        local v = Lib.New("TextLabel", {Size = UDim2.new(0.5,-14,1,0), Position = UDim2.new(0.5,0,0,0), BackgroundTransparency = 1, Text = value, TextColor3 = Lib.Pal.Primary, TextSize = 13, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Right, Parent = c}); Lib.RegText(v, "Primary")
    end
    row("显示名", LP.DisplayName); row("用户名", "@" .. LP.Name); row("用户 ID", tostring(LP.UserId)); row("账号年龄", tostring(LP.AccountAge) .. " 天")
end

-- UpdateLog
do
    local view = HomeMake("UpdateLog", 80, "layers")
    local sc = MakeScroll(view)
    local card = Lib.Control.Card(sc, 84)
    Lib.Control.Label(card, "v6.9 · ESP透视 + 手机飞行", {Size = UDim2.new(1,-20,0,20), Position = UDim2.fromOffset(14,10), Bold = true})
    Lib.Control.Label(card, "ESP隔墙透视+头顶名字 · 手机飞行（摇杆方向+升降按钮） · 功能图标区分 · 自动记忆 · 窗口防丢 · HUD · Binds · Config", {Size = UDim2.new(1,-24,0,32), Position = UDim2.fromOffset(14,38), Role = "Secondary", Size_ = 11})
end

-- ExecutorTest
do
    local view = HomeMake("ExecutorTest", 118, "shield")
    local sc = MakeScroll(view)
    local card = Lib.Control.Card(sc, 72)
    Lib.Control.Label(card, "环境检测", {Size = UDim2.new(1,-180,0,20), Position = UDim2.fromOffset(14,12), Bold = true})
    Lib.Control.Label(card, "点击右侧按钮运行", {Size = UDim2.new(1,-180,0,16), Position = UDim2.fromOffset(14,36), Role = "Secondary", Size_ = 11})
    Lib.Control.Button(card, "运行", {Size = UDim2.fromOffset(100,28), Position = UDim2.new(1,-114,0.5,-14), Primary = true, OnClick = function()
        local checks = {writefile = type(writefile), readfile = type(readfile), getgenv = type(getgenv), gethui = type(gethui), hookfunction = type(hookfunction), newcclosure = type(newcclosure), request = type(request)}
        local pass, fail = 0, 0
        for k, v in pairs(checks) do if v == "function" then pass = pass + 1 else fail = fail + 1 end end
        Lib.Notify({Title = "检测", Text = "通过 " .. pass .. " · 缺失 " .. fail})
    end})
end

--==== Settings Appearance ====
do
    local view = SetMake("Appearance", 4, "palette")
    local sc = MakeScroll(view)
    local tabBar = Lib.New("Frame", {Size = UDim2.new(1,0,0,32), BackgroundColor3 = Lib.Theme.Item, BackgroundTransparency = 0.4, LayoutOrder = 1, Parent = sc})
    Lib.Corner(8, tabBar); Lib.RegElem(tabBar, "BackgroundColor3", 0.7)
    local innerHolder = Lib.New("Frame", {Size = UDim2.fromScale(1,1), Position = UDim2.fromOffset(4,4), BackgroundTransparency = 1, Parent = tabBar})
    Lib.New("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0,4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = innerHolder})
    local InnerNames = {"Theme","Window","Background","Notifications","Language","Interface"}
    local innerPills, innerPages, curInner = {}, {}, "Theme"
    local pageHolder = Lib.New("Frame", {Size = UDim2.new(1,0,0,0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, BackgroundTransparency = 1, Parent = sc})
    Lib.New("UIListLayout", {Padding = UDim.new(0,10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = pageHolder})
    local function ShowInner(name)
        curInner = name
        for n, pill in pairs(innerPills) do
            local sel = n == name
            pill.BackgroundColor3 = sel and Lib.Pal.On or Lib.Pal.Off
            pill.TextColor3 = sel and Color3.new(1,1,1) or Color3.fromRGB(180,180,180)
        end
        for n, page in pairs(innerPages) do page.Visible = n == name end
    end
    for i, name in ipairs(InnerNames) do
        local pill = Lib.New("TextButton", {Size = UDim2.fromOffset(0,22), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = i, BackgroundColor3 = Lib.Pal.Off, TextColor3 = Color3.fromRGB(180,180,180), Text = name, TextSize = 10, Font = Enum.Font.GothamBold, AutoButtonColor = false, Parent = innerHolder})
        Lib.Corner(6, pill); Lib.Pad(0,0,10,10,pill)
        innerPills[name] = pill
        pill.MouseButton1Click:Connect(function() ShowInner(name) end)
        local page = Lib.New("Frame", {Size = UDim2.new(1,0,0,0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Visible = (name == "Theme"), Parent = pageHolder})
        Lib.New("UIListLayout", {Padding = UDim.new(0,10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = page})
        innerPages[name] = page
        if name == "Theme" then
            local gridFrame = Lib.New("Frame", {Size = UDim2.new(1,0,0,100), BackgroundTransparency = 1, Parent = page})
            Lib.New("UIGridLayout", {CellSize = UDim2.new(0.083,-4,0,44), CellPadding = UDim2.fromOffset(4,6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = gridFrame})
            local swatches = {}
            local function paintSwatch()
                for idx, sw in pairs(swatches) do Lib.T(sw.Stroke, "Normal", {Transparency = (State.ThemeIndex == idx) and 0 or 1}) end
            end
            for i, color in ipairs(Lib.Presets) do
                local stroke = Lib.Stroke(Lib.Pal.Primary, 2, 1, nil)
                local sw = Lib.New("TextButton", {BackgroundColor3 = color, Text = "", AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i, Parent = gridFrame, stroke})
                Lib.Corner(8, sw); stroke.Parent = sw
                swatches[i] = {Stroke = stroke}
                sw.MouseButton1Click:Connect(function() State.ThemeIndex = i; Lib.ApplyTheme(i); paintSwatch() end)
            end
            table.insert(Reg.Hooks, function() for _, sw in pairs(swatches) do sw.Stroke.Color = Lib.Pal.Primary end; paintSwatch() end)
            Lib.Control.Slider(page, "角落半径", 0, 28, State.CornerRadius, function(v) State.CornerRadius = v; for _, c in ipairs(Main:GetDescendants()) do if c:IsA("UICorner") then c.CornerRadius = UDim.new(0, v) end end end, " px")
            Lib.Control.Slider(page, "窗口透明度", 0, 80, State.WindowTransparency, function(v) State.WindowTransparency = v; Lib.T(Main, "Normal", {BackgroundTransparency = v/100}) end, "%")
            Lib.Control.Slider(page, "面板透明度", 0, 100, State.PanelTransparency, function(v) State.PanelTransparency = v; for el, info in pairs(Reg.ThemeElements) do if el.Parent and info.F == 0.5 then Lib.T(el, "Normal", {BackgroundTransparency = v/100}) end end end, "%")
        elseif name == "Window" then
            Lib.Control.Choice(page, "导航样式", {"Classic","Floating Dock","Segmented"}, "Classic", function() end)
            Lib.Control.Toggle(page, "隐藏 Logo", "隐藏顶栏图标", false, function(v) LogoIcon.Visible = not v end)
            Lib.Control.Toggle(page, "隐藏名称", "隐藏 ATscrity 文字", false, function(v) NameLbl.Visible = not v; VerLbl.Visible = not v end)
        elseif name == "Background" then
            Lib.Control.Input(page, "背景 ID", "输入图片 Asset ID", "", function() end)
            Lib.Control.Slider(page, "背景透明度", 10, 100, 85, function() end, "%")
        elseif name == "Notifications" then
            Lib.Control.Toggle(page, "系统通知", "启用通知弹出", State.Notifs, function(v) State.Notifs = v end)
            Lib.Control.Choice(page, "通知位置", {"Top Left","Top Center","Top Right","Bottom Left","Bottom Center","Bottom Right"}, "Bottom Right", function(v) State.NotifPos = v end)
        elseif name == "Language" then
            Lib.Control.Choice(page, "界面语言", {"English","Русский"}, "English", function() end)
        elseif name == "Interface" then
            Lib.Control.Choice(page, "字体", {"Gotham","Ubuntu","SourceSans","SciFi"}, "Gotham", function() end)
        end
    end
    ShowInner("Theme")
end

--==== Settings Config ====
do
    local view = SetMake("Config", 42, "layers")
    local sc = MakeScroll(view)
    local nameInput = Lib.Control.Input(sc, "配置名称", "输入名称", "", function() end)
    Lib.Control.Button(sc, "保存当前配置", {Size = UDim2.new(1,0,0,32), Primary = true, OnClick = function()
        local nm = nameInput.Text
        if nm == "" then nm = "default" end
        saveConfig(nm)
        Lib.Notify({Title = "配置", Text = "已保存 " .. nm})
    end})
    local cfgList = Lib.New("Frame", {Size = UDim2.new(1,0,0,0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 10, Parent = sc})
    Lib.New("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = cfgList})
    local function rebuild()
        for _, c in ipairs(cfgList:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
        local names = listConfigs()
        local shown = {}
        for _, nm in ipairs(names) do if nm ~= "auto" then table.insert(shown, nm) end end
        if #shown == 0 then
            Lib.Control.Label(cfgList, "暂无保存的配置", {Size = UDim2.new(1,0,0,20), Role = "Secondary", Size_ = 11})
            return
        end
        for i, nm in ipairs(shown) do
            local row = Lib.Control.Card(cfgList, 40)
            Lib.Control.Label(row, nm, {Size = UDim2.new(1,-140,1,0), Position = UDim2.fromOffset(14,0), Bold = true})
            Lib.Control.Button(row, "加载", {Size = UDim2.fromOffset(60,26), Position = UDim2.new(1,-70,0.5,-13), Primary = true, OnClick = function()
                if loadConfig(nm) then Lib.Notify({Title = "配置", Text = "已加载 " .. nm}) end
            end})
            Lib.Control.Button(row, "×", {Size = UDim2.fromOffset(26,26), Position = UDim2.new(1,-34,0.5,-13), OnClick = function()
                if delfile then pcall(delfile, CONFIG_DIR .. "/" .. nm .. ".json") end
                rebuild()
            end})
        end
    end
    table.insert(Reg.Hooks, rebuild)
    task.spawn(function()
        while true do
            task.wait(0.8)
            if UI.Sections.Settings and UI.Sections.Settings.Visible and State.SettingsPageKey == "Config" then
                pcall(rebuild)
            end
        end
    end)
    rebuild()
end

--==== Settings Binds ====
do
    local view = SetMake("Binds", 80, "key")
    local sc = MakeScroll(view)
    local feats = {"Fly","Speed","Jump","Noclip","AntiAFK"}
    for _, name in ipairs(feats) do
        local row = Lib.Control.Card(sc, 44)
        Lib.Control.Label(row, name, {Size = UDim2.new(0.5,0,1,0), Position = UDim2.fromOffset(14,0), Bold = true})
        local keyBtn = Lib.New("TextButton", {Size = UDim2.fromOffset(80,26), Position = UDim2.new(1,-94,0.5,-13), BackgroundColor3 = Lib.Theme.Item, Text = State.Binds[name] or "—", TextColor3 = Lib.Pal.Primary, TextSize = 11, Font = Enum.Font.GothamBold, AutoButtonColor = false, Parent = row})
        Lib.Corner(6, keyBtn); Lib.RegElem(keyBtn, "BackgroundColor3", 0.7); Lib.RegText(keyBtn, "Primary")
        keyBtn.MouseButton1Click:Connect(function()
            bindCapture = name
            keyBtn.Text = "..."
        end)
    end
end

--==== Settings HUD ====
do
    local view = SetMake("HUD", 118, "bell")
    local sc = MakeScroll(view)
    Lib.Control.Toggle(sc, "启用 HUD", "屏幕上显示信息面板", State.HUD.Enabled, function(v) State.HUD.Enabled = v; HudFrame.Visible = v end)
    Lib.Control.Choice(sc, "HUD 位置", {"Top Left","Top Right","Bottom Left","Bottom Right"}, "Bottom Left", function(v) State.HUD.Position = v end)
    Lib.Control.Slider(sc, "HUD 大小", 70, 150, State.HUD.Scale, function(v) State.HUD.Scale = v end, "%")
    Lib.Control.Slider(sc, "HUD 透明度", 20, 100, State.HUD.Opacity, function(v) State.HUD.Opacity = v end, "%")
    Lib.Control.Toggle(sc, "显示 FPS", "", true, function(v) State.HUD.FPS = v end)
    Lib.Control.Toggle(sc, "显示 Ping", "", true, function(v) State.HUD.Ping = v end)
    Lib.Control.Toggle(sc, "显示玩家数", "", false, function(v) State.HUD.Players = v end)
    Lib.Control.Toggle(sc, "显示时钟", "", false, function(v) State.HUD.Time = v end)
end

--==== Settings Music ====
do
    local view = SetMake("Music", 156, "music")
    local sc = MakeScroll(view)
    local card = Lib.Control.Card(sc, 96)
    Lib.Control.Label(card, "音乐播放器", {Size = UDim2.new(1,-20,0,20), Position = UDim2.fromOffset(14,12), Bold = true})
    Lib.Control.Label(card, "NO TRACK", {Size = UDim2.new(1,-20,0,16), Position = UDim2.fromOffset(14,34), Role = "Secondary", Size_ = 11})
    Lib.Control.Button(card, "▶", {Size = UDim2.fromOffset(42,42), Position = UDim2.fromOffset(14,46), Primary = true, OnClick = function() Lib.Notify({Title="音乐", Text="音乐播放待接入"}) end})
end



--==== 首次激活 ====
State.HomePageKey = ""
HomeSwitch("Overview")
State.SettingsPageKey = ""
SetSwitch("Appearance")
Lib.SwitchMain("Home")
Lib.ApplyTheme(1, true)

--==== 自动记忆恢复（仅外观与数值，功能开关不自动开启）====
task.spawn(function()
    if loadConfig("auto", true) then
        pcall(function()
            for _, c in ipairs(Main:GetDescendants()) do
                if c:IsA("UICorner") then c.CornerRadius = UDim.new(0, State.CornerRadius) end
            end
        end)
        pcall(function() Main.BackgroundTransparency = State.WindowTransparency / 100 end)
        -- v6.9 窗口记忆：等开场动画结束后，把窗口大小和位置放回上次的样子
        task.delay(0.6, function()
            pcall(function()
                if State.WindowPos then
                    Main.Position = UDim2.new(0, State.WindowPos.X, 0, State.WindowPos.Y)
                    Main.Position = clampFor(Main.Size.Y.Offset)
                end
            end)
            pcall(function()
                if State.WindowScale and UI.ApplyWindowSize then UI.ApplyWindowSize(State.WindowScale) end
            end)
        end)
    end
end)

--==== 启动完成 ====
ENV[GUARD].Ready = true
task.delay(0.4, function()
    Lib.Notify({Title = "ATscrity UI v6.9", Text = "已加载 · 窗口位置大小自动记忆 · 触控升级", Duration = 3})
end)
print("[ATscrity] v6.9 已加载")
end)

if bootOK then
    BootLbl.Text = "ATscrity v6.9 已启动"
    task.delay(1.2, function() pcall(function() BootGui:Destroy() end) end)
else
    BootLbl.Text = "ATscrity 启动失败：" .. tostring(bootErr)
    BootLbl.TextColor3 = Color3.new(1, 0.35, 0.35)
    BootLbl.TextWrapped = true
    BootLbl.Size = UDim2.new(1, -20, 0, 200)
end