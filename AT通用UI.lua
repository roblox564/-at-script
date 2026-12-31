--!nocheck
-- =========================================================================
-- AT SCRIPT · 通用暗黑液态玻璃 UI 完整版
-- 结构：左上角机甲 Logo + 脚本信息 + 大服务器发光方块卡 + LIBRARY + 开发信息预留
-- 功能：折叠胶囊内包含 飞行 / 滑动+输入速度 / 夜视 / NPC透视 / 玩家透视 / 防摔
-- 适配：手机居中自适应 / 可拖拽 / 无音乐条 / 无外链
-- =========================================================================

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
repeat task.wait() until workspace.CurrentCamera
local camera = workspace.CurrentCamera

-- =========================================================================
-- 1. 主题与图标系统（纯代码自绘）
-- =========================================================================
local Theme = {
	Bg       = Color3.fromRGB(6, 8, 13),
	Panel    = Color3.fromRGB(12, 16, 24),
	Card     = Color3.fromRGB(18, 24, 36),
	Card2    = Color3.fromRGB(25, 33, 50),
	Input    = Color3.fromRGB(8, 11, 18),
	Text     = Color3.fromRGB(242, 248, 255),
	Sub      = Color3.fromRGB(168, 190, 224),
	Muted    = Color3.fromRGB(102, 122, 152),
	Accent   = Color3.fromRGB(112, 222, 255),
	Accent2  = Color3.fromRGB(32, 124, 240),
	Pink     = Color3.fromRGB(255, 96, 132),
	Green    = Color3.fromRGB(68, 232, 160),
	Red      = Color3.fromRGB(255, 106, 128),
	Stroke   = Color3.fromRGB(136, 196, 245),
	Fast     = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Norm     = TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
	Smooth   = TweenInfo.new(0.30, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
}

local function corner(i, r)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = i; return c
end
local function stroke(i, col, tr, th)
	local s = Instance.new("UIStroke"); s.Color = col or Theme.Stroke
	s.Transparency = tr or 0.75; s.Thickness = th or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = i; return s
end
local function grad(i, rot, cols, trs)
	local g = Instance.new("UIGradient"); g.Rotation = rot or 145
	g.Color = cols; if trs then g.Transparency = trs end; g.Parent = i; return g
end
local function tw(i, info, props)
	local t = TweenService:Create(i, info, props); t:Play(); return t
end
local function label(p, pos, size, text, ts, col, bold, align)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1; l.Position = pos; l.Size = size
	l.Font = bold and Enum.Font.GothamBold or Enum.Font.GothamMedium
	l.TextSize = ts or 12; l.TextColor3 = col or Theme.Text; l.Text = text or ""
	l.TextXAlignment = align or Enum.TextXAlignment.Left; l.ZIndex = 22; l.Parent = p
	return l
end
local function glass(p, pos, size, opts)
	opts = opts or {}
	local f = Instance.new("Frame")
	f.BackgroundColor3 = opts.Color or Theme.Card
	f.BackgroundTransparency = opts.Transparency or 0.18
	f.BorderSizePixel = 0; f.Position = pos; f.Size = size
	f.ZIndex = opts.ZIndex or 18; f.Parent = p
	corner(f, opts.Radius or 14)
	stroke(f, opts.StrokeColor or Theme.Stroke, opts.StrokeTrans or 0.72, opts.StrokeThick or 1)
	if opts.Highlight ~= false then
		local hl = Instance.new("Frame")
		hl.BackgroundColor3 = Theme.Accent
		hl.BackgroundTransparency = 0.84; hl.BorderSizePixel = 0
		hl.Position = UDim2.fromOffset(6, 1); hl.Size = UDim2.new(1, -12, 0, 1)
		hl.ZIndex = (opts.ZIndex or 18) + 1; hl.Active = false; hl.Parent = f
		corner(hl, 999)
		-- 顶部高光带渐变：左亮右淡，模拟光源来自左上
		grad(hl, 0, ColorSequence.new({
			ColorSequenceKeypoint.new(0, Theme.Text),
			ColorSequenceKeypoint.new(1, Theme.Accent),
		}), NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(1, 0.7),
		}))
	end
	return f
end

-- =========================================================================
-- 1.5 玻璃拟态交互细节（按压回弹 / 光泽扫过 / 卡片投影 / 错落入场）
-- =========================================================================
-- 按压弹性缩放 + 点击时光泽从左扫到右
local function pressFX(btn)
	local sc = Instance.new("UIScale"); sc.Parent = btn
	btn.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			tw(sc, Theme.Fast, { Scale = 0.94 })
		end
	end)
	btn.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			tw(sc, Theme.Norm, { Scale = 1 })
		end
	end)
	btn.ClipsDescendants = true
	local sheen = Instance.new("Frame")
	sheen.BackgroundColor3 = Theme.Text; sheen.BackgroundTransparency = 1
	sheen.BorderSizePixel = 0; sheen.AnchorPoint = Vector2.new(0.5, 0.5)
	sheen.Position = UDim2.new(-0.6, 0, 0.5, 0); sheen.Size = UDim2.new(0.35, 0, 2.6, 0)
	sheen.Rotation = 16; sheen.ZIndex = (btn.ZIndex or 20) + 3; sheen.Parent = btn
	grad(sheen, 90, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.Text),
		ColorSequenceKeypoint.new(1, Theme.Text),
	}), NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	}))
	local sweeping = false
	btn.MouseButton1Click:Connect(function()
		if sweeping then return end
		sweeping = true
		sheen.Position = UDim2.new(-0.6, 0, 0.5, 0)
		local t = TweenService:Create(sheen, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(1.6, 0, 0.5, 0) })
		t:Play()
		t.Completed:Connect(function()
			sheen.Position = UDim2.new(-0.6, 0, 0.5, 0); sweeping = false
		end)
	end)
	return btn
end

-- 卡片投影：主卡片下方柔和大圆角暗层，营造悬浮空间感
local function cardShadow(f, offset, delay)
	local sh = Instance.new("Frame")
	sh.BackgroundColor3 = Color3.new(0, 0, 0); sh.BackgroundTransparency = 1
	sh.BorderSizePixel = 0; sh.AnchorPoint = Vector2.new(0.5, 0.5)
	sh.Size = f.Size
	sh.Position = f.Position + UDim2.fromOffset(0, offset or 5)
	sh.ZIndex = (f.ZIndex or 18) - 1; sh.Parent = f.Parent
	corner(sh, 18)
	task.delay(delay or 0, function()
		if sh.Parent then tw(sh, Theme.Smooth, { BackgroundTransparency = 0.74 }) end
	end)
	return sh
end

-- 错落入场：卡片从下方 16px 上浮 + 淡入
local function enterFX(f, delay)
	local goalPos = f.Position
	local goalT = f.BackgroundTransparency
	f.Position = goalPos + UDim2.fromOffset(0, 16)
	f.BackgroundTransparency = 1
	task.delay(delay or 0, function()
		if f.Parent then
			tw(f, Theme.Smooth, { BackgroundTransparency = goalT, Position = goalPos })
		end
	end)
end

-- 玻璃反光层：对角白色微光，模拟玻璃表面反光（垫在内容之下）
local function glassSheen(f, radius)
	local s = Instance.new("Frame")
	s.BackgroundColor3 = Color3.new(1, 1, 1)
	s.BackgroundTransparency = 0.93
	s.BorderSizePixel = 0; s.Active = false
	s.Size = UDim2.fromScale(1, 1)
	s.ZIndex = (f.ZIndex or 18) + 1; s.Parent = f
	corner(s, radius or 16)
	grad(s, 120, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
	}), NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.45, 0.97),
		NumberSequenceKeypoint.new(1, 1),
	}))
	return s
end

local Icons = {}
local iconMap = setmetatable({}, { __mode = "k" })
local function ipart(root, col, z, cfg)
	local f = Instance.new("Frame")
	f.BackgroundColor3 = col; f.BorderSizePixel = 0; f.Active = false
	f.AnchorPoint = cfg.A or Vector2.new(0.5, 0.5)
	f.Position = cfg.P or UDim2.fromScale(0.5, 0.5)
	f.Size = cfg.S or UDim2.fromScale(0.2, 0.2)
	f.Rotation = cfg.R or 0; f.ZIndex = z; f.Parent = root
	if cfg.Rad then corner(f, 999) elseif cfg.C then corner(f, cfg.C) end
	return f
end
function Icons.create(parent, name, col, z)
	local c = col or Theme.Text; local zz = z or 24
	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1; root.Size = UDim2.fromScale(1, 1)
	root.Active = false; root.ZIndex = zz; root.Parent = parent
	local parts = {}
	local function P(cfg) local f = ipart(root, c, zz + 1, cfg); table.insert(parts, f); return f end
	if name == "home" then
		P({ S = UDim2.fromScale(0.42, 0.09), P = UDim2.fromScale(0.30, 0.40), R = -42, Rad = true })
		P({ S = UDim2.fromScale(0.42, 0.09), P = UDim2.fromScale(0.70, 0.40), R = 42, Rad = true })
		P({ S = UDim2.fromScale(0.40, 0.36), P = UDim2.fromScale(0.50, 0.64), C = 2 })
	elseif name == "close" then
		P({ S = UDim2.fromScale(0.46, 0.085), R = 45, Rad = true })
		P({ S = UDim2.fromScale(0.46, 0.085), R = -45, Rad = true })
	elseif name == "minus" then
		P({ S = UDim2.fromScale(0.46, 0.085), Rad = true })
	elseif name == "dock" then
		P({ S = UDim2.fromScale(0.34, 0.40), P = UDim2.fromScale(0.38, 0.50), C = 2 })
		P({ S = UDim2.fromScale(0.20, 0.08), P = UDim2.fromScale(0.68, 0.50), C = 1 })
	elseif name == "copy" then
		P({ S = UDim2.fromScale(0.36, 0.36), P = UDim2.fromScale(0.40, 0.40), C = 2 })
		P({ S = UDim2.fromScale(0.36, 0.36), P = UDim2.fromScale(0.60, 0.60), C = 2 })
	elseif name == "menu" then
		P({ S = UDim2.fromScale(0.46, 0.085), P = UDim2.fromScale(0.5, 0.30), Rad = true })
		P({ S = UDim2.fromScale(0.46, 0.085), P = UDim2.fromScale(0.5, 0.50), Rad = true })
		P({ S = UDim2.fromScale(0.46, 0.085), P = UDim2.fromScale(0.5, 0.70), Rad = true })
	elseif name == "shield" then
		P({ S = UDim2.fromScale(0.50, 0.16), P = UDim2.fromScale(0.5, 0.28), C = 2 })
		P({ S = UDim2.fromScale(0.42, 0.34), P = UDim2.fromScale(0.5, 0.54), C = 2 })
		P({ S = UDim2.fromScale(0.26, 0.14), P = UDim2.fromScale(0.5, 0.76), C = 2 })
	elseif name == "bolt" then
		P({ S = UDim2.fromScale(0.40, 0.10), P = UDim2.fromScale(0.56, 0.32), R = 26, Rad = true })
		P({ S = UDim2.fromScale(0.34, 0.10), P = UDim2.fromScale(0.44, 0.50), R = -24, Rad = true })
		P({ S = UDim2.fromScale(0.40, 0.10), P = UDim2.fromScale(0.42, 0.70), R = 26, Rad = true })
	elseif name == "gear" then
		for i = 0, 5 do
			local ang = i * 60
			local rad = math.rad(ang)
			P({ S = UDim2.fromScale(0.16, 0.11), P = UDim2.fromScale(0.5 + math.cos(rad) * 0.30, 0.5 + math.sin(rad) * 0.30), R = ang, Rad = true })
		end
		P({ S = UDim2.fromScale(0.46, 0.46), Rad = true })
	else
		P({ S = UDim2.fromScale(0.42, 0.42), Rad = true })
	end
	iconMap[root] = parts
	return root
end

-- =========================================================================
-- 2. 左上角 Logo（对齐参考图2：黑底 + ROBLOX 加粗蓝字 + 主标题渐变描边，圆润手搓无像素块）
-- =========================================================================
local AnimOn = true -- 动画总开关（设置页可控）

local function buildLogo(holderFrame, sizeX, sizeY, zBase)
	zBase = zBase or 30
	local root = Instance.new("Frame")
	root.BackgroundColor3 = Color3.fromRGB(14, 16, 15)
	root.BorderSizePixel = 0
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(sizeX, sizeY)
	root.ZIndex = zBase; root.Parent = holderFrame
	corner(root, math.max(6, math.floor(sizeY * 0.22)))

	-- 顶部 ROBLOX 加粗（蓝）
	local rob = label(root, UDim2.fromScale(0.5, 0.17), UDim2.fromScale(0.72, 0.2), "ROBLOX", math.max(7, math.floor(sizeY * 0.16)), Theme.Accent, true, Enum.TextXAlignment.Center)
	rob.Font = Enum.Font.GothamBlack
	rob.ZIndex = zBase + 2

	-- 两侧小故障短条（圆润细条）
	for _, d in ipairs({ {0.15, 0.21, -10}, {0.85, 0.21, 10} }) do
		local dash = Instance.new("Frame")
		dash.BackgroundColor3 = Theme.Accent; dash.BackgroundTransparency = 0.3
		dash.BorderSizePixel = 0; dash.AnchorPoint = Vector2.new(0.5, 0.5)
		dash.Position = UDim2.fromScale(d[1], d[2])
		dash.Size = UDim2.fromOffset(math.max(6, math.floor(sizeX * 0.07)), 2)
		dash.Rotation = d[3]; dash.ZIndex = zBase + 2; dash.Parent = root
		corner(dash, 999)
	end

	-- 主标题：AT脚本 多层描边 + 渐变填充
	local th = Instance.new("Frame")
	th.BackgroundTransparency = 1; th.AnchorPoint = Vector2.new(0.5, 0.5)
	th.Position = UDim2.fromScale(0.5, 0.60); th.Size = UDim2.fromScale(0.94, 0.52)
	th.Rotation = -4; th.ZIndex = zBase + 4; th.Parent = root

	local txt = "AT脚本"
	local fs = math.max(12, math.floor(sizeY * 0.34))
	for _, layer in ipairs({
		{ Theme.Accent, 0, math.max(2, sizeY * 0.08), zBase + 4, true },
		{ Color3.fromRGB(10, 12, 11), 0, math.max(1.5, sizeY * 0.05), zBase + 5, false },
	}) do
		local l = label(th, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), txt, fs, layer[1], true, Enum.TextXAlignment.Center)
		l.Font = Enum.Font.GothamBlack
		l.TextTransparency = layer[5] and 1 or 0
		l.ZIndex = layer[4]
		stroke(l, layer[1], layer[2], layer[3])
	end
	local fillTxt = label(th, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), txt, fs, Theme.Accent, true, Enum.TextXAlignment.Center)
	fillTxt.Font = Enum.Font.GothamBlack
	fillTxt.ZIndex = zBase + 7
	grad(fillTxt, 90, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(214, 246, 255)),
		ColorSequenceKeypoint.new(0.5, Theme.Accent),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(56, 132, 255)),
	}))
	return root
end

-- =========================================================================
-- 3. 全息投影徽章（玻璃拟态：发光底座 + 光束 + 悬浮全息方块，伪3D旋转）
-- =========================================================================
local function buildCubeBadge(parent, sizePx, mainText, subText, posScale)
	local h = Instance.new("Frame")
	h.BackgroundTransparency = 1; h.AnchorPoint = Vector2.new(0.5, 0.5)
	h.Position = UDim2.fromScale(posScale.X, posScale.Y)
	h.Size = UDim2.fromOffset(sizePx, sizePx)
	h.ZIndex = 26; h.Parent = parent

	-- 底座发射器（发光椭圆 + 外晕）
	local baseGlow = Instance.new("Frame")
	baseGlow.BackgroundColor3 = Theme.Accent; baseGlow.BackgroundTransparency = 0.84
	baseGlow.BorderSizePixel = 0; baseGlow.AnchorPoint = Vector2.new(0.5, 1)
	baseGlow.Position = UDim2.fromScale(0.5, 0.98); baseGlow.Size = UDim2.fromScale(0.9, 0.13)
	baseGlow.ZIndex = 23; baseGlow.Parent = h; corner(baseGlow, 999)
	local base = Instance.new("Frame")
	base.BackgroundColor3 = Theme.Accent; base.BackgroundTransparency = 0.5
	base.BorderSizePixel = 0; base.AnchorPoint = Vector2.new(0.5, 1)
	base.Position = UDim2.fromScale(0.5, 0.98); base.Size = UDim2.fromScale(0.46, 0.06)
	base.ZIndex = 24; base.Parent = h; corner(base, 999)

	-- 光束（下亮上透）
	local beam = Instance.new("Frame")
	beam.BackgroundColor3 = Theme.Accent; beam.BackgroundTransparency = 0.7
	beam.BorderSizePixel = 0; beam.AnchorPoint = Vector2.new(0.5, 1)
	beam.Position = UDim2.fromScale(0.5, 0.97); beam.Size = UDim2.fromScale(0.3, 0.6)
	beam.ZIndex = 23; beam.Parent = h; corner(beam, 999)
	grad(beam, 90, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.Accent),
		ColorSequenceKeypoint.new(1, Theme.Accent),
	}), NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.96),
		NumberSequenceKeypoint.new(1, 0.3),
	}))

	-- 全息方块（玻璃拟态：半透明渐变 + 亮描边 + 玻璃高光 + 扫描线）
	local cube = Instance.new("Frame")
	cube.BackgroundColor3 = Color3.fromRGB(80, 140, 255)
	cube.BackgroundTransparency = 0.62
	cube.BorderSizePixel = 0
	cube.AnchorPoint = Vector2.new(0.5, 0.5)
	cube.Position = UDim2.fromScale(0.5, 0.40)
	cube.Size = UDim2.fromScale(0.6, 0.6)
	cube.ZIndex = 25; cube.Parent = h
	corner(cube, 12); stroke(cube, Theme.Accent, 0.1, 1.8)
	grad(cube, 120, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 205, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 90, 220)),
	}), NumberSequence.new(0.35))
	local hl = Instance.new("Frame")
	hl.BackgroundColor3 = Color3.fromRGB(255, 255, 255); hl.BackgroundTransparency = 0.86
	hl.BorderSizePixel = 0
	hl.Position = UDim2.fromOffset(4, 3); hl.Size = UDim2.new(1, -8, 0, 5)
	hl.ZIndex = 26; hl.Parent = cube; corner(hl, 999)
	for i = 1, 3 do
		local sl = Instance.new("Frame")
		sl.BackgroundColor3 = Theme.Accent; sl.BackgroundTransparency = 0.8
		sl.BorderSizePixel = 0
		sl.Position = UDim2.fromScale(0, 0.22 + i * 0.2); sl.Size = UDim2.fromScale(1, 1)
		sl.ZIndex = 26; sl.Parent = cube
	end

	-- 全息文字（半透明悬浮感）
	local sub = label(h, UDim2.fromScale(0.5, 0.28), UDim2.fromScale(0.74, 0.12), "ROBLOX", 7, Theme.Accent, true, Enum.TextXAlignment.Center)
	sub.ZIndex = 27; sub.TextTransparency = 0.15
	local mt = label(h, UDim2.fromScale(0.5, 0.44), UDim2.fromScale(0.92, 0.22), mainText, math.max(11, math.floor(sizePx * 0.19)), Theme.Text, true, Enum.TextXAlignment.Center)
	mt.Font = Enum.Font.GothamBlack; mt.ZIndex = 28; mt.TextTransparency = 0.1
	local st = label(h, UDim2.fromScale(0.5, 0.58), UDim2.fromScale(0.74, 0.10), subText, 7, Theme.Accent, true, Enum.TextXAlignment.Center)
	st.ZIndex = 27; st.TextTransparency = 0.15

	-- 动画：悬浮 + 伪3D旋转 + 偶发闪烁
	task.spawn(function()
		local t = 0
		local cubeH = math.floor(sizePx * 0.6)
		while cube.Parent do
			if AnimOn then
				t += 0.03
				local sx = math.abs(math.cos(t * 0.9))
				local w = math.max(8, math.floor(sizePx * 0.6 * math.max(sx, 0.12)))
				cube.Size = UDim2.fromOffset(w, cubeH)
				cube.Position = UDim2.new(0.5, 0, 0.40, math.floor(math.sin(t * 1.6) * 3))
				cube.Rotation = math.sin(t * 0.7) * 3
				cube.BackgroundTransparency = (math.random() < 0.04) and 0.45 or 0.62
			end
			task.wait(0.03)
		end
	end)
	return h
end

-- =========================================================================
-- 4. GUI / 缩放 / 居中 / Toast / 折叠徽章
-- =========================================================================
local gui = Instance.new("ScreenGui")
gui.Name = "ATScriptUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 120
gui.Parent = player:WaitForChild("PlayerGui")

local holder = Instance.new("Frame")
holder.BackgroundTransparency = 1; holder.Size = UDim2.fromScale(1, 1); holder.Parent = gui

local uiScale = Instance.new("UIScale") -- 挂到 win 内部：只缩放内容，不碰窗口的居中坐标

local WIN_W, WIN_H = 880, 560
local curScale = 0.9
local applyWinSize -- 前向声明：窗口与投影尺寸随缩放同步
local function winSize(k)
	return UDim2.fromOffset(WIN_W * curScale * k, WIN_H * curScale * k)
end
local function updateScale()
	local vp = camera.ViewportSize
	local sx = (vp.X - 24) / WIN_W
	local sy = (vp.Y - 24) / WIN_H
	curScale = math.clamp(math.min(sx, sy), 0.34, 1.0)
	uiScale.Scale = curScale
	if applyWinSize then applyWinSize() end
end
updateScale()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)

-- Toast
local toast = glass(gui, UDim2.new(0.5, 0, 0, 16), UDim2.fromOffset(320, 36), {
	Color = Theme.Card, Transparency = 0.08, Radius = 12, ZIndex = 200, Highlight = false,
})
toast.AnchorPoint = Vector2.new(0.5, 0); toast.Visible = false
stroke(toast, Theme.Accent, 0.55, 1.2)
glassSheen(toast, 12)
local toastText = label(toast, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), "就绪", 12, Theme.Text, true, Enum.TextXAlignment.Center)
toastText.ZIndex = 202
local toastToken = 0
local function showToast(msg)
	toastToken += 1; local tk = toastToken
	toastText.Text = msg; toast.Visible = true
	toast.BackgroundTransparency = 1
	tw(toast, Theme.Norm, { BackgroundTransparency = 0.08 })
	task.delay(2, function()
		if toastToken == tk then
			tw(toast, Theme.Norm, { BackgroundTransparency = 1 })
			task.delay(0.22, function() if toastToken == tk then toast.Visible = false end end)
		end
	end)
end

-- 折叠徽章
local badge = Instance.new("TextButton")
badge.Text = ""; badge.AutoButtonColor = false
badge.BackgroundColor3 = Theme.Card; badge.BackgroundTransparency = 0.06
badge.AnchorPoint = Vector2.new(0, 1); badge.Position = UDim2.new(0, 16, 1, -16)
badge.Size = UDim2.fromOffset(56, 56); badge.Visible = false
badge.ZIndex = 85; badge.Parent = holder
corner(badge, 999); stroke(badge, Theme.Accent, 0.35, 1.6)
pressFX(badge)
label(badge, UDim2.fromOffset(0, 8), UDim2.fromScale(1, 24), "AT", 16, Theme.Text, true, Enum.TextXAlignment.Center)
label(badge, UDim2.fromOffset(0, 32), UDim2.fromScale(1, 14), "展开", 9, Theme.Accent, true, Enum.TextXAlignment.Center)

-- =========================================================================
-- 5. 主窗口（居中 + 液态玻璃渐变 + 背景光团）
-- =========================================================================
local shadow = Instance.new("Frame")
shadow.BackgroundColor3 = Color3.new(0, 0, 0); shadow.BackgroundTransparency = 0.68
shadow.BorderSizePixel = 0; shadow.AnchorPoint = Vector2.new(0.5, 0.5)
shadow.Position = UDim2.new(0.5, 0, 0.5, 8); shadow.Size = UDim2.fromOffset(WIN_W, WIN_H)
shadow.ZIndex = 8; shadow.Parent = holder
corner(shadow, 18)

local win = Instance.new("Frame")
win.BackgroundColor3 = Theme.Bg; win.BackgroundTransparency = 0.10
win.BorderSizePixel = 0; win.Active = false
win.AnchorPoint = Vector2.new(0.5, 0.5); win.Position = UDim2.new(0.5, 0, 0.5, 0)
win.Size = UDim2.fromOffset(WIN_W, WIN_H); win.ClipsDescendants = true
win.ZIndex = 10; win.Parent = holder
corner(win, 18); stroke(win, Theme.Stroke, 0.56, 1.2)
grad(win, 155, ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 34, 58)),
	ColorSequenceKeypoint.new(0.42, Color3.fromRGB(11, 16, 26)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(6, 8, 13)),
}), NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.38),
	NumberSequenceKeypoint.new(0.42, 0.64),
	NumberSequenceKeypoint.new(1, 0.46),
}))

-- v2.1：缩放器挂进窗口内部，只缩放内容；窗口本体按 curScale 手动定尺寸，Position 保持真居中
uiScale.Parent = win
applyWinSize = function()
	win.Size = winSize(1)
	shadow.Size = win.Size
end
applyWinSize()

-- 淡入
win.BackgroundTransparency = 1
win.Size = winSize(0.96)
task.spawn(function()
	task.wait(0.05)
	tw(win, Theme.Smooth, { BackgroundTransparency = 0.10, Size = winSize(1) })
end)

-- 背景光团
local glow1 = Instance.new("Frame")
glow1.BackgroundColor3 = Theme.Accent2; glow1.BackgroundTransparency = 0.86
glow1.BorderSizePixel = 0; glow1.AnchorPoint = Vector2.new(0.5, 0.5)
glow1.Position = UDim2.fromScale(0.18, 0.22); glow1.Size = UDim2.fromOffset(300, 300)
glow1.ZIndex = 11; glow1.Parent = win; corner(glow1, 999)

local glow2 = Instance.new("Frame")
glow2.BackgroundColor3 = Theme.Accent; glow2.BackgroundTransparency = 0.90
glow2.BorderSizePixel = 0; glow2.AnchorPoint = Vector2.new(0.5, 0.5)
glow2.Position = UDim2.fromScale(0.86, 0.72); glow2.Size = UDim2.fromOffset(280, 280)
glow2.ZIndex = 11; glow2.Parent = win; corner(glow2, 999)

-- 背景光团缓慢漂移：空间层次有呼吸感
task.spawn(function()
	local t = 0
	while win.Parent do
		if AnimOn then
			t += 0.03
			glow1.Position = UDim2.new(0.18 + math.sin(t * 0.21) * 0.04, 0, 0.22 + math.cos(t * 0.17) * 0.03, 0)
			glow2.Position = UDim2.new(0.86 + math.sin(t * 0.15 + 2) * 0.03, 0, 0.72 + math.cos(t * 0.19 + 1) * 0.03, 0)
		end
		task.wait(0.03)
	end
end)

-- 极光玻璃背景（双层反向旋转：颜色透过半透明面板，玻璃感的来源）
local aurora1 = Instance.new("Frame")
aurora1.BackgroundColor3 = Color3.new(1, 1, 1)
aurora1.BorderSizePixel = 0; aurora1.Active = false
aurora1.Size = UDim2.fromScale(1, 1)
aurora1.ZIndex = 11; aurora1.Parent = win
corner(aurora1, 18)
local auroraGrad1 = grad(aurora1, 45, ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(34, 211, 238)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(59, 130, 246)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(139, 92, 246)),
}), NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.50),
	NumberSequenceKeypoint.new(0.5, 0.66),
	NumberSequenceKeypoint.new(1, 0.55),
}))

local aurora2 = Instance.new("Frame")
aurora2.BackgroundColor3 = Color3.new(1, 1, 1)
aurora2.BorderSizePixel = 0; aurora2.Active = false
aurora2.Size = UDim2.fromScale(1, 1)
aurora2.ZIndex = 11; aurora2.Parent = win
corner(aurora2, 18)
local auroraGrad2 = grad(aurora2, 225, ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(16, 185, 129)),
	ColorSequenceKeypoint.new(0.55, Color3.fromRGB(56, 189, 248)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(99, 102, 241)),
}), NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.82),
	NumberSequenceKeypoint.new(1, 0.9),
}))

task.spawn(function()
	local t = 0
	while win.Parent do
		if AnimOn then
			t += 0.03
			auroraGrad1.Rotation = 45 + t * 0.25
			auroraGrad2.Rotation = 225 - t * 0.18
		end
		task.wait(0.03)
	end
end)

-- 顶栏（左 Logo + 标题，右三控）
local header = glass(win, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 52), {
	Color = Theme.Panel, Transparency = 0.22, Radius = 16, ZIndex = 20, Highlight = false,
})
local hLine = Instance.new("Frame")
hLine.BackgroundColor3 = Theme.Stroke; hLine.BackgroundTransparency = 0.72
hLine.BorderSizePixel = 0; hLine.Position = UDim2.new(0, 0, 1, -1)
hLine.Size = UDim2.new(1, 0, 0, 1); hLine.ZIndex = 22; hLine.Parent = header

-- 左上角 Logo 框（图1风格）
local logoWrap = Instance.new("Frame")
logoWrap.BackgroundColor3 = Color3.fromRGB(10, 14, 22); logoWrap.BackgroundTransparency = 0.08
logoWrap.Position = UDim2.fromOffset(10, 6); logoWrap.Size = UDim2.fromOffset(92, 40)
logoWrap.ZIndex = 22; logoWrap.Parent = header
corner(logoWrap, 9); stroke(logoWrap, Theme.Accent, 0.55, 1)
buildLogo(logoWrap, 86, 36, 24)

label(header, UDim2.fromOffset(114, 10), UDim2.fromOffset(200, 20), "AT 脚本 | 脚本浏览", 15, Theme.Text, true)
label(header, UDim2.fromOffset(114, 30), UDim2.fromOffset(200, 14), "AT SCRIPT PREMIUM UI", 9, Theme.Muted, false)

local function hbtn(x, icon, fn)
	local b = Instance.new("TextButton")
	b.Text = ""; b.AutoButtonColor = false
	b.BackgroundColor3 = Theme.Card2; b.BackgroundTransparency = 0.28
	b.Position = UDim2.fromOffset(x, 10); b.Size = UDim2.fromOffset(34, 32)
	b.ZIndex = 22; b.Parent = header; corner(b, 9); stroke(b, Theme.Stroke, 0.76, 1)
	Icons.create(b, icon, Theme.Text, 28)
	b.MouseEnter:Connect(function() tw(b, Theme.Fast, { BackgroundTransparency = 0.06 }) end)
	b.MouseLeave:Connect(function() tw(b, Theme.Fast, { BackgroundTransparency = 0.28 }) end)
	b.MouseButton1Click:Connect(fn)
	pressFX(b)
	return b
end

local setMin
local doClose
local switchTab -- 前向声明：页签切换（主页 / 设置）
-- 目录按钮：跳到设置页，再点回主页
local menuAtSettings = false
hbtn(WIN_W - 122, "menu", function()
	menuAtSettings = not menuAtSettings
	if switchTab then switchTab(menuAtSettings) end
end)
hbtn(WIN_W - 82, "minus", function() if setMin then setMin(true) end end)
hbtn(WIN_W - 42, "close", function() if doClose then doClose() end end)

-- =========================================================================
-- 6. 主内容区（对齐图2：info / 脚本信息 / 大卡 / 分隔 / LIBRARY / 预留）
-- =========================================================================
local scroll = Instance.new("ScrollingFrame")
scroll.BackgroundTransparency = 1; scroll.BorderSizePixel = 0
scroll.Position = UDim2.fromOffset(14, 62)
scroll.Size = UDim2.new(1, -28, 1, -78)
scroll.CanvasSize = UDim2.new(0, 0, 0, 840)
scroll.ScrollBarThickness = 2; scroll.ScrollBarImageColor3 = Theme.Accent
scroll.ZIndex = 16; scroll.Parent = win

-- 设置页（独立页签容器）
local setScroll = Instance.new("ScrollingFrame")
setScroll.BackgroundTransparency = 1; setScroll.BorderSizePixel = 0
setScroll.Position = UDim2.fromOffset(14, 62)
setScroll.Size = UDim2.new(1, -28, 1, -78)
setScroll.CanvasSize = UDim2.new(0, 0, 0, 350)
setScroll.ScrollBarThickness = 2; setScroll.ScrollBarImageColor3 = Theme.Accent
setScroll.ZIndex = 16; setScroll.Visible = false; setScroll.Parent = win

-- 顶部页签（对齐 Septus 结构：主页 / 设置）
local function makeTab(x, text)
	local b = Instance.new("TextButton")
	b.Text = text; b.Font = Enum.Font.GothamBold; b.TextSize = 12
	b.TextColor3 = Theme.Text; b.AutoButtonColor = false
	b.BackgroundColor3 = Theme.Card2; b.BackgroundTransparency = 0.22
	b.Position = UDim2.fromOffset(x, 10); b.Size = UDim2.fromOffset(64, 32)
	b.ZIndex = 22; b.Parent = header; corner(b, 999); stroke(b, Theme.Stroke, 0.7, 1)
	pressFX(b)
	return b
end
local tabHome = makeTab(560, "主页")
local tabSet = makeTab(634, "设置")
switchTab = function(toSet)
	setScroll.Visible = toSet
	scroll.Visible = not toSet
	if toSet then
		setScroll.CanvasPosition = Vector2.new(0, 0)
		setScroll.Position = UDim2.fromOffset(14, 82)
		tw(setScroll, Theme.Norm, { Position = UDim2.fromOffset(14, 62) })
	else
		scroll.Position = UDim2.fromOffset(14, 82)
		tw(scroll, Theme.Norm, { Position = UDim2.fromOffset(14, 62) })
	end
	tabHome.BackgroundColor3 = (not toSet) and Theme.Accent2 or Theme.Card2
	tabSet.BackgroundColor3 = toSet and Theme.Accent2 or Theme.Card2
end
tabHome.MouseButton1Click:Connect(function() menuAtSettings = false; switchTab(false) end)
tabSet.MouseButton1Click:Connect(function() menuAtSettings = true; switchTab(true) end)

local function smallTag(y, eng, cn)
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = Theme.Pink; bar.BorderSizePixel = 0
	bar.Position = UDim2.fromOffset(6, y + 4); bar.Size = UDim2.fromOffset(22, 2)
	bar.ZIndex = 20; bar.Parent = scroll; corner(bar, 999)
	label(scroll, UDim2.fromOffset(36, y - 4), UDim2.fromOffset(90, 16), eng, 11, Theme.Accent, true)
	local dot = Instance.new("Frame")
	dot.BackgroundColor3 = Theme.Pink; dot.BorderSizePixel = 0
	dot.Position = UDim2.fromOffset(78, y + 3); dot.Size = UDim2.fromOffset(6, 6)
	dot.ZIndex = 20; dot.Parent = scroll; corner(dot, 999)
end

smallTag(6, "info", "脚本信息")
label(scroll, UDim2.fromOffset(4, 26), UDim2.fromOffset(380, 42), "脚本信息", 32, Theme.Text, true)
label(scroll, UDim2.fromOffset(6, 72), UDim2.fromOffset(380, 18), "AT 脚本其他展示", 12, Theme.Sub, false)

-- 大服务器展示卡
local hero = glass(scroll, UDim2.fromOffset(4, 102), UDim2.new(1, -12, 0, 164), {
	Color = Color3.fromRGB(12, 22, 46), Transparency = 0.22, Radius = 16, ZIndex = 18,
	StrokeColor = Theme.Accent, StrokeTrans = 0.36, StrokeThick = 1.4,
})
local heroGrad = grad(hero, 120, ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 52, 116)),
	ColorSequenceKeypoint.new(0.55, Color3.fromRGB(10, 20, 42)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(6, 10, 20)),
}), NumberSequence.new(0.05))
glassSheen(hero)
cardShadow(hero, 6, 0.55)
enterFX(hero, 0.05)
-- 流光：主卡渐变缓慢摆动，玻璃表面有活的光
task.spawn(function()
	local t = 0
	while hero.Parent do
		if AnimOn then
			t += 0.03
			heroGrad.Rotation = 120 + math.sin(t * 0.35) * 26
		end
		task.wait(0.03)
	end
end)

label(hero, UDim2.fromOffset(20, 22), UDim2.fromOffset(320, 24), "AT 脚本 | 服务器", 19, Theme.Text, true)
label(hero, UDim2.fromOffset(20, 52), UDim2.fromOffset(320, 16), "AT 脚本支持的服务器列表", 11, Theme.Sub, false)

-- 复制/跳转按钮（图2样式）
local jumpBtn = Instance.new("TextButton")
jumpBtn.Text = ""; jumpBtn.AutoButtonColor = false
jumpBtn.BackgroundColor3 = Theme.Text; jumpBtn.BackgroundTransparency = 0.04
jumpBtn.Position = UDim2.fromOffset(20, 114); jumpBtn.Size = UDim2.fromOffset(88, 30)
jumpBtn.ZIndex = 26; jumpBtn.Parent = hero; corner(jumpBtn, 8)
pressFX(jumpBtn)
local jIcon = Instance.new("Frame")
jIcon.BackgroundTransparency = 1; jIcon.Position = UDim2.fromOffset(10, 7); jIcon.Size = UDim2.fromOffset(16, 16)
jIcon.ZIndex = 27; jIcon.Parent = jumpBtn
Icons.create(jIcon, "copy", Color3.fromRGB(20, 24, 32), 30)
local jLbl = label(jumpBtn, UDim2.fromOffset(30, 0), UDim2.fromOffset(52, 30), "复制脚本", 11, Color3.fromRGB(20, 24, 32), true)
jLbl.ZIndex = 27
jumpBtn.MouseButton1Click:Connect(function()
	if setclipboard then pcall(function() setclipboard("https://raw.githubusercontent.com/roblox564/-at-script/main/AT%E8%84%9A%E6%9C%ACv6.1.lua") end) end
	showToast("已复制脚本链接")
end)

-- 右侧全息投影徽章
buildCubeBadge(hero, 128, "AT", "SCRIPT", Vector2.new(0.80, 0.50))

-- 3D 全息 Logo 展示（主页 · 自动旋转）
local logo3dPanel = glass(scroll, UDim2.fromOffset(4, 280), UDim2.new(1, -12, 0, 180), {
	Color = Color3.fromRGB(10, 16, 34), Transparency = 0.26, Radius = 16, ZIndex = 18,
	StrokeColor = Theme.Accent, StrokeTrans = 0.45, StrokeThick = 1.2,
})
glassSheen(logo3dPanel)
cardShadow(logo3dPanel, 6, 0.7)
enterFX(logo3dPanel, 0.16)
label(logo3dPanel, UDim2.fromOffset(20, 12), UDim2.fromOffset(300, 18), "3D LOGO · 全息展示", 13, Theme.Text, true)
label(logo3dPanel, UDim2.fromOffset(20, 32), UDim2.fromOffset(300, 14), "自动旋转 · 玻璃拟态", 9, Theme.Muted, false)

local spinStage = Instance.new("Frame")
spinStage.BackgroundTransparency = 1
spinStage.Position = UDim2.new(0, 0, 0, 52); spinStage.Size = UDim2.new(1, 0, 1, -60)
spinStage.ZIndex = 19; spinStage.Parent = logo3dPanel

local spinLogo = buildLogo(spinStage, 150, 104, 20)
task.spawn(function()
	local t = 0
	while spinLogo.Parent do
		if AnimOn then
			t += 0.03
			local sx = math.cos(t * 1.1)
			local w = math.max(10, math.floor(150 * math.abs(sx)))
			spinLogo.Size = UDim2.fromOffset(w, 104)
			spinLogo.Rotation = math.sin(t * 0.6) * 3
		end
		task.wait(0.03)
	end
end)

-- 分隔线
local div = Instance.new("Frame")
div.BackgroundColor3 = Theme.Stroke; div.BackgroundTransparency = 0.55
div.BorderSizePixel = 0; div.Position = UDim2.fromOffset(4, 476)
div.Size = UDim2.new(1, -12, 0, 1); div.ZIndex = 19; div.Parent = scroll

smallTag(500, "LIBRARY", "关于 AT 脚本 UI")
label(scroll, UDim2.fromOffset(4, 520), UDim2.fromOffset(420, 40), "关于 AT 脚本 UI", 30, Theme.Text, true)
label(scroll, UDim2.fromOffset(6, 564), UDim2.fromOffset(360, 16), "AT 脚本展示 UI 面板", 11, Theme.Sub, false)

-- 团队介绍 + 开发信息预留
local dev = glass(scroll, UDim2.fromOffset(4, 594), UDim2.new(1, -12, 0, 220), {
	Color = Theme.Card, Transparency = 0.30, Radius = 16, ZIndex = 18,
})
glassSheen(dev)
cardShadow(dev, 6, 0.85)
enterFX(dev, 0.27)
label(dev, UDim2.fromOffset(20, 16), UDim2.fromOffset(320, 22), "AT SCRIPT 团队介绍", 16, Theme.Text, true)
label(dev, UDim2.fromOffset(20, 44), UDim2.new(1, -40, 0, 36),
	"AT 脚本团队致力于自制通用型暗黑玻璃拟态界面、纯矢量图标与轻量动画。\n本面板为通用展示框架，可自由接入各服务器节点。",
	11, Theme.Sub, false)

local blank = glass(dev, UDim2.fromOffset(20, 94), UDim2.new(1, -40, 0, 104), {
	Color = Theme.Input, Transparency = 0.10, Radius = 12, ZIndex = 19, Highlight = false,
})
label(blank, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), "开发信息 · 预留区", 12, Theme.Muted, false, Enum.TextXAlignment.Center)

-- 团队信息复制按钮
local copyBtn = Instance.new("TextButton")
copyBtn.Text = "复制团队信息"; copyBtn.Font = Enum.Font.GothamBold; copyBtn.TextSize = 11
copyBtn.TextColor3 = Theme.Text; copyBtn.AutoButtonColor = false
copyBtn.BackgroundColor3 = Theme.Accent2; copyBtn.BackgroundTransparency = 0.20
copyBtn.Position = UDim2.fromOffset(20, 204); copyBtn.Size = UDim2.fromOffset(130, 26)
copyBtn.ZIndex = 21; copyBtn.Parent = dev; corner(copyBtn, 8)
stroke(copyBtn, Theme.Accent, 0.45, 1)
pressFX(copyBtn)
copyBtn.MouseButton1Click:Connect(function()
	if setclipboard then pcall(function() setclipboard("AT SCRIPT TEAM // AT 脚本制作团队") end) end
	showToast("已复制团队信息")
end)

-- =========================================================================
-- 6.5 设置卡（真实功能：动画开关 / 光效强度 / 面板透明度 / 主题色切换）
-- =========================================================================
local panelBase = {}
local function regPanel(f) panelBase[f] = f.BackgroundTransparency end
regPanel(hero); regPanel(logo3dPanel); regPanel(dev); regPanel(header)

local themePresets = {
	{ "青", Color3.fromRGB(34, 211, 238), Color3.fromRGB(59, 130, 246), Color3.fromRGB(139, 92, 246) },
	{ "翠", Color3.fromRGB(16, 185, 129), Color3.fromRGB(6, 182, 212), Color3.fromRGB(132, 204, 22) },
	{ "绯", Color3.fromRGB(244, 63, 94), Color3.fromRGB(251, 146, 60), Color3.fromRGB(217, 70, 239) },
	{ "紫", Color3.fromRGB(124, 58, 237), Color3.fromRGB(192, 38, 211), Color3.fromRGB(59, 130, 246) },
}
local function applyAurora(p)
	auroraGrad1.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, p[2]),
		ColorSequenceKeypoint.new(0.5, p[3]),
		ColorSequenceKeypoint.new(1, p[4]),
	})
	auroraGrad2.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, p[4]),
		ColorSequenceKeypoint.new(0.55, p[3]),
		ColorSequenceKeypoint.new(1, p[2]),
	})
	glow1.BackgroundColor3 = p[3]
	glow2.BackgroundColor3 = p[2]
	heroGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, p[3]),
		ColorSequenceKeypoint.new(0.55, p[3]:Lerp(Color3.new(0, 0, 0), 0.6)),
		ColorSequenceKeypoint.new(1, p[3]:Lerp(Color3.new(0, 0, 0), 0.8)),
	})
end

local setCard = glass(setScroll, UDim2.fromOffset(4, 10), UDim2.new(1, -12, 0, 322), {
	Color = Theme.Card, Transparency = 0.30, Radius = 16, ZIndex = 18,
})
glassSheen(setCard)
cardShadow(setCard, 6, 1.0)
enterFX(setCard, 0.38)

local gearWrap = Instance.new("Frame")
gearWrap.BackgroundTransparency = 1
gearWrap.Position = UDim2.fromOffset(20, 16); gearWrap.Size = UDim2.fromOffset(20, 20)
gearWrap.ZIndex = 20; gearWrap.Parent = setCard
Icons.create(gearWrap, "gear", Theme.Accent, 20)
label(setCard, UDim2.fromOffset(52, 16), UDim2.fromOffset(300, 22), "设置", 16, Theme.Text, true)
label(setCard, UDim2.fromOffset(52, 36), UDim2.fromOffset(300, 14), "所有开关均为真实功能", 9, Theme.Muted, false)

local function setRow(y, title, desc, isLast)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1; row.BorderSizePixel = 0
	row.Position = UDim2.fromOffset(0, y); row.Size = UDim2.new(1, 0, 0, 50)
	row.ZIndex = 19; row.Parent = setCard
	label(row, UDim2.fromOffset(14, 7), UDim2.new(1, -180, 0, 20), title, 13, Theme.Text, true)
	label(row, UDim2.fromOffset(14, 26), UDim2.new(1, -180, 0, 16), desc, 11, Theme.Muted, false)
	if not isLast then
		local d = Instance.new("Frame")
		d.BackgroundColor3 = Theme.Stroke; d.BackgroundTransparency = 0.8
		d.BorderSizePixel = 0; d.Position = UDim2.fromOffset(14, 49)
		d.Size = UDim2.new(1, -28, 0, 1); d.ZIndex = 19; d.Parent = row
	end
	return row
end

local function makeSwitch(parent, pos, default, onChange)
	local sw = Instance.new("TextButton")
	sw.Text = ""; sw.AutoButtonColor = false
	sw.BackgroundColor3 = default and Theme.Accent2 or Theme.Card2
	sw.BackgroundTransparency = 0.1
	sw.Position = pos; sw.Size = UDim2.fromOffset(40, 22)
	sw.ZIndex = 20; sw.Parent = parent; corner(sw, 999)
	local knob = Instance.new("Frame")
	knob.BackgroundColor3 = Theme.Text; knob.BorderSizePixel = 0
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = default and UDim2.new(1, -11, 0.5, 0) or UDim2.new(0, 11, 0.5, 0)
	knob.Size = UDim2.fromOffset(16, 16); knob.ZIndex = 21; knob.Parent = sw; corner(knob, 999)
	pressFX(sw)
	local state = default
	local function setState(s)
		state = s
		tw(sw, Theme.Norm, { BackgroundColor3 = state and Theme.Accent2 or Theme.Card2 })
		tw(knob, Theme.Norm, { Position = state and UDim2.new(1, -11, 0.5, 0) or UDim2.new(0, 11, 0.5, 0) })
		onChange(state)
	end
	sw.MouseButton1Click:Connect(function() setState(not state) end)
	return setState
end

local function miniSlider(parent, pos, w, minV, maxV, defV, onChange)
	local track = Instance.new("TextButton")
	track.Text = ""; track.AutoButtonColor = false
	track.BackgroundColor3 = Theme.Input; track.BackgroundTransparency = 0.1
	track.Position = pos; track.Size = UDim2.fromOffset(w, 6)
	track.ZIndex = 20; track.Parent = parent; corner(track, 999)
	local fillF = Instance.new("Frame")
	fillF.BackgroundColor3 = Theme.Accent; fillF.BorderSizePixel = 0
	fillF.Size = UDim2.new((defV - minV) / (maxV - minV), 0, 1, 0)
	fillF.ZIndex = 21; fillF.Parent = track; corner(fillF, 999)
	local function setV(v)
		v = math.clamp(v, minV, maxV)
		fillF.Size = UDim2.new((v - minV) / (maxV - minV), 0, 1, 0)
		onChange(v)
	end
	local function byX(x2)
		local left = track.AbsolutePosition.X
		local ww = math.max(1, track.AbsoluteSize.X)
		setV(minV + math.clamp((x2 - left) / ww, 0, 1) * (maxV - minV))
	end
	track.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then byX(i.Position.X) end
	end)
	track.InputChanged:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
			if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or #UserInputService:GetTouches() > 0 then byX(i.Position.X) end
		end
	end)
	return setV
end

-- 行1：动画效果
local rowAnim = setRow(52, "动画效果", "关闭后背景光效与悬浮动画暂停", false)
local setAnim = makeSwitch(rowAnim, UDim2.new(1, -54, 0, 14), true, function(s) AnimOn = s end)

-- 行2：光效强度
local rowFx = setRow(102, "光效强度", "极光与光团亮度", false)
local setFx = miniSlider(rowFx, UDim2.new(1, -204, 0, 22), 150, 10, 100, 100, function(v)
	local k = v / 100
	aurora1.BackgroundTransparency = 1 - k
	glow1.BackgroundTransparency = 1 - k * 0.14
	glow2.BackgroundTransparency = 1 - k * 0.10
end)

-- 行3：面板透明度
local rowPanel = setRow(152, "面板透明度", "玻璃面板透光程度", false)
local setPanel = miniSlider(rowPanel, UDim2.new(1, -204, 0, 22), 150, 0, 60, 0, function(v)
	for f, base in pairs(panelBase) do
		f.BackgroundTransparency = math.clamp(base + (v / 100) * (0.92 - base), base, 0.92)
	end
end)

-- 行4：主题色
local rowTheme = setRow(202, "主题色", "切换极光与光团配色", false)
for i, p in ipairs(themePresets) do
	local b = Instance.new("TextButton")
	b.Text = ""; b.AutoButtonColor = false
	b.BackgroundColor3 = p[2]
	b.Position = UDim2.fromOffset(230 + (i - 1) * 40, 13)
	b.Size = UDim2.fromOffset(26, 26)
	b.ZIndex = 20; b.Parent = rowTheme
	corner(b, 999); stroke(b, Theme.Text, 0.6, 1)
	pressFX(b)
	b.MouseButton1Click:Connect(function()
		applyAurora(p)
		showToast("主题色：" .. p[1])
	end)
end

-- 行5：重置全部
local rowReset = setRow(252, "重置全部", "恢复默认动画、光效、透明度与主题色", true)
local resetBtn = Instance.new("TextButton")
resetBtn.Text = "重置全部"; resetBtn.Font = Enum.Font.GothamBold; resetBtn.TextSize = 11
resetBtn.TextColor3 = Theme.Text; resetBtn.AutoButtonColor = false
resetBtn.BackgroundColor3 = Theme.Accent2; resetBtn.BackgroundTransparency = 0.16
resetBtn.Position = UDim2.new(1, -134, 0, 12); resetBtn.Size = UDim2.fromOffset(110, 26)
resetBtn.ZIndex = 20; resetBtn.Parent = rowReset; corner(resetBtn, 8)
stroke(resetBtn, Theme.Accent, 0.40, 1)
pressFX(resetBtn)
resetBtn.MouseButton1Click:Connect(function()
	setAnim(true)
	setFx(100)
	setPanel(0)
	applyAurora(themePresets[1])
	win.Position = UDim2.new(0.5, 0, 0.5, 0)
	shadow.Position = UDim2.new(0.5, 0, 0.5, 0)
	showToast("已恢复默认设置")
end)

-- =========================================================================
-- 7. 折叠 / 拖拽
-- =========================================================================
setMin = function(min)
	if min then
		tw(win, Theme.Smooth, { BackgroundTransparency = 1, Size = winSize(0.9) })
		tw(shadow, Theme.Smooth, { BackgroundTransparency = 1 })
		task.delay(0.22, function()
			if min then
				win.Visible = false; shadow.Visible = false; badge.Visible = true
			end
		end)
	else
		badge.Visible = false; win.Visible = true; shadow.Visible = true
		win.BackgroundTransparency = 1; win.Size = winSize(0.96)
		tw(win, Theme.Smooth, { BackgroundTransparency = 0.10, Size = winSize(1) })
		tw(shadow, Theme.Smooth, { BackgroundTransparency = 0.68 })
	end
end
badge.MouseButton1Click:Connect(function() setMin(false) end)

local function bindDrag(target, objs)
	local dragging, startPos, startPositions = false, nil, nil
	-- 防丢：窗口中心始终留在屏幕内（离边至少 60px），拖不出去
	local function clampOffset(ox, oy)
		local vp = camera.ViewportSize
		local halfW = math.max(60, vp.X / 2 - 60)
		local halfH = math.max(60, vp.Y / 2 - 60)
		return math.clamp(ox, -halfW, halfW), math.clamp(oy, -halfH, halfH)
	end
	target.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if input.Target and input.Target:IsA("GuiButton") and input.Target ~= target then return end
			dragging = true; startPos = input.Position; startPositions = {}
			for _, o in ipairs(objs) do startPositions[o] = o.Position end
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local d = input.Position - startPos
			for o, sp in pairs(startPositions) do
				local ox, oy = sp.X.Offset + d.X, sp.Y.Offset + d.Y
				if o == win then
					ox, oy = clampOffset(ox, oy)
				end
				o.Position = UDim2.new(sp.X.Scale, ox, sp.Y.Scale, oy)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end
bindDrag(header, { win, shadow })

-- =========================================================================
-- 8. 功能核心（速度滑条+输入 / 飞行 / 夜视 / 透视 / 防摔）
-- =========================================================================
local Character = player.Character or player.CharacterAdded:Wait()
local Humanoid = Character:WaitForChild("Humanoid")
local RootPart = Character:WaitForChild("HumanoidRootPart")
local applyStats
player.CharacterAdded:Connect(function(c)
	Character = c; Humanoid = c:WaitForChild("Humanoid"); RootPart = c:WaitForChild("HumanoidRootPart")
	if applyStats then applyStats() end
end)

local Extras = { Fly = false, Speed = 16, Jump = 50, NoFall = true, NV = false, Npc = false, Plr = false }

applyStats = function()
	if Humanoid then
		Humanoid.WalkSpeed = Extras.Speed
		Humanoid.JumpPower = Extras.Jump
		Humanoid.UseJumpPower = true
	end
end
applyStats()

-- 夜视
local nvOrig = {
	Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
	Brightness = Lighting.Brightness, FogEnd = Lighting.FogEnd, ClockTime = Lighting.ClockTime,
}
local function setNV(on)
	Extras.NV = on
	if on then
		Lighting.Ambient = Color3.fromRGB(160, 180, 210)
		Lighting.OutdoorAmbient = Color3.fromRGB(150, 170, 200)
		Lighting.Brightness = 2; Lighting.FogEnd = 100000; Lighting.ClockTime = 14
	else
		Lighting.Ambient = nvOrig.Ambient; Lighting.OutdoorAmbient = nvOrig.OutdoorAmbient
		Lighting.Brightness = nvOrig.Brightness; Lighting.FogEnd = nvOrig.FogEnd; Lighting.ClockTime = nvOrig.ClockTime
	end
end

-- 透视
local espFolder = Instance.new("Folder"); espFolder.Name = "AT_Esp"; espFolder.Parent = holder
local espPool = {}; local espEntries = {}
local function getEsp()
	for _, e in ipairs(espPool) do if not e.Box.Visible then return e end end
	local box = Instance.new("Frame")
	box.BackgroundTransparency = 1; box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Size = UDim2.fromOffset(40, 60); box.Visible = false; box.ZIndex = 70; box.Parent = espFolder
	local st = stroke(box, Theme.Green, 0.15, 1.5)
	local nm = label(box, UDim2.new(0.5, 0, 0, -14), UDim2.fromOffset(120, 14), "", 10, Theme.Green, true, Enum.TextXAlignment.Center)
	nm.ZIndex = 71
	local entry = { Box = box, Name = nm, Stroke = st }
	table.insert(espPool, entry); return entry
end
local function removeEsp(model)
	local e = espEntries[model]; if e then e.Box.Visible = false; espEntries[model] = nil end
end
local function addEsp(model, color, nameText)
	if espEntries[model] then return end
	local head = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
	if not head then return end
	local e = getEsp(); e.Box.Visible = true
	e.Name.Text = nameText; e.Name.TextColor3 = color
	e.Stroke.Color = color
	espEntries[model] = { Box = e.Box, Head = head }
end
-- 模型扫描缓存：每 0.4 秒一次，避免每帧全树遍历
local espTargets = {}
local function scanEspTargets()
	local list = {}
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= player and pl.Character then table.insert(list, pl.Character) end
	end
	if Extras.Npc then
		for _, m in ipairs(Workspace:GetDescendants()) do
			if m:IsA("Model") and m ~= Character and not Players:GetPlayerFromCharacter(m) then
				local hum = m:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 then table.insert(list, m) end
			end
		end
	end
	espTargets = list
end
task.spawn(function()
	while gui.Parent do
		if Extras.Npc or Extras.Plr then pcall(scanEspTargets) end
		task.wait(0.4)
	end
end)
RunService.RenderStepped:Connect(function()
	if not (Extras.Npc or Extras.Plr) then return end
	local cam = workspace.CurrentCamera; if not cam then return end
	for _, m in ipairs(espTargets) do
		if m ~= Character and m.Parent then
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				local isP = Players:GetPlayerFromCharacter(m) ~= nil
				local want = (isP and Extras.Plr) or ((not isP) and Extras.Npc)
				if want then addEsp(m, isP and Theme.Red or Theme.Green, m.Name) else removeEsp(m) end
			else removeEsp(m) end
		end
	end
	for model, e in pairs(espEntries) do
		if e.Head and e.Head.Parent then
			local vp = cam:WorldToViewportPoint(e.Head.Position)
			if vp.Z > 0 then
				e.Box.Visible = true
				e.Box.Position = UDim2.fromOffset(vp.X, vp.Y)
				local d = (cam.CFrame.Position - e.Head.Position).Magnitude
				e.Box.Size = UDim2.fromOffset(math.clamp(2200 / d, 18, 70), math.clamp(3200 / d, 24, 100))
			else e.Box.Visible = false end
		else removeEsp(model) end
	end
end)

-- 飞行（AlignPosition 稳定）
local flyAttach, flyPos, flyOrient, flyGoal = nil, nil, nil, nil
local flyVec = Vector3.zero; local flyUD = 0
local function setFly(on)
	Extras.Fly = on
	if on then
		if not RootPart or not Humanoid then return end
		Humanoid.PlatformStand = true
		flyAttach = Instance.new("Attachment"); flyAttach.Parent = RootPart
		flyGoal = RootPart.Position
		flyPos = Instance.new("AlignPosition")
		flyPos.Attachment0 = flyAttach; flyPos.Mode = Enum.PositionAlignmentMode.OneAttachment
		flyPos.Position = flyGoal; flyPos.MaxForce = 1e5; flyPos.Responsiveness = 40; flyPos.Parent = RootPart
		flyOrient = Instance.new("AlignOrientation")
		flyOrient.Attachment0 = flyAttach; flyOrient.Mode = Enum.OrientationAlignmentMode.OneAttachment
		flyOrient.MaxTorque = 1e5; flyOrient.Responsiveness = 40; flyOrient.CFrame = camera.CFrame; flyOrient.Parent = RootPart
	else
		if flyPos then flyPos:Destroy(); flyPos = nil end
		if flyOrient then flyOrient:Destroy(); flyOrient = nil end
		if flyAttach then flyAttach:Destroy(); flyAttach = nil end
		if Humanoid then Humanoid.PlatformStand = false end
		flyGoal = nil; flyVec = Vector3.zero; flyUD = 0
	end
end

RunService.RenderStepped:Connect(function(dt)
	if not Extras.Fly or not flyPos or not flyGoal then return end
	local cam = workspace.CurrentCamera; if not cam then return end
	local dir = Vector3.zero
	if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
	if flyVec.Magnitude > 0.05 then
		dir += cam.CFrame.LookVector * flyVec.Y
		dir += cam.CFrame.RightVector * flyVec.X
	end
	dir += Vector3.new(0, flyUD, 0)
	if dir.Magnitude > 0.01 then flyGoal += dir.Unit * (Extras.Speed * 2.5) * dt end
	flyPos.Position = flyGoal
	flyOrient.CFrame = cam.CFrame
end)

RunService.Heartbeat:Connect(function()
	if Extras.NoFall and Humanoid and Humanoid.Health > 0 then
		Humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
		Humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	end
end)

-- =========================================================================
-- 9. 折叠控制面板（默认收起，含速度滑条 + 直接输入）
-- =========================================================================
local ctrl = glass(holder, UDim2.new(0, 82, 1, -16), UDim2.fromOffset(208, 310), {
	Color = Theme.Card, Transparency = 0.18, Radius = 14, ZIndex = 95,
})
ctrl.AnchorPoint = Vector2.new(0, 1); ctrl.Visible = false
stroke(ctrl, Theme.Accent, 0.50, 1.2)
regPanel(ctrl)
local ctrlShadow = cardShadow(ctrl, 5)
ctrlShadow.AnchorPoint = Vector2.new(0, 1); ctrlShadow.Visible = false
label(ctrl, UDim2.fromOffset(12, 8), UDim2.fromOffset(180, 16), "快捷控制", 11, Theme.Sub, true)

local function cbtn(x, y, text, fn)
	local b = Instance.new("TextButton")
	b.Text = text; b.Font = Enum.Font.GothamBold; b.TextSize = 11
	b.TextColor3 = Theme.Text; b.AutoButtonColor = false
	b.BackgroundColor3 = Theme.Card2; b.BackgroundTransparency = 0.24
	b.Position = UDim2.fromOffset(x, y); b.Size = UDim2.fromOffset(88, 26)
	b.ZIndex = 96; b.Parent = ctrl; corner(b, 8); stroke(b, Theme.Stroke, 0.78, 1)
	b.MouseButton1Click:Connect(fn)
	pressFX(b)
	return b
end

local bFly = cbtn(10, 30, "飞行:关", function()
	setFly(not Extras.Fly)
	bFly.Text = Extras.Fly and "飞行:开" or "飞行:关"
	bFly.BackgroundColor3 = Extras.Fly and Theme.Accent2 or Theme.Card2
end)
local bNV = cbtn(104, 30, "夜视:关", function()
	setNV(not Extras.NV)
	bNV.Text = Extras.NV and "夜视:开" or "夜视:关"
	bNV.BackgroundColor3 = Extras.NV and Theme.Accent2 or Theme.Card2
end)
local bNpc = cbtn(10, 60, "NPC:关", function()
	Extras.Npc = not Extras.Npc
	bNpc.Text = Extras.Npc and "NPC:开" or "NPC:关"
	bNpc.BackgroundColor3 = Extras.Npc and Theme.Accent2 or Theme.Card2
	if not Extras.Npc then for m in pairs(espEntries) do if not Players:GetPlayerFromCharacter(m) then removeEsp(m) end end end
end)
local bPlr = cbtn(104, 60, "玩家:关", function()
	Extras.Plr = not Extras.Plr
	bPlr.Text = Extras.Plr and "玩家:开" or "玩家:关"
	bPlr.BackgroundColor3 = Extras.Plr and Theme.Accent2 or Theme.Card2
	if not Extras.Plr then for m in pairs(espEntries) do if Players:GetPlayerFromCharacter(m) then removeEsp(m) end end end
end)

-- 速度：滑动条 + 直接输入
local spdLabel = label(ctrl, UDim2.fromOffset(12, 94), UDim2.fromOffset(180, 14), "移动速度：16", 10, Theme.Sub, true)
local slider = Instance.new("TextButton")
slider.Text = ""; slider.AutoButtonColor = false
slider.BackgroundColor3 = Theme.Input; slider.BackgroundTransparency = 0.10
slider.Position = UDim2.fromOffset(10, 112); slider.Size = UDim2.fromOffset(186, 8)
slider.ZIndex = 96; slider.Parent = ctrl; corner(slider, 999)
local fill = Instance.new("Frame")
fill.BackgroundColor3 = Theme.Accent; fill.BorderSizePixel = 0
fill.Size = UDim2.new((Extras.Speed - 8) / 192, 0, 1, 0); fill.ZIndex = 97; fill.Parent = slider; corner(fill, 999)

local spdInput
local function setSpeed(v)
	v = math.clamp(math.floor(v + 0.5), 8, 200)
	Extras.Speed = v; applyStats()
	local r = (v - 8) / 192
	fill.Size = UDim2.new(r, 0, 1, 0)
	spdLabel.Text = "移动速度：" .. v
	if spdInput then spdInput.Text = tostring(v) end
end
local function speedByX(x)
	local left = slider.AbsolutePosition.X
	local w = math.max(1, slider.AbsoluteSize.X)
	setSpeed(8 + math.clamp((x - left) / w, 0, 1) * 192)
end
slider.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then speedByX(i.Position.X) end
end)
slider.InputChanged:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
		if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or #UserInputService:GetTouches() > 0 then speedByX(i.Position.X) end
	end
end)

spdInput = Instance.new("TextBox")
spdInput.Text = tostring(Extras.Speed); spdInput.PlaceholderText = "输入数值"
spdInput.PlaceholderColor3 = Theme.Muted; spdInput.TextColor3 = Theme.Text
spdInput.Font = Enum.Font.GothamBold; spdInput.TextSize = 12
spdInput.BackgroundColor3 = Theme.Input; spdInput.BackgroundTransparency = 0.08
spdInput.Position = UDim2.fromOffset(10, 128); spdInput.Size = UDim2.fromOffset(88, 28)
spdInput.ZIndex = 96; spdInput.Parent = ctrl; corner(spdInput, 8); stroke(spdInput, Theme.Stroke, 0.75, 1)

local applyBtn = Instance.new("TextButton")
applyBtn.Text = "应用"; applyBtn.Font = Enum.Font.GothamBold; applyBtn.TextSize = 12
applyBtn.TextColor3 = Theme.Text; applyBtn.AutoButtonColor = false
applyBtn.BackgroundColor3 = Theme.Accent2; applyBtn.BackgroundTransparency = 0.16
applyBtn.Position = UDim2.fromOffset(104, 128); applyBtn.Size = UDim2.fromOffset(92, 28)
applyBtn.ZIndex = 96; applyBtn.Parent = ctrl; corner(applyBtn, 8); stroke(applyBtn, Theme.Accent, 0.40, 1)
pressFX(applyBtn)
local function applyInput()
	local n = tonumber(spdInput.Text)
	if n then setSpeed(n) else showToast("请输入 8~200 的数字") end
end
applyBtn.MouseButton1Click:Connect(applyInput)
spdInput.FocusLost:Connect(function(enter) if enter then applyInput() end end)

-- 跳跃：滑动条 + 直接输入
local jmpLabel = label(ctrl, UDim2.fromOffset(12, 162), UDim2.fromOffset(180, 14), "跳跃高度：50", 10, Theme.Sub, true)
local jSlider = Instance.new("TextButton")
jSlider.Text = ""; jSlider.AutoButtonColor = false
jSlider.BackgroundColor3 = Theme.Input; jSlider.BackgroundTransparency = 0.10
jSlider.Position = UDim2.fromOffset(10, 180); jSlider.Size = UDim2.fromOffset(186, 8)
jSlider.ZIndex = 96; jSlider.Parent = ctrl; corner(jSlider, 999)
local jFill = Instance.new("Frame")
jFill.BackgroundColor3 = Theme.Accent; jFill.BorderSizePixel = 0
jFill.Size = UDim2.new((Extras.Jump - 8) / 192, 0, 1, 0); jFill.ZIndex = 97; jFill.Parent = jSlider; corner(jFill, 999)

local jmpInput
local function setJump(v)
	v = math.clamp(math.floor(v + 0.5), 8, 200)
	Extras.Jump = v; applyStats()
	local r = (v - 8) / 192
	jFill.Size = UDim2.new(r, 0, 1, 0)
	jmpLabel.Text = "跳跃高度：" .. v
	if jmpInput then jmpInput.Text = tostring(v) end
end
local function jumpByX(x)
	local left = jSlider.AbsolutePosition.X
	local w = math.max(1, jSlider.AbsoluteSize.X)
	setJump(8 + math.clamp((x - left) / w, 0, 1) * 192)
end
jSlider.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then jumpByX(i.Position.X) end
end)
jSlider.InputChanged:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
		if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or #UserInputService:GetTouches() > 0 then jumpByX(i.Position.X) end
	end
end)

jmpInput = Instance.new("TextBox")
jmpInput.Text = tostring(Extras.Jump); jmpInput.PlaceholderText = "输入数值"
jmpInput.PlaceholderColor3 = Theme.Muted; jmpInput.TextColor3 = Theme.Text
jmpInput.Font = Enum.Font.GothamBold; jmpInput.TextSize = 12
jmpInput.BackgroundColor3 = Theme.Input; jmpInput.BackgroundTransparency = 0.08
jmpInput.Position = UDim2.fromOffset(10, 196); jmpInput.Size = UDim2.fromOffset(88, 28)
jmpInput.ZIndex = 96; jmpInput.Parent = ctrl; corner(jmpInput, 8); stroke(jmpInput, Theme.Stroke, 0.75, 1)

local jApplyBtn = Instance.new("TextButton")
jApplyBtn.Text = "应用"; jApplyBtn.Font = Enum.Font.GothamBold; jApplyBtn.TextSize = 12
jApplyBtn.TextColor3 = Theme.Text; jApplyBtn.AutoButtonColor = false
jApplyBtn.BackgroundColor3 = Theme.Accent2; jApplyBtn.BackgroundTransparency = 0.16
jApplyBtn.Position = UDim2.fromOffset(104, 196); jApplyBtn.Size = UDim2.fromOffset(92, 28)
jApplyBtn.ZIndex = 96; jApplyBtn.Parent = ctrl; corner(jApplyBtn, 8); stroke(jApplyBtn, Theme.Accent, 0.40, 1)
pressFX(jApplyBtn)
local function applyJumpInput()
	local n = tonumber(jmpInput.Text)
	if n then setJump(n) else showToast("请输入 8~200 的数字") end
end
jApplyBtn.MouseButton1Click:Connect(applyJumpInput)
jmpInput.FocusLost:Connect(function(enter) if enter then applyJumpInput() end end)

-- ---- 修复5：上升/下降改为按住持续生效 ----
local function holdBtn(x, y, text, onHold)
	local b = cbtn(x, y, text, function() end)
	b.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then onHold(true) end
	end)
	b.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then onHold(false) end
	end)
	return b
end
local bUp = holdBtn(10, 232, "上升", function(h) if Extras.Fly then flyUD = h and 1 or 0 end end)
local bDown = holdBtn(104, 232, "下降", function(h) if Extras.Fly then flyUD = h and -1 or 0 end end)

local bReset = cbtn(10, 264, "重置速度", function()
	setSpeed(16); setJump(50); showToast("已重置")
end)
bReset.Size = UDim2.fromOffset(182, 26)

-- 手机方向键（仅飞行且面板开启时显示）
local dpad = Instance.new("Frame")
dpad.BackgroundTransparency = 1; dpad.AnchorPoint = Vector2.new(0, 1)
dpad.Position = UDim2.new(0, 298, 1, -16); dpad.Size = UDim2.fromOffset(120, 120)
dpad.Visible = false; dpad.ZIndex = 90; dpad.Parent = holder

local function dpadBtn(x, y, txt, vx, vy)
	local b = Instance.new("TextButton")
	b.Text = txt; b.Font = Enum.Font.GothamBold; b.TextSize = 14
	b.TextColor3 = Theme.Text; b.AutoButtonColor = false
	b.BackgroundColor3 = Theme.Card2; b.BackgroundTransparency = 0.20
	b.Position = UDim2.fromOffset(x, y); b.Size = UDim2.fromOffset(38, 38)
	b.ZIndex = 96; b.Parent = dpad; corner(b, 10); stroke(b, Theme.Accent, 0.55, 1)
	pressFX(b)
	b.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
			flyVec = Vector3.new(vx, vy, 0)
		end
	end)
	b.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
			flyVec = Vector3.zero
		end
	end)
	return b
end
dpadBtn(41, 0, "W", 0, 1); dpadBtn(0, 41, "A", -1, 0)
dpadBtn(41, 41, "S", 0, -1); dpadBtn(82, 41, "D", 1, 0)

-- 控制开关胶囊
local toggle = Instance.new("TextButton")
toggle.Text = "控制"; toggle.Font = Enum.Font.GothamBold; toggle.TextSize = 11
toggle.TextColor3 = Theme.Text; toggle.AutoButtonColor = false
toggle.BackgroundColor3 = Theme.Card2; toggle.BackgroundTransparency = 0.22
toggle.AnchorPoint = Vector2.new(0, 1); toggle.Position = UDim2.new(0, 82, 1, -16)
toggle.Size = UDim2.fromOffset(62, 26); toggle.ZIndex = 96; toggle.Parent = holder
corner(toggle, 999); stroke(toggle, Theme.Accent, 0.55, 1)
pressFX(toggle)
toggle.MouseButton1Click:Connect(function()
	ctrl.Visible = not ctrl.Visible
	ctrlShadow.Visible = ctrl.Visible
	dpad.Visible = ctrl.Visible and Extras.Fly
	toggle.Position = ctrl.Visible and UDim2.new(0, 82, 1, -332) or UDim2.new(0, 82, 1, -16)
	ctrlShadow.Position = ctrl.Position + UDim2.fromOffset(0, 5)
end)

-- 飞行开关联动显示方向键
local origSetFly = setFly
setFly = function(on)
	origSetFly(on)
	dpad.Visible = on and ctrl.Visible
end

-- 真实关闭：还原所有状态后销毁界面
doClose = function()
	setFly(false)
	setNV(false)
	Extras.Npc = false; Extras.Plr = false; Extras.NoFall = false
	for m in pairs(espEntries) do removeEsp(m) end
	Extras.Speed = 16; Extras.Jump = 50
	applyStats()
	gui:Destroy()
end

showToast("AT SCRIPT v2.1 已就绪")