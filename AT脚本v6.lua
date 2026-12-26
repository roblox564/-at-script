--====================================================================
-- AT脚本 v6.0.0 · EPIC PRO (AT Team Ultimate Rebuild)
-- 单文件 · 适配 Delta 移动端/PC · 真音乐/真视频/真3D/真音频/真雷达
--====================================================================

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("RunService")
local TS = game:GetService("TweenService")
local CG = game:GetService("CoreGui")
local SS = game:GetService("SoundService")
local HS = game:GetService("HttpService")
local WS = workspace
local LP = Players.LocalPlayer

local gethui = gethui or function() return CG end
local protect_gui = protect_gui or function() end
local writefile = writefile or (syn and syn.writefile)
local readfile = readfile or (syn and syn.readfile)
local isfile = isfile or (syn and syn.isfile)
local getcustomasset = getcustomasset or (syn and syn.getcustomasset)
local setclipboard = setclipboard or (syn and syn.setclipboard)

--====================================================================
-- [00] 单例守卫与安全调用
--====================================================================
local GUARD_KEY = "AT_EPIC_V6_SINGLETON"
local AT_ALIVE = true
local VERSION = "6.0.0-EPIC-PRO"
local START_TIME = os.clock()
local ErrorLog = {}

local function logErr(tag, msg)
    if #ErrorLog >= 100 then table.remove(ErrorLog, 1) end
    table.insert(ErrorLog, { t = os.clock(), tag = tostring(tag), msg = tostring(msg) })
end

local function safeCall(tag, fn, ...)
    if not AT_ALIVE then return false end
    local args = table.pack(...)
    local ok, res = xpcall(function()
        return fn(table.unpack(args, 1, args.n))
    end, function(err)
        logErr(tag, tostring(err) .. "\n" .. debug.traceback())
        return err
    end)
    return ok, res
end

local function safeDestroy(obj)
    if obj and typeof(obj) == "Instance" then
        pcall(function() obj:Destroy() end)
    end
end

if getgenv then
    local old = getgenv()[GUARD_KEY]
    if old and type(old) == "table" and old.Destroy then
        pcall(old.Destroy)
    end
    getgenv()[GUARD_KEY] = nil
end

local Conns = {}
local function bind(signal, fn)
    if not signal then return nil end
    local ok, conn = pcall(function()
        return signal:Connect(function(...)
            if not AT_ALIVE then return end
            safeCall("Signal", fn, ...)
        end)
    end)
    if ok and conn then table.insert(Conns, conn) return conn end
    return nil
end

local function disconnectAll()
    for i = #Conns, 1, -1 do
        pcall(function() Conns[i]:Disconnect() end)
        Conns[i] = nil
    end
end

local function httpGet(url)
    local okExec, res = pcall(function()
        if type(game.HttpGet) == "function" then
            return game.HttpGet(url)
        end
    end)
    if okExec and type(res) == "string" and #res > 0 then return res end
    local okHS, res2 = pcall(function()
        if HS.HttpEnabled then return HS:GetAsync(url) end
    end)
    if okHS and type(res2) == "string" then return res2 end
    return nil
end

--====================================================================
-- [01] 主题与状态
--====================================================================
local Themes = {
    {
        name = "深海霓虹",
        bg = Color3.fromRGB(8, 11, 20),
        bg2 = Color3.fromRGB(4, 6, 12),
        panel = Color3.fromRGB(16, 22, 38),
        panel2 = Color3.fromRGB(10, 14, 25),
        input = Color3.fromRGB(12, 17, 30),
        hover = Color3.fromRGB(30, 41, 68),
        stroke = Color3.fromRGB(44, 58, 90),
        acc = Color3.fromRGB(64, 140, 255),
        cy = Color3.fromRGB(48, 222, 255),
        pu = Color3.fromRGB(152, 108, 255),
        pk = Color3.fromRGB(255, 88, 172),
        gr = Color3.fromRGB(52, 226, 142),
        orange = Color3.fromRGB(255, 170, 64),
        rd = Color3.fromRGB(250, 76, 96),
        tx = Color3.fromRGB(242, 247, 255),
        dim = Color3.fromRGB(160, 176, 204),
        mute = Color3.fromRGB(98, 114, 144),
    },
    {
        name = "极夜紫",
        bg = Color3.fromRGB(12, 8, 22),
        bg2 = Color3.fromRGB(6, 4, 13),
        panel = Color3.fromRGB(24, 17, 44),
        panel2 = Color3.fromRGB(14, 10, 28),
        input = Color3.fromRGB(18, 13, 34),
        hover = Color3.fromRGB(44, 30, 78),
        stroke = Color3.fromRGB(68, 46, 110),
        acc = Color3.fromRGB(154, 104, 255),
        cy = Color3.fromRGB(196, 132, 255),
        pu = Color3.fromRGB(255, 92, 178),
        pk = Color3.fromRGB(255, 120, 196),
        gr = Color3.fromRGB(86, 230, 168),
        orange = Color3.fromRGB(255, 172, 88),
        rd = Color3.fromRGB(255, 86, 110),
        tx = Color3.fromRGB(246, 242, 255),
        dim = Color3.fromRGB(176, 164, 208),
        mute = Color3.fromRGB(112, 98, 148),
    },
    {
        name = "赛博青",
        bg = Color3.fromRGB(6, 15, 20),
        bg2 = Color3.fromRGB(3, 8, 11),
        panel = Color3.fromRGB(12, 30, 38),
        panel2 = Color3.fromRGB(7, 19, 25),
        input = Color3.fromRGB(9, 23, 30),
        hover = Color3.fromRGB(20, 52, 64),
        stroke = Color3.fromRGB(32, 78, 96),
        acc = Color3.fromRGB(46, 224, 220),
        cy = Color3.fromRGB(56, 230, 144),
        pu = Color3.fromRGB(64, 150, 255),
        pk = Color3.fromRGB(255, 104, 176),
        gr = Color3.fromRGB(64, 238, 150),
        orange = Color3.fromRGB(255, 178, 72),
        rd = Color3.fromRGB(252, 82, 100),
        tx = Color3.fromRGB(236, 252, 255),
        dim = Color3.fromRGB(148, 192, 204),
        mute = Color3.fromRGB(84, 126, 140),
    },
}
local ThemeIdx = 1
local T = {}
local AccentBindings = {}

local function loadTheme(idx)
    ThemeIdx = ((idx - 1) % #Themes) + 1
    local th = Themes[ThemeIdx]
    for k, v in pairs(th) do
        if k ~= "name" then T[k] = v end
    end
    for _, b in ipairs(AccentBindings) do
        safeCall("ThemeBind", function()
            if b.obj and b.obj.Parent then
                b.obj[b.prop] = T[b.kind]
            end
        end)
    end
end
loadTheme(1)

local function bindAccent(obj, prop, kind)
    table.insert(AccentBindings, { obj = obj, prop = prop, kind = kind or "acc" })
    pcall(function() obj[prop] = T[kind or "acc"] end)
end

local State = {
    borderOn = true,
    fx = "off",
    themeIdx = 1,
    compactSide = false,
    animSpeed = 1,
    lowPower = false,
    radarESP = false,
    radarLock = false,
    radarRange = 500,
    radarSort = "距离",
    radarSearch = "",
    radarSelected = nil,
    titleShow = false,
    titleStyle = "旗舰",
    musicPlaying = false,
    musicIdx = 1,
    videoPlaying = false,
    cfgName = "默认配置",
}

local Perf = {
    FXMax = 28,
    RadarHz = 8,
    ShowStats = true,
}

--====================================================================
-- [02] 视口与窗口边界（修复裁切 Bug）
--====================================================================
local function getViewport()
    local cam = WS.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    if vp.X < 100 or vp.Y < 100 then
        vp = Vector2.new(1280, 720)
    end
    return vp
end

local Vp = getViewport()
local IsCompact = (Vp.X < 820 or Vp.Y < 400)

--====================================================================
-- [03] UI 基础构建工具
--====================================================================
local function New(cls, props, children)
    local inst = Instance.new(cls)
    if props then
        for k, v in pairs(props) do
            if k ~= "Parent" then
                pcall(function() inst[k] = v end)
            end
        end
        if props.Parent then
            inst.Parent = props.Parent
        end
    end
    if children then
        for _, c in ipairs(children) do
            if c then c.Parent = inst end
        end
    end
    return inst
end

local function Corner(r)
    return New("UICorner", { CornerRadius = UDim.new(0, r or 8) })
end

local function Stroke(c, th, tr)
    return New("UIStroke", {
        Color = c or T.stroke,
        Thickness = th or 1,
        Transparency = tr or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end

local function Pad(a, t, b, l, r)
    return New("UIPadding", {
        PaddingTop = UDim.new(0, t or a or 0),
        PaddingBottom = UDim.new(0, b or a or 0),
        PaddingLeft = UDim.new(0, l or a or 0),
        PaddingRight = UDim.new(0, r or a or 0),
    })
end

local function Grad(obj, c1, c2, rot)
    local g = New("UIGradient", { Rotation = rot or 90, Parent = obj })
    g.Color = ColorSequence.new(c1, c2)
    return g
end

local function Tween(obj, dur, props)
    if not obj or not obj.Parent then return nil end
    local ok, tw = pcall(function()
        local t = TS:Create(obj, TweenInfo.new(dur or 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
        t:Play()
        return t
    end)
    return ok and tw or nil
end

local function MakePanel(parent, radius, c1, c2, oc)
    local f = New("Frame", {
        BackgroundColor3 = c1 or T.panel,
        BorderSizePixel = 0,
        Parent = parent,
    })
    Corner(radius or 12).Parent = f
    Stroke(oc or T.stroke, 1, 0.15).Parent = f
    Grad(f, c1 or T.panel, c2 or T.panel2)
    return f
end

local function fmtTime(sec)
    sec = math.max(0, math.floor((tonumber(sec) or 0) + 0.5))
    return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

--====================================================================
-- [04] 高清矢量几何图标（替代模糊像素图）
--====================================================================
local function VectorIcon(parent, kind, size, color, secondary)
    size = size or 22
    color = color or T.acc
    secondary = secondary or T.cy
    local root = New("Frame", {
        Size = UDim2.fromOffset(size, size),
        BackgroundTransparency = 1,
        Parent = parent,
    })

    local function part(props, radius)
        local f = New("Frame", props)
        if radius then Corner(radius).Parent = f end
        return f
    end

    if kind == "music" then
        part({ Size = UDim2.new(0, 2, 0.62, 0), Position = UDim2.new(0.32, 0, 0.18, 0), BackgroundColor3 = color, BorderSizePixel = 0, Parent = root })
        part({ Size = UDim2.new(0, 2, 0.62, 0), Position = UDim2.new(0.68, 0, 0.12, 0), BackgroundColor3 = color, BorderSizePixel = 0, Parent = root })
        part({ Size = UDim2.new(0.38, 0, 0.14, 0), Position = UDim2.new(0.32, 0, 0.12, 0), BackgroundColor3 = secondary, BorderSizePixel = 0, Parent = root }, 2)
        part({ Size = UDim2.new(0.26, 0, 0.2, 0), Position = UDim2.new(0.14, 0, 0.66, 0), BackgroundColor3 = color, BorderSizePixel = 0, Parent = root }, 8)
        part({ Size = UDim2.new(0.26, 0, 0.2, 0), Position = UDim2.new(0.5, 0, 0.6, 0), BackgroundColor3 = color, BorderSizePixel = 0, Parent = root }, 8)
    elseif kind == "3d" then
        part({ Size = UDim2.new(0.5, 0, 0.5, 0), Position = UDim2.new(0.25, 0, 0.02, 0), BackgroundColor3 = secondary, Rotation = 45, BorderSizePixel = 0, Parent = root })
        part({ Size = UDim2.new(0.5, 0, 0.5, 0), Position = UDim2.new(0.04, 0, 0.36, 0), BackgroundColor3 = color, Rotation = 45, BorderSizePixel = 0, Parent = root })
        part({ Size = UDim2.new(0.5, 0, 0.5, 0), Position = UDim2.new(0.46, 0, 0.36, 0), BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.4), Rotation = 45, BorderSizePixel = 0, Parent = root })
        part({ Size = UDim2.new(0.22, 0, 0.22, 0), Position = UDim2.new(0.39, 0, 0.36, 0), BackgroundColor3 = T.bg, Rotation = 45, BorderSizePixel = 0, Parent = root })
    elseif kind == "video" then
        part({ Size = UDim2.fromScale(0.86, 0.72), Position = UDim2.fromScale(0.07, 0.14), BackgroundColor3 = color, BackgroundTransparency = 0.12, BorderSizePixel = 0, Parent = root }, 4)
        part({ Size = UDim2.fromOffset(9, 9), Position = UDim2.new(0.4, 0, 0.35, 0), BackgroundColor3 = T.tx, Rotation = 45, BorderSizePixel = 0, Parent = root })
        part({ Size = UDim2.fromOffset(7, 10), Position = UDim2.new(0.28, 0, 0.34, 0), BackgroundColor3 = T.bg, BorderSizePixel = 0, Parent = root })
    elseif kind == "audio" then
        local hs = { 0.3, 0.62, 0.85, 0.5, 0.72, 0.35 }
        for i, h in ipairs(hs) do
            part({ Size = UDim2.new(0.1, 0, h, 0), Position = UDim2.new(0.07 + (i - 1) * 0.145, 0, 0.5 - h / 2, 0), BackgroundColor3 = (i % 2 == 0) and secondary or color, BorderSizePixel = 0, Parent = root }, 2)
        end
    elseif kind == "radar" then
        local ring = part({ Size = UDim2.fromScale(0.86, 0.86), Position = UDim2.fromScale(0.07, 0.07), BackgroundTransparency = 1, Parent = root }, 100)
        New("UIStroke", { Color = color, Thickness = 1.5, Parent = ring })
        local ring2 = part({ Size = UDim2.fromScale(0.46, 0.46), Position = UDim2.fromScale(0.27, 0.27), BackgroundTransparency = 1, Parent = root }, 100)
        New("UIStroke", { Color = secondary, Thickness = 1, Transparency = 0.35, Parent = ring2 })
        part({ Size = UDim2.new(0, 2, 0.42, 0), Position = UDim2.new(0.5, 0, 0.08, 0), BackgroundColor3 = secondary, BorderSizePixel = 0, Parent = root })
        part({ Size = UDim2.new(0.38, 0, 0.1, 0), Position = UDim2.new(0.44, 0, 0.42, 0), BackgroundColor3 = secondary, Rotation = 35, BorderSizePixel = 0, Parent = root })
        part({ Size = UDim2.fromOffset(4, 4), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = T.tx, BorderSizePixel = 0, Parent = root }, 4)
    elseif kind == "settings" then
        for i = 1, 3 do
            local y = 0.18 + (i - 1) * 0.3
            part({ Size = UDim2.new(0.76, 0, 0.07, 0), Position = UDim2.new(0.12, 0, y, 0), BackgroundColor3 = T.stroke, BorderSizePixel = 0, Parent = root }, 4)
            part({ Size = UDim2.new(0.24, 0, 0.15, 0), Position = UDim2.new(0.12 + ((i * 0.23) % 0.5), 0, y - 0.04, 0), BackgroundColor3 = (i == 2) and secondary or color, BorderSizePixel = 0, Parent = root }, 4)
        end
    elseif kind == "shield" then
        local sh = part({ Size = UDim2.fromScale(0.78, 0.84), Position = UDim2.fromScale(0.11, 0.08), BackgroundColor3 = color, BackgroundTransparency = 0.15, BorderSizePixel = 0, Parent = root }, 6)
        New("UIStroke", { Color = secondary, Thickness = 1.4, Parent = sh })
        New("TextLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Text = "AT",
            TextColor3 = T.tx,
            Font = Enum.Font.GothamBold,
            TextScaled = true,
            Parent = sh,
        })
    elseif kind == "fx" then
        part({ Size = UDim2.new(0.34, 0, 0.34, 0), Position = UDim2.fromScale(0.33, 0.33), BackgroundColor3 = secondary, Rotation = 45, BorderSizePixel = 0, Parent = root })
        part({ Size = UDim2.new(0.14, 0, 0.14, 0), Position = UDim2.fromScale(0.06, 0.1), BackgroundColor3 = color, Rotation = 45, BorderSizePixel = 0, Parent = root })
        part({ Size = UDim2.new(0.12, 0, 0.12, 0), Position = UDim2.fromScale(0.76, 0.72), BackgroundColor3 = color, Rotation = 45, BorderSizePixel = 0, Parent = root })
    elseif kind == "close" then
        part({ Size = UDim2.new(0.72, 0, 0.1, 0), Position = UDim2.new(0.14, 0, 0.45, 0), BackgroundColor3 = color, Rotation = 45, BorderSizePixel = 0, Parent = root }, 2)
        part({ Size = UDim2.new(0.72, 0, 0.1, 0), Position = UDim2.new(0.14, 0, 0.45, 0), BackgroundColor3 = color, Rotation = -45, BorderSizePixel = 0, Parent = root }, 2)
    elseif kind == "play" then
        part({ Size = UDim2.fromOffset(11, 11), Position = UDim2.new(0.35, 0, 0.3, 0), BackgroundColor3 = color, Rotation = 45, BorderSizePixel = 0, Parent = root })
        part({ Size = UDim2.fromOffset(9, 13), Position = UDim2.new(0.2, 0, 0.28, 0), BackgroundColor3 = T.panel, BorderSizePixel = 0, Parent = root })
    elseif kind == "pause" then
        part({ Size = UDim2.new(0.18, 0, 0.62, 0), Position = UDim2.new(0.24, 0, 0.19, 0), BackgroundColor3 = color, BorderSizePixel = 0, Parent = root }, 2)
        part({ Size = UDim2.new(0.18, 0, 0.62, 0), Position = UDim2.new(0.58, 0, 0.19, 0), BackgroundColor3 = color, BorderSizePixel = 0, Parent = root }, 2)
    elseif kind == "stop" then
        part({ Size = UDim2.fromScale(0.54, 0.54), Position = UDim2.fromScale(0.23, 0.23), BackgroundColor3 = color, BorderSizePixel = 0, Parent = root }, 3)
    elseif kind == "prev" then
        part({ Size = UDim2.new(0.16, 0, 0.62, 0), Position = UDim2.new(0.22, 0, 0.19, 0), BackgroundColor3 = color, BorderSizePixel = 0, Parent = root }, 2)
        part({ Size = UDim2.fromOffset(10, 10), Position = UDim2.new(0.46, 0, 0.31, 0), BackgroundColor3 = color, Rotation = 45, BorderSizePixel = 0, Parent = root })
        part({ Size = UDim2.fromOffset(8, 12), Position = UDim2.new(0.34, 0, 0.29, 0), BackgroundColor3 = T.panel, BorderSizePixel = 0, Parent = root })
    elseif kind == "next" then
        part({ Size = UDim2.new(0.16, 0, 0.62, 0), Position = UDim2.new(0.62, 0, 0.19, 0), BackgroundColor3 = color, BorderSizePixel = 0, Parent = root }, 2)
        part({ Size = UDim2.fromOffset(10, 10), Position = UDim2.new(0.34, 0, 0.31, 0), BackgroundColor3 = color, Rotation = 45, BorderSizePixel = 0, Parent = root })
        part({ Size = UDim2.fromOffset(8, 12), Position = UDim2.new(0.48, 0, 0.29, 0), BackgroundColor3 = T.panel, BorderSizePixel = 0, Parent = root })
    end
    return root
end

--====================================================================
-- [05] 高清专辑封面（程序化矢量霓虹风）
--====================================================================
local CoverPalettes = {
    { Color3.fromRGB(24, 44, 118), Color3.fromRGB(42, 190, 255) },
    { Color3.fromRGB(94, 22, 124), Color3.fromRGB(255, 96, 178) },
    { Color3.fromRGB(14, 76, 86), Color3.fromRGB(72, 232, 210) },
    { Color3.fromRGB(116, 42, 22), Color3.fromRGB(255, 166, 74) },
    { Color3.fromRGB(18, 88, 48), Color3.fromRGB(94, 238, 142) },
    { Color3.fromRGB(86, 26, 102), Color3.fromRGB(255, 126, 204) },
}

local function MakeCover(parent, idx, sz)
    sz = sz or 64
    local pal = CoverPalettes[((idx - 1) % #CoverPalettes) + 1]
    local box = New("Frame", {
        Size = UDim2.fromOffset(sz, sz),
        BackgroundColor3 = pal[1],
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = parent,
    })
    Corner(math.floor(sz * 0.18)).Parent = box
    Stroke(pal[2], 1.4, 0.1).Parent = box
    Grad(box, pal[1], pal[2], 45)

    -- 黑胶唱片
    local vinyl = New("Frame", {
        Size = UDim2.fromScale(0.62, 0.62),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = Color3.fromRGB(10, 12, 18),
        BorderSizePixel = 0,
        Parent = box,
    })
    Corner(math.floor(sz * 0.31)).Parent = vinyl
    local ring = New("Frame", {
        Size = UDim2.fromScale(0.68, 0.68),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
        Parent = vinyl,
    })
    Corner(math.floor(sz * 0.21)).Parent = ring
    Stroke(pal[2], 1, 0.35).Parent = ring
    local label = New("Frame", {
        Size = UDim2.fromScale(0.32, 0.32),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = pal[2],
        BorderSizePixel = 0,
        Parent = vinyl,
    })
    Corner(math.floor(sz * 0.1)).Parent = label

    -- 霓虹波形条
    for i = 1, 4 do
        local h = 0.16 + ((i * 7 + idx) % 5) * 0.09
        local w = New("Frame", {
            Size = UDim2.new(0.07, 0, h, 0),
            Position = UDim2.new(0.08 + i * 0.085, 0, 0.5 - h / 2, 0),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
            Parent = box,
        })
        Corner(2).Parent = w
    end
    return box
end

--====================================================================
-- [06] 挂载 ScreenGui
--====================================================================
local Gui = New("ScreenGui", {
    Name = "AT_EPIC_" .. math.random(100000, 999999),
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 999,
})
local okMount = pcall(function()
    protect_gui(Gui)
    Gui.Parent = gethui()
end)
if not okMount or not Gui.Parent then
    local okCore = pcall(function() Gui.Parent = CG end)
    if not okCore or not Gui.Parent then
        Gui.Parent = LP:WaitForChild("PlayerGui")
    end
end

local Root = New("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Parent = Gui,
})

--====================================================================
-- [07] 通知系统
--====================================================================
local NotifyRoot = New("Frame", {
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -14, 0, 46),
    Size = UDim2.fromOffset(240, 220),
    BackgroundTransparency = 1,
    ZIndex = 600,
    Parent = Root,
})
New("UIListLayout", {
    Padding = UDim.new(0, 6),
    HorizontalAlignment = Enum.HorizontalAlignment.Right,
    SortOrder = Enum.SortOrder.LayoutOrder,
    Parent = NotifyRoot,
})
local NotifyOrder = 0

local function Notify(title, body, dur, color)
    if not AT_ALIVE then return end
    local count = 0
    for _, ch in ipairs(NotifyRoot:GetChildren()) do
        if ch:IsA("Frame") then count = count + 1 end
    end
    if count >= 4 then
        for _, ch in ipairs(NotifyRoot:GetChildren()) do
            if ch:IsA("Frame") then ch:Destroy() break end
        end
    end
    NotifyOrder = NotifyOrder + 1
    local card = MakePanel(NotifyRoot, 10, T.panel, T.panel2, color or T.acc)
    card.Size = UDim2.fromOffset(226, 48)
    card.LayoutOrder = -NotifyOrder
    card.ZIndex = 601
    card.BackgroundTransparency = 0.05

    local bar = New("Frame", {
        Size = UDim2.fromOffset(3, 28),
        Position = UDim2.new(0, 7, 0.5, -14),
        BackgroundColor3 = color or T.acc,
        BorderSizePixel = 0,
        ZIndex = 602,
        Parent = card,
    })
    Corner(2).Parent = bar
    New("TextLabel", {
        Size = UDim2.new(1, -24, 0, 15),
        Position = UDim2.new(0, 16, 0, 5),
        BackgroundTransparency = 1,
        Text = title or "AT脚本",
        TextColor3 = T.tx,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 602,
        Parent = card,
    })
    New("TextLabel", {
        Size = UDim2.new(1, -24, 0, 13),
        Position = UDim2.new(0, 16, 0, 22),
        BackgroundTransparency = 1,
        Text = body or "",
        TextColor3 = T.dim,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 602,
        Parent = card,
    })
    task.delay(dur or 3, function()
        if card.Parent then
            Tween(card, 0.2, { BackgroundTransparency = 1 })
            task.wait(0.22)
            safeDestroy(card)
        end
    end)
end

--====================================================================
-- [08] 主窗口与自适应布局
--====================================================================
local function computeWinSize()
    local vp = getViewport()
    local w = math.clamp(math.floor(vp.X * 0.94), 300, 1140)
    local h = math.clamp(math.floor(vp.Y * 0.88), 220, 680)
    w = math.min(w, math.max(280, vp.X - 8))
    h = math.min(h, math.max(200, vp.Y - 8))
    return w, h
end

local WinW, WinH = computeWinSize()
local Window = MakePanel(Root, 16, T.bg, T.bg2, T.acc)
Window.Name = "AT_Window"
Window.AnchorPoint = Vector2.new(0, 0)
Window.Size = UDim2.fromOffset(WinW, WinH)
Window.Position = UDim2.fromOffset(math.floor((Vp.X - WinW) / 2), math.floor((Vp.Y - WinH) / 2))
Window.BackgroundTransparency = 0.03
Window.ClipsDescendants = true

local winStroke = Window:FindFirstChildOfClass("UIStroke")
if winStroke then bindAccent(winStroke, "Color", "acc") end

local function clampWindow()
    local vp = getViewport()
    local w = Window.AbsoluteSize.X
    local h = Window.AbsoluteSize.Y
    if w <= 0 then w = WinW end
    if h <= 0 then h = WinH end
    local px = Window.Position.X.Offset
    local py = Window.Position.Y.Offset
    local maxX = math.max(0, vp.X - w)
    local maxY = math.max(0, vp.Y - h)
    Window.Position = UDim2.fromOffset(math.clamp(px, 0, maxX), math.clamp(py, 0, maxY))
end

local function adaptLayout()
    local vp = getViewport()
    IsCompact = (vp.X < 820 or vp.Y < 400)
    local maxW = math.max(260, vp.X - 8)
    local maxH = math.max(180, vp.Y - 8)
    local curW = Window.AbsoluteSize.X
    local curH = Window.AbsoluteSize.Y
    if curW <= 0 then curW = WinW end
    if curH <= 0 then curH = WinH end
    local nw = math.min(curW, maxW)
    local nh = math.min(curH, maxH)
    if math.abs(nw - curW) > 1 or math.abs(nh - curH) > 1 then
        Window.Size = UDim2.fromOffset(math.floor(nw), math.floor(nh))
    end
    clampWindow()
end

-- 双视图
local MainView = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = Window })
local SubView = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = Window })

--====================================================================
-- [09] 左侧栏与顶栏
--====================================================================
local function getSideW()
    return (IsCompact or State.compactSide) and 76 or 148
end

local Side = New("Frame", {
    Size = UDim2.new(0, getSideW(), 1, 0),
    BackgroundColor3 = T.bg2,
    BackgroundTransparency = 0.05,
    BorderSizePixel = 0,
    Parent = MainView,
})
Corner(16).Parent = Side
Grad(Side, T.panel, T.bg2)
New("Frame", {
    Size = UDim2.new(0, 1, 1, -16),
    Position = UDim2.new(1, -1, 0, 8),
    BackgroundColor3 = T.stroke,
    BackgroundTransparency = 0.4,
    BorderSizePixel = 0,
    Parent = Side,
})

local Profile = New("Frame", {
    Size = UDim2.new(1, 0, 0, 64),
    BackgroundTransparency = 1,
    Parent = Side,
})
local LogoBox = New("Frame", {
    Size = UDim2.fromOffset(38, 38),
    Position = UDim2.new(0, IsCompact and 19 or 10, 0, 13),
    BackgroundColor3 = T.input,
    BorderSizePixel = 0,
    Parent = Profile,
})
Corner(10).Parent = LogoBox
Stroke(T.acc, 1.3).Parent = LogoBox
local logoIcon = VectorIcon(LogoBox, "shield", 26, T.acc, T.cy)
logoIcon.Position = UDim2.fromScale(0.5, 0.5)
logoIcon.AnchorPoint = Vector2.new(0.5, 0.5)

if not IsCompact then
    New("TextLabel", {
        Size = UDim2.new(1, -56, 0, 16),
        Position = UDim2.new(0, 54, 0, 14),
        BackgroundTransparency = 1,
        Text = "AT 引擎 v6",
        TextColor3 = T.tx,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = Profile,
    })
    New("TextLabel", {
        Size = UDim2.new(1, -56, 0, 12),
        Position = UDim2.new(0, 54, 0, 31),
        BackgroundTransparency = 1,
        Text = "EPIC PRO",
        TextColor3 = T.acc,
        Font = Enum.Font.GothamMedium,
        TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = Profile,
    })
end

local NavScroll = New("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -118),
    Position = UDim2.new(0, 0, 0, 64),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 2,
    ScrollBarImageColor3 = T.stroke,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    Parent = Side,
})
New("UIListLayout", {
    Padding = UDim.new(0, 5),
    SortOrder = Enum.SortOrder.LayoutOrder,
    Parent = NavScroll,
})
Pad(6).Parent = NavScroll

-- 底部用户栏
local BottomUser = New("TextButton", {
    Size = UDim2.new(1, 0, 0, 52),
    Position = UDim2.new(0, 0, 1, -52),
    BackgroundColor3 = T.panel2,
    BackgroundTransparency = 0.15,
    Text = "",
    AutoButtonColor = false,
    Parent = Side,
})
local UserThumb = New("Frame", {
    Size = UDim2.fromOffset(30, 30),
    Position = UDim2.new(0, IsCompact and 23 or 8, 0.5, -15),
    BackgroundColor3 = T.input,
    BorderSizePixel = 0,
    Parent = BottomUser,
})
Corner(15).Parent = UserThumb
Stroke(T.acc, 1.3).Parent = UserThumb
local okThumb, thumbUrl = pcall(function()
    return Players:GetUserThumbnailAsync(LP.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
end)
if okThumb and thumbUrl then
    local img = New("ImageLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Image = thumbUrl,
        Parent = UserThumb,
    })
    Corner(15).Parent = img
end
if not IsCompact then
    New("TextLabel", {
        Size = UDim2.new(1, -52, 0, 13),
        Position = UDim2.new(0, 44, 0, 10),
        BackgroundTransparency = 1,
        Text = LP.DisplayName,
        TextColor3 = T.tx,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Parent = BottomUser,
    })
    New("TextLabel", {
        Size = UDim2.new(1, -52, 0, 11),
        Position = UDim2.new(0, 44, 0, 26),
        BackgroundTransparency = 1,
        Text = "设置与个性化",
        TextColor3 = T.mute,
        Font = Enum.Font.GothamMedium,
        TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = BottomUser,
    })
end

-- 右侧区域与顶栏
local MainRight = New("Frame", {
    Size = UDim2.new(1, -getSideW(), 1, 0),
    Position = UDim2.new(0, getSideW(), 0, 0),
    BackgroundTransparency = 1,
    Parent = MainView,
})

local TopBar = New("Frame", {
    Size = UDim2.new(1, 0, 0, 46),
    BackgroundTransparency = 1,
    Parent = MainRight,
})
New("Frame", {
    Size = UDim2.new(1, -12, 0, 1),
    Position = UDim2.new(0, 6, 1, -1),
    BackgroundColor3 = T.stroke,
    BackgroundTransparency = 0.45,
    BorderSizePixel = 0,
    Parent = TopBar,
})

-- 拖动区域
local DragArea = New("TextButton", {
    Size = UDim2.new(1, -156, 1, 0),
    BackgroundTransparency = 1,
    Text = "",
    AutoButtonColor = false,
    Parent = TopBar,
})
New("TextLabel", {
    Size = UDim2.new(1, -10, 1, 0),
    Position = UDim2.new(0, 8, 0, 0),
    BackgroundTransparency = 1,
    Text = "AT 超级引擎 · 真音乐 / 真视频 / 3D / 雷达",
    TextColor3 = T.dim,
    Font = Enum.Font.GothamMedium,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    Parent = DragArea,
})

local function MakeTopBtn(iconKind, xOff, cb, tip)
    local b = New("TextButton", {
        Size = UDim2.fromOffset(32, 32),
        Position = UDim2.new(1, xOff, 0.5, -16),
        BackgroundColor3 = T.panel,
        Text = "",
        AutoButtonColor = false,
        Parent = TopBar,
    })
    Corner(8).Parent = b
    Stroke(T.stroke, 1, 0.2).Parent = b
    local ic = VectorIcon(b, iconKind, 17, T.dim, T.cy)
    ic.Position = UDim2.fromScale(0.5, 0.5)
    ic.AnchorPoint = Vector2.new(0.5, 0.5)
    bind(b.MouseEnter, function() Tween(b, 0.12, { BackgroundColor3 = T.hover }) end)
    bind(b.MouseLeave, function() Tween(b, 0.12, { BackgroundColor3 = T.panel }) end)
    bind(b.MouseButton1Click, cb)
    return b
end

local CloseBtn = MakeTopBtn("close", -38, function()
    Window.Visible = false
    Dock.Visible = true
end)
local SubBtn = MakeTopBtn("settings", -72, function()
    local show = not SubView.Visible
    SubView.Visible = show
    MainView.Visible = not show
    if show and SubPanel and SubPanel.Open then SubPanel.Open() end
end)
local MinBtn = MakeTopBtn("fx", -106, function()
    Window.Visible = false
    Dock.Visible = true
end)
local HomeBtn = MakeTopBtn("shield", -140, function()
    local vp = getViewport()
    local w, h = Window.AbsoluteSize.X, Window.AbsoluteSize.Y
    Window.Position = UDim2.fromOffset(math.max(0, (vp.X - w) / 2), math.max(0, (vp.Y - h) / 2))
end)

local MainContent = MakePanel(MainRight, 12, T.panel, T.panel2, T.stroke)
MainContent.Size = UDim2.new(1, -12, 1, -52)
MainContent.Position = UDim2.new(0, 6, 0, 48)
MainContent.BackgroundTransparency = 0.12
MainContent.ClipsDescendants = true

--====================================================================
-- [10] 通用控件库（按钮/开关/滑块/下拉/输入框）
--====================================================================
local ActiveSlider = nil
local function AddSection(parent, title)
    local h = New("Frame", {
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundTransparency = 1,
        Parent = parent,
    })
    New("Frame", {
        Size = UDim2.fromOffset(3, 14),
        Position = UDim2.new(0, 4, 0.5, -7),
        BackgroundColor3 = T.acc,
        BorderSizePixel = 0,
        Parent = h,
    })
    New("TextLabel", {
        Size = UDim2.new(1, -16, 1, 0),
        Position = UDim2.new(0, 14, 0, 0),
        BackgroundTransparency = 1,
        Text = title,
        TextColor3 = T.tx,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = h,
    })
    return h
end

local function AddCard(parent, height)
    local c = MakePanel(parent, 10, T.panel, T.panel2, T.stroke)
    c.Size = UDim2.new(1, 0, 0, height or 56)
    c.BackgroundTransparency = 0.1
    return c
end

local function AddButton(parent, text, cb, accent)
    local b = New("TextButton", {
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundColor3 = accent or T.panel,
        Text = text,
        TextColor3 = T.tx,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        AutoButtonColor = false,
        Parent = parent,
    })
    Corner(9).Parent = b
    Stroke(accent and T.cy or T.stroke, 1, 0.25).Parent = b
    if not accent then Grad(b, T.panel, T.panel2) end
    bind(b.MouseEnter, function() Tween(b, 0.1, { BackgroundColor3 = T.hover }) end)
    bind(b.MouseLeave, function() Tween(b, 0.1, { BackgroundColor3 = accent or T.panel }) end)
    bind(b.MouseButton1Click, function()
        if cb then task.spawn(cb) end
    end)
    return b
end

local function AddToggle(parent, text, def, cb)
    local st = def and true or false
    local row = AddCard(parent, 42)
    Pad(0, 0, 0, 12, 12).Parent = row
    New("TextLabel", {
        Size = UDim2.new(1, -56, 1, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = T.tx,
        Font = Enum.Font.GothamMedium,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })
    local sw = New("TextButton", {
        Size = UDim2.fromOffset(42, 22),
        Position = UDim2.new(1, -42, 0.5, -11),
        BackgroundColor3 = st and T.acc or T.input,
        Text = "",
        AutoButtonColor = false,
        Parent = row,
    })
    Corner(11).Parent = sw
    local kn = New("Frame", {
        Size = UDim2.fromOffset(16, 16),
        Position = st and UDim2.new(1, -20, 0.5, -8) or UDim2.new(0, 4, 0.5, -8),
        BackgroundColor3 = T.tx,
        BorderSizePixel = 0,
        Parent = sw,
    })
    Corner(8).Parent = kn
    local api = {}
    api.Set = function(v)
        st = v and true or false
        sw.BackgroundColor3 = st and T.acc or T.input
        Tween(kn, 0.12, { Position = st and UDim2.new(1, -20, 0.5, -8) or UDim2.new(0, 4, 0.5, -8) })
    end
    api.Get = function() return st end
    bind(sw.MouseButton1Click, function()
        st = not st
        api.Set(st)
        if cb then safeCall("Toggle", cb, st) end
    end)
    return row, api
end

local function AddSlider(parent, text, minV, maxV, defV, cb)
    minV = minV or 0
    maxV = maxV or 100
    local v = math.clamp(defV or minV, minV, maxV)
    local card = AddCard(parent, 52)
    Pad(8, 6, 8, 12, 12).Parent = card
    New("TextLabel", {
        Size = UDim2.new(1, -50, 0, 14),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = T.dim,
        Font = Enum.Font.GothamMedium,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = card,
    })
    local vLbl = New("TextLabel", {
        Size = UDim2.fromOffset(46, 14),
        Position = UDim2.new(1, -46, 0, 0),
        BackgroundTransparency = 1,
        Text = tostring(v),
        TextColor3 = T.acc,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Right,
        Parent = card,
    })
    local tr = New("Frame", {
        Size = UDim2.new(1, 0, 0, 14),
        Position = UDim2.new(0, 0, 1, -18),
        BackgroundColor3 = T.input,
        BorderSizePixel = 0,
        Parent = card,
    })
    local track = New("Frame", {
        Size = UDim2.new(1, 0, 0, 5),
        Position = UDim2.new(0, 0, 0.5, -2.5),
        BackgroundColor3 = T.input,
        BorderSizePixel = 0,
        Parent = tr,
    })
    Corner(3).Parent = track
    local rel = (v - minV) / math.max(maxV - minV, 1)
    local fill = New("Frame", {
        Size = UDim2.new(rel, 0, 1, 0),
        BackgroundColor3 = T.acc,
        BorderSizePixel = 0,
        Parent = track,
    })
    Corner(3).Parent = fill
    local th = New("Frame", {
        Size = UDim2.fromOffset(12, 12),
        Position = UDim2.new(rel, -6, 0.5, -6),
        BackgroundColor3 = T.tx,
        BorderSizePixel = 0,
        Parent = track,
    })
    Corner(6).Parent = th
    Stroke(T.acc, 1.5).Parent = th
    local api = {}
    api.Apply = function(r)
        local nv = math.floor(minV + (maxV - minV) * r + 0.5)
        vLbl.Text = tostring(nv)
        fill.Size = UDim2.new(r, 0, 1, 0)
        th.Position = UDim2.new(r, -6, 0.5, -6)
        if cb then safeCall("Slider", cb, nv) end
    end
    api.Set = function(nv)
        api.Apply(math.clamp((nv - minV) / math.max(maxV - minV, 1), 0, 1))
    end
    local sObj = { track = track, Apply = api.Apply }
    bind(tr.InputBegan, function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            ActiveSlider = sObj
            local r = math.clamp((inp.Position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
            api.Apply(r)
        end
    end)
    return card, api
end

local function AddDropdown(parent, label, opts, def, cb)
    local cur = def or opts[1]
    local card = AddCard(parent, 42)
    Pad(0, 0, 0, 12, 12).Parent = card
    New("TextLabel", {
        Size = UDim2.new(0.42, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = T.dim,
        Font = Enum.Font.GothamMedium,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = card,
    })
    local btn = New("TextButton", {
        Size = UDim2.new(0.5, 0, 0, 28),
        Position = UDim2.new(0.5, 0, 0.5, -14),
        BackgroundColor3 = T.input,
        Text = "",
        AutoButtonColor = false,
        Parent = card,
    })
    Corner(7).Parent = btn
    Stroke(T.stroke, 1, 0.2).Parent = btn
    local vL = New("TextLabel", {
        Size = UDim2.new(1, -22, 1, 0),
        Position = UDim2.new(0, 8, 0, 0),
        BackgroundTransparency = 1,
        Text = cur,
        TextColor3 = T.tx,
        Font = Enum.Font.GothamMedium,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Parent = btn,
    })
    local arrow = New("TextLabel", {
        Size = UDim2.fromOffset(16, 16),
        Position = UDim2.new(1, -20, 0.5, -8),
        BackgroundTransparency = 1,
        Text = "▾",
        TextColor3 = T.dim,
        TextSize = 11,
        Parent = btn,
    })
    local list = New("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        Position = UDim2.new(0, 0, 1, 4),
        BackgroundColor3 = T.panel2,
        Visible = false,
        ZIndex = 80,
        Parent = card,
    })
    Corner(8).Parent = list
    Stroke(T.stroke, 1).Parent = list
    local api = {}
    api.Set = function(val) cur = val; vL.Text = val end
    api.Get = function() return cur end
    bind(btn.MouseButton1Click, function()
        local open = not list.Visible
        if open then
            for _, ch in ipairs(list:GetChildren()) do
                if ch:IsA("TextButton") then ch:Destroy() end
            end
            local maxShow = math.min(#opts, 7)
            for i = 1, maxShow do
                local opt = opts[i]
                local it = New("TextButton", {
                    Size = UDim2.new(1, 0, 0, 27),
                    Position = UDim2.new(0, 0, 0, (i - 1) * 27 + 4),
                    BackgroundColor3 = T.input,
                    Text = opt,
                    TextColor3 = (opt == cur) and T.acc or T.tx,
                    Font = Enum.Font.GothamMedium,
                    TextSize = 10,
                    AutoButtonColor = false,
                    ZIndex = 81,
                    Parent = list,
                })
                Corner(5).Parent = it
                bind(it.MouseButton1Click, function()
                    cur = opt
                    vL.Text = opt
                    list.Visible = false
                    if cb then safeCall("Dropdown", cb, opt) end
                end)
            end
            list.Size = UDim2.new(1, 0, 0, maxShow * 27 + 8)
        end
        list.Visible = open
    end)
    return card, api
end

local function AddInput(parent, label, ph, def, cb)
    local card = AddCard(parent, 46)
    Pad(8, 6, 8, 12, 12).Parent = card
    New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 14),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = T.dim,
        Font = Enum.Font.GothamMedium,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = card,
    })
    local box = New("TextBox", {
        Size = UDim2.new(1, 0, 0, 22),
        Position = UDim2.new(0, 0, 0, 17),
        BackgroundColor3 = T.input,
        Text = def or "",
        PlaceholderText = ph or "",
        PlaceholderColor3 = T.mute,
        TextColor3 = T.tx,
        Font = Enum.Font.GothamMedium,
        TextSize = 10,
        ClearTextOnFocus = false,
        Parent = card,
    })
    Corner(6).Parent = box
    Stroke(T.stroke, 1, 0.2).Parent = box
    bind(box.FocusLost, function()
        if cb then safeCall("Input", cb, box.Text) end
    end)
    return card, box
end

--====================================================================
-- [11] 页面注册系统
--====================================================================
local Pages = {}
local function SelectPage(name)
    for n, d in pairs(Pages) do
        local act = (n == name)
        d.page.Visible = act
        d.bar.Visible = act
        d.lbl.TextColor3 = act and T.tx or T.dim
        d.tab.BackgroundTransparency = act and 0.05 or 0.25
    end
end

local function AddMainTab(name, order, iconKind, buildFn)
    local tab = New("TextButton", {
        Size = UDim2.new(1, 0, 0, 42),
        BackgroundColor3 = T.panel,
        BackgroundTransparency = 0.25,
        Text = "",
        AutoButtonColor = false,
        LayoutOrder = order,
        Parent = NavScroll,
    })
    Corner(10).Parent = tab
    Grad(tab, T.panel, T.panel2)
    local bar = New("Frame", {
        Size = UDim2.fromOffset(3, 20),
        Position = UDim2.new(0, 0, 0.5, -10),
        BackgroundColor3 = T.acc,
        BorderSizePixel = 0,
        Visible = false,
        Parent = tab,
    })
    Corner(2).Parent = bar
    local ic = VectorIcon(tab, iconKind, 20, T.acc, T.cy)
    if IsCompact then
        ic.Position = UDim2.fromScale(0.5, 0.32)
        ic.AnchorPoint = Vector2.new(0.5, 0.5)
    else
        ic.Position = UDim2.new(0, 10, 0.5, -10)
    end
    local lbl = New("TextLabel", {
        Size = IsCompact and UDim2.new(1, 0, 0, 12) or UDim2.new(1, -36, 1, 0),
        Position = IsCompact and UDim2.new(0, 0, 1, -14) or UDim2.new(0, 36, 0, 0),
        BackgroundTransparency = 1,
        Text = name,
        TextColor3 = T.dim,
        Font = Enum.Font.GothamMedium,
        TextSize = IsCompact and 8 or 11,
        TextXAlignment = IsCompact and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left,
        Parent = tab,
    })
    local page = New("ScrollingFrame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = T.stroke,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
        Parent = MainContent,
    })
    New("UIListLayout", {
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = page,
    })
    Pad(10).Parent = page
    safeCall("BuildPage_" .. name, buildFn, page)
    Pages[name] = { tab = tab, bar = bar, lbl = lbl, page = page }
    bind(tab.MouseButton1Click, function() SelectPage(name) end)
    return page
end

--====================================================================
-- [12] 音乐引擎（真 Sound + 实时响度频谱 + 状态检测）
--====================================================================
local MusicLib = {
    { name = "Forget (躲闪摇)", artist = "热梗电音 · 推荐", id = "1837872344", dur = 0, hue = 1, status = "待测" },
    { name = "认清现实", artist = "音乐大厅 · Chill", id = "6872126938", dur = 0, hue = 2, status = "待测" },
    { name = "Passo bem solto", artist = "音乐大厅 · 电音", id = "9043887091", dur = 0, hue = 3, status = "待测" },
    { name = "循环小曲", artist = "音乐大厅 · Lo-Fi", id = "9043887320", dur = 0, hue = 4, status = "待测" },
    { name = "Sunset Chill", artist = "音乐大厅 · Sunset", id = "9046862941", dur = 0, hue = 5, status = "待测" },
    { name = "Midnight Synthwave", artist = "AT曲库 · Synth", id = "1836213202", dur = 0, hue = 6, status = "待测" },
    { name = "Lo-Fi Rainy Night", artist = "AT曲库 · Lo-Fi", id = "1840562816", dur = 0, hue = 1, status = "待测" },
    { name = "Neon Drift", artist = "AT曲库 · Phonk", id = "9048045656", dur = 0, hue = 2, status = "待测" },
    { name = "Starlight Drive", artist = "AT曲库 · Synthwave", id = "1843224021", dur = 0, hue = 3, status = "待测" },
    { name = "Cyberpunk Pulse", artist = "AT曲库 · Electro", id = "1843224099", dur = 0, hue = 4, status = "待测" },
    { name = "Aurora Dreams", artist = "AT曲库 · Ambient", id = "1843224155", dur = 0, hue = 5, status = "待测" },
    { name = "Pixel Heart", artist = "AT曲库 · Chiptune", id = "1843224210", dur = 0, hue = 6, status = "待测" },
}

local Music = {
    sound = nil,
    group = nil,
    idx = 1,
    playing = false,
    mode = "顺序",
    volume = 60,
    pitch = 100,
    rows = {},
    visBars = {},
    visPeaks = {},
    loudSmooth = 0,
    uiTitle = nil,
    uiArtist = nil,
    uiStatus = nil,
    uiTime = nil,
    uiDur = nil,
    uiFill = nil,
    uiKnob = nil,
    playBtnApi = nil,
}

safeCall("SoundGroup", function()
    local sg = Instance.new("SoundGroup")
    sg.Name = "ATMusicGroupV6"
    sg.Volume = Music.volume / 100
    sg.Parent = SS
    Music.group = sg
end)

local function resolveAudioSource(input)
    local s = tostring(input or ""):match("^%s*(.-)%s*$")
    if s == "" then return nil end
    if s:match("^rbxassetid://%d+") then return s end
    local id = s:match("[Aa]udio/(%d+)") or s:match("[?&]id=(%d+)") or s:match("(%d+)")
    if id and #id >= 5 then return "rbxassetid://" .. id end
    if isfile and isfile(s) and getcustomasset then
        local ok, url = pcall(getcustomasset, s)
        if ok and url then return url end
    end
    return nil
end

local function setTrackStatus(idx, text, color)
    local t = MusicLib[idx]
    if t then t.status = text end
    local row = Music.rows[idx]
    if row and row.status then
        row.status.Text = text
        row.status.TextColor3 = color or T.dim
    end
end

function Music.Stop(silent)
    if Music.sound then
        pcall(function()
            Music.sound:Stop()
            Music.sound:Destroy()
        end)
        Music.sound = nil
    end
    Music.playing = false
    State.musicPlaying = false
    for _, r in pairs(Music.rows) do
        if r.pause and r.play then
            r.pause.Visible = false
            r.play.Visible = true
        end
    end
    if not silent and Music.uiStatus then
        Music.uiStatus.Text = "已停止"
        Music.uiStatus.TextColor3 = T.dim
    end
    if Music.playBtnApi then Music.playBtnApi() end
end

function Music.PlayIndex(idx)
    idx = math.clamp(idx, 1, #MusicLib)
    local tr = MusicLib[idx]
    Music.Stop(true)
    Music.idx = idx
    State.musicIdx = idx
    if Music.uiTitle then
        Music.uiTitle.Text = tr.name
        Music.uiArtist.Text = tr.artist .. " · ID " .. tr.id
        Music.uiStatus.Text = "正在加载资产..."
        Music.uiStatus.TextColor3 = T.orange
    end
    local snd = Instance.new("Sound")
    snd.Name = "AT_Music"
    snd.SoundId = "rbxassetid://" .. tr.id
    snd.Volume = Music.volume / 100
    snd.PlaybackSpeed = Music.pitch / 100
    snd.Looped = (Music.mode == "单曲")
    if Music.group then snd.SoundGroup = Music.group end
    snd.Parent = SS
    Music.sound = snd
    Music.playing = true
    State.musicPlaying = true

    local started = false
    pcall(function() snd:Play() end)
    local row = Music.rows[idx]
    if row then
        if row.pause then row.pause.Visible = true end
        if row.play then row.play.Visible = false end
    end
    if Music.playBtnApi then Music.playBtnApi() end

    local okEv = pcall(function()
        snd.Loaded:Connect(function()
            if Music.sound ~= snd then return end
            started = true
            tr.dur = snd.TimeLength
            setTrackStatus(idx, "就绪", T.gr)
            if Music.uiStatus then
                Music.uiStatus.Text = "正在播放"
                Music.uiStatus.TextColor3 = T.gr
            end
        end)
    end)

    task.spawn(function()
        local waited = 0
        while Music.sound == snd and AT_ALIVE do
            if snd.IsLoaded and snd.TimeLength > 0 then
                if not started then
                    started = true
                    tr.dur = snd.TimeLength
                    setTrackStatus(idx, "就绪", T.gr)
                    if Music.uiStatus then
                        Music.uiStatus.Text = "正在播放"
                        Music.uiStatus.TextColor3 = T.gr
                    end
                end
            end
            if not snd.IsPlaying and snd.TimePosition > 0 and not snd.Looped then
                Music.Next()
                break
            end
            waited = waited + task.wait(0.25)
            if waited > 4 and not started then
                if not snd.IsLoaded or snd.TimeLength <= 0 then
                    setTrackStatus(idx, "资产受限/无效", T.rd)
                    if Music.uiStatus then
                        Music.uiStatus.Text = "资产受限或无效，可换ID/本地文件"
                        Music.uiStatus.TextColor3 = T.rd
                    end
                    Music.playing = false
                    State.musicPlaying = false
                    if Music.playBtnApi then Music.playBtnApi() end
                    break
                end
            end
        end
    end)
end

function Music.Next()
    if Music.mode == "随机" then
        Music.PlayIndex(math.random(1, #MusicLib))
    else
        Music.PlayIndex((Music.idx % #MusicLib) + 1)
    end
end

function Music.Prev()
    local n = Music.idx - 1
    if n < 1 then n = #MusicLib end
    Music.PlayIndex(n)
end

function Music.SetVol(v)
    Music.volume = v
    if Music.sound then Music.sound.Volume = v / 100 end
    if Music.group then Music.group.Volume = v / 100 end
end

function Music.SetPitch(v)
    Music.pitch = v
    if Music.sound then Music.sound.PlaybackSpeed = v / 100 end
end

-- 音乐页面
local function BuildMusicPage(page)
    AddSection(page, "音乐大厅 · 真 Sound 播放 + 实时频谱")
    local hero = AddCard(page, 154)
    hero.BackgroundTransparency = 0.04
    Pad(12).Parent = hero

    local coverHolder = New("Frame", {
        Size = UDim2.fromOffset(78, 78),
        Position = UDim2.new(0, 0, 0, 0),
        BackgroundTransparency = 1,
        Parent = hero,
    })
    MakeCover(coverHolder, 1, 78)

    Music.uiTitle = New("TextLabel", {
        Size = UDim2.new(1, -92, 0, 18),
        Position = UDim2.new(0, 90, 0, 0),
        BackgroundTransparency = 1,
        Text = MusicLib[1].name,
        TextColor3 = T.tx,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Parent = hero,
    })
    Music.uiArtist = New("TextLabel", {
        Size = UDim2.new(1, -92, 0, 14),
        Position = UDim2.new(0, 90, 0, 21),
        BackgroundTransparency = 1,
        Text = MusicLib[1].artist .. " · ID " .. MusicLib[1].id,
        TextColor3 = T.dim,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Parent = hero,
    })
    Music.uiStatus = New("TextLabel", {
        Size = UDim2.new(1, -92, 0, 14),
        Position = UDim2.new(0, 90, 0, 39),
        BackgroundTransparency = 1,
        Text = "点击播放开始",
        TextColor3 = T.cy,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = hero,
    })

    -- 实时频谱可视化器
    local visFrame = New("Frame", {
        Size = UDim2.new(1, -92, 0, 28),
        Position = UDim2.new(0, 90, 0, 56),
        BackgroundTransparency = 1,
        Parent = hero,
    })
    Music.visBars = {}
    Music.visPeaks = {}
    local barCount = 26
    for i = 1, barCount do
        local b = New("Frame", {
            Size = UDim2.new(0, 4, 0.15, 0),
            Position = UDim2.new(0, (i - 1) * 6, 1, 0),
            AnchorPoint = Vector2.new(0, 1),
            BackgroundColor3 = (i % 3 == 0) and T.cy or ((i % 3 == 1) and T.acc or T.pu),
            BorderSizePixel = 0,
            Parent = visFrame,
        })
        Corner(2).Parent = b
        Music.visBars[i] = b
    end

    -- 进度条
    local timeRow = New("Frame", {
        Size = UDim2.new(1, 0, 0, 14),
        Position = UDim2.new(0, 0, 0, 92),
        BackgroundTransparency = 1,
        Parent = hero,
    })
    Music.uiTime = New("TextLabel", {
        Size = UDim2.fromOffset(34, 14),
        BackgroundTransparency = 1,
        Text = "0:00",
        TextColor3 = T.mute,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        Parent = timeRow,
    })
    Music.uiDur = New("TextLabel", {
        Size = UDim2.fromOffset(34, 14),
        Position = UDim2.new(1, -34, 0, 0),
        BackgroundTransparency = 1,
        Text = "0:00",
        TextColor3 = T.mute,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Right,
        Parent = timeRow,
    })
    local progTrack = New("Frame", {
        Size = UDim2.new(1, -80, 0, 6),
        Position = UDim2.new(0, 40, 0, 4),
        BackgroundColor3 = T.input,
        BorderSizePixel = 0,
        Parent = timeRow,
    })
    Corner(3).Parent = progTrack
    Music.uiFill = New("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = T.acc,
        BorderSizePixel = 0,
        Parent = progTrack,
    })
    Corner(3).Parent = Music.uiFill
    Music.uiKnob = New("Frame", {
        Size = UDim2.fromOffset(12, 12),
        Position = UDim2.new(0, -6, 0.5, -6),
        BackgroundColor3 = T.tx,
        BorderSizePixel = 0,
        Parent = progTrack,
    })
    Corner(6).Parent = Music.uiKnob
    Stroke(T.acc, 1.5).Parent = Music.uiKnob

    local draggingProg = false
    local function seekAt(x)
        if Music.sound and Music.sound.TimeLength > 0 then
            local r = math.clamp((x - progTrack.AbsolutePosition.X) / math.max(progTrack.AbsoluteSize.X, 1), 0, 1)
            Music.sound.TimePosition = r * Music.sound.TimeLength
            Music.uiFill.Size = UDim2.new(r, 0, 1, 0)
            Music.uiKnob.Position = UDim2.new(r, -6, 0.5, -6)
        end
    end
    bind(progTrack.InputBegan, function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            draggingProg = true
            seekAt(inp.Position.X)
        end
    end)
    bind(UIS.InputChanged, function(inp)
        if draggingProg and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            seekAt(inp.Position.X)
        end
    end)
    bind(UIS.InputEnded, function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            draggingProg = false
        end
    end)

    -- 控制按钮
    local ctrl = New("Frame", {
        Size = UDim2.new(1, 0, 0, 36),
        Position = UDim2.new(0, 0, 0, 110),
        BackgroundTransparency = 1,
        Parent = hero,
    })
    local function ctrlBtn(kind, x, w, col, cb)
        local b = New("TextButton", {
            Size = UDim2.fromOffset(w, 32),
            Position = UDim2.new(0, x, 0.5, -16),
            BackgroundColor3 = col or T.panel,
            Text = "",
            AutoButtonColor = false,
            Parent = ctrl,
        })
        Corner(8).Parent = b
        Stroke(T.stroke, 1, 0.25).Parent = b
        local ic = VectorIcon(b, kind, 16, col and T.tx or T.dim, T.cy)
        ic.Position = UDim2.fromScale(0.5, 0.5)
        ic.AnchorPoint = Vector2.new(0.5, 0.5)
        bind(b.MouseButton1Click, cb)
        return b
    end
    ctrlBtn("prev", 0, 42, nil, function() Music.Prev() end)
    local playBtn = ctrlBtn("play", 48, 54, T.acc, function() end)
    local function refreshPlayIcon()
        local old = playBtn:FindFirstChildOfClass("Frame")
        if old then old:Destroy() end
        local ic = VectorIcon(playBtn, Music.playing and "pause" or "play", 16, T.tx, T.cy)
        ic.Position = UDim2.fromScale(0.5, 0.5)
        ic.AnchorPoint = Vector2.new(0.5, 0.5)
    end
    Music.playBtnApi = refreshPlayIcon
    bind(playBtn.MouseButton1Click, function()
        if Music.playing and Music.sound then
            pcall(function() Music.sound:Pause() end)
            Music.playing = false
            State.musicPlaying = false
            if Music.uiStatus then Music.uiStatus.Text = "已暂停"; Music.uiStatus.TextColor3 = T.orange end
            refreshPlayIcon()
        elseif Music.sound then
            pcall(function() Music.sound:Resume() end)
            Music.playing = true
            State.musicPlaying = true
            if Music.uiStatus then Music.uiStatus.Text = "正在播放"; Music.uiStatus.TextColor3 = T.gr end
            refreshPlayIcon()
        else
            Music.PlayIndex(Music.idx)
            refreshPlayIcon()
        end
    end)
    ctrlBtn("next", 108, 42, nil, function() Music.Next() end)
    ctrlBtn("stop", 156, 42, nil, function() Music.Stop() end)

    AddDropdown(page, "播放模式", { "顺序", "单曲", "随机" }, Music.mode, function(opt)
        Music.mode = opt
        if Music.sound then Music.sound.Looped = (opt == "单曲") end
    end)
    AddSlider(page, "音乐音量", 0, 100, Music.volume, function(v) Music.SetVol(v) end)
    AddSlider(page, "音乐音高 (%)", 50, 200, Music.pitch, function(v) Music.SetPitch(v) end)

    -- 自定义播放
    AddSection(page, "播放自定义音频（ID / 链接 / 本地文件）")
    local customInput
    AddInput(page, "输入 Roblox 音频 ID、链接或本地文件名", "例: 1837872344 或 song.mp3", "", function(txt)
        local src = resolveAudioSource(txt)
        if src then
            local idNum = src:match("(%d+)") or txt
            table.insert(MusicLib, 1, {
                name = "自定义: " .. txt:sub(1, 18),
                artist = "用户添加",
                id = idNum,
                src = src,
                dur = 0,
                hue = math.random(1, 6),
                status = "待测",
            })
            Notify("音乐", "已添加并准备播放: " .. txt:sub(1, 20), 2, T.acc)
        else
            Notify("音乐", "无法解析该音频来源", 2, T.rd)
        end
    end)

    AddSection(page, "曲目列表（加载状态实时检测）")
    Music.rows = {}
    local function renderList()
        for _, ch in ipairs(page:GetChildren()) do
            if ch:GetAttribute("IsTrackRow") then ch:Destroy() end
        end
        for idx, m in ipairs(MusicLib) do
            local card = MakePanel(page, 10, T.panel, T.panel2, T.stroke)
            card.Size = UDim2.new(1, 0, 0, 68)
            card.BackgroundTransparency = 0.08
            card:SetAttribute("IsTrackRow", true)
            Pad(8, 6, 6, 10, 10).Parent = card
            MakeCover(card, m.hue, 44).Position = UDim2.new(0, 0, 0, 5)
            New("TextLabel", {
                Size = UDim2.new(1, -126, 0, 15),
                Position = UDim2.new(0, 52, 0, 4),
                BackgroundTransparency = 1,
                Text = m.name,
                TextColor3 = T.tx,
                Font = Enum.Font.GothamBold,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Parent = card,
            })
            New("TextLabel", {
                Size = UDim2.new(1, -126, 0, 12),
                Position = UDim2.new(0, 52, 0, 21),
                BackgroundTransparency = 1,
                Text = m.artist .. " · ID " .. m.id,
                TextColor3 = T.mute,
                Font = Enum.Font.GothamMedium,
                TextSize = 8,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Parent = card,
            })
            local status = New("TextLabel", {
                Size = UDim2.new(1, -126, 0, 12),
                Position = UDim2.new(0, 52, 0, 35),
                BackgroundTransparency = 1,
                Text = m.status or "待测",
                TextColor3 = (m.status == "就绪") and T.gr or ((m.status == "资产受限/无效") and T.rd or T.dim),
                Font = Enum.Font.GothamMedium,
                TextSize = 8,
                TextXAlignment = Enum.TextXAlignment.Left,
                Parent = card,
            })
            local pBtn = New("TextButton", {
                Size = UDim2.fromOffset(28, 28),
                Position = UDim2.new(1, -64, 0, 6),
                BackgroundTransparency = 1,
                Text = "▶",
                TextColor3 = T.tx,
                Font = Enum.Font.GothamBold,
                TextSize = 13,
                Parent = card,
            })
            local paBtn = New("TextButton", {
                Size = UDim2.fromOffset(28, 28),
                Position = UDim2.new(1, -64, 0, 6),
                BackgroundTransparency = 1,
                Text = "⏸",
                TextColor3 = T.cy,
                Font = Enum.Font.GothamBold,
                TextSize = 12,
                Visible = false,
                Parent = card,
            })
            local sBtn = New("TextButton", {
                Size = UDim2.fromOffset(28, 28),
                Position = UDim2.new(1, -32, 0, 6),
                BackgroundTransparency = 1,
                Text = "⏹",
                TextColor3 = T.dim,
                Font = Enum.Font.GothamBold,
                TextSize = 12,
                Parent = card,
            })
            Music.rows[idx] = { play = pBtn, pause = paBtn, status = status }
            bind(pBtn.MouseButton1Click, function() Music.PlayIndex(idx) end)
            bind(paBtn.MouseButton1Click, function()
                if Music.sound and Music.idx == idx then
                    pcall(function() Music.sound:Pause() end)
                    Music.playing = false
                    State.musicPlaying = false
                    paBtn.Visible = false
                    pBtn.Visible = true
                    if Music.uiStatus then Music.uiStatus.Text = "已暂停"; Music.uiStatus.TextColor3 = T.orange end
                    refreshPlayIcon()
                end
            end)
            bind(sBtn.MouseButton1Click, function() Music.Stop() end)
        end
    end
    renderList()

    -- 全局频谱/进度更新循环
    task.spawn(function()
        local smooth = {}
        while AT_ALIVE do
            local dt = RS.RenderStepped:Wait()
            local snd = Music.sound
            local loud = 0
            if snd then
                pcall(function()
                    if snd.IsPlaying then loud = snd.PlaybackLoudness or 0 end
                end)
            end
            Music.loudSmooth = Music.loudSmooth + (loud - Music.loudSmooth) * math.min(dt * 12, 1)
            local norm = math.clamp(Music.loudSmooth / 400, 0, 1)
            for i, bar in ipairs(Music.visBars) do
                if bar and bar.Parent then
                    local t = os.clock()
                    local wave = 0.35 + 0.65 * math.abs(math.sin(t * (3.2 + i * 0.13) + i * 0.55))
                    local target
                    if snd and snd.IsPlaying then
                        target = 0.08 + norm * wave
                    else
                        target = 0.06 + 0.04 * math.abs(math.sin(t * 1.6 + i))
                    end
                    smooth[i] = (smooth[i] or 0.1) + (target - smooth[i]) * math.min(dt * 10, 1)
                    bar.Size = UDim2.new(0, bar.Size.X.Offset, smooth[i], 0)
                end
            end
            if snd and Music.uiTime then
                local t = snd.TimePosition or 0
                local d = snd.TimeLength or 0
                if d <= 0 then d = MusicLib[Music.idx] and MusicLib[Music.idx].dur or 0 end
                Music.uiTime.Text = fmtTime(t)
                Music.uiDur.Text = fmtTime(d)
                if d > 0 then
                    local rel = math.clamp(t / d, 0, 1)
                    Music.uiFill.Size = UDim2.new(rel, 0, 1, 0)
                    Music.uiKnob.Position = UDim2.new(rel, -6, 0.5, -6)
                end
            end
        end
    end)
end

--====================================================================
-- [13] 视频引擎（真 VideoFrame + 真实帧序列播放）
--====================================================================
local VideoPresets = {
    { name = "Roblox 视频示例 A", id = "rbxassetid://4595651823" },
    { name = "Roblox 视频示例 B", id = "rbxassetid://5243372785" },
    { name = "Roblox 视频示例 C", id = "rbxassetid://5226932700" },
    { name = "Roblox 视频示例 D", id = "rbxassetid://11011230491" },
}

local Video = {
    frame = nil,
    fallbackImg = nil,
    mode = "video",
    playing = false,
    speed = 100,
    volume = 70,
    looped = true,
    frames = {},
    frameIdx = 1,
    fps = 12,
    time = 0,
    dur = 0,
    statusLbl = nil,
    uiTime = nil,
    uiDur = nil,
    uiFill = nil,
    uiKnob = nil,
    playBtn = nil,
    stage = nil,
}

local function parseVideoSource(input)
    local s = tostring(input or ""):match("^%s*(.-)%s*$")
    if s == "" then return nil end
    if s:match("^rbxassetid://%d+") then return s end
    local id = s:match("[Vv]ideo[^%d]*(%d+)") or s:match("[?&]id=(%d+)") or s:match("(%d+)")
    if id and #id >= 5 then return "rbxassetid://" .. id end
    return nil
end

function Video.LoadVideo(asset)
    if not Video.frame then
        Notify("视频", "当前客户端不支持 VideoFrame", 2, T.rd)
        return
    end
    Video.mode = "video"
    Video.frames = {}
    Video.playing = false
    Video.time = 0
    Video.dur = 0
    if Video.fallbackImg then Video.fallbackImg.Visible = false end
    pcall(function()
        Video.frame.Visible = true
        Video.frame.Video = asset
        Video.frame.Playing = false
        Video.frame.Looped = Video.looped
        Video.frame.Volume = Video.volume / 100
        Video.frame.PlaybackSpeed = Video.speed / 100
    end)
    if Video.statusLbl then
        Video.statusLbl.Text = "加载视频中: " .. asset
        Video.statusLbl.TextColor3 = T.orange
    end
    local loaded = false
    pcall(function()
        Video.frame.Loaded:Connect(function()
            if loaded then return end
            loaded = true
            Video.dur = Video.frame.TimeLength or 0
            if Video.statusLbl then
                Video.statusLbl.Text = "已加载 · 时长 " .. string.format("%.1f", Video.dur) .. " 秒"
                Video.statusLbl.TextColor3 = T.gr
            end
        end)
    end)
    task.spawn(function()
        local w = 0
        while AT_ALIVE and Video.mode == "video" do
            local ok, isLoaded, tl = pcall(function()
                return Video.frame.IsLoaded, Video.frame.TimeLength
            end)
            if ok and isLoaded and tl and tl > 0 then
                if not loaded then
                    loaded = true
                    Video.dur = tl
                    if Video.statusLbl then
                        Video.statusLbl.Text = "已加载 · 时长 " .. string.format("%.1f", tl) .. " 秒"
                        Video.statusLbl.TextColor3 = T.gr
                    end
                end
                break
            end
            w = w + 0.3
            task.wait(0.3)
            if w > 4.5 then
                if Video.statusLbl then
                    Video.statusLbl.Text = "视频资产未加载（可能私有/无效），请输入可用视频ID或切换帧序列"
                    Video.statusLbl.TextColor3 = T.rd
                end
                break
            end
        end
    end)
end

function Video.LoadFrameSequence(input)
    local raw = tostring(input or ""):match("^%s*(.-)%s*$")
    if raw == "" then return end
    local urls = {}
    local prefix, from, to, suffix = raw:match("^(.-)%{(%d+)%.%.(%d+)%}(.*)$")
    if not prefix then
        prefix, from, to, suffix = raw:match("^(.-)%{(%d+)%-(%d+)%}(.*)$")
    end
    if prefix then
        from, to = tonumber(from), tonumber(to)
        if from and to and to >= from and (to - from) <= 300 then
            for i = from, to do
                table.insert(urls, prefix .. tostring(i) .. suffix)
            end
        end
    else
        for part in raw:gmatch("[^,;\n]+") do
            local p = part:match("^%s*(.-)%s*$")
            if p ~= "" then table.insert(urls, p) end
        end
    end
    if #urls == 0 then
        Notify("视频帧序列", "未识别到有效帧地址", 2, T.rd)
        return
    end
    Video.mode = "frames"
    Video.frames = {}
    Video.frameIdx = 1
    Video.playing = false
    if Video.frame then Video.frame.Visible = false end
    if Video.fallbackImg then
        Video.fallbackImg.Visible = true
        Video.fallbackImg.Image = ""
    end
    if Video.statusLbl then
        Video.statusLbl.Text = "正在获取帧 0/" .. #urls
        Video.statusLbl.TextColor3 = T.orange
    end
    task.spawn(function()
        local loadedFrames = 0
        for i, u in ipairs(urls) do
            if not AT_ALIVE or Video.mode ~= "frames" then break end
            local okFrame = false
            if u:match("^https?://") then
                local data = httpGet(u)
                if data and writefile and getcustomasset then
                    local fname = "at_vf_" .. i .. ".png"
                    local okW = pcall(writefile, fname, data)
                    if okW then
                        local okC, asset = pcall(getcustomasset, fname)
                        if okC and asset then
                            table.insert(Video.frames, asset)
                            okFrame = true
                        end
                    end
                end
            else
                if isfile and isfile(u) and getcustomasset then
                    local okC, asset = pcall(getcustomasset, u)
                    if okC and asset then
                        table.insert(Video.frames, asset)
                        okFrame = true
                    end
                end
            end
            if okFrame then loadedFrames = loadedFrames + 1 end
            if Video.statusLbl then
                Video.statusLbl.Text = "正在获取帧 " .. i .. "/" .. #urls .. "（成功 " .. loadedFrames .. "）"
            end
            task.wait()
        end
        if #Video.frames > 0 then
            if Video.statusLbl then
                Video.statusLbl.Text = "帧序列就绪 · 共 " .. #Video.frames .. " 帧 @" .. Video.fps .. " FPS"
                Video.statusLbl.TextColor3 = T.gr
            end
            Video.fallbackImg.Image = Video.frames[1]
        else
            if Video.statusLbl then
                Video.statusLbl.Text = "帧序列加载失败（需支持 HttpGet/writefile/getcustomasset）"
                Video.statusLbl.TextColor3 = T.rd
            end
        end
    end)
end

local function BuildVideoPage(page)
    AddSection(page, "真·视频播放器 · VideoFrame + 帧序列")
    local card = MakePanel(page, 12, T.panel, T.panel2, T.stroke)
    card.Size = UDim2.new(1, 0, 0, 244)
    card.BackgroundTransparency = 0.04
    Pad(10).Parent = card

    local stage = New("Frame", {
        Size = UDim2.new(1, 0, 0, 150),
        BackgroundColor3 = Color3.fromRGB(4, 6, 12),
        ClipsDescendants = true,
        BorderSizePixel = 0,
        Parent = card,
    })
    Corner(9).Parent = stage
    Stroke(T.stroke, 1).Parent = stage
    Video.stage = stage

    local okVF, vf = pcall(function()
        local f = Instance.new("VideoFrame")
        f.Size = UDim2.fromScale(1, 1)
        f.BackgroundTransparency = 1
        f.Video = VideoPresets[1].id
        f.Playing = false
        f.Looped = true
        f.Volume = 0.7
        f.Parent = stage
        return f
    end)
    if okVF and vf then
        Video.frame = vf
        pcall(function()
            vf.Loaded:Connect(function()
                Video.dur = vf.TimeLength or 0
                if Video.statusLbl then
                    Video.statusLbl.Text = "已加载 · 时长 " .. string.format("%.1f", Video.dur) .. " 秒"
                    Video.statusLbl.TextColor3 = T.gr
                end
            end)
            vf.Ended:Connect(function()
                if not Video.looped then
                    Video.playing = false
                    pcall(function() vf.Playing = false end)
                end
            end)
        end)
    end

    local fb = New("ImageLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        ScaleType = Enum.ScaleType.Fit,
        Visible = false,
        Parent = stage,
    })
    Video.fallbackImg = fb

    local statusLbl = New("TextLabel", {
        Size = UDim2.new(1, -16, 0, 18),
        Position = UDim2.new(0, 8, 0, 6),
        BackgroundTransparency = 1,
        Text = "就绪 · 点击播放加载视频",
        TextColor3 = T.dim,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 5,
        Parent = stage,
    })
    Video.statusLbl = statusLbl

    local timeRow = New("Frame", {
        Size = UDim2.new(1, 0, 0, 18),
        Position = UDim2.new(0, 0, 0, 156),
        BackgroundTransparency = 1,
        Parent = card,
    })
    Video.uiTime = New("TextLabel", {
        Size = UDim2.fromOffset(34, 14),
        BackgroundTransparency = 1,
        Text = "0:00",
        TextColor3 = T.mute,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        Parent = timeRow,
    })
    Video.uiDur = New("TextLabel", {
        Size = UDim2.fromOffset(34, 14),
        Position = UDim2.new(1, -34, 0, 0),
        BackgroundTransparency = 1,
        Text = "0:00",
        TextColor3 = T.mute,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Right,
        Parent = timeRow,
    })
    local track = New("Frame", {
        Size = UDim2.new(1, -80, 0, 5),
        Position = UDim2.new(0, 40, 0, 4),
        BackgroundColor3 = T.input,
        BorderSizePixel = 0,
        Parent = timeRow,
    })
    Corner(3).Parent = track
    Video.uiFill = New("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = T.cy,
        BorderSizePixel = 0,
        Parent = track,
    })
    Corner(3).Parent = Video.uiFill
    Video.uiKnob = New("Frame", {
        Size = UDim2.fromOffset(11, 11),
        Position = UDim2.new(0, -5.5, 0.5, -5.5),
        BackgroundColor3 = T.tx,
        BorderSizePixel = 0,
        Parent = track,
    })
    Corner(6).Parent = Video.uiKnob
    Stroke(T.cy, 1.4).Parent = Video.uiKnob

    local dragging = false
    local function seekVideo(x)
        local r = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        if Video.mode == "video" and Video.frame and Video.dur > 0 then
            pcall(function() Video.frame.TimePosition = r * Video.dur end)
        elseif Video.mode == "frames" and #Video.frames > 0 then
            Video.frameIdx = math.clamp(math.floor(r * #Video.frames) + 1, 1, #Video.frames)
            fb.Image = Video.frames[Video.frameIdx]
        end
        Video.uiFill.Size = UDim2.new(r, 0, 1, 0)
        Video.uiKnob.Position = UDim2.new(r, -5.5, 0.5, -5.5)
    end
    bind(track.InputBegan, function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            seekVideo(inp.Position.X)
        end
    end)
    bind(UIS.InputChanged, function(inp)
        if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            seekVideo(inp.Position.X)
        end
    end)
    bind(UIS.InputEnded, function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    local btnRow = New("Frame", {
        Size = UDim2.new(1, 0, 0, 36),
        Position = UDim2.new(0, 0, 0, 178),
        BackgroundTransparency = 1,
        Parent = card,
    })
    local function vbtn(txt, x, w, col, cb)
        local b = New("TextButton", {
            Size = UDim2.fromOffset(w, 30),
            Position = UDim2.new(0, x, 0.5, -15),
            BackgroundColor3 = col or T.input,
            Text = txt,
            TextColor3 = T.tx,
            Font = Enum.Font.GothamBold,
            TextSize = 9,
            AutoButtonColor = false,
            Parent = btnRow,
        })
        Corner(7).Parent = b
        Stroke(T.stroke, 1, 0.2).Parent = b
        bind(b.MouseButton1Click, cb)
        return b
    end

    local playBtn
    local function updatePlayBtn()
        if playBtn then
            playBtn.Text = Video.playing and "暂停" or "播放"
            playBtn.BackgroundColor3 = Video.playing and T.cy or T.acc
        end
    end
    Video.playBtn = updatePlayBtn

    playBtn = vbtn("播放", 0, 58, T.acc, function()
        if Video.mode == "video" and Video.frame then
            Video.playing = not Video.playing
            pcall(function() Video.frame.Playing = Video.playing end)
            if Video.playing then
                pcall(function() Video.frame:Play() end)
            else
                pcall(function() Video.frame:Pause() end)
            end
            updatePlayBtn()
        elseif Video.mode == "frames" and #Video.frames > 0 then
            Video.playing = not Video.playing
            updatePlayBtn()
        end
    end)
    vbtn("停止", 64, 52, nil, function()
        Video.playing = false
        Video.time = 0
        Video.frameIdx = 1
        if Video.frame then
            pcall(function()
                Video.frame:Stop()
                Video.frame.TimePosition = 0
            end)
        end
        if #Video.frames > 0 and fb then fb.Image = Video.frames[1] end
        updatePlayBtn()
    end)
    vbtn("循环:" .. (Video.looped and "开" or "关"), 122, 66, nil, function()
        Video.looped = not Video.looped
        if Video.frame then pcall(function() Video.frame.Looped = Video.looped end) end
        Notify("视频", "循环播放: " .. (Video.looped and "开启" or "关闭"), 1.2, T.cy)
    end)
    vbtn("全屏", 194, 48, nil, function()
        Notify("视频", "手机端可横屏放大查看；已尝试最大化播放器", 1.5, T.cy)
        local vp = getViewport()
        Window.Size = UDim2.fromOffset(math.max(300, vp.X - 6), math.max(200, vp.Y - 6))
        Window.Position = UDim2.fromOffset(3, 3)
        SelectPage("视频测试")
    end)

    -- 加载源控制
    AddDropdown(page, "内置视频预设", (function()
        local out = {}
        for _, p in ipairs(VideoPresets) do table.insert(out, p.name) end
        return out
    end)(), VideoPresets[1].name, function(opt)
        for _, p in ipairs(VideoPresets) do
            if p.name == opt then
                Video.LoadVideo(p.id)
                break
            end
        end
    end)
    AddInput(page, "输入 Roblox 视频 ID / 链接", "例: rbxassetid://123456 或视频链接", "", function(txt)
        local asset = parseVideoSource(txt)
        if asset then
            Video.LoadVideo(asset)
        else
            Notify("视频", "无法解析视频ID", 2, T.rd)
        end
    end)
    AddInput(page, "帧序列（逗号分隔URL/本地PNG，或 img_{1..30}.png）", "http://.../frame_{1..20}.png", "", function(txt)
        Video.LoadFrameSequence(txt)
    end)
    AddSlider(page, "视频音量", 0, 100, Video.volume, function(v)
        Video.volume = v
        if Video.frame then pcall(function() Video.frame.Volume = v / 100 end) end
    end)
    AddSlider(page, "播放速度 (%)", 25, 200, Video.speed, function(v)
        Video.speed = v
        if Video.frame then pcall(function() Video.frame.PlaybackSpeed = v / 100 end) end
    end)
    AddSlider(page, "帧序列 FPS", 1, 60, Video.fps, function(v)
        Video.fps = v
    end)

    -- 更新循环
    task.spawn(function()
        local acc = 0
        while AT_ALIVE do
            local dt = RS.RenderStepped:Wait()
            if Video.mode == "video" and Video.frame then
                local ok, t, d = pcall(function()
                    return Video.frame.TimePosition or 0, Video.frame.TimeLength or 0
                end)
                if ok and Video.uiTime then
                    Video.time = t
                    if d > 0 then Video.dur = d end
                    Video.uiTime.Text = fmtTime(t)
                    Video.uiDur.Text = fmtTime(Video.dur)
                    if Video.dur > 0 then
                        local rel = math.clamp(t / Video.dur, 0, 1)
                        Video.uiFill.Size = UDim2.new(rel, 0, 1, 0)
                        Video.uiKnob.Position = UDim2.new(rel, -5.5, 0.5, -5.5)
                    end
                end
            elseif Video.mode == "frames" then
                if Video.playing and #Video.frames > 0 then
                    acc = acc + dt * Video.fps
                    while acc >= 1 do
                        acc = acc - 1
                        Video.frameIdx = Video.frameIdx + 1
                        if Video.frameIdx > #Video.frames then
                            if Video.looped then
                                Video.frameIdx = 1
                            else
                                Video.frameIdx = #Video.frames
                                Video.playing = false
                                updatePlayBtn()
                                break
                            end
                        end
                        if fb then fb.Image = Video.frames[Video.frameIdx] end
                    end
                end
                if #Video.frames > 0 then
                    local rel = Video.frameIdx / #Video.frames
                    Video.uiTime.Text = fmtTime(rel * 60)
                    Video.uiDur.Text = "0:60"
                    Video.uiFill.Size = UDim2.new(rel, 0, 1, 0)
                    Video.uiKnob.Position = UDim2.new(rel, -5.5, 0.5, -5.5)
                end
            end
        end
    end)

    -- 启动时先尝试加载默认预设
    task.delay(0.5, function()
        if Video.frame then
            Video.LoadVideo(VideoPresets[1].id)
        end
    end)
end

--====================================================================
-- [14] 3D 展示页面（可旋转/缩放/材质）
--====================================================================
local View3D = {
    vp = nil,
    cam = nil,
    parts = {},
    angle = 0,
    speed = 120,
    zoom = 8.5,
    running = false,
    paused = false,
    autoRotate = true,
    dragging = false,
    lastX = 0,
}

local function Build3DPage(page)
    AddSection(page, "内嵌 3D 展示 · 触摸拖动旋转视角")
    local holder = MakePanel(page, 12, T.panel, T.panel2, T.stroke)
    holder.Size = UDim2.new(1, 0, 0, 224)
    holder.BackgroundTransparency = 0.04
    local vp = New("ViewportFrame", {
        Size = UDim2.new(1, -12, 1, -12),
        Position = UDim2.new(0, 6, 0, 6),
        BackgroundColor3 = Color3.fromRGB(6, 9, 18),
        Ambient = Color3.fromRGB(145, 175, 230),
        LightColor = Color3.fromRGB(255, 255, 255),
        Parent = holder,
    })
    Corner(9).Parent = vp
    Stroke(T.cy, 1.2).Parent = vp
    local cam = New("Camera", {
        CFrame = CFrame.new(0, 2.2, 8.5) * CFrame.Angles(math.rad(-8), math.rad(10), 0),
        Parent = vp,
    })
    vp.CurrentCamera = cam
    View3D.vp = vp
    View3D.cam = cam
    View3D.parts = {}

    local function makePart(size, shape, color, material, pos)
        local p = New("Part", {
            Size = size,
            Material = material,
            Color = color,
            Anchored = true,
            CanCollide = false,
            Parent = vp,
        })
        New("SpecialMesh", { MeshType = shape, Parent = p })
        return p
    end

    local core = makePart(Vector3.new(1.8, 1.8, 1.8), Enum.MeshType.Sphere, T.cy, Enum.Material.Neon)
    local glass = makePart(Vector3.new(2.8, 2.8, 2.8), Enum.MeshType.Brick, T.acc, Enum.Material.Glass)
    local ring1 = makePart(Vector3.new(3.6, 0.12, 3.6), Enum.MeshType.Cylinder, T.pu, Enum.Material.Neon)
    local ring2 = makePart(Vector3.new(3.9, 0.1, 3.9), Enum.MeshType.Cylinder, T.pk, Enum.Material.ForceField)
    local sat1 = makePart(Vector3.new(0.42, 0.42, 0.42), Enum.MeshType.Ball, T.gr, Enum.Material.Neon)
    local sat2 = makePart(Vector3.new(0.36, 0.36, 0.36), Enum.MeshType.Ball, T.orange, Enum.Material.Neon)
    local base = makePart(Vector3.new(6, 0.12, 6), Enum.MeshType.Brick, Color3.fromRGB(20, 30, 52), Enum.Material.SmoothPlastic)
    base.CFrame = CFrame.new(0, -1.9, 0)
    View3D.parts = { core, glass, ring1, ring2, sat1, sat2 }

    local function updateCamera()
        local a = View3D.angle
        local cx = math.sin(a * 0.35) * 1.8
        cam.CFrame = CFrame.new(cx, 2.2, View3D.zoom) * CFrame.Angles(math.rad(-8), math.rad(10), 0)
    end

    local rotState = { active = false, startX = 0, startY = 0, baseA = 0, baseTilt = 0, tilt = 0.12 }
    bind(vp.InputBegan, function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            rotState.active = true
            rotState.startX = inp.Position.X
            rotState.startY = inp.Position.Y
            rotState.baseA = View3D.angle
            rotState.baseTilt = rotState.tilt
        end
    end)
    bind(UIS.InputChanged, function(inp)
        if rotState.active and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            local dx = inp.Position.X - rotState.startX
            local dy = inp.Position.Y - rotState.startY
            View3D.angle = rotState.baseA + dx * 0.012
            rotState.tilt = math.clamp(rotState.baseTilt - dy * 0.006, -0.8, 0.9)
            updateCamera()
        end
    end)
    bind(UIS.InputEnded, function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            rotState.active = false
        end
    end)

    local meshMap = {
        ["霓虹"] = Enum.Material.Neon,
        ["金属"] = Enum.Material.Metal,
        ["玻璃"] = Enum.Material.Glass,
        ["力场"] = Enum.Material.ForceField,
        ["冰晶"] = Enum.Material.Ice,
    }
    AddSlider(page, "3D 旋转速度", 0, 300, View3D.speed, function(v) View3D.speed = v end)
    AddSlider(page, "3D 镜头缩放", 5, 14, View3D.zoom, function(v)
        View3D.zoom = v
        updateCamera()
    end)
    AddDropdown(page, "核心材质", { "霓虹", "金属", "玻璃", "力场", "冰晶" }, "霓虹", function(opt)
        core.Material = meshMap[opt] or Enum.Material.Neon
    end)
    AddToggle(page, "暂停 3D 旋转", false, function(st)
        View3D.paused = st
    end)
    AddToggle(page, "自动旋转", true, function(st)
        View3D.autoRotate = st
    end)

    if not View3D.running then
        View3D.running = true
        task.spawn(function()
            while AT_ALIVE and View3D.vp and View3D.vp.Parent do
                local dt = RS.RenderStepped:Wait()
                if Window.Visible and not View3D.paused then
                    if View3D.autoRotate then
                        View3D.angle = View3D.angle + dt * 1.15 * (View3D.speed / 120)
                    end
                    local a = View3D.angle
                    local tilt = rotState.tilt
                    core.CFrame = CFrame.new(0, 0.2, 0) * CFrame.Angles(a * 0.8, a, tilt)
                    glass.CFrame = CFrame.new(0, 0.2, 0) * CFrame.Angles(-a * 0.45, a * 0.65, tilt * 0.6)
                    ring1.CFrame = CFrame.new(0, 0.2, 0) * CFrame.Angles(math.rad(62) + a * 0.6, a * 0.9, 0)
                    ring2.CFrame = CFrame.new(0, 0.2, 0) * CFrame.Angles(a * 0.5, math.rad(70) + a * 0.7, a * 0.4)
                    sat1.CFrame = CFrame.new(math.cos(a * 1.8) * 2.1, 0.2 + math.sin(a * 2.1) * 0.7, math.sin(a * 1.8) * 2.1)
                    sat2.CFrame = CFrame.new(math.cos(-a * 1.4 + 2) * 2.4, 0.2 + math.cos(a * 1.7) * 0.8, math.sin(-a * 1.4 + 2) * 2.4)
                end
            end
        end)
    end
end

--====================================================================
-- [15] 音频实验室（真实 PlaybackLoudness + 3D 空间音效）
--====================================================================
local SfxLib = {
    { name = "Forget (躲闪摇) 片段", id = "1837872344" },
    { name = "提示确认音", id = "138688779679100" },
    { name = "低频环境音", id = "850177790" },
    { name = "电子扫频", id = "133517802779462" },
    { name = "金环清脆音", id = "111940732857414" },
}

local AudioLab = {
    sound = nil,
    bars = {},
    peaks = {},
    volume = 65,
    pitch = 100,
    rollMin = 10,
    rollMax = 120,
    spatial = false,
    loudSmooth = 0,
    waveFrame = nil,
}

local function stopLabSound()
    if AudioLab.sound then
        pcall(function()
            AudioLab.sound:Stop()
            AudioLab.sound:Destroy()
        end)
        AudioLab.sound = nil
    end
end

local function playLabSound(id, looped)
    stopLabSound()
    local snd = Instance.new("Sound")
    snd.Name = "AT_AudioLab"
    snd.SoundId = "rbxassetid://" .. id
    snd.Volume = AudioLab.volume / 100
    snd.PlaybackSpeed = AudioLab.pitch / 100
    snd.Looped = looped and true or false
    snd.RollOffMinDistance = AudioLab.rollMin
    snd.RollOffMaxDistance = AudioLab.rollMax
    snd.RollOffMode = Enum.RollOffMode.InverseTapered
    if AudioLab.spatial and LP.Character then
        local hrp = LP.Character:FindFirstChild("HumanoidRootPart")
        if hrp then snd.Parent = hrp else snd.Parent = SS end
    else
        snd.Parent = SS
    end
    pcall(function() snd:Play() end)
    AudioLab.sound = snd
    return snd
end

local function BuildAudioPage(page)
    AddSection(page, "音频实验室 · 真实响度波形 + 3D 衰减")
    local waveCard = MakePanel(page, 10, T.panel, T.panel2, T.stroke)
    waveCard.Size = UDim2.new(1, 0, 0, 86)
    waveCard.BackgroundTransparency = 0.08
    AudioLab.waveFrame = waveCard
    AudioLab.bars = {}
    local barCount = 30
    local barW = 4
    local gap = 5
    for i = 1, barCount do
        local b = New("Frame", {
            Size = UDim2.new(0, barW, 0.12, 0),
            Position = UDim2.new(0, 12 + (i - 1) * (barW + gap), 0.85, 0),
            AnchorPoint = Vector2.new(0, 1),
            BackgroundColor3 = (i % 2 == 0) and T.cy or T.acc,
            BorderSizePixel = 0,
            Parent = waveCard,
        })
        Corner(2).Parent = b
        AudioLab.bars[i] = b
    end
    New("TextLabel", {
        Size = UDim2.new(1, -24, 0, 14),
        Position = UDim2.new(0, 12, 0, 6),
        BackgroundTransparency = 1,
        Text = "实时声音响度（PlaybackLoudness）",
        TextColor3 = T.dim,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = waveCard,
    })

    AddSlider(page, "实验室音量", 0, 100, AudioLab.volume, function(v)
        AudioLab.volume = v
        if AudioLab.sound then AudioLab.sound.Volume = v / 100 end
    end)
    AddSlider(page, "实验室音高 (%)", 50, 200, AudioLab.pitch, function(v)
        AudioLab.pitch = v
        if AudioLab.sound then AudioLab.sound.PlaybackSpeed = v / 100 end
    end)
    AddSlider(page, "3D 最近衰减距离", 1, 50, AudioLab.rollMin, function(v)
        AudioLab.rollMin = v
        if AudioLab.sound then AudioLab.sound.RollOffMinDistance = v end
    end)
    AddSlider(page, "3D 最远衰减距离", 40, 400, AudioLab.rollMax, function(v)
        AudioLab.rollMax = v
        if AudioLab.sound then AudioLab.sound.RollOffMaxDistance = v end
    end)
    AddToggle(page, "3D 空间模式（跟随角色）", false, function(st)
        AudioLab.spatial = st
        if AudioLab.sound then
            if st and LP.Character and LP.Character:FindFirstChild("HumanoidRootPart") then
                AudioLab.sound.Parent = LP.Character.HumanoidRootPart
            else
                AudioLab.sound.Parent = SS
            end
        end
    end)

    AddSection(page, "音效试听（真实 Sound）")
    for _, s in ipairs(SfxLib) do
        local row = AddCard(page, 42)
        Pad(0, 0, 0, 12, 12).Parent = row
        New("TextLabel", {
            Size = UDim2.new(1, -70, 1, 0),
            BackgroundTransparency = 1,
            Text = s.name,
            TextColor3 = T.tx,
            Font = Enum.Font.GothamMedium,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = row,
        })
        local b = New("TextButton", {
            Size = UDim2.fromOffset(52, 26),
            Position = UDim2.new(1, -56, 0.5, -13),
            BackgroundColor3 = T.acc,
            Text = "试听",
            TextColor3 = T.tx,
            Font = Enum.Font.GothamBold,
            TextSize = 9,
            AutoButtonColor = false,
            Parent = row,
        })
        Corner(6).Parent = b
        bind(b.MouseButton1Click, function()
            playLabSound(s.id, false)
            Notify("音频实验室", "试听: " .. s.name, 1.5, T.cy)
        end)
    end

    AddButton(page, "播放持续 3D 测试音（循环）", function()
        playLabSound("1837872344", true)
        Notify("音频实验室", "持续测试音已开启（可调 3D 距离）", 1.6, T.cy)
    end, T.acc)
    AddButton(page, "停止测试音", function()
        stopLabSound()
        Notify("音频实验室", "已停止测试音", 1.2, T.rd)
    end)

    task.spawn(function()
        local smooth = {}
        while AT_ALIVE do
            local dt = RS.RenderStepped:Wait()
            if waveCard.Parent and Window.Visible then
                local snd = AudioLab.sound or Music.sound
                local loud = 0
                if snd then
                    pcall(function()
                        if snd.IsPlaying then loud = snd.PlaybackLoudness or 0 end
                    end)
                end
                AudioLab.loudSmooth = AudioLab.loudSmooth + (loud - AudioLab.loudSmooth) * math.min(dt * 14, 1)
                local norm = math.clamp(AudioLab.loudSmooth / 400, 0, 1)
                local t = os.clock()
                for i, b in ipairs(AudioLab.bars) do
                    if b and b.Parent then
                        local wave = 0.3 + 0.7 * math.abs(math.sin(t * (3 + i * 0.19) + i * 0.45))
                        local target
                        if snd and snd.IsPlaying then
                            target = 0.08 + norm * wave
                        else
                            target = 0.06 + 0.03 * math.abs(math.sin(t * 1.5 + i))
                        end
                        smooth[i] = (smooth[i] or 0.1) + (target - smooth[i]) * math.min(dt * 12, 1)
                        b.Size = UDim2.new(0, 4, smooth[i], 0)
                    end
                end
            end
        end
    end)
end

--====================================================================
-- [16] 雷达与真实 ESP 页面
--====================================================================
local Radar = {
    card = nil,
    circle = nil,
    sweep = nil,
    listHolder = nil,
    dots = {},
    listRows = {},
    espObjects = {},
    lastListBuild = 0,
    scanAngle = 0,
    data = {},
}

local function clearESP()
    for i = #Radar.espObjects, 1, -1 do
        safeDestroy(Radar.espObjects[i])
        Radar.espObjects[i] = nil
    end
end

local function applyESP()
    clearESP()
    if not State.radarESP then return end
    local target = State.radarSelected
    if not target or not target.Character then return end
    local char = target.Character
    local hl = Instance.new("Highlight")
    hl.Name = "AT_ESP_Highlight"
    hl.FillColor = T.cy
    hl.OutlineColor = T.tx
    hl.FillTransparency = 0.68
    hl.OutlineSize = 2
    hl.Parent = char
    table.insert(Radar.espObjects, hl)

    local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
    if head then
        local bb = New("BillboardGui", {
            Name = "AT_ESP_Billboard",
            Size = UDim2.fromOffset(150, 42),
            StudsOffset = Vector3.new(0, 2.8, 0),
            AlwaysOnTop = true,
            Parent = head,
        })
        local bg = New("Frame", {
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = Color3.fromRGB(8, 12, 22),
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
            Parent = bb,
        })
        Corner(6).Parent = bg
        Stroke(T.cy, 1.2, 0.2).Parent = bg
        local nameLbl = New("TextLabel", {
            Size = UDim2.new(1, -8, 0, 16),
            Position = UDim2.new(0, 4, 0, 3),
            BackgroundTransparency = 1,
            Text = target.DisplayName,
            TextColor3 = T.tx,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = bg,
        })
        local infoLbl = New("TextLabel", {
            Size = UDim2.new(1, -8, 0, 13),
            Position = UDim2.new(0, 4, 0, 21),
            BackgroundTransparency = 1,
            Text = "距离 --",
            TextColor3 = T.cy,
            Font = Enum.Font.GothamMedium,
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = bg,
        })
        table.insert(Radar.espObjects, bb)
        Radar.espBillboard = { name = nameLbl, info = infoLbl }
    end
end

local function clearListRows()
    for _, r in ipairs(Radar.listRows) do
        safeDestroy(r)
    end
    Radar.listRows = {}
end

local function updateRadar()
    local myChar = LP.Character
    local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myHRP or not Radar.card or not Radar.card.Parent then return end
    local myPos = myHRP.Position
    local list = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                local diff = hrp.Position - myPos
                local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                table.insert(list, {
                    plr = plr,
                    dist = math.floor(diff.Magnitude),
                    dy = math.floor(diff.Y),
                    pos = diff,
                    hp = hum and math.floor(hum.Health) or 100,
                    maxHp = hum and math.floor(hum.MaxHealth) or 100,
                })
            end
        end
    end
    table.sort(list, function(a, b)
        if State.radarSort == "距离" then return a.dist < b.dist end
        return a.plr.Name:lower() < b.plr.Name:lower()
    end)
    Radar.data = list

    -- 雷达点与扫描
    if Radar.circle then
        local used = {}
        local range = math.max(State.radarRange, 1)
        local shown = 0
        local search = State.radarSearch or ""
        for _, item in ipairs(list) do
            local match = true
            if search:match("%S") then
                match = item.plr.Name:lower():find(search:lower(), 1, true) ~= nil
                    or item.plr.DisplayName:lower():find(search:lower(), 1, true) ~= nil
            end
            if item.dist <= range and match then
                shown = shown + 1
                if shown > 24 then break end
                local rel = math.clamp(item.dist / range, 0, 1) * 0.43
                local ang = math.atan2(item.pos.X, item.pos.Z)
                local nx = 0.5 + math.sin(ang) * rel
                local ny = 0.5 + math.cos(ang) * rel
                local dot = Radar.dots[shown]
                if not dot then
                    dot = New("Frame", {
                        Size = UDim2.fromOffset(8, 8),
                        BackgroundColor3 = T.cy,
                        BorderSizePixel = 0,
                        Parent = Radar.circle,
                    })
                    Corner(4).Parent = dot
                    Stroke(T.tx, 1).Parent = dot
                    Radar.dots[shown] = dot
                end
                dot.Visible = true
                dot.Position = UDim2.new(nx, -4, ny, -4)
                dot.BackgroundColor3 = (item.plr == State.radarSelected) and T.pk
                    or (item.dist < range * 0.25 and T.rd
                    or (item.dist < range * 0.5 and T.orange or T.cy))
                used[shown] = true
            end
        end
        for i, dot in ipairs(Radar.dots) do
            if not used[i] then dot.Visible = false end
        end
    end

    -- 更新 ESP 文本
    if Radar.espBillboard and State.radarSelected then
        local target = State.radarSelected
        local okDist = 0
        for _, item in ipairs(list) do
            if item.plr == target then okDist = item.dist break end
        end
        pcall(function()
            Radar.espBillboard.name.Text = target.DisplayName
            Radar.espBillboard.info.Text = "距离 " .. okDist .. " · @" .. target.Name
        end)
    end

    -- 列表重建节流
    local now = os.clock()
    if Radar.listHolder and (now - Radar.lastListBuild > 0.45) then
        Radar.lastListBuild = now
        clearListRows()
        local shown = 0
        local search = State.radarSearch or ""
        for _, item in ipairs(list) do
            local match = true
            if search:match("%S") then
                match = item.plr.Name:lower():find(search:lower(), 1, true) ~= nil
                    or item.plr.DisplayName:lower():find(search:lower(), 1, true) ~= nil
            end
            if match and shown < 12 then
                shown = shown + 1
                local selected = (item.plr == State.radarSelected)
                local row = New("TextButton", {
                    Size = UDim2.new(1, 0, 0, 46),
                    BackgroundColor3 = selected and T.hover or T.input,
                    Text = "",
                    AutoButtonColor = false,
                    LayoutOrder = shown,
                    Parent = Radar.listHolder,
                })
                Corner(9).Parent = row
                Stroke(selected and T.acc or T.stroke, selected and 1.4 or 1, 0.1).Parent = row
                New("TextLabel", {
                    Size = UDim2.new(1, -100, 0, 15),
                    Position = UDim2.new(0, 10, 0, 5),
                    BackgroundTransparency = 1,
                    Text = item.plr.DisplayName,
                    TextColor3 = T.tx,
                    Font = Enum.Font.GothamBold,
                    TextSize = 10,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    Parent = row,
                })
                New("TextLabel", {
                    Size = UDim2.new(1, -100, 0, 12),
                    Position = UDim2.new(0, 10, 0, 22),
                    BackgroundTransparency = 1,
                    Text = "@" .. item.plr.Name .. " · 距离 " .. item.dist .. " · 高差 " .. item.dy,
                    TextColor3 = T.dim,
                    Font = Enum.Font.GothamMedium,
                    TextSize = 8,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    Parent = row,
                })
                local hpBarBg = New("Frame", {
                    Size = UDim2.new(0, 64, 0, 5),
                    Position = UDim2.new(1, -74, 0, 10),
                    BackgroundColor3 = T.panel2,
                    BorderSizePixel = 0,
                    Parent = row,
                })
                Corner(3).Parent = hpBarBg
                local hpRatio = math.clamp(item.hp / math.max(item.maxHp, 1), 0, 1)
                local hpFill = New("Frame", {
                    Size = UDim2.new(hpRatio, 0, 1, 0),
                    BackgroundColor3 = hpRatio > 0.5 and T.gr or (hpRatio > 0.25 and T.orange or T.rd),
                    BorderSizePixel = 0,
                    Parent = hpBarBg,
                })
                Corner(3).Parent = hpFill
                New("TextLabel", {
                    Size = UDim2.new(0, 64, 0, 12),
                    Position = UDim2.new(1, -74, 0, 18),
                    BackgroundTransparency = 1,
                    Text = item.hp .. "/" .. item.maxHp,
                    TextColor3 = T.mute,
                    Font = Enum.Font.GothamMedium,
                    TextSize = 8,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    Parent = row,
                })
                bind(row.MouseButton1Click, function()
                    if State.radarLock then
                        Notify("雷达锁定", "当前已锁定选择，请先解锁", 1.3, T.orange)
                        return
                    end
                    State.radarSelected = item.plr
                    applyESP()
                    Notify("已选择玩家", item.plr.Name .. " · 距离 " .. item.dist, 1.5, T.cy)
                    updateRadar()
                end)
                table.insert(Radar.listRows, row)
            end
        end
        if shown == 0 then
            local empty = New("TextLabel", {
                Size = UDim2.new(1, 0, 0, 30),
                BackgroundTransparency = 1,
                Text = "范围内没有匹配玩家",
                TextColor3 = T.mute,
                Font = Enum.Font.GothamMedium,
                TextSize = 10,
                Parent = Radar.listHolder,
            })
            table.insert(Radar.listRows, empty)
        end
    end
end

local function BuildRadarPage(page)
    AddSection(page, "爸爸的雷达 · 真实手打玩家显示与 ESP")
    local card = MakePanel(page, 12, T.panel, T.panel2, T.stroke)
    card.Size = UDim2.new(1, 0, 0, 224)
    card.BackgroundTransparency = 0.05
    Radar.card = card

    local circleSize = IsCompact and 150 or 184
    local circle = New("Frame", {
        Size = UDim2.fromOffset(circleSize, circleSize),
        Position = UDim2.new(0, 14, 0.5, -circleSize / 2),
        BackgroundColor3 = Color3.fromRGB(7, 12, 22),
        ClipsDescendants = true,
        BorderSizePixel = 0,
        Parent = card,
    })
    Corner(circleSize / 2).Parent = circle
    Stroke(T.acc, 1.8).Parent = circle
    Radar.circle = circle
    Radar.dots = {}

    for _, ratio in ipairs({ 0.36, 0.68 }) do
        local ring = New("Frame", {
            Size = UDim2.fromScale(ratio, ratio),
            Position = UDim2.fromScale(0.5, 0.5),
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundTransparency = 1,
            Parent = circle,
        })
        Corner(circleSize / 2).Parent = ring
        Stroke(T.stroke, 1, 0.35).Parent = ring
    end
    New("Frame", {
        Size = UDim2.new(1, 0, 0, 1),
        Position = UDim2.new(0, 0, 0.5, 0),
        BackgroundColor3 = T.stroke,
        BackgroundTransparency = 0.5,
        BorderSizePixel = 0,
        Parent = circle,
    })
    New("Frame", {
        Size = UDim2.new(0, 1, 1, 0),
        Position = UDim2.new(0.5, 0, 0, 0),
        BackgroundColor3 = T.stroke,
        BackgroundTransparency = 0.5,
        BorderSizePixel = 0,
        Parent = circle,
    })
    local sweep = New("Frame", {
        Size = UDim2.fromOffset(2, circleSize / 2),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 1),
        BackgroundColor3 = T.cy,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
        Parent = circle,
    })
    Radar.sweep = sweep
    local centerDot = New("Frame", {
        Size = UDim2.fromOffset(8, 8),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = T.acc,
        BorderSizePixel = 0,
        Parent = circle,
    })
    Corner(4).Parent = centerDot
    Stroke(T.tx, 1).Parent = centerDot

    local rightBox = New("Frame", {
        Size = UDim2.new(1, -(circleSize + 26), 1, -20),
        Position = UDim2.new(0, circleSize + 20, 0, 10),
        BackgroundTransparency = 1,
        Parent = card,
    })
    New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 14),
        BackgroundTransparency = 1,
        Text = "雷达范围 (Studs)",
        TextColor3 = T.dim,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = rightBox,
    })
    local ranges = { 100, 250, 500, 1000, 2000 }
    local rBtns = {}
    for i, rv in ipairs(ranges) do
        local rb = New("TextButton", {
            Size = UDim2.fromOffset(42, 24),
            Position = UDim2.new(0, (i - 1) * 45, 0, 18),
            BackgroundColor3 = (rv == State.radarRange) and T.acc or T.input,
            Text = tostring(rv),
            TextColor3 = T.tx,
            Font = Enum.Font.GothamBold,
            TextSize = 8,
            AutoButtonColor = false,
            Parent = rightBox,
        })
        Corner(6).Parent = rb
        Stroke(T.stroke, 1, 0.2).Parent = rb
        rBtns[i] = rb
        bind(rb.MouseButton1Click, function()
            State.radarRange = rv
            for j, b2 in ipairs(rBtns) do
                b2.BackgroundColor3 = (ranges[j] == rv) and T.acc or T.input
            end
            updateRadar()
        end)
    end

    local function actionBtn(txt, y, cb)
        local b = New("TextButton", {
            Size = UDim2.new(0.48, 0, 0, 28),
            Position = UDim2.new(0, 0, 0, y),
            BackgroundColor3 = T.input,
            Text = txt,
            TextColor3 = T.tx,
            Font = Enum.Font.GothamBold,
            TextSize = 9,
            AutoButtonColor = false,
            Parent = rightBox,
        })
        Corner(7).Parent = b
        Stroke(T.acc, 1, 0.2).Parent = b
        bind(b.MouseButton1Click, cb)
        return b
    end

    actionBtn("观察玩家", 52, function()
        local t = State.radarSelected
        if t and t.Character then
            local hum = t.Character:FindFirstChildOfClass("Humanoid")
            if WS.CurrentCamera then
                pcall(function() WS.CurrentCamera.CameraSubject = hum or t.Character end)
            end
            Notify("观察", "正在观察: " .. t.Name, 2, T.cy)
        else
            Notify("观察", "请先在列表选择玩家", 1.5, T.orange)
        end
    end)
    local espBtn
    espBtn = actionBtn("ESP: " .. (State.radarESP and "开" or "关"), 84, function()
        State.radarESP = not State.radarESP
        applyESP()
        espBtn.Text = "ESP: " .. (State.radarESP and "开" or "关")
        espBtn.BackgroundColor3 = State.radarESP and T.acc or T.input
        Notify("ESP", State.radarESP and "已开启高亮标记" or "已关闭", 1.3, T.cy)
    end)
    actionBtn("复制名字", 52, function() end):Destroy()
    local copyBtn = New("TextButton", {
        Size = UDim2.new(0.48, 0, 0, 28),
        Position = UDim2.new(0.52, 0, 0, 52),
        BackgroundColor3 = T.input,
        Text = "复制名字",
        TextColor3 = T.tx,
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        AutoButtonColor = false,
        Parent = rightBox,
    })
    Corner(7).Parent = copyBtn
    Stroke(T.acc, 1, 0.2).Parent = copyBtn
    bind(copyBtn.MouseButton1Click, function()
        if State.radarSelected and setclipboard then
            pcall(function() setclipboard(State.radarSelected.Name) end)
            Notify("复制", "已复制 @" .. State.radarSelected.Name, 1.3, T.gr)
        else
            Notify("复制", "未选择玩家", 1.3, T.orange)
        end
    end)

    local lockBtn = actionBtn("锁定选择: " .. (State.radarLock and "开" or "关"), 116, function()
        State.radarLock = not State.radarLock
        lockBtn.Text = "锁定选择: " .. (State.radarLock and "开" or "关")
        lockBtn.BackgroundColor3 = State.radarLock and T.pu or T.input
        Notify("雷达锁定", State.radarLock and "已锁定选择" or "已解锁", 1.2, T.pu)
    end)

    AddInput(page, "搜索玩家名称", "输入名字过滤...", State.radarSearch, function(txt)
        State.radarSearch = txt
        Radar.lastListBuild = 0
        updateRadar()
    end)
    AddDropdown(page, "排序方式", { "距离", "名称" }, State.radarSort, function(opt)
        State.radarSort = opt
        Radar.lastListBuild = 0
        updateRadar()
    end)

    AddSection(page, "附近玩家列表 · 实时距离/血量")
    local listHolder = New("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Parent = page,
    })
    New("UIListLayout", {
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = listHolder,
    })
    Radar.listHolder = listHolder

    task.spawn(function()
        local acc = 0
        while AT_ALIVE do
            local dt = RS.Heartbeat:Wait()
            acc = acc + dt
            if Radar.sweep then
                Radar.scanAngle = (Radar.scanAngle + dt * 150) % 360
                Radar.sweep.Rotation = Radar.scanAngle
            end
            if Window.Visible and acc >= 1 / math.max(Perf.RadarHz, 1) then
                acc = 0
                safeCall("RadarUpdate", updateRadar)
            end
        end
    end)
end

--====================================================================
-- [17] 全局特效引擎（窗口内裁剪）
--====================================================================
local FXLayer = New("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    ClipsDescendants = true,
    ZIndex = 20,
    Parent = Window,
})
local FXNodes = {}
local FXToken = 0

local function clearFX()
    FXToken = FXToken + 1
    for i = #FXNodes, 1, -1 do
        safeDestroy(FXNodes[i])
        FXNodes[i] = nil
    end
end

local function setFX(name)
    State.fx = name or "off"
    clearFX()
    if State.fx == "off" then return end
    local token = FXToken
    local maxN = Perf.lowPower and 10 or Perf.FXMax
    local layer = New("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        ZIndex = 21,
        Parent = FXLayer,
    })
    table.insert(FXNodes, layer)

    local function spawnParticle(make, update)
        for i = 1, maxN do
            local obj, state = make(i)
            if obj then
                obj.ZIndex = 22
                obj.Parent = layer
                table.insert(FXNodes, obj)
                task.spawn(function()
                    while obj.Parent and AT_ALIVE and token == FXToken do
                        local dt = RS.RenderStepped:Wait()
                        update(obj, state, dt, i)
                    end
                end)
            end
        end
    end

    if State.fx == "星尘极光" then
        spawnParticle(function(i)
            local f = New("Frame", {
                Size = UDim2.fromOffset(3, 3),
                BackgroundColor3 = (i % 2 == 0) and T.cy or T.pu,
                BackgroundTransparency = 0.2,
                Position = UDim2.new(math.random(), 0, math.random(), 0),
                BorderSizePixel = 0,
            })
            Corner(2).Parent = f
            return f, { vy = -0.01 - math.random() * 0.02, phase = math.random() * 6 }
        end, function(o, st, dt)
            st.phase = st.phase + dt * 2
            o.Position = UDim2.new(
                o.Position.X.Scale + math.sin(st.phase) * 0.001,
                0,
                o.Position.Y.Scale + st.vy * dt,
                0
            )
            o.BackgroundTransparency = 0.2 + 0.5 * math.abs(math.sin(st.phase * 2))
            if o.Position.Y.Scale < -0.03 then
                o.Position = UDim2.new(math.random(), 0, 1.03, 0)
            end
        end)
    elseif State.fx == "细雨" then
        spawnParticle(function(i)
            local f = New("Frame", {
                Size = UDim2.fromOffset(2, 14),
                BackgroundColor3 = T.lt,
                BackgroundTransparency = 0.35,
                Position = UDim2.new(math.random(), 0, math.random(), 0),
                Rotation = 18,
                BorderSizePixel = 0,
            })
            return f, { vy = 0.7 + math.random() * 0.6 }
        end, function(o, st, dt)
            o.Position = UDim2.new(o.Position.X.Scale - 0.003, 0, o.Position.Y.Scale + st.vy * dt, 0)
            if o.Position.Y.Scale > 1.04 then
                o.Position = UDim2.new(math.random(), 0, -0.05, 0)
            end
        end)
    elseif State.fx == "赛博网格" then
        for i = 1, 8 do
            local ln = New("Frame", {
                Size = UDim2.new(1, 0, 0, 1),
                Position = UDim2.new(0, 0, i / 9, 0),
                BackgroundColor3 = T.cy,
                BackgroundTransparency = 0.82,
                BorderSizePixel = 0,
                ZIndex = 22,
                Parent = layer,
            })
            table.insert(FXNodes, ln)
        end
        for j = 1, 10 do
            local ln = New("Frame", {
                Size = UDim2.new(0, 1, 1, 0),
                Position = UDim2.new(j / 11, 0, 0, 0),
                BackgroundColor3 = T.acc,
                BackgroundTransparency = 0.82,
                BorderSizePixel = 0,
                ZIndex = 22,
                Parent = layer,
            })
            table.insert(FXNodes, ln)
        end
    elseif State.fx == "萤火虫" then
        spawnParticle(function(i)
            local f = New("Frame", {
                Size = UDim2.fromOffset(5, 5),
                BackgroundColor3 = T.green or T.gr,
                BackgroundTransparency = 0.1,
                Position = UDim2.new(math.random(), 0, math.random(), 0),
                BorderSizePixel = 0,
            })
            Corner(3).Parent = f
            return f, { ph = math.random() * 6 }
        end, function(o, st, dt)
            st.ph = st.ph + dt * 1.8
            o.Position = UDim2.new(
                math.clamp(o.Position.X.Scale + math.cos(st.ph) * 0.003, 0, 0.98),
                0,
                math.clamp(o.Position.Y.Scale + math.sin(st.ph * 1.3) * 0.003, 0, 0.98),
                0
            )
            o.BackgroundTransparency = 0.1 + 0.5 * math.abs(math.sin(st.ph * 2))
        end)
    elseif State.fx == "花瓣" then
        spawnParticle(function(i)
            local f = New("Frame", {
                Size = UDim2.fromOffset(8, 5),
                BackgroundColor3 = T.pk,
                BackgroundTransparency = 0.25,
                Position = UDim2.new(math.random(), 0, math.random(), 0),
                Rotation = math.random(0, 360),
                BorderSizePixel = 0,
            })
            Corner(4).Parent = f
            return f, { ph = math.random() * 6, vy = 0.25 + math.random() * 0.2 }
        end, function(o, st, dt)
            st.ph = st.ph + dt * 2
            o.Position = UDim2.new(o.Position.X.Scale + math.sin(st.ph) * 0.003, 0, o.Position.Y.Scale + st.vy * dt, 0)
            o.Rotation = o.Rotation + dt * 70
            if o.Position.Y.Scale > 1.04 then
                o.Position = UDim2.new(math.random(), 0, -0.05, 0)
            end
        end)
    end
end

--====================================================================
-- [18] 子 UI 设置面板（主题/特效/雷达/配置）
--====================================================================
local SubPanel = nil

local function BuildSubPanel()
    local header = New("Frame", {
        Size = UDim2.new(1, 0, 0, 48),
        BackgroundTransparency = 1,
        Parent = SubView,
    })
    local backBtn = New("TextButton", {
        Size = UDim2.fromOffset(32, 32),
        Position = UDim2.new(0, 10, 0.5, -16),
        BackgroundColor3 = T.panel,
        Text = "<",
        TextColor3 = T.tx,
        Font = Enum.Font.GothamBold,
        TextSize = 15,
        AutoButtonColor = false,
        Parent = header,
    })
    Corner(8).Parent = backBtn
    Stroke(T.stroke, 1, 0.2).Parent = backBtn
    New("TextLabel", {
        Size = UDim2.new(1, -64, 1, 0),
        Position = UDim2.new(0, 52, 0, 0),
        BackgroundTransparency = 1,
        Text = "设置与个性化 · AT v6",
        TextColor3 = T.tx,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = header,
    })

    local tabBar = New("Frame", {
        Size = UDim2.new(1, -20, 0, 34),
        Position = UDim2.new(0, 10, 0, 50),
        BackgroundTransparency = 1,
        Parent = SubView,
    })
    New("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 6),
        Parent = tabBar,
    })

    local contentHolder = New("Frame", {
        Size = UDim2.new(1, -20, 1, -94),
        Position = UDim2.new(0, 10, 0, 88),
        BackgroundTransparency = 1,
        Parent = SubView,
    })

    local tabs = {}
    local pages = {}

    local function addSub(name, buildFn)
        local b = New("TextButton", {
            Size = UDim2.fromOffset(88, 30),
            BackgroundColor3 = T.input,
            Text = name,
            TextColor3 = T.tx,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            AutoButtonColor = false,
            Parent = tabBar,
        })
        Corner(7).Parent = b
        Stroke(T.stroke, 1, 0.2).Parent = b
        local pg = New("ScrollingFrame", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = T.stroke,
            CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible = false,
            Parent = contentHolder,
        })
        New("UIListLayout", {
            Padding = UDim.new(0, 8),
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = pg,
        })
        Pad(4).Parent = pg
        safeCall("BuildSub_" .. name, buildFn, pg)
        tabs[name] = b
        pages[name] = pg
        bind(b.MouseButton1Click, function()
            for n, p in pairs(pages) do
                local act = (n == name)
                p.Visible = act
                tabs[n].BackgroundColor3 = act and T.acc or T.input
            end
        end)
    end

    -- 界面与主题
    addSub("界面外观", function(pg)
        AddSection(pg, "主题与布局")
        AddDropdown(pg, "主题配色", (function()
            local out = {}
            for _, th in ipairs(Themes) do table.insert(out, th.name) end
            return out
        end)(), Themes[ThemeIdx].name, function(opt)
            for i, th in ipairs(Themes) do
                if th.name == opt then
                    loadTheme(i)
                    State.themeIdx = i
                    Notify("主题", "已切换: " .. opt, 1.5, T.acc)
                    break
                end
            end
        end)
        AddToggle(pg, "紧凑侧栏模式", State.compactSide, function(st)
            State.compactSide = st
            Notify("布局", "紧凑侧栏需重载脚本完全生效（或重新打开）", 2, T.orange)
        end)
        AddSlider(pg, "特效动画速度 (%)", 20, 250, 100, function(v)
            State.animSpeed = v / 100
        end)
        AddToggle(pg, "低功耗模式（减少特效粒子）", State.lowPower, function(st)
            State.lowPower = st
            Perf.FXMax = st and 12 or 28
            Notify("性能", st and "已开启低功耗" or "已关闭低功耗", 1.4, T.pu)
        end)
        AddSlider(pg, "雷达刷新频率 (Hz)", 2, 20, Perf.RadarHz, function(v)
            Perf.RadarHz = v
        end)
        AddButton(pg, "窗口居中并适配屏幕", function()
            local vp = getViewport()
            local w = math.clamp(math.floor(vp.X * 0.94), 280, 1140)
            local h = math.clamp(math.floor(vp.Y * 0.88), 200, 660)
            Window.Size = UDim2.fromOffset(math.min(w, vp.X - 6), math.min(h, vp.Y - 6))
            clampWindow()
            local aw, ah = Window.AbsoluteSize.X, Window.AbsoluteSize.Y
            Window.Position = UDim2.fromOffset(math.max(0, math.floor((vp.X - aw) / 2)), math.max(0, math.floor((vp.Y - ah) / 2)))
        end)
    end)

    -- 特效中心
    addSub("特效中心", function(pg)
        AddSection(pg, "窗口内视觉特效（真实实时粒子）")
        local fxNames = { "off", "星尘极光", "细雨", "赛博网格", "萤火虫", "花瓣" }
        for _, nm in ipairs(fxNames) do
            local row = AddCard(pg, 42)
            Pad(0, 0, 0, 12, 12).Parent = row
            local lbl = New("TextLabel", {
                Size = UDim2.new(1, -80, 1, 0),
                BackgroundTransparency = 1,
                Text = (nm == "off") and "关闭特效" or nm,
                TextColor3 = T.tx,
                Font = Enum.Font.GothamBold,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                Parent = row,
            })
            local b = New("TextButton", {
                Size = UDim2.fromOffset(62, 26),
                Position = UDim2.new(1, -66, 0.5, -13),
                BackgroundColor3 = (State.fx == nm) and T.acc or T.input,
                Text = (State.fx == nm) and "已启用" or "启用",
                TextColor3 = T.tx,
                Font = Enum.Font.GothamBold,
                TextSize = 9,
                AutoButtonColor = false,
                Parent = row,
            })
            Corner(6).Parent = b
            bind(b.MouseButton1Click, function()
                setFX(nm)
                Notify("特效", (nm == "off") and "已关闭特效" or ("已启用: " .. nm), 1.4, T.cy)
            end)
        end
    end)

    -- 雷达与 ESP
    addSub("雷达ESP", function(pg)
        AddSection(pg, "ESP 与显示设置")
        AddToggle(pg, "开启 ESP 高亮（所选玩家）", State.radarESP, function(st)
            State.radarESP = st
            applyESP()
        end)
        AddToggle(pg, "锁定当前选择", State.radarLock, function(st)
            State.radarLock = st
        end)
        AddSlider(pg, "雷达最大范围", 100, 2000, State.radarRange, function(v)
            State.radarRange = v
        end)
        AddButton(pg, "清除 ESP 标记", function()
            State.radarESP = false
            clearESP()
            Notify("ESP", "已清除所有标记", 1.3, T.rd)
        end)
    end)

    -- 配置与关于
    addSub("配置信息", function(pg)
        AddSection(pg, "运行状态")
        local info = AddCard(pg, 120)
        Pad(10).Parent = info
        New("TextLabel", {
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundTransparency = 1,
            Text = "AT 引擎版本: " .. VERSION .. "\n"
                .. "执行器: " .. tostring(identifyexecutor and identifyexecutor() or "未知") .. "\n"
                .. "音乐状态: " .. (Music.playing and "播放中" or "未播放") .. "\n"
                .. "视频模式: " .. (Video.frame and "VideoFrame 可用" or "仅帧序列") .. "\n"
                .. "错误日志条数: " .. #ErrorLog,
            TextColor3 = T.dim,
            Font = Enum.Font.Code,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
            Parent = info,
        })
        AddButton(pg, "复制错误日志（反馈用）", function()
            local txt = ""
            for i, e in ipairs(ErrorLog) do
                txt = txt .. "[" .. i .. "][" .. e.tag .. "] " .. e.msg .. "\n"
            end
            if txt == "" then txt = "无错误日志" end
            if setclipboard then pcall(setclipboard, txt) end
            Notify("诊断", "错误日志已复制", 1.5, T.gr)
        end)
    end)

    return {
        Open = function()
            local first = tabs["界面外观"]
            if first then
                -- 默认选中第一个
                for n, p in pairs(pages) do
                    local act = (n == "界面外观")
                    p.Visible = act
                    tabs[n].BackgroundColor3 = act and T.acc or T.input
                end
            end
        end,
    }
end

SubPanel = safeCall("BuildSubPanel", BuildSubPanel) and SubPanel or (function()
    local ok, res = xpcall(BuildSubPanel, function(e)
        logErr("SubPanel", tostring(e) .. "\n" .. debug.traceback())
        return e
    end)
    return ok and res or { Open = function() end }
end)()

--====================================================================
-- [19] 注册主标签页
--====================================================================
AddMainTab("音乐大厅", 1, "music", BuildMusicPage)
AddMainTab("3D 展示", 2, "3d", Build3DPage)
AddMainTab("视频测试", 3, "video", BuildVideoPage)
AddMainTab("音频实验室", 4, "audio", BuildAudioPage)
AddMainTab("爸爸的雷达", 5, "radar", BuildRadarPage)

--====================================================================
-- [20] 窗口拖动 / 滑块拖动 / Dock 浮球
--====================================================================
local DragState = { active = false, startX = 0, startY = 0, winX = 0, winY = 0 }

local function startWindowDrag(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        DragState.active = true
        DragState.startX = inp.Position.X
        DragState.startY = inp.Position.Y
        DragState.winX = Window.Position.X.Offset
        DragState.winY = Window.Position.Y.Offset
    end
end
bind(DragArea.InputBegan, startWindowDrag)
bind(Profile.InputBegan, startWindowDrag)

bind(UIS.InputChanged, function(inp)
    local it = inp.UserInputType
    if it ~= Enum.UserInputType.MouseMovement and it ~= Enum.UserInputType.Touch then
        return
    end
    if DragState.active then
        local dx = inp.Position.X - DragState.startX
        local dy = inp.Position.Y - DragState.startY
        Window.Position = UDim2.fromOffset(DragState.winX + dx, DragState.winY + dy)
        clampWindow()
    end
    if ActiveSlider and ActiveSlider.track and ActiveSlider.track.Parent then
        local tr = ActiveSlider.track
        local r = math.clamp((inp.Position.X - tr.AbsolutePosition.X) / math.max(tr.AbsoluteSize.X, 1), 0, 1)
        ActiveSlider.Apply(r)
    end
    if DockDrag and DockDrag.active then
        local dx = inp.Position.X - DockDrag.startX
        local dy = inp.Position.Y - DockDrag.startY
        Dock.Position = UDim2.fromOffset(DockDrag.x + dx, DockDrag.y + dy)
        clampDock()
    end
end)

bind(UIS.InputEnded, function(inp)
    local it = inp.UserInputType
    if it == Enum.UserInputType.MouseButton1 or it == Enum.UserInputType.Touch then
        DragState.active = false
        ActiveSlider = nil
        if DockDrag then DockDrag.active = false end
    end
end)

-- 缩小浮球
local Dock = MakePanel(Root, 16, T.panel, T.bg2, T.acc)
Dock.Name = "AT_Dock"
Dock.Size = UDim2.fromOffset(54, 54)
Dock.AnchorPoint = Vector2.new(0, 0)
Dock.Position = UDim2.new(1, -64, 0, 16)
Dock.Visible = false
local dockIcon = VectorIcon(Dock, "shield", 26, T.acc, T.cy)
dockIcon.Position = UDim2.fromScale(0.5, 0.4)
dockIcon.AnchorPoint = Vector2.new(0.5, 0.5)
New("TextLabel", {
    Size = UDim2.new(1, 0, 0, 12),
    Position = UDim2.new(0, 0, 1, -14),
    BackgroundTransparency = 1,
    Text = "AT",
    TextColor3 = T.lt or T.dim,
    Font = Enum.Font.GothamBold,
    TextSize = 8,
    TextXAlignment = Enum.TextXAlignment.Center,
    Parent = Dock,
})

local DockDrag = { active = false, startX = 0, startY = 0, x = 0, y = 0, moved = false }

local function clampDock()
    local vp = getViewport()
    local w = Dock.AbsoluteSize.X
    local h = Dock.AbsoluteSize.Y
    if w <= 0 then w, h = 54, 54 end
    local px = Dock.Position.X.Offset
    local py = Dock.Position.Y.Offset
    Dock.Position = UDim2.fromOffset(
        math.clamp(px, 4, math.max(4, vp.X - w - 4)),
        math.clamp(py, 4, math.max(4, vp.Y - h - 4))
    )
end
clampDock()

bind(Dock.InputBegan, function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        DockDrag.active = true
        DockDrag.moved = false
        DockDrag.startX = inp.Position.X
        DockDrag.startY = inp.Position.Y
        DockDrag.x = Dock.Position.X.Offset
        DockDrag.y = Dock.Position.Y.Offset
    end
end)
bind(Dock.InputEnded, function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        if not DockDrag.moved or math.abs(inp.Position.X - DockDrag.startX) + math.abs(inp.Position.Y - DockDrag.startY) < 10 then
            Dock.Visible = false
            Window.Visible = true
        end
        DockDrag.active = false
    end
end)

bind(BottomUser.MouseButton1Click, function()
    SubView.Visible = true
    MainView.Visible = false
    if SubPanel and SubPanel.Open then SubPanel.Open() end
end)

--====================================================================
-- [21] 状态栏 / FPS / 视口变化
--====================================================================
local StatsBar = New("TextLabel", {
    Size = UDim2.new(0, 260, 0, 16),
    Position = UDim2.new(0, 10, 1, -18),
    BackgroundTransparency = 1,
    Text = "FPS: 60 | Ping: 0ms",
    TextColor3 = T.mute,
    Font = Enum.Font.GothamMedium,
    TextSize = 8,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 30,
    Parent = MainContent,
})

task.spawn(function()
    local frames = 0
    local last = os.clock()
    while AT_ALIVE do
        RS.Heartbeat:Wait()
        frames = frames + 1
        local now = os.clock()
        if now - last >= 1 then
            local fps = math.floor(frames / math.max(now - last, 0.001))
            frames = 0
            last = now
            local ping = 0
            pcall(function()
                ping = math.floor((LP:GetNetworkPing() or 0) * 1000)
            end)
            if Perf.ShowStats then
                StatsBar.Text = string.format("FPS: %d | Ping: %dms | 错误保护: %d | 特效: %s", fps, ping, #ErrorLog, State.fx)
            end
        end
    end
end)

local function onViewportChanged()
    Vp = getViewport()
    adaptLayout()
end
local camConn
local function bindCamera()
    local cam = WS.CurrentCamera
    if cam then
        if camConn then pcall(function() camConn:Disconnect() end) end
        camConn = bind(cam:GetPropertyChangedSignal("ViewportSize"), onViewportChanged)
    end
end
bindCamera()
bind(WS:GetPropertyChangedSignal("CurrentCamera"), bindCamera)
task.wait(0.1)
bindCamera()
adaptLayout()

--====================================================================
-- [22] 启动初始化与 API
--====================================================================
SelectPage("音乐大厅")
setFX("off")

local API = { Version = VERSION }

function API.Destroy()
    if not AT_ALIVE then return end
    AT_ALIVE = false
    safeCall("Destroy", function()
        disconnectAll()
        clearFX()
        clearESP()
        Music.Stop(true)
        stopLabSound()
        if View3D.vp then View3D.vp:Destroy() end
        safeDestroy(Gui)
    end)
    if getgenv then getgenv()[GUARD_KEY] = nil end
end

function API.GetErrors() return ErrorLog end
function API.Minimize() Window.Visible = false; Dock.Visible = true end
function API.Restore() Window.Visible = true; Dock.Visible = false end

if getgenv then getgenv()[GUARD_KEY] = API end

Notify("AT 引擎 v6.0 EPIC", "真音乐 / 真视频 / 3D / 音频实验室 / 雷达 已就绪", 4, T.acc)

return API