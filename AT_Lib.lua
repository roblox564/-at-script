--[[
    █████╗ ████████╗    ██╗     ██╗██████╗
   ██╔══██╗╚══██╔══╝    ██║     ██║╚════██╗
   ███████║   ██║       ██║       ██║ █████╔╝
   ██╔══██║   ██║       ██║       ██║██╔═══╝
   ██║  ██║   ██║       ╚██████╔╝╚██████╔╝
   ╚═╝  ╚═╝   ╚═╝        ╚═════╝  ╚═════╝

    AT Lib v37 · 黑白渐变 · 全功能页回归 · 自制纯界面库（原创实现）
    ────────────────────────────────────────────────────────────
    纯 UI 界面外壳，仅供界面设计练习与展示。
    所有控件只改界面本身：按钮只弹提示、开关只切动画，
    无任何注入、脚本执行、远程加载或游戏修改功能。
    本文件从零编写，未复制任何第三方库代码。

    视觉：黑白渐变极简风（回归签名视觉）
      · 对角黑→白渐变背景 + 灰阶主题
      · 开关开启色纯白（黑白主题）
      · 窗口 CanvasGroup + GroupTransparency 开合动画
      · 拖动 RenderStepped Lerp 平滑跟随（1 - exp(-dt*24)）
      · 最小化：窗口高度收缩到标题栏（Quint 0.35 InOut）

    接口速查：
      ATLib.CreateWindow(cfg)          创建窗口
      win:Tab{Title=, Icon=}           新页签
      tab:Button/Toggle/Slider/…      常规控件
      ATLib.DrawPixelText(parent,text,cell,gap,color)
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

-- ══════════════ 主题（黑白渐变） ══════════════

-- 灰阶色板：黑到白渐变梯度，运行时可切换
local ACCENTS = {
	White    = Color3.fromRGB(255, 255, 255),
	Ghost    = Color3.fromRGB(238, 238, 238),
	Platinum = Color3.fromRGB(222, 222, 222),
	Silver   = Color3.fromRGB(205, 205, 205),
	Tin      = Color3.fromRGB(188, 188, 188),
	Ash      = Color3.fromRGB(170, 170, 170),
	Gray     = Color3.fromRGB(150, 150, 150),
	Slate    = Color3.fromRGB(128, 128, 128),
	Iron     = Color3.fromRGB(104, 104, 104),
	Dim      = Color3.fromRGB( 80,  80,  80),
	Smoke    = Color3.fromRGB( 56,  56,  56),
	Charcoal = Color3.fromRGB( 34,  34,  34),
}

local Theme = {
	-- 黑白渐变：纯黑底 + 白色强调
	Background = Color3.fromRGB( 10,  10,  10),
	Panel      = Color3.fromRGB( 16,  16,  16),
	Card       = Color3.fromRGB( 12,  12,  12),
	Text       = Color3.fromRGB(245, 245, 245),
	SubText    = Color3.fromRGB(145, 145, 145),
	Line       = Color3.fromRGB( 38,  38,  38),
	SwitchOn   = Color3.fromRGB(255, 255, 255), -- 开关开启色：纯白（黑白主题）

	-- 当前强调色（Accent 切换时整体更新）
	Accent     = ACCENTS.White,
	AccentName = "White",

	-- 固定语义色
	RecDot     = Color3.fromRGB(255,  48,  48),
	Warn       = Color3.fromRGB(255, 176,   0),

	Font      = Enum.Font.GothamMedium,
	FontBold  = Enum.Font.GothamBold,
	ClickSound = "rbxassetid://9120091126",

	-- CRT 效果默认全关（干净平面风，设置面板可随时打开）
	Effects = {
		Scanlines = false,
		Noise     = false,
		Vignette  = false,
		RecBlink  = false,
		Clock     = false,
		Glitch    = false,
	},
}

-- 主题色切换注册表：所有跟随主题色的元素在这里登记刷新函数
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

-- 风格切换登记表：make() 里用到基底色的实例在这里登记，切风格时统一刷新
local themeTracked = {}
local THEME_KEYS = { Background = true, Panel = true, Card = true, Text = true, SubText = true, Line = true }

-- ══════════════ 基础工具 ══════════════

local function make(className, props)
	local inst = Instance.new(className)
	local parent = nil
	for k, v in pairs(props) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
			if THEME_KEYS[k] and v == Theme[k] then
				table.insert(themeTracked, { inst = inst, prop = k })
			end
		end
	end
	inst.Parent = parent
	return inst
end

local function round(inst, r)
	make("UICorner", { CornerRadius = UDim.new(0, r or 10), Parent = inst })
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

-- 细描边：细线 + 低透明度，跟随主题色
local function glowStroke(parent, thickness, transparency)
	local stroke = make("UIStroke", {
		Thickness = math.min(thickness or 1, 1),
		Transparency = math.clamp((transparency or 0.55) + 0.25, 0, 1),
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.fromRGB(255, 255, 255),
		Parent = parent,
	})
	return stroke
end

-- 悬停回弹
local HOVER_T = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) -- 照参考文件：行悬停 0.2s
local PRESS_T = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local function hoverPop(btn)
	local sc = make("UIScale", { Scale = 1 }, btn)
	btn.MouseEnter:Connect(function()
		TweenService:Create(sc, HOVER_T, { Scale = 1.03 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(sc, HOVER_T, { Scale = 1 }):Play()
	end)
	-- 按下微缩、松手回弹：德芙般丝滑的手感
	btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			TweenService:Create(sc, PRESS_T, { Scale = 0.97 }):Play()
		end
	end)
	btn.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			TweenService:Create(sc, HOVER_T, { Scale = 1 }):Play()
		end
	end)
	return sc
end

-- 拖动（鼠标 + 触屏）：照参考文件用 RenderStepped Lerp 平滑跟随
local function enableDrag(handle, target)
	local dragging = false
	local dragStart, startPos
	local goal -- 目标位置，每帧向它 Lerp
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = target.Position
			goal = startPos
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
			-- 照参考文件 Clamp：x 留 80 边距，y 上到下留 0/40
			local view = target.Parent and target.Parent.AbsoluteSize or workspace.CurrentCamera.ViewportSize
			local size = target.AbsoluteSize
			local x = startPos.X.Offset + delta.X
			local y = startPos.Y.Offset + delta.Y
			x = math.clamp(x, -size.X + 80, view.X - 80)
			y = math.clamp(y, 0, view.Y - 40)
			goal = UDim2.new(startPos.X.Scale, x, startPos.Y.Scale, y)
		end
	end)
	-- 平滑跟随：pos:Lerp(goal, 1 - exp(-dt*24))
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		if not dragging or not goal then
			return
		end
		if not target.Parent then
			conn:Disconnect()
			return
		end
		target.Position = target.Position:Lerp(goal, 1 - math.exp(-dt * 24))
	end)
end

-- 像素字拼图：用小方块 Frame 拼出「AT」标志（纯 UI，无外部图片）
local PIXEL_GRID = {
	A = { "01110", "10001", "11111", "10001", "10001" },
	T = { "11111", "00100", "00100", "00100", "00100" },
}

-- AT 标志：简洁文字徽标（无像素拼块）
local function pixelLogo(parent, cell, gap)
	cell = cell or 6
	gap = gap or 1
	local w = 5 * (cell + gap) - gap
	local holder = make("Frame", {
		Size = UDim2.fromOffset(w * 2 + gap * 4, w),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local logo = make("TextLabel", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "AT",
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		TextScaled = true,
		Parent = holder,
	})
	watchAccent(function()
		logo.TextColor3 = Theme.Text
	end)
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

-- 页签小图标：极简圆点（无像素拼块）
local function pixelIcon(parent, name, cell, gap, color)
	local holder = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local dot = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromOffset(8, 8),
		BackgroundColor3 = color or Theme.Accent,
		BorderSizePixel = 0,
		Parent = holder,
	})
	round(dot, 99)
	if not color then
		watchAccent(function(col)
			dot.BackgroundColor3 = col
		end)
	end
	return holder
end

-- ══════════════ 像素字体 5×7（手搓点阵，纯 UI 渲染） ══════════════
-- drawPixelText：把任意英文/数字文本用色块拼出来，跟随主题色
local PIXEL_FONT = {
	["A"] = {
		"01110",
		"10001",
		"10001",
		"11111",
		"10001",
		"10001",
		"10001",
	},
	["B"] = {
		"11110",
		"10001",
		"10001",
		"11110",
		"10001",
		"10001",
		"11110",
	},
	["C"] = {
		"01110",
		"10001",
		"10000",
		"10000",
		"10000",
		"10001",
		"01110",
	},
	["D"] = {
		"11110",
		"10001",
		"10001",
		"10001",
		"10001",
		"10001",
		"11110",
	},
	["E"] = {
		"11111",
		"10000",
		"10000",
		"11110",
		"10000",
		"10000",
		"11111",
	},
	["F"] = {
		"11111",
		"10000",
		"10000",
		"11110",
		"10000",
		"10000",
		"10000",
	},
	["G"] = {
		"01110",
		"10001",
		"10000",
		"10111",
		"10001",
		"10001",
		"01111",
	},
	["H"] = {
		"10001",
		"10001",
		"10001",
		"11111",
		"10001",
		"10001",
		"10001",
	},
	["I"] = {
		"11111",
		"00100",
		"00100",
		"00100",
		"00100",
		"00100",
		"11111",
	},
	["J"] = {
		"00111",
		"00010",
		"00010",
		"00010",
		"00010",
		"10010",
		"01100",
	},
	["K"] = {
		"10001",
		"10010",
		"10100",
		"11000",
		"10100",
		"10010",
		"10001",
	},
	["L"] = {
		"10000",
		"10000",
		"10000",
		"10000",
		"10000",
		"10000",
		"11111",
	},
	["M"] = {
		"10001",
		"11011",
		"10101",
		"10101",
		"10001",
		"10001",
		"10001",
	},
	["N"] = {
		"10001",
		"11001",
		"10101",
		"10011",
		"10001",
		"10001",
		"10001",
	},
	["O"] = {
		"01110",
		"10001",
		"10001",
		"10001",
		"10001",
		"10001",
		"01110",
	},
	["P"] = {
		"11110",
		"10001",
		"10001",
		"11110",
		"10000",
		"10000",
		"10000",
	},
	["Q"] = {
		"01110",
		"10001",
		"10001",
		"10001",
		"10101",
		"10011",
		"01101",
	},
	["R"] = {
		"11110",
		"10001",
		"10001",
		"11110",
		"10100",
		"10010",
		"10001",
	},
	["S"] = {
		"01111",
		"10000",
		"10000",
		"01110",
		"00001",
		"00001",
		"11110",
	},
	["T"] = {
		"11111",
		"00100",
		"00100",
		"00100",
		"00100",
		"00100",
		"00100",
	},
	["U"] = {
		"10001",
		"10001",
		"10001",
		"10001",
		"10001",
		"10001",
		"01110",
	},
	["V"] = {
		"10001",
		"10001",
		"10001",
		"10001",
		"10001",
		"01010",
		"00100",
	},
	["W"] = {
		"10001",
		"10001",
		"10001",
		"10101",
		"10101",
		"11011",
		"10001",
	},
	["X"] = {
		"10001",
		"10001",
		"01010",
		"00100",
		"01010",
		"10001",
		"10001",
	},
	["Y"] = {
		"10001",
		"10001",
		"01010",
		"00100",
		"00100",
		"00100",
		"00100",
	},
	["Z"] = {
		"11111",
		"00001",
		"00010",
		"00100",
		"01000",
		"10000",
		"11111",
	},
	["0"] = {
		"01110",
		"10001",
		"10011",
		"10101",
		"11001",
		"10001",
		"01110",
	},
	["1"] = {
		"00100",
		"01100",
		"00100",
		"00100",
		"00100",
		"00100",
		"01110",
	},
	["2"] = {
		"01110",
		"10001",
		"00001",
		"00110",
		"01000",
		"10000",
		"11111",
	},
	["3"] = {
		"11110",
		"00001",
		"00001",
		"01110",
		"00001",
		"00001",
		"11110",
	},
	["4"] = {
		"00010",
		"00110",
		"01010",
		"10010",
		"11111",
		"00010",
		"00010",
	},
	["5"] = {
		"11111",
		"10000",
		"10000",
		"11110",
		"00001",
		"00001",
		"11110",
	},
	["6"] = {
		"01110",
		"10000",
		"10000",
		"11110",
		"10001",
		"10001",
		"01110",
	},
	["7"] = {
		"11111",
		"00001",
		"00010",
		"00100",
		"01000",
		"01000",
		"01000",
	},
	["8"] = {
		"01110",
		"10001",
		"10001",
		"01110",
		"10001",
		"10001",
		"01110",
	},
	["9"] = {
		"01110",
		"10001",
		"10001",
		"01111",
		"00001",
		"00001",
		"01110",
	},
	["_space"] = {
		"00000",
		"00000",
		"00000",
		"00000",
		"00000",
		"00000",
		"00000",
	},
	["_colon"] = {
		"00000",
		"00100",
		"00100",
		"00000",
		"00100",
		"00100",
		"00000",
	},
	["_excl"] = {
		"00100",
		"00100",
		"00100",
		"00100",
		"00100",
		"00000",
		"00100",
	},
	["_quest"] = {
		"01110",
		"10001",
		"00001",
		"00110",
		"00100",
		"00000",
		"00100",
	},
	["_dot"] = {
		"00000",
		"00000",
		"00000",
		"00000",
		"00000",
		"00000",
		"00100",
	},
	["_dash"] = {
		"00000",
		"00000",
		"00000",
		"11111",
		"00000",
		"00000",
		"00000",
	},
	["_slash"] = {
		"00001",
		"00010",
		"00010",
		"00100",
		"01000",
		"01000",
		"10000",
	},
}

local function drawPixelText(parent, text, cell, gap, color)
	cell = cell or 2
	gap = gap or 1
	local holder = make("Frame", {
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local layout = make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, gap * 3),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = holder,
	})
	local order = 0
	for i = 1, #text do
		local ch = text:sub(i, i)
		local glyph = PIXEL_FONT[ch]
		if not glyph then
			if ch == " " then glyph = PIXEL_FONT._space
			elseif ch == ":" then glyph = PIXEL_FONT._colon
			elseif ch == "!" then glyph = PIXEL_FONT._excl
			elseif ch == "?" then glyph = PIXEL_FONT._quest
			elseif ch == "." then glyph = PIXEL_FONT._dot
			elseif ch == "-" then glyph = PIXEL_FONT._dash
			elseif ch == "/" then glyph = PIXEL_FONT._slash
			else glyph = PIXEL_FONT._space end
		end
		order = order + 1
		local letter = make("Frame", {
			LayoutOrder = order,
			Size = UDim2.fromOffset(5 * (cell + gap) - gap, 7 * (cell + gap) - gap),
			BackgroundTransparency = 1,
			Parent = holder,
		})
		for r = 1, 7 do
			for c = 1, 5 do
				if glyph[r]:sub(c, c) == "1" then
					make("Frame", {
						Position = UDim2.new(0, (c - 1) * (cell + gap), 0, (r - 1) * (cell + gap)),
						Size = UDim2.fromOffset(cell, cell),
						BackgroundColor3 = color or Theme.Accent,
						BorderSizePixel = 0,
						Parent = letter,
					})
				end
			end
		end
		if not color then
			for _, px in ipairs(letter:GetChildren()) do
				if px:IsA("Frame") then
					watchAccent(function(col)
						px.BackgroundColor3 = col
					end)
				end
			end
		end
	end
	return holder
end

-- 扩展图标包：与内置 ICON_GRIDS 合并，pixelIcon 直接可用
local ICON_GRIDS_EXTRA = {
	star = {
		"0000000","0001000","0111110","1111111","0111110","0011100","0100010",
	},
	heart = {
		"0110110","1111111","1111111","1111111","0111110","0011100","0001000",
	},
	skull = {
		"0111110","1111111","1101011","1111111","0111110","0110110","0111110",
	},
	moon = {
		"0011100","0111000","0110000","1110000","0110000","0111000","0011100",
	},
	sun = {
		"0001000","0111110","1111111","1111111","1111111","0111110","0001000",
	},
	cloud = {
		"0000000","0111100","1111111","1111111","0000000","0000000","0000000",
	},
	bolt = {
		"0001000","0011000","0111000","1111111","0011100","0011000","0010000",
	},
	lock = {
		"0011100","0100010","0100010","1111111","1101011","1101011","1111111",
	},
	wifi = {
		"0011100","0111110","1101011","0011100","0011100","0010000","0000000",
	},
	battery = {
		"0000000","1111111","1011101","1011101","1111111","0001000","0000000",
	},
	music = {
		"0001100","0001100","0001100","0111110","1111110","1111110","0111110",
	},
	play = {
		"0010000","0111000","1111100","1111111","1111100","0111000","0010000",
	},
	pause = {
		"0110110","0110110","0110110","0110110","0110110","0110110","0110110",
	},
	stop = {
		"0111110","0111110","0111110","0111110","0111110","0111110","0111110",
	},
	next = {
		"0100010","0110010","0111010","0111110","0111010","0110010","0100010",
	},
	prev = {
		"0100010","0100110","0101110","0101111","0101110","0100110","0100010",
	},
	volume = {
		"0000100","0011100","0111100","1111111","0111100","0011100","0000100",
	},
	mute = {
		"0000100","0011100","0111100","1111111","0111100","1010101","0001000",
	},
	search = {
		"0111110","1111111","1101011","1101011","1111111","0111110","0001000",
	},
	mail = {
		"1111111","1101011","1011101","1000001","1111111","0000000","0000000",
	},
	chat = {
		"1111111","1101011","1101011","1111111","0010000","0010000","0000000",
	},
	phone = {
		"0111110","1101011","1101011","1101011","0111110","0001000","0001000",
	},
	video = {
		"1110111","1110111","1110111","1110111","1110111","0110111","0010111",
	},
	image = {
		"1111111","1011101","1011101","1000001","1111111","0000000","0000000",
	},
	folder = {
		"1111111","1000001","1111111","1000001","1000001","1111111","0000000",
	},
	file = {
		"1111110","1000001","1000001","1000001","1000001","1000001","1111111",
	},
	download = {
		"0001000","0011000","0111110","0011000","0001000","0111110","0000000",
	},
	upload = {
		"0001000","0011000","0111110","0000000","0111110","0000000","0000000",
	},
	trash = {
		"0010000","0111110","1111111","1101011","1111111","0111110","0000000",
	},
	edit = {
		"0000010","0001100","0011000","0111000","1110000","1100000","0000000",
	},
	check = {
		"0000001","0000010","0001100","1110000","0101000","0010000","0000000",
	},
	cross = {
		"1000001","1100011","0110110","0011100","0110110","1100011","1000001",
	},
	plus = {
		"0001000","0001000","0001000","1111111","0001000","0001000","0001000",
	},
	minus = {
		"0000000","0000000","0000000","1111111","0000000","0000000","0000000",
	},
	info = {
		"0011100","0011100","0000000","0111110","0111110","0111110","0011100",
	},
	warn = {
		"0001000","0011000","0111100","1111110","1111110","0000000","0011000",
	},
	fire = {
		"0001000","0011000","0111100","1111110","1111110","0111110","0011000",
	},
	snow = {
		"0100010","0010100","0001000","1111111","0001000","0010100","0100010",
	},
	rain = {
		"0011100","0111110","1111111","0000000","1010101","0101010","1010101",
	},
	flower = {
		"0010100","0111110","1111111","0111110","0010100","0001000","0110110",
	},
	tree = {
		"0011100","0111110","1111111","0111110","0011100","0001000","0111110",
	},
	cat = {
		"0101000","1101100","1111100","1111110","1111111","0111110","0100010",
	},
	dog = {
		"0110000","1110000","1111100","1111110","1111111","0111110","0100010",
	},
	fish = {
		"0000000","0011100","1111111","1110111","1111111","0011100","0000000",
	},
	bird = {
		"0000000","0001100","0011110","1111111","0111110","0001100","0000000",
	},
	bug = {
		"0101010","1111111","1111111","0111110","1111111","0101010","0000000",
	},
	pumpkin = {
		"0010000","0111110","1111111","1101011","1111111","1111111","0111110",
	},
	mask = {
		"1111111","1011101","1011101","1111111","0111110","0011100","0000000",
	},
	door = {
		"1111111","1000001","1000001","1000001","1000001","1001101","1111111",
	},
	vent = {
		"1111111","0000000","1111111","0000000","1111111","0000000","1111111",
	},
	map = {
		"1111111","1001101","1011011","1101111","1001101","1111111","0000000",
	},
	pin = {
		"0011100","0111110","1111111","1111111","0111110","0011100","0001000",
	},
	clock = {
		"0111110","1101011","1101011","1101111","1101011","1101011","0111110",
	},
	hourglass = {
		"1111111","0111110","0011100","0111110","0011100","1111111","0000000",
	},
	gift = {
		"0111110","1111111","0111110","1111111","1101011","1111111","0111110",
	},
	crown = {
		"0100010","1101011","1111111","1111111","1111111","0000000","0000000",
	},
	diamond = {
		"0001000","0011100","0111110","1111111","0111110","0011100","0001000",
	},
	shield = {
		"0111110","1111111","1111111","1101011","0111110","0011100","0001000",
	},
	ghost2 = {
		"0111110","1111111","1101011","1111111","1111111","1111111","0101010",
	},
	tape = {
		"1111111","1000001","1011101","1011101","1000001","1111111","0000000",
	},
	chip = {
		"0111110","1101011","1111111","1101011","1111111","1101011","0111110",
	},
}
for k, v in pairs(ICON_GRIDS_EXTRA) do
	ICON_GRIDS[k] = v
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
		local buf = buffer.create(96 * 96 * 4)
		for i = 0, 96 * 96 - 1 do
			-- 随机噪点：大部分暗，少量亮点
			local v = math.random() < 0.06 and math.random(140, 255) or math.random(0, 40)
			local off = i * 4
			buffer.writeu8(buf, off, v)
			buffer.writeu8(buf, off + 1, v)
			buffer.writeu8(buf, off + 2, v)
			buffer.writeu8(buf, off + 3, math.random(0, 90))
		end
		editable:WritePixelsBuffer(Vector2.new(0, 0), Vector2.new(96, 96), buf)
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
			noiseLabel.ImageContent = Content.fromObject(editable)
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
		Ambient = Color3.fromRGB(120, 120, 120),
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

	-- 主窗口外壳：照参考文件用 CanvasGroup，整组透明度动画
	local root = make("CanvasGroup", {
		Size = cfg.Size or UDim2.fromOffset(560, 380),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(15, 15, 15),
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Visible = false,
		Parent = screen,
	})
	round(root, 10)
	make("UIStroke", { Color = Color3.fromRGB(45, 45, 45), Thickness = 1, Transparency = 0.3, Parent = root })
	-- 黑底到白渐变背景层：对角线过渡，黑在左上、白在右下，丝滑可见
	local gradBG = make("Frame", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = root,
	})
	pcall(function()
		make("UIGradient", {
			Rotation = 65,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0,    Color3.fromRGB(0, 0, 0)),
				ColorSequenceKeypoint.new(0.5,  Color3.fromRGB(12, 12, 12)),
				ColorSequenceKeypoint.new(0.8,  Color3.fromRGB(58, 58, 58)),
				ColorSequenceKeypoint.new(1,    Color3.fromRGB(245, 245, 245)),
			}),
			Parent = gradBG,
		})
	end)
	local rootScale = make("UIScale", { Scale = 0.94 }, root)

	local blur = make("BlurEffect", { Size = 0, Parent = Lighting })

	-- CRT 背景层（扫描线/噪点/暗角/REC/时钟/跳帧）
	buildCRT(root)

	-- 缩小态悬浮球：玻璃圆球 + 手搓 AT 徽标（可拖动，点按开合）
	local miniBtn = make("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(58, 58),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		BackgroundColor3 = Color3.fromRGB(22, 22, 22),
		BackgroundTransparency = 0.12,
		Text = "",
		AutoButtonColor = false,
		Parent = screen,
	})
	round(miniBtn, 99)
	local miniRing = make("UIStroke", {
		Thickness = 1.5,
		Transparency = 0.4,
		Color = Color3.fromRGB(255, 255, 255),
		Parent = miniBtn,
	})
	local miniShine = make("Frame", { -- 顶部弧面高光
		Position = UDim2.new(0, 8, 0, 5),
		Size = UDim2.new(1, -16, 0, 14),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = miniBtn,
	})
	round(miniShine, 99)
	local miniMark = make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 1),
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "AT",
		Font = Theme.FontBold,
		TextSize = 19,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		ZIndex = 3,
		Parent = miniBtn,
	})
	miniBtn.MouseEnter:Connect(function()
		spring(miniRing, { Transparency = 0.1 })
	end)
	miniBtn.MouseLeave:Connect(function()
		spring(miniRing, { Transparency = 0.4 })
	end)

	local opened = false
	local function setOpen(state)
		opened = state
		if opened then
			miniBtn.Visible = false
			root.Position = UDim2.new(0.5, 0, 0.5, 0)
			root.Visible = true
			rootScale.Scale = 0.94
			-- 照参考文件：Show = scale 0.94→1 Back 0.38s + GroupTransparency 0.28s Quint
			TweenService:Create(root, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { GroupTransparency = 0 }):Play()
			TweenService:Create(rootScale, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			TweenService:Create(blur, TweenInfo.new(0.25), { Size = 10 }):Play()
		else
			local viewSize = screen.AbsoluteSize
			local center = root.AbsolutePosition + root.AbsoluteSize / 2
			miniBtn.Position = UDim2.fromOffset(
				math.clamp(center.X, 40, math.max(viewSize.X - 40, 40)),
				math.clamp(center.Y, 40, math.max(viewSize.Y - 40, 40))
			)
			miniBtn.Visible = true
			-- 照参考文件：Hide = 0.2s Quad In，整组淡出
			TweenService:Create(root, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { GroupTransparency = 1 }):Play()
			TweenService:Create(rootScale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.94 }):Play()
			TweenService:Create(blur, TweenInfo.new(0.25), { Size = 0 }):Play()
			task.delay(0.26, function()
				if not opened then
					root.Visible = false
				end
			end)
		end
	end

	-- 拖动与点按分离：按住拖动不触发开合，轻点才开合
	local tapDragStart, tapStartPos, tapMoved
	miniBtn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			tapDragStart = input.Position
			tapStartPos = miniBtn.Position
			tapMoved = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if tapDragStart and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - tapDragStart
			if math.abs(delta.X) > 6 or math.abs(delta.Y) > 6 then
				tapMoved = true
			end
			if tapMoved then
				miniBtn.Position = UDim2.new(
					tapStartPos.X.Scale, tapStartPos.X.Offset + delta.X,
					tapStartPos.Y.Scale, tapStartPos.Y.Offset + delta.Y
				)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if tapDragStart and not tapMoved then
				playClick()
				setOpen(not opened)
			end
			tapDragStart = nil
		end
	end)

	-- 标题栏：标题 + 关闭
	local titleBar = make("Frame", {
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundColor3 = Color3.fromRGB(22, 22, 22),
		BorderSizePixel = 0,
		ZIndex = 10,
		Parent = root,
	})
	make("TextLabel", {
		Size = UDim2.new(1, -130, 1, 0),
		Position = UDim2.fromOffset(14, 0),
		BackgroundTransparency = 1,
		Text = cfg.Title or "AT 窗口",
		TextSize = 13,
		Font = Theme.FontBold,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 11,
		Parent = titleBar,
	})

	local closeBtn = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -34, 0.5, -13),
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 1,
		Text = "\u{00d7}",
		TextColor3 = Color3.fromRGB(150, 150, 150),
		TextSize = 16,
		Font = Theme.Font,
		AutoButtonColor = false,
		ZIndex = 11,
		Parent = titleBar,
	})
	round(closeBtn, 6)
	closeBtn.MouseEnter:Connect(function()
		TweenService:Create(closeBtn, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.88 }):Play()
	end)
	closeBtn.MouseLeave:Connect(function()
		TweenService:Create(closeBtn, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	end)
	closeBtn.MouseButton1Down:Connect(function()
		playClick()
		setOpen(false)
	end)

	-- 最小化：照参考文件，窗口高度收缩到标题栏（Quint 0.35 InOut），再点恢复
	local winSize = cfg.Size or UDim2.fromOffset(560, 380)
	local minimized = false
	local miniBtn2 = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -66, 0.5, -13),
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 1,
		Text = "\u{2013}",
		TextColor3 = Color3.fromRGB(150, 150, 150),
		TextSize = 16,
		Font = Theme.Font,
		AutoButtonColor = false,
		ZIndex = 11,
		Parent = titleBar,
	})
	round(miniBtn2, 6)
	miniBtn2.MouseEnter:Connect(function()
		TweenService:Create(miniBtn2, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.88 }):Play()
	end)
	miniBtn2.MouseLeave:Connect(function()
		TweenService:Create(miniBtn2, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	end)
	miniBtn2.MouseButton1Down:Connect(function()
		playClick()
		minimized = not minimized
		TweenService:Create(root, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), {
			Size = minimized and UDim2.new(0, winSize.X.Offset, 0, 36) or winSize,
		}):Play()
	end)

	-- 侧边栏 + 内容区
	local sideFrac = cfg.SideBarWidth or 0.34
	local sidebar = make("ScrollingFrame", {
		Position = UDim2.new(0, 0, 0, 36),
		Size = UDim2.new(sideFrac, 0, 1, -36),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = Color3.fromRGB(255, 255, 255),
		ScrollBarImageTransparency = 0.55,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ZIndex = 10,
		Parent = root,
	})
	local content = make("Frame", {
		Position = UDim2.new(sideFrac, 0, 0, 36),
		Size = UDim2.new(1 - sideFrac, 0, 1, -36),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = root,
	})
	-- 选中高亮条：Septus TabMarker（白色低透明 + 圆角 7，Quint 滑动）
	local highlight = make("Frame", {
		Size = UDim2.new(1, -30, 0, 34),
		Position = UDim2.new(0, 15, 0, 4),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.92,
		BorderSizePixel = 0,
		ZIndex = 10,
		Parent = sidebar,
	})
	round(highlight, 7)

	make("UIListLayout", {
		Padding = UDim.new(0, 4),
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = sidebar,
	})
	make("UIPadding", { PaddingLeft = UDim.new(0, 15), PaddingRight = UDim.new(0, 15), Parent = sidebar })

	local win = {}
	local pages = {}
	local tabBtns = {}
	local tabLabels = {}
	local activeTab = 1

	-- Septus Cascade：切页时卡片按 0.04s 步进瀑布渐显
	local function cascadeIn(page)
		local idx = 0
		for _, card in ipairs(page:GetChildren()) do
			if card:IsA("GuiObject") and idx < 14 then
				idx = idx + 1
				local info = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, (idx - 1) * 0.04)
				if card:GetAttribute("cBG") == nil then
					card:SetAttribute("cBG", card.BackgroundTransparency)
				end
				card.BackgroundTransparency = 1
				TweenService:Create(card, info, { BackgroundTransparency = card:GetAttribute("cBG") }):Play()
				for _, d in ipairs(card:GetChildren()) do
					if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
						if d:GetAttribute("cTxt") == nil then
							d:SetAttribute("cTxt", d.TextTransparency)
						end
						d.TextTransparency = 1
						TweenService:Create(d, info, { TextTransparency = d:GetAttribute("cTxt") }):Play()
					elseif d:IsA("Frame") or d:IsA("ImageLabel") then
						if d:GetAttribute("cBG") == nil then
							d:SetAttribute("cBG", d.BackgroundTransparency)
						end
						d.BackgroundTransparency = 1
						TweenService:Create(d, info, { BackgroundTransparency = d:GetAttribute("cBG") }):Play()
					end
				end
			end
		end
	end

	local function moveToTab(i, animate)
		local btn = tabBtns[i]
		if not btn then
			return
		end
		local direction = (i >= activeTab) and 1 or -1
		local y = btn.AbsolutePosition.Y - sidebar.AbsolutePosition.Y + sidebar.CanvasPosition.Y
		local target = UDim2.new(0, 15, 0, math.max(y, 4))
		if animate then
			TweenService:Create(highlight, TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = target }):Play()
		else
			highlight.Position = target
		end
		for idx, b in ipairs(tabBtns) do
			local col = (idx == i) and Theme.Text or Theme.SubText
			b.TextColor3 = col
			if tabLabels[idx] then
				tabLabels[idx].TextColor3 = col
			end
		end
		for idx, p in ipairs(pages) do
			local show = (idx == i)
			if show and animate and not p.Visible then
				-- Septus 页面切换：方向感知滑入 + 瀑布渐显
				p.Visible = true
				p.Position = UDim2.new(0, 0, 0, 14 * direction)
				TweenService:Create(p, TweenInfo.new(0.36, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, 0.05), { Position = UDim2.new(0, 0, 0, 0) }):Play()
				cascadeIn(p)
			else
				p.Visible = show
			end
		end
		activeTab = i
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
			ScrollBarImageColor3 = Color3.fromRGB(255, 255, 255),
			ScrollBarImageTransparency = 0.55,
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
			Size = UDim2.new(1, -30, 0, 34),
			BackgroundColor3 = Theme.Card,
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 11,
			LayoutOrder = index,
			Parent = sidebar,
		})
		round(btn, 7)

		-- 页签小图标：暗色芯片 + 像素图标
		local chip = make("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 2, 0.5, 0),
			Size = UDim2.fromOffset(26, 26),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 12,
			Parent = btn,
		})
		pixelIcon(chip, t.Icon or "fx", 2, 1, nil)

		local label = make("TextLabel", {
			Position = UDim2.new(0, 34, 0, 0),
			Size = UDim2.new(1, -40, 1, 0),
			BackgroundTransparency = 1,
			Text = t.Title or "页签",
			TextSize = 14,
			Font = Theme.Font,
			TextColor3 = Theme.SubText,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 12,
			Parent = btn,
		})
		tabLabels[index] = label
		-- Septus 侧栏动效：悬停提亮 + 按压缩放回弹
		btn.MouseEnter:Connect(function()
			if index ~= activeTab then
				spring(label, { TextColor3 = Theme.Text })
				spring(btn, { BackgroundTransparency = 0.96 })
			end
		end)
		btn.MouseLeave:Connect(function()
			if index ~= activeTab then
				spring(label, { TextColor3 = Theme.SubText })
				spring(btn, { BackgroundTransparency = 1 })
			end
		end)
		btn.MouseButton1Down:Connect(function()
			playClick()
			moveToTab(index, true)
		end)

		pages[index] = page
		tabBtns[index] = btn
		task.defer(moveToTab, index, false)

		local tabObj = {}
		tabObj.Page = page

		-- 通用卡片：Septus 平面卡（无描边，圆角 8）
		local function newCard(minHeight, interactive)
			local card = make("Frame", {
				BackgroundColor3 = Theme.Card,
				BackgroundTransparency = 0.05,
				Size = UDim2.new(1, -8, 0, minHeight or 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BorderSizePixel = 0,
				ZIndex = 11,
				Parent = page,
			})
			round(card, 8)
			make("UIPadding", {
				PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14),
				PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12),
				Parent = card,
			})
			return card
		end

		-- Septus 行组：连续控件并入同一张卡，行间细分隔线
		local curGroup, curOrder = nil, 0
		local function breakGroup()
			curGroup = nil
		end
		local function addRow(height)
			if not curGroup then
				curGroup = make("Frame", {
					BackgroundColor3 = Theme.Card,
					BackgroundTransparency = 0.05,
					Size = UDim2.new(1, -8, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BorderSizePixel = 0,
					ZIndex = 11,
					Parent = page,
				})
				round(curGroup, 8)
				make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = curGroup })
				curOrder = 0
			end
			curOrder = curOrder + 1
			if curOrder > 1 then
				make("Frame", {
					Size = UDim2.new(1, -28, 0, 1),
					BackgroundColor3 = Color3.fromRGB(255, 255, 255),
					BackgroundTransparency = 0.92,
					BorderSizePixel = 0,
					LayoutOrder = curOrder,
					ZIndex = 12,
					Parent = curGroup,
				})
				curOrder = curOrder + 1
			end
			local row = make("Frame", {
				Size = UDim2.new(1, 0, 0, height),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				LayoutOrder = curOrder,
				ZIndex = 12,
				Parent = curGroup,
			})
			return row
		end
		local function rowLit(row, amount)
			return Theme.Card:Lerp(Color3.fromRGB(255, 255, 255), amount)
		end
		local function rowHover(row)
			row.MouseEnter:Connect(function()
				TweenService:Create(row, HOVER_T, { BackgroundColor3 = rowLit(row, 0.055), BackgroundTransparency = 0 }):Play()
			end)
			row.MouseLeave:Connect(function()
				TweenService:Create(row, HOVER_T, { BackgroundColor3 = Theme.Card, BackgroundTransparency = 1 }):Play()
			end)
		end

		local function addTitle(card, text)
			return make("TextLabel", {
				Size = UDim2.new(1, -30, 0, 16),
				BackgroundTransparency = 1,
				Text = text or "",
				TextSize = 13,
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
			breakGroup()
			local holder = make("Frame", {
				Size = UDim2.new(1, -8, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ZIndex = 11,
				Parent = page,
			})
			make("TextLabel", {
				Size = UDim2.new(1, -8, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				Position = UDim2.new(0, 4, 0, 0),
				BackgroundTransparency = 1,
				Text = t.Title or "",
				TextSize = 14,
				Font = Theme.FontBold,
				TextColor3 = Color3.fromRGB(220, 220, 220),
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 12,
				Parent = holder,
			})
			return holder
		end

		function tabObj:Button(t)
			t = t or {}
			local row = addRow(52)
			make("TextLabel", {
				Position = UDim2.new(0, 14, 0, 8),
				Size = UDim2.new(1, -30, 0, 20),
				BackgroundTransparency = 1,
				Text = t.Title or "",
				TextSize = 13,
				Font = Theme.FontBold,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 13,
				Parent = row,
			})
			if t.Desc and t.Desc ~= "" then
				make("TextLabel", {
					Position = UDim2.new(0, 14, 0, 28),
					Size = UDim2.new(1, -30, 0, 16),
					BackgroundTransparency = 1,
					Text = t.Desc,
					TextSize = 11,
					Font = Theme.Font,
					TextColor3 = Theme.SubText,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					ZIndex = 13,
					Parent = row,
				})
			end
			rowHover(row)
			row.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					playClick()
					TweenService:Create(row, PRESS_T, { BackgroundColor3 = rowLit(row, 0.105), BackgroundTransparency = 0 }):Play()
					if t.Callback then
						t.Callback()
					end
				end
			end)
			row.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					TweenService:Create(row, HOVER_T, { BackgroundColor3 = Theme.Card, BackgroundTransparency = 1 }):Play()
				end
			end)
			return row
		end

		function tabObj:Toggle(t)
			t = t or {}
			local row = addRow(50)
			make("TextLabel", {
				Position = UDim2.new(0, 14, 0, 7),
				Size = UDim2.new(1, -70, 0, 20),
				BackgroundTransparency = 1,
				Text = t.Title or "",
				TextSize = 13,
				Font = Theme.FontBold,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 13,
				Parent = row,
			})
			if t.Desc and t.Desc ~= "" then
				make("TextLabel", {
					Position = UDim2.new(0, 14, 0, 26),
					Size = UDim2.new(1, -70, 0, 16),
					BackgroundTransparency = 1,
					Text = t.Desc,
					TextSize = 11,
					Font = Theme.Font,
					TextColor3 = Theme.SubText,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					ZIndex = 13,
					Parent = row,
				})
			end

			local state = t.Value == true
			local track = make("TextButton", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -14, 0, 14),
				Size = UDim2.fromOffset(40, 22),
				BackgroundColor3 = state and Theme.SwitchOn or Color3.fromRGB(38, 38, 38),
				Text = "",
				AutoButtonColor = false,
				ZIndex = 13,
				Parent = row,
			})
			round(track, 99)
			local knob = make("Frame", {
				Position = state and UDim2.new(1, -19, 0, 3) or UDim2.new(0, 3, 0, 3),
				Size = UDim2.fromOffset(16, 16),
				BackgroundColor3 = Color3.fromRGB(255, 255, 255),
				BorderSizePixel = 0,
				ZIndex = 14,
				Parent = track,
			})
			round(knob, 99)

			local SW_MOVE = TweenInfo.new(0.46, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			local SW_SHAPE = TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			local SW_COLOR = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

			local function set(state2)
				state = state2
				-- 滑块横向拉长后回弹
				knob.Size = UDim2.fromOffset(20, 14)
				TweenService:Create(knob, SW_MOVE, {
					Position = state2 and UDim2.new(1, -19, 0, 3) or UDim2.new(0, 3, 0, 3),
				}):Play()
				TweenService:Create(knob, SW_SHAPE, { Size = UDim2.fromOffset(16, 16) }):Play()
				TweenService:Create(track, SW_COLOR, { BackgroundColor3 = state2 and Theme.SwitchOn or Color3.fromRGB(38, 38, 38) }):Play()
				if t.Callback then
					t.Callback(state2)
				end
			end

			track.MouseButton1Down:Connect(function()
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
				Size = UDim2.new(1, -8, 0, 4),
				BackgroundColor3 = Color3.fromRGB(38, 38, 38),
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
				Size = UDim2.fromOffset(14, 14),
				BackgroundColor3 = Color3.fromRGB(255, 255, 255),
				BorderSizePixel = 0,
				ZIndex = 14,
				Parent = bar,
			})
			round(knob, 99)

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
				BackgroundColor3 = Color3.fromRGB(22, 22, 22),
				BackgroundTransparency = 0,
				Text = current .. "  ▾",
				TextSize = 13,
				Font = Theme.Font,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				AutoButtonColor = false,
				ZIndex = 12,
				Parent = card,
			})
			round(selBtn, 6)
			make("UIPadding", { PaddingLeft = UDim.new(0, 10), Parent = selBtn })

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
					BackgroundColor3 = Color3.fromRGB(22, 22, 22),
					BackgroundTransparency = 0,
					Text = tostring(opt),
					TextSize = 12,
					Font = Theme.Font,
					TextColor3 = Theme.Text,
					AutoButtonColor = false,
					LayoutOrder = i,
					ZIndex = 13,
					Parent = list,
				})
				round(ob, 6)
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
			round(box, 6)
			make("UIPadding", { PaddingLeft = UDim.new(0, 10), Parent = box })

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
		-- Septus 通知：深色卡片 + 白标题 + 灰正文 + Back 弹出
		local toast = make("Frame", {
			BackgroundColor3 = Theme.Card,
			BackgroundTransparency = 0.05,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BorderSizePixel = 0,
			Parent = holder,
		})
		round(toast, 8)
		glowStroke(toast, 1, 0.4)
		make("UIPadding", {
			PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
			PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9),
			Parent = toast,
		})
		make("TextLabel", {
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Text = t.Title or "通知",
			TextSize = 12,
			Font = Theme.FontBold,
			TextColor3 = Theme.Text,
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
				TextSize = 11,
				Font = Theme.Font,
				TextColor3 = Theme.SubText,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = toast,
			})
		end

		local sc = make("UIScale", { Scale = 0.55 }, toast)
		TweenService:Create(sc, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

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
	Title = "AT 界面库",
	Author = "AT Lib v37 · 黑白渐变",
	Folder = "AT-HUB",
	Size = UDim2.fromOffset(480, 330),
})

-- ── 主面板 ──
local mainTab = Window:Tab({ Title = "主面板", Icon = "cam" })

do -- Septus 主页：版本卡 + 状态卡 + 信息卡（收拢局部变量）
-- ── Septus 版本卡：徽章 + 大版本号 + 状态胶囊 + 检查更新 ──
local verCard = mainTab:NewCard(66)
local verBadge = make("Frame", {
	Position = UDim2.fromOffset(4, 12),
	Size = UDim2.fromOffset(42, 42),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 0.92,
	BorderSizePixel = 0,
	Parent = verCard,
})
round(verBadge, 11)
make("TextLabel", {
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundTransparency = 1,
	Text = "AT",
	TextSize = 15,
	Font = Theme.FontBold,
	TextColor3 = Theme.Text,
	Parent = verBadge,
})
make("TextLabel", {
	Position = UDim2.fromOffset(58, 11),
	Size = UDim2.new(0, 160, 0, 14),
	BackgroundTransparency = 1,
	Text = "脚本版本",
	TextSize = 11,
	Font = Theme.Font,
	TextColor3 = Theme.SubText,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = verCard,
})
local verNum = make("TextLabel", {
	Position = UDim2.fromOffset(58, 27),
	Size = UDim2.new(0, 60, 0, 28),
	BackgroundTransparency = 1,
	Text = "v37",
	TextSize = 22,
	Font = Theme.FontBold,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = verCard,
})
-- 状态胶囊：圆点 + 文字（检查中灰点脉冲 / 最新绿点）
local verPill = make("Frame", {
	Position = UDim2.fromOffset(118, 30),
	Size = UDim2.fromOffset(96, 22),
	BackgroundColor3 = Theme.Text,
	BackgroundTransparency = 0.85,
	BorderSizePixel = 0,
	Parent = verCard,
})
round(verPill, 9)
local verDot = make("Frame", {
	Position = UDim2.fromOffset(8, 8),
	Size = UDim2.fromOffset(6, 6),
	BackgroundColor3 = Color3.fromRGB(96, 214, 128),
	BorderSizePixel = 0,
	Parent = verPill,
})
round(verDot, 9)
local verPillText = make("TextLabel", {
	Position = UDim2.fromOffset(20, 0),
	Size = UDim2.new(1, -26, 1, 0),
	BackgroundTransparency = 1,
	Text = "已是最新",
	TextSize = 11,
	Font = Theme.Font,
	TextColor3 = Theme.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = verPill,
})
-- 检查更新按钮：悬停提亮 + 按压缩放回弹
local verBtn = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -4, 0.5, 0),
	Size = UDim2.fromOffset(88, 30),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 0.92,
	Text = "检查更新",
	TextSize = 11,
	Font = Theme.Font,
	TextColor3 = Theme.Text,
	AutoButtonColor = false,
	Parent = verCard,
})
round(verBtn, 8)
local verBtnScale = make("UIScale", { Scale = 1 }, verBtn)
verBtn.MouseEnter:Connect(function()
	spring(verBtn, { BackgroundTransparency = 0.82 })
end)
verBtn.MouseLeave:Connect(function()
	spring(verBtn, { BackgroundTransparency = 0.92 })
	spring(verBtnScale, { Scale = 1 })
end)
verBtn.MouseButton1Down:Connect(function()
	TweenService:Create(verBtnScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.94 }):Play()
end)
verBtn.MouseButton1Up:Connect(function()
	TweenService:Create(verBtnScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end)
verBtn.MouseButton1Down:Connect(function()
	playClick()
	verDot.BackgroundColor3 = Color3.fromRGB(150, 150, 150)
	verPillText.Text = "检查中…"
	local pulse = TweenService:Create(verDot, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { BackgroundTransparency = 0.75 })
	pulse:Play()
	task.delay(1.5, function()
		if not verDot.Parent then
			return
		end
		pulse:Cancel()
		verDot.BackgroundTransparency = 0
		verDot.BackgroundColor3 = Color3.fromRGB(96, 214, 128)
		verPillText.Text = "已是最新"
		Window:Notify({ Title = "检查更新", Content = "v37 已是最新版本", Duration = 2 })
	end)
end)

-- ── Septus 状态卡片：FPS / 延迟 / 人数（迷你柱状图 + 均线 + 呼吸点） ──
local statsRow = make("Frame", {
	Size = UDim2.new(1, -8, 0, 118),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Parent = mainTab.Page,
})
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = statsRow,
})

local graphVals = setmetatable({}, { __mode = "k" })
local function graphCard(title, floorVal, order)
	local card = make("Frame", {
		Size = UDim2.new(1 / 3, -6, 1, 0),
		BackgroundColor3 = Theme.Card,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Parent = statsRow,
	})
	round(card, 8)
	card.MouseEnter:Connect(function()
		TweenService:Create(card, HOVER_T, { BackgroundColor3 = Theme.Card:Lerp(Color3.fromRGB(255, 255, 255), 0.055) }):Play()
	end)
	card.MouseLeave:Connect(function()
		TweenService:Create(card, HOVER_T, { BackgroundColor3 = Theme.Card }):Play()
	end)
	make("TextLabel", {
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.new(0.5, 0, 0, 14),
		BackgroundTransparency = 1,
		Text = title,
		TextSize = 11,
		Font = Theme.Font,
		TextColor3 = Theme.SubText,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})
	local dot = make("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 13),
		Size = UDim2.fromOffset(6, 6),
		BackgroundColor3 = Theme.Text,
		BorderSizePixel = 0,
		Parent = card,
	})
	round(dot, 9)
	TweenService:Create(dot, TweenInfo.new(1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { BackgroundTransparency = 0.8 }):Play()
	local value = make("TextLabel", {
		Position = UDim2.fromOffset(12, 26),
		Size = UDim2.new(1, -24, 0, 26),
		BackgroundTransparency = 1,
		Text = "0",
		TextSize = 20,
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})
	local holder = make("Frame", {
		Position = UDim2.fromOffset(12, 60),
		Size = UDim2.new(1, -24, 1, -70),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = card,
	})
	make("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, -1),
		BackgroundColor3 = Theme.Text,
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = holder,
	})
	local avgLine = make("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, -8),
		BackgroundColor3 = Theme.Text,
		BackgroundTransparency = 0.78,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = holder,
	})
	local bars = {}
	for i = 1, 15 do
		local bar = make("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Size = UDim2.new(1 / 15, -4, 0.06, 0),
			Position = UDim2.new((i - 2) / 15, 2, 1, -2),
			BackgroundColor3 = Theme.Text,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Parent = holder,
		})
		round(bar, 3)
		make("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.55) }),
			Parent = bar,
		})
		bars[i] = bar
	end
	return { value = value, avgLine = avgLine, bars = bars, floor = floorVal }
end

local function graphPush(g, v, text)
	g.value.Text = text
	local bar = table.remove(g.bars, 1)
	graphVals[bar] = v
	g.bars[#g.bars + 1] = bar
	local count = #g.bars
	local sum, peak = 0, 0
	for i = 2, count do
		local val = graphVals[g.bars[i]] or 0
		sum = sum + val
		if val > peak then
			peak = val
		end
	end
	local avg = sum / (count - 1)
	local top = math.max(g.floor, peak * 1.15)
	TweenService:Create(g.avgLine, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(0, 0, 1 - math.clamp(avg / top, 0.06, 1), -2),
	}):Play()
	for i = 1, count do
		local b = g.bars[i]
		local slot = i - 2
		local h = math.clamp((graphVals[b] or 0) / top, 0.06, 1)
		local fade = slot < 0 and 1 or 0.8 - 0.7 * (slot / 14)
		if i == count then
			b.Position = UDim2.new(1, 2, 1, -2)
			b.Size = UDim2.new(1 / 15, -4, 0.06, 0)
			b.BackgroundTransparency = 1
		end
		TweenService:Create(b, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(slot / 15, 2, 1, -2),
			Size = UDim2.new(1 / 15, -4, h, 0),
			BackgroundTransparency = fade,
		}):Play()
	end
end

local fpsGraph = graphCard("FPS", 60, 1)
local pingGraph = graphCard("延迟", 120, 2)
local playersGraph = graphCard("人数", 8, 3)

do
	local frames = 0
	RunService.RenderStepped:Connect(function()
		frames = frames + 1
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local fps = frames
			frames = 0
			graphPush(fpsGraph, fps, tostring(fps))
			local ping = 0
			pcall(function()
				ping = math.floor(Players.LocalPlayer:GetNetworkPing() * 1000)
			end)
			graphPush(pingGraph, ping, ping .. "ms")
			local n = #Players:GetPlayers()
			graphPush(playersGraph, n, tostring(n))
		end
	end)
end

-- ── Septus 信息卡：服务器 ID / 地图 ID（一键复制） ──
local infoRow = make("Frame", {
	Size = UDim2.new(1, -8, 0, 60),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Parent = mainTab.Page,
})
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = infoRow,
})
local function copyCard(title, val, order)
	local card = make("Frame", {
		Size = UDim2.new(0.5, -4, 1, 0),
		BackgroundColor3 = Theme.Card,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Parent = infoRow,
	})
	round(card, 8)
	card.MouseEnter:Connect(function()
		TweenService:Create(card, HOVER_T, { BackgroundColor3 = Theme.Card:Lerp(Color3.fromRGB(255, 255, 255), 0.055) }):Play()
	end)
	card.MouseLeave:Connect(function()
		TweenService:Create(card, HOVER_T, { BackgroundColor3 = Theme.Card }):Play()
	end)
	make("TextLabel", {
		Position = UDim2.fromOffset(12, 9),
		Size = UDim2.new(1, -100, 0, 13),
		BackgroundTransparency = 1,
		Text = title,
		TextSize = 10,
		Font = Theme.Font,
		TextColor3 = Theme.SubText,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = card,
	})
	make("TextLabel", {
		Position = UDim2.fromOffset(12, 24),
		Size = UDim2.new(1, -100, 0, 18),
		BackgroundTransparency = 1,
		Text = val,
		TextSize = 13,
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = card,
	})
	local btn = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(64, 28),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.92,
		Text = "复制",
		TextSize = 11,
		Font = Theme.Font,
		TextColor3 = Theme.Text,
		AutoButtonColor = false,
		Parent = card,
	})
	round(btn, 8)
	local btnScale = make("UIScale", { Scale = 1 }, btn)
	btn.MouseEnter:Connect(function()
		spring(btn, { BackgroundTransparency = 0.82 })
	end)
	btn.MouseLeave:Connect(function()
		spring(btn, { BackgroundTransparency = 0.92 })
		spring(btnScale, { Scale = 1 })
	end)
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(btnScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.93 }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(btnScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end)
	btn.MouseButton1Down:Connect(function()
		playClick()
		local copied = false
		pcall(function()
			local copy = setclipboard or toclipboard or set_clipboard
			if copy then
				copy(tostring(val))
				copied = true
			end
		end)
		btn.Text = copied and "已复制!" or "不可用"
		task.delay(1.5, function()
			if btn.Parent then
				btn.Text = "复制"
			end
		end)
	end)
end
copyCard("服务器 ID", game.JobId ~= "" and game.JobId or "单机 / 工作室", 1)
copyCard("地图 ID", tostring(game.PlaceId), 2)
end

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
	Desc = "版本: v37\n状态: 待机\n模式: 纯界面外壳",
})

mainTab:Button({
	Title = "一键开始",
	Desc = "演示按钮：点击只弹提示",
	Callback = function()
		Window:Notify({ Title = "已开始", Content = "演示：本界面无真实功能", Duration = 3 })
		status:SetDesc("版本: v37\n状态: 运行中（演示）\n模式: 纯界面外壳")
	end,
})

mainTab:Button({
	Title = "全部停止",
	Callback = function()
		Window:Notify({ Title = "已停止", Content = "演示：本次运行 0 秒", Duration = 3 })
		status:SetDesc("版本: v37\n状态: 待机\n模式: 纯界面外壳")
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

-- ── 工具页：全部真实可用的代码功能 ──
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
	Title = "屏幕风格",
	Options = { "标准", "高对比", "柔和" },
	Default = "标准",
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
fxTab:Section({ Title = "特效卡展示：选中卡描边变主题色" })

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
	Ambient = Color3.fromRGB(200, 210, 200),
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

local toolTab = Window:Tab({ Title = "工具", Icon = "slider" })

-- 实时时钟（真实系统时间，每秒刷新）
toolTab:Section({ Title = "实时时钟" })
do
	local clockCard = toolTab:NewCard(40)
	local clockLabel = make("TextLabel", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = os.date("%Y-%m-%d %H:%M:%S"),
		TextSize = 18,
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		Parent = clockCard,
	})
	task.spawn(function()
		while clockLabel.Parent do
			clockLabel.Text = os.date("%Y-%m-%d %H:%M:%S")
			task.wait(1)
		end
	end)
end

-- 秒表（真实计时：开始/暂停/重置）
toolTab:Section({ Title = "秒表" })
do
	local swCard = toolTab:NewCard(84)
	local swLabel = make("TextLabel", {
		Position = UDim2.new(0, 0, 0, 2),
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundTransparency = 1,
		Text = "00:00.00",
		TextSize = 22,
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		Parent = swCard,
	})
	local running, startAt, elapsed = false, 0, 0
	local swBtnRow = make("Frame", {
		Position = UDim2.new(0, 0, 0, 36),
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		Parent = swCard,
	})
	local function mkBtn(txt, x)
		local b = make("TextButton", {
			Position = UDim2.new(x, 0, 0, 0),
			Size = UDim2.new(0, 88, 1, 0),
			BackgroundColor3 = Color3.fromRGB(22, 22, 22),
			Text = txt,
			TextSize = 13,
			Font = Theme.FontBold,
			TextColor3 = Theme.Text,
			AutoButtonColor = false,
			Parent = swBtnRow,
		})
		round(b, 6)
		return b
	end
	local toggleBtn = mkBtn("开始", 0)
	local resetBtn = mkBtn("重置", 100)
	task.spawn(function()
		while swLabel.Parent do
			if running then
				local t = elapsed + (os.clock() - startAt)
				swLabel.Text = string.format("%02d:%05.2f", math.floor(t / 60), t % 60)
			end
			task.wait(0.05)
		end
	end)
	toggleBtn.MouseButton1Down:Connect(function()
		playClick()
		if running then
			elapsed = elapsed + (os.clock() - startAt)
			running = false
			toggleBtn.Text = "开始"
		else
			startAt = os.clock()
			running = true
			toggleBtn.Text = "暂停"
		end
	end)
	resetBtn.MouseButton1Down:Connect(function()
		playClick()
		running, elapsed = false, 0
		swLabel.Text = "00:00.00"
		toggleBtn.Text = "开始"
	end)
end

-- 抛硬币（真随机结果）
toolTab:Section({ Title = "抛硬币" })
do
	local coinCard = toolTab:NewCard(56)
	local coinLabel = make("TextLabel", {
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(1, -100, 1, 0),
		BackgroundTransparency = 1,
		Text = "点击按钮抛一次",
		TextSize = 17,
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = coinCard,
	})
	local coinBtn = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(84, 30),
		BackgroundColor3 = Color3.fromRGB(22, 22, 22),
		Text = "抛硬币",
		TextSize = 13,
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		AutoButtonColor = false,
		Parent = coinCard,
	})
	round(coinBtn, 6)
	coinBtn.MouseButton1Down:Connect(function()
		playClick()
		local n = math.random(1, 1000)
		local flips = math.random(6, 12)
		task.spawn(function()
			for i = 1, flips do
				coinLabel.Text = (i % 2 == 0) and "正面" or "反面"
				task.wait(0.07)
			end
			coinLabel.Text = (n % 2 == 0) and "正面 ✓" or "反面 ✓"
		end)
	end)
end

-- 手速测试（10 秒真实点击计数）
toolTab:Section({ Title = "手速测试（10 秒）" })
do
	local cpsCard = toolTab:NewCard(96)
	local cpsLabel = make("TextLabel", {
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		Text = "点击下方按钮，10 秒内点越多越快",
		TextSize = 13,
		Font = Theme.Font,
		TextColor3 = Theme.SubText,
		Parent = cpsCard,
	})
	local cpsBig = make("TextLabel", {
		Position = UDim2.new(0, 0, 0, 24),
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		Text = "0 次点击",
		TextSize = 20,
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		Parent = cpsCard,
	})
	local cpsBtn = make("TextButton", {
		Position = UDim2.new(0, 0, 0, 60),
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundColor3 = Color3.fromRGB(22, 22, 22),
		Text = "点我！",
		TextSize = 14,
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		AutoButtonColor = false,
		Parent = cpsCard,
	})
	round(cpsBtn, 6)
	local counting, count = false, 0
	cpsBtn.MouseButton1Down:Connect(function()
		if counting then
			count = count + 1
			cpsBig.Text = count .. " 次点击"
		else
			counting, count = true, 1
			cpsBig.Text = "1 次点击"
			task.spawn(function()
				task.wait(10)
				counting = false
				cpsBig.Text = string.format("%d 次 · %.1f 次/秒", count, count / 10)
			end)
		end
	end)
end

-- 反应测试（真实测毫秒）
toolTab:Section({ Title = "反应测试" })
do
	local rtCard = toolTab:NewCard(96)
	local rtLabel = make("TextLabel", {
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		Text = "等按钮变绿后立刻点击",
		TextSize = 13,
		Font = Theme.Font,
		TextColor3 = Theme.SubText,
		Parent = rtCard,
	})
	local rtBig = make("TextLabel", {
		Position = UDim2.new(0, 0, 0, 24),
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		Text = "—",
		TextSize = 20,
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		Parent = rtCard,
	})
	local rtBtn = make("TextButton", {
		Position = UDim2.new(0, 0, 0, 60),
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundColor3 = Color3.fromRGB(22, 22, 22),
		Text = "开始",
		TextSize = 14,
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		AutoButtonColor = false,
		Parent = rtCard,
	})
	round(rtBtn, 6)
	local waiting, greenAt = false, 0
	rtBtn.MouseButton1Down:Connect(function()
		if waiting then
			waiting = false
			local ms = math.floor((os.clock() - greenAt) * 1000)
			rtBig.Text = ms .. " 毫秒"
			rtBtn.BackgroundColor3 = Color3.fromRGB(22, 22, 22)
			rtBtn.Text = "再来一次"
		else
			waiting = true
			rtBig.Text = "准备…"
			rtBtn.Text = "变绿后点我"
			task.spawn(function()
				task.wait(math.random(12, 35) / 10)
				if waiting then
					greenAt = os.clock()
					rtBtn.BackgroundColor3 = Color3.fromRGB(46, 213, 115)
				end
			end)
		end
	end)
end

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
local segBar, segSwitch -- 前置声明：分段标签条与切换函数
local segIndex = 1
-- Septus TabMarker：白色低透明 + 圆角 7
local panelHighlight = make("Frame", {
	Size = UDim2.new(1, -16, 0, 36),
	Position = UDim2.new(0, 8, 0, 64),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 0.92,
	BorderSizePixel = 0,
	Parent = panelSide,
})
round(panelHighlight, 7)

local function panelMoveTo(i)
	local btn = panelMenuBtns[i]
	if btn then
		local y = btn.AbsolutePosition.Y - panelSide.AbsolutePosition.Y
		TweenService:Create(panelHighlight, TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.new(0, 8, 0, math.max(y, 58)) }):Play()
	end
	for idx, b in ipairs(panelMenuBtns) do
		b.TextColor3 = (idx == i) and Theme.Text or Theme.SubText
	end
	for idx, p in ipairs(panelPages) do
		p.Visible = (idx == i)
	end
	if segBar then
		segBar.Visible = (i == 2)
		if i == 2 then
			segSwitch(segIndex, true)
		end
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

-- ── Septus 分段标签条（BuildAppearanceTabs 同款：滑块 Quint 滑动 + 子页滑入渐显） ──
do
local SEG_NAMES = { "界面", "特效", "主题" }
local segBtns = {}
local panelSubPages = {}

segBar = make("Frame", {
	Position = UDim2.new(0, 148, 0, 8),
	Size = UDim2.new(1, -156, 0, 34),
	BackgroundColor3 = Theme.Card,
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 20,
	Parent = panel,
})
round(segBar, 9)
glowStroke(segBar, 1, 0.7)

local segTrack = make("Frame", {
	Size = UDim2.new(1, -6, 1, -6),
	Position = UDim2.fromOffset(3, 3),
	BackgroundTransparency = 1,
	Parent = segBar,
})
local segThumb = make("Frame", {
	Size = UDim2.fromScale(1 / #SEG_NAMES, 1),
	BackgroundColor3 = Theme.Panel,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	ZIndex = 21,
	Parent = segTrack,
})
round(segThumb, 7)

for si, name in ipairs(SEG_NAMES) do
	local sb = make("TextButton", {
		Size = UDim2.fromScale(1 / #SEG_NAMES, 1),
		Position = UDim2.fromScale((si - 1) / #SEG_NAMES, 0),
		BackgroundTransparency = 1,
		Text = name,
		TextSize = 12,
		Font = Theme.FontBold,
		TextColor3 = (si == 1) and Theme.Text or Theme.SubText,
		AutoButtonColor = false,
		ZIndex = 22,
		Parent = segTrack,
	})
	segBtns[si] = sb
	sb.MouseEnter:Connect(function()
		if segIndex ~= si then
			spring(sb, { TextColor3 = Theme.Text })
		end
	end)
	sb.MouseLeave:Connect(function()
		if segIndex ~= si then
			spring(sb, { TextColor3 = Theme.SubText })
		end
	end)
	sb.MouseButton1Down:Connect(function()
		playClick()
		segSwitch(si, true)
	end)
end

-- 子页瀑布渐显（同主窗口 Cascade）
local function panelCascade(page)
	local idx = 0
	for _, row in ipairs(page:GetChildren()) do
		if row:IsA("GuiObject") and idx < 14 then
			idx = idx + 1
			local info = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, (idx - 1) * 0.04)
			if row:GetAttribute("cBG") == nil then
				row:SetAttribute("cBG", row.BackgroundTransparency)
			end
			row.BackgroundTransparency = 1
			TweenService:Create(row, info, { BackgroundTransparency = row:GetAttribute("cBG") }):Play()
			for _, d in ipairs(row:GetChildren()) do
				if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
					if d:GetAttribute("cTxt") == nil then
						d:SetAttribute("cTxt", d.TextTransparency)
					end
					d.TextTransparency = 1
					TweenService:Create(d, info, { TextTransparency = d:GetAttribute("cTxt") }):Play()
				end
			end
		end
	end
end

segSwitch = function(idx, animate)
	if idx == segIndex and not animate then
		return
	end
	local direction = (idx >= segIndex) and 1 or -1
	segIndex = idx
	TweenService:Create(segThumb, TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromScale((idx - 1) / #SEG_NAMES, 0) }):Play()
	for si, b in ipairs(segBtns) do
		b.TextColor3 = (si == idx) and Theme.Text or Theme.SubText
	end
	for si, p in ipairs(panelSubPages) do
		local show = (si == idx)
		if show and animate and not p.Visible then
			p.Visible = true
			p.Position = UDim2.new(0, 140, 0, 48 + 14 * direction)
			TweenService:Create(p, TweenInfo.new(0.36, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.new(0, 140, 0, 48) }):Play()
			panelCascade(p)
		else
			p.Visible = show
		end
	end
end
end

local function panelPage(topOffset)
	topOffset = topOffset or 0
	local page = make("ScrollingFrame", {
		Position = UDim2.new(0, 140, 0, topOffset),
		Size = UDim2.new(1, -140, 1, -topOffset),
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
panelPages[2] = panelPage(48) -- 界面
panelPages[3] = panelPage(48) -- 特效
panelPages[4] = panelPage(48) -- 主题
panelSubPages = { panelPages[2], panelPages[3], panelPages[4] }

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
	round(row, 8)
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
	-- 照参考文件：40×22 胶囊 + 白丸 16×16，off RGB(38,38,38) / on 绿
	local track = make("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(40, 22),
		BackgroundColor3 = state and Theme.SwitchOn or Color3.fromRGB(38, 38, 38),
		BorderSizePixel = 0,
		Parent = row,
	})
	round(track, 99)
	local knob = make("Frame", {
		Position = state and UDim2.new(1, -19, 0, 3) or UDim2.new(0, 3, 0, 3),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		Parent = track,
	})
	round(knob, 99)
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
		spring(knob, { Position = state and UDim2.new(1, -19, 0, 3) or UDim2.new(0, 3, 0, 3) })
		spring(track, { BackgroundColor3 = state and Theme.SwitchOn or Color3.fromRGB(38, 38, 38) })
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

local function panelCycler(page, order, label, options, callback)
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
		if callback then
			callback(options[idx])
		else
			Window:Notify({ Title = "设置", Content = "仅为界面演示", Duration = 1.5 })
		end
	end)
end

-- ── 多选控件：选项可自行添加／删除，勾选任意多项，全选/清空/确定 ──
local function panelMultiSelect(page, order, label, options, callback)
	local row = panelRow(page, order, label)
	local opts = {}
	for _, v in ipairs(options or {}) do
		table.insert(opts, tostring(v))
	end
	local chosen = {}
	local expanded = false
	local summary = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(96, 26),
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0.1,
		Text = "已选 0 项 ▸",
		TextSize = 12,
		Font = Theme.Font,
		TextColor3 = Theme.Text,
		AutoButtonColor = false,
		Parent = row,
	})
	round(summary, 4)
	local box = make("Frame", {
		Size = UDim2.new(1, -8, 0, 0),
		BackgroundColor3 = Theme.Card,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		LayoutOrder = order + 1,
		Visible = false,
		Parent = page,
	})
	round(box, 4)
	glowStroke(box, 1, 0.7)
	local list = make("ScrollingFrame", {
		Position = UDim2.new(0, 6, 0, 6),
		Size = UDim2.new(1, -12, 1, -76),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		Parent = box,
	})
	make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	local function countChosen()
		local n = 0
		for _ in pairs(chosen) do
			n = n + 1
		end
		return n
	end
	local function refreshSummary()
		summary.Text = "已选 " .. countChosen() .. " 项 " .. (expanded and "▾" or "▸")
	end

	local marks = {}
	local function rebuild()
		for _, c in ipairs(list:GetChildren()) do
			if c:IsA("TextButton") then
				c:Destroy()
			end
		end
		marks = {}
		for i, opt in ipairs(opts) do
			local item = make("TextButton", {
				Size = UDim2.new(1, -4, 0, 26),
				BackgroundColor3 = Theme.Panel,
				BackgroundTransparency = 0.3,
				Text = "",
				AutoButtonColor = false,
				LayoutOrder = i,
				Parent = list,
			})
			round(item, 4)
			local mark = make("TextLabel", {
				Position = UDim2.new(0, 8, 0.5, 0),
				Size = UDim2.fromOffset(18, 18),
				BackgroundTransparency = 1,
				Text = "○",
				TextSize = 14,
				Font = Theme.Font,
				TextColor3 = Theme.SubText,
				Parent = item,
			})
			make("TextLabel", {
				Position = UDim2.new(0, 32, 0, 0),
				Size = UDim2.new(1, -66, 1, 0),
				BackgroundTransparency = 1,
				Text = opt,
				TextSize = 12,
				Font = Theme.Font,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = item,
			})
			local del = make("TextButton", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -6, 0.5, 0),
				Size = UDim2.fromOffset(24, 24),
				BackgroundTransparency = 1,
				Text = "✕",
				TextSize = 13,
				Font = Theme.Font,
				TextColor3 = Theme.SubText,
				Parent = item,
			})
			marks[i] = mark
			item.MouseButton1Down:Connect(function()
				playClick()
				if chosen[i] then
					chosen[i] = nil
					mark.Text = "○"
					mark.TextColor3 = Theme.SubText
				else
					chosen[i] = true
					mark.Text = "●"
					mark.TextColor3 = Theme.Accent
				end
				refreshSummary()
			end)
			del.MouseButton1Down:Connect(function()
				playClick()
				table.remove(opts, i)
				chosen = {}
				rebuild()
				refreshSummary()
			end)
		end
	end
	rebuild()

	local function setAll(on)
		for i, mark in ipairs(marks) do
			chosen[i] = on or nil
			mark.Text = on and "●" or "○"
			mark.TextColor3 = on and Theme.Accent or Theme.SubText
		end
		refreshSummary()
	end

	local bar = make("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 6, 1, -40),
		Size = UDim2.new(1, -12, 0, 30),
		BackgroundTransparency = 1,
		Parent = box,
	})
	local function barBtn(text, px, fn)
		local b = make("TextButton", {
			Position = UDim2.new(px, 0, 0, 0),
			Size = UDim2.new(0.3333, -5, 1, 0),
			BackgroundColor3 = Theme.Panel,
			BackgroundTransparency = 0.1,
			Text = text,
			TextSize = 12,
			Font = Theme.Font,
			TextColor3 = Theme.Text,
			AutoButtonColor = false,
			Parent = bar,
		})
		round(b, 4)
		b.MouseButton1Down:Connect(function()
			playClick()
			fn()
		end)
	end
	barBtn("全选", 0, function()
		setAll(true)
	end)
	barBtn("清空", 0.3333, function()
		setAll(false)
	end)
	barBtn("确定", 0.6667, function()
		local idxs = {}
		for i in pairs(chosen) do
			table.insert(idxs, i)
		end
		table.sort(idxs)
		local sel = {}
		for _, i in ipairs(idxs) do
			table.insert(sel, opts[i])
		end
		if callback then
			callback(sel)
		else
			Window:Notify({ Title = label, Content = "已选 " .. #sel .. " 项", Duration = 1.5 })
		end
	end)

	local addRow = make("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 6, 1, -6),
		Size = UDim2.new(1, -12, 0, 28),
		BackgroundTransparency = 1,
		Parent = box,
	})
	local input = make("TextBox", {
		Size = UDim2.new(1, -66, 1, 0),
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0.2,
		Text = "",
		PlaceholderText = "输入新选项",
		PlaceholderColor3 = Theme.SubText,
		TextSize = 12,
		Font = Theme.Font,
		TextColor3 = Theme.Text,
		ClearTextOnFocus = false,
		Parent = addRow,
	})
	round(input, 4)
	local addBtn = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(60, 28),
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0.1,
		Text = "添加",
		TextSize = 12,
		Font = Theme.Font,
		TextColor3 = Theme.Accent,
		AutoButtonColor = false,
		Parent = addRow,
	})
	round(addBtn, 4)
	addBtn.MouseButton1Down:Connect(function()
		playClick()
		local t = tostring(input.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
		if t == "" then
			return
		end
		table.insert(opts, t)
		input.Text = ""
		chosen = {}
		rebuild()
		refreshSummary()
	end)

	summary.MouseButton1Down:Connect(function()
		playClick()
		expanded = not expanded
		box.Visible = expanded
		box.Size = UDim2.new(1, -8, 0, expanded and 210 or 0)
		refreshSummary()
	end)
	return {
		GetSelected = function()
			local idxs = {}
			for i in pairs(chosen) do
				table.insert(idxs, i)
			end
			table.sort(idxs)
			local sel = {}
			for _, i in ipairs(idxs) do
				table.insert(sel, opts[i])
			end
			return sel
		end,
		SetAll = setAll,
	}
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
panelSlider(uiPage, 6, "动画速度", 30)
panelCycler(uiPage, 7, "通知位置", { "右上", "左上", "右下", "左下" })
panelSlider(uiPage, 8, "字体大小", 14)
panelSlider(uiPage, 9, "界面缩放", 100)

-- ── 特效子页：CRT 效果开关（真实生效：实时开关扫描线/噪点/暗角/REC/时钟/跳帧） ──
do
local fxPage = panelPages[3]
panelToggle(fxPage, 1, "背景模糊", true, function(on)
	Window:Notify({ Title = "CRT", Content = "背景模糊（演示）", Duration = 1.5 })
end)
panelToggle(fxPage, 2, "扫描线", Theme.Effects.Scanlines, function(on)
	setEffectAll("Scanlines", on)
end)
panelToggle(fxPage, 3, "噪点雪花", Theme.Effects.Noise, function(on)
	setEffectAll("Noise", on)
end)
panelToggle(fxPage, 4, "暗角", Theme.Effects.Vignette, function(on)
	setEffectAll("Vignette", on)
end)
panelToggle(fxPage, 5, "REC 闪烁", Theme.Effects.RecBlink, function(on)
	setEffectAll("RecBlink", on)
end)
panelToggle(fxPage, 6, "时钟", Theme.Effects.Clock, function(on)
	setEffectAll("Clock", on)
end)
panelToggle(fxPage, 7, "跳帧撕裂", Theme.Effects.Glitch, function(on)
	setEffectAll("Glitch", on)
end)

-- ── 主题子页：灰阶色板网格（色条卡片，点击真实切换） ──
local themePage = panelPages[4]
local gridHost = make("Frame", {
	Size = UDim2.new(1, -8, 0, 210),
	BackgroundColor3 = Theme.Card,
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	LayoutOrder = 1,
	Parent = themePage,
})
round(gridHost, 8)
glowStroke(gridHost, 1, 0.7)
make("TextLabel", {
	Position = UDim2.new(0, 12, 0, 8),
	Size = UDim2.new(1, -24, 0, 16),
	BackgroundTransparency = 1,
	Text = "主题色",
	TextSize = 13,
	Font = Theme.FontBold,
	TextColor3 = Theme.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = gridHost,
})
local swatchGrid = make("Frame", {
	Position = UDim2.new(0, 12, 0, 30),
	Size = UDim2.new(1, -24, 1, -40),
	BackgroundTransparency = 1,
	Parent = gridHost,
})
make("UIGridLayout", {
	CellSize = UDim2.fromOffset(64, 52),
	CellPadding = UDim2.fromOffset(8, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Left,
	Parent = swatchGrid,
})
local swatchNames = { "White", "Ghost", "Platinum", "Silver", "Tin", "Ash", "Gray", "Slate", "Iron", "Dim", "Smoke", "Charcoal" }
for si, swName in ipairs(swatchNames) do
	local card = make("TextButton", {
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = si,
		Parent = swatchGrid,
	})
	round(card, 6)
	local strip = make("Frame", {
		Position = UDim2.new(0, 6, 0, 6),
		Size = UDim2.new(1, -12, 0, 18),
		BackgroundColor3 = ACCENTS[swName],
		BorderSizePixel = 0,
		Parent = card,
	})
	round(strip, 4)
	make("TextLabel", {
		Position = UDim2.new(0, 6, 0, 28),
		Size = UDim2.new(1, -12, 0, 14),
		BackgroundTransparency = 1,
		Text = swName:gsub("Septus", ""),
		TextSize = 10,
		Font = Theme.Font,
		TextColor3 = Theme.SubText,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})
	card.MouseEnter:Connect(function()
		spring(card, { BackgroundTransparency = 0 })
	end)
	card.MouseLeave:Connect(function()
		spring(card, { BackgroundTransparency = 0.1 })
	end)
	card.MouseButton1Down:Connect(function()
		playClick()
		setAccent(swName)
		Window:Notify({ Title = "主题色", Content = "已切换: " .. swName, Duration = 1.5 })
	end)
end
end

-- ── 多选：50 个默认选项，可自行添加／删除后多选 ──
local defaultOptions = {}
for i = 1, 50 do
	table.insert(defaultOptions, "选项" .. string.format("%02d", i))
end
panelMultiSelect(uiPage, 11, "多选", defaultOptions, function(sel)
	Window:Notify({ Title = "多选", Content = "已选 " .. #sel .. " 项", Duration = 1.5 })
end)

panelMoveTo(2)
task.defer(panelMoveTo, 2)

Window:SelectTab(1)

ATLib.DrawPixelText = drawPixelText
ATLib.MultiSelect = panelMultiSelect

-- ── 扩展色阶：一排色块，点击真实切换 ──
do
	local themeRow2 = panelRow(uiPage, 18, "更多色阶")
	local extraNames = {}
	for n in pairs(ACCENTS) do
		if n ~= "Green" and n ~= "Amber" and n ~= "Cyan" and n ~= "Red" then
			table.insert(extraNames, n)
		end
	end
	table.sort(extraNames)
	for si, swName in ipairs(extraNames) do
		local sw = make("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8 - (si - 1) * 24, 0.5, 0),
			Size = UDim2.fromOffset(20, 20),
			BackgroundColor3 = ACCENTS[swName],
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			Parent = themeRow2,
		})
		round(sw, 4)
		make("UIStroke", { Color = Theme.Line, Thickness = 1, Transparency = 0.3, Parent = sw })
		sw.MouseButton1Down:Connect(function()
			playClick()
			setAccent(swName)
			Window:Notify({ Title = "主题色", Content = "已切换: " .. swName, Duration = 1.5 })
		end)
	end
end

return ATLib
