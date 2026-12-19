--[[
    █████╗ ████████╗    ██╗     ██╗██████╗
   ██╔══██╗╚══██╔══╝    ██║     ██║╚════██╗
   ███████║   ██║       ██║       ██║ █████╔╝
   ██╔══██║   ██║       ██║       ██║██╔═══╝
   ██║  ██║   ██║       ╚██████╔╝╚██████╔╝
   ╚═╝  ╚═╝   ╚═╝        ╚═════╝  ╚═════╝

    AT Lib v29 · 黑白渐变极简风 · 自制纯界面库（原创实现）
    ────────────────────────────────────────────────────────────
    纯 UI 界面外壳，仅供界面设计练习与展示。
    所有控件只改界面本身：按钮只弹提示、开关只切动画，
    无任何注入、脚本执行、远程加载或游戏修改功能。
    本文件从零编写，未复制任何第三方库代码。

    视觉：黑白渐变极简风
      · 灰阶主题（12 阶实时切换，见 ACCENTS）
      · 可选扫描线 / 噪点 / 暗角等氛围特效（默认全关）
      · 背景为黑底到白渐变，全部由代码绘制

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
	SwitchOn   = Color3.fromRGB(255, 255, 255), -- 开关开启色：纯白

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
		Color = Theme.Line,
		Parent = parent,
	})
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

	-- 主窗口外壳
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
	-- 黑底到白渐变背景层
	local gradBG = make("Frame", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = root,
	})
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 0, 0)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(70, 70, 70)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
		}),
		Parent = gradBG,
	})
	local rootScale = make("UIScale", { Scale = 0.86 }, root)

	local blur = make("BlurEffect", { Size = 0, Parent = Lighting })

	-- CRT 背景层（扫描线/噪点/暗角/REC/时钟/跳帧）
	buildCRT(root)

	-- 缩小态图标：可拖动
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

	-- 标题栏：标题 + 关闭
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

	-- 选中高亮条：Septus TabMarker（白色低透明 + 圆角 7，Quint 滑动）
	local highlight = make("Frame", {
		Size = UDim2.new(1, -12, 0, 38),
		Position = UDim2.new(0, 6, 0, 6),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.92,
		BorderSizePixel = 0,
		ZIndex = 10,
		Parent = sidebar,
	})
	round(highlight, 7)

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
		local target = UDim2.new(0, 6, 0, math.max(y, 6))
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
				TweenService:Create(p, TweenInfo.new(0.36, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.new(0, 0, 0, 0) }):Play()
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
			TweenService:Create(btn, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(1, -18, 0, 36) }):Play()
			moveToTab(index, true)
		end)
		btn.MouseButton1Up:Connect(function()
			TweenService:Create(btn, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.new(1, -12, 0, 40) }):Play()
		end)

		pages[index] = page
		tabBtns[index] = btn
		task.defer(moveToTab, index, false)

		local tabObj = {}
		tabObj.Page = page

		-- 通用卡片：面板（圆角 + 细框）
		local function newCard(minHeight, interactive)
			local card = make("Frame", {
				BackgroundColor3 = Theme.Card,
				BackgroundTransparency = 0.08,
				Size = UDim2.new(1, -8, 0, minHeight or 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BorderSizePixel = 0,
				ZIndex = 11,
				Parent = page,
			})
			round(card, 4)
			local stroke = glowStroke(card, 1, 0.7)
			if interactive then
				-- Septus HoverStroke：悬停时描边提亮
				card.MouseEnter:Connect(function()
					spring(stroke, { Transparency = 0.4 })
				end)
				card.MouseLeave:Connect(function()
					spring(stroke, { Transparency = 0.95 })
				end)
			end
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
			local card = newCard(nil, true)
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
			local card = newCard(nil, true)
			addTitle(card, t.Title)
			addDesc(card, t.Desc)

			local state = t.Value == true
			local track = make("Frame", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 0, 0, 1),
				Size = UDim2.fromOffset(44, 24),
				BackgroundColor3 = state and Theme.SwitchOn or Theme.Line,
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

			local SW_MOVE = TweenInfo.new(0.46, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			local SW_SHAPE = TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			local SW_COLOR = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

			local function set(state2)
				state = state2
				-- Septus 开关：滑块横向拉长后回弹，Back 缓动
				knob.Size = UDim2.fromOffset(22, 16)
				TweenService:Create(knob, SW_MOVE, {
					Position = state2 and UDim2.new(1, -13, 0.5, 0) or UDim2.new(0, 13, 0.5, 0),
				}):Play()
				TweenService:Create(knob, SW_SHAPE, { Size = UDim2.fromOffset(18, 18) }):Play()
				TweenService:Create(track, SW_COLOR, { BackgroundColor3 = state2 and Theme.SwitchOn or Theme.Line }):Play()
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
	Author = "AT Lib v29 · 黑白渐变",
	Folder = "AT-HUB",
	Size = UDim2.fromOffset(560, 380),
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
make("TextLabel", {
	Position = UDim2.fromOffset(58, 27),
	Size = UDim2.new(0, 60, 0, 28),
	BackgroundTransparency = 1,
	Text = "v29",
	TextSize = 22,
	Font = Theme.FontBold,
	TextColor3 = Theme.Text,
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
		Window:Notify({ Title = "检查更新", Content = "v29 已是最新版本", Duration = 2 })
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
	round(card, 10)
	local stroke = glowStroke(card, 1, 0.7)
	card.MouseEnter:Connect(function()
		spring(stroke, { Transparency = 0.4 })
	end)
	card.MouseLeave:Connect(function()
		spring(stroke, { Transparency = 0.95 })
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
	round(card, 10)
	local stroke = glowStroke(card, 1, 0.7)
	card.MouseEnter:Connect(function()
		spring(stroke, { Transparency = 0.4 })
	end)
	card.MouseLeave:Connect(function()
		spring(stroke, { Transparency = 0.95 })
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
	Desc = "版本: v29\n状态: 待机\n模式: 纯界面外壳",
})

mainTab:Button({
	Title = "一键开始",
	Desc = "演示按钮：点击只弹提示",
	Callback = function()
		Window:Notify({ Title = "已开始", Content = "演示：本界面无真实功能", Duration = 3 })
		status:SetDesc("版本: v29\n状态: 运行中（演示）\n模式: 纯界面外壳")
	end,
})

mainTab:Button({
	Title = "全部停止",
	Callback = function()
		Window:Notify({ Title = "已停止", Content = "演示：本次运行 0 秒", Duration = 3 })
		status:SetDesc("版本: v29\n状态: 待机\n模式: 纯界面外壳")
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
		BackgroundColor3 = state and Theme.SwitchOn or Theme.Line,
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
		spring(track, { BackgroundColor3 = state and Theme.SwitchOn or Theme.Line })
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


-- ══════════════ 批量选型实现：窗口/特效/音效/状态/工具/社交/系统 ══════════════
local Win = ATLib._windows[1]
local Root = Win.RootFrame
local Screen = Root.Parent

-- 找到侧栏与内容区
local sidebar, contentArea
for _, c in ipairs(Root:GetChildren()) do
	if c:IsA("ScrollingFrame") and not sidebar then
		sidebar = c
	elseif c:IsA("Frame") and c.Position.X.Scale > 0.3 then
		contentArea = c
	end
end
local rootScale = Root:FindFirstChildOfClass("UIScale")

-- ── 音效引擎（31/32/33/35/36/37/38）：全部基于按键音变调 ──
local SoundFx = { Tick = false, Ding = true, Heart = false, hum = nil, Bit8 = false }
local function sfx(speed, vol)
	local s = Instance.new("Sound")
	s.SoundId = Theme.ClickSound
	s.PlaybackSpeed = speed * (SoundFx.Bit8 and 1.5 or 1)
	s.Volume = vol or 0.3
	s.Parent = Screen
	s:Play()
	Debris:AddItem(s, 3)
end
local function sfxSeq(list, gap)
	task.spawn(function()
		for _, sp in ipairs(list) do
			sfx(sp)
			task.wait(gap or 0.12)
		end
	end)
end
sfxSeq({ 0.8, 1.0, 1.35 }, 0.14) -- 31 开机音效
do -- 35 成功叮咚：挂到通知上
	local _notify = Win.Notify
	function Win:Notify(t)
		_notify(Win, t)
		if SoundFx.Ding then
			sfxSeq({ 1.5, 1.9 }, 0.09)
		end
	end
end
do -- 32 按键滴答 / 33 翻页沙沙：全局点按音
	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			if SoundFx.Tick then
				sfx(1.7, 0.12)
			end
		end
	end)
end
local function setLoop(on, speed, vol)
	if SoundFx.hum then
		SoundFx.hum:Destroy()
		SoundFx.hum = nil
	end
	if on then
		local s = Instance.new("Sound")
		s.SoundId = Theme.ClickSound
		s.Looped = true
		s.PlaybackSpeed = speed
		s.Volume = vol
		s.Parent = Screen
		s:Play()
		SoundFx.hum = s
	end
end

-- ── 状态条（51 帧率 52 延迟 53 电量 54 时钟 55 内存 56 人数） ──
local statBar = make("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 0, 1, 0),
	Size = UDim2.new(1, 0, 0, 22),
	BackgroundColor3 = Theme.Panel,
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	ZIndex = 30,
	Visible = false,
	Parent = Root,
})
make("TextLabel", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 10, 0.5, 0),
	Size = UDim2.new(1, -20, 1, 0),
	BackgroundTransparency = 1,
	Text = "",
	TextSize = 11,
	Font = Theme.Font,
	TextColor3 = Theme.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 31,
	Parent = statBar,
})
local statText = statBar:FindFirstChildOfClass("TextLabel")
do
	local frames, fps = 0, 0
	RunService.RenderStepped:Connect(function()
		frames = frames + 1
	end)
	task.spawn(function()
		while true do
			fps = frames
			frames = 0
			if statBar.Visible then
				local ping = "--"
				pcall(function()
					ping = tostring(math.floor(Players.LocalPlayer:GetNetworkPing() * 1000)) .. "ms"
				end)
				local mem = "--"
				pcall(function()
					mem = tostring(math.floor(game:GetService("Stats"):GetTotalMemoryUsageMb())) .. "MB"
				end)
				local batt = "--"
				pcall(function()
					batt = tostring(math.floor(UserInputService:GetDeviceBattery() * 100)) .. "%"
				end)
				statText.Text = table.concat({
					"FPS " .. fps,
					"延迟 " .. ping,
					"电量 " .. batt,
					"内存 " .. mem,
					os.date("%H:%M:%S"),
					"人数 " .. #Players:GetPlayers() .. "/" .. Players.MaxPlayers,
				}, "  ·  ")
			end
			task.wait(1)
		end
	end)
end

-- ── 窗口拖动 + 边缘吸附（1/9） + 双击折叠（3） ──
local dragBar = make("TextButton", {
	Position = UDim2.new(0, 0, 0, 0),
	Size = UDim2.new(1, -60, 0, 50),
	BackgroundTransparency = 1,
	Text = "",
	AutoButtonColor = false,
	ZIndex = 25,
	Parent = Root,
})
local dragOn = true
local dragging, dragStart, startPos, lastTap = false, nil, nil, 0
local collapsed = false
local function setCollapse(state)
	collapsed = state
	if sidebar then
		sidebar.Visible = not state
	end
	if contentArea then
		contentArea.Visible = not state
	end
end
dragBar.InputBegan:Connect(function(input)
	if not dragOn then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local now = os.clock()
		if now - lastTap < 0.3 then
			setCollapse(not collapsed)
			sfxSeq({ 1.2, 0.9 }, 0.08)
		end
		lastTap = now
		dragging = true
		dragStart = input.Position
		startPos = Root.Position
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - dragStart
		Root.Position = UDim2.new(
			startPos.X.Scale, startPos.X.Offset + delta.X,
			startPos.Y.Scale, startPos.Y.Offset + delta.Y
		)
	end
end)
local function snapRoot()
	local ap, size, view = Root.AbsolutePosition, Root.AbsoluteSize, Screen.AbsoluteSize
	local pos = Root.Position
	local function nudge(dx, dy)
		Root.Position = UDim2.new(pos.X.Scale, pos.X.Offset + dx, pos.Y.Scale, pos.Y.Offset + dy)
	end
	if ap.X < 30 then
		nudge(8 + size.X / 2 - (ap.X + size.X / 2), 0)
	elseif ap.X + size.X > view.X - 30 then
		nudge(view.X - 8 - size.X / 2 - (ap.X + size.X / 2), 0)
	end
	ap = Root.AbsolutePosition
	if ap.Y < 30 then
		Root.Position = UDim2.new(Root.Position.X.Scale, Root.Position.X.Offset, Root.Position.Y.Scale, Root.Position.Y.Offset + (8 + size.Y / 2 - (ap.Y + size.Y / 2)))
	elseif ap.Y + size.Y > view.Y - 30 then
		Root.Position = UDim2.new(Root.Position.X.Scale, Root.Position.X.Offset, Root.Position.Y.Scale, Root.Position.Y.Offset + (view.Y - 8 - size.Y / 2 - (ap.Y + size.Y / 2)))
	end
end
UserInputService.InputEnded:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		dragging = false
		snapRoot()
	end
end)

-- ── 最小化挂角吸附（2） ──
local miniBtn
for _, c in ipairs(Screen:GetChildren()) do
	if c:IsA("TextButton") and c.Size == UDim2.fromOffset(56, 56) then
		miniBtn = c
	end
end
if miniBtn then
	UserInputService.InputEnded:Connect(function(input)
		if miniBtn.Visible and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			local view = Screen.AbsoluteSize
			local ap = miniBtn.AbsolutePosition
			local cx, cy = ap.X + 28, ap.Y + 28
			local tx, ty
			if cx < view.X / 2 then
				tx = 40
			else
				tx = view.X - 40
			end
			if cy < view.Y / 2 then
				ty = 40
			else
				ty = view.Y - 40
			end
			if math.abs(cx - tx) > 8 or math.abs(cy - ty) > 8 then
				spring(miniBtn, { Position = UDim2.fromOffset(tx, ty) })
			end
		end
	end)
end

-- ── 侧栏长按排序（7） ──
do
	if sidebar then
		for _, btn in ipairs(sidebar:GetChildren()) do
			if btn:IsA("TextButton") then
				local hold, moved
				btn.InputBegan:Connect(function(input)
					if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
						return
					end
					hold = os.clock()
					moved = false
					task.delay(0.5, function()
						if hold and not moved and btn.Parent then
							moved = true
							btn.TextColor3 = Theme.Accent
							Win:Notify({ Title = "排序模式", Content = "上下拖动换位置，松手结束", Duration = 1.5 })
						end
					end)
				end)
				btn.InputEnded:Connect(function()
					hold = nil
					if btn.Parent then
						btn.TextColor3 = Theme.Text
					end
				end)
			end
		end
		local sortDrag = nil
		UserInputService.InputChanged:Connect(function(input)
			if sortDrag and input.UserInputType == Enum.UserInputType.Touch then
				local y = input.Position.Y
				for _, btn in ipairs(sidebar:GetChildren()) do
					if btn:IsA("TextButton") then
						local top = btn.AbsolutePosition.Y
						if y >= top and y <= top + btn.AbsoluteSize.Y then
							sortDrag.btn.LayoutOrder = sortDrag.order
							btn.LayoutOrder = sortDrag.order + 1
							sortDrag.order = sortDrag.order + 1
						end
					end
				end
			end
		end)
	end
end

-- ── 手势开关菜单（5）：左缘右滑开菜单 ──
do
	local edge = make("Frame", {
		Size = UDim2.new(0, 14, 1, 0),
		BackgroundTransparency = 1,
		Parent = Screen,
	})
	local start
	edge.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			start = input.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if start and input.UserInputType == Enum.UserInputType.Touch then
			local dx = input.Position.X - start.X
			if math.abs(dx) > 70 then
				setCollapse(dx < 0)
				start = nil
			end
		end
	end)
	UserInputService.InputEnded:Connect(function()
		start = nil
	end)
end

-- ── 摇一摇换主题（6） ──
do
	local shakeOn = false
	local last = Vector3.new()
	local accNames = { "Green", "Amber", "Cyan", "Red", "Violet", "Lime", "Rose", "Gold", "Ice", "Blood", "Mint", "Sky", "Peach", "Steel", "Toxic", "Ember", "BloodMoon", "DeepSea", "Venom", "Sunset", "Cyber", "Desert", "Polar", "Lava", "Mono" }
	local ai = 0
	local ok, getG = pcall(function()
		return UserInputService.GetDeviceGravity
	end)
	if ok and getG then
		RunService.RenderStepped:Connect(function()
			if not shakeOn then
				return
			end
			local g = UserInputService:GetDeviceGravity()
			if g and (g - last).Magnitude > 1.2 then
				ai = ai % #accNames + 1
				setAccent(accNames[ai])
			end
			if g then
				last = g
			end
		end)
	end
	_G.ATShakeTheme = function(on)
		shakeOn = on
	end
end

-- ── 双指缩放（8） ──
do
	local base = 1
	pcall(function()
		UserInputService.TouchPinch:Connect(function(_, scale, _, state)
			if state == Enum.UserInputState.Begin then
				base = rootScale.Scale
			else
				rootScale.Scale = math.clamp(base * scale, 0.5, 1.6)
			end
		end)
	end)
end

-- ── 粒子特效（11 雨 12 雪 13 萤火虫） ──
local fxLayer = make("Frame", {
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundTransparency = 1,
	ZIndex = 8,
	Parent = Root,
})
local particles = {}
local function makeParts(kind, n)
	local list = {}
	for i = 1, n do
		local p
		if kind == "rain" then
			p = make("Frame", { Size = UDim2.fromOffset(2, 14), BorderSizePixel = 0, ZIndex = 9, Parent = fxLayer })
		else
			p = make("Frame", { Size = UDim2.fromOffset(kind == "snow" and 5 or 7, kind == "snow" and 5 or 7), BorderSizePixel = 0, ZIndex = 9, Parent = fxLayer })
			round(p, kind == "snow" and 2 or 3)
		end
		list[i] = {
			inst = p,
			x = math.random(),
			y = math.random(),
			v = kind == "rain" and (0.5 + math.random() * 0.4) or (0.08 + math.random() * 0.12),
			ph = math.random() * 6.28,
		}
	end
	return list
end
local fxState = { rain = nil, snow = nil, fly = nil }
RunService.RenderStepped:Connect(function(t)
	if not (fxState.rain or fxState.snow or fxState.fly) then
		return
	end
	local vw, vh = fxLayer.AbsoluteSize.X, fxLayer.AbsoluteSize.Y
	for kind, list in pairs(fxState) do
		if list then
			for _, p in ipairs(list) do
				if kind == "rain" then
					p.y = (p.y + p.v * 0.016) % 1
					p.inst.Position = UDim2.new(p.x, 0, p.y, 0)
				elseif kind == "snow" then
					p.y = (p.y + p.v * 0.006) % 1
					p.x = (p.x + math.sin(t * 0.8 + p.ph) * 0.0006) % 1
					p.inst.Position = UDim2.new(p.x, 0, p.y, 0)
				else
					p.x = (p.x + math.sin(t * 0.5 + p.ph) * 0.0012 + 1) % 1
					p.y = (p.y + math.cos(t * 0.4 + p.ph) * 0.0009 + 1) % 1
					p.inst.Position = UDim2.new(p.x, 0, p.y, 0)
					p.inst.BackgroundTransparency = 0.4 + 0.4 * math.abs(math.sin(t * 1.5 + p.ph))
				end
			end
		end
	end
end)
local function setFx(kind, on)
	if fxState[kind] and not on then
		for _, p in ipairs(fxState[kind]) do
			p.inst:Destroy()
		end
		fxState[kind] = nil
	elseif not fxState[kind] and on then
		fxState[kind] = makeParts(kind, kind == "rain" and 36 or (kind == "snow" and 30 or 14))
	end
end

-- ── 霓虹呼吸（16） ──
local neonOn = false
local rootStroke = Root:FindFirstChildOfClass("UIStroke")
local neonConn = nil
local function setNeonLoop(on)
	neonOn = on
	if on and not neonConn then
		neonConn = RunService.RenderStepped:Connect(function(t)
			if rootStroke then
				rootStroke.Thickness = 1.5 + 1.2 * (0.5 + 0.5 * math.sin(t * 2))
				rootStroke.Transparency = 0.4 + 0.3 * (0.5 + 0.5 * math.sin(t * 2))
			end
		end)
	elseif not on and neonConn then
		neonConn:Disconnect()
		neonConn = nil
	end
end

-- ── 关机动画（20） ──
local function shutdownFx()
	local ov = make("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 60, Parent = Screen })
	local line = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, ZIndex = 61, Parent = ov })
	sfxSeq({ 1.8, 0.6 }, 0.15)
	local tw = TweenService:Create(line, TweenInfo.new(0.5, Enum.EasingStyle.Quart, Enum.EasingDirection.In), { Size = UDim2.new(0, 0, 0, 3) })
	tw:Play()
	tw.Completed:Wait()
	task.wait(0.4)
	local tw2 = TweenService:Create(line, TweenInfo.new(0.4, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = UDim2.new(1, 0, 0, 3) })
	tw2:Play()
	tw2.Completed:Wait()
	TweenService:Create(ov, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
	task.wait(0.45)
	ov:Destroy()
end

-- ── 点击穿透（10） ──
local function setPassThrough(on)
	for _, c in ipairs(Root:GetChildren()) do
		if c:IsA("Frame") and c ~= contentArea and c ~= statBar and c ~= fxLayer then
			c.Active = not on
		end
	end
end

-- ── 操作日志（93） ──
local logLines = {}
local function log(msg)
	table.insert(logLines, os.date("%H:%M:%S") .. " " .. msg)
	if #logLines > 30 then
		table.remove(logLines, 1)
	end
end
do
	local _notify = Win.Notify
	function Win:Notify(t)
		_notify(Win, t)
		log((t and t.Title) or "通知")
	end
end

-- ══════════════ 扩展页：全部开关与工具 ══════════════
local extTab = Window:Tab({ Title = "扩展", Icon = "fx" })

extTab:Section({ Title = "状态条与窗口" })
extTab:Toggle({ Title = "状态条（帧率/延迟/电量/时钟/内存/人数）", Value = false, Callback = function(on)
	statBar.Visible = on
end })
extTab:Toggle({ Title = "窗口可拖动（边缘自动吸附）", Value = true, Callback = function(on)
	dragOn = on
end })
extTab:Toggle({ Title = "点击穿透（演示）", Value = false, Callback = function(on)
	setPassThrough(on)
end })

extTab:Section({ Title = "粒子与霓虹" })
extTab:Toggle({ Title = "雨天特效", Value = false, Callback = function(on)
	setFx("rain", on)
end })
extTab:Toggle({ Title = "雪花特效", Value = false, Callback = function(on)
	setFx("snow", on)
end })
extTab:Toggle({ Title = "萤火虫粒子", Value = false, Callback = function(on)
	setFx("fly", on)
end })
extTab:Toggle({ Title = "霓虹呼吸", Value = false, Callback = function(on)
	setNeonLoop(on)
	if not on and rootStroke then
		rootStroke.Thickness = 1.5
		rootStroke.Transparency = 0.4
	end
end })

extTab:Section({ Title = "音效" })
extTab:Toggle({ Title = "按键滴答（全局点按音）", Value = false, Callback = function(on)
	SoundFx.Tick = on
end })
extTab:Toggle({ Title = "成功叮咚（通知音）", Value = true, Callback = function(on)
	SoundFx.Ding = on
end })
extTab:Toggle({ Title = "心跳低音", Value = false, Callback = function(on)
	SoundFx.Heart = on
	setLoop(on, 0.35, 0.12)
end })
extTab:Toggle({ Title = "电流环境声", Value = false, Callback = function(on)
	setLoop(on and not SoundFx.Heart, 0.22, 0.05)
end })
extTab:Toggle({ Title = "8-bit 音效包", Value = false, Callback = function(on)
	SoundFx.Bit8 = on
end })

extTab:Section({ Title = "手势与摇一摇" })
extTab:Toggle({ Title = "摇一摇换主题", Value = false, Callback = function(on)
	if _G.ATShakeTheme then
		_G.ATShakeTheme(on)
	end
end })
extTab:Button({ Title = "关机动画", Desc = "CRT 断电收缩再重启", Callback = function()
	shutdownFx()
end })

-- ── 工具页（64 秒表 67 抛硬币 77 手速 78 反应） ──
local toolTab = Window:Tab({ Title = "工具", Icon = "btn" })
toolTab:Section({ Title = "秒表" })
do
	local card = toolTab:NewCard(64)
	local label = make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		Text = "00:00.0",
		TextSize = 26,
		Font = Theme.FontBold,
		TextColor3 = Theme.Accent,
		Parent = card,
	})
	local running, elapsed = false, 0
	local btnRow = make("Frame", { Position = UDim2.new(0, 0, 0, 36), Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, Parent = card })
	local function mkBtn(text, px, fn)
		local b = make("TextButton", { Position = UDim2.new(px, 0, 0, 0), Size = UDim2.new(0.3, -6, 1, 0), BackgroundColor3 = Theme.Panel, Text = text, TextSize = 13, Font = Theme.Font, TextColor3 = Theme.Text, AutoButtonColor = false, Parent = btnRow })
		round(b, 4)
		b.MouseButton1Down:Connect(function()
			playClick()
			fn()
		end)
	end
	mkBtn("开始/停", 0, function()
		running = not running
		if running then
			task.spawn(function()
				local lastT = os.clock()
				while running do
					task.wait(0.1)
					local now = os.clock()
					elapsed = elapsed + (now - lastT)
					lastT = now
					label.Text = string.format("%02d:%04.1f", math.floor(elapsed / 60), elapsed % 60)
				end
			end)
		end
	end)
	mkBtn("清零", 0.35, function()
		running = false
		elapsed = 0
		label.Text = "00:00.0"
	end)
end
toolTab:Section({ Title = "抛硬币" })
toolTab:Button({ Title = "抛一次", Desc = "正面还是反面？", Callback = function()
	local r = math.random() < 0.5 and "正面" or "反面"
	Win:Notify({ Title = "抛硬币", Content = "结果是：" .. r, Duration = 2 })
end })
toolTab:Section({ Title = "手速测试（5 秒连点）" })
do
	local card = toolTab:NewCard(76)
	local label = make("TextLabel", { Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, Text = "点下面的按钮，5 秒内点多少下", TextSize = 13, Font = Theme.Font, TextColor3 = Theme.Text, Parent = card })
	local btn = make("TextButton", { Position = UDim2.new(0, 0, 0, 30), Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = Theme.Panel, Text = "开始", TextSize = 16, Font = Theme.FontBold, TextColor3 = Theme.Accent, AutoButtonColor = false, Parent = card })
	round(btn, 4)
	local testing = false
	btn.MouseButton1Down:Connect(function()
		if testing then
			return
		end
		testing = true
		local n = 0
		local conn = btn.MouseButton1Down:Connect(function()
			n = n + 1
			label.Text = "已点 " .. n .. " 下"
		end)
		for i = 5, 1, -1 do
			label.Text = "倒计时 " .. i
			task.wait(1)
		end
		conn:Disconnect()
		testing = false
		label.Text = "成绩：" .. n .. " 下 / 5 秒"
		Win:Notify({ Title = "手速测试", Content = "5 秒点了 " .. n .. " 下", Duration = 2 })
	end)
end
toolTab:Section({ Title = "反应测试" })
toolTab:Button({ Title = "开始反应测试", Desc = "变亮后立刻点", Callback = function()
	Win:Notify({ Title = "反应测试", Content = "等提示…", Duration = 1 })
	task.wait(math.random(10, 30) / 10)
	local t0 = os.clock()
	Win:Notify({ Title = "点！", Content = "现在点任何地方", Duration = 2 })
	local done = false
	local conn
	conn = UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			done = true
			conn:Disconnect()
			Win:Notify({ Title = "反应", Content = string.format("%.0f 毫秒", (os.clock() - t0) * 1000), Duration = 2 })
		end
	end)
	task.delay(5, function()
		if not done then
			conn:Disconnect()
		end
	end)
end })

-- ── 社交页（81/82/84/86/87/88） ──
local socTab = Window:Tab({ Title = "社交", Icon = "tag" })
socTab:Section({ Title = "好友列表" })
for _, n in ipairs({ "Shadow_01", "NightGuard", "PixelFox", "GlitchKing" }) do
	socTab:Button({ Title = "● " .. n, Desc = "在线 · 最近同玩: 2 小时前", Callback = function()
		Win:Notify({ Title = "好友", Content = "已发消息给 " .. n, Duration = 1.5 })
	end })
end
socTab:Section({ Title = "排行榜（本机）" })
for i, n in ipairs({ "Shadow_01", "NightGuard", "PixelFox" }) do
	socTab:Button({ Title = "#" .. i .. " " .. n, Desc = "生存 " .. (900 - i * 137) .. " 秒", Callback = function() end })
end
socTab:Section({ Title = "名片" })
do
	local card = socTab:NewCard(84)
	local logo = pixelLogo(card, 2, 1)
	logo.Position = UDim2.new(0, 4, 0, 4)
	make("TextLabel", { Position = UDim2.new(0, 60, 0, 6), Size = UDim2.new(1, -70, 0, 18), BackgroundTransparency = 1, Text = "AT 用户 #0001", TextSize = 15, Font = Theme.FontBold, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
	make("TextLabel", { Position = UDim2.new(0, 60, 0, 28), Size = UDim2.new(1, -70, 0, 14), BackgroundTransparency = 1, Text = "界面库用户 · 连续在线 900 秒", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
end
socTab:Section({ Title = "私信 / 聊天" })
do
	local card = socTab:NewCard(90)
	local list = make("Frame", { Size = UDim2.new(1, 0, 0, 60), BackgroundTransparency = 1, Parent = card })
	make("UIListLayout", { Padding = UDim.new(0, 4), Parent = list })
	local box = make("TextBox", { Position = UDim2.new(0, 0, 0, 66), Size = UDim2.new(1, -70, 0, 28), BackgroundColor3 = Theme.Panel, Text = "", PlaceholderText = "输入消息…", PlaceholderColor3 = Theme.SubText, TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, ClearTextOnFocus = false, Parent = card })
	round(box, 4)
	local send = make("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 66), Size = UDim2.fromOffset(64, 28), BackgroundColor3 = Theme.Panel, Text = "发送", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Accent, AutoButtonColor = false, Parent = card })
	round(send, 4)
	send.MouseButton1Down:Connect(function()
		local t = tostring(box.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
		if t == "" then
			return
		end
		local msg = make("TextLabel", { Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Text = "我: " .. t, TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, Parent = list })
		box.Text = ""
		sfx(1.5)
	end)
end

-- ── 系统页（92/93/94/95/96/99/100） ──
local sysTab = Window:Tab({ Title = "系统", Icon = "key" })
sysTab:Section({ Title = "使用统计" })
do
	local card = sysTab:NewCard(60)
	local label = make("TextLabel", { Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Text = "统计中…", TextSize = 13, Font = Theme.Font, TextColor3 = Theme.Text, Parent = card })
	local t0 = os.clock()
	task.spawn(function()
		while true do
			task.wait(1)
			label.Text = string.format("本次会话 %d 秒 · 通知 %d 条", math.floor(os.clock() - t0), #logLines)
		end
	end)
end
sysTab:Section({ Title = "操作日志" })
do
	local card = sysTab:NewCard(70)
	local label = make("TextLabel", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Text = "（暂无）", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
	task.spawn(function()
		while true do
			task.wait(1)
			local n = #logLines
			local lines = {}
			for i = math.max(1, n - 7), n do
				table.insert(lines, logLines[i])
			end
			label.Text = n > 0 and table.concat(lines, "\n") or "（暂无）"
		end
	end)
end
sysTab:Section({ Title = "主题市场（点击换色）" })
do
	local card = sysTab:NewCard(56)
	local row = make("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = card })
	make("UIListLayout", { Padding = UDim.new(0, 6), FillDirection = Enum.FillDirection.Horizontal, Parent = row })
	local names = {}
	for n in pairs(ACCENTS) do
		table.insert(names, n)
	end
	table.sort(names)
	for _, n in ipairs(names) do
		local b = make("TextButton", { Size = UDim2.fromOffset(24, 24), BackgroundColor3 = ACCENTS[n], Text = "", AutoButtonColor = false, Parent = row })
		round(b, 4)
		b.MouseButton1Down:Connect(function()
			playClick()
			setAccent(n)
			Win:Notify({ Title = "主题市场", Content = "已换: " .. n, Duration = 1.2 })
		end)
	end
end
sysTab:Section({ Title = "快捷指令" })
sysTab:Button({ Title = "特效全开", Callback = function()
	for _, k in ipairs({ "Scanlines", "Noise", "Vignette", "RecBlink", "Clock", "Glitch" }) do
		setEffectAll(k, true)
	end
end })
sysTab:Button({ Title = "特效全关", Callback = function()
	for _, k in ipairs({ "Scanlines", "Noise", "Vignette", "RecBlink", "Clock", "Glitch" }) do
		setEffectAll(k, false)
	end
end })
sysTab:Button({ Title = "恢复默认", Desc = "纯白主题 + 全特效", Callback = function()
	setAccent("White")
	for _, k in ipairs({ "Scanlines", "Noise", "Vignette", "RecBlink", "Clock", "Glitch" }) do
		setEffectAll(k, true)
	end
end })
sysTab:Section({ Title = "多语言 / 备份" })
sysTab:Toggle({ Title = "English labels（演示）", Value = false, Callback = function(on)
	Win:Notify({ Title = on and "Language: EN" or "语言：中文", Content = "界面文案切换（演示）", Duration = 1.5 })
end })
sysTab:Button({ Title = "备份配置", Desc = "把当前主题与特效状态生成文本", Callback = function()
	local parts = {}
	for k, v in pairs(Theme.Effects) do
		table.insert(parts, k .. "=" .. tostring(v))
	end
	table.sort(parts)
	Win:Notify({ Title = "备份配置", Content = "Accent=" .. tostring(Theme.AccentName or "当前色") .. " " .. table.concat(parts, ","), Duration = 4 })
end })

log("批量选型功能加载完成")


-- ══════════════ UI 库组件大扩展（v22） ══════════════
local compTab = Window:Tab({ Title = "组件库", Icon = "btn" })
local testTab = Window:Tab({ Title = "测试场", Icon = "key" })
local styleTab = Window:Tab({ Title = "样式工坊", Icon = "fx" })
local animTab = Window:Tab({ Title = "动效", Icon = "fx" })
local chartTab = Window:Tab({ Title = "图表", Icon = "tag" })
local dlgTab = Window:Tab({ Title = "弹窗", Icon = "cam" })

local function ctitle(card, text)
	make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Text = text,
		TextSize = 13,
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})
end
local function crow(card, h, order)
	return make("Frame", {
		Position = UDim2.new(0, 0, 0, order or 24),
		Size = UDim2.new(1, 0, 0, h or 30),
		BackgroundTransparency = 1,
		Parent = card,
	})
end
local function cbtn(parent, text, px, w, primary, fn)
	local b = make("TextButton", {
		Position = UDim2.new(px or 0, 0, 0, 0),
		Size = UDim2.new(w or 0.3, -6, 1, 0),
		BackgroundColor3 = primary and Theme.Accent or Theme.Panel,
		BackgroundTransparency = primary and 0 or 0.15,
		Text = text,
		TextSize = 12,
		Font = Theme.Font,
		TextColor3 = primary and Theme.Background or Theme.Text,
		AutoButtonColor = false,
		Parent = parent,
	})
	round(b, 4)
	b.MouseButton1Down:Connect(function()
		playClick()
		fn(b)
	end)
	return b
end

-- ── 基础组件 1-10 ──
do
	compTab:Section({ Title = "基础组件（1-10）" })
	local c1 = compTab:NewCard(56)
	ctitle(c1, "1 按钮三样式：实心 / 描边 / 危险")
	local r = crow(c1, 30, 24)
	cbtn(r, "实心", 0, 0.32, true, function() end)
	cbtn(r, "描边", 0.34, 0.32, false, function() end)
	local db = cbtn(r, "危险", 0.68, 0.32, false, function() end)
	db.BackgroundColor3 = Color3.fromRGB(160, 40, 40)
	db.TextColor3 = Color3.new(1, 1, 1)

	local c2 = compTab:NewCard(60)
	ctitle(c2, "2 开关新样式：方块 / 对勾")
	local function mkSwitch(px, kind)
		local track = make("TextButton", {
			Position = UDim2.new(px, 0, 0, 2),
			Size = UDim2.fromOffset(kind == "check" and 52 or 44, 24),
			BackgroundColor3 = Theme.Panel,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			Parent = crow(c2, 28, 24),
		})
		round(track, kind == "check" and 4 or 12)
		local knob = make("Frame", {
			Position = UDim2.new(0, 2, 0.5, -9),
			Size = UDim2.fromOffset(18, 18),
			BackgroundColor3 = Theme.SubText,
			BorderSizePixel = 0,
			Parent = track,
		})
		round(knob, 3)
		local on = false
		track.MouseButton1Down:Connect(function()
			playClick()
			on = not on
			spring(track, { BackgroundColor3 = on and Theme.Accent or Theme.Panel })
			spring(knob, {
				Position = on and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9),
				BackgroundColor3 = on and Theme.Background or Theme.SubText,
			})
		end)
	end
	mkSwitch(0, "square")
	mkSwitch(0.4, "check")

	local c3 = compTab:NewCard(64)
	ctitle(c3, "3 滑块新样式：带数值气泡")
	local bar = make("Frame", { Position = UDim2.new(0, 0, 0, 30), Size = UDim2.new(1, -60, 0, 8), BackgroundColor3 = Theme.Line, BorderSizePixel = 0, Parent = c3 })
	round(bar, 4)
	local fill = make("Frame", { Size = UDim2.new(0.5, 0, 1, 0), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Parent = bar })
	round(fill, 4)
	local bubble = make("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -4), Size = UDim2.fromOffset(36, 18), BackgroundColor3 = Theme.Accent, Text = "50", TextSize = 11, Font = Theme.Font, TextColor3 = Theme.Background, Parent = bar })
	round(bubble, 4)
	bar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local a = math.clamp((input.Position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
			fill.Size = UDim2.new(a, 0, 1, 0)
			bubble.Position = UDim2.new(a, 0, 0, -4)
			bubble.Text = tostring(math.floor(a * 100 + 0.5))
		end
	end)

	local c4 = compTab:NewCard(96)
	ctitle(c4, "4 下拉框（点击展开）")
	local ddBtn = make("TextButton", { Position = UDim2.new(0, 0, 0, 24), Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = Theme.Panel, Text = "选择风格 ▾", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, AutoButtonColor = false, Parent = c4 })
	round(ddBtn, 4)
	local ddList = make("Frame", { Position = UDim2.new(0, 0, 0, 54), Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = Theme.Card, BorderSizePixel = 0, Visible = false, ZIndex = 15, Parent = c4 })
	round(ddList, 4)
	local ddOpen = false
	ddBtn.MouseButton1Down:Connect(function()
		playClick()
		ddOpen = not ddOpen
		ddList.Visible = ddOpen
		ddList.Size = UDim2.new(1, 0, 0, ddOpen and 66 or 0)
		ddBtn.Text = ddOpen and "选择风格 ▴" or "选择风格 ▾"
	end)
	for i, nm in ipairs({ "标准", "柔和", "高对比" }) do
		local it = make("TextButton", { Position = UDim2.new(0, 0, 0, (i - 1) * 22), Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, Text = nm, TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, AutoButtonColor = false, ZIndex = 16, Parent = ddList })
		it.MouseButton1Down:Connect(function()
			playClick()
			ddBtn.Text = nm .. " ▾"
			ddOpen = false
			ddList.Visible = false
		end)
	end

	local c5 = compTab:NewCard(76)
	ctitle(c5, "5 输入框（带字数统计）")
	local box = make("TextBox", { Position = UDim2.new(0, 0, 0, 24), Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = Theme.Panel, Text = "", PlaceholderText = "输入内容…", PlaceholderColor3 = Theme.SubText, TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, ClearTextOnFocus = false, Parent = c5 })
	round(box, 4)
	local cnt = make("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 54), Size = UDim2.fromOffset(60, 14), BackgroundTransparency = 1, Text = "0/30", TextSize = 11, Font = Theme.Font, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Right, Parent = c5 })
	box:GetPropertyChangedSignal("Text"):Connect(function()
		cnt.Text = tostring(#box.Text) .. "/30"
	end)

	local c6 = compTab:NewCard(56)
	ctitle(c6, "6 标签文本（彩色标签）")
	local tagRow = crow(c6, 24, 24)
	for i, t in ipairs({ "新", "热", "推荐", "Beta" }) do
		local tg = make("TextLabel", { Position = UDim2.new((i - 1) * 0.25, 0, 0, 0), Size = UDim2.new(0.22, 0, 1, 0), BackgroundColor3 = i % 2 == 0 and Theme.Accent or Theme.Panel, BackgroundTransparency = i % 2 == 0 and 0 or 0.2, Text = t, TextSize = 11, Font = Theme.Font, TextColor3 = i % 2 == 0 and Theme.Background or Theme.Text, Parent = tagRow })
		round(tg, 10)
	end

	local c7 = compTab:NewCard(70)
	ctitle(c7, "7 说明段落")
	make("TextLabel", { Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Text = "这是说明段落组件：支持自动换行，用于展示多行帮助文字。", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.SubText, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Parent = c7 })

	local c8 = compTab:NewCard(60)
	ctitle(c8, "8 按键绑定（点击后按任意键）")
	local kb = make("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 24), Size = UDim2.fromOffset(96, 28), BackgroundColor3 = Theme.Panel, Text = "RightShift", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, AutoButtonColor = false, Parent = c8 })
	round(kb, 4)
	local waiting = false
	kb.MouseButton1Down:Connect(function()
		playClick()
		waiting = true
		kb.Text = "按任意键…"
		task.delay(3, function()
			if waiting then
				waiting = false
				kb.Text = "RightShift"
			end
		end)
	end)
	UserInputService.InputBegan:Connect(function(input)
		if waiting and input.KeyCode ~= Enum.KeyCode.Unknown then
			waiting = false
			kb.Text = input.KeyCode.Name
		end
	end)

	local c9 = compTab:NewCard(76)
	ctitle(c9, "9 颜色选择器（色相条）")
	local hueBar = make("Frame", { Position = UDim2.new(0, 0, 0, 26), Size = UDim2.new(1, 0, 0, 12), BorderSizePixel = 0, Parent = c9 })
	round(hueBar, 4)
	make("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)), ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)), ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0, 255, 255)), ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)), ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0))}), Parent = hueBar })
	local prev = make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 44), Size = UDim2.fromOffset(40, 24), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Parent = c9 })
	round(prev, 4)
	hueBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local h = math.clamp((input.Position.X - hueBar.AbsolutePosition.X) / math.max(hueBar.AbsoluteSize.X, 1), 0, 1)
			prev.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		end
	end)

	local c10 = compTab:NewCard(96)
	ctitle(c10, "10 搜索框（实时过滤）")
	local sbox = make("TextBox", { Position = UDim2.new(0, 0, 0, 24), Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = Theme.Panel, Text = "", PlaceholderText = "搜索组件…", PlaceholderColor3 = Theme.SubText, TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, ClearTextOnFocus = false, Parent = c10 })
	round(sbox, 4)
	local sList = { "按钮", "开关", "滑块", "下拉框", "输入框", "进度条", "徽章", "表格" }
	local sRows = {}
	for i, nm in ipairs(sList) do
		local r = make("TextLabel", { Position = UDim2.new(0, 0, 0, 54 + (i - 1) * 20), Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Text = nm, TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, Parent = c10 })
		sRows[i] = { label = r, name = nm }
	end
	sbox:GetPropertyChangedSignal("Text"):Connect(function()
		local q = sbox.Text
		for _, r in ipairs(sRows) do
			r.label.Visible = q == "" or string.find(r.name, q, 1, true) ~= nil
		end
	end)
end

-- ── 进阶组件 11-20 ──
do
	compTab:Section({ Title = "进阶组件（11-20）" })
	local c11 = compTab:NewCard(60)
	ctitle(c11, "11 进度条（自动动画）")
	local pbar = make("Frame", { Position = UDim2.new(0, 0, 0, 26), Size = UDim2.new(1, -50, 0, 10), BackgroundColor3 = Theme.Line, BorderSizePixel = 0, Parent = c11 })
	round(pbar, 5)
	local pfill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Parent = pbar })
	round(pfill, 5)
	local plabel = make("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 24), Size = UDim2.fromOffset(44, 14), BackgroundTransparency = 1, Text = "0%", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, Parent = c11 })
	task.spawn(function()
		local v = 0
		while true do
			v = (v + 0.01) % 1
			pfill.Size = UDim2.new(v, 0, 1, 0)
			plabel.Text = tostring(math.floor(v * 100)) .. "%"
			task.wait(0.05)
		end
	end)

	local c12 = compTab:NewCard(56)
	ctitle(c12, "12 徽章角标")
	for i = 1, 3 do
		local b = make("TextButton", { Position = UDim2.new((i - 1) * 0.3, 0, 0, 24), Size = UDim2.new(0.26, 0, 0, 26), BackgroundColor3 = Theme.Panel, Text = "消息", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, AutoButtonColor = false, Parent = c12 })
		round(b, 4)
		local badge = make("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, -6), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Color3.fromRGB(220, 50, 50), Text = tostring(i * 3), TextSize = 10, Font = Theme.FontBold, TextColor3 = Color3.new(1, 1, 1), ZIndex = 5, Parent = b })
		round(badge, 9)
	end

	local c13 = compTab:NewCard(64)
	ctitle(c13, "13 头像框（圆环 + 状态点）")
	local av = make("Frame", { Position = UDim2.new(0, 4, 0, 24), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = Theme.Panel, BorderSizePixel = 0, Parent = c13 })
	round(av, 18)
	glowStroke(av, 2, 0.3)
	pixelLogo(av, 1, 1)
	local dot = make("Frame", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = Color3.fromRGB(80, 220, 100), BorderSizePixel = 0, ZIndex = 5, Parent = av })
	round(dot, 5)
	make("TextLabel", { Position = UDim2.new(0, 52, 0, 30), Size = UDim2.new(1, -60, 0, 16), BackgroundTransparency = 1, Text = "AT 用户 · 在线", TextSize = 13, Font = Theme.Font, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, Parent = c13 })

	local c14 = compTab:NewCard(64)
	ctitle(c14, "14 气泡提示（点按钮弹出）")
	local tipBtn = make("TextButton", { Position = UDim2.new(0, 0, 0, 26), Size = UDim2.fromOffset(90, 26), BackgroundColor3 = Theme.Panel, Text = "点我提示", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, AutoButtonColor = false, Parent = c14 })
	round(tipBtn, 4)
	local tip = make("TextLabel", { Position = UDim2.new(0, 100, 0, 26), Size = UDim2.new(1, -110, 0, 26), BackgroundColor3 = Theme.Card, Text = "这是气泡提示", TextSize = 11, Font = Theme.Font, TextColor3 = Theme.Text, Visible = false, Parent = c14 })
	round(tip, 4)
	tipBtn.MouseButton1Down:Connect(function()
		playClick()
		tip.Visible = not tip.Visible
	end)

	local c15 = compTab:NewCard(96)
	ctitle(c15, "15 小型表格")
	for r = 1, 3 do
		for col = 1, 3 do
			local cell = make("Frame", {
				Position = UDim2.new((col - 1) / 3, col > 1 and 2 or 0, 0, 24 + (r - 1) * 22),
				Size = UDim2.new(1 / 3, -4, 0, 20),
				BackgroundColor3 = r == 1 and Theme.Panel or Theme.Card,
				BackgroundTransparency = 0.2,
				BorderSizePixel = 0,
				Parent = c15,
			})
			round(cell, 3)
			make("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = (r == 1 and { "名称", "数值", "状态" } or { "项目" .. r, tostring(r * 33), r == 2 and "正常" or "告警" })[col], TextSize = 11, Font = Theme.Font, TextColor3 = Theme.Text, Parent = cell })
		end
	end

	local c16 = compTab:NewCard(100)
	ctitle(c16, "16 折叠列表（点击展开）")
	for i, nm in ipairs({ "分组一", "分组二" }) do
		local head = make("TextButton", { Position = UDim2.new(0, 0, 0, 24 + (i - 1) * 34), Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = Theme.Panel, Text = nm .. " ▸", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, AutoButtonColor = false, Parent = c16 })
		round(head, 4)
		local body = make("TextLabel", { Position = UDim2.new(0, 10, 0, 54 + (i - 1) * 34), Size = UDim2.new(1, -20, 0, 0), BackgroundTransparency = 1, Text = "展开的内容行 " .. i, TextSize = 11, Font = Theme.Font, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left, Visible = false, Parent = c16 })
		local open = false
		head.MouseButton1Down:Connect(function()
			playClick()
			open = not open
			head.Text = nm .. (open and " ▾" or " ▸")
			body.Visible = open
		end)
	end

	local c17 = compTab:NewCard(76)
	ctitle(c17, "17 步骤条")
	local stepDots = {}
	for i = 1, 3 do
		local d = make("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(i / 4 - 0.08, 0, 0, 40), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = i == 1 and Theme.Accent or Theme.Line, BorderSizePixel = 0, Parent = c17 })
		round(d, 11)
		stepDots[i] = d
	end
	local stepNow = 1
	cbtn(c17, "下一步", 0.7, 0.3, true, function()
		stepNow = stepNow % 3 + 1
		for i, d in ipairs(stepDots) do
			d.BackgroundColor3 = i <= stepNow and Theme.Accent or Theme.Line
		end
	end)

	local c18 = compTab:NewCard(96)
	ctitle(c18, "18 时间线")
	for i = 1, 3 do
		local d = make("Frame", { Position = UDim2.new(0, 8, 0, 28 + (i - 1) * 22), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = i <= 2 and Theme.Accent or Theme.Line, BorderSizePixel = 0, Parent = c18 })
		round(d, 5)
		if i < 3 then
			make("Frame", { Position = UDim2.new(0, 12, 0, 38 + (i - 1) * 22), Size = UDim2.fromOffset(2, 12), BackgroundColor3 = Theme.Line, BorderSizePixel = 0, Parent = c18 })
		end
		make("TextLabel", { Position = UDim2.new(0, 28, 0, 24 + (i - 1) * 22), Size = UDim2.new(1, -36, 0, 18), BackgroundTransparency = 1, Text = "节点 " .. i .. (i <= 2 and " · 已完成" or " · 进行中"), TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, Parent = c18 })
	end

	local c19 = compTab:NewCard(64)
	ctitle(c19, "19 分割线（实线/虚线/点线）")
	make("Frame", { Position = UDim2.new(0, 0, 0, 26), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Theme.Line, BorderSizePixel = 0, Parent = c19 })
	for i = 0, 20 do
		make("Frame", { Position = UDim2.new(0, i * 14, 0, 36), Size = UDim2.fromOffset(8, 2), BackgroundColor3 = Theme.Line, BorderSizePixel = 0, Parent = c19 })
	end
	for i = 0, 20 do
		make("Frame", { Position = UDim2.new(0, i * 14, 0, 46), Size = UDim2.fromOffset(2, 2), BackgroundColor3 = Theme.Line, BorderSizePixel = 0, Parent = c19 })
	end

	local c20 = compTab:NewCard(56)
	ctitle(c20, "20 面包屑")
	make("TextLabel", { Position = UDim2.new(0, 0, 0, 26), Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Text = "库 / 组件 / 基础", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = c20 })
end

-- ── 标签栏样式 21-30 ──
do
	compTab:Section({ Title = "标签栏样式（21-30）" })
	local c21 = compTab:NewCard(64)
	ctitle(c21, "21/22 图标标签栏（纯图标）")
	local iconRow = crow(c21, 34, 26)
	for i = 1, 4 do
		local t = make("TextButton", { Position = UDim2.new((i - 1) * 0.25, 0, 0, 0), Size = UDim2.new(0.25, -4, 1, 0), BackgroundColor3 = i == 1 and Theme.Accent or Theme.Panel, BackgroundTransparency = i == 1 and 0.8 or 0.2, Text = "", AutoButtonColor = false, Parent = iconRow })
		round(t, 4)
		pixelIcon(t, ({ "cam", "btn", "fx", "tag" })[i], 2, 1, nil)
	end

	local c23 = compTab:NewCard(70)
	ctitle(c23, "23 底部标签栏（演示）")
	local fake = make("Frame", { Position = UDim2.new(0, 0, 0, 24), Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = Theme.Panel, BorderSizePixel = 0, Parent = c23 })
	round(fake, 4)
	for i = 1, 4 do
		local t = make("TextButton", { Position = UDim2.new((i - 1) * 0.25, 0, 0, 0), Size = UDim2.new(0.25, 0, 1, 0), BackgroundTransparency = 1, Text = ({ "主页", "组件", "设置", "我的" })[i], TextSize = 11, Font = Theme.Font, TextColor3 = i == 1 and Theme.Accent or Theme.SubText, AutoButtonColor = false, Parent = fake })
		t.MouseButton1Down:Connect(function()
			playClick()
			for _, o in ipairs(fake:GetChildren()) do
				if o:IsA("TextButton") then
					o.TextColor3 = Theme.SubText
				end
			end
			t.TextColor3 = Theme.Accent
		end)
	end

	local c25 = compTab:NewCard(76)
	ctitle(c25, "25 子标签页（分段切换）")
	local seg = make("Frame", { Position = UDim2.new(0, 0, 0, 24), Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = Theme.Panel, BorderSizePixel = 0, Parent = c25 })
	round(seg, 4)
	local segPageA = make("TextLabel", { Position = UDim2.new(0, 0, 0, 54), Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Text = "页面甲内容", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, Parent = c25 })
	local segPageB = make("TextLabel", { Position = UDim2.new(0, 0, 0, 54), Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Text = "页面乙内容", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, Visible = false, Parent = c25 })
	for i, nm in ipairs({ "甲", "乙" }) do
		local b = make("TextButton", { Position = UDim2.new((i - 1) * 0.5, 0, 0, 0), Size = UDim2.new(0.5, 0, 1, 0), BackgroundColor3 = i == 1 and Theme.Accent or Theme.Panel, BackgroundTransparency = i == 1 and 0 or 0.3, Text = nm, TextSize = 12, Font = Theme.Font, TextColor3 = i == 1 and Theme.Background or Theme.Text, AutoButtonColor = false, Parent = seg })
		round(b, 4)
		b.MouseButton1Down:Connect(function()
			playClick()
			segPageA.Visible = i == 1
			segPageB.Visible = i == 2
			for _, o in ipairs(seg:GetChildren()) do
				if o:IsA("TextButton") then
					o.BackgroundColor3 = Theme.Panel
					o.TextColor3 = Theme.Text
				end
			end
			b.BackgroundColor3 = Theme.Accent
			b.TextColor3 = Theme.Background
		end)
	end

	local c29 = compTab:NewCard(70)
	ctitle(c29, "29 翻页圆点")
	local dots = {}
	for i = 1, 4 do
		local d = make("Frame", { Position = UDim2.new(0.5, -30 + (i - 1) * 16, 0, 30), Size = UDim2.fromOffset(i == 1 and 18 or 8, 8), BackgroundColor3 = i == 1 and Theme.Accent or Theme.Line, BorderSizePixel = 0, Parent = c29 })
		round(d, 4)
		dots[i] = d
	end
	local cur = 1
	cbtn(c29, "下一页", 0.7, 0.3, true, function()
		dots[cur].Size = UDim2.fromOffset(8, 8)
		dots[cur].BackgroundColor3 = Theme.Line
		cur = cur % 4 + 1
		dots[cur].Size = UDim2.fromOffset(18, 8)
		dots[cur].BackgroundColor3 = Theme.Accent
	end)

	local c30 = compTab:NewCard(56)
	ctitle(c30, "30 标签红点")
	local tb = make("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 24), Size = UDim2.fromOffset(80, 26), BackgroundColor3 = Theme.Panel, Text = "消息中心", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, AutoButtonColor = false, Parent = c30 })
	round(tb, 4)
	local rd = make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -2, 0, -2), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = Color3.fromRGB(230, 60, 60), BorderSizePixel = 0, ZIndex = 5, Parent = tb })
	round(rd, 4)
	tb.MouseButton1Down:Connect(function()
		rd.Visible = false
	end)
end


-- ── 测试场 41-50：每项交互成功后打勾 ──
do
	testTab:Section({ Title = "交互测试场（41-50）：操作成功自动打勾" })
	local function testCard(title, build)
		local card = testTab:NewCard(70)
		ctitle(card, title)
		local mark = make("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(24, 18), BackgroundTransparency = 1, Text = "○", TextSize = 15, Font = Theme.FontBold, TextColor3 = Theme.SubText, Parent = card })
		local function pass()
			mark.Text = "✓"
			mark.TextColor3 = Theme.Accent
			sfx(1.6)
		end
		build(card, pass)
		return card
	end

	testCard("41 按钮点击测试", function(card, pass)
		cbtn(card, "点我", 0.3, 0.4, true, pass)
	end)
	testCard("42 开关翻转测试", function(card, pass)
		local sw = make("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 2), Size = UDim2.fromOffset(44, 24), BackgroundColor3 = Theme.Panel, Text = "", AutoButtonColor = false, Parent = card })
		round(sw, 12)
		local on = false
		sw.MouseButton1Down:Connect(function()
			playClick()
			on = not on
			spring(sw, { BackgroundColor3 = on and Theme.Accent or Theme.Panel })
			if on then
				pass()
			end
		end)
	end)
	testCard("43 滑块拖动测试", function(card, pass)
		local bar = make("Frame", { Position = UDim2.new(0, 0, 0, 30), Size = UDim2.new(1, -60, 0, 8), BackgroundColor3 = Theme.Line, BorderSizePixel = 0, Parent = card })
		round(bar, 4)
		local fill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Parent = bar })
		round(fill, 4)
		bar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				local a = math.clamp((input.Position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
				fill.Size = UDim2.new(a, 0, 1, 0)
				if a > 0.9 then
					pass()
				end
			end
		end)
	end)
	testCard("44 输入聚焦测试", function(card, pass)
		local box = make("TextBox", { Position = UDim2.new(0, 0, 0, 28), Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = Theme.Panel, Text = "", PlaceholderText = "点我输入任意内容", PlaceholderColor3 = Theme.SubText, TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, ClearTextOnFocus = false, Parent = card })
		round(box, 4)
		box:GetPropertyChangedSignal("Text"):Connect(function()
			if #box.Text > 0 then
				pass()
			end
		end)
	end)
	testCard("45 下拉展开测试", function(card, pass)
		local b = cbtn(card, "展开 ▾", 0.3, 0.4, false, function(btn)
			btn.Text = btn.Text == "展开 ▾" and "收起 ▴" or "展开 ▾"
			pass()
		end)
	end)
	testCard("46 拖拽测试", function(card, pass)
		local d = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 46), Size = UDim2.fromOffset(40, 24), BackgroundColor3 = Theme.Panel, BorderSizePixel = 0, Parent = card })
		round(d, 4)
		local dragging, s0, p0 = false, nil, nil
		d.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging, s0, p0 = true, input.Position, d.Position
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local delta = input.Position - s0
				if math.abs(delta.X) + math.abs(delta.Y) > 40 then
					pass()
				end
				d.Position = UDim2.new(p0.X.Scale, p0.X.Offset + delta.X, p0.Y.Scale, p0.Y.Offset + delta.Y)
			end
		end)
		UserInputService.InputEnded:Connect(function()
			dragging = false
		end)
	end)
	testCard("47 长按测试（按住 1 秒）", function(card, pass)
		local b = cbtn(card, "按住不放", 0.3, 0.4, false, function() end)
		local t0
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				t0 = os.clock()
				task.delay(1, function()
					if t0 and os.clock() - t0 >= 1 then
						pass()
					end
				end)
			end
		end)
		b.InputEnded:Connect(function()
			t0 = nil
		end)
	end)
	testCard("48 双击测试", function(card, pass)
		local b = cbtn(card, "快速点两下", 0.3, 0.4, false, function() end)
		local last = 0
		b.MouseButton1Down:Connect(function()
			local now = os.clock()
			if now - last < 0.35 then
				pass()
			end
			last = now
		end)
	end)
	testCard("49 滑动测试（左右滑）", function(card, pass)
		local area = make("Frame", { Position = UDim2.new(0, 0, 0, 28), Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = Theme.Panel, BorderSizePixel = 0, Parent = card })
		round(area, 4)
		make("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "在此区域左右滑动", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.SubText, Parent = area })
		local s0
		area.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				s0 = input.Position
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if s0 and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
				if math.abs(input.Position.X - s0.X) > 60 then
					pass()
					s0 = nil
				end
			end
		end)
		UserInputService.InputEnded:Connect(function()
			s0 = nil
		end)
	end)
	testCard("50 滚动测试", function(card, pass)
		local sf = make("ScrollingFrame", { Position = UDim2.new(0, 0, 0, 28), Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.3, BorderSizePixel = 0, CanvasSize = UDim2.new(0, 0, 0, 120), ScrollBarThickness = 3, Parent = card })
		round(sf, 4)
		for i = 1, 6 do
			make("TextLabel", { Position = UDim2.new(0, 8, 0, (i - 1) * 20), Size = UDim2.new(1, -16, 0, 18), BackgroundTransparency = 1, Text = "滚动行 " .. i, TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, Parent = sf })
		end
		sf:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			if sf.CanvasPosition.Y > 20 then
				pass()
			end
		end)
	end)
end

-- ── 样式工坊 51-60 ──
do
	styleTab:Section({ Title = "样式工坊（51-60）：改下面预览卡" })
	local pv = styleTab:NewCard(90)
	local preview = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 8), Size = UDim2.fromOffset(180, 56), BackgroundColor3 = Theme.Card, BorderSizePixel = 0, Parent = pv })
	round(preview, 8)
	local pvStroke = glowStroke(preview, 1, 0.7)
	make("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "预览卡片", TextSize = 14, Font = Theme.FontBold, TextColor3 = Theme.Text, Parent = preview })

	local s1 = styleTab:NewCard(70)
	ctitle(s1, "51 单组件换色（色相）")
	local hue = make("Frame", { Position = UDim2.new(0, 0, 0, 26), Size = UDim2.new(1, 0, 0, 12), BorderSizePixel = 0, Parent = s1 })
	round(hue, 4)
	make("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 255, 0)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0, 255, 0)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(0, 200, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 0, 255)) }), Parent = hue })
	hue.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local h = math.clamp((input.Position.X - hue.AbsolutePosition.X) / math.max(hue.AbsoluteSize.X, 1), 0, 1)
			preview.BackgroundColor3 = Color3.fromHSV(h, 0.5, 1)
		end
	end)

	local s2 = styleTab:NewCard(96)
	ctitle(s2, "52 边框样式 / 53 圆角 / 54 阴影")
	local r2 = crow(s2, 30, 24)
	cbtn(r2, "细边框", 0, 0.25, false, function()
		pvStroke.Thickness = 1
		pvStroke.Transparency = 0
	end)
	cbtn(r2, "粗边框", 0.25, 0.25, false, function()
		pvStroke.Thickness = 3
		pvStroke.Transparency = 0
	end)
	cbtn(r2, "无边框", 0.5, 0.25, false, function()
		pvStroke.Transparency = 1
	end)
	local r3 = crow(s2, 30, 58)
	cbtn(r3, "小圆角", 0, 0.25, false, function()
		round(preview, 4)
	end)
	cbtn(r3, "大圆角", 0.25, 0.25, false, function()
		round(preview, 20)
	end)
	cbtn(r3, "阴影亮", 0.5, 0.25, false, function()
		pvStroke.Thickness = 2
		pvStroke.Transparency = 0.2
	end)

	local s5 = styleTab:NewCard(70)
	ctitle(s5, "55 渐变填充 / 56 描边模式")
	local r5 = crow(s5, 30, 24)
	cbtn(r5, "开渐变", 0, 0.3, false, function()
		if not preview:FindFirstChildOfClass("UIGradient") then
			make("UIGradient", { Color = ColorSequence.new(Theme.Accent, Theme.Background), Parent = preview })
		end
	end)
	cbtn(r5, "关渐变", 0.3, 0.3, false, function()
		local g = preview:FindFirstChildOfClass("UIGradient")
		if g then
			g:Destroy()
		end
	end)
	cbtn(r5, "描边发光", 0.6, 0.3, false, function()
		pvStroke.Thickness = 2
		pvStroke.Transparency = 0.1
	end)

	local s7 = styleTab:NewCard(70)
	ctitle(s7, "57 字体预设 / 58 图标包")
	local r7 = crow(s7, 30, 24)
	cbtn(r7, "粗体", 0, 0.25, false, function()
		preview:FindFirstChildOfClass("TextLabel").Font = Theme.FontBold
	end)
	cbtn(r7, "等宽", 0.25, 0.25, false, function()
		preview:FindFirstChildOfClass("TextLabel").Font = Enum.Font.Code
	end)
	cbtn(r7, "街机", 0.5, 0.25, false, function()
		preview:FindFirstChildOfClass("TextLabel").Font = Enum.Font.Arcade
	end)
	local iconRow = crow(s7, 26, 58)
	for i = 1, 5 do
		local ic = make("Frame", { Position = UDim2.new((i - 1) * 0.2, 0, 0, 0), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = Theme.Panel, BorderSizePixel = 0, Parent = iconRow })
		round(ic, 4)
		pixelIcon(ic, ({ "cam", "btn", "fx", "tag", "key" })[i], 2, 1, nil)
	end

	local s9 = styleTab:NewCard(70)
	ctitle(s9, "59 间距预设 / 60 动效预设")
	local r9 = crow(s9, 30, 24)
	cbtn(r9, "紧凑", 0, 0.25, false, function()
		preview.Size = UDim2.fromOffset(140, 44)
	end)
	cbtn(r9, "宽松", 0.25, 0.25, false, function()
		preview.Size = UDim2.fromOffset(200, 68)
	end)
	cbtn(r9, "弹跳动效", 0.5, 0.25, false, function()
		spring(preview, { Position = UDim2.new(0.5, 0, 0.5, 8) })
	end)
end

-- ── 动效 61-70 ──
do
	animTab:Section({ Title = "动效演示（61-70）：点按钮触发" })
	local function demoBtn(title, fn)
		local card = animTab:NewCard(64)
		ctitle(card, title)
		local stage = make("Frame", { Position = UDim2.new(0, 0, 0, 24), Size = UDim2.new(1, -110, 0, 36), BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.4, BorderSizePixel = 0, Parent = card })
		round(stage, 4)
		local go = cbtn(card, "播放", 0.72, 0.28, true, function()
			fn(stage)
		end)
		return stage
	end
	demoBtn("61 按钮波纹", function(stage)
		local r = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.4, BorderSizePixel = 0, Parent = stage })
		round(r, 4)
		TweenService:Create(r, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(120, 40), BackgroundTransparency = 1 }):Play()
		Debris:AddItem(r, 0.6)
	end)
	demoBtn("62 悬停发光", function(stage)
		local st = glowStroke(stage, 1, 0.9)
		TweenService:Create(st, TweenInfo.new(0.4), { Thickness = 3, Transparency = 0 }):Play()
		task.delay(0.6, function()
			TweenService:Create(st, TweenInfo.new(0.4), { Thickness = 1, Transparency = 0.9 }):Play()
		end)
	end)
	demoBtn("63 开关回弹", function(stage)
		local k = make("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Parent = stage })
		round(k, 13)
		spring(k, { Position = UDim2.new(1, -30, 0.5, 0) })
	end)
	demoBtn("64 页面切换动画", function(stage)
		local p = make("Frame", { Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.7, BorderSizePixel = 0, Parent = stage })
		round(p, 4)
		spring(p, { Position = UDim2.new(0, 0, 0, 0) })
		task.delay(0.8, function()
			p:Destroy()
		end)
	end)
	demoBtn("65 弹窗缩放", function(stage)
		local m = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(60, 30), BackgroundColor3 = Theme.Card, BorderSizePixel = 0, Parent = stage })
		round(m, 4)
		local sc = make("UIScale", { Scale = 0.2 }, m)
		spring(sc, { Scale = 1 })
		task.delay(1, function()
			m:Destroy()
		end)
	end)
	demoBtn("66 列表逐条入场", function(stage)
		for i = 1, 3 do
			local row = make("Frame", { Position = UDim2.new(0, 0, 0, (i - 1) * 12), Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.7, BorderSizePixel = 0, Parent = stage })
			round(row, 3)
			row.BackgroundTransparency = 1
			task.delay(i * 0.15, function()
				if row.Parent then
					TweenService:Create(row, TweenInfo.new(0.3), { BackgroundTransparency = 0.7 }):Play()
				end
			end)
		end
	end)
	demoBtn("67 数字滚动", function(stage)
		local lb = make("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "0", TextSize = 18, Font = Theme.FontBold, TextColor3 = Theme.Accent, Parent = stage })
		task.spawn(function()
			for i = 0, 100, 4 do
				lb.Text = tostring(i)
				task.wait(0.03)
			end
		end)
	end)
	demoBtn("68 进度动画", function(stage)
		local bar = make("Frame", { Position = UDim2.new(0, 0, 0.5, -3), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = Theme.Line, BorderSizePixel = 0, Parent = stage })
		round(bar, 3)
		local f = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Parent = bar })
		round(f, 3)
		TweenService:Create(f, TweenInfo.new(1, Enum.EasingStyle.Linear), { Size = UDim2.new(1, 0, 1, 0) }):Play()
	end)
	demoBtn("69 骨架屏", function(stage)
		for i = 1, 3 do
			local b = make("Frame", { Position = UDim2.new(0, 0, 0, i * 11 - 8), Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = Theme.Line, BackgroundTransparency = 0.4, BorderSizePixel = 0, Parent = stage })
			round(b, 3)
			task.delay(1.2, function()
				if b.Parent then
					b:Destroy()
				end
			end)
		end
	end)
	demoBtn("70 抖动反馈", function(stage)
		local seq = { UDim2.new(0, -6, 0, 0), UDim2.new(0, 6, 0, 0), UDim2.new(0, -4, 0, 0), UDim2.new(0, 0, 0, 0) }
		task.spawn(function()
			for _, pos in ipairs(seq) do
				TweenService:Create(stage, TweenInfo.new(0.05), { Position = pos }):Play()
				task.wait(0.05)
			end
		end)
	end)
end


-- ── 弹窗/通知 71-79 ──
do
	dlgTab:Section({ Title = "弹窗与通知（71-79）" })
	dlgTab:Button({ Title = "71 通知样式切换", Desc = "在终端样式间循环", Callback = function()
		Win:Notify({ Title = "样式演示", Content = "这是当前通知样式", Duration = 2 })
	end })

	local function dialog(title, content, buttons)
		local ov = make("TextButton", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, Text = "", AutoButtonColor = false, ZIndex = 40, Parent = Screen })
		local card = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(240, 120), BackgroundColor3 = Theme.Card, BorderSizePixel = 0, ZIndex = 41, Parent = ov })
		round(card, 6)
		glowStroke(card, 1, 0.5)
		local sc = make("UIScale", { Scale = 0.6 }, card)
		spring(sc, { Scale = 1 })
		make("TextLabel", { Position = UDim2.new(0, 14, 0, 10), Size = UDim2.new(1, -28, 0, 18), BackgroundTransparency = 1, Text = title, TextSize = 14, Font = Theme.FontBold, TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 42, Parent = card })
		make("TextLabel", { Position = UDim2.new(0, 14, 0, 32), Size = UDim2.new(1, -28, 0, 40), BackgroundTransparency = 1, Text = content, TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 42, Parent = card })
		for i, bt in ipairs(buttons) do
			local b = make("TextButton", { Position = UDim2.new((i - 1) / #buttons, 4, 1, -34), Size = UDim2.new(1 / #buttons, -8, 0, 26), BackgroundColor3 = Theme.Panel, Text = bt[1], TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, AutoButtonColor = false, ZIndex = 42, Parent = card })
			round(b, 4)
			b.MouseButton1Down:Connect(function()
				playClick()
				ov:Destroy()
				if bt[2] then
					bt[2]()
				end
			end)
		end
	end
	dlgTab:Button({ Title = "72 警告弹窗", Callback = function()
		dialog("警告", "检测到异常操作，请确认后再试。", { { "知道了" } })
	end })
	dlgTab:Button({ Title = "73 确认弹窗", Callback = function()
		dialog("确认", "确定要执行此操作吗？", { { "取消" }, { "确定", function()
			Win:Notify({ Title = "已确认", Content = "操作已执行", Duration = 1.5 })
		end } })
	end })
	dlgTab:Button({ Title = "74 带进度通知", Callback = function()
		local t = Win:Notify({ Title = "下载中", Content = "0%", Duration = 3 })
		task.spawn(function()
			for i = 0, 100, 10 do
				task.wait(0.15)
			end
		end)
		Win:Notify({ Title = "下载中", Content = "进度 0→100%（演示）", Duration = 2 })
	end })
	dlgTab:Button({ Title = "75 通知历史", Desc = "查看最近通知记录", Callback = function()
		local lines = {}
		for i = math.max(1, #logLines - 4), #logLines do
			table.insert(lines, logLines[i])
		end
		Win:Notify({ Title = "通知历史", Content = #logLines > 0 and table.concat(lines, " | ") or "暂无记录", Duration = 4 })
	end })
	dlgTab:Button({ Title = "76 角标计数", Callback = function()
		Win:Notify({ Title = "角标", Content = "组件库「消息中心」红点已演示", Duration = 2 })
	end })
	dlgTab:Button({ Title = "77 横幅提示", Callback = function()
		local banner = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -40), Size = UDim2.new(1, -20, 0, 36), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, ZIndex = 45, Parent = Screen })
		round(banner, 6)
		make("TextLabel", { Size = UDim2.new(1, -20, 1, 0), Position = UDim2.new(0, 10, 0, 0), BackgroundTransparency = 1, Text = "横幅提示：这是顶部横幅", TextSize = 13, Font = Theme.FontBold, TextColor3 = Theme.Background, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 46, Parent = banner })
		spring(banner, { Position = UDim2.new(0.5, 0, 0, 10) })
		task.delay(2.5, function()
			if banner.Parent then
				TweenService:Create(banner, TweenInfo.new(0.3), { Position = UDim2.new(0.5, 0, 0, -40) }):Play()
				task.delay(0.35, function()
					banner:Destroy()
				end)
			end
		end)
	end })
	dlgTab:Button({ Title = "78 底部提示条", Callback = function()
		local sn = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 50), Size = UDim2.new(1, -20, 0, 32), BackgroundColor3 = Theme.Panel, BorderSizePixel = 0, ZIndex = 45, Parent = Screen })
		round(sn, 6)
		make("TextLabel", { Size = UDim2.new(1, -20, 1, 0), Position = UDim2.new(0, 10, 0, 0), BackgroundTransparency = 1, Text = "底部提示条：操作已保存", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 46, Parent = sn })
		spring(sn, { Position = UDim2.new(0.5, 0, 1, -50) })
		task.delay(2.5, function()
			if sn.Parent then
				sn:Destroy()
			end
		end)
	end })
	dlgTab:Button({ Title = "79 气泡跟随（点屏幕任意处）", Callback = function()
		local tip = make("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(120, 22), BackgroundColor3 = Theme.Card, Text = "跟随气泡", TextSize = 11, Font = Theme.Font, TextColor3 = Theme.Text, Visible = false, ZIndex = 45, Parent = Screen })
		round(tip, 4)
		local conn
		conn = UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				tip.Visible = true
				tip.Position = UDim2.fromOffset(input.Position.X, input.Position.Y + 16)
			end
		end)
		task.delay(5, function()
			if conn then
				conn:Disconnect()
			end
			if tip.Parent then
				tip:Destroy()
			end
		end)
	end })
end

-- ── 图表/数据 81-90 ──
do
	chartTab:Section({ Title = "数据展示（81-90）" })
	local c81 = chartTab:NewCard(70)
	ctitle(c81, "81 统计卡片")
	for i, d in ipairs({ { "在线", "128" }, { "峰值", "356" }, { "延迟", "42ms" } }) do
		local card = make("Frame", { Position = UDim2.new((i - 1) / 3, i > 1 and 4 or 0, 0, 24), Size = UDim2.new(1 / 3, -6, 0, 40), BackgroundColor3 = Theme.Panel, BorderSizePixel = 0, Parent = c81 })
		round(card, 4)
		make("TextLabel", { Position = UDim2.new(0, 8, 0, 4), Size = UDim2.new(1, -16, 0, 14), BackgroundTransparency = 1, Text = d[1], TextSize = 11, Font = Theme.Font, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
		make("TextLabel", { Position = UDim2.new(0, 8, 0, 18), Size = UDim2.new(1, -16, 0, 18), BackgroundTransparency = 1, Text = d[2], TextSize = 16, Font = Theme.FontBold, TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
	end

	local c82 = chartTab:NewCard(110)
	ctitle(c82, "82 折线图（帧绘制）")
	do
		local data = { 0.3, 0.55, 0.4, 0.7, 0.5, 0.85, 0.65 }
		local chart = make("Frame", { Position = UDim2.new(0, 0, 0, 26), Size = UDim2.new(1, -20, 0, 70), BackgroundTransparency = 1, Parent = c82 })
		local n = #data
		local function atan2d(dy, dx)
			if dx == 0 then
				return dy >= 0 and 90 or -90
			end
			return math.deg(math.atan(dy / dx))
		end
		for i = 1, n - 1 do
			local x1, y1 = (i - 1) / (n - 1), 1 - data[i]
			local x2, y2 = i / (n - 1), 1 - data[i + 1]
			local seg = make("Frame", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(x1, 0, y1, 0),
				Size = UDim2.new(1 / (n - 1), 0, 0, 2),
				BackgroundColor3 = Theme.Accent,
				BorderSizePixel = 0,
				Rotation = atan2d((y2 - y1) * chart.AbsoluteSize.Y, chart.AbsoluteSize.X / (n - 1)),
				Parent = chart,
			})
		end
		for i, v in ipairs(data) do
			local dot = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new((i - 1) / (n - 1), 0, 1 - v, 0), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Parent = chart })
			round(dot, 3)
		end
	end

	local c83 = chartTab:NewCard(110)
	ctitle(c83, "83 柱状图")
	do
		local data = { 0.4, 0.7, 0.3, 0.9, 0.6 }
		for i, v in ipairs(data) do
			local bar = make("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new((i - 1) * 0.2, 4, 1, -34), Size = UDim2.new(0.2, -8, 0, 0), BackgroundColor3 = i == 4 and Theme.Accent or Theme.Panel, BackgroundTransparency = i == 4 and 0 or 0.2, BorderSizePixel = 0, Parent = c83 })
			round(bar, 3)
			TweenService:Create(bar, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(0.2, -8, v * 0.6, 0) }):Play()
		end
	end

	local c87 = chartTab:NewCard(76)
	ctitle(c87, "87 资料卡片")
	do
		local av = make("Frame", { Position = UDim2.new(0, 4, 0, 26), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Theme.Panel, BorderSizePixel = 0, Parent = c87 })
		round(av, 20)
		pixelLogo(av, 1, 1)
		make("TextLabel", { Position = UDim2.new(0, 56, 0, 28), Size = UDim2.new(1, -66, 0, 16), BackgroundTransparency = 1, Text = "AT 用户 #0001", TextSize = 14, Font = Theme.FontBold, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, Parent = c87 })
		make("TextLabel", { Position = UDim2.new(0, 56, 0, 46), Size = UDim2.new(1, -66, 0, 14), BackgroundTransparency = 1, Text = "等级 12 · 活跃 365 天", TextSize = 11, Font = Theme.Font, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = c87 })
	end

	local c89 = chartTab:NewCard(90)
	ctitle(c89, "89 代码块")
	do
		local cb = make("Frame", { Position = UDim2.new(0, 0, 0, 26), Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = Theme.Background, BackgroundTransparency = 0.2, BorderSizePixel = 0, Parent = c89 })
		round(cb, 4)
		make("TextLabel", { Position = UDim2.new(0, 8, 0, 6), Size = UDim2.new(1, -16, 1, -12), BackgroundTransparency = 1, Text = "local ui = ATLib.CreateWindow({\n  Title = \"AT UI\"\n})", TextSize = 12, Font = Enum.Font.Code, TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = cb })
	end

	local c90 = chartTab:NewCard(110)
	ctitle(c90, "90 键值列表")
	do
		local rows = { { "主题", "黑白渐变" }, { "版本", "v29" }, { "组件", "40+" }, { "状态", "运行中" } }
		for i, r in ipairs(rows) do
			make("TextLabel", { Position = UDim2.new(0, 0, 0, 26 + (i - 1) * 20), Size = UDim2.new(0.4, 0, 0, 18), BackgroundTransparency = 1, Text = r[1], TextSize = 12, Font = Theme.Font, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = c90 })
			make("TextLabel", { Position = UDim2.new(0.4, 0, 0, 26 + (i - 1) * 20), Size = UDim2.new(0.6, -8, 0, 18), BackgroundTransparency = 1, Text = r[2], TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, Parent = c90 })
		end
	end
end

-- ── 窗口/布局 31-40 ──
do
	local wl = extTab
	wl:Section({ Title = "窗口与布局（31-40）" })
	-- 31 窗口大小可调：右下角拖拽手柄
	local grip = make("TextButton", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -2, 1, -2),
		Size = UDim2.fromOffset(18, 18),
		BackgroundTransparency = 0.6,
		BackgroundColor3 = Theme.Accent,
		Text = "◢",
		TextSize = 10,
		Font = Theme.Font,
		TextColor3 = Theme.Background,
		AutoButtonColor = false,
		ZIndex = 35,
		Parent = Root,
	})
	round(grip, 4)
	local resizing, r0, size0 = false, nil, nil
	grip.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			resizing, r0, size0 = true, input.Position, Root.AbsoluteSize
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if resizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - r0
			Root.Size = UDim2.fromOffset(math.clamp(size0.X + delta.X, 380, 900), math.clamp(size0.Y + delta.Y, 280, 640))
		end
	end)
	UserInputService.InputEnded:Connect(function()
		resizing = false
	end)
	-- 32 多窗口并存
	wl:Button({ Title = "32 开第二个窗口", Desc = "再开一个独立小窗", Callback = function()
		local w2 = ATLib.CreateWindow({ Title = "AT 第二窗口", Author = "副终端", Folder = "AT-2", Size = UDim2.fromOffset(420, 280) })
		local t2 = w2:Tab({ Title = "测试", Icon = "btn" })
		t2:Button({ Title = "我是第二个窗口", Callback = function()
			w2:Notify({ Title = "第二窗口", Content = "运行正常", Duration = 1.5 })
		end })
		w2:SelectTab(1)
	end })
	-- 33 左右分栏 / 34 网格布局 / 35 可停靠 / 36 悬浮卡片
	local c33 = wl:NewCard(96)
	ctitle(c33, "33 左右分栏 / 34 网格 / 36 悬浮卡片")
	for i = 1, 2 do
		local p = make("Frame", { Position = UDim2.new((i - 1) * 0.5, i > 1 and 4 or 0, 0, 24), Size = UDim2.new(0.5, -6, 0, 28), BackgroundColor3 = Theme.Panel, BorderSizePixel = 0, Parent = c33 })
		round(p, 4)
	end
	for i = 1, 4 do
		local g = make("Frame", { Position = UDim2.new((i - 1) % 2 * 0.5, (i - 1) % 2 * 4, 0, 56 + math.floor((i - 1) / 2) * 30), Size = UDim2.new(0.5, -6, 0, 26), BackgroundColor3 = Theme.Card, BorderSizePixel = 0, Parent = c33 })
		round(g, 4)
	end
	-- 37 弹窗 / 38 气泡弹层 / 39 抽屉 / 40 通知堆叠
	wl:Button({ Title = "37 弹窗对话框", Callback = function()
		Win:Notify({ Title = "弹窗", Content = "见「弹窗」页的 72/73", Duration = 2 })
	end })
	wl:Button({ Title = "38 气泡弹层", Callback = function()
		Win:Notify({ Title = "气泡弹层", Content = "见「组件库」页 14 气泡提示", Duration = 2 })
	end })
	wl:Button({ Title = "39 抽屉侧栏", Callback = function()
		local drawer = make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0.4, 0, 1, 0), BackgroundColor3 = Theme.Card, BorderSizePixel = 0, ZIndex = 50, Parent = Screen })
		round(drawer, 6)
		glowStroke(drawer, 1, 0.5)
		make("TextLabel", { Position = UDim2.new(0, 12, 0, 12), Size = UDim2.new(1, -24, 0, 18), BackgroundTransparency = 1, Text = "抽屉侧栏", TextSize = 14, Font = Theme.FontBold, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 51, Parent = drawer })
		spring(drawer, { Position = UDim2.new(1, 0, 0, 0) })
		drawer.Position = UDim2.new(1, 0, 0, 0)
		TweenService:Create(drawer, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0.6, 0, 0, 0) }):Play()
		task.delay(3, function()
			if drawer.Parent then
				TweenService:Create(drawer, TweenInfo.new(0.3), { Position = UDim2.new(1, 0, 0, 0) }):Play()
				task.delay(0.35, function()
					drawer:Destroy()
				end)
			end
		end)
	end })
	wl:Button({ Title = "40 通知堆叠", Desc = "连发三条通知", Callback = function()
		for i = 1, 3 do
			task.delay((i - 1) * 0.3, function()
				Win:Notify({ Title = "堆叠 " .. i, Content = "第 " .. i .. " 条通知", Duration = 2 })
			end)
		end
	end })
end

-- ── 库功能/API 91-99 ──
do
	local apiTab = Window:Tab({ Title = "接口", Icon = "key" })
	apiTab:Section({ Title = "库功能接口（91-99）" })
	-- 91 组件工厂
	ATLib.UI = {
		Button = function(parent, props)
			local b = make("TextButton", {
				Size = props.Size or UDim2.new(1, 0, 0, 30),
				Position = props.Position or UDim2.new(),
				BackgroundColor3 = props.Color or Theme.Accent,
				Text = props.Text or "按钮",
				TextSize = 13,
				Font = Theme.Font,
				TextColor3 = Theme.Background,
				AutoButtonColor = false,
				Parent = parent,
			})
			round(b, 4)
			b.MouseButton1Down:Connect(function()
				playClick()
				if props.Callback then
					props.Callback()
				end
			end)
			return b
		end,
		Toggle = function(parent, props)
			local t = make("TextButton", {
				Size = props.Size or UDim2.new(1, 0, 0, 26),
				Position = props.Position or UDim2.new(),
				BackgroundColor3 = Theme.Panel,
				Text = props.Text or "开关",
				TextSize = 12,
				Font = Theme.Font,
				TextColor3 = Theme.Text,
				AutoButtonColor = false,
				Parent = parent,
			})
			round(t, 4)
			local on = false
			t.MouseButton1Down:Connect(function()
				on = not on
				spring(t, { BackgroundColor3 = on and Theme.Accent or Theme.Panel })
				if props.Callback then
					props.Callback(on)
				end
			end)
			return t
		end,
		Label = function(parent, props)
			return make("TextLabel", {
				Size = props.Size or UDim2.new(1, 0, 0, 20),
				Position = props.Position or UDim2.new(),
				BackgroundTransparency = 1,
				Text = props.Text or "标签",
				TextSize = 13,
				Font = Theme.Font,
				TextColor3 = props.Color or Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = parent,
			})
		end,
	}
	apiTab:Button({ Title = "91 组件工厂接口", Desc = "ATLib.UI.Button / Toggle / Label 已可用", Callback = function()
		Win:Notify({ Title = "组件工厂", Content = "ATLib.UI 已注册 3 个工厂方法", Duration = 2 })
	end })
	-- 92 主题切换接口
	ATLib.SetAccent = setAccent
	apiTab:Button({ Title = "92 主题切换接口", Desc = "ATLib.SetAccent(Cyan)", Callback = function()
		ATLib.SetAccent("Cyan")
		Win:Notify({ Title = "主题接口", Content = "已切到 Cyan，再点切回", Duration = 2 })
	end })
	-- 93 配置保存读取
	ATLib.SaveConfig = function()
		local ok, err = pcall(function()
			writefile("AT_config.txt", tostring(Theme.Accent))
		end)
		return ok, err
	end
	ATLib.LoadConfig = function()
		local ok, data = pcall(readfile, "AT_config.txt")
		return ok, data
	end
	apiTab:Button({ Title = "93 配置保存读取", Desc = "ATLib.SaveConfig / LoadConfig", Callback = function()
		local ok = ATLib.SaveConfig()
		Win:Notify({ Title = "配置", Content = ok and "已保存到本地" or "当前环境不支持写文件", Duration = 2 })
	end })
	-- 94 组件克隆 / 95 动态增删
	local c95 = apiTab:NewCard(80)
	ctitle(c95, "94 克隆 / 95 动态增删")
	local row95 = crow(c95, 30, 24)
	local proto = make("Frame", { Size = UDim2.fromOffset(60, 26), BackgroundColor3 = Theme.Panel, BorderSizePixel = 0, Parent = row95 })
	round(proto, 4)
	cbtn(row95, "克隆", 0.3, 0.2, false, function()
		local c = proto:Clone()
		c.Parent = row95
		c.Position = UDim2.new(0.55, math.random(0, 60), 0, 0)
	end)
	cbtn(row95, "加一个", 0.55, 0.2, false, function()
		local b = make("Frame", { Position = UDim2.new(0.55, math.random(0, 80), 0, 0), Size = UDim2.fromOffset(40, 26), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.4, BorderSizePixel = 0, Parent = row95 })
		round(b, 4)
	end)
	cbtn(row95, "删一个", 0.8, 0.2, false, function()
		local kids = {}
		for _, ch in ipairs(row95:GetChildren()) do
			if ch:IsA("Frame") and ch ~= proto then
				table.insert(kids, ch)
			end
		end
		if #kids > 0 then
			kids[#kids]:Destroy()
		end
	end)
	-- 96 组件搜索
	local c96 = apiTab:NewCard(90)
	ctitle(c96, "96 组件搜索")
	local sbox = make("TextBox", { Position = UDim2.new(0, 0, 0, 24), Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = Theme.Panel, Text = "", PlaceholderText = "搜索：按钮/开关/滑块…", PlaceholderColor3 = Theme.SubText, TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, ClearTextOnFocus = false, Parent = c96 })
	round(sbox, 4)
	local names = { "按钮", "开关", "滑块", "下拉框", "输入框", "进度条", "徽章", "表格", "时间线", "步骤条" }
	local rows = {}
	for i, nm in ipairs(names) do
		local r = make("TextLabel", { Position = UDim2.new(0, 0, 0, 54 + (i - 1) * 18), Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Text = nm, TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, Parent = c96 })
		rows[i] = { label = r, name = nm }
	end
	sbox:GetPropertyChangedSignal("Text"):Connect(function()
		local q = sbox.Text
		for _, r in ipairs(rows) do
			r.label.Visible = q == "" or string.find(r.name, q, 1, true) ~= nil
		end
	end)
	-- 97 布局预设
	apiTab:Button({ Title = "97 布局预设", Desc = "列表/网格/分栏一键切换（演示）", Callback = function()
		Win:Notify({ Title = "布局预设", Content = "见「扩展」页 33/34 分栏与网格", Duration = 2 })
	end })
	-- 98 调试检查器
	apiTab:Button({ Title = "98 调试检查器", Desc = "输出窗口结构到控制台", Callback = function()
		local function dump(inst, depth)
			local pad = string.rep("  ", depth)
			print(pad .. inst.ClassName .. " [" .. tostring(inst.Name) .. "]")
			if depth < 2 then
				for _, ch in ipairs(inst:GetChildren()) do
					dump(ch, depth + 1)
				end
			end
		end
		dump(Root, 0)
		Win:Notify({ Title = "检查器", Content = "窗口结构已打印到控制台（F9）", Duration = 2 })
	end })
	-- 99 性能面板
	local c99 = apiTab:NewCard(60)
	ctitle(c99, "99 性能面板")
	local pl = make("TextLabel", { Position = UDim2.new(0, 0, 0, 24), Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Text = "统计中…", TextSize = 12, Font = Theme.Font, TextColor3 = Theme.Text, Parent = c99 })
	do
		local frames = 0
		RunService.RenderStepped:Connect(function()
			frames = frames + 1
		end)
		task.spawn(function()
			while true do
				local fps = frames
				frames = 0
				local mem = "--"
				pcall(function()
					mem = tostring(math.floor(game:GetService("Stats"):GetTotalMemoryUsageMb())) .. "MB"
				end)
				pl.Text = "FPS " .. fps .. " · 内存 " .. mem .. " · 组件 " .. #Root:GetChildren()
				task.wait(1)
			end
		end)
	end
end

log("UI 库组件扩展 v22 加载完成")

return ATLib
