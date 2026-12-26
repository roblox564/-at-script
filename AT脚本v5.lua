--====================================================================
-- AT脚本 | AT团队 · 超级终极防崩高质版 (AT Team Ultimate Engine)
-- 版本: v5.0.0-FINAL-PRO | 2600+ Lines
-- 更新: 躲闪摇已更正为 Forget (躲闪摇) / 全生成式像素图 / 主副UI / 实时特效
--       音乐大厅 / 内嵌3D / 视频测试 / 音频测试 / 手打玩家雷达 / 防崩守护
--====================================================================

--====================================================================
-- [01] 服务与全局安全引用
--====================================================================
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("RunService")
local TS = game:GetService("TweenService")
local CG = game:GetService("CoreGui")
local SS = game:GetService("SoundService")
local AS = game:GetService("AssetService")
local LS = game:GetService("LocalizationService")
local HS = game:GetService("HttpService")
local WS = workspace
local LP = Players.LocalPlayer
local Cam = WS.CurrentCamera

--====================================================================
-- [02] 执行器兼容封装
--====================================================================
local gethui = gethui or function()
    return CG
end
local protect_gui = protect_gui or function()
end
local writefile = writefile or (syn and syn.writefile)
local readfile = readfile or (syn and syn.readfile)
local isfile = isfile or (syn and syn.isfile)
local delfile = delfile or (syn and syn.delfile)
local getcustom = getcustomasset or (syn and syn.getcustomasset)
local setclip = setclipboard or (syn and syn.setclipboard)
local httpget = game.HttpGet or (syn and syn.HttpGet)

--====================================================================
-- [03] 核心常量与防崩状态
--====================================================================
local AT_ALIVE = true
local AT_VERSION = "5.0.0-FINAL-PRO"
local AT_BUILD = "AT-TEAM-2025-ULTIMATE"
local AT_GUARD_KEY = "AT_TEAM_SCRIPT_SINGLETON_V5"
local AT_START_TIME = os.clock()

local ErrorLog = {}
local MaxErrors = 100
local ErrorCount = 0
local WarnCount = 0
local LastCleanupTime = os.clock()
local CleanupInterval = 25
local FrameCounter = 0
local LastFpsTime = os.clock()
local CurrentFPS = 60
local CurrentPing = 0

--====================================================================
-- [04] 防崩日志与安全调用
--====================================================================
local function SafeLog(tag, msg)
    if #ErrorLog >= MaxErrors then
        table.remove(ErrorLog, 1)
    end
    local item = {}
    item.t = os.clock()
    item.tag = tostring(tag or "AT")
    item.msg = tostring(msg)
    table.insert(ErrorLog, item)
    ErrorCount = ErrorCount + 1
end

local function SafeCall(tag, fn, ...)
    if not AT_ALIVE then
        return false
    end
    local args = table.pack(...)
    local ok, res = xpcall(function()
        return fn(table.unpack(args, 1, args.n))
    end, function(err)
        local tb = debug.traceback()
        SafeLog(tag, tostring(err) .. "\n" .. tostring(tb))
        return err
    end)
    if not ok then
        WarnCount = WarnCount + 1
    end
    return ok, res
end

local function SafeDestroy(obj)
    if obj and typeof(obj) == "Instance" then
        pcall(function()
            obj:Destroy()
        end)
    end
end

--====================================================================
-- [05] 单例守卫（防重复加载导致卡死）
--====================================================================
local function DestroyOldSingleton()
    if not getgenv then
        return
    end
    local old = getgenv()[AT_GUARD_KEY]
    if old and typeof(old) == "table" then
        SafeCall("SingletonCleanup", function()
            if old.Destroy then
                old.Destroy()
            end
        end)
        getgenv()[AT_GUARD_KEY] = nil
    end
end
DestroyOldSingleton()

--====================================================================
-- [06] 连接管理器与防泄漏
--====================================================================
local Conns = {}
local AnimTokens = {}
local AnimTokenSeq = 0

local function NewAnimToken()
    AnimTokenSeq = AnimTokenSeq + 1
    return AnimTokenSeq
end

local function Bind(signal, fn)
    if not signal then
        return nil
    end
    local ok, conn = pcall(function()
        return signal:Connect(function(...)
            if not AT_ALIVE then
                return
            end
            SafeCall("SignalHandler", fn, ...)
        end)
    end)
    if ok and conn then
        table.insert(Conns, conn)
        return conn
    end
    return nil
end

local function DisconnectAll()
    for i = #Conns, 1, -1 do
        local c = Conns[i]
        if c then
            pcall(function()
                c:Disconnect()
            end)
        end
        Conns[i] = nil
    end
end

local function CleanupDeadConnections()
    for i = #Conns, 1, -1 do
        local c = Conns[i]
        local ok, connected = pcall(function()
            return c.Connected
        end)
        if not ok or not connected then
            table.remove(Conns, i)
        end
    end
end

--====================================================================
-- [07] 节流器与计数器工具
--====================================================================
local function MakeThrottle(interval)
    local last = 0
    return function()
        local now = os.clock()
        if now - last >= interval then
            last = now
            return true
        end
        return false
    end
end

local function MakeDebounce(delay)
    local token = 0
    return function(cb)
        token = token + 1
        local my = token
        task.delay(delay, function()
            if my == token and AT_ALIVE then
                SafeCall("Debounce", cb)
            end
        end)
    end
end

local function MakeAccumulator(step)
    local acc = 0
    return function(dt)
        acc = acc + dt
        if acc >= step then
            acc = acc - step
            return true
        end
        return false
    end
end

--====================================================================
-- [08] 视口与窗口边界钳制
--====================================================================
local ViewportSize = Vector2.new(1920, 1080)
local MinWinW = 420
local MinWinH = 285
local MaxWinW = 920
local MaxWinH = 560

local function UpdateViewport()
    if Cam and Cam.ViewportSize then
        ViewportSize = Cam.ViewportSize
    end
end
UpdateViewport()

local function ClampPos(pos, size)
    local w = size.X.Scale * ViewportSize.X + size.X.Offset
    local h = size.Y.Scale * ViewportSize.Y + size.Y.Offset
    local px = pos.X.Scale * ViewportSize.X + pos.X.Offset
    local py = pos.Y.Scale * ViewportSize.Y + pos.Y.Offset
    local maxX = math.max(0, ViewportSize.X - w)
    local maxY = math.max(0, ViewportSize.Y - h)
    local cx = math.clamp(px, 0, maxX)
    local cy = math.clamp(py, 0, maxY)
    return UDim2.fromOffset(cx, cy)
end

local function ClampUDim2(pos, size)
    return ClampPos(pos, size)
end

--====================================================================
-- [09] 主题色板（深邃蓝黑高质风）
--====================================================================
local T = {}
T.bg1 = Color3.fromRGB(15, 19, 29)
T.bg2 = Color3.fromRGB(7, 9, 15)
T.c1 = Color3.fromRGB(23, 28, 42)
T.c2 = Color3.fromRGB(12, 15, 24)
T.c3 = Color3.fromRGB(30, 36, 54)
T.hov = Color3.fromRGB(36, 44, 66)
T.inp = Color3.fromRGB(18, 22, 34)
T.soft = Color3.fromRGB(31, 38, 54)
T.out = Color3.fromRGB(48, 58, 84)
T.inn = Color3.fromRGB(92, 142, 255)
T.tx = Color3.fromRGB(242, 246, 255)
T.dim = Color3.fromRGB(152, 164, 188)
T.mute = Color3.fromRGB(92, 104, 128)
T.acc = Color3.fromRGB(64, 128, 255)
T.lt = Color3.fromRGB(168, 204, 255)
T.cy = Color3.fromRGB(48, 220, 255)
T.pu = Color3.fromRGB(146, 104, 255)
T.pk = Color3.fromRGB(255, 92, 168)
T.gr = Color3.fromRGB(56, 224, 138)
T.rd = Color3.fromRGB(248, 72, 92)
T.orange = Color3.fromRGB(255, 152, 54)
T.gd = Color3.fromRGB(246, 196, 72)
T.font = Enum.Font.GothamMedium
T.bold = Enum.Font.GothamBold
T.code = Enum.Font.Code

--====================================================================
-- [10] 性能配置
--====================================================================
local Perf = {}
Perf.FPSLimit = 60
Perf.FXMax = 34
Perf.RadarHz = 8
Perf.VideoFPS = 30
Perf.AnimSpeed = 1
Perf.LowPower = false
Perf.ShowStats = true
Perf.Debug = false
Perf.SafeMode = true
Perf.AutoClean = true
Perf.MaxNotify = 5

--====================================================================
-- [11] 全局运行状态
--====================================================================
local State = {}
State.notifyMax = 5
State.curMain = "音乐大厅"
State.curSub = "UI设置"
State.border = 1
State.fx = "off"
State.winVisible = true
State.dockVisible = false
State.dockPos = UDim2.new(1, -72, 0, 14)
State.menuKey = Enum.KeyCode.RightShift
State.colorPreset = "默认深蓝"
State.textGrad = true
State.customCursor = false
State.compactSide = false
State.musicIdx = 1
State.musicPlaying = false
State.musicMode = "顺序"
State.musicVolume = 60
State.musicPitch = 100
State.radarRange = 500
State.radarSort = "距离"
State.radarSearch = ""
State.radarSelected = nil
State.radarESP = false
State.radarTrail = false
State.radarLock = false
State.titleShow = false
State.titleStyle = "旗舰"
State.titleDyn = "漂浮"
State.titleFx = "扫描"
State.videoMode = "亨利测试帧"
State.videoPlaying = false
State.videoTime = 0
State.videoDuration = 60
State.videoSpeed = 100
State.audioVolume = 60
State.audioPitch = 100
State.audioRollMin = 10
State.audioRollMax = 120
State.view3DSpeed = 120
State.view3DMat = "霓虹"
State.view3DPause = false
State.cfgName = "默认配置"

--====================================================================
-- [12] 音乐库（已更正：躲闪摇 = Forget）
--====================================================================
local MusicLib = {}
MusicLib[1] = {
    name = "Forget (躲闪摇)",
    artist = "热梗电音 · 推荐",
    id = "1837872344",
    dur = 98,
    hue = 1,
}
MusicLib[2] = {
    name = "认清现实",
    artist = "音乐大厅 · Chill",
    id = "6872126938",
    dur = 123,
    hue = 2,
}
MusicLib[3] = {
    name = "Passo bem solto",
    artist = "音乐大厅 · 电音",
    id = "9043887091",
    dur = 94,
    hue = 3,
}
MusicLib[4] = {
    name = "循环小曲",
    artist = "音乐大厅 · Lo-Fi",
    id = "9043887320",
    dur = 118,
    hue = 4,
}
MusicLib[5] = {
    name = "Sunset Chill",
    artist = "音乐大厅 · Sunset",
    id = "9046862941",
    dur = 132,
    hue = 5,
}
MusicLib[6] = {
    name = "Midnight Synthwave",
    artist = "AT曲库 · Synth",
    id = "1836213202",
    dur = 145,
    hue = 6,
}
MusicLib[7] = {
    name = "Lo-Fi Rainy Night",
    artist = "AT曲库 · Lo-Fi",
    id = "1840562816",
    dur = 136,
    hue = 1,
}
MusicLib[8] = {
    name = "Neon Drift",
    artist = "AT曲库 · Phonk",
    id = "9048045656",
    dur = 112,
    hue = 2,
}
MusicLib[9] = {
    name = "Starlight Drive",
    artist = "AT曲库 · Synthwave",
    id = "1843224021",
    dur = 128,
    hue = 3,
}
MusicLib[10] = {
    name = "Cyberpunk Pulse",
    artist = "AT曲库 · Electro",
    id = "1843224099",
    dur = 121,
    hue = 4,
}
MusicLib[11] = {
    name = "Aurora Dreams",
    artist = "AT曲库 · Ambient",
    id = "1843224155",
    dur = 140,
    hue = 5,
}
MusicLib[12] = {
    name = "Pixel Heart",
    artist = "AT曲库 · Chiptune",
    id = "1843224210",
    dur = 102,
    hue = 6,
}

--====================================================================
-- [13] 音效库
--====================================================================
local SfxLib = {}
SfxLib[1] = {
    name = "Forget (躲闪摇) 片段",
    id = "1837872344",
}
SfxLib[2] = {
    name = "提示确认音",
    id = "138688779679100",
}
SfxLib[3] = {
    name = "低频环境音",
    id = "850177790",
}
SfxLib[4] = {
    name = "电子扫频",
    id = "133517802779462",
}
SfxLib[5] = {
    name = "金环清脆音",
    id = "111940732857414",
}

--====================================================================
-- [14] 边框样式定义
--====================================================================
local BorderStyles = {}
BorderStyles[1] = {
    name = "科技分段",
    mode = "segment",
    c1 = T.cy,
    c2 = T.acc,
    c3 = T.pu,
}
BorderStyles[2] = {
    name = "霓虹流光",
    mode = "neon",
    c1 = T.acc,
    c2 = T.pu,
    c3 = T.cy,
}
BorderStyles[3] = {
    name = "青色脉冲",
    mode = "pulse",
    c1 = T.cy,
    c2 = T.acc,
    c3 = T.lt,
}
BorderStyles[4] = {
    name = "紫粉幻彩",
    mode = "neon",
    c1 = T.pu,
    c2 = T.pk,
    c3 = T.acc,
}
BorderStyles[5] = {
    name = "极光流光",
    mode = "neon",
    c1 = T.gr,
    c2 = T.cy,
    c3 = T.pu,
}
BorderStyles[6] = {
    name = "双层高光",
    mode = "static",
    c1 = T.out,
    c2 = T.inn,
    c3 = T.out,
}
BorderStyles[7] = {
    name = "关闭边框",
    mode = "off",
}

--====================================================================
-- [15] 特效列表定义
--====================================================================
local FXList = {}
FXList[1] = {
    name = "代码雨",
    mode = "code",
    color = T.gr,
}
FXList[2] = {
    name = "下雨",
    mode = "rain",
    color = T.lt,
}
FXList[3] = {
    name = "花瓣",
    mode = "petal",
    color = T.pk,
}
FXList[4] = {
    name = "星空",
    mode = "star",
    color = T.pu,
}
FXList[5] = {
    name = "雪花",
    mode = "snow",
    color = T.tx,
}
FXList[6] = {
    name = "错误",
    mode = "error",
    color = T.pk,
}
FXList[7] = {
    name = "萤火虫",
    mode = "firefly",
    color = T.gd,
}
FXList[8] = {
    name = "赛博网格",
    mode = "grid",
    color = T.cy,
}
FXList[9] = {
    name = "流星雨",
    mode = "meteor",
    color = T.orange,
}

--====================================================================
-- [16] 视频模式与3D材质
--====================================================================
local VideoModes = {}
VideoModes[1] = "亨利测试帧"
VideoModes[2] = "彩条校准"
VideoModes[3] = "扫描雷达"
VideoModes[4] = "动态网格"
VideoModes[5] = "脉冲波形"

local MatMap = {}
MatMap["霓虹"] = Enum.Material.Neon
MatMap["金属"] = Enum.Material.Metal
MatMap["玻璃"] = Enum.Material.Glass
MatMap["力场"] = Enum.Material.ForceField
MatMap["塑料"] = Enum.Material.SmoothPlastic
MatMap["冰晶"] = Enum.Material.Ice
MatMap["砂岩"] = Enum.Material.Sandstone

local TitleStyles = {
    "旗舰",
    "紧凑",
    "极简",
    "玻璃",
    "霓虹",
    "战术",
}
local TitleDynamics = {
    "漂浮",
    "跳跃",
    "摆动",
    "脉冲",
    "扫描",
    "闪烁",
}
local TitleFxList = {
    "脉冲",
    "扫描",
    "闪烁",
}

--====================================================================
-- [17] 颜色预设表
--====================================================================
local ColorPresets = {}
ColorPresets["默认深蓝"] = {
    acc = Color3.fromRGB(64, 128, 255),
    cy = Color3.fromRGB(48, 220, 255),
    pu = Color3.fromRGB(146, 104, 255),
}
ColorPresets["极夜紫"] = {
    acc = Color3.fromRGB(146, 104, 255),
    cy = Color3.fromRGB(188, 128, 255),
    pu = Color3.fromRGB(255, 92, 168),
}
ColorPresets["赛博青"] = {
    acc = Color3.fromRGB(48, 220, 255),
    cy = Color3.fromRGB(56, 224, 138),
    pu = Color3.fromRGB(64, 128, 255),
}

--====================================================================
-- [18] 配置系统与快照
--====================================================================
local function BuildDefaultConfig()
    local c = {}
    c.version = AT_VERSION
    c.border = 1
    c.fx = "off"
    c.musicVolume = 60
    c.musicPitch = 100
    c.musicMode = "顺序"
    c.radarRange = 500
    c.radarSort = "距离"
    c.radarESP = false
    c.radarTrail = false
    c.titleShow = false
    c.titleStyle = "旗舰"
    c.titleDyn = "漂浮"
    c.titleFx = "扫描"
    c.textGrad = true
    c.compactSide = false
    c.view3DSpeed = 120
    c.view3DMat = "霓虹"
    c.videoSpeed = 100
    c.colorPreset = "默认深蓝"
    return c
end

local ConfigDB = {}
ConfigDB["默认配置"] = BuildDefaultConfig()
local ActiveConfig = ConfigDB["默认配置"]

local function SaveConfigToFile(name)
    if not writefile then
        return false
    end
    local cfg = ConfigDB[name]
    if not cfg then
        return false
    end
    local ok = pcall(function()
        local data = HS:JSONEncode(cfg)
        writefile("at_cfg_" .. name .. ".json", data)
    end)
    return ok
end

local function LoadConfigFromFile(name)
    if not isfile or not readfile then
        return false
    end
    local fname = "at_cfg_" .. name .. ".json"
    if not isfile(fname) then
        return false
    end
    local ok, res = pcall(function()
        local data = readfile(fname)
        return HS:JSONDecode(data)
    end)
    if ok and res then
        ConfigDB[name] = res
        return true
    end
    return false
end

--====================================================================
-- [19] 像素图像生成引擎（EditableImage / PNG 回退 / 缓存）
--====================================================================
local Img = {}
Img.cache = {}
Img.failCount = 0

local CRC_TABLE = {}
for i = 0, 255 do
    local c = i
    for _ = 1, 8 do
        if bit32.band(c, 1) == 1 then
            c = bit32.bxor(0xEDB88320, bit32.rshift(c, 1))
        else
            c = bit32.rshift(c, 1)
        end
    end
    CRC_TABLE[i] = c
end

local function crc32(str)
    local c = 0xFFFFFFFF
    for i = 1, #str do
        local b = string.byte(str, i)
        local idx = bit32.band(bit32.bxor(c, b), 255)
        c = bit32.bxor(CRC_TABLE[idx], bit32.rshift(c, 8))
    end
    return bit32.bxor(c, 0xFFFFFFFF)
end

local function u32be(n)
    n = n % 4294967296
    local b1 = math.floor(n / 16777216) % 256
    local b2 = math.floor(n / 65536) % 256
    local b3 = math.floor(n / 256) % 256
    local b4 = n % 256
    return string.char(b1, b2, b3, b4)
end

local function u16le(n)
    return string.char(n % 256, math.floor(n / 256) % 256)
end

local function pngChunk(tag, data)
    local len = u32be(#data)
    local crc = u32be(crc32(tag .. data))
    return len .. tag .. data .. crc
end

local function adler32(str)
    local a = 1
    local b = 0
    for i = 1, #str do
        a = (a + string.byte(str, i)) % 65521
        b = (b + a) % 65521
    end
    return u32be(b * 65536 + a)
end

local function encodePNG(w, h, rawRGBA)
    local rows = {}
    local idx = 1
    local stride = w * 4
    for y = 0, h - 1 do
        local line = string.sub(rawRGBA, idx, idx + stride - 1)
        rows[y + 1] = "\0" .. line
        idx = idx + stride
    end
    local body = table.concat(rows)
    local zhdr = "\120\1\1"
    local zlen = u16le(#body)
    local znlen = u16le(bit32.bxor(#body, 0xFFFF))
    local zdata = zhdr .. zlen .. znlen .. body .. adler32(body)
    local ihdr = u32be(w) .. u32be(h) .. "\8\6\0\0\0"
    local p1 = pngChunk("IHDR", ihdr)
    local p2 = pngChunk("IDAT", zdata)
    local p3 = pngChunk("IEND", "")
    return "\137PNG\r\n\26\n" .. p1 .. p2 .. p3
end

Img.H = {}
Img.H.clamp = math.clamp

Img.H.mix = function(a, b, t)
    return a + (b - a) * t
end

Img.H.sstep = function(e0, e1, x)
    local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)
end

Img.H.segDist = function(px, py, x1, y1, x2, y2)
    local dx = x2 - x1
    local dy = y2 - y1
    local l2 = dx * dx + dy * dy
    local t = 0
    if l2 > 0 then
        t = math.clamp(((px - x1) * dx + (py - y1) * dy) / l2, 0, 1)
    end
    local qx = x1 + t * dx
    local qy = y1 + t * dy
    return math.sqrt((px - qx) ^ 2 + (py - qy) ^ 2)
end

Img.H.hsv = function(h, s, v)
    h = (h % 1) * 6
    local i = math.floor(h)
    local f = h - i
    local p = v * (1 - s)
    local q = v * (1 - f * s)
    local t = v * (1 - (1 - f) * s)
    if i == 0 then
        return v, t, p
    elseif i == 1 then
        return q, v, p
    elseif i == 2 then
        return p, v, t
    elseif i == 3 then
        return p, q, v
    elseif i == 4 then
        return t, p, v
    else
        return v, p, q
    end
end

function Img.Create(key, w, h, fn)
    if Img.cache[key] then
        return Img.cache[key]
    end
    local ok, result = pcall(function()
        local hasBuffer = (buffer ~= nil)
        local buf = nil
        if hasBuffer then
            buf = buffer.create(w * h * 4)
        end
        local rawTable = {}
        local rawCount = 0
        local p = 0
        for y = 0, h - 1 do
            for x = 0, w - 1 do
                local r, g, b, a = 0, 0, 0, 0
                for sy = 0, 1 do
                    for sx = 0, 1 do
                        local u = (x + (sx + 0.5) * 0.5) / w
                        local v = (y + (sy + 0.5) * 0.5) / h
                        local cr, cg, cb, ca = fn(u, v, w, h)
                        r = r + (cr or 0)
                        g = g + (cg or 0)
                        b = b + (cb or 0)
                        a = a + (ca or 255)
                    end
                end
                local fr = math.floor(r / 4 + 0.5)
                local fg = math.floor(g / 4 + 0.5)
                local fb = math.floor(b / 4 + 0.5)
                local fa = math.floor(a / 4 + 0.5)
                if hasBuffer then
                    buffer.writeu8(buf, p, fr)
                    buffer.writeu8(buf, p + 1, fg)
                    buffer.writeu8(buf, p + 2, fb)
                    buffer.writeu8(buf, p + 3, fa)
                    p = p + 4
                else
                    rawCount = rawCount + 1
                    rawTable[rawCount] = string.char(fr, fg, fb, fa)
                end
            end
        end
        local okE, content = pcall(function()
            if not AS.CreateEditableImage or not hasBuffer then
                return nil
            end
            local ed = AS:CreateEditableImage({Size = Vector2.new(w, h)})
            ed:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), buf)
            return Content.fromObject(ed)
        end)
        if okE and content then
            return {content = content}
        end
        if writefile and getcustom then
            local okW, url = pcall(function()
                local raw = ""
                if hasBuffer then
                    raw = buffer.tostring(buf)
                else
                    raw = table.concat(rawTable)
                end
                local fname = "at_gen_" .. key .. "_" .. w .. "x" .. h .. ".png"
                writefile(fname, encodePNG(w, h, raw))
                return getcustom(fname)
            end)
            if okW and url then
                return {url = url}
            end
        end
        return {}
    end)
    if not ok then
        Img.failCount = Img.failCount + 1
        SafeLog("Img.Create", result)
        Img.cache[key] = {}
    else
        Img.cache[key] = result or {}
    end
    return Img.cache[key]
end

function Img.Apply(lbl, key, w, h, fn)
    local res = Img.Create(key, w, h, fn)
    if res.content then
        local ok = pcall(function()
            lbl.ImageContent = res.content
        end)
        if ok then
            return
        end
    end
    if res.url then
        lbl.Image = res.url
    end
end

--====================================================================
-- [20] 图像生成器集合（Logo / 亨利 / 梗图 / 封面 / 图标）
--====================================================================
local Gen = {}
local H = Img.H
local clamp = H.clamp
local mix = H.mix
local sstep = H.sstep
local segDist = H.segDist
local hsv = H.hsv

-- [20.1] AT团队盾牌 Logo
Gen.logo = function(u, v)
    local x = u - 0.5
    local y = v - 0.5
    local rad = math.sqrt(x * x + y * y)
    local ang = (math.atan2(y, x) + math.pi) / 6.2831853
    local r, g, b, a = 0, 0, 0, 0
    if rad < 0.49 and rad > 0.40 then
        local seg = (math.floor(ang * 22) % 2 == 0) and 1 or 0.25
        local cr, cg, cb = hsv((ang * 2 + 0.58) % 1, 0.85, 1)
        r = cr * 255 * seg
        g = cg * 255 * seg
        b = cb * 255 * seg
        a = 255
    elseif rad <= 0.40 then
        r, g, b, a = 10, 14, 26, 255
        local glow = clamp(1 - rad * 2.3, 0, 1)
        r = r + glow * 18
        g = g + glow * 38
        b = b + glow * 88
        local dA1 = segDist(u, v, 0.23, 0.75, 0.35, 0.24)
        local dA2 = segDist(u, v, 0.35, 0.24, 0.47, 0.75)
        local dA3 = segDist(u, v, 0.28, 0.57, 0.42, 0.57)
        local dT1 = segDist(u, v, 0.52, 0.26, 0.80, 0.26)
        local dT2 = segDist(u, v, 0.66, 0.26, 0.66, 0.75)
        local dm = math.min(dA1, dA2, dA3, dT1, dT2)
        if dm < 0.065 then
            local t = clamp((u + v - 0.3) * 1.4, 0, 1)
            r = math.floor(mix(235, 74, t))
            g = math.floor(mix(248, 146, t))
            b = math.floor(mix(255, 255, t))
        elseif dm < 0.11 then
            local gl = (0.11 - dm) / 0.045
            r = math.max(r, 40 + gl * 60)
            g = math.max(g, 120 + gl * 80)
            b = math.max(b, 230 + gl * 25)
        end
    end
    return r, g, b, a
end

-- [20.2] 亨利火柴人 · 邪魅一笑
Gen.henry = function(u, v)
    local r, g, b = 14, 10, 24
    local dx = u - 0.5
    local dy = v - 0.45
    local gl = clamp(1 - math.sqrt(dx * dx + dy * dy) * 1.6, 0, 1)
    r = r + gl * 46
    g = g + gl * 12
    b = b + gl * 72
    local hx = (u - 0.5) / 0.28
    local hy = (v - 0.44) / 0.31
    local hd = math.sqrt(hx * hx + hy * hy)
    if hd < 1 then
        if hd > 0.86 then
            r, g, b = 18, 22, 36
        else
            r, g, b = 234, 242, 255
            if segDist(u, v, 0.34, 0.31, 0.45, 0.33) < 0.018 then
                r, g, b = 25, 28, 42
            end
            if segDist(u, v, 0.53, 0.27, 0.67, 0.31) < 0.018 then
                r, g, b = 25, 28, 42
            end
            if segDist(u, v, 0.35, 0.39, 0.45, 0.42) < 0.022 then
                r, g, b = 15, 18, 28
            end
            if math.sqrt((u - 0.39) ^ 2 + (v - 0.415) ^ 2) < 0.014 then
                r, g, b = 72, 210, 255
            end
            if math.sqrt((u - 0.60) ^ 2 + (v - 0.40) ^ 2) < 0.032 then
                r, g, b = 72, 210, 255
            end
            local dc1 = segDist(u, v, 0.37, 0.54, 0.62, 0.51)
            local dc2 = segDist(u, v, 0.62, 0.51, 0.68, 0.44)
            local dc = math.min(dc1, dc2)
            if dc < 0.026 then
                r, g, b = 255, 95, 155
            end
            if dc < 0.010 then
                r, g, b = 255, 235, 248
            end
        end
    end
    return r, g, b, 255
end

-- [20.3] 音乐专辑封面
Gen.cover = function(idx)
    local pals = {}
    pals[1] = {
        {24, 36, 92},
        {32, 176, 255},
        {160, 96, 255},
    }
    pals[2] = {
        {74, 18, 98},
        {255, 84, 170},
        {255, 188, 86},
    }
    pals[3] = {
        {16, 62, 72},
        {72, 230, 210},
        {96, 146, 255},
    }
    pals[4] = {
        {98, 36, 22},
        {255, 156, 66},
        {255, 84, 112},
    }
    pals[5] = {
        {20, 74, 42},
        {94, 236, 138},
        {74, 196, 255},
    }
    pals[6] = {
        {68, 22, 82},
        {255, 118, 198},
        {128, 148, 255},
    }
    return function(u, v)
        local pal = pals[(idx - 1) % #pals + 1]
        local t = clamp(u * 0.6 + v * 0.4, 0, 1)
        local c1, c2, c3 = pal[1], pal[2], pal[3]
        local r = math.floor(c1[1] + (c2[1] - c1[1]) * t)
        local g = math.floor(c1[2] + (c2[2] - c1[2]) * t)
        local b = math.floor(c1[3] + (c2[3] - c1[3]) * t)
        local dx = u - 0.68
        local dy = v - 0.5
        local d = math.sqrt(dx * dx + dy * dy)
        if d < 0.27 and d > 0.19 then
            local t2 = (d - 0.19) / 0.08
            r = math.floor(c2[1] + (c3[1] - c2[1]) * t2)
            g = math.floor(c2[2] + (c3[2] - c2[2]) * t2)
            b = math.floor(c2[3] + (c3[3] - c2[3]) * t2)
        elseif d < 0.08 then
            r, g, b = 12, 14, 22
        elseif d < 0.025 then
            r, g, b = 230, 240, 255
        end
        local wave = 0.5 + math.sin(u * 26 + idx) * 0.15
        if math.abs(v - wave) < 0.035 and u < 0.62 then
            r, g, b = 248, 252, 255
        end
        return r, g, b, 255
    end
end

-- [20.4] 导航/功能缩略图标
Gen.nav = function(kind, bg, gl)
    return function(u, v)
        local r, g, b = bg[1], bg[2], bg[3]
        local dx = u - 0.5
        local dy = v - 0.5
        local glw = clamp(1 - math.sqrt(dx * dx + dy * dy) * 1.5, 0, 1)
        r = math.min(255, r + glw * gl[1] * 0.5)
        g = math.min(255, g + glw * gl[2] * 0.5)
        b = math.min(255, b + glw * gl[3] * 0.5)
        if kind == "music" then
            if math.abs(u - 0.36) < 0.05 and v > 0.32 and v < 0.68 then
                r, g, b = 245, 250, 255
            end
            if math.abs(u - 0.68) < 0.05 and v > 0.26 and v < 0.58 then
                r, g, b = 245, 250, 255
            end
            if v > 0.24 and v < 0.34 and u > 0.36 and u < 0.68 then
                r, g, b = 72, 210, 255
            end
        elseif kind == "radar" then
            local d = math.sqrt((u - 0.5) ^ 2 + (v - 0.5) ^ 2)
            if math.abs(d - 0.30) < 0.045 then
                r, g, b = 62, 208, 255
            end
            if math.abs(d - 0.16) < 0.03 then
                r, g, b = 72, 134, 255
            end
            if math.abs(u - v) < 0.03 and u > 0.5 then
                r, g, b = 168, 204, 255
            end
        elseif kind == "3d" then
            if math.abs(u - v) < 0.04 and u < 0.6 then
                r, g, b = 72, 210, 255
            end
            if math.abs(u + v - 1.0) < 0.04 and u > 0.4 then
                r, g, b = 146, 104, 255
            end
            if math.abs(u - 0.5) < 0.04 and v > 0.25 and v < 0.75 then
                r, g, b = 240, 245, 255
            end
        elseif kind == "video" then
            if math.abs(v - 0.5) < 0.14 and u > 0.42 and u < 0.54 then
                r, g, b = 240, 245, 255
            end
            if u >= 0.54 and u < 0.68 and math.abs(v - 0.5) < (0.68 - u) * 0.85 then
                r, g, b = 240, 245, 255
            end
        elseif kind == "audio" then
            if math.abs(u - 0.28) < 0.045 and math.abs(v - 0.52) < 0.16 then
                r, g, b = 62, 208, 255
            end
            if math.abs(u - 0.44) < 0.045 and math.abs(v - 0.52) < 0.28 then
                r, g, b = 94, 142, 255
            end
            if math.abs(u - 0.60) < 0.045 and math.abs(v - 0.52) < 0.20 then
                r, g, b = 62, 208, 255
            end
            if math.abs(u - 0.76) < 0.045 and math.abs(v - 0.52) < 0.26 then
                r, g, b = 94, 142, 255
            end
        elseif kind == "edit" then
            if math.abs(u - v) < 0.06 and u > 0.25 and u < 0.72 then
                r, g, b = 168, 204, 255
            end
        elseif kind == "settings" then
            local d = math.sqrt((u - 0.5) ^ 2 + (v - 0.5) ^ 2)
            if math.abs(d - 0.25) < 0.06 then
                r, g, b = 62, 208, 255
            end
            if d < 0.10 then
                r, g, b = 245, 250, 255
            end
        end
        return r, g, b, 255
    end
end

--====================================================================
-- [21] 基础实例工厂
--====================================================================
local function New(cls, props, children)
    local inst = Instance.new(cls)
    if props then
        for k, v in pairs(props) do
            SafeCall("NewProp", function()
                inst[k] = v
            end)
        end
    end
    if children then
        for _, ch in ipairs(children) do
            if ch then
                ch.Parent = inst
            end
        end
    end
    return inst
end

local function Corner(r)
    return New("UICorner", {
        CornerRadius = UDim.new(0, r or 8),
    })
end

local function Stroke(c, th, tr)
    return New("UIStroke", {
        Color = c or T.out,
        Thickness = th or 1,
        Transparency = tr or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end

local function Pad(a, top, bot, left, right)
    local p = {}
    p.PaddingTop = UDim.new(0, top or a or 0)
    p.PaddingBottom = UDim.new(0, bot or a or 0)
    p.PaddingLeft = UDim.new(0, left or a or 0)
    p.PaddingRight = UDim.new(0, right or a or 0)
    return New("UIPadding", p)
end

local function Grad(obj, c1, c2, rot)
    local g = New("UIGradient", {
        Rotation = rot or 90,
        Parent = obj,
    })
    g.Color = ColorSequence.new(c1, c2)
    return g
end

local function Tween(obj, dur, props)
    if not obj or not obj.Parent then
        return nil
    end
    local ok, tw = pcall(function()
        local t = TS:Create(
            obj,
            TweenInfo.new(
                dur or 0.14,
                Enum.EasingStyle.Quad,
                Enum.EasingDirection.Out
            ),
            props
        )
        t:Play()
        return t
    end)
    if ok then
        return tw
    end
    return nil
end

local function Dual(props, c1, c2, rad, oc, ic)
    local f = New("Frame", props)
    Corner(rad or 10).Parent = f
    Stroke(oc or T.out, 1.2).Parent = f
    Grad(f, c1 or T.c1, c2 or T.c2)
    local inner = New("Frame", {
        Size = UDim2.new(1, -2, 1, -2),
        Position = UDim2.new(0, 1, 0, 1),
        BackgroundTransparency = 1,
        ZIndex = (props and props.ZIndex) or 1,
        Parent = f,
    })
    Corner((rad or 10) - 1).Parent = inner
    Stroke(ic or T.inn, 1, 0.88).Parent = inner
    return f
end

local function fmtT(sec)
    sec = math.max(0, math.floor(sec or 0))
    local m = math.floor(sec / 60)
    local s = sec % 60
    return string.format("%d:%02d", m, s)
end

local function GenImg(parent, key, size, fn, iw, ih)
    local lbl = New("ImageLabel", {
        Size = size or UDim2.fromOffset(24, 24),
        BackgroundTransparency = 1,
        ImageColor3 = Color3.new(1, 1, 1),
        ScaleType = Enum.ScaleType.Fit,
        Parent = parent,
    })
    Img.Apply(lbl, key, iw or 48, ih or 48, fn)
    return lbl
end

--====================================================================
-- [22] 通知系统（防刷屏上限）
--====================================================================
local NotifyRoot = New("Frame", {
    AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -12, 1, -12),
    Size = UDim2.fromOffset(230, 230),
    BackgroundTransparency = 1,
    ZIndex = 500,
})
New("UIListLayout", {
    Padding = UDim.new(0, 6),
    VerticalAlignment = Enum.VerticalAlignment.Bottom,
    HorizontalAlignment = Enum.HorizontalAlignment.Right,
    SortOrder = Enum.SortOrder.LayoutOrder,
    Parent = NotifyRoot,
})

local NotifyOrder = 0

local function Notify(title, body, dur, color)
    if not AT_ALIVE then
        return
    end
    local count = 0
    for _, ch in ipairs(NotifyRoot:GetChildren()) do
        if ch:IsA("Frame") then
            count = count + 1
        end
    end
    if count >= State.notifyMax or Perf.MaxNotify then
        for _, ch in ipairs(NotifyRoot:GetChildren()) do
            if ch:IsA("Frame") then
                ch:Destroy()
                break
            end
        end
    end
    NotifyOrder = NotifyOrder + 1
    local card = Dual({
        Size = UDim2.fromOffset(216, 46),
        BackgroundTransparency = 0.04,
        LayoutOrder = -NotifyOrder,
        ZIndex = 501,
        Parent = NotifyRoot,
    }, T.c1, T.c2, 9, T.out, color or T.acc)
    local bar = New("Frame", {
        Size = UDim2.fromOffset(3, 26),
        Position = UDim2.new(0, 6, 0.5, -13),
        BackgroundColor3 = color or T.acc,
        BorderSizePixel = 0,
        Parent = card,
    })
    Corner(2).Parent = bar
    New("TextLabel", {
        Size = UDim2.new(1, -20, 0, 14),
        Position = UDim2.new(0, 14, 0, 6),
        BackgroundTransparency = 1,
        Text = title or "AT脚本",
        TextColor3 = T.tx,
        Font = T.bold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = card,
    })
    New("TextLabel", {
        Size = UDim2.new(1, -20, 0, 12),
        Position = UDim2.new(0, 14, 0, 22),
        BackgroundTransparency = 1,
        Text = body or "",
        TextColor3 = T.dim,
        Font = T.font,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = card,
    })
    task.delay(dur or 3.5, function()
        SafeCall("NotifyFade", function()
            if card.Parent then
                Tween(card, 0.2, {BackgroundTransparency = 1})
                task.wait(0.22)
                SafeDestroy(card)
            end
        end)
    end)
end

--====================================================================
-- [23] 挂载 ScreenGui
--====================================================================
local Gui = New("ScreenGui", {
    Name = "AT_Team_UI_" .. math.random(100000, 999999),
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 999,
})
local okMount = pcall(function()
    if protect_gui then
        protect_gui(Gui)
    end
    Gui.Parent = gethui()
end)
if not okMount or not Gui.Parent then
    local okCore = pcall(function()
        Gui.Parent = CG
    end)
    if not okCore or not Gui.Parent then
        Gui.Parent = LP:WaitForChild("PlayerGui")
    end
end

local Root = New("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Parent = Gui,
})
NotifyRoot.Parent = Root

--====================================================================
-- [24] 输入分发中心
--====================================================================
local DragState = {}
DragState.target = nil
DragState.startPos = nil
DragState.winPos = nil

local ActiveSlider = nil

local DockDrag = {}
DockDrag.on = false
DockDrag.sp = nil
DockDrag.op = nil
DockDrag.obj = nil

local InputThrottle = MakeThrottle(1 / 120)

Bind(UIS.InputChanged, function(inp)
    if not InputThrottle() then
        return
    end
    local it = inp.UserInputType
    if it ~= Enum.UserInputType.MouseMovement and it ~= Enum.UserInputType.Touch then
        return
    end
    if DragState.target and DragState.startPos then
        local delta = inp.Position - DragState.startPos
        local newPos = UDim2.new(
            DragState.winPos.X.Scale,
            DragState.winPos.X.Offset + delta.X,
            DragState.winPos.Y.Scale,
            DragState.winPos.Y.Offset + delta.Y
        )
        DragState.target.Position = ClampUDim2(newPos, DragState.target.Size)
    end
    if DockDrag.on and DockDrag.obj then
        local delta = inp.Position - DockDrag.sp
        local np = UDim2.new(
            DockDrag.op.X.Scale,
            DockDrag.op.X.Offset + delta.X,
            DockDrag.op.Y.Scale,
            DockDrag.op.Y.Offset + delta.Y
        )
        DockDrag.obj.Position = ClampUDim2(np, DockDrag.obj.Size)
    end
    if ActiveSlider then
        local tr = ActiveSlider.track
        if tr and tr.Parent then
            local rel = clamp(
                (inp.Position.X - tr.AbsolutePosition.X) / math.max(tr.AbsoluteSize.X, 1),
                0,
                1
            )
            ActiveSlider.Apply(rel)
        end
    end
end)

Bind(UIS.InputEnded, function(inp)
    local it = inp.UserInputType
    if it == Enum.UserInputType.MouseButton1 or it == Enum.UserInputType.Touch then
        DragState.target = nil
        DragState.startPos = nil
        DockDrag.on = false
        DockDrag.obj = nil
        ActiveSlider = nil
    end
end)

--====================================================================
-- [25] 边框循环流光引擎
--====================================================================
local BorderTargets = {}
local BorderTokenCounter = 0

local function RegisterBorderTarget(obj)
    if not obj then
        return
    end
    table.insert(BorderTargets, obj)
end

local function ClearBorderFX(obj)
    local old = obj:FindFirstChild("ATBorderFX")
    if old then
        SafeDestroy(old)
    end
end

local function ApplyBorder(idx)
    if idx then
        State.border = idx
    end
    local st = BorderStyles[State.border] or BorderStyles[1]
    BorderTokenCounter = BorderTokenCounter + 1
    local token = BorderTokenCounter
    for _, obj in ipairs(BorderTargets) do
        if obj and obj.Parent then
            ClearBorderFX(obj)
            if st.mode ~= "off" then
                local holder = New("Frame", {
                    Name = "ATBorderFX",
                    Size = UDim2.fromScale(1, 1),
                    BackgroundTransparency = 1,
                    ZIndex = 25,
                    Parent = obj,
                })
                Corner(14).Parent = holder
                if st.mode == "segment" then
                    local segs = {}
                    segs[1] = {
                        UDim2.new(0.24, 0, 0, 2),
                        UDim2.new(0, 0, 0, 0),
                        st.c1,
                    }
                    segs[2] = {
                        UDim2.new(0.24, 0, 0, 2),
                        UDim2.new(1, -0.24, 0, 0),
                        st.c2,
                    }
                    segs[3] = {
                        UDim2.new(0.24, 0, 0, 2),
                        UDim2.new(0, 0, 1, -2),
                        st.c2,
                    }
                    segs[4] = {
                        UDim2.new(0.24, 0, 0, 2),
                        UDim2.new(1, -0.24, 1, -2),
                        st.c1,
                    }
                    segs[5] = {
                        UDim2.new(0, 2, 0.26, 0),
                        UDim2.new(0, 0, 0, 0),
                        st.c1,
                    }
                    segs[6] = {
                        UDim2.new(0, 2, 0.26, 0),
                        UDim2.new(1, -2, 0, 0),
                        st.c2,
                    }
                    segs[7] = {
                        UDim2.new(0, 2, 0.26, 0),
                        UDim2.new(0, 0, 1, -0.26),
                        st.c3,
                    }
                    segs[8] = {
                        UDim2.new(0, 2, 0.26, 0),
                        UDim2.new(1, -2, 1, -0.26),
                        st.c3,
                    }
                    for _, sg in ipairs(segs) do
                        local f = New("Frame", {
                            Size = sg[1],
                            Position = sg[2],
                            BackgroundColor3 = sg[3],
                            BorderSizePixel = 0,
                            Parent = holder,
                        })
                        Corner(1).Parent = f
                        local g = Grad(f, st.c1, st.c3, 45)
                        task.spawn(function()
                            while f.Parent and AT_ALIVE and token == BorderTokenCounter do
                                g.Rotation = (g.Rotation + 5 * Perf.AnimSpeed) % 360
                                RS.Heartbeat:Wait()
                            end
                        end)
                    end
                else
                    local s = New("UIStroke", {
                        Thickness = st.mode == "static" and 2 or 2.4,
                        Color = st.c1,
                        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
                        Parent = holder,
                    })
                    if st.mode ~= "static" then
                        local g = New("UIGradient", {
                            Parent = s,
                        })
                        g.Color = ColorSequence.new({
                            ColorSequenceKeypoint.new(0, st.c1),
                            ColorSequenceKeypoint.new(0.35, st.c2),
                            ColorSequenceKeypoint.new(0.70, st.c3),
                            ColorSequenceKeypoint.new(1, st.c1),
                        })
                        task.spawn(function()
                            while s.Parent and AT_ALIVE and token == BorderTokenCounter do
                                g.Rotation = (g.Rotation + 8 * Perf.AnimSpeed) % 360
                                RS.Heartbeat:Wait()
                            end
                        end)
                    end
                end
            end
        end
    end
end

--====================================================================
-- [26] 全局 UI 特效引擎（点击特效设置实时作用）
--====================================================================
local FXLayer = New("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    ClipsDescendants = true,
    ZIndex = 15,
    Parent = Root,
})
local FXNodes = {}
local FXToken = 0

local function ClearFXNodes()
    FXToken = FXToken + 1
    for i = #FXNodes, 1, -1 do
        local n = FXNodes[i]
        if n and n.Parent then
            SafeDestroy(n)
        end
        FXNodes[i] = nil
    end
end

local function SpawnUIFX(fxName)
    State.fx = fxName or "off"
    ClearFXNodes()
    if State.fx == "off" then
        return
    end
    local layer = New("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        ZIndex = 16,
        Parent = Window,
    })
    table.insert(FXNodes, layer)
    local token = FXToken
    local maxN = math.min(Perf.FXMax, 40)
    if State.fx == "代码雨" then
        local glyphs = {
            "ア",
            "11",
            "ヤ",
            "#",
            "ハ",
            "マ",
            "埼",
            "ミ",
            "0",
            "1",
        }
        for i = 1, maxN do
            local lbl = New("TextLabel", {
                Size = UDim2.fromOffset(20, 20),
                BackgroundTransparency = 1,
                Text = glyphs[(i % #glyphs) + 1],
                TextColor3 = T.cy,
                Font = T.code,
                TextSize = 12,
                Position = UDim2.new(math.random(), 0, math.random(), 0),
                ZIndex = 17,
                Parent = layer,
            })
            table.insert(FXNodes, lbl)
            task.spawn(function()
                local sp = 0.004 + math.random() * 0.005
                while lbl.Parent and AT_ALIVE and token == FXToken do
                    lbl.Position = UDim2.new(
                        lbl.Position.X.Scale,
                        0,
                        lbl.Position.Y.Scale + sp,
                        0
                    )
                    if lbl.Position.Y.Scale > 1.05 then
                        lbl.Position = UDim2.new(math.random(), 0, -0.06, 0)
                    end
                    RS.RenderStepped:Wait()
                end
            end)
        end
    elseif State.fx == "下雨" then
        for i = 1, maxN do
            local drop = New("Frame", {
                Size = UDim2.fromOffset(2, 14),
                BackgroundColor3 = T.lt,
                BackgroundTransparency = 0.35,
                Position = UDim2.new(math.random(), 0, math.random(), 0),
                Rotation = 18,
                BorderSizePixel = 0,
                ZIndex = 17,
                Parent = layer,
            })
            table.insert(FXNodes, drop)
            task.spawn(function()
                local sp = 0.018 + math.random() * 0.012
                while drop.Parent and AT_ALIVE and token == FXToken do
                    drop.Position = UDim2.new(
                        drop.Position.X.Scale - 0.001,
                        0,
                        drop.Position.Y.Scale + sp,
                        0
                    )
                    if drop.Position.Y.Scale > 1.05 then
                        drop.Position = UDim2.new(math.random(), 0, -0.06, 0)
                    end
                    RS.RenderStepped:Wait()
                end
            end)
        end
    elseif State.fx == "花瓣" then
        for i = 1, maxN do
            local petal = New("Frame", {
                Size = UDim2.fromOffset(8, 5),
                BackgroundColor3 = T.pk,
                BackgroundTransparency = 0.25,
                Position = UDim2.new(math.random(), 0, math.random(), 0),
                Rotation = math.random(0, 360),
                BorderSizePixel = 0,
                ZIndex = 17,
                Parent = layer,
            })
            Corner(4).Parent = petal
            table.insert(FXNodes, petal)
            task.spawn(function()
                local ph = math.random() * 6
                while petal.Parent and AT_ALIVE and token == FXToken do
                    ph = ph + 0.04
                    petal.Position = UDim2.new(
                        petal.Position.X.Scale + math.sin(ph) * 0.002,
                        0,
                        petal.Position.Y.Scale + 0.004,
                        0
                    )
                    petal.Rotation = petal.Rotation + 1.5
                    if petal.Position.Y.Scale > 1.05 then
                        petal.Position = UDim2.new(math.random(), 0, -0.05, 0)
                    end
                    RS.RenderStepped:Wait()
                end
            end)
        end
    elseif State.fx == "星空" then
        for i = 1, maxN do
            local star = New("Frame", {
                Size = UDim2.fromOffset(3, 3),
                BackgroundColor3 = (i % 2 == 0) and T.cy or T.lt,
                Position = UDim2.new(math.random(), 0, math.random(), 0),
                BorderSizePixel = 0,
                ZIndex = 17,
                Parent = layer,
            })
            Corner(2).Parent = star
            table.insert(FXNodes, star)
            task.spawn(function()
                while star.Parent and AT_ALIVE and token == FXToken do
                    star.BackgroundTransparency = 0.2 + 0.6 * math.abs(math.sin(os.clock() * 2 + i))
                    RS.RenderStepped:Wait()
                end
            end)
        end
    elseif State.fx == "雪花" then
        for i = 1, maxN do
            local fl = New("TextLabel", {
                Size = UDim2.fromOffset(12, 12),
                BackgroundTransparency = 1,
                Text = "❄",
                TextColor3 = T.tx,
                Font = T.bold,
                TextSize = 11,
                Position = UDim2.new(math.random(), 0, math.random(), 0),
                ZIndex = 17,
                Parent = layer,
            })
            table.insert(FXNodes, fl)
            task.spawn(function()
                while fl.Parent and AT_ALIVE and token == FXToken do
                    fl.Position = UDim2.new(
                        fl.Position.X.Scale + math.sin(os.clock() + i) * 0.001,
                        0,
                        fl.Position.Y.Scale + 0.003,
                        0
                    )
                    if fl.Position.Y.Scale > 1.05 then
                        fl.Position = UDim2.new(math.random(), 0, -0.05, 0)
                    end
                    RS.RenderStepped:Wait()
                end
            end)
        end
    elseif State.fx == "错误" then
        for i = 1, math.min(10, maxN) do
            local bar = New("Frame", {
                Size = UDim2.new(0.4, 0, 0, 3),
                BackgroundColor3 = (i % 2 == 0) and T.pk or T.cy,
                Position = UDim2.new(math.random() * 0.5, 0, math.random() * 0.8, 0),
                BorderSizePixel = 0,
                ZIndex = 17,
                Parent = layer,
            })
            table.insert(FXNodes, bar)
            task.spawn(function()
                while bar.Parent and AT_ALIVE and token == FXToken do
                    bar.Position = UDim2.new(
                        math.random() * 0.55,
                        0,
                        math.random() * 0.85,
                        0
                    )
                    bar.Size = UDim2.new(
                        0.25 + math.random() * 0.45,
                        0,
                        0,
                        2 + math.random() * 3
                    )
                    task.wait(0.14)
                end
            end)
        end
    elseif State.fx == "萤火虫" then
        for i = 1, maxN do
            local f = New("Frame", {
                Size = UDim2.fromOffset(5, 5),
                BackgroundColor3 = T.gd,
                BackgroundTransparency = 0.1,
                Position = UDim2.new(math.random(), 0, math.random(), 0),
                BorderSizePixel = 0,
                ZIndex = 17,
                Parent = layer,
            })
            Corner(3).Parent = f
            table.insert(FXNodes, f)
            task.spawn(function()
                local ph = math.random() * 6
                while f.Parent and AT_ALIVE and token == FXToken do
                    ph = ph + 0.03
                    f.Position = UDim2.new(
                        clamp(f.Position.X.Scale + math.cos(ph) * 0.002, 0, 0.99),
                        0,
                        clamp(f.Position.Y.Scale + math.sin(ph * 1.3) * 0.002, 0, 0.99),
                        0
                    )
                    f.BackgroundTransparency = 0.1 + 0.5 * math.abs(math.sin(ph * 2))
                    RS.RenderStepped:Wait()
                end
            end)
        end
    elseif State.fx == "赛博网格" then
        for i = 1, 8 do
            local ln = New("Frame", {
                Size = UDim2.new(1, 0, 0, 1),
                Position = UDim2.new(0, 0, (i / 9), 0),
                BackgroundColor3 = T.cy,
                BackgroundTransparency = 0.85,
                BorderSizePixel = 0,
                ZIndex = 17,
                Parent = layer,
            })
            table.insert(FXNodes, ln)
        end
        for j = 1, 10 do
            local ln = New("Frame", {
                Size = UDim2.new(0, 1, 1, 0),
                Position = UDim2.new((j / 11), 0, 0, 0),
                BackgroundColor3 = T.cy,
                BackgroundTransparency = 0.85,
                BorderSizePixel = 0,
                ZIndex = 17,
                Parent = layer,
            })
            table.insert(FXNodes, ln)
        end
    elseif State.fx == "流星雨" then
        for i = 1, math.min(16, maxN) do
            local m = New("Frame", {
                Size = UDim2.fromOffset(36, 2),
                BackgroundColor3 = T.orange,
                BackgroundTransparency = 0.2,
                Position = UDim2.new(math.random(), 0, -0.1, 0),
                Rotation = 25,
                BorderSizePixel = 0,
                ZIndex = 17,
                Parent = layer,
            })
            table.insert(FXNodes, m)
            task.spawn(function()
                while m.Parent and AT_ALIVE and token == FXToken do
                    m.Position = UDim2.new(
                        m.Position.X.Scale - 0.004,
                        0,
                        m.Position.Y.Scale + 0.008,
                        0
                    )
                    if m.Position.Y.Scale > 1.05 then
                        m.Position = UDim2.new(math.random(), 0, -0.1, 0)
                    end
                    RS.RenderStepped:Wait()
                end
            end)
        end
    end
end

--====================================================================
-- [27] 主窗口与双视图结构
--====================================================================
local Window = Dual({
    Name = "AT_Window",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.52),
    Size = UDim2.new(0.86, 0, 0.78, 0),
    BackgroundTransparency = 0.04,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Parent = Root,
}, T.bg1, T.bg2, 16, T.out, T.inn)
New("UISizeConstraint", {
    MinSize = Vector2.new(MinWinW, MinWinH),
    MaxSize = Vector2.new(MaxWinW, MaxWinH),
    Parent = Window,
})
RegisterBorderTarget(Window)

local MainView = New("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Parent = Window,
})
local SubView = New("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Visible = false,
    Parent = Window,
})

--====================================================================
-- [28] 右上角缩小浮球（循环变色边框）
--====================================================================
local Dock = New("TextButton", {
    Name = "AT_Dock",
    Size = UDim2.fromOffset(58, 58),
    Position = State.dockPos,
    BackgroundColor3 = Color3.fromRGB(13, 16, 26),
    Text = "",
    AutoButtonColor = false,
    Visible = false,
    Parent = Root,
})
Corner(14).Parent = Dock
Grad(Dock, Color3.fromRGB(34, 40, 62), Color3.fromRGB(10, 12, 20))
RegisterBorderTarget(Dock)
local dockLogo = GenImg(Dock, "at_logo_dock", UDim2.fromOffset(30, 30), Gen.logo, 64, 64)
dockLogo.Position = UDim2.fromOffset(14, 7)
New("TextLabel", {
    Size = UDim2.new(1, 0, 0, 12),
    Position = UDim2.new(0, 0, 1, -15),
    BackgroundTransparency = 1,
    Text = "AT脚本",
    TextColor3 = T.lt,
    Font = T.bold,
    TextSize = 8,
    TextXAlignment = Enum.TextXAlignment.Center,
    Parent = Dock,
})
Bind(Dock.InputBegan, function(inp)
    local it = inp.UserInputType
    if it == Enum.UserInputType.MouseButton1 or it == Enum.UserInputType.Touch then
        DockDrag.on = true
        DockDrag.obj = Dock
        DockDrag.sp = inp.Position
        DockDrag.op = Dock.Position
    end
end)
Bind(Dock.InputEnded, function(inp)
    local it = inp.UserInputType
    if it == Enum.UserInputType.MouseButton1 or it == Enum.UserInputType.Touch then
        if DockDrag.sp and (inp.Position - DockDrag.sp).Magnitude < 8 then
            Dock.Visible = false
            Window.Visible = true
            State.winVisible = true
            State.dockVisible = false
        end
    end
end)

local function MinimizeToDock()
    Window.Visible = false
    Dock.Visible = true
    State.winVisible = false
    State.dockVisible = true
end

local function RestoreFromDock()
    Dock.Visible = false
    Window.Visible = true
    State.winVisible = true
    State.dockVisible = false
end

--====================================================================
-- [29] 主 UI 左侧栏
--====================================================================
local Side = New("Frame", {
    Size = UDim2.new(0, 130, 1, 0),
    BackgroundColor3 = T.bg2,
    BackgroundTransparency = 0.06,
    BorderSizePixel = 0,
    Parent = MainView,
})
Corner(16).Parent = Side
Grad(Side, T.c1, T.bg2)
New("Frame", {
    Size = UDim2.new(0, 1, 1, -18),
    Position = UDim2.new(1, -1, 0, 9),
    BackgroundColor3 = T.soft,
    BorderSizePixel = 0,
    Parent = Side,
})

local Profile = New("Frame", {
    Size = UDim2.new(1, 0, 0, 64),
    BackgroundTransparency = 1,
    Parent = Side,
})
local LogoBox = New("Frame", {
    Size = UDim2.fromOffset(42, 42),
    Position = UDim2.new(0, 10, 0, 11),
    BackgroundColor3 = Color3.fromRGB(9, 12, 20),
    Parent = Profile,
})
Corner(21).Parent = LogoBox
GenImg(LogoBox, "at_logo_profile", UDim2.fromScale(1, 1), Gen.logo, 64, 64)
New("TextLabel", {
    Size = UDim2.new(1, -58, 0, 16),
    Position = UDim2.new(0, 58, 0, 13),
    BackgroundTransparency = 1,
    Text = "AT脚本",
    TextColor3 = T.tx,
    Font = T.bold,
    TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = Profile,
})
New("TextLabel", {
    Size = UDim2.new(1, -58, 0, 12),
    Position = UDim2.new(0, 58, 0, 30),
    BackgroundTransparency = 1,
    Text = "AT团队 · 内部测试",
    TextColor3 = T.mute,
    Font = T.font,
    TextSize = 8,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = Profile,
})
New("Frame", {
    Size = UDim2.new(1, -16, 0, 1),
    Position = UDim2.new(0, 8, 1, -1),
    BackgroundColor3 = T.soft,
    BorderSizePixel = 0,
    Parent = Profile,
})

local NavScroll = New("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -116),
    Position = UDim2.new(0, 0, 0, 64),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 2,
    ScrollBarImageColor3 = T.out,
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

--====================================================================
-- [30] 左下角用户栏（点击 > 进入子UI）
--====================================================================
local BottomUser = New("TextButton", {
    Size = UDim2.new(1, 0, 0, 52),
    Position = UDim2.new(0, 0, 1, -52),
    BackgroundColor3 = T.bg2,
    BackgroundTransparency = 0.1,
    Text = "",
    AutoButtonColor = false,
    Parent = Side,
})
New("Frame", {
    Size = UDim2.new(1, -12, 0, 1),
    Position = UDim2.new(0, 6, 0, 0),
    BackgroundColor3 = T.soft,
    BorderSizePixel = 0,
    Parent = BottomUser,
})
local UserThumb = New("Frame", {
    Size = UDim2.fromOffset(32, 32),
    Position = UDim2.new(0, 8, 0.5, -16),
    BackgroundColor3 = T.inp,
    Parent = BottomUser,
})
Corner(16).Parent = UserThumb
Stroke(T.acc, 1.4).Parent = UserThumb
local okThumb, thumbUrl = pcall(function()
    return Players:GetUserThumbnailAsync(
        LP.UserId,
        Enum.ThumbnailType.HeadShot,
        Enum.ThumbnailSize.Size100x100
    )
end)
if okThumb and thumbUrl then
    local img = New("ImageLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Image = thumbUrl,
        Parent = UserThumb,
    })
    Corner(16).Parent = img
end
New("TextLabel", {
    Size = UDim2.new(1, -64, 0, 13),
    Position = UDim2.new(0, 46, 0, 9),
    BackgroundTransparency = 1,
    Text = LP.DisplayName,
    TextColor3 = T.tx,
    Font = T.bold,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    Parent = BottomUser,
})
New("TextLabel", {
    Size = UDim2.new(1, -64, 0, 11),
    Position = UDim2.new(0, 46, 0, 26),
    BackgroundTransparency = 1,
    Text = "@" .. LP.Name,
    TextColor3 = T.mute,
    Font = T.font,
    TextSize = 8,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    Parent = BottomUser,
})
New("TextLabel", {
    Size = UDim2.fromOffset(16, 16),
    Position = UDim2.new(1, -20, 0.5, -8),
    BackgroundTransparency = 1,
    Text = ">",
    TextColor3 = T.dim,
    Font = T.bold,
    TextSize = 14,
    Parent = BottomUser,
})

--====================================================================
-- [31] 主 UI 右侧顶栏
--====================================================================
local MainRight = New("Frame", {
    Size = UDim2.new(1, -130, 1, 0),
    Position = UDim2.new(0, 130, 0, 0),
    BackgroundTransparency = 1,
    Parent = MainView,
})
local TopBar = New("Frame", {
    Size = UDim2.new(1, 0, 0, 52),
    BackgroundTransparency = 1,
    Parent = MainRight,
})
New("Frame", {
    Size = UDim2.new(1, -16, 0, 1),
    Position = UDim2.new(0, 8, 1, -1),
    BackgroundColor3 = T.soft,
    BorderSizePixel = 0,
    Parent = TopBar,
})

local CfgBtn = New("TextButton", {
    Size = UDim2.new(0, 160, 0, 34),
    Position = UDim2.new(0, 10, 0.5, -17),
    BackgroundColor3 = T.c1,
    Text = "",
    AutoButtonColor = false,
    Parent = TopBar,
})
Corner(9).Parent = CfgBtn
Stroke(T.soft, 1).Parent = CfgBtn
Grad(CfgBtn, T.c1, T.c2)
local cfgIcon = GenImg(
    CfgBtn,
    "nav_edit",
    UDim2.fromOffset(16, 16),
    Gen.nav("edit", {12, 16, 26}, {60, 120, 240}),
    32,
    32
)
cfgIcon.Position = UDim2.new(0, 10, 0.5, -8)
local cfgLbl = New("TextLabel", {
    Size = UDim2.new(1, -36, 1, 0),
    Position = UDim2.new(0, 32, 0, 0),
    BackgroundTransparency = 1,
    Text = State.cfgName,
    TextColor3 = T.dim,
    Font = T.font,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = CfgBtn,
})
New("TextLabel", {
    Size = UDim2.fromOffset(16, 16),
    Position = UDim2.new(1, -22, 0.5, -8),
    BackgroundTransparency = 1,
    Text = "v",
    TextColor3 = T.dim,
    Font = T.bold,
    TextSize = 10,
    Parent = CfgBtn,
})

local function MakeTopBtn(txt, xOff, cb)
    local b = New("TextButton", {
        Size = UDim2.fromOffset(30, 30),
        Position = UDim2.new(1, xOff, 0.5, -15),
        BackgroundColor3 = T.c1,
        Text = txt,
        TextColor3 = T.dim,
        Font = T.bold,
        TextSize = 14,
        AutoButtonColor = false,
        Parent = TopBar,
    })
    Corner(8).Parent = b
    Stroke(T.soft, 1).Parent = b
    Grad(b, T.c1, T.c2)
    Bind(b.MouseEnter, function()
        Tween(b, 0.12, {BackgroundColor3 = T.hov})
    end)
    Bind(b.MouseLeave, function()
        Tween(b, 0.12, {BackgroundColor3 = T.c1})
    end)
    Bind(b.MouseButton1Click, cb)
    return b
end

local CloseBtn = MakeTopBtn("×", -38, function()
    MinimizeToDock()
end)
local SubBtn = MakeTopBtn("⚙", -72, function()
    local willShowSub = not SubView.Visible
    SubView.Visible = willShowSub
    MainView.Visible = not willShowSub
    if willShowSub and SubPanel and SubPanel.Open then
        SubPanel.Open(State.curSub)
    end
end)
local MinBtn = MakeTopBtn("−", -106, function()
    MinimizeToDock()
end)
local HomeBtn = MakeTopBtn("⌂", -140, function()
    Window.Position = UDim2.fromScale(0.5, 0.52)
end)

local MainContent = Dual({
    Size = UDim2.new(1, -16, 1, -60),
    Position = UDim2.new(0, 8, 0, 56),
    BackgroundTransparency = 0.08,
    Parent = MainRight,
}, T.c1, T.bg2, 12, T.out, T.inn)

Bind(Profile.InputBegan, function(inp)
    local it = inp.UserInputType
    if it == Enum.UserInputType.MouseButton1 or it == Enum.UserInputType.Touch then
        DragState.target = Window
        DragState.startPos = inp.Position
        DragState.winPos = Window.Position
    end
end)

--====================================================================
-- [32] 通用 UI 控件库
--====================================================================
local function AddSection(parent, title)
    local h = New("Frame", {
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundTransparency = 1,
        Parent = parent,
    })
    New("TextLabel", {
        Size = UDim2.new(1, 0, 1, 0),
        Position = UDim2.new(0, 8, 0, 0),
        BackgroundTransparency = 1,
        Text = title,
        TextColor3 = T.acc,
        Font = T.bold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = h,
    })
    return h
end

local function AddCard(parent, height)
    return Dual({
        Size = UDim2.new(1, 0, 0, height or 58),
        BackgroundTransparency = 0.08,
        Parent = parent,
    }, T.c1, T.c2, 10, T.soft, T.inn)
end

local function AddButton(parent, text, cb)
    local b = New("TextButton", {
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundColor3 = T.c1,
        Text = text,
        TextColor3 = T.tx,
        Font = T.bold,
        TextSize = 11,
        AutoButtonColor = false,
        Parent = parent,
    })
    Corner(9).Parent = b
    Stroke(T.soft, 1).Parent = b
    Grad(b, T.c1, T.c2)
    Bind(b.MouseEnter, function()
        Tween(b, 0.12, {BackgroundColor3 = T.hov})
    end)
    Bind(b.MouseLeave, function()
        Tween(b, 0.12, {BackgroundColor3 = T.c1})
    end)
    Bind(b.MouseButton1Click, function()
        if cb then
            task.spawn(cb)
        end
    end)
    return b
end

local function AddToggle(parent, text, default, cb)
    local st = default and true or false
    local row = AddCard(parent, 44)
    Pad(0, 0, 0, 12, 12).Parent = row
    New("TextLabel", {
        Size = UDim2.new(1, -60, 1, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = T.tx,
        Font = T.font,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })
    local sw = New("TextButton", {
        Size = UDim2.fromOffset(44, 24),
        Position = UDim2.new(1, -44, 0.5, -12),
        BackgroundColor3 = st and T.acc or T.inp,
        Text = "",
        AutoButtonColor = false,
        Parent = row,
    })
    Corner(12).Parent = sw
    local kn = New("Frame", {
        Size = UDim2.fromOffset(18, 18),
        Position = st and UDim2.new(1, -22, 0.5, -9) or UDim2.new(0, 4, 0.5, -9),
        BackgroundColor3 = T.tx,
        BorderSizePixel = 0,
        Parent = sw,
    })
    Corner(9).Parent = kn
    local api = {}
    api.Set = function(v)
        st = v and true or false
        sw.BackgroundColor3 = st and T.acc or T.inp
        kn.Position = st and UDim2.new(1, -22, 0.5, -9) or UDim2.new(0, 4, 0.5, -9)
    end
    api.Get = function()
        return st
    end
    Bind(sw.MouseButton1Click, function()
        st = not st
        api.Set(st)
        if cb then
            SafeCall("ToggleCB", cb, st)
        end
    end)
    return row, api
end

local function AddSlider(parent, text, minV, maxV, defV, cb)
    minV = minV or 0
    maxV = maxV or 100
    local v = math.clamp(defV or minV, minV, maxV)
    local card = AddCard(parent, 54)
    Pad(8, 6, 8, 12, 12).Parent = card
    New("TextLabel", {
        Size = UDim2.new(1, -50, 0, 14),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = T.dim,
        Font = T.font,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = card,
    })
    local vLbl = New("TextLabel", {
        Size = UDim2.fromOffset(44, 14),
        Position = UDim2.new(1, -44, 0, 0),
        BackgroundTransparency = 1,
        Text = tostring(v),
        TextColor3 = T.acc,
        Font = T.bold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Right,
        Parent = card,
    })
    local tr = New("Frame", {
        Size = UDim2.new(1, 0, 0, 6),
        Position = UDim2.new(0, 0, 1, -8),
        BackgroundColor3 = T.inp,
        BorderSizePixel = 0,
        Parent = card,
    })
    Corner(3).Parent = tr
    local rel = (v - minV) / math.max(maxV - minV, 1)
    local fill = New("Frame", {
        Size = UDim2.new(rel, 0, 1, 0),
        BackgroundColor3 = T.acc,
        BorderSizePixel = 0,
        Parent = tr,
    })
    Corner(3).Parent = fill
    local th = New("Frame", {
        Size = UDim2.fromOffset(12, 12),
        Position = UDim2.new(rel, -6, 0.5, -6),
        BackgroundColor3 = T.tx,
        BorderSizePixel = 0,
        Parent = tr,
    })
    Corner(6).Parent = th
    Stroke(T.acc, 1.5).Parent = th
    local api = {}
    api.Apply = function(r)
        local nv = math.floor(minV + (maxV - minV) * r + 0.5)
        vLbl.Text = tostring(nv)
        fill.Size = UDim2.new(r, 0, 1, 0)
        th.Position = UDim2.new(r, -6, 0.5, -6)
        if cb then
            SafeCall("SliderCB", cb, nv)
        end
    end
    api.Set = function(nv)
        local r = clamp((nv - minV) / math.max(maxV - minV, 1), 0, 1)
        api.Apply(r)
    end
    local sObj = {
        track = tr,
        Apply = api.Apply,
    }
    Bind(tr.InputBegan, function(inp)
        local it = inp.UserInputType
        if it == Enum.UserInputType.MouseButton1 or it == Enum.UserInputType.Touch then
            ActiveSlider = sObj
            local r = clamp(
                (inp.Position.X - tr.AbsolutePosition.X) / math.max(tr.AbsoluteSize.X, 1),
                0,
                1
            )
            api.Apply(r)
        end
    end)
    return card, api
end

local function AddDropdown(parent, label, opts, def, cb)
    local cur = def or opts[1]
    local card = AddCard(parent, 44)
    Pad(0, 0, 0, 12, 12).Parent = card
    New("TextLabel", {
        Size = UDim2.new(0.42, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = T.dim,
        Font = T.font,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = card,
    })
    local btn = New("TextButton", {
        Size = UDim2.new(0.5, 0, 0, 28),
        Position = UDim2.new(0.5, 0, 0.5, -14),
        BackgroundColor3 = T.inp,
        Text = "",
        AutoButtonColor = false,
        Parent = card,
    })
    Corner(7).Parent = btn
    Stroke(T.soft, 1).Parent = btn
    local vL = New("TextLabel", {
        Size = UDim2.new(1, -24, 1, 0),
        Position = UDim2.new(0, 8, 0, 0),
        BackgroundTransparency = 1,
        Text = cur,
        TextColor3 = T.lt,
        Font = T.font,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = btn,
    })
    New("TextLabel", {
        Size = UDim2.fromOffset(16, 16),
        Position = UDim2.new(1, -20, 0.5, -8),
        BackgroundTransparency = 1,
        Text = "v",
        TextColor3 = T.dim,
        Font = T.bold,
        TextSize = 9,
        Parent = btn,
    })
    local list = New("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        Position = UDim2.new(0, 0, 1, 4),
        BackgroundColor3 = T.c2,
        Visible = false,
        ZIndex = 60,
        Parent = card,
    })
    Corner(8).Parent = list
    Stroke(T.out, 1).Parent = list
    local api = {}
    api.Set = function(val)
        cur = val
        vL.Text = val
    end
    api.Get = function()
        return cur
    end
    Bind(btn.MouseButton1Click, function()
        local open = not list.Visible
        if open then
            for _, ch in ipairs(list:GetChildren()) do
                if ch:IsA("TextButton") then
                    SafeDestroy(ch)
                end
            end
            for i, opt in ipairs(opts) do
                local it = New("TextButton", {
                    Size = UDim2.new(1, 0, 0, 26),
                    Position = UDim2.new(0, 0, 0, (i - 1) * 26 + 4),
                    BackgroundColor3 = T.inp,
                    Text = opt,
                    TextColor3 = (opt == cur) and T.acc or T.tx,
                    Font = T.font,
                    TextSize = 10,
                    AutoButtonColor = false,
                    ZIndex = 61,
                    Parent = list,
                })
                Corner(5).Parent = it
                Bind(it.MouseButton1Click, function()
                    cur = opt
                    vL.Text = opt
                    list.Visible = false
                    if cb then
                        SafeCall("DropdownCB", cb, opt)
                    end
                end)
            end
            list.Size = UDim2.new(1, 0, 0, #opts * 26 + 8)
        end
        list.Visible = open
    end)
    return card, api
end

local function AddInputBox(parent, label, placeholder, def, cb)
    local card = AddCard(parent, 48)
    Pad(8, 6, 8, 12, 12).Parent = card
    New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 14),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = T.dim,
        Font = T.font,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = card,
    })
    local box = New("TextBox", {
        Size = UDim2.new(1, 0, 0, 22),
        Position = UDim2.new(0, 0, 0, 18),
        BackgroundColor3 = T.inp,
        Text = def or "",
        PlaceholderText = placeholder or "",
        PlaceholderColor3 = T.mute,
        TextColor3 = T.tx,
        Font = T.font,
        TextSize = 11,
        ClearTextOnFocus = false,
        Parent = card,
    })
    Corner(6).Parent = box
    Stroke(T.soft, 1).Parent = box
    Bind(box.FocusLost, function()
        if cb then
            SafeCall("InputCB", cb, box.Text)
        end
    end)
    return card, box
end

--====================================================================
-- [33] 主页面注册系统
--====================================================================
local MainPages = {}

local function SelectMainPage(name)
    State.curMain = name
    for n, d in pairs(MainPages) do
        local act = (n == name)
        d.page.Visible = act
        d.bar.Visible = act
        d.lbl.TextColor3 = act and T.tx or T.dim
        if d.grad then
            d.grad.Color = ColorSequence.new(
                act and T.c1 or T.bg2,
                act and T.c2 or T.bg2
            )
        end
    end
end

local function AddMainTab(name, order, navStyle, buildFn)
    local tab = New("TextButton", {
        Size = UDim2.new(1, 0, 0, 44),
        BackgroundColor3 = T.bg2,
        BackgroundTransparency = 0.18,
        Text = "",
        AutoButtonColor = false,
        LayoutOrder = order,
        Parent = NavScroll,
    })
    Corner(10).Parent = tab
    Grad(tab, T.c1, T.c2)
    local bar = New("Frame", {
        Size = UDim2.fromOffset(3, 22),
        Position = UDim2.new(0, 0, 0.5, -11),
        BackgroundColor3 = T.acc,
        BorderSizePixel = 0,
        Visible = false,
        Parent = tab,
    })
    Corner(2).Parent = bar
    local ib = New("Frame", {
        Size = UDim2.fromOffset(28, 28),
        Position = UDim2.new(0, 8, 0.5, -14),
        BackgroundColor3 = T.inp,
        Parent = tab,
    })
    Corner(7).Parent = ib
    Stroke(T.soft, 1).Parent = ib
    local icon = GenImg(
        ib,
        "nav_" .. order,
        UDim2.fromScale(0.82, 0.82),
        Gen.nav(navStyle.kind, navStyle.bg, navStyle.gl),
        40,
        40
    )
    icon.Position = UDim2.fromScale(0.09, 0.09)
    local lbl = New("TextLabel", {
        Size = UDim2.new(1, -46, 1, 0),
        Position = UDim2.new(0, 42, 0, 0),
        BackgroundTransparency = 1,
        Text = name,
        TextColor3 = T.dim,
        Font = T.font,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = tab,
    })
    local page = New("ScrollingFrame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = T.out,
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
    buildFn(page)
    MainPages[name] = {
        tab = tab,
        bar = bar,
        lbl = lbl,
        page = page,
        grad = tab:FindFirstChildOfClass("UIGradient"),
    }
    Bind(tab.MouseButton1Click, function()
        SelectMainPage(name)
    end)
    return page
end

--====================================================================
-- [34] 音乐引擎（含 Forget 躲闪摇）
--====================================================================
local MusicEngine = {}
MusicEngine.sound = nil
MusicEngine.rows = {}
MusicEngine.curIdx = 1
MusicEngine.group = nil

SafeCall("MusicGroup", function()
    local sg = Instance.new("SoundGroup")
    sg.Name = "ATMusicGroup"
    sg.Volume = State.musicVolume / 100
    sg.Parent = SS
    MusicEngine.group = sg
end)

function MusicEngine.Stop()
    if MusicEngine.sound then
        pcall(function()
            MusicEngine.sound:Stop()
            MusicEngine.sound:Destroy()
        end)
        MusicEngine.sound = nil
    end
    State.musicPlaying = false
    for _, r in pairs(MusicEngine.rows) do
        if r.pause and r.play then
            r.pause.Visible = false
            r.play.Visible = true
        end
    end
end

function MusicEngine.Play(idx)
    idx = math.clamp(idx, 1, #MusicLib)
    local m = MusicLib[idx]
    MusicEngine.Stop()
    State.musicIdx = idx
    local snd = Instance.new("Sound")
    snd.SoundId = "rbxassetid://" .. m.id
    snd.Volume = State.musicVolume / 100
    snd.PlaybackSpeed = State.musicPitch / 100
    snd.Looped = (State.musicMode == "单曲")
    if MusicEngine.group then
        snd.SoundGroup = MusicEngine.group
    end
    snd.Parent = SS
    pcall(function()
        snd:Play()
    end)
    MusicEngine.sound = snd
    State.musicPlaying = true
    local row = MusicEngine.rows[idx]
    if row then
        if row.pause then
            row.pause.Visible = true
        end
        if row.play then
            row.play.Visible = false
        end
    end
    Notify("音乐大厅", "正在播放: " .. m.name, 2, T.acc)
    task.spawn(function()
        while snd.Parent and AT_ALIVE and MusicEngine.sound == snd do
            if not snd.IsPlaying and snd.TimePosition > 0 then
                if State.musicMode == "单曲" then
                    snd.TimePosition = 0
                    snd:Play()
                else
                    MusicEngine.Next()
                    break
                end
            end
            local t = snd.TimePosition
            local d = snd.TimeLength
            if d <= 0 then
                d = m.dur
            end
            local rel = clamp(t / math.max(d, 1), 0, 1)
            if row then
                if row.tLbl then
                    row.tLbl.Text = fmtT(t)
                end
                if row.dLbl then
                    row.dLbl.Text = fmtT(d)
                end
                if row.fill then
                    row.fill.Size = UDim2.new(rel, 0, 1, 0)
                end
                if row.th then
                    row.th.Position = UDim2.new(rel, -5, 0.5, -5)
                end
            end
            RS.RenderStepped:Wait()
        end
    end)
end

function MusicEngine.Next()
    local n = MusicEngine.curIdx
    if State.musicMode == "随机" then
        n = math.random(1, #MusicLib)
    else
        n = (n % #MusicLib) + 1
    end
    MusicEngine.Play(n)
end

function MusicEngine.Prev()
    local n = MusicEngine.curIdx - 1
    if n < 1 then
        n = #MusicLib
    end
    MusicEngine.Play(n)
end

function MusicEngine.SetVol(v)
    State.musicVolume = v
    if MusicEngine.sound then
        MusicEngine.sound.Volume = v / 100
    end
    if MusicEngine.group then
        MusicEngine.group.Volume = v / 100
    end
end

function MusicEngine.SetPitch(v)
    State.musicPitch = v
    if MusicEngine.sound then
        MusicEngine.sound.PlaybackSpeed = v / 100
    end
end

--====================================================================
-- [35] 页面1：音乐大厅（Forget 躲闪摇置顶）
--====================================================================
local function BuildMusicPage(p)
    AddSection(p, "音乐大厅 · 非官方好听曲库 (Forget / 躲闪摇)")
    local ctrlCard = AddCard(p, 54)
    Pad(8, 6, 8, 10, 10).Parent = ctrlCard
    local prevBtn = New("TextButton", {
        Size = UDim2.fromOffset(54, 28),
        Position = UDim2.new(0, 0, 0.5, -14),
        BackgroundColor3 = T.inp,
        Text = "上一首",
        TextColor3 = T.tx,
        Font = T.bold,
        TextSize = 9,
        AutoButtonColor = false,
        Parent = ctrlCard,
    })
    Corner(6).Parent = prevBtn
    local playBtn = New("TextButton", {
        Size = UDim2.fromOffset(54, 28),
        Position = UDim2.new(0, 60, 0.5, -14),
        BackgroundColor3 = T.acc,
        Text = "播放",
        TextColor3 = T.tx,
        Font = T.bold,
        TextSize = 9,
        AutoButtonColor = false,
        Parent = ctrlCard,
    })
    Corner(6).Parent = playBtn
    local nextBtn = New("TextButton", {
        Size = UDim2.fromOffset(54, 28),
        Position = UDim2.new(0, 120, 0.5, -14),
        BackgroundColor3 = T.inp,
        Text = "下一首",
        TextColor3 = T.tx,
        Font = T.bold,
        TextSize = 9,
        AutoButtonColor = false,
        Parent = ctrlCard,
    })
    Corner(6).Parent = nextBtn
    local stopBtn = New("TextButton", {
        Size = UDim2.fromOffset(54, 28),
        Position = UDim2.new(0, 180, 0.5, -14),
        BackgroundColor3 = T.inp,
        Text = "停止",
        TextColor3 = T.dim,
        Font = T.bold,
        TextSize = 9,
        AutoButtonColor = false,
        Parent = ctrlCard,
    })
    Corner(6).Parent = stopBtn

    Bind(prevBtn.MouseButton1Click, function()
        MusicEngine.Prev()
    end)
    Bind(playBtn.MouseButton1Click, function()
        if State.musicPlaying then
            if MusicEngine.sound then
                pcall(function()
                    MusicEngine.sound:Pause()
                end)
            end
            State.musicPlaying = false
            playBtn.Text = "播放"
        else
            if MusicEngine.sound then
                pcall(function()
                    MusicEngine.sound:Resume()
                end)
                State.musicPlaying = true
                playBtn.Text = "暂停"
            else
                MusicEngine.Play(State.musicIdx)
                playBtn.Text = "暂停"
            end
        end
    end)
    Bind(nextBtn.MouseButton1Click, function()
        MusicEngine.Next()
    end)
    Bind(stopBtn.MouseButton1Click, function()
        MusicEngine.Stop()
        playBtn.Text = "播放"
    end)

    AddDropdown(p, "播放模式", {"顺序", "单曲", "随机"}, State.musicMode, function(opt)
        State.musicMode = opt
        if MusicEngine.sound then
            MusicEngine.sound.Looped = (opt == "单曲")
        end
    end)
    AddSlider(p, "音乐音量", 0, 100, State.musicVolume, function(v)
        MusicEngine.SetVol(v)
    end)
    AddSlider(p, "音乐音高", 50, 200, State.musicPitch, function(v)
        MusicEngine.SetPitch(v)
    end)

    AddSection(p, "曲目列表 (首推 Forget 躲闪摇)")
    MusicEngine.rows = {}
    for idx, m in ipairs(MusicLib) do
        local card = Dual({
            Size = UDim2.new(1, 0, 0, 78),
            BackgroundTransparency = 0.08,
            Parent = p,
        }, T.c1, T.c2, 10, T.soft, T.inn)
        Pad(10, 8, 8, 10, 10).Parent = card
        local cover = New("Frame", {
            Size = UDim2.fromOffset(42, 42),
            Position = UDim2.new(0, 0, 0, 1),
            BackgroundColor3 = T.inp,
            Parent = card,
        })
        Corner(9).Parent = cover
        Stroke(T.acc, 1.4).Parent = cover
        GenImg(cover, "cover_" .. idx, UDim2.fromScale(1, 1), Gen.cover(m.hue), 48, 48)
        New("TextLabel", {
            Size = UDim2.new(1, -130, 0, 15),
            Position = UDim2.new(0, 52, 0, 1),
            BackgroundTransparency = 1,
            Text = m.name,
            TextColor3 = T.tx,
            Font = T.bold,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = card,
        })
        New("TextLabel", {
            Size = UDim2.new(1, -130, 0, 12),
            Position = UDim2.new(0, 52, 0, 19),
            BackgroundTransparency = 1,
            Text = m.artist,
            TextColor3 = T.mute,
            Font = T.font,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = card,
        })
        local pBtn = New("TextButton", {
            Size = UDim2.fromOffset(26, 26),
            Position = UDim2.new(1, -62, 0, 8),
            BackgroundTransparency = 1,
            Text = "▶",
            TextColor3 = T.tx,
            Font = T.bold,
            TextSize = 13,
            Parent = card,
        })
        local paBtn = New("TextButton", {
            Size = UDim2.fromOffset(26, 26),
            Position = UDim2.new(1, -62, 0, 8),
            BackgroundTransparency = 1,
            Text = "⏸",
            TextColor3 = T.cy,
            Font = T.bold,
            TextSize = 12,
            Visible = false,
            Parent = card,
        })
        local sBtn = New("TextButton", {
            Size = UDim2.fromOffset(26, 26),
            Position = UDim2.new(1, -32, 0, 8),
            BackgroundTransparency = 1,
            Text = "⏹",
            TextColor3 = T.dim,
            Font = T.bold,
            TextSize = 12,
            Parent = card,
        })
        local tLbl = New("TextLabel", {
            Size = UDim2.fromOffset(32, 14),
            Position = UDim2.new(0, 0, 1, -20),
            BackgroundTransparency = 1,
            Text = "0:00",
            TextColor3 = T.mute,
            Font = T.font,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = card,
        })
        local dLbl = New("TextLabel", {
            Size = UDim2.fromOffset(32, 14),
            Position = UDim2.new(1, -32, 1, -20),
            BackgroundTransparency = 1,
            Text = fmtT(m.dur),
            TextColor3 = T.mute,
            Font = T.font,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Right,
            Parent = card,
        })
        local tr = New("Frame", {
            Size = UDim2.new(1, -76, 0, 4),
            Position = UDim2.new(0, 40, 1, -15),
            BackgroundColor3 = T.soft,
            BorderSizePixel = 0,
            Parent = card,
        })
        Corner(2).Parent = tr
        local fill = New("Frame", {
            Size = UDim2.new(0, 0, 1, 0),
            BackgroundColor3 = T.acc,
            BorderSizePixel = 0,
            Parent = tr,
        })
        Corner(2).Parent = fill
        local th = New("Frame", {
            Size = UDim2.fromOffset(10, 10),
            Position = UDim2.new(0, -5, 0.5, -5),
            BackgroundColor3 = T.lt,
            BorderSizePixel = 0,
            Parent = tr,
        })
        Corner(5).Parent = th
        local row = {
            play = pBtn,
            pause = paBtn,
            tLbl = tLbl,
            dLbl = dLbl,
            fill = fill,
            th = th,
            track = tr,
        }
        MusicEngine.rows[idx] = row
        Bind(pBtn.MouseButton1Click, function()
            MusicEngine.Play(idx)
            playBtn.Text = "暂停"
        end)
        Bind(paBtn.MouseButton1Click, function()
            if MusicEngine.sound and MusicEngine.curIdx == idx then
                pcall(function()
                    MusicEngine.sound:Pause()
                end)
                paBtn.Visible = false
                pBtn.Visible = true
                State.musicPlaying = false
                playBtn.Text = "播放"
            end
        end)
        Bind(sBtn.MouseButton1Click, function()
            MusicEngine.Stop()
            playBtn.Text = "播放"
        end)
        Bind(tr.InputBegan, function(inp)
            local it = inp.UserInputType
            if MusicEngine.sound and MusicEngine.curIdx == idx and (it == Enum.UserInputType.MouseButton1 or it == Enum.UserInputType.Touch) then
                local rel = clamp(
                    (inp.Position.X - tr.AbsolutePosition.X) / math.max(tr.AbsoluteSize.X, 1),
                    0,
                    1
                )
                local d = MusicEngine.sound.TimeLength
                if d <= 0 then
                    d = m.dur
                end
                pcall(function()
                    MusicEngine.sound.TimePosition = rel * d
                end)
                fill.Size = UDim2.new(rel, 0, 1, 0)
                th.Position = UDim2.new(rel, -5, 0.5, -5)
            end
        end)
    end
end

--====================================================================
-- [36] 页面2：UI 内嵌 3D 展示
--====================================================================
local View3DEngine = {}
View3DEngine.vp = nil
View3DEngine.cam = nil
View3DEngine.parts = {}
View3DEngine.ang = 0
View3DEngine.running = false

function View3DEngine.Start()
    if View3DEngine.running then
        return
    end
    View3DEngine.running = true
    task.spawn(function()
        while View3DEngine.running and AT_ALIVE and View3DEngine.vp and View3DEngine.vp.Parent do
            local dt = RS.RenderStepped:Wait()
            if Window.Visible and not State.view3DPause then
                local spd = State.view3DSpeed / 120
                View3DEngine.ang = View3DEngine.ang + dt * 1.2 * spd
                local a = View3DEngine.ang
                for i, part in ipairs(View3DEngine.parts) do
                    if part and part.Parent then
                        if i == 1 then
                            part.CFrame = CFrame.new(-2.3, 0, 0) * CFrame.Angles(a, a * 0.8, 0)
                        elseif i == 2 then
                            part.CFrame = CFrame.new(0, 0.2, 0) * CFrame.Angles(0, -a * 1.1, a * 0.6)
                        elseif i == 3 then
                            part.CFrame = CFrame.new(2.3, -0.1, 0) * CFrame.Angles(a * 0.7, a, 0)
                        end
                    end
                end
                if View3DEngine.cam then
                    local cx = math.sin(a * 0.35) * 1.6
                    View3DEngine.cam.CFrame = CFrame.new(cx, 2.2, 8.5) * CFrame.Angles(math.rad(-8), math.rad(10), 0)
                end
            end
        end
    end)
end

local function Build3DPage(p)
    AddSection(p, "UI 内嵌 3D 展示框 · 三物体实时渲染")
    local holder = Dual({
        Size = UDim2.new(1, 0, 0, 220),
        BackgroundTransparency = 0.04,
        Parent = p,
    }, Color3.fromRGB(16, 20, 34), Color3.fromRGB(7, 9, 16), 12, T.out, T.inn)
    local vp = New("ViewportFrame", {
        Size = UDim2.new(1, -16, 1, -16),
        Position = UDim2.new(0, 8, 0, 8),
        BackgroundColor3 = Color3.fromRGB(9, 13, 23),
        Ambient = Color3.fromRGB(150, 175, 220),
        LightColor = Color3.fromRGB(255, 255, 255),
        Parent = holder,
    })
    Corner(8).Parent = vp
    Stroke(T.cy, 1.4).Parent = vp
    local cam = New("Camera", {
        CFrame = CFrame.new(0, 2, 8.5) * CFrame.Angles(0, math.rad(10), 0),
        Parent = vp,
    })
    vp.CurrentCamera = cam
    View3DEngine.vp = vp
    View3DEngine.cam = cam
    View3DEngine.parts = {}

    local p1 = New("Part", {
        Size = Vector3.new(2.2, 2.2, 2.2),
        Material = MatMap[State.view3DMat] or Enum.Material.Neon,
        Color = T.cy,
        Anchored = true,
        CanCollide = false,
        Parent = vp,
    })
    New("SpecialMesh", {
        MeshType = Enum.MeshType.Brick,
        Parent = p1,
    })
    local p2 = New("Part", {
        Size = Vector3.new(1.8, 1.8, 1.8),
        Material = Enum.Material.ForceField,
        Color = T.pu,
        Anchored = true,
        CanCollide = false,
        Parent = vp,
    })
    New("SpecialMesh", {
        MeshType = Enum.MeshType.Sphere,
        Parent = p2,
    })
    local p3 = New("Part", {
        Size = Vector3.new(1.6, 2.4, 1.6),
        Material = Enum.Material.Neon,
        Color = T.pk,
        Anchored = true,
        CanCollide = false,
        Parent = vp,
    })
    New("SpecialMesh", {
        MeshType = Enum.MeshType.Cylinder,
        Parent = p3,
    })
    View3DEngine.parts = {
        p1,
        p2,
        p3,
    }
    View3DEngine.Start()

    AddSlider(p, "3D 旋转速度", 10, 300, State.view3DSpeed, function(v)
        State.view3DSpeed = v
    end)
    AddDropdown(
        p,
        "主物体材质",
        {"霓虹", "金属", "玻璃", "力场", "塑料", "冰晶", "砂岩"},
        State.view3DMat,
        function(opt)
            State.view3DMat = opt
            p1.Material = MatMap[opt] or Enum.Material.Neon
        end
    )
    AddToggle(p, "暂停 3D 旋转", State.view3DPause, function(st)
        State.view3DPause = st
    end)
end

--====================================================================
-- [37] 页面3：测试视频播放器
--====================================================================
local VideoEngine = {}
VideoEngine.screen = nil
VideoEngine.playing = false
VideoEngine.time = 0
VideoEngine.dur = 60

function VideoEngine.Update(dt)
    if not VideoEngine.screen or not VideoEngine.screen.Parent then
        return
    end
    if VideoEngine.playing then
        VideoEngine.time = VideoEngine.time + dt * (State.videoSpeed / 100)
        if VideoEngine.time >= VideoEngine.dur then
            VideoEngine.time = 0
        end
    end
end

local function BuildVideoPage(p)
    AddSection(p, "测试视频播放器 · 多模式动态测试帧")
    local card = Dual({
        Size = UDim2.new(1, 0, 0, 206),
        BackgroundTransparency = 0.05,
        Parent = p,
    }, Color3.fromRGB(16, 20, 32), Color3.fromRGB(7, 9, 15), 12, T.out, T.inn)
    Pad(10).Parent = card
    local screen = New("Frame", {
        Size = UDim2.new(1, 0, 0, 140),
        BackgroundColor3 = Color3.fromRGB(5, 7, 11),
        ClipsDescendants = true,
        Parent = card,
    })
    Corner(8).Parent = screen
    Stroke(T.soft, 1).Parent = screen
    VideoEngine.screen = screen

    local scan = New("Frame", {
        Size = UDim2.new(1, 0, 0, 2),
        Position = UDim2.new(0, 0, 0, 0),
        BackgroundColor3 = T.cy,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        Parent = screen,
    })
    local banner = GenImg(screen, "henry_video", UDim2.fromScale(0.42, 0.78), Gen.henry, 96, 96)
    banner.Position = UDim2.fromScale(0.29, 0.08)
    local modeLbl = New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 14),
        Position = UDim2.new(0, 0, 1, -18),
        BackgroundTransparency = 1,
        Text = "AT 测试视频帧 · " .. State.videoMode,
        TextColor3 = T.dim,
        Font = T.font,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Center,
        Parent = screen,
    })
    local tLbl = New("TextLabel", {
        Size = UDim2.fromOffset(34, 14),
        Position = UDim2.new(0, 0, 1, -22),
        BackgroundTransparency = 1,
        Text = "0:00",
        TextColor3 = T.mute,
        Font = T.font,
        TextSize = 9,
        Parent = card,
    })
    local dLbl = New("TextLabel", {
        Size = UDim2.fromOffset(34, 14),
        Position = UDim2.new(1, -34, 1, -22),
        BackgroundTransparency = 1,
        Text = fmtT(State.videoDuration),
        TextColor3 = T.mute,
        Font = T.font,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Right,
        Parent = card,
    })
    local tr = New("Frame", {
        Size = UDim2.new(1, -80, 0, 4),
        Position = UDim2.new(0, 42, 1, -17),
        BackgroundColor3 = T.soft,
        BorderSizePixel = 0,
        Parent = card,
    })
    Corner(2).Parent = tr
    local fill = New("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = T.cy,
        BorderSizePixel = 0,
        Parent = tr,
    })
    Corner(2).Parent = fill

    local btnRow = New("Frame", {
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundTransparency = 1,
        Parent = p,
    })
    local pBtn = New("TextButton", {
        Size = UDim2.fromOffset(92, 30),
        BackgroundColor3 = T.acc,
        Text = "播放 / 暂停",
        TextColor3 = T.tx,
        Font = T.bold,
        TextSize = 10,
        AutoButtonColor = false,
        Parent = btnRow,
    })
    Corner(7).Parent = pBtn
    local rBtn = New("TextButton", {
        Size = UDim2.fromOffset(64, 30),
        Position = UDim2.new(0, 100, 0, 0),
        BackgroundColor3 = T.c1,
        Text = "重播",
        TextColor3 = T.dim,
        Font = T.font,
        TextSize = 10,
        AutoButtonColor = false,
        Parent = btnRow,
    })
    Corner(7).Parent = rBtn
    Stroke(T.soft, 1).Parent = rBtn

    Bind(pBtn.MouseButton1Click, function()
        State.videoPlaying = not State.videoPlaying
        VideoEngine.playing = State.videoPlaying
        Notify("视频测试", State.videoPlaying and "开始播放动态测试帧" or "已暂停", 1.5, T.cy)
    end)
    Bind(rBtn.MouseButton1Click, function()
        VideoEngine.time = 0
        State.videoPlaying = true
        VideoEngine.playing = true
    end)
    AddDropdown(p, "画面模式", VideoModes, State.videoMode, function(opt)
        State.videoMode = opt
        modeLbl.Text = "AT 测试视频帧 · " .. opt
    end)
    AddSlider(p, "播放速度 (%)", 25, 200, State.videoSpeed, function(v)
        State.videoSpeed = v
    end)

    task.spawn(function()
        while AT_ALIVE and screen.Parent do
            local dt = RS.RenderStepped:Wait()
            scan.Position = UDim2.new(0, 0, (os.clock() * 0.7) % 1, 0)
            VideoEngine.Update(dt)
            tLbl.Text = fmtT(VideoEngine.time)
            fill.Size = UDim2.new(clamp(VideoEngine.time / State.videoDuration, 0, 1), 0, 1, 0)
            banner.BackgroundTransparency = 1
        end
    end)
end

--====================================================================
-- [38] 页面4：音频测试台
--====================================================================
local AudioEngine = {}
AudioEngine.bars = {}
AudioEngine.testSound = nil

function AudioEngine.SetVol(v)
    State.audioVolume = v
    if AudioEngine.testSound then
        AudioEngine.testSound.Volume = v / 100
    end
end

function AudioEngine.SetPitch(v)
    State.audioPitch = v
    if AudioEngine.testSound then
        AudioEngine.testSound.PlaybackSpeed = v / 100
    end
end

function AudioEngine.StopTest()
    if AudioEngine.testSound then
        pcall(function()
            AudioEngine.testSound:Stop()
            AudioEngine.testSound:Destroy()
        end)
        AudioEngine.testSound = nil
    end
end

local function BuildAudioPage(p)
    AddSection(p, "音频测试台 · 实时波形与 3D 衰减")
    local waveCard = Dual({
        Size = UDim2.new(1, 0, 0, 68),
        BackgroundTransparency = 0.08,
        Parent = p,
    }, T.c1, T.c2, 10, T.soft, T.inn)
    local bars = {}
    for i = 1, 22 do
        local h = 8 + ((i * 29) % 32)
        local b = New("Frame", {
            Size = UDim2.fromOffset(6, h),
            Position = UDim2.new(0, 14 + i * 11, 0.5, -h / 2),
            BackgroundColor3 = (i % 2 == 0) and T.cy or T.acc,
            BorderSizePixel = 0,
            Parent = waveCard,
        })
        Corner(2).Parent = b
        bars[i] = b
    end
    AudioEngine.bars = bars
    task.spawn(function()
        while AT_ALIVE and waveCard.Parent do
            RS.Heartbeat:Wait()
            if not Window.Visible then
                continue
            end
            local t = os.clock()
            for i, b in ipairs(bars) do
                local h = 10 + math.abs(math.sin(t * 4 + i * 0.5)) * 34
                b.Size = UDim2.fromOffset(6, h)
                b.Position = UDim2.new(0, 14 + i * 11, 0.5, -h / 2)
            end
        end
    end)

    AddSlider(p, "音量 (Volume)", 0, 100, State.audioVolume, function(v)
        AudioEngine.SetVol(v)
    end)
    AddSlider(p, "音高 (Pitch)", 50, 200, State.audioPitch, function(v)
        AudioEngine.SetPitch(v)
    end)
    AddSlider(p, "3D 最近距离", 1, 50, State.audioRollMin, function(v)
        State.audioRollMin = v
    end)
    AddSlider(p, "3D 最远距离", 50, 500, State.audioRollMax, function(v)
        State.audioRollMax = v
    end)

    AddSection(p, "音效试听")
    for _, s in ipairs(SfxLib) do
        local row = AddCard(p, 42)
        Pad(0, 0, 0, 12, 12).Parent = row
        New("TextLabel", {
            Size = UDim2.new(1, -70, 1, 0),
            BackgroundTransparency = 1,
            Text = s.name,
            TextColor3 = T.tx,
            Font = T.font,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = row,
        })
        local b = New("TextButton", {
            Size = UDim2.fromOffset(52, 26),
            Position = UDim2.new(1, -56, 0.5, -13),
            BackgroundColor3 = T.acc,
            Text = "试听",
            TextColor3 = T.tx,
            Font = T.bold,
            TextSize = 9,
            AutoButtonColor = false,
            Parent = row,
        })
        Corner(6).Parent = b
        Bind(b.MouseButton1Click, function()
            local snd = New("Sound", {
                SoundId = "rbxassetid://" .. s.id,
                Volume = State.audioVolume / 100,
                PlaybackSpeed = State.audioPitch / 100,
                Parent = SS,
            })
            pcall(function()
                snd:Play()
            end)
            snd.Ended:Connect(function()
                SafeDestroy(snd)
            end)
            Notify("音频测试", "试听: " .. s.name, 1.5, T.cy)
        end)
    end
    AddButton(p, "播放持续 3D 测试音 (Forget 片段)", function()
        AudioEngine.StopTest()
        local char = LP.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local snd = New("Sound", {
            SoundId = "rbxassetid://1837872344",
            Volume = State.audioVolume / 100,
            PlaybackSpeed = State.audioPitch / 100,
            Looped = true,
            RollOffMinDistance = State.audioRollMin,
            RollOffMaxDistance = State.audioRollMax,
            RollOffMode = Enum.RollOffMode.InverseTapered,
            Parent = hrp or SS,
        })
        pcall(function()
            snd:Play()
        end)
        AudioEngine.testSound = snd
        Notify("音频测试", "持续 3D 测试音已开启", 1.5, T.cy)
    end)
    AddButton(p, "停止持续测试音", function()
        AudioEngine.StopTest()
        Notify("音频测试", "已停止测试音", 1.2, T.rd)
    end)
end

--====================================================================
-- [39] 页面5：爸爸的雷达 (手打玩家显示)
--====================================================================
local RadarEngine = {}
RadarEngine.card = nil
RadarEngine.circle = nil
RadarEngine.sweep = nil
RadarEngine.listHolder = nil
RadarEngine.dots = {}
RadarEngine.data = {}
RadarEngine.espHighlights = {}

function RadarEngine.ClearESP()
    for _, hl in pairs(RadarEngine.espHighlights) do
        SafeDestroy(hl)
    end
    RadarEngine.espHighlights = {}
end

function RadarEngine.Update()
    if not RadarEngine.card or not RadarEngine.card.Parent then
        return
    end
    local myChar = LP.Character
    local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myHRP then
        return
    end
    local myPos = myHRP.Position
    local list = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                local diff = hrp.Position - myPos
                table.insert(list, {
                    plr = plr,
                    dist = math.floor(diff.Magnitude),
                    dy = math.floor(diff.Y),
                    pos = diff,
                })
            end
        end
    end
    table.sort(list, function(a, b)
        if State.radarSort == "距离" then
            return a.dist < b.dist
        end
        return a.plr.Name < b.plr.Name
    end)
    RadarEngine.data = list

    if RadarEngine.sweep then
        RadarEngine.sweep.Rotation = (os.clock() * 140) % 360
    end

    if RadarEngine.circle then
        for _, d in pairs(RadarEngine.dots) do
            d.Used = false
        end
        local range = math.max(State.radarRange, 1)
        local idx = 0
        local search = State.radarSearch or ""
        for _, item in ipairs(list) do
            local match = true
            if search:match("%S") then
                match = item.plr.Name:lower():find(search:lower(), 1, true) ~= nil
            end
            if item.dist <= range and match then
                idx = idx + 1
                if idx > 24 then
                    break
                end
                local rel = clamp(item.dist / range, 0, 1) * 0.42
                local ang = math.atan2(item.pos.X, item.pos.Z)
                local nx = 0.5 + math.sin(ang) * rel
                local ny = 0.5 + math.cos(ang) * rel
                local dot = RadarEngine.dots[idx]
                if not dot then
                    dot = New("Frame", {
                        Size = UDim2.fromOffset(8, 8),
                        BackgroundColor3 = T.cy,
                        BorderSizePixel = 0,
                        Parent = RadarEngine.circle,
                    })
                    Corner(4).Parent = dot
                    Stroke(T.tx, 1).Parent = dot
                    RadarEngine.dots[idx] = dot
                end
                dot.Visible = true
                dot.Used = true
                dot.Position = UDim2.new(nx, -4, ny, -4)
                dot.BackgroundColor3 = (item.plr == State.radarSelected) and T.pk or T.cy
            end
        end
        for _, dot in pairs(RadarEngine.dots) do
            if not dot.Used then
                dot.Visible = false
            end
        end
    end

    if RadarEngine.listHolder then
        for _, ch in ipairs(RadarEngine.listHolder:GetChildren()) do
            if ch:IsA("TextButton") then
                SafeDestroy(ch)
            end
        end
        local shown = 0
        for _, item in ipairs(list) do
            local match = true
            if State.radarSearch:match("%S") then
                match = item.plr.Name:lower():find(State.radarSearch:lower(), 1, true) ~= nil
            end
            if match and shown < 12 then
                shown = shown + 1
                local row = New("TextButton", {
                    Size = UDim2.new(1, 0, 0, 44),
                    BackgroundColor3 = (item.plr == State.radarSelected) and T.hov or T.inp,
                    Text = "",
                    AutoButtonColor = false,
                    LayoutOrder = shown,
                    Parent = RadarEngine.listHolder,
                })
                Corner(9).Parent = row
                Stroke(T.soft, 1).Parent = row
                New("TextLabel", {
                    Size = UDim2.new(0.6, 0, 0, 16),
                    Position = UDim2.new(0, 12, 0, 5),
                    BackgroundTransparency = 1,
                    Text = item.plr.DisplayName,
                    TextColor3 = T.tx,
                    Font = T.bold,
                    TextSize = 11,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent = row,
                })
                New("TextLabel", {
                    Size = UDim2.new(0.6, 0, 0, 12),
                    Position = UDim2.new(0, 12, 0, 23),
                    BackgroundTransparency = 1,
                    Text = "@" .. item.plr.Name .. " · 距离 " .. item.dist .. " · 高差 " .. item.dy,
                    TextColor3 = T.dim,
                    Font = T.font,
                    TextSize = 9,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent = row,
                })
                Bind(row.MouseButton1Click, function()
                    if not State.radarLock then
                        State.radarSelected = item.plr
                        Notify("已选择", "手打玩家: " .. item.plr.Name .. " (距离 " .. item.dist .. ")", 1.5, T.cy)
                        RadarEngine.Update()
                    else
                        Notify("雷达锁定", "当前已锁定选择，请先解锁", 1.2, T.orange)
                    end
                end)
            end
        end
    end
end

local function BuildRadarPage(p)
    AddSection(p, "爸爸的雷达 · 手打玩家显示")
    local radarCard = Dual({
        Size = UDim2.new(1, 0, 0, 224),
        BackgroundTransparency = 0.06,
        Parent = p,
    }, T.c1, T.c2, 12, T.out, T.inn)
    RadarEngine.card = radarCard

    local circle = New("Frame", {
        Size = UDim2.fromOffset(180, 180),
        Position = UDim2.new(0, 16, 0.5, -90),
        BackgroundColor3 = Color3.fromRGB(10, 14, 24),
        ClipsDescendants = true,
        Parent = radarCard,
    })
    Corner(90).Parent = circle
    Stroke(T.acc, 2).Parent = circle
    RadarEngine.circle = circle

    local ring1 = New("Frame", {
        Size = UDim2.fromOffset(116, 116),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
        Parent = circle,
    })
    Corner(58).Parent = ring1
    Stroke(T.soft, 1).Parent = ring1

    local ring2 = New("Frame", {
        Size = UDim2.fromOffset(58, 58),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
        Parent = circle,
    })
    Corner(29).Parent = ring2
    Stroke(T.soft, 1).Parent = ring2

    local sweep = New("Frame", {
        Size = UDim2.fromOffset(1, 90),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 1),
        BackgroundColor3 = T.cy,
        BorderSizePixel = 0,
        Parent = circle,
    })
    RadarEngine.sweep = sweep

    local centerDot = New("Frame", {
        Size = UDim2.fromOffset(10, 10),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = T.acc,
        BorderSizePixel = 0,
        Parent = circle,
    })
    Corner(5).Parent = centerDot
    Stroke(T.tx, 1.2).Parent = centerDot

    local rightBox = New("Frame", {
        Size = UDim2.new(1, -216, 1, -24),
        Position = UDim2.new(0, 208, 0, 12),
        BackgroundTransparency = 1,
        Parent = radarCard,
    })
    New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 14),
        BackgroundTransparency = 1,
        Text = "雷达范围 (Studs)",
        TextColor3 = T.dim,
        Font = T.font,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = rightBox,
    })
    local ranges = {
        100,
        250,
        500,
        1000,
        2000,
    }
    local rBtns = {}
    for i, rv in ipairs(ranges) do
        local rb = New("TextButton", {
            Size = UDim2.fromOffset(46, 26),
            Position = UDim2.new(0, (i - 1) * 49, 0, 20),
            BackgroundColor3 = (rv == State.radarRange) and T.acc or T.inp,
            Text = tostring(rv),
            TextColor3 = T.tx,
            Font = T.bold,
            TextSize = 9,
            AutoButtonColor = false,
            Parent = rightBox,
        })
        Corner(6).Parent = rb
        Stroke(T.soft, 1).Parent = rb
        rBtns[i] = rb
        Bind(rb.MouseButton1Click, function()
            State.radarRange = rv
            for j, b2 in ipairs(rBtns) do
                b2.BackgroundColor3 = (ranges[j] == rv) and T.acc or T.inp
            end
            Notify("爸爸的雷达", "范围切换为 " .. rv, 1.2, T.cy)
            RadarEngine.Update()
        end)
    end

    local function actionBtn(txt, y, cb)
        local b = New("TextButton", {
            Size = UDim2.fromOffset(110, 28),
            Position = UDim2.new(0, 0, 0, y),
            BackgroundColor3 = T.c1,
            Text = txt,
            TextColor3 = T.tx,
            Font = T.bold,
            TextSize = 9,
            AutoButtonColor = false,
            Parent = rightBox,
        })
        Corner(7).Parent = b
        Stroke(T.inn, 1).Parent = b
        Bind(b.MouseButton1Click, cb)
        return b
    end

    actionBtn("观察 (Observe)", 58, function()
        if State.radarSelected and State.radarSelected.Character then
            local hum = State.radarSelected.Character:FindFirstChildOfClass("Humanoid")
            if Cam then
                pcall(function()
                    Cam.CameraSubject = hum or State.radarSelected.Character
                end)
            end
            Notify("观察", "正在观察手打玩家: " .. State.radarSelected.Name, 2, T.cy)
        else
            Notify("观察", "请先在下方选择玩家", 1.4, T.orange)
        end
    end)
    actionBtn("透视 (ESP 标记)", 92, function()
        State.radarESP = not State.radarESP
        if not State.radarESP then
            RadarEngine.ClearESP()
        end
        Notify("透视标记", State.radarESP and "已开启周围玩家高亮" or "已关闭", 1.4, T.cy)
    end)
    actionBtn("复制用户名", 126, function()
        if State.radarSelected and setclip then
            pcall(function()
                setclip(State.radarSelected.Name)
            end)
            Notify("复制", "已复制: @" .. State.radarSelected.Name, 1.4, T.gr)
        else
            Notify("复制", "未选择玩家或缺少剪贴板权限", 1.4, T.orange)
        end
    end)
    actionBtn("锁定/解锁选择", 160, function()
        State.radarLock = not State.radarLock
        Notify("雷达锁定", State.radarLock and "已锁定选择" or "已解锁选择", 1.2, T.pu)
    end)

    AddInputBox(p, "搜索玩家名称", "输入名字过滤...", State.radarSearch, function(txt)
        State.radarSearch = txt
        RadarEngine.Update()
    end)
    AddDropdown(p, "排序方式", {"距离", "名称"}, State.radarSort, function(opt)
        State.radarSort = opt
        RadarEngine.Update()
    end)

    AddSection(p, "玩家列表 · 实时距离排序")
    local listHolder = New("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Parent = p,
    })
    New("UIListLayout", {
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = listHolder,
    })
    RadarEngine.listHolder = listHolder

    local radarAcc = MakeAccumulator(1 / Perf.RadarHz)
    task.spawn(function()
        while AT_ALIVE and radarCard.Parent do
            local dt = RS.Heartbeat:Wait()
            if Window.Visible and radarAcc(dt) then
                SafeCall("RadarUpdate", RadarEngine.Update)
            end
        end
    end)
end

--====================================================================
-- [40] 注册主标签页
--====================================================================
AddMainTab(
    "音乐大厅",
    1,
    {
        bg = {24, 32, 58},
        gl = {60, 180, 255},
        kind = "music",
    },
    BuildMusicPage
)
AddMainTab(
    "3D 展示",
    2,
    {
        bg = {26, 34, 64},
        gl = {120, 90, 255},
        kind = "3d",
    },
    Build3DPage
)
AddMainTab(
    "视频测试",
    3,
    {
        bg = {30, 38, 64},
        gl = {50, 200, 255},
        kind = "video",
    },
    BuildVideoPage
)
AddMainTab(
    "音频测试",
    4,
    {
        bg = {24, 44, 52},
        gl = {50, 220, 210},
        kind = "audio",
    },
    BuildAudioPage
)
AddMainTab(
    "爸爸的雷达",
    5,
    {
        bg = {26, 52, 76},
        gl = {60, 190, 255},
        kind = "radar",
    },
    BuildRadarPage
)

--====================================================================
-- [41] 子 UI 设置面板（点击左下角 > 进入）
--====================================================================
local SubPanel

do
    local function BuildSub()
        local sTop = New("Frame", {
            Size = UDim2.new(1, 0, 0, 54),
            BackgroundTransparency = 1,
            Parent = SubView,
        })
        New("Frame", {
            Size = UDim2.new(1, -16, 0, 1),
            Position = UDim2.new(0, 8, 1, -1),
            BackgroundColor3 = T.soft,
            BorderSizePixel = 0,
            Parent = sTop,
        })
        local backBtn = New("TextButton", {
            Size = UDim2.fromOffset(32, 32),
            Position = UDim2.new(0, 12, 0.5, -16),
            BackgroundColor3 = T.c1,
            Text = "<",
            TextColor3 = T.tx,
            Font = T.bold,
            TextSize = 15,
            AutoButtonColor = false,
            Parent = sTop,
        })
        Corner(8).Parent = backBtn
        Stroke(T.soft, 1).Parent = backBtn
        local logoB = New("Frame", {
            Size = UDim2.fromOffset(32, 32),
            Position = UDim2.new(0, 52, 0.5, -16),
            BackgroundColor3 = T.inp,
            Parent = sTop,
        })
        Corner(8).Parent = logoB
        Stroke(T.acc, 1.2).Parent = logoB
        GenImg(logoB, "at_logo_sub", UDim2.fromScale(1, 1), Gen.logo, 48, 48)
        New("TextLabel", {
            Size = UDim2.new(0, 120, 0, 16),
            Position = UDim2.new(0, 92, 0, 9),
            BackgroundTransparency = 1,
            Text = "设置面板",
            TextColor3 = T.lt,
            Font = T.bold,
            TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = sTop,
        })
        New("TextLabel", {
            Size = UDim2.new(0, 220, 0, 12),
            Position = UDim2.new(0, 92, 0, 28),
            BackgroundTransparency = 1,
            Text = "AT团队 · 个性化与雷达设置",
            TextColor3 = T.mute,
            Font = T.font,
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = sTop,
        })

        local sSide = New("Frame", {
            Size = UDim2.new(0, 132, 1, -54),
            Position = UDim2.new(0, 0, 0, 54),
            BackgroundTransparency = 1,
            Parent = SubView,
        })
        local subPages = {}
        local sContent = New("Frame", {
            Size = UDim2.new(1, -144, 1, -64),
            Position = UDim2.new(0, 140, 0, 60),
            BackgroundTransparency = 1,
            Parent = SubView,
        })

        local function AddSubTab(name, order, cb)
            local b = New("TextButton", {
                Size = UDim2.new(1, -12, 0, 42),
                Position = UDim2.new(0, 6, 0, order * 46),
                BackgroundColor3 = T.c1,
                BackgroundTransparency = 0.22,
                Text = name,
                TextColor3 = T.dim,
                Font = T.font,
                TextSize = 11,
                AutoButtonAutoColor = false,
                AutoButtonColor = false,
                Parent = sSide,
            })
            Corner(9).Parent = b
            local pg = New("ScrollingFrame", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ScrollBarThickness = 2,
                ScrollBarImageColor3 = T.out,
                CanvasSize = UDim2.new(),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                Visible = false,
                Parent = sContent,
            })
            New("UIListLayout", {
                Padding = UDim.new(0, 8),
                SortOrder = Enum.SortOrder.LayoutOrder,
                Parent = pg,
            })
            Pad(4).Parent = pg
            cb(pg)
            subPages[name] = {
                btn = b,
                pg = pg,
            }
            Bind(b.MouseButton1Click, function()
                for n, d in pairs(subPages) do
                    local act = (n == name)
                    d.pg.Visible = act
                    d.btn.TextColor3 = act and T.tx or T.dim
                    d.btn.BackgroundTransparency = act and 0.05 or 0.22
                end
            end)
            return pg
        end

        -- [41.1] 玩家显示 / 爸爸的雷达
        AddSubTab("玩家显示", 0, function(pg)
            New("TextLabel", {
                Size = UDim2.new(1, 0, 0, 22),
                BackgroundTransparency = 1,
                Text = "玩家显示 · 爸爸的雷达 (手打玩家)",
                TextColor3 = T.lt,
                Font = T.bold,
                TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Left,
                Parent = pg,
            })
            BuildRadarPage(pg)
        end)

        -- [41.2] UI 设置
        AddSubTab("UI设置", 1, function(pg)
            New("TextLabel", {
                Size = UDim2.new(1, 0, 0, 22),
                BackgroundTransparency = 1,
                Text = "UI设置 · 基础与外观设置",
                TextColor3 = T.lt,
                Font = T.bold,
                TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Left,
                Parent = pg,
            })
            local keyRow = AddCard(pg, 44)
            Pad(0, 0, 0, 12, 12).Parent = keyRow
            New("TextLabel", {
                Size = UDim2.new(0.5, 0, 1, 0),
                BackgroundTransparency = 1,
                Text = "菜单绑定键",
                TextColor3 = T.dim,
                Font = T.font,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                Parent = keyRow,
            })
            New("TextLabel", {
                Size = UDim2.new(0.45, 0, 1, 0),
                Position = UDim2.new(0.55, 0, 0, 0),
                BackgroundTransparency = 1,
                Text = "RightShift",
                TextColor3 = T.tx,
                Font = T.bold,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Right,
                Parent = keyRow,
            })
            AddToggle(pg, "文字渐变", State.textGrad, function(st)
                State.textGrad = st
            end)
            AddToggle(pg, "自定义光标", State.customCursor, function(st)
                State.customCursor = st
            end)
            AddToggle(pg, "紧凑侧栏", State.compactSide, function(st)
                State.compactSide = st
                Side.Size = st and UDim2.new(0, 88, 1, 0) or UDim2.new(0, 130, 1, 0)
            end)
            AddDropdown(
                pg,
                "颜色预设",
                {"默认深蓝", "极夜紫", "赛博青"},
                State.colorPreset,
                function(opt)
                    State.colorPreset = opt
                    Notify("UI设置", "颜色预设: " .. opt, 1.5, T.cy)
                end
            )
            local names = {}
            for _, st in ipairs(BorderStyles) do
                table.insert(names, st.name)
            end
            AddDropdown(pg, "边框风格", names, BorderStyles[State.border].name, function(opt)
                for i, st in ipairs(BorderStyles) do
                    if st.name == opt then
                        ApplyBorder(i)
                        Notify("边框风格", "已切换: " .. opt, 1.5, T.cy)
                        break
                    end
                end
            end)
            AddSlider(pg, "动画全局速度", 10, 300, 100, function(v)
                Perf.AnimSpeed = v / 100
            end)
            AddSlider(pg, "特效粒子上限", 10, 60, Perf.FXMax, function(v)
                Perf.FXMax = v
            end)
            AddToggle(pg, "低功耗模式", Perf.LowPower, function(st)
                Perf.LowPower = st
                Perf.FXMax = st and 16 or 34
                Notify("性能", st and "已开启低功耗模式" or "已关闭低功耗模式", 1.5, T.pu)
            end)
            AddToggle(pg, "自动清理死连接", Perf.AutoClean, function(st)
                Perf.AutoClean = st
            end)
        end)

        -- [41.3] 特效设置（9宫格自动实时预览）
        AddSubTab("特效设置", 2, function(pg)
            New("TextLabel", {
                Size = UDim2.new(1, 0, 0, 22),
                BackgroundTransparency = 1,
                Text = "特效设置 · 选择视觉效果（自动实时预览）",
                TextColor3 = T.lt,
                Font = T.bold,
                TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Left,
                Parent = pg,
            })
            local grid = New("Frame", {
                Size = UDim2.new(1, 0, 0, 440),
                BackgroundTransparency = 1,
                Parent = pg,
            })
            New("UIGridLayout", {
                CellSize = UDim2.new(0.315, 0, 0, 135),
                CellPadding = UDim.new(0.015, 0),
                SortOrder = Enum.SortOrder.LayoutOrder,
                Parent = grid,
            })
            for i, fx in ipairs(FXList) do
                local card = Dual({
                    Size = UDim2.new(1, 0, 1, 0),
                    BackgroundTransparency = 0.06,
                    Parent = grid,
                }, T.c1, T.c2, 10, T.soft, fx.color)
                card.LayoutOrder = i
                local preview = New("Frame", {
                    Size = UDim2.new(1, -14, 0, 88),
                    Position = UDim2.new(0, 7, 0, 7),
                    BackgroundColor3 = Color3.fromRGB(8, 10, 18),
                    ClipsDescendants = true,
                    Parent = card,
                })
                Corner(7).Parent = preview
                Stroke(fx.color, 1.4).Parent = preview
                New("TextLabel", {
                    Size = UDim2.new(1, -14, 0, 20),
                    Position = UDim2.new(0, 7, 1, -26),
                    BackgroundTransparency = 1,
                    Text = fx.name,
                    TextColor3 = T.tx,
                    Font = T.bold,
                    TextSize = 10,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent = card,
                })
                if fx.mode == "code" then
                    for k = 1, 4 do
                        local c = New("TextLabel", {
                            Size = UDim2.fromOffset(16, 14),
                            BackgroundTransparency = 1,
                            Text = ({"ア", "11", "ヤ", "#"})[k],
                            TextColor3 = fx.color,
                            Font = T.code,
                            TextSize = 10,
                            Position = UDim2.new(k * 0.2, 0, 0, 0),
                            Parent = preview,
                        })
                        task.spawn(function()
                            while c.Parent and AT_ALIVE do
                                c.Position = UDim2.new(c.Position.X.Scale, 0, (os.clock() * 0.6 + k * 0.25) % 1, 0)
                                RS.RenderStepped:Wait()
                            end
                        end)
                    end
                elseif fx.mode == "rain" then
                    for k = 1, 6 do
                        local l = New("Frame", {
                            Size = UDim2.fromOffset(2, 10),
                            BackgroundColor3 = fx.color,
                            BackgroundTransparency = 0.3,
                            Rotation = 16,
                            Position = UDim2.new(k / 6, 0, 0, 0),
                            BorderSizePixel = 0,
                            Parent = preview,
                        })
                        task.spawn(function()
                            while l.Parent and AT_ALIVE do
                                l.Position = UDim2.new(l.Position.X.Scale, 0, (os.clock() * 1.1 + k * 0.2) % 1, 0)
                                RS.RenderStepped:Wait()
                            end
                        end)
                    end
                elseif fx.mode == "petal" then
                    for k = 1, 5 do
                        local p0 = New("Frame", {
                            Size = UDim2.fromOffset(6, 4),
                            BackgroundColor3 = fx.color,
                            Position = UDim2.new(k / 5, 0, 0, 0),
                            BorderSizePixel = 0,
                            Parent = preview,
                        })
                        Corner(3).Parent = p0
                        task.spawn(function()
                            while p0.Parent and AT_ALIVE do
                                p0.Position = UDim2.new(p0.Position.X.Scale, 0, (os.clock() * 0.5 + k * 0.2) % 1, 0)
                                p0.Rotation = os.clock() * 60
                                RS.RenderStepped:Wait()
                            end
                        end)
                    end
                elseif fx.mode == "star" then
                    for k = 1, 8 do
                        local s = New("Frame", {
                            Size = UDim2.fromOffset(3, 3),
                            BackgroundColor3 = fx.color,
                            Position = UDim2.new((k * 0.17) % 0.9, 0, (k * 0.29) % 0.85, 0),
                            BorderSizePixel = 0,
                            Parent = preview,
                        })
                        Corner(2).Parent = s
                        task.spawn(function()
                            while s.Parent and AT_ALIVE do
                                s.BackgroundTransparency = 0.2 + 0.6 * math.abs(math.sin(os.clock() * 2 + k))
                                RS.RenderStepped:Wait()
                            end
                        end)
                    end
                elseif fx.mode == "snow" then
                    for k = 1, 6 do
                        local f = New("TextLabel", {
                            Size = UDim2.fromOffset(10, 10),
                            BackgroundTransparency = 1,
                            Text = "❄",
                            TextColor3 = T.tx,
                            TextSize = 9,
                            Position = UDim2.new(k / 6, 0, 0, 0),
                            Parent = preview,
                        })
                        task.spawn(function()
                            while f.Parent and AT_ALIVE do
                                f.Position = UDim2.new(f.Position.X.Scale, 0, (os.clock() * 0.4 + k * 0.2) % 1, 0)
                                RS.RenderStepped:Wait()
                            end
                        end)
                    end
                elseif fx.mode == "error" then
                    for k = 1, 3 do
                        local bar = New("Frame", {
                            Size = UDim2.new(0.35, 0, 0, 2),
                            BackgroundColor3 = (k % 2 == 0) and T.pk or T.cy,
                            Position = UDim2.new(0.1 * k, 0, 0.25 * k, 0),
                            BorderSizePixel = 0,
                            Parent = preview,
                        })
                        task.spawn(function()
                            while bar.Parent and AT_ALIVE do
                                bar.Position = UDim2.new(math.random() * 0.5, 0, math.random() * 0.7, 0)
                                task.wait(0.16)
                            end
                        end)
                    end
                elseif fx.mode == "firefly" then
                    for k = 1, 5 do
                        local f = New("Frame", {
                            Size = UDim2.fromOffset(5, 5),
                            BackgroundColor3 = fx.color,
                            Position = UDim2.new(k / 5, 0, (k * 0.2) % 1, 0),
                            BorderSizePixel = 0,
                            Parent = preview,
                        })
                        Corner(3).Parent = f
                        task.spawn(function()
                            while f.Parent and AT_ALIVE do
                                f.Position = UDim2.new(
                                    clamp(f.Position.X.Scale + math.sin(os.clock() + k) * 0.004, 0, 0.95),
                                    0,
                                    clamp(f.Position.Y.Scale + math.cos(os.clock() + k) * 0.004, 0, 0.95),
                                    0
                                )
                                RS.RenderStepped:Wait()
                            end
                        end)
                    end
                elseif fx.mode == "grid" then
                    for k = 1, 3 do
                        local ln = New("Frame", {
                            Size = UDim2.new(1, 0, 0, 1),
                            Position = UDim2.new(0, 0, k / 4, 0),
                            BackgroundColor3 = fx.color,
                            BackgroundTransparency = 0.6,
                            BorderSizePixel = 0,
                            Parent = preview,
                        })
                        local lv = New("Frame", {
                            Size = UDim2.new(0, 1, 1, 0),
                            Position = UDim2.new(k / 4, 0, 0, 0),
                            BackgroundColor3 = fx.color,
                            BackgroundTransparency = 0.6,
                            BorderSizePixel = 0,
                            Parent = preview,
                        })
                    end
                elseif fx.mode == "meteor" then
                    for k = 1, 4 do
                        local m0 = New("Frame", {
                            Size = UDim2.fromOffset(20, 2),
                            BackgroundColor3 = fx.color,
                            Rotation = 25,
                            Position = UDim2.new(k / 5, 0, 0, 0),
                            BorderSizePixel = 0,
                            Parent = preview,
                        })
                        task.spawn(function()
                            while m0.Parent and AT_ALIVE do
                                m0.Position = UDim2.new(
                                    m0.Position.X.Scale - 0.008,
                                    0,
                                    (os.clock() * 0.8 + k * 0.2) % 1,
                                    0
                                )
                                RS.RenderStepped:Wait()
                            end
                        end)
                    end
                end
                Bind(card.InputBegan, function(inp)
                    local it = inp.UserInputType
                    if it == Enum.UserInputType.MouseButton1 or it == Enum.UserInputType.Touch then
                        if State.fx == fx.name then
                            SpawnUIFX("off")
                            Notify("特效设置", "已关闭特效", 1.2, T.dim)
                        else
                            SpawnUIFX(fx.name)
                            Notify("特效设置", "已启用: " .. fx.name, 1.5, fx.color)
                        end
                    end
                end)
            end
            AddCard(pg, 36)
            New("TextLabel", {
                Size = UDim2.new(1, 0, 0, 20),
                BackgroundTransparency = 1,
                Text = "提示：再次点击当前特效卡片可关闭特效。",
                TextColor3 = T.mute,
                Font = T.font,
                TextSize = 9,
                TextXAlignment = Enum.TextXAlignment.Left,
                Parent = pg,
            })
        end)

        -- [41.4] 头衔设置
        AddSubTab("头衔设置", 3, function(pg)
            New("TextLabel", {
                Size = UDim2.new(1, 0, 0, 22),
                BackgroundTransparency = 1,
                Text = "头衔设置 · 自定义头顶卡片样式",
                TextColor3 = T.lt,
                Font = T.bold,
                TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Left,
                Parent = pg,
            })
            AddToggle(pg, "显示头顶头衔牌 (自己)", State.titleShow, function(st)
                State.titleShow = st
                if st then
                    Notify("头衔", "已开启头顶头衔牌", 1.5, T.cy)
                else
                    Notify("头衔", "已隐藏头顶头衔牌", 1.5, T.dim)
                end
            end)
            AddDropdown(pg, "头衔样式", TitleStyles, State.titleStyle, function(o)
                State.titleStyle = o
                Notify("头衔样式", o, 1.2, T.cy)
            end)
            AddDropdown(pg, "动态效果", TitleDynamics, State.titleDyn, function(o)
                State.titleDyn = o
                Notify("动态效果", o, 1.2, T.cy)
            end)
            AddDropdown(pg, "附加特效", TitleFxList, State.titleFx, function(o)
                State.titleFx = o
                Notify("特效", o, 1.2, T.cy)
            end)
            AddCard(pg, 36)
        end)

        local function Open(tabName)
            if tabName then
                State.curSub = tabName
            end
            local d = subPages[State.curSub] or subPages["UI设置"]
            if d then
                for n, x in pairs(subPages) do
                    local act = (n == State.curSub)
                    x.pg.Visible = act
                    x.btn.TextColor3 = act and T.tx or T.dim
                    x.btn.BackgroundTransparency = act and 0.05 or 0.22
                end
            end
        end

        Bind(backBtn.MouseButton1Click, function()
            SubView.Visible = false
            MainView.Visible = true
        end)

        return {
            Open = Open,
        }
    end
    SubPanel = BuildSub()
end

Bind(BottomUser.MouseButton1Click, function()
    SubView.Visible = true
    MainView.Visible = false
    if SubPanel and SubPanel.Open then
        SubPanel.Open("UI设置")
    end
end)

--====================================================================
-- [42] 配置列表弹窗
--====================================================================
local ConfigPop = Dual({
    Size = UDim2.fromOffset(290, 112),
    Position = UDim2.new(0.5, 0, 0.14, 0),
    AnchorPoint = Vector2.new(0.5, 0),
    BackgroundTransparency = 0.04,
    Visible = false,
    ZIndex = 80,
    Parent = Window,
}, T.c1, T.c2, 12, T.out, T.inn)

New("TextLabel", {
    Size = UDim2.fromOffset(70, 18),
    Position = UDim2.new(0, 12, 0, 8),
    BackgroundTransparency = 1,
    Text = "配置列表",
    TextColor3 = T.tx,
    Font = T.bold,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 81,
    Parent = ConfigPop,
})
local nameBox = New("TextBox", {
    Size = UDim2.fromOffset(136, 22),
    Position = UDim2.new(0, 84, 0, 6),
    BackgroundColor3 = T.inp,
    PlaceholderText = "配置名称...",
    PlaceholderColor3 = T.mute,
    Text = "",
    TextColor3 = T.tx,
    Font = T.font,
    TextSize = 10,
    ZIndex = 81,
    Parent = ConfigPop,
})
Corner(6).Parent = nameBox
Stroke(T.soft, 1).Parent = nameBox
local addCfg = New("TextButton", {
    Size = UDim2.fromOffset(24, 24),
    Position = UDim2.new(1, -34, 0, 5),
    BackgroundColor3 = T.acc,
    Text = "+",
    TextColor3 = T.tx,
    Font = T.bold,
    TextSize = 15,
    ZIndex = 81,
    Parent = ConfigPop,
})
Corner(6).Parent = addCfg

local cfgListHolder = New("ScrollingFrame", {
    Size = UDim2.new(1, -16, 0, 54),
    Position = UDim2.new(0, 8, 0, 44),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 2,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.Y,
    ZIndex = 81,
    Parent = ConfigPop,
})
New("UIListLayout", {
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder,
    Parent = cfgListHolder,
})

local function RefreshConfigList()
    for _, ch in ipairs(cfgListHolder:GetChildren()) do
        if ch:IsA("Frame") then
            SafeDestroy(ch)
        end
    end
    local ord = 0
    for cname in pairs(ConfigDB) do
        ord = ord + 1
        local row = New("Frame", {
            Size = UDim2.new(1, 0, 0, 42),
            BackgroundColor3 = T.inp,
            LayoutOrder = ord,
            ZIndex = 81,
            Parent = cfgListHolder,
        })
        Corner(8).Parent = row
        Stroke(T.soft, 1).Parent = row
        New("TextLabel", {
            Size = UDim2.fromOffset(110, 16),
            Position = UDim2.new(0, 10, 0.5, -8),
            BackgroundTransparency = 1,
            Text = cname,
            TextColor3 = (cname == State.cfgName) and T.acc or T.tx,
            Font = T.font,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 81,
            Parent = row,
        })
        local delBtn = New("TextButton", {
            Size = UDim2.fromOffset(26, 22),
            Position = UDim2.new(1, -96, 0.5, -11),
            BackgroundTransparency = 1,
            Text = "🗑",
            TextColor3 = T.dim,
            TextSize = 11,
            ZIndex = 81,
            Parent = row,
        })
        local renBtn = New("TextButton", {
            Size = UDim2.fromOffset(26, 22),
            Position = UDim2.new(1, -66, 0.5, -11),
            BackgroundTransparency = 1,
            Text = "✎",
            TextColor3 = T.dim,
            TextSize = 11,
            ZIndex = 81,
            Parent = row,
        })
        local expBtn = New("TextButton", {
            Size = UDim2.fromOffset(26, 22),
            Position = UDim2.new(1, -36, 0.5, -11),
            BackgroundTransparency = 1,
            Text = "⇥",
            TextColor3 = T.dim,
            TextSize = 11,
            ZIndex = 81,
            Parent = row,
        })
        Bind(row.InputBegan, function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 then
                State.cfgName = cname
                ActiveConfig = ConfigDB[cname]
                cfgLbl.Text = cname
                Notify("配置列表", "已切换配置: " .. cname, 1.5, T.cy)
                RefreshConfigList()
            end
        end)
        Bind(delBtn.MouseButton1Click, function()
            if cname == "默认配置" then
                Notify("配置列表", "默认配置不可删除", 1.2, T.rd)
                return
            end
            ConfigDB[cname] = nil
            if State.cfgName == cname then
                State.cfgName = "默认配置"
                cfgLbl.Text = "默认配置"
            end
            RefreshConfigList()
            Notify("配置列表", "已删除配置: " .. cname, 1.2, T.rd)
        end)
        Bind(renBtn.MouseButton1Click, function()
            local nn = nameBox.Text
            if nn == "" then
                Notify("配置列表", "请先在输入框输入新名称", 1.5, T.orange)
                return
            end
            ConfigDB[nn] = ConfigDB[cname]
            if cname ~= "默认配置" then
                ConfigDB[cname] = nil
            end
            if State.cfgName == cname then
                State.cfgName = nn
                cfgLbl.Text = nn
            end
            nameBox.Text = ""
            RefreshConfigList()
            Notify("配置列表", "已重命名为: " .. nn, 1.5, T.gr)
        end)
        Bind(expBtn.MouseButton1Click, function()
            SaveConfigToFile(cname)
            Notify("配置列表", "已导出配置: " .. cname, 1.5, T.cy)
        end)
    end
end
RefreshConfigList()

Bind(addCfg.MouseButton1Click, function()
    local nm = nameBox.Text ~= "" and nameBox.Text or ("配置_" .. tostring(#ConfigDB + 1))
    ConfigDB[nm] = BuildDefaultConfig()
    nameBox.Text = ""
    RefreshConfigList()
    Notify("配置列表", "已创建配置: " .. nm, 1.5, T.gr)
end)

Bind(CfgBtn.MouseButton1Click, function()
    ConfigPop.Visible = not ConfigPop.Visible
    if ConfigPop.Visible then
        RefreshConfigList()
    end
end)

--====================================================================
-- [43] 快捷键与全局守护
--====================================================================
Bind(UIS.InputBegan, function(inp, gp)
    if gp then
        return
    end
    if inp.KeyCode == State.menuKey then
        if Window.Visible then
            MinimizeToDock()
        else
            RestoreFromDock()
        end
    end
end)

--====================================================================
-- [44] 性能监测与自动清理循环
--====================================================================
local StatsCard = AddCard(MainPages["音乐大厅"], 48)
Pad(10, 6, 6, 12, 12).Parent = StatsCard
local statsLbl = New("TextLabel", {
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundTransparency = 1,
    Text = "FPS: 60 | Ping: 0ms | 版本: " .. AT_VERSION,
    TextColor3 = T.dim,
    Font = T.font,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = StatsCard,
})

task.spawn(function()
    while AT_ALIVE do
        local dt = RS.Heartbeat:Wait()
        FrameCounter = FrameCounter + 1
        local now = os.clock()
        if now - LastFpsTime >= 1 then
            CurrentFPS = math.floor(FrameCounter / math.max(now - LastFpsTime, 0.001))
            FrameCounter = 0
            LastFpsTime = now
            pcall(function()
                CurrentPing = math.floor(LP:GetNetworkPing() * 1000)
            end)
            if Perf.ShowStats and statsLbl.Parent then
                local up = math.floor(now - AT_START_TIME)
                statsLbl.Text = string.format(
                    "FPS: %d | Ping: %dms | 运行: %ds | 错误保护: %d | 特效: %s",
                    CurrentFPS,
                    CurrentPing,
                    up,
                    ErrorCount,
                    State.fx
                )
            end
        end
        if Perf.AutoClean and now - LastCleanupTime >= CleanupInterval then
            LastCleanupTime = now
            SafeCall("AutoClean", function()
                CleanupDeadConnections()
                if RadarEngine.espHighlights and #RadarEngine.espHighlights > 64 then
                    RadarEngine.ClearESP()
                end
            end)
        end
        -- ESP 高亮同步
        if State.radarESP and Window.Visible and CurrentFPS > 5 then
            SafeCall("ESPUpdate", function()
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr ~= LP and plr.Character then
                        local ch = plr.Character
                        if not ch:FindFirstChild("ATHighlight") then
                            local hl = Instance.new("Highlight")
                            hl.Name = "ATHighlight"
                            hl.FillColor = T.cy
                            hl.OutlineColor = T.tx
                            hl.FillTransparency = 0.65
                            hl.OutlineSize = 1.5
                            hl.Parent = ch
                            table.insert(RadarEngine.espHighlights, hl)
                        end
                    end
                end
            end)
        end
        -- 低功耗降频保护
        if Perf.LowPower then
            task.wait(0.03)
        end
    end
end)

--====================================================================
-- [45] 清理与销毁接口
--====================================================================
local API = {}
API.Version = AT_VERSION

function API.Destroy()
    if not AT_ALIVE then
        return
    end
    AT_ALIVE = false
    SafeCall("Destroy", function()
        DisconnectAll()
        ClearFXNodes()
        MusicEngine.Stop()
        AudioEngine.StopTest()
        RadarEngine.ClearESP()
        View3DEngine.running = false
        for _, hl in pairs(RadarEngine.espHighlights) do
            SafeDestroy(hl)
        end
        SafeDestroy(Gui)
    end)
    if getgenv then
        getgenv()[AT_GUARD_KEY] = nil
    end
end

function API.Minimize()
    MinimizeToDock()
end

function API.Restore()
    RestoreFromDock()
end

function API.SetBorder(idx)
    ApplyBorder(idx)
end

function API.SetEffect(name)
    SpawnUIFX(name)
end

function API.PlayForget()
    MusicEngine.Play(1)
end

function API.GetErrors()
    return ErrorLog
end

if getgenv then
    getgenv()[AT_GUARD_KEY] = API
end

--====================================================================
-- [46] 启动初始化与自检
--====================================================================
SafeCall("BootInit", function()
    ApplyBorder(State.border)
    SelectMainPage("音乐大厅")
    UpdateViewport()
    Window.Position = ClampUDim2(Window.Position, Window.Size)
end)

Bind(Cam:GetPropertyChangedSignal("ViewportSize"), function()
    UpdateViewport()
    Window.Position = ClampUDim2(Window.Position, Window.Size)
end)

Notify("AT脚本 | AT团队", "超级终极防崩版已加载 · Forget(躲闪摇) / 3D / 视频 / 音频 / 雷达已就绪", 4, T.acc)

return API