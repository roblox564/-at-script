--[[
    █████╗ ████████╗    ██╗     ██╗██████╗
   ██╔══██╗╚══██╔══╝    ██║     ██║╚════██╗
   ███████║   ██║       ██║     ██║ █████╔╝
   ██╔══██║   ██║       ██║     ██║██╔═══╝
   ██║  ██║   ██║       ╚██████╔╝╚██████╔╝
   ╚═╝  ╚═╝   ╚═╝        ╚═════╝  ╚═════╝

    AT Lib v15 · FNAF 监控终端风 · 自制纯界面库（原创实现）
    ────────────────────────────────────────────────────────────
    纯 UI 界面外壳，仅供界面设计练习与展示。
    所有控件只改界面本身：按钮只弹提示、开关只切动画，
    无任何注入、脚本执行、远程加载或游戏修改功能。
    本文件从零编写，未复制任何第三方库代码。

    视觉：CRT 监控终端
      · 磷光单色主题（绿 / 琥珀 / 青 / 红 四色实时切换）
      · 扫描线 / 噪点 / 暗角 / 跳帧 / REC 闪烁 / 12AM→6AM 时钟
      · 背景全部由代码绘制：噪点用运行时贴图生成，无需上传任何图片
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")
local AssetService = game:GetService("AssetService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- ══════════════ 主题（FNAF 监控终端） ══════════════

-- 磷光色板：四色主题，运行时可切换
local ACCENTS = {
	Green = Color3.fromRGB( 57, 255, 130), -- 经典磷光绿
	Amber = Color3.fromRGB(255, 176,   0), -- 老式琥珀单色屏
	Cyan  = Color3.fromRGB(  0, 229, 255), -- 冷光青
	Red   = Color3.fromRGB(255,  59,  48), -- 警报红
}

local Theme = {
	-- 深色基底（带一点磷光余晖的近黑）
	Background = Color3.fromRGB(  7,  11,   8),
	Panel      = Color3.fromRGB( 12,  18,  13),
	Card       = Color3.fromRGB( 16,  24,  17),
	Text       = Color3.fromRGB(190, 255, 210),
	SubText    = Color3.fromRGB(105, 150, 115),
	Line       = Color3.fromRGB( 40,  70,  45),

	-- 当前磷光色（Accent 切换时整体更新）
	Accent     = ACCENTS.Green,
	AccentName = "Green",

	-- 固定语义色
	RecDot     = Color3.fromRGB(255,  48,  48), -- REC 红点恒红
	Warn       = Color3.fromRGB(255, 176,   0),

	Font      = Enum.Font.Code,        -- 等宽：终端味
	FontBold  = Enum.Font.GothamBold,  -- 标题用粗体
	ClickSound = "rbxassetid://9120091126",

	-- CRT 效果开关（设置面板里可实时切换）
	Effects = {
		Scanlines = true,
		Noise     = true,
		Vignette  = true,
		RecBlink  = true,
		Clock     = true,
		Glitch    = true,
	},
}

-- 磷光色切换注册表：所有跟随主题色的元素在这里登记刷新函数
local accentWatchers = {}
local function watchAccent(fn)
	table.insert(accentWatchers, fn)
	fn(Theme.Accent)
end

local function setAccent(name)
	local c = ACCENTS[name]
	if not c then
		return false
	end
	Theme.Accent = c
	Theme.AccentName = name
	-- 联动派生色
	Theme.Text = c:Lerp(Color3.fromRGB(255, 255, 255), 0.55)
	Theme.SubText = c:Lerp(Color3.fromRGB(0, 0, 0), 0.45)
	Theme.Line = c:Lerp(Color3.fromRGB(0, 0, 0), 0.72)
	Theme.Panel = c:Lerp(Color3.fromRGB(0, 0, 0), 0.93)
	Theme.Card = c:Lerp(Color3.fromRGB(0, 0, 0), 0.9)
	for _, fn in ipairs(accentWatchers) do
		fn(c)
	end
	return true
end

-- ══════════════ 基础工具 ══════════════

local function make(className, props)
	local inst = Instance.new(className)
	local parent = nil
	for k, v in pairs(props) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	inst.Parent = parent
	return inst
end

local function round(inst, r)
	make("UICorner", { CornerRadius = UDim.new(0, r or 4), Parent = inst })
end

local function playClick()
	local s = Instance.new("Sound")
	s.SoundId = Theme.ClickSound
	s.Volume = 0.35
	s.PlaybackSpeed = 1.35 -- 短促电子音，像终端按键
	s.Parent = PlayerGui
	s:Play()
	Debris:AddItem(s, 3)
end

local SPRING = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SOFT = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function spring(obj, props, info)
	TweenService:Create(obj, info or SPRING, props):Play()
end

-- 磷光描边：细线 + 低透明度，跟随主题色
local function glowStroke(parent, thickness, transparency)
	local stroke = make("UIStroke", {
		Thickness = thickness or 1,
		Transparency = transparency or 0.55,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Theme.Accent,
		Parent = parent,
	})
	watchAccent(function(c)
		stroke.Color = c
	end)
	return stroke
end

-- 悬停回弹
local function hoverPop(btn)
	local sc = make("UIScale", { Scale = 1 }, btn)
	btn.MouseEnter:Connect(function()
		spring(sc, { Scale = 1.03 })
	end)
	btn.MouseLeave:Connect(function()
		spring(sc, { Scale = 1 })
	end)
	return sc
end

-- 拖动（鼠标 + 触屏）
local function enableDrag(handle, target)
	local dragging = false
	local dragStart, startPos
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = target.Position
		end
	end)
	handle.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			target.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end)
end

-- 像素字拼图：用小方块 Frame 拼出「AT」标志（纯 UI，无外部图片）
local PIXEL_GRID = {
	A = { "01110", "10001", "11111", "10001", "10001" },
	T = { "11111", "00100", "00100", "00100", "00100" },
}

local function pixelLogo(parent, cell, gap)
	cell = cell or 6
	gap = gap or 1
	local w = 5 * (cell + gap) - gap
	local holder = make("Frame", {
		Size = UDim2.fromOffset(w * 2 + gap * 4, w),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local order = { "A", "T" }
	for li, letterName in ipairs(order) do
		local grid = PIXEL_GRID[letterName]
		local letter = make("Frame", {
			Position = UDim2.new(0, (li - 1) * (w + gap * 4), 0, 0),
			Size = UDim2.fromOffset(w, w),
			BackgroundTransparency = 1,
			Parent = holder,
		})
		for r = 1, #grid do
			for c = 1, #grid[r] do
				if grid[r]:sub(c, c) == "1" then
					local px = make("Frame", {
						Position = UDim2.new(0, (c - 1) * (cell + gap), 0, (r - 1) * (cell + gap)),
						Size = UDim2.fromOffset(cell, cell),
						BackgroundColor3 = Theme.Accent,
						BorderSizePixel = 0,
						Parent = letter,
					})
					watchAccent(function(col)
						px.BackgroundColor3 = col
					end)
				end
			end
		end
	end
	return holder
end

-- 页签像素小图标：7×7 色块拼图（纯 UI，无 emoji）
local ICON_GRIDS = {
	home = { "0011100", "0111110", "1111111", "0111110", "0011000", "0110110", "0110110" },
	btn = { "0000000", "0011100", "0111110", "1111111", "1111111", "0111110", "0011100" },
	slider = { "0000000", "1110111", "0111110", "1110111", "0000000", "1111111", "0000000" },
	dd = { "1111111", "1000001", "1000001", "1110111", "0111100", "0011000", "0000000" },
	input = { "1111111", "1000001", "1011101", "1000001", "1111111", "0000000", "0000000" },
	tag = { "0001000", "0011100", "0111110", "1110111", "0111110", "0011100", "0001000" },
	gamepad = { "0000000", "0111110", "1111111", "1101011", "1111111", "0111110", "0000000" },
	bell = { "0011100", "0111110", "1111111", "1111111", "0000000", "0111110", "0010000" },
	fx = { "0001000", "0011100", "1111111", "0111110", "1111111", "0011100", "0001000" },
	cube = { "0001000", "0011100", "1111111", "1001001", "1001001", "0110110", "0001000" },
	key = { "0011100", "0100010", "0100010", "0011100", "0001000", "0011100", "0001000" },
	verify = { "0000000", "0000011", "0000110", "0011000", "1110000", "1100000", "0000000" },
	person = { "0011100", "0111110", "0111110", "0000000", "1111111", "1111111", "0111110" },
	gear = { "0010100", "0111010", "1111111", "1100011", "1111111", "0111010", "0010100" },
	cam = { "0011000", "0111110", "1111111", "1101011", "1101011", "1111111", "0011100" },
	eye = { "0000000", "0111110", "1101011", "1011101", "1101011", "0111110", "0000000" },
	ghost = { "0011100", "0111110", "1111111", "1101011", "1111111", "1111111", "0101010" },
	bear = { "0110110", "1111111", "1111111", "1101011", "1111111", "0111110", "0000000" },
}

local function pixelIcon(parent, name, cell, gap, color)
	cell = cell or 2
	gap = gap or 1
	local grid = ICON_GRIDS[name] or ICON_GRIDS.fx
	local w = 7 * (cell + gap) - gap
	local holder = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromOffset(w, w),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	for r = 1, 7 do
		local row = grid[r]
		for c = 1, 7 do
			if row:sub(c, c) == "1" then
				local px = make("Frame", {
					Position = UDim2.new(0, (c - 1) * (cell + gap), 0, (r - 1) * (cell + gap)),
					Size = UDim2.fromOffset(cell, cell),
					BackgroundColor3 = color or Theme.Accent,
					BorderSizePixel = 0,
					Parent = holder,
				})
				if not color then
					watchAccent(function(col)
						px.BackgroundColor3 = col
					end)
				end
			end
		end
	end
	return holder
end

-- ══════════════ CRT 背景引擎 ══════════════
-- 扫描线 / 噪点 / 暗角 / REC / 时钟 / 跳帧，全部代码绘制
-- 噪点用运行时贴图生成（EditableImage），无需上传任何图片

-- 全局效果开关登记：设置面板实时切换用
local CRTControllers = {}

local function setEffectAll(name, on)
	Theme.Effects[name] = on
	for _, c in ipairs(CRTControllers) do
		if c.apply then
			c.apply(name, on)
		end
	end
end

-- 运行时噪点贴图：生成一次随机灰度图，循环刷新
local function makeNoiseTexture()
	local ok, editable = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(96, 96) })
	end)
	if not ok or not editable then
		return nil, nil
	end
	local function redraw()
		local buf = Buffer.new(96 * 96 * 4)
		for i = 0, 96 * 96 - 1 do
			-- 随机磷光噪点：大部分暗，少量亮点
			local v = math.random() < 0.06 and math.random(140, 255) or math.random(0, 40)
			local off = i * 4
			buf.WriteU8(off, v)
			buf.WriteU8(off + 1, v)
			buf.WriteU8(off + 2, v)
			buf.WriteU8(off + 3, math.random(0, 90))
		end
		editable:WritePixelsBuffer(Vector2.new(0, 0), buf)
	end
	redraw()
	return editable, redraw
end

local function buildCRT(root)
	local ctrl = { refs = {} }
	local refs = ctrl.refs

	-- ── 扫描线：细横线阵列 ──
	local scanHost = make("Frame", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Parent = root,
	})
	refs.scanHost = scanHost
	for i = 0, 90 do
		local line = make("Frame", {
			Position = UDim2.new(0, 0, 0, i * 6),
			Size = UDim2.new(1, 0, 0, 2),
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 0.86,
			BorderSizePixel = 0,
			ZIndex = 6,
			Parent = scanHost,
		})
		table.insert(refs, line)
	end
	-- 滚动扫描带：一条缓慢下移的亮带
	local sweep = make("Frame", {
		Size = UDim2.new(1, 0, 0, 60),
		BackgroundColor3 = Theme.Accent,
		BackgroundTransparency = 0.97,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = scanHost,
	})
	refs.sweep = sweep
	watchAccent(function(c)
		sweep.BackgroundColor3 = c
	end)
	local sweepT = 0
	local sweepConn = RunService.RenderStepped:Connect(function(dt)
		if not Theme.Effects.Scanlines then
			sweep.Visible = false
			return
		end
		sweep.Visible = true
		sweepT = (sweepT + dt * 0.06) % 1.2
		sweep.Position = UDim2.new(0, 0, sweepT - 0.1, 0)
	end)
	table.insert(refs, { destroyConn = sweepConn })

	-- ── 暗角：四边渐变压暗 ──
	local vigHost = make("Frame", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 7,
		Parent = root,
	})
	refs.vigHost = vigHost
	local function edge(anchor, pos, size, rot)
		local f = make("Frame", {
			AnchorPoint = anchor,
			Position = pos,
			Size = size,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 7,
			Parent = vigHost,
		})
		make("UIGradient", {
			Rotation = rot,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.45),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = f,
		})
		return f
	end
	edge(Vector2.new(0, 0), UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 70), 90)
	edge(Vector2.new(0, 1), UDim2.new(0, 0, 1, 0), UDim2.new(1, 0, 0, 70), -90)
	edge(Vector2.new(0, 0), UDim2.new(0, 0, 0, 0), UDim2.new(0, 60, 1, 0), 0)
	edge(Vector2.new(1, 0), UDim2.new(1, 0, 0, 0), UDim2.new(0, 60, 1, 0), 180)

	-- ── 噪点：运行时贴图平铺 ──
	local noiseLabel = make("ImageLabel", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		ImageTransparency = 0.93,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(96, 96),
		ZIndex = 5,
		Parent = root,
	})
	refs.noiseLabel = noiseLabel
	local editable, redraw = makeNoiseTexture()
	if editable then
		pcall(function()
			noiseLabel.Content = Content.fromObject(editable)
		end)
		-- 每 0.12 秒重绘一次噪点，制造雪花闪烁
		task.spawn(function()
			while noiseLabel.Parent do
				if Theme.Effects.Noise then
					noiseLabel.Visible = true
					redraw()
				else
					noiseLabel.Visible = false
				end
				task.wait(0.12)
			end
		end)
	else
		noiseLabel.Visible = false
	end

	-- ── REC 闪烁 ──
	local rec = make("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.fromOffset(90, 18),
		BackgroundTransparency = 1,
		Text = "● REC",
		TextSize = 13,
		Font = Theme.FontBold,
		TextColor3 = Theme.RecDot,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 9,
		Parent = root,
	})
	refs.rec = rec
	task.spawn(function()
		while rec.Parent do
			rec.TextTransparency = Theme.Effects.RecBlink and 0 or 1
			task.wait(0.7)
			rec.TextTransparency = 1
			task.wait(0.7)
		end
	end)

	-- ── 12AM→6AM 时钟 ──
	local clock = make("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 28),
		Size = UDim2.fromOffset(90, 18),
		BackgroundTransparency = 1,
		Text = "12 AM",
		TextSize = 14,
		Font = Theme.FontBold,
		TextColor3 = Theme.Accent,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 9,
		Parent = root,
	})
	refs.clock = clock
	watchAccent(function(c)
		clock.TextColor3 = c
	end)
	task.spawn(function()
		local hour = 12
		while clock.Parent do
			if Theme.Effects.Clock then
				clock.Visible = true
				clock.Text = tostring(hour) .. " AM"
				hour = (hour % 6) + 1 -- 12→1→2→…→6→12
			else
				clock.Visible = false
			end
			task.wait(30)
		end
	end)

	-- ── 跳帧撕裂：随机横条闪现 ──
	task.spawn(function()
		while root.Parent do
			local waitT = 3 + math.random() * 6
			task.wait(waitT)
			if Theme.Effects.Glitch and root.Parent then
				local tear = make("Frame", {
					Position = UDim2.new(0, 0, math.random(10, 90) / 100, 0),
					Size = UDim2.new(1, 0, 0, 2 + math.random(0, 5)),
					BackgroundColor3 = Theme.Accent,
					BackgroundTransparency = 0.35,
					BorderSizePixel = 0,
					ZIndex = 8,
					Parent = root,
				})
				task.wait(0.05 + math.random() * 0.08)
				tear:Destroy()
			end
		end
	end)

	-- 效果开关应用
	function ctrl.apply(name, on)
		if name == "Scanlines" then
			for _, line in ipairs(refs) do
				if typeof(line) == "Instance" then
					line.Visible = on
				end
			end
			scanHost.Visible = on
		elseif name == "Noise" then
			noiseLabel.Visible = on
		elseif name == "Vignette" then
			vigHost.Visible = on
		elseif name == "RecBlink" then
			rec.Visible = on
		elseif name == "Clock" then
			clock.Visible = on
		end
	end

	table.insert(CRTControllers, ctrl)
	return ctrl
end

-- 3D 小组件：ViewportFrame 自转立方体（纯界面装饰，不碰游戏世界）
local function spinCube(parent, sizePx, color, opts)
	opts = opts or {}
	local vp = make("ViewportFrame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromOffset(sizePx, sizePx),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(90, 130, 100),
		LightColor = Color3.fromRGB(255, 255, 255),
		LightDirection = Vector3.new(-0.5, -1, -2),
		Parent = parent,
	})
	local world = make("WorldModel", { Parent = vp })
	local cam = make("Camera", { Parent = vp, FieldOfView = 40 })
	vp.CurrentCamera = cam
	cam.CFrame = CFrame.new(0, 0, 7)
	local part = make("Part", {
		Size = Vector3.new(2, 2, 2),
		Color = color or Theme.Accent,
		Material = Enum.Material.Neon,
		Transparency = opts.Transparency or 0,
		Anchored = true,
		Parent = world,
	})
	watchAccent(function(c)
		if not opts.Color then
			part.Color = c
		end
	end)
	local speed = opts.Speed or 1
	local bob = opts.Bob or 0
	RunService.RenderStepped:Connect(function(t)
		part.CFrame = CFrame.new(0, bob * math.sin(t * 1.3), 0)
			* CFrame.Angles(t * 0.7 * speed, t * 1.1 * speed, 0)
	end)
	return vp
end

-- ══════════════ 窗口 ══════════════

local ATLib = {}
ATLib._windows = {}

function ATLib.CreateWindow(cfg)
	cfg = cfg or {}

	local screen = make("ScreenGui", {
		Name = "ATLib_" .. (cfg.Folder or "Main"),
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = PlayerGui,
	})

	-- 主窗口：监控终端外壳
	local root = make("Frame", {
		Size = cfg.Size or UDim2.fromOffset(560, 380),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Background,
		BackgroundTransparency = 0.04,
		Visible = false,
		Parent = screen,
	})
	round(root, 6)
	glowStroke(root, 1.5, 0.4)
	local rootScale = make("UIScale", { Scale = 0.86 }, root)

	local blur = make("BlurEffect", { Size = 0, Parent = Lighting })

	-- CRT 背景层（扫描线/噪点/暗角/REC/时钟/跳帧）
	buildCRT(root)

	-- 缩小态图标：CRT 摄像头眼，可拖动
	local miniBtn = make("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(56, 56),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0.05,
		Text = "",
		AutoButtonColor = false,
		Parent = screen,
	})
	round(miniBtn, 6)
	glowStroke(miniBtn, cfg.StrokeThickness or 1.5, 0.3)
	spinCube(miniBtn, 34, Theme.Accent)
	enableDrag(miniBtn, miniBtn)

	local opened = false
	local function setOpen(state)
		opened = state
		if opened then
			miniBtn.Visible = false
			root.Position = UDim2.new(0.5, 0, 0.5, 0)
			root.Visible = true
			rootScale.Scale = 0.86
			spring(rootScale, { Scale = 1 })
			TweenService:Create(blur, TweenInfo.new(0.25), { Size = 10 }):Play()
		else
			local viewSize = screen.AbsoluteSize
			local center = root.AbsolutePosition + root.AbsoluteSize / 2
			miniBtn.Position = UDim2.fromOffset(
				math.clamp(center.X, 40, math.max(viewSize.X - 40, 40)),
				math.clamp(center.Y, 40, math.max(viewSize.Y - 40, 40))
			)
			miniBtn.Visible = true
			spring(rootScale, { Scale = 0.86 })
			TweenService:Create(blur, TweenInfo.new(0.25), { Size = 0 }):Play()
			task.delay(0.26, function()
				if not opened then
					root.Visible = false
				end
			end)
		end
	end

	miniBtn.MouseButton1Down:Connect(function()
		playClick()
		setOpen(not opened)
	end)

	-- 标题栏：CAM 编号 + 标题 + 关闭
	local titleBar = make("Frame", {
		Size = UDim2.new(1, 0, 0, 50),
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		ZIndex = 10,
		Parent = root,
	})
	make("Frame", { -- 标题栏底部分隔亮线
		Position = UDim2.new(0, 0, 1, -1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Theme.Accent,
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		ZIndex = 10,
		Parent = titleBar,
	})
	make("TextLabel", {
		Position = UDim2.new(0, 16, 0, 7),
		Size = UDim2.new(1, -110, 0, 18),
		BackgroundTransparency = 1,
		Text = cfg.Title or "AT 窗口",
		TextSize = 16,
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 11,
		Parent = titleBar,
	})
	make("TextLabel", {
		Position = UDim2.new(0, 16, 0, 27),
		Size = UDim2.new(1, -110, 0, 14),
		BackgroundTransparency = 1,
		Text = cfg.Author or "",
		TextSize = 11,
		Font = Theme.Font,
		TextColor3 = Theme.SubText,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 11,
		Parent = titleBar,
	})

	local closeBtn = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = Theme.Card,
		BackgroundTransparency = 0.2,
		Text = "✕",
		TextSize = 14,
		Font = Theme.FontBold,
		TextColor3 = Theme.SubText,
		AutoButtonColor = false,
		ZIndex = 11,
		Parent = titleBar,
	})
	round(closeBtn, 4)
	glowStroke(closeBtn, 1, 0.6)
	closeBtn.MouseButton1Down:Connect(function()
		playClick()
		setOpen(false)
	end)

	-- 侧边栏 + 内容区
	local sideFrac = cfg.SideBarWidth or 0.34
	local sidebar = make("ScrollingFrame", {
		Position = UDim2.new(0, 0, 0, 50),
		Size = UDim2.new(sideFrac, 0, 1, -50),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ZIndex = 10,
		Parent = root,
	})
	local content = make("Frame", {
		Position = UDim2.new(sideFrac, 0, 0, 50),
		Size = UDim2.new(1 - sideFrac, 0, 1, -50),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = root,
	})

	-- 选中高亮条
	local highlight = make("Frame", {
		Size = UDim2.new(1, -12, 0, 38),
		Position = UDim2.new(0, 6, 0, 6),
		BackgroundColor3 = Theme.Accent,
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
		ZIndex = 10,
		Parent = sidebar,
	})
	round(highlight, 4)

	make("UIListLayout", {
		Padding = UDim.new(0, 8),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = sidebar,
	})

	local win = {}
	local pages = {}
	local tabBtns = {}
	local tabLabels = {}

	local function moveToTab(i, animate)
		local btn = tabBtns[i]
		if not btn then
			return
		end
		local y = btn.AbsolutePosition.Y - sidebar.AbsolutePosition.Y + sidebar.CanvasPosition
		local target = UDim2.new(0, 6, 0, math.max(y, 6))
		if animate then
			spring(highlight, { Position = target })
		else
			highlight.Position = target
		end
		for idx, b in ipairs(tabBtns) do
			local col = (idx == i) and Theme.Accent or Theme.Text
			b.TextColor3 = col
			if tabLabels[idx] then
				tabLabels[idx].TextColor3 = col
			end
		end
		for idx, p in ipairs(pages) do
			p.Visible = (idx == i)
		end
	end

	function win:Tab(t)
		t = t or {}
		local index = #pages + 1

		local page = make("ScrollingFrame", {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Visible = false,
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 3,
			ZIndex = 10,
			Parent = content,
		})
		make("UIPadding", {
			PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10),
			PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10),
			Parent = page,
		})
		make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = page })

		local btn = make("TextButton", {
			Size = UDim2.new(1, -12, 0, 40),
			BackgroundColor3 = Theme.Card,
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 11,
			LayoutOrder = index,
			Parent = sidebar,
		})
		round(btn, 4)

		-- 页签小图标：暗色芯片 + 像素图标
		local chip = make("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 7, 0.5, 0),
			Size = UDim2.fromOffset(26, 26),
			BackgroundColor3 = Theme.Accent,
			BackgroundTransparency = 0.85,
			BorderSizePixel = 0,
			ZIndex = 12,
			Parent = btn,
		})
		round(chip, 4)
		glowStroke(chip, 1, 0.6)
		pixelIcon(chip, t.Icon or "fx", 2, 1, nil)

		local label = make("TextLabel", {
			Position = UDim2.new(0, 40, 0, 0),
			Size = UDim2.new(1, -46, 1, 0),
			BackgroundTransparency = 1,
			Text = t.Title or "页签",
			TextSize = 14,
			Font = Theme.FontBold,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 12,
			Parent = btn,
		})
		tabLabels[index] = label

		hoverPop(btn)
		btn.MouseButton1Down:Connect(function()
			playClick()
			moveToTab(index, true)
		end)

		pages[index] = page
		tabBtns[index] = btn
		task.defer(moveToTab, index, false)

		local tabObj = {}

		-- 通用卡片：终端面板（方角 + 磷光细框）
		local function newCard(minHeight)
			local card = make("Frame", {
				BackgroundColor3 = Theme.Card,
				BackgroundTransparency = 0.25,
				Size = UDim2.new(1, -8, 0, minHeight or 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BorderSizePixel = 0,
				ZIndex = 11,
				Parent = page,
			})
			round(card, 4)
			glowStroke(card, 1, 0.7)
			make("UIPadding", {
				PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14),
				PaddingTop = UDim.new(0, 11), PaddingBottom = UDim.new(0, 11),
				Parent = card,
			})
			return card
		end

		local function addTitle(card, text)
			return make("TextLabel", {
				Size = UDim2.new(1, -64, 0, 16),
				BackgroundTransparency = 1,
				Text = text or "",
				TextSize = 14,
				Font = Theme.FontBold,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 12,
				Parent = card,
			})
		end

		local function addDesc(card, text)
			if not text or text == "" then
				return nil
			end
			return make("TextLabel", {
				Position = UDim2.new(0, 0, 0, 20),
				Size = UDim2.new(1, -64, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Text = text,
				TextSize = 11,
				Font = Theme.Font,
				TextColor3 = Theme.SubText,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 12,
				Parent = card,
			})
		end

		function tabObj:Section(t)
			t = t or {}
			local card = newCard()
			local label = make("TextLabel", {
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Text = t.Title or "",
				TextSize = 13,
				Font = Theme.Font,
				TextColor3 = Theme.SubText,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 12,
				Parent = card,
			})
			return label
		end

		function tabObj:Button(t)
			t = t or {}
			local card = newCard()
			addTitle(card, t.Title)
			addDesc(card, t.Desc)
			hoverPop(card)
			card.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					playClick()
					if t.Callback then
						t.Callback()
					end
				end
			end)
			return card
		end

		function tabObj:Toggle(t)
			t = t or {}
			local card = newCard()
			addTitle(card, t.Title)
			addDesc(card, t.Desc)

			local state = t.Value == true
			local track = make("Frame", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 0, 0, 1),
				Size = UDim2.fromOffset(44, 24),
				BackgroundColor3 = state and Theme.Accent or Theme.Line,
				BorderSizePixel = 0,
				ZIndex = 12,
				Parent = card,
			})
			round(track, 4)
			local knob = make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = state and UDim2.new(1, -13, 0.5, 0) or UDim2.new(0, 13, 0.5, 0),
				Size = UDim2.fromOffset(18, 18),
				BackgroundColor3 = Theme.Background,
				BorderSizePixel = 0,
				ZIndex = 13,
				Parent = track,
			})
			round(knob, 3)

			local function set(state2)
				state = state2
				spring(knob, {
					Position = state2 and UDim2.new(1, -13, 0.5, 0) or UDim2.new(0, 13, 0.5, 0),
				})
				spring(track, { BackgroundColor3 = state2 and Theme.Accent or Theme.Line })
				if t.Callback then
					t.Callback(state2)
				end
			end

			local hit = make("TextButton", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 0, 0, 0),
				Size = UDim2.fromOffset(52, 30),
				BackgroundTransparency = 1,
				Text = "",
				ZIndex = 13,
				Parent = card,
			})
			hit.MouseButton1Down:Connect(function()
				playClick()
				set(not state)
			end)
			return { Set = set, Get = function() return state end }
		end

		function tabObj:Slider(t)
			t = t or {}
			local cfgV = t.Value or {}
			local minV = cfgV.Min or 1
			local maxV = cfgV.Max or 5
			local value = cfgV.Default or minV

			local card = newCard(78)
			addTitle(card, t.Title)
			local valueLabel = make("TextLabel", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 0, 0, 0),
				Size = UDim2.fromOffset(40, 16),
				BackgroundTransparency = 1,
				Text = tostring(value),
				TextSize = 13,
				Font = Theme.FontBold,
				TextColor3 = Theme.Accent,
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 12,
				Parent = card,
			})

			local bar = make("Frame", {
				Position = UDim2.new(0, 4, 0, 48),
				Size = UDim2.new(1, -8, 0, 6),
				BackgroundColor3 = Theme.Line,
				BorderSizePixel = 0,
				ZIndex = 12,
				Parent = card,
			})
			round(bar, 2)
			local fill = make("Frame", {
				Size = UDim2.new((value - minV) / (maxV - minV), 0, 1, 0),
				BackgroundColor3 = Theme.Accent,
				BorderSizePixel = 0,
				ZIndex = 13,
				Parent = bar,
			})
			round(fill, 2)
			local knob = make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new((value - minV) / (maxV - minV), 0, 0.5, 0),
				Size = UDim2.fromOffset(16, 16),
				BackgroundColor3 = Theme.Background,
				BorderSizePixel = 0,
				ZIndex = 14,
				Parent = bar,
			})
			round(knob, 3)
			glowStroke(knob, 1.5, 0.3)

			local function apply(v)
				v = math.clamp(v, minV, maxV)
				value = v
				local alpha = (v - minV) / (maxV - minV)
				fill.Size = UDim2.new(alpha, 0, 1, 0)
				knob.Position = UDim2.new(alpha, 0, 0.5, 0)
				valueLabel.Text = tostring(v)
				if t.Callback then
					t.Callback(v)
				end
			end

			local sliding = false
			local function fromX(x)
				local alpha = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
				apply(minV + alpha * (maxV - minV))
			end
			bar.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					sliding = true
					playClick()
					fromX(input.Position.X)
				end
			end)
			bar.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					sliding = false
				end
			end)
			UserInputService.InputChanged:Connect(function(input)
				if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
					fromX(input.Position.X)
				end
			end)
			return { Set = apply, Get = function() return value end }
		end

		function tabObj:Paragraph(t)
			t = t or {}
			local card = newCard()
			addTitle(card, t.Title)
			local desc = make("TextLabel", {
				Position = UDim2.new(0, 0, 0, 20),
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Text = t.Desc or "",
				TextSize = 12,
				Font = Theme.Font,
				TextColor3 = Theme.SubText,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 12,
				Parent = card,
			})
			return {
				SetDesc = function(text)
					desc.Text = text
				end,
			}
		end

		function tabObj:Dropdown(t)
			t = t or {}
			local options = t.Options or {}
			local card = newCard()
			addTitle(card, t.Title)

			local current = t.Default or (options[1] and tostring(options[1]) or "")
			local selBtn = make("TextButton", {
				Position = UDim2.new(0, 0, 0, 22),
				Size = UDim2.new(1, 0, 0, 30),
				BackgroundColor3 = Theme.Panel,
				BackgroundTransparency = 0.1,
				Text = current .. "  ▾",
				TextSize = 13,
				Font = Theme.Font,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				AutoButtonColor = false,
				ZIndex = 12,
				Parent = card,
			})
			round(selBtn, 4)
			glowStroke(selBtn, 1, 0.7)
			make("UIPadding", { PaddingLeft = UDim.new(0, 8), Parent = selBtn })

			local list = make("Frame", {
				Position = UDim2.new(0, 0, 0, 56),
				Size = UDim2.new(1, 0, 0, 0),
				BackgroundTransparency = 1,
				Visible = false,
				ZIndex = 12,
				Parent = card,
			})
			make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

			local expanded = false
			for i, opt in ipairs(options) do
				local ob = make("TextButton", {
					Size = UDim2.new(1, 0, 0, 26),
					BackgroundColor3 = Theme.Panel,
					BackgroundTransparency = 0.15,
					Text = tostring(opt),
					TextSize = 12,
					Font = Theme.Font,
					TextColor3 = Theme.Text,
					AutoButtonColor = false,
					LayoutOrder = i,
					ZIndex = 13,
					Parent = list,
				})
				round(ob, 4)
				ob.MouseButton1Down:Connect(function()
					playClick()
					current = tostring(opt)
					selBtn.Text = current .. "  ▾"
					expanded = false
					list.Visible = false
					if t.Callback then
						t.Callback(current)
					end
				end)
			end

			selBtn.MouseButton1Down:Connect(function()
				playClick()
				expanded = not expanded
				list.Visible = expanded
			end)

			return { Get = function() return current end }
		end

		function tabObj:Input(t)
			t = t or {}
			local card = newCard()
			addTitle(card, t.Title)

			local box = make("TextBox", {
				Position = UDim2.new(0, 0, 0, 22),
				Size = UDim2.new(1, 0, 0, 30),
				BackgroundColor3 = Theme.Panel,
				BackgroundTransparency = 0.1,
				Text = "",
				PlaceholderText = t.Placeholder or "输入…",
				PlaceholderColor3 = Theme.SubText,
				TextSize = 13,
				Font = Theme.Font,
				TextColor3 = Theme.Accent,
				TextXAlignment = Enum.TextXAlignment.Left,
				ClearTextOnFocus = false,
				ZIndex = 12,
				Parent = card,
			})
			round(box, 4)
			glowStroke(box, 1, 0.7)
			make("UIPadding", { PaddingLeft = UDim.new(0, 8), Parent = box })

			box.FocusLost:Connect(function(enterPressed)
				if enterPressed and t.Callback then
					t.Callback(box.Text)
				end
			end)

			return { Get = function() return box.Text end }
		end

		-- 开放卡片：给演示页自由拼装自定义内容（纯 UI）
		function tabObj:NewCard(minHeight)
			return newCard(minHeight)
		end

		return tabObj
	end

	function win:SelectTab(i)
		moveToTab(i, true)
	end

	-- 通知弹窗：终端系统消息样式
	local holder = make("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 14),
		Size = UDim2.new(0, 250, 1, -28),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	make("UIListLayout", {
		Padding = UDim.new(0, 8),
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = holder,
	})

	function win:Notify(t)
		t = t or {}
		local toast = make("Frame", {
			BackgroundColor3 = Theme.Panel,
			BackgroundTransparency = 0.05,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BorderSizePixel = 0,
			Parent = holder,
		})
		round(toast, 4)
		glowStroke(toast, 1, 0.4)
		make("UIPadding", {
			PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
			PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9),
			Parent = toast,
		})
		make("TextLabel", {
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Text = "» " .. (t.Title or "通知"),
			TextSize = 14,
			Font = Theme.FontBold,
			TextColor3 = Theme.Accent,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = toast,
		})
		if t.Content and t.Content ~= "" then
			make("TextLabel", {
				Position = UDim2.new(0, 0, 0, 20),
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Text = t.Content,
				TextSize = 12,
				Font = Theme.Font,
				TextColor3 = Theme.SubText,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = toast,
			})
		end

		local sc = make("UIScale", { Scale = 0.7 }, toast)
		spring(sc, { Scale = 1 })

		task.delay(t.Duration or 3, function()
			local tw = TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.7 })
			tw:Play()
			tw.Completed:Wait()
			toast:Destroy()
		end)
	end

	table.insert(ATLib._windows, win)
	win.RootFrame = root
	return win
end

-- ══════════════════════════════════════════════
-- 演示界面：AT 脚本主界面（纯展示，无真实功能）
-- ══════════════════════════════════════════════

local Window = ATLib.CreateWindow({
	Title = "AT SCRIPT // CAM-01",
	Author = "监控终端 · FNAF TERMINAL · v15",
	Folder = "AT-HUB",
	Size = UDim2.fromOffset(560, 380),
})

-- ── 主面板 ──
local mainTab = Window:Tab({ Title = "主面板", Icon = "cam" })

-- 英雄卡：终端启动画面风格
local hero = mainTab:NewCard(100)
make("TextLabel", {
	Position = UDim2.new(0, 4, 0, 12),
	Size = UDim2.new(1, -8, 0, 26),
	BackgroundTransparency = 1,
	Text = "AT SCRIPT",
	TextSize = 24,
	Font = Theme.FontBold,
	TextColor3 = Theme.Accent,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = hero,
})
make("TextLabel", {
	Position = UDim2.new(0, 4, 0, 44),
	Size = UDim2.new(1, -8, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	Text = "> FNAF 监控终端界面库\n> 纯界面外壳 · 仅供界面设计练习与展示\n> 背景全部代码绘制，无外部图片",
	TextSize = 12,
	Font = Theme.Font,
	TextColor3 = Theme.SubText,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = hero,
})

mainTab:Section({ Title = "欢迎使用 AT 脚本 · 本界面为纯展示外壳，所有开关按钮只改界面本身" })

-- 玩家名片卡：像素标志头像 + ONLINE
local playerCard = mainTab:NewCard(56)
local avatar = make("Frame", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 4, 0.5, 0),
	Size = UDim2.fromOffset(38, 38),
	BackgroundColor3 = Theme.Panel,
	BorderSizePixel = 0,
	Parent = playerCard,
})
round(avatar, 4)
glowStroke(avatar, 1, 0.5)
local avatarLogo = pixelLogo(avatar, 2, 1)
avatarLogo.AnchorPoint = Vector2.new(0.5, 0.5)
avatarLogo.Position = UDim2.new(0.5, 0, 0.5, 0)
make("TextLabel", {
	Position = UDim2.new(0, 52, 0, 7),
	Size = UDim2.new(1, -96, 0, 16),
	BackgroundTransparency = 1,
	Text = "AT 用户",
	TextSize = 14,
	Font = Theme.FontBold,
	TextColor3 = Theme.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = playerCard,
})
make("TextLabel", {
	Position = UDim2.new(0, 52, 0, 28),
	Size = UDim2.new(1, -96, 0, 14),
	BackgroundTransparency = 1,
	Text = "● ONLINE",
	TextSize = 11,
	Font = Theme.Font,
	TextColor3 = Theme.Accent,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = playerCard,
})
local cardBtn = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -4, 0.5, 0),
	Size = UDim2.fromOffset(26, 26),
	BackgroundColor3 = Theme.Accent,
	BackgroundTransparency = 0.75,
	Text = "›",
	TextSize = 16,
	Font = Theme.FontBold,
	TextColor3 = Theme.Accent,
	AutoButtonColor = false,
	Parent = playerCard,
})
round(cardBtn, 4)
cardBtn.MouseButton1Down:Connect(function()
	playClick()
	Window:Notify({ Title = "玩家名片", Content = "演示：仅界面展示", Duration = 2 })
end)

local status = mainTab:Paragraph({
	Title = "运行状态",
	Desc = "版本: v15 FNAF\n状态: 待机\n模式: 纯界面外壳",
})

mainTab:Button({
	Title = "一键开始",
	Desc = "演示按钮：点击只弹提示",
	Callback = function()
		Window:Notify({ Title = "已开始", Content = "演示：本界面无真实功能", Duration = 3 })
		status:SetDesc("版本: v15 FNAF\n状态: 运行中（演示）\n模式: 纯界面外壳")
	end,
})

mainTab:Button({
	Title = "全部停止",
	Callback = function()
		Window:Notify({ Title = "已停止", Content = "演示：本次运行 0 秒", Duration = 3 })
		status:SetDesc("版本: v15 FNAF\n状态: 待机\n模式: 纯界面外壳")
	end,
})

mainTab:Button({
	Title = "刷新数据",
	Callback = function()
		Window:Notify({ Title = "数据已刷新", Duration = 2 })
	end,
})

mainTab:Toggle({ Title = "自动瞄准", Desc = "纯展示开关", Value = false, Callback = function() end })
mainTab:Toggle({ Title = "透视框", Desc = "纯展示开关", Value = false, Callback = function() end })
mainTab:Toggle({ Title = "飞行", Desc = "纯展示开关", Value = false, Callback = function() end })

-- ── 按钮页 ──
local btnTab = Window:Tab({ Title = "按钮", Icon = "btn" })
btnTab:Section({ Title = "按钮样式展示：点击只弹通知" })
btnTab:Button({
	Title = "普通按钮",
	Desc = "带说明文字的按钮",
	Callback = function()
		Window:Notify({ Title = "按钮触发", Content = "普通按钮被点击", Duration = 2 })
	end,
})
btnTab:Button({
	Title = "主要操作",
	Desc = "常用的高频操作位",
	Callback = function()
		Window:Notify({ Title = "主要操作", Content = "已执行（演示）", Duration = 2 })
	end,
})
btnTab:Button({
	Title = "危险操作",
	Desc = "确认类操作的样式",
	Callback = function()
		Window:Notify({ Title = "危险操作", Content = "已忽略（演示）", Duration = 2 })
	end,
})

-- ── 滑块页 ──
local sliderTab = Window:Tab({ Title = "滑块", Icon = "slider" })
sliderTab:Section({ Title = "滑块样式展示：只改界面数值" })
sliderTab:Slider({ Title = "界面透明度", Value = { Default = 80, Min = 10, Max = 100 }, Callback = function() end })
sliderTab:Slider({ Title = "动画速度", Value = { Default = 3, Min = 1, Max = 5 }, Callback = function() end })
sliderTab:Slider({ Title = "音效音量", Value = { Default = 45, Min = 0, Max = 100 }, Callback = function() end })

-- ── 下拉式页 ──
local ddTab = Window:Tab({ Title = "下拉式", Icon = "dd" })
ddTab:Section({ Title = "下拉选择样式展示" })
ddTab:Dropdown({
	Title = "终端风格",
	Options = { "FNAF 监控", "老式琥珀屏", "冷光青屏" },
	Default = "FNAF 监控",
	Callback = function() end,
})
ddTab:Dropdown({
	Title = "语言",
	Options = { "简体中文", "English", "日本語" },
	Default = "简体中文",
	Callback = function() end,
})

-- ── 输入框页 ──
local inputTab = Window:Tab({ Title = "输入框", Icon = "input" })
inputTab:Section({ Title = "输入框样式展示：内容只留在界面内" })
inputTab:Input({ Title = "昵称", Placeholder = "输入昵称…", Callback = function() end })
inputTab:Input({ Title = "备注", Placeholder = "输入备注…", Callback = function() end })

-- ── 标签页 ──
local labelTab = Window:Tab({ Title = "标签", Icon = "tag" })
labelTab:Section({ Title = "使用提示" })
labelTab:Section({ Title = "本界面为纯 UI 外壳，所有控件只改界面本身" })
labelTab:Section({ Title = "加载后点屏幕边的 AT 摄像头按钮开合窗口" })
labelTab:Section({ Title = "摄像头按钮可以按住拖到顺手的位置" })

-- ── 特效页 ──
local fxTab = Window:Tab({ Title = "特效", Icon = "fx" })
fxTab:Section({ Title = "特效卡展示：选中卡描边变磷光色" })

local fxNames = { "关闭", "代码雨", "下雨", "花瓣", "星空", "雪花", "错误" }
local selectedStroke = nil
for _, fxName in ipairs(fxNames) do
	local card = fxTab:Button({
		Title = fxName,
		Desc = "点击选中（演示：不做全屏特效）",
		Callback = function()
			if selectedStroke then
				selectedStroke.Color = Theme.Line
			end
			selectedStroke = card:FindFirstChildOfClass("UIStroke")
			if selectedStroke then
				selectedStroke.Color = Theme.Accent
			end
			Window:Notify({ Title = "特效: " .. fxName, Content = "演示：仅界面提示", Duration = 2 })
		end,
	})
end

-- 3D 旋钮：拖动旋转（纯界面演示）
local knobCard = fxTab:NewCard(84)
make("TextLabel", {
	Position = UDim2.new(0, 0, 0, 2),
	Size = UDim2.new(1, 0, 0, 14),
	BackgroundTransparency = 1,
	Text = "3D 旋钮（拖动）",
	TextSize = 13,
	Font = Theme.FontBold,
	TextColor3 = Theme.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = knobCard,
})
local knob = make("TextButton", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 8, 0.5, 8),
	Size = UDim2.fromOffset(52, 52),
	BackgroundColor3 = Theme.Panel,
	Text = "",
	AutoButtonColor = false,
	Parent = knobCard,
})
round(knob, 4)
glowStroke(knob, 1, 0.5)
local knobHost = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(1, -12, 1, -12),
	BackgroundTransparency = 1,
	Parent = knob,
})
local knobPointer = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 2),
	Size = UDim2.fromOffset(3, 12),
	BackgroundColor3 = Theme.Accent,
	BorderSizePixel = 0,
	Parent = knobHost,
})
watchAccent(function(c)
	knobPointer.BackgroundColor3 = c
end)
local knobVal = make("TextLabel", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -6, 0.5, 8),
	Size = UDim2.fromOffset(60, 18),
	BackgroundTransparency = 1,
	Text = "0%",
	TextSize = 16,
	Font = Theme.FontBold,
	TextColor3 = Theme.Text,
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = knobCard,
})
local knobDragging = false
knob.MouseButton1Down:Connect(function()
	playClick()
	knobDragging = true
end)
UserInputService.InputChanged:Connect(function(input)
	if not knobDragging then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local center = knob.AbsolutePosition + knob.AbsoluteSize / 2
	local ang = math.deg(math.atan2(input.Position.Y - center.Y, input.Position.X - center.X)) + 90
	knobHost.Rotation = ang
	knobVal.Text = math.floor(((ang % 360) / 360) * 100 + 0.5) .. "%"
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		knobDragging = false
	end
end)

-- ── 验证页 ──
local verifyTab = Window:Tab({ Title = "验证", Icon = "key" })
verifyTab:Section({ Title = "密钥页展示：不做任何网络请求，验证只弹提示" })
verifyTab:Input({ Title = "输入密钥", Placeholder = "请输入…", Callback = function() end })

local vCard = verifyTab:NewCard(76)
local vState = make("TextLabel", {
	Position = UDim2.new(0, 0, 0, 4),
	Size = UDim2.new(1, 0, 0, 16),
	BackgroundTransparency = 1,
	Text = "未验证",
	TextSize = 13,
	Font = Theme.FontBold,
	TextColor3 = Theme.Warn,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = vCard,
})
local vLoader = spinCube(vCard, 26, Theme.Accent)
vLoader.AnchorPoint = Vector2.new(1, 0)
vLoader.Position = UDim2.new(1, -13, 0, 10)

local vBtn = make("TextButton", {
	Position = UDim2.new(0, 0, 0, 30),
	Size = UDim2.new(1, 0, 0, 32),
	BackgroundColor3 = Theme.Accent,
	BackgroundTransparency = 0.6,
	Text = "验证",
	TextSize = 14,
	Font = Theme.FontBold,
	TextColor3 = Theme.Accent,
	AutoButtonColor = false,
	Parent = vCard,
})
round(vBtn, 4)
glowStroke(vBtn, 1, 0.4)
vBtn.MouseButton1Down:Connect(function()
	playClick()
	Window:Notify({ Title = "验证", Content = "仅为界面演示，不做任何验证", Duration = 3 })
end)

-- ── 3D 测试页 ──
local tdTab = Window:Tab({ Title = "3D 测试", Icon = "cube" })
tdTab:Section({ Title = "3D 预览：纯界面内的模型展示，不碰游戏世界" })

local vpCard = tdTab:NewCard(170)
local vp = make("ViewportFrame", {
	Size = UDim2.new(1, 0, 0, 150),
	BackgroundColor3 = Theme.Background,
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	Ambient = 1.2,
	LightColor = Color3.fromRGB(255, 255, 255),
	LightDirection = Vector3.new(-0.6, -1, -0.5),
	Parent = vpCard,
})
round(vp, 4)

local vpWorld = make("WorldModel", { Parent = vp })
local vpCam = make("Camera", { Parent = vp })
vp.CurrentCamera = vpCam
vpCam.CFrame = CFrame.lookAt(Vector3.new(4.5, 3.8, 7.5), Vector3.new(0, 0.9, 0))

local cube = make("Part", {
	Shape = Enum.PartType.Block,
	Size = Vector3.new(2, 2, 2),
	Color = Theme.Accent,
	Material = Enum.Material.Neon,
	Anchored = true,
	CFrame = CFrame.new(-1.7, 1, 0),
	Parent = vpWorld,
})

local cyl = make("Part", {
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(2.6, 2, 2),
	Color = Theme.Warn,
	Material = Enum.Material.Neon,
	Anchored = true,
	Parent = vpWorld,
})

RunService.RenderStepped:Connect(function(t)
	cube.CFrame = CFrame.new(-1.7, 1, 0) * CFrame.Angles(t * 0.9, t * 1.2, 0)
	cyl.CFrame = CFrame.new(1.7, 1.3, 0) * CFrame.Angles(0, t * 1.1, 0) * CFrame.Angles(0, 0, math.rad(90))
end)

make("TextLabel", {
	Position = UDim2.new(0, 0, 0, 152),
	Size = UDim2.new(1, 0, 0, 14),
	BackgroundTransparency = 1,
	Text = "圆柱体 & 正方体 · 界面内实时旋转",
	TextSize = 11,
	Font = Theme.Font,
	TextColor3 = Theme.SubText,
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = vpCard,
})

tdTab:Section({ Title = "音频测试：只播放界面音效，不加载任何外部资源" })

local function playTone(speed, name)
	local s = Instance.new("Sound")
	s.SoundId = Theme.ClickSound
	s.PlaybackSpeed = speed
	s.Volume = 0.5
	s.Parent = PlayerGui
	s:Play()
	Debris:AddItem(s, 3)
	Window:Notify({ Title = "音频测试", Content = name .. "（界面音效）", Duration = 2 })
end

tdTab:Button({
	Title = "低音测试",
	Desc = "慢速播放界面音效",
	Callback = function()
		playTone(0.6, "低音")
	end,
})
tdTab:Button({
	Title = "标准音",
	Desc = "原速播放界面音效",
	Callback = function()
		playTone(1, "标准音")
	end,
})
tdTab:Button({
	Title = "高音测试",
	Desc = "快速播放界面音效",
	Callback = function()
		playTone(1.6, "高音")
	end,
})

-- ── 左下角玩家信息条 + 设置面板子 UI（纯展示） ──
local hudGui = make("ScreenGui", {
	Name = "ATLib_SettingsHUD",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = PlayerGui,
})

-- 玩家信息条：手搓像素标志当头像，点击开合设置面板
local hud = make("TextButton", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 14, 1, -14),
	Size = UDim2.fromOffset(196, 56),
	BackgroundColor3 = Theme.Panel,
	BackgroundTransparency = 0.05,
	Text = "",
	AutoButtonColor = false,
	Parent = hudGui,
})
round(hud, 6)
glowStroke(hud, 1.5, 0.4)

local hudAvatar = make("Frame", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 9, 0.5, 0),
	Size = UDim2.fromOffset(38, 38),
	BackgroundColor3 = Theme.Background,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	Parent = hud,
})
round(hudAvatar, 4)
local hudLogo = pixelLogo(hudAvatar, 2, 1)
hudLogo.AnchorPoint = Vector2.new(0.5, 0.5)
hudLogo.Position = UDim2.new(0.5, 0, 0.5, 0)

make("TextLabel", {
	Position = UDim2.new(0, 54, 0, 9),
	Size = UDim2.new(1, -60, 0, 16),
	BackgroundTransparency = 1,
	Text = "AT 用户",
	TextSize = 14,
	Font = Theme.FontBold,
	TextColor3 = Theme.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = hud,
})
make("TextLabel", {
	Position = UDim2.new(0, 54, 0, 29),
	Size = UDim2.new(1, -60, 0, 14),
	BackgroundTransparency = 1,
	Text = "设置 · TERMINAL",
	TextSize = 11,
	Font = Theme.Font,
	TextColor3 = Theme.SubText,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = hud,
})
hoverPop(hud)

-- 设置面板子 UI：左侧竖排菜单 + 右侧设置项
local panel = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.fromOffset(470, 310),
	BackgroundColor3 = Theme.Background,
	BackgroundTransparency = 0.03,
	Visible = false,
	Parent = hudGui,
})
round(panel, 6)
glowStroke(panel, 1.5, 0.35)
local panelScale = make("UIScale", { Scale = 0.86 }, panel)

local panelOpen = false
local function setPanel(state)
	panelOpen = state
	if state then
		panel.Visible = true
		panel.Position = UDim2.new(0.5, 300, 0.5, 0)
		panelScale.Scale = 0.94
		spring(panelScale, { Scale = 1 })
		spring(panel, { Position = UDim2.new(0.5, 90, 0.5, 0) })
		if Window.RootFrame then
			spring(Window.RootFrame, { Position = UDim2.new(0.5, -190, 0.5, 0) })
		end
	else
		spring(panel, { Position = UDim2.new(0.5, 300, 0.5, 0) })
		if Window.RootFrame then
			spring(Window.RootFrame, { Position = UDim2.new(0.5, 0, 0.5, 0) })
		end
		task.delay(0.26, function()
			if not panelOpen then
				panel.Visible = false
			end
		end)
	end
end

hud.MouseButton1Down:Connect(function()
	playClick()
	setPanel(not panelOpen)
end)

-- 左侧菜单
local panelSide = make("Frame", {
	Size = UDim2.new(0, 140, 1, 0),
	BackgroundColor3 = Theme.Panel,
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	Parent = panel,
})
round(panelSide, 6)
make("Frame", {
	Position = UDim2.new(1, -10, 0, 0),
	Size = UDim2.new(0, 10, 1, 0),
	BackgroundColor3 = panel.BackgroundColor3,
	BackgroundTransparency = panel.BackgroundTransparency,
	BorderSizePixel = 0,
	Parent = panelSide,
})

local sideLogo = make("Frame", {
	Position = UDim2.new(0, 12, 0, 14),
	Size = UDim2.fromOffset(34, 34),
	BackgroundColor3 = Theme.Background,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	Parent = panelSide,
})
round(sideLogo, 4)
local sideLogoPix = pixelLogo(sideLogo, 2, 1)
sideLogoPix.AnchorPoint = Vector2.new(0.5, 0.5)
sideLogoPix.Position = UDim2.new(0.5, 0, 0.5, 0)

make("TextLabel", {
	Position = UDim2.new(0, 54, 0, 22),
	Size = UDim2.new(1, -60, 0, 18),
	BackgroundTransparency = 1,
	Text = "设置面板",
	TextSize = 15,
	Font = Theme.FontBold,
	TextColor3 = Theme.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = panelSide,
})

local panelPages = {}
local panelMenuBtns = {}
local panelHighlight = make("Frame", {
	Size = UDim2.new(1, -16, 0, 36),
	Position = UDim2.new(0, 8, 0, 64),
	BackgroundColor3 = Theme.Accent,
	BackgroundTransparency = 0.88,
	BorderSizePixel = 0,
	Parent = panelSide,
})
round(panelHighlight, 4)

local function panelMoveTo(i)
	local btn = panelMenuBtns[i]
	if btn then
		local y = btn.AbsolutePosition.Y - panelSide.AbsolutePosition.Y
		spring(panelHighlight, { Position = UDim2.new(0, 8, 0, math.max(y, 58)) })
	end
	for idx, b in ipairs(panelMenuBtns) do
		b.TextColor3 = (idx == i) and Theme.Accent or Theme.Text
	end
	for idx, p in ipairs(panelPages) do
		p.Visible = (idx == i)
	end
end

local menuDefs = { { "person", "玩家卡片" }, { "gear", "UI设置" } }
for i, def in ipairs(menuDefs) do
	local mb = make("TextButton", {
		Position = UDim2.new(0, 8, 0, 58 + (i - 1) * 44),
		Size = UDim2.new(1, -16, 0, 36),
		BackgroundTransparency = 1,
		Text = def[2],
		TextSize = 13,
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutoButtonColor = false,
		Parent = panelSide,
	})
	make("UIPadding", { PaddingLeft = UDim.new(0, 30), Parent = mb })
	local miHost = make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		BackgroundTransparency = 1,
		Parent = mb,
	})
	pixelIcon(miHost, def[1], 2, 1, nil)
	round(mb, 4)
	panelMenuBtns[i] = mb
	mb.MouseButton1Down:Connect(function()
		playClick()
		panelMoveTo(i)
	end)
end

local function panelPage()
	local page = make("ScrollingFrame", {
		Position = UDim2.new(0, 140, 0, 0),
		Size = UDim2.new(1, -140, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		Parent = panel,
	})
	make("UIPadding", {
		PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10),
		PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10),
		Parent = page,
	})
	make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = page })
	return page
end

panelPages[1] = panelPage()
panelPages[2] = panelPage()

-- 面板行工具
local function panelRow(page, order, label)
	local row = make("Frame", {
		Size = UDim2.new(1, -8, 0, 40),
		BackgroundColor3 = Theme.Card,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Parent = page,
	})
	round(row, 4)
	glowStroke(row, 1, 0.7)
	make("TextLabel", {
		Position = UDim2.new(0, 10, 0, 0),
		Size = UDim2.new(1, -130, 1, 0),
		BackgroundTransparency = 1,
		Text = label,
		TextSize = 13,
		Font = Theme.Font,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = row,
	})
	return row
end

local function panelToggle(page, order, label, default, callback)
	local row = panelRow(page, order, label)
	local state = default == true
	local track = make("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(40, 22),
		BackgroundColor3 = state and Theme.Accent or Theme.Line,
		BorderSizePixel = 0,
		Parent = row,
	})
	round(track, 4)
	local knob = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = state and UDim2.new(1, -12, 0.5, 0) or UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = Theme.Background,
		BorderSizePixel = 0,
		Parent = track,
	})
	round(knob, 3)
	local hit = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0.5, 0),
		Size = UDim2.fromOffset(48, 32),
		BackgroundTransparency = 1,
		Text = "",
		Parent = row,
	})
	hit.MouseButton1Down:Connect(function()
		playClick()
		state = not state
		spring(knob, { Position = state and UDim2.new(1, -12, 0.5, 0) or UDim2.new(0, 12, 0.5, 0) })
		spring(track, { BackgroundColor3 = state and Theme.Accent or Theme.Line })
		if callback then
			callback(state)
		else
			Window:Notify({ Title = "设置", Content = "仅为界面演示", Duration = 1.5 })
		end
	end)
end

local function panelSlider(page, order, label, default)
	local row = panelRow(page, order, label)
	local value = default or 50
	local valueLabel = make("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(34, 16),
		BackgroundTransparency = 1,
		Text = tostring(value),
		TextSize = 12,
		Font = Theme.FontBold,
		TextColor3 = Theme.Accent,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = row,
	})
	local bar = make("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -48, 0.5, 0),
		Size = UDim2.fromOffset(80, 5),
		BackgroundColor3 = Theme.Line,
		BorderSizePixel = 0,
		Parent = row,
	})
	round(bar, 2)
	local fill = make("Frame", {
		Size = UDim2.new(value / 100, 0, 1, 0),
		BackgroundColor3 = Theme.Accent,
		BorderSizePixel = 0,
		Parent = bar,
	})
	round(fill, 2)
	bar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			playClick()
			local alpha = math.clamp((input.Position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
			value = math.floor(alpha * 100 + 0.5)
			fill.Size = UDim2.new(alpha, 0, 1, 0)
			valueLabel.Text = tostring(value)
			Window:Notify({ Title = "设置", Content = "仅为界面演示", Duration = 1.5 })
		end
	end)
end

local function panelCycler(page, order, label, options)
	local row = panelRow(page, order, label)
	local idx = 1
	local btn = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(96, 26),
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0.1,
		Text = tostring(options[idx]),
		TextSize = 12,
		Font = Theme.Font,
		TextColor3 = Theme.Text,
		AutoButtonColor = false,
		Parent = row,
	})
	round(btn, 4)
	btn.MouseButton1Down:Connect(function()
		playClick()
		idx = idx % #options + 1
		btn.Text = tostring(options[idx])
		Window:Notify({ Title = "设置", Content = "仅为界面演示", Duration = 1.5 })
	end)
end

-- 玩家卡片页
local pcPage = panelPages[1]
panelToggle(pcPage, 1, "玩家名牌", true)
panelToggle(pcPage, 2, "在线状态", true)
local pcPreview = make("Frame", {
	Size = UDim2.new(1, -8, 0, 56),
	BackgroundColor3 = Theme.Card,
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	LayoutOrder = 3,
	Parent = pcPage,
})
round(pcPreview, 4)
glowStroke(pcPreview, 1, 0.7)
local pcAvatar = make("Frame", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 9, 0.5, 0),
	Size = UDim2.fromOffset(38, 38),
	BackgroundColor3 = Theme.Background,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	Parent = pcPreview,
})
round(pcAvatar, 4)
local pcLogo = pixelLogo(pcAvatar, 2, 1)
pcLogo.AnchorPoint = Vector2.new(0.5, 0.5)
pcLogo.Position = UDim2.new(0.5, 0, 0.5, 0)
make("TextLabel", {
	Position = UDim2.new(0, 54, 0, 9),
	Size = UDim2.new(1, -100, 0, 16),
	BackgroundTransparency = 1,
	Text = "AT 用户",
	TextSize = 14,
	Font = Theme.FontBold,
	TextColor3 = Theme.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = pcPreview,
})
make("TextLabel", {
	Position = UDim2.new(0, 54, 0, 29),
	Size = UDim2.new(1, -100, 0, 14),
	BackgroundTransparency = 1,
	Text = "● ONLINE",
	TextSize = 11,
	Font = Theme.Font,
	TextColor3 = Theme.Accent,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = pcPreview,
})

-- UI设置页
local uiPage = panelPages[2]
local bindRow = panelRow(uiPage, 1, "菜单绑定键")
local bindBtn = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 0),
	Size = UDim2.fromOffset(96, 26),
	BackgroundColor3 = Theme.Panel,
	BackgroundTransparency = 0.1,
	Text = "RightShift",
	TextSize = 12,
	Font = Theme.Font,
	TextColor3 = Theme.Text,
	AutoButtonColor = false,
	Parent = bindRow,
})
round(bindBtn, 4)
bindBtn.MouseButton1Down:Connect(function()
	playClick()
	Window:Notify({ Title = "按键绑定", Content = "演示：不监听键盘", Duration = 1.5 })
end)
panelToggle(uiPage, 2, "文字渐变", true)
panelToggle(uiPage, 3, "自定义光标", false)
panelToggle(uiPage, 4, "紧凑侧栏", false)
panelSlider(uiPage, 5, "界面透明度", 80)
panelSlider(uiPage, 7, "动画速度", 30)
panelCycler(uiPage, 8, "通知位置", { "右上", "左上", "右下", "左下" })
panelSlider(uiPage, 9, "字体大小", 14)
panelSlider(uiPage, 10, "界面缩放", 100)

-- ── CRT 效果开关（真实生效：实时开关扫描线/噪点/暗角/REC/时钟/跳帧） ──
panelToggle(uiPage, 6, "背景模糊", true, function(on)
	Window:Notify({ Title = "CRT", Content = "背景模糊（演示）", Duration = 1.5 })
end)
panelToggle(uiPage, 11, "扫描线", Theme.Effects.Scanlines, function(on)
	setEffectAll("Scanlines", on)
end)
panelToggle(uiPage, 12, "噪点雪花", Theme.Effects.Noise, function(on)
	setEffectAll("Noise", on)
end)
panelToggle(uiPage, 13, "暗角", Theme.Effects.Vignette, function(on)
	setEffectAll("Vignette", on)
end)
panelToggle(uiPage, 14, "REC 闪烁", Theme.Effects.RecBlink, function(on)
	setEffectAll("RecBlink", on)
end)
panelToggle(uiPage, 15, "时钟", Theme.Effects.Clock, function(on)
	setEffectAll("Clock", on)
end)
panelToggle(uiPage, 16, "跳帧撕裂", Theme.Effects.Glitch, function(on)
	setEffectAll("Glitch", on)
end)

-- ── 主题色预设：一排色块，点击真实切换磷光色 ──
local themeRow = panelRow(uiPage, 17, "磷光主题色")
local swatchNames = { "Green", "Amber", "Cyan", "Red" }
for si, swName in ipairs(swatchNames) do
	local sw = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8 - (si - 1) * 24, 0.5, 0),
		Size = UDim2.fromOffset(20, 20),
		BackgroundColor3 = ACCENTS[swName],
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Parent = themeRow,
	})
	round(sw, 4)
	make("UIStroke", { Color = Theme.Line, Thickness = 1, Transparency = 0.3, Parent = sw })
	sw.MouseButton1Down:Connect(function()
		playClick()
		setAccent(swName)
		Window:Notify({ Title = "磷光主题", Content = "已切换: " .. swName, Duration = 1.5 })
	end)
end

panelMoveTo(2)
task.defer(panelMoveTo, 2)

Window:SelectTab(1)

return ATLib
