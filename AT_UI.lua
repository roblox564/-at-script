--[[
	AT 脚本 · 纯界面外壳 v9（质感版）
	=========================================================
	声明：这只是一个界面外壳。所有按钮、开关、滑块都只改变界面本身，
	不包含任何注入、脚本执行或游戏修改功能。仅用于界面设计练习与展示。

	v9 相比 v8 的改动（只动视觉，结构不变）：
	- 暖炭灰底色 + 琥珀点缀，替换原冷色主题
	- 侧边页签改编号（01-10），去掉图标，更克制
	- 活动页签只留左侧琥珀竖条，去掉胶囊底色
	- 分区标题改小号弱化 + 标题下细线
	- 圆角整体收紧（14/12/9 → 10/8/6）
	- 顶栏底部加 1px 细线分隔
	- 保留 v8 的全部结构与动画逻辑，兼容性不变
	=========================================================
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- ================= 配置 =================
local cfg = {
	Title = "AT SCRIPT",
	SubTitle = "INTERFACE SHELL",
	Accent = Color3.fromRGB(214, 164, 74),
	BgImage = "",            -- 背景图链接，留空为纯色
	BgOpacity = 0.35,
	ToggleKey = Enum.KeyCode.RightShift,
	WinW = 840,
	WinH = 570,
}

-- ================= 主题 =================
local T = {
	Bg        = Color3.fromRGB(15, 16, 18),
	Card      = Color3.fromRGB(21, 23, 26),
	CardHi    = Color3.fromRGB(27, 30, 34),
	CardTop   = Color3.fromRGB(35, 38, 43),
	Line      = Color3.fromRGB(45, 48, 54),
	Text      = Color3.fromRGB(233, 231, 226),
	TextDim   = Color3.fromRGB(140, 145, 153),
	TextFaint = Color3.fromRGB(96, 102, 111),
	Good      = Color3.fromRGB(92, 182, 126),
	Bad       = Color3.fromRGB(226, 98, 98),
	Warn      = Color3.fromRGB(218, 160, 76),
	Purple    = Color3.fromRGB(160, 134, 255),
	Orange    = Color3.fromRGB(224, 140, 82),
}

-- ================= 工具 =================
local function tween(obj, sec, props, style, dir)
	local tw = TweenService:Create(obj,
		TweenInfo.new(sec, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function mk(class, props)
	local inst = Instance.new(class)
	local parent = nil
	for k, v in pairs(props or {}) do
		if k == "Parent" then parent = v else inst[k] = v end
	end
	inst.Parent = parent
	return inst
end

local function round(obj, r)
	mk("UICorner", {CornerRadius = UDim.new(0, r or 8), Parent = obj})
end

local function outline(obj, color, th)
	return mk("UIStroke", {Color = color or T.Line, Thickness = th or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = obj})
end

local function pad(obj, l, t, r, b)
	mk("UIPadding", {
		PaddingLeft = UDim.new(0, l or 0), PaddingTop = UDim.new(0, t or 0),
		PaddingRight = UDim.new(0, r or 0), PaddingBottom = UDim.new(0, b or 0), Parent = obj,
	})
end

local function label(parent, text, size, color, bold)
	return mk("TextLabel", {
		BackgroundTransparency = 1, Text = text,
		Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham,
		TextSize = size or 13, TextColor3 = color or T.TextDim,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, (size or 13) + 6), Parent = parent,
	})
end

local function hover(obj, base, hi)
	obj.MouseEnter:Connect(function() tween(obj, 0.15, {BackgroundColor3 = hi}) end)
	obj.MouseLeave:Connect(function() tween(obj, 0.2, {BackgroundColor3 = base}) end)
end

local function press(obj, downSize, upSize)
	obj.MouseButton1Down:Connect(function()
		tween(obj, 0.08, {Size = downSize}, Enum.EasingStyle.Quad)
	end)
	obj.MouseButton1Up:Connect(function()
		tween(obj, 0.18, {Size = upSize}, Enum.EasingStyle.Back)
	end)
end

-- ================= 手绘图标 =================
local function drawIcon(kind, parent, color)
	local canvas = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = parent})
	local function sq(x, y, w, h, r, rot)
		local f = mk("Frame", {
			BackgroundColor3 = color, BorderSizePixel = 0,
			Size = UDim2.fromScale(w, h), Position = UDim2.fromScale(x, y),
			Rotation = rot or 0, Parent = canvas,
		})
		if r then round(f, r) end
		return f
	end
	local function dot(x, y, d)
		return sq(x, y, d, d, 999)
	end
	if kind == "grid" then
		sq(0.04, 0.04, 0.42, 0.42, 2); sq(0.54, 0.04, 0.42, 0.42, 2)
		sq(0.04, 0.54, 0.42, 0.42, 2); sq(0.54, 0.54, 0.42, 0.42, 2)
	elseif kind == "sliders" then
		sq(0, 0.16, 1, 0.1, 2); sq(0, 0.46, 1, 0.1, 2); sq(0, 0.76, 1, 0.1, 2)
		dot(0.6, 0.1, 0.22); dot(0.18, 0.4, 0.22); dot(0.72, 0.7, 0.22)
	elseif kind == "list" then
		sq(0, 0.14, 1, 0.12, 2); sq(0, 0.44, 0.72, 0.12, 2); sq(0, 0.74, 0.46, 0.12, 2)
	elseif kind == "pen" then
		sq(0.42, 0.02, 0.16, 0.68, 2, 45)
		sq(0.08, 0.82, 0.3, 0.12, 2)
	elseif kind == "tag" then
		sq(0.02, 0.2, 0.96, 0.6, 4)
		local hole = dot(0.14, 0.38, 0.24); hole.BackgroundColor3 = T.Card
	elseif kind == "keyboard" then
		sq(0, 0.2, 1, 0.6, 4)
		for _, hx in ipairs({0.12, 0.34, 0.56, 0.78}) do
			local k = sq(hx, 0.4, 0.12, 0.2, 2); k.BackgroundColor3 = T.Card
		end
	elseif kind == "palette" then
		dot(0.04, 0.04, 0.92)
		for _, p in ipairs({{0.2, 0.2}, {0.58, 0.2}, {0.2, 0.58}}) do
			local d = dot(p[1], p[2], 0.18); d.BackgroundColor3 = T.Card
		end
	elseif kind == "bell" then
		dot(0.36, 0.02, 0.28)
		sq(0.12, 0.24, 0.76, 0.5, 6)
		sq(0.3, 0.82, 0.4, 0.12, 2)
	elseif kind == "gear" then
		dot(0.22, 0.22, 0.56)
		sq(0.42, 0, 0.16, 0.18, 2); sq(0.42, 0.82, 0.16, 0.18, 2)
		sq(0, 0.42, 0.18, 0.16, 2); sq(0.82, 0.42, 0.18, 0.16, 2)
		local hole = dot(0.38, 0.38, 0.24); hole.BackgroundColor3 = T.Card
	elseif kind == "cursor" then
		sq(0.3, 0.06, 0.4, 0.4, 3, 45)
		sq(0.44, 0.4, 0.12, 0.54, 2)
	end
	return canvas
end

-- ================= 主构建（包保护，出错可见） =================
local buildOk, buildErr = pcall(function()

	-- 清理旧界面
	local playerGui = player:WaitForChild("PlayerGui")
	local oldGui = playerGui:FindFirstChild("AT_UI_Shell")
	if oldGui then oldGui:Destroy() end

	local gui = mk("ScreenGui", {
		Name = "AT_UI_Shell", ResetOnSpawn = false, IgnoreGuiInset = true,
		DisplayOrder = 999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = playerGui,
	})

	-- 悬浮圆钮
	local fab = mk("TextButton", {
		Name = "Fab", Text = "", AutoButtonColor = false,
		BackgroundColor3 = T.Card, Size = UDim2.fromOffset(46, 46),
		Position = UDim2.new(1, -66, 1, -66), Parent = gui,
	})
	round(fab, 999)
	outline(fab, T.Line, 1)
	local fabIcon = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.fromOffset(20, 20),
		Position = UDim2.new(0.5, -10, 0.5, -10), Parent = fab})
	drawIcon("grid", fabIcon, T.Accent)

	-- 主窗口
	local root = mk("Frame", {
		Name = "Root", BackgroundColor3 = T.Bg, BorderSizePixel = 0,
		Size = UDim2.fromOffset(cfg.WinW, cfg.WinH),
		Position = UDim2.new(0.5, 0, 0.5, 0), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1, Parent = gui,
	})
	round(root, 10)
	outline(root, T.Line, 1)

	-- 自适应
	local fitW, fitH = cfg.WinW, cfg.WinH
	local function fit()
		local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
		fitW = math.min(cfg.WinW, vp.X - 40)
		fitH = math.min(cfg.WinH, vp.Y - 40)
		root.Size = UDim2.fromOffset(fitW, fitH)
	end
	fit()
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end

	-- 背景图（可选）
	if cfg.BgImage ~= "" then
		mk("ImageLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
			Image = cfg.BgImage, ImageTransparency = 1 - cfg.BgOpacity,
			ZIndex = 0, Parent = root,
		})
	end

	-- ================= 顶栏 =================
	local topbar = mk("Frame", {
		BackgroundColor3 = T.Card, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 48), Parent = root,
	})
	mk("UICorner", {CornerRadius = UDim.new(0, 10), Parent = topbar})
	mk("Frame", {BackgroundColor3 = T.Card, BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 20), Position = UDim2.new(0, 0, 1, -20), Parent = topbar})
	mk("Frame", {BackgroundColor3 = T.Line, BorderSizePixel = 0, ZIndex = 2,
		Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), Parent = topbar})

	local brand = mk("Frame", {BackgroundColor3 = T.Accent, BorderSizePixel = 0,
		Size = UDim2.fromOffset(28, 28), Position = UDim2.new(0, 14, 0.5, -14), Parent = topbar})
	round(brand, 8)
	mk("TextLabel", {
		BackgroundTransparency = 1, Text = "AT", Font = Enum.Font.GothamBold, TextSize = 12,
		TextColor3 = Color3.fromRGB(10, 10, 14), Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, Parent = brand,
	})
	mk("TextLabel", {
		BackgroundTransparency = 1, Text = cfg.Title, Font = Enum.Font.GothamBold, TextSize = 15,
		TextColor3 = T.Text, Position = UDim2.new(0, 54, 0, 8), Size = UDim2.new(0, 200, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = topbar,
	})
	mk("TextLabel", {
		BackgroundTransparency = 1, Text = cfg.SubTitle, Font = Enum.Font.Gotham, TextSize = 10,
		TextColor3 = T.TextFaint, Position = UDim2.new(0, 54, 0, 26), Size = UDim2.new(0, 200, 0, 14),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = topbar,
	})

	-- 关闭按钮（手绘叉）
	local closeBtn = mk("TextButton", {Text = "", AutoButtonColor = false, BackgroundColor3 = T.Card,
		BorderSizePixel = 0, Size = UDim2.fromOffset(30, 30), Position = UDim2.new(1, -42, 0.5, -15), Parent = topbar})
	round(closeBtn, 8)
	local x1 = mk("Frame", {BackgroundColor3 = T.TextDim, BorderSizePixel = 0,
		Size = UDim2.fromOffset(12, 2), Position = UDim2.new(0.5, -6, 0.5, -1), Rotation = 45, Parent = closeBtn})
	local x2 = mk("Frame", {BackgroundColor3 = T.TextDim, BorderSizePixel = 0,
		Size = UDim2.fromOffset(12, 2), Position = UDim2.new(0.5, -6, 0.5, -1), Rotation = -45, Parent = closeBtn})
	closeBtn.MouseEnter:Connect(function()
		tween(x1, 0.15, {BackgroundColor3 = T.Bad}); tween(x2, 0.15, {BackgroundColor3 = T.Bad})
		tween(closeBtn, 0.15, {BackgroundColor3 = T.CardHi})
	end)
	closeBtn.MouseLeave:Connect(function()
		tween(x1, 0.2, {BackgroundColor3 = T.TextDim}); tween(x2, 0.2, {BackgroundColor3 = T.TextDim})
		tween(closeBtn, 0.2, {BackgroundColor3 = T.Card})
	end)

	-- 拖动
	do
		local dragging, dragStart, startPos = false, nil, nil
		topbar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				dragStart = input.Position
				startPos = root.Position
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local delta = input.Position - dragStart
				root.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X,
					startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end)
	end

	-- ================= 侧边栏 =================
	local sidebar = mk("Frame", {
		BackgroundColor3 = T.Card, BorderSizePixel = 0,
		Size = UDim2.new(0, 188, 1, -48), Position = UDim2.new(0, 0, 0, 48), Parent = root,
	})
	mk("Frame", {BackgroundColor3 = T.Line, BorderSizePixel = 0,
		Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -1, 0, 0), Parent = sidebar})

	local content = mk("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, -188, 1, -48),
		Position = UDim2.new(0, 188, 0, 48), ClipsDescendants = true, Parent = root,
	})

	local tabs = {
		{id = "grid",     name = "主面板"},
		{id = "cursor",   name = "按钮"},
		{id = "sliders",  name = "滑块"},
		{id = "list",     name = "下拉式"},
		{id = "pen",      name = "输入框"},
		{id = "tag",      name = "标签"},
		{id = "keyboard", name = "按键绑定"},
		{id = "palette",  name = "调色"},
		{id = "bell",     name = "通知"},
		{id = "gear",     name = "设置"},
	}

	local tabBtns = {}
	local currentTab = 0

	local pill = mk("Frame", {
		BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.new(1, -16, 0, 40), Position = UDim2.new(0, 8, 0, 62), Parent = sidebar,
	})
	local pillAccent = mk("Frame", {BackgroundColor3 = T.Accent, BorderSizePixel = 0,
		Size = UDim2.new(0, 3, 0, 18), Position = UDim2.new(0, 0, 0.5, -9), Parent = pill})
	round(pillAccent, 2)

	mk("UIListLayout", {Padding = UDim.new(0, 2), Parent = sidebar})
	pad(sidebar, 0, 62, 0, 8)

	for i, tab in ipairs(tabs) do
		local btn = mk("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			Size = UDim2.new(1, -16, 0, 40), Position = UDim2.new(0, 8, 0, 0),
			Parent = sidebar, LayoutOrder = i,
		})
		local num = mk("TextLabel", {
			BackgroundTransparency = 1, Text = string.format("%02d", i), Font = Enum.Font.GothamBold, TextSize = 10,
			TextColor3 = T.TextFaint, Position = UDim2.new(0, 14, 0, 0), Size = UDim2.new(0, 20, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = btn,
		})
		local lb = mk("TextLabel", {
			BackgroundTransparency = 1, Text = tab.name, Font = Enum.Font.Gotham, TextSize = 13,
			TextColor3 = T.TextDim, Position = UDim2.new(0, 40, 0, 0), Size = UDim2.new(1, -46, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = btn,
		})
		tabBtns[i] = {btn = btn, label = lb}
		btn.MouseEnter:Connect(function()
			if currentTab ~= i then tween(lb, 0.15, {TextColor3 = T.Text}) end
		end)
		btn.MouseLeave:Connect(function()
			if currentTab ~= i then tween(lb, 0.2, {TextColor3 = T.TextDim}) end
		end)
		btn.MouseButton1Click:Connect(function()
			switchTab(i)
		end)
	end

	-- ================= 页面 =================
	local pages = {}

	local function makePage(index)
		local page = mk("Frame", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
			Position = UDim2.new(0, 0, 0, 0), Visible = false, Parent = content,
		})
		mk("UIListLayout", {Padding = UDim.new(0, 12),
			HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = page})
		pad(page, 16, 14, 16, 14)
		pages[index] = page
		return page
	end

	local function section(page, height, titleText)
		local card = mk("Frame", {
			BackgroundColor3 = T.Card, BorderSizePixel = 0,
			Size = UDim2.new(1, -8, 0, height), Parent = page,
		})
		round(card, 8)
		outline(card, T.Line, 1)
		local inner = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = card})
		pad(inner, 14, 12, 14, 12)
		if titleText then
			label(inner, titleText, 10, T.TextFaint, true)
			mk("Frame", {BackgroundColor3 = T.Line, BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 0, 24), Parent = inner})
			local body = mk("Frame", {BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 1, -30), Position = UDim2.new(0, 0, 0, 30), Parent = inner})
			return card, body
		end
		return card, inner
	end

	-- ================= 组件 =================
	local function button(parent, text, opts)
		opts = opts or {}
		local h = opts.height or 36
		local color = opts.color or T.CardHi
		local btn = mk("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = color,
			Size = UDim2.new(opts.width or 0, opts.wOff or 0, 0, h), Parent = parent,
		})
		round(btn, 6)
		outline(btn, opts.stroke or T.Line, 1)
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = text, Font = Enum.Font.GothamBold, TextSize = 13,
			TextColor3 = opts.txtColor or T.Text, Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center, Parent = btn,
		})
		local baseSize = btn.Size
		press(btn, UDim2.new(baseSize.X.Scale, baseSize.X.Offset - 6, 0, h - 4), baseSize)
		if not opts.flat then
			hover(btn, color, opts.hiColor or T.CardTop)
		end
		return btn
	end

	local function toggle(parent, text, default, callback)
		local state = default or false
		local holder = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), Parent = parent})
		label(holder, text, 13, T.Text, false)
		local track = mk("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = state and T.Accent or T.CardTop,
			Size = UDim2.fromOffset(42, 22), Position = UDim2.new(1, -42, 0.5, -11), Parent = holder,
		})
		round(track, 999)
		outline(track, T.Line, 1)
		local knob = mk("Frame", {
			BackgroundColor3 = state and Color3.fromRGB(255, 255, 255) or T.TextDim, BorderSizePixel = 0,
			Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = state and UDim2.new(1, -11, 0.5, 0) or UDim2.new(0, 11, 0.5, 0), Parent = track,
		})
		round(knob, 999)
		local function set(s, silent)
			state = s
			tween(track, 0.25, {BackgroundColor3 = s and T.Accent or T.CardTop})
			tween(knob, 0.28, {Position = s and UDim2.new(1, -11, 0.5, 0) or UDim2.new(0, 11, 0.5, 0)}, Enum.EasingStyle.Back)
			tween(knob, 0.25, {BackgroundColor3 = s and Color3.fromRGB(255, 255, 255) or T.TextDim})
			if not silent and callback then callback(s) end
		end
		track.MouseButton1Click:Connect(function() set(not state) end)
		return {set = set, get = function() return state end}
	end

	local function slider(parent, text, min, max, default, suffix, callback)
		local holder = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 44), Parent = parent})
		label(holder, text, 13, T.Text, false)
		local valLabel = mk("TextLabel", {
			BackgroundTransparency = 1, Text = tostring(default) .. (suffix or ""),
			Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = T.Accent,
			Position = UDim2.new(1, -80, 0, 0), Size = UDim2.new(0, 80, 0, 18),
			TextXAlignment = Enum.TextXAlignment.Right, Parent = holder,
		})
		local bar = mk("Frame", {
			BackgroundColor3 = T.CardTop, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 6), Position = UDim2.new(0, 0, 0, 30), Parent = holder,
		})
		round(bar, 999)
		local pct0 = (default - min) / (max - min)
		local fill = mk("Frame", {BackgroundColor3 = T.Accent, BorderSizePixel = 0,
			Size = UDim2.new(pct0, 0, 1, 0), Parent = bar})
		round(fill, 999)
		local thumb = mk("Frame", {
			BackgroundColor3 = Color3.fromRGB(255, 255, 255), BorderSizePixel = 0,
			Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(pct0, 0, 0.5, 0), Parent = bar,
		})
		round(thumb, 999)
		local value = default
		local function setFromX(x)
			local pct = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
			value = math.floor(min + (max - min) * pct + 0.5)
			fill.Size = UDim2.new(pct, 0, 1, 0)
			thumb.Position = UDim2.new(pct, 0, 0.5, 0)
			valLabel.Text = tostring(value) .. (suffix or "")
			if callback then callback(value) end
		end
		local down = false
		bar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				down = true
				setFromX(input.Position.X)
				tween(thumb, 0.12, {Size = UDim2.fromOffset(18, 18)})
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if down and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				setFromX(input.Position.X)
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				down = false
				tween(thumb, 0.15, {Size = UDim2.fromOffset(14, 14)})
			end
		end)
		thumb.MouseEnter:Connect(function()
			if not down then tween(thumb, 0.12, {Size = UDim2.fromOffset(17, 17)}) end
		end)
		thumb.MouseLeave:Connect(function()
			if not down then tween(thumb, 0.15, {Size = UDim2.fromOffset(14, 14)}) end
		end)
		return {get = function() return value end}
	end

	local function dropdown(parent, text, options, default, callback)
		local holder = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40),
			ZIndex = 10, Parent = parent})
		label(holder, text, 13, T.Text, false)
		local open = false
		local chosen = default or options[1]
		local head = mk("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = T.CardTop,
			Size = UDim2.new(1, 0, 0, 34), Position = UDim2.new(0, 0, 0, 0), ZIndex = 2, Parent = holder,
		})
		round(head, 6)
		outline(head, T.Line, 1)
		local headLabel = mk("TextLabel", {
			BackgroundTransparency = 1, Text = tostring(chosen), Font = Enum.Font.Gotham, TextSize = 13,
			TextColor3 = T.Text, Position = UDim2.new(0, 12, 0, 0), Size = UDim2.new(1, -40, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3, Parent = head,
		})
		local chevL = mk("Frame", {BackgroundColor3 = T.TextDim, BorderSizePixel = 0,
			Size = UDim2.fromOffset(8, 2), Position = UDim2.new(1, -22, 0.5, -1), Rotation = 45, ZIndex = 3, Parent = head})
		local chevR = mk("Frame", {BackgroundColor3 = T.TextDim, BorderSizePixel = 0,
			Size = UDim2.fromOffset(8, 2), Position = UDim2.new(1, -18, 0.5, -1), Rotation = -45, ZIndex = 3, Parent = head})
		local listFrame = mk("Frame", {
			BackgroundColor3 = T.CardHi, BorderSizePixel = 0, ClipsDescendants = true,
			Size = UDim2.new(1, 0, 0, 0), Position = UDim2.new(0, 0, 0, 36), ZIndex = 2, Parent = holder,
		})
		round(listFrame, 6)
		outline(listFrame, T.Line, 1)
		mk("UIListLayout", {Padding = UDim.new(0, 2), Parent = listFrame})
		pad(listFrame, 4, 4, 4, 4)
		for idx, opt in ipairs(options) do
			local item = mk("TextButton", {
				Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 28), ZIndex = 3, Parent = listFrame, LayoutOrder = idx,
			})
			round(item, 7)
			mk("TextLabel", {
				BackgroundTransparency = 1, Text = tostring(opt), Font = Enum.Font.Gotham, TextSize = 12,
				TextColor3 = T.TextDim, Position = UDim2.new(0, 10, 0, 0), Size = UDim2.new(1, -16, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = item,
			})
			item.MouseEnter:Connect(function()
				tween(item, 0.12, {BackgroundTransparency = 0.9, BackgroundColor3 = T.CardTop})
			end)
			item.MouseLeave:Connect(function()
				tween(item, 0.15, {BackgroundTransparency = 1})
			end)
			item.MouseButton1Click:Connect(function()
				chosen = opt
				headLabel.Text = tostring(opt)
				open = false
				tween(listFrame, 0.25, {Size = UDim2.new(1, 0, 0, 0)})
				tween(chevL, 0.25, {Rotation = 45})
				tween(chevR, 0.25, {Rotation = -45})
				if callback then callback(opt) end
			end)
		end
		head.MouseButton1Click:Connect(function()
			open = not open
			if open then
				tween(listFrame, 0.3, {Size = UDim2.new(1, 0, 0, #options * 30 + 8)})
				tween(chevL, 0.25, {Rotation = -45})
				tween(chevR, 0.25, {Rotation = 45})
			else
				tween(listFrame, 0.25, {Size = UDim2.new(1, 0, 0, 0)})
				tween(chevL, 0.25, {Rotation = 45})
				tween(chevR, 0.25, {Rotation = -45})
			end
		end)
		return {get = function() return chosen end}
	end

	local function textInput(parent, text, placeholder)
		local holder = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 52), Parent = parent})
		label(holder, text, 13, T.Text, false)
		local box = mk("TextBox", {
			BackgroundColor3 = T.CardTop, Text = "", PlaceholderText = placeholder or "请输入内容",
			PlaceholderColor3 = T.TextFaint, Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = T.Text,
			Size = UDim2.new(1, 0, 0, 32), Position = UDim2.new(0, 0, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, Parent = holder,
		})
		round(box, 6)
		local st = outline(box, T.Line, 1)
		pad(box, 12, 0, 12, 0)
		box.Focused:Connect(function()
			tween(st, 0.18, {Color = T.Accent, Thickness = 1.5})
		end)
		box.FocusLost:Connect(function()
			tween(st, 0.25, {Color = T.Line, Thickness = 1})
		end)
		return box
	end

	local function keybind(parent, text, defaultKey, callback)
		local holder = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), Parent = parent})
		label(holder, text, 13, T.Text, false)
		local listening = false
		local btn = mk("TextButton", {
			Text = defaultKey or "无", AutoButtonColor = false, Font = Enum.Font.GothamBold, TextSize = 12,
			TextColor3 = T.Text, BackgroundColor3 = T.CardTop,
			Size = UDim2.fromOffset(90, 26), Position = UDim2.new(1, -90, 0.5, -13), Parent = holder,
		})
		round(btn, 7)
		local st = outline(btn, T.Line, 1)
		btn.MouseButton1Click:Connect(function()
			if listening then return end
			listening = true
			btn.Text = "按下按键"
			task.spawn(function()
				while listening do
					tween(st, 0.5, {Color = T.Accent, Transparency = 0.2})
					task.wait(0.5)
					if not listening then break end
					tween(st, 0.5, {Color = T.Line, Transparency = 0})
					task.wait(0.5)
				end
			end)
		end)
		UserInputService.InputBegan:Connect(function(input, processed)
			if listening and not processed and input.UserInputType == Enum.UserInputType.Keyboard then
				listening = false
				local keyName = input.KeyCode.Name
				btn.Text = keyName
				tween(st, 0.2, {Color = T.Line, Transparency = 0})
				if callback then callback(keyName) end
			end
		end)
		return btn
	end

	local function colorPicker(parent, text, default)
		local holder = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 128), Parent = parent})
		label(holder, text, 13, T.Text, false)
		local hue, sat, val = 0.6, 0.7, 0.9
		if default then
			local h, s, v = default:ToHSV()
			hue, sat, val = h, s, v
		end
		local sv = mk("Frame", {BackgroundColor3 = Color3.fromRGB(255, 255, 255), BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 62), Position = UDim2.new(0, 0, 0, 22), Parent = holder})
		round(sv, 8)
		outline(sv, T.Line, 1)
		local svGrad = mk("UIGradient", {Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromHSV(hue, 1, 1)), Parent = sv})
		local svDark = mk("Frame", {BackgroundColor3 = Color3.fromRGB(0, 0, 0), BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1), Parent = sv})
		round(svDark, 8)
		mk("UIGradient", {Rotation = 90,
			Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0)}),
			Parent = svDark})
		local svThumb = mk("Frame", {
			BackgroundColor3 = Color3.fromHSV(hue, sat, val), BorderSizePixel = 0,
			Size = UDim2.fromOffset(10, 10), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(sat, 0, 1 - val, 0), ZIndex = 3, Parent = sv,
		})
		round(svThumb, 999)
		outline(svThumb, Color3.fromRGB(255, 255, 255), 2)
		local hueBar = mk("Frame", {BackgroundColor3 = Color3.fromRGB(255, 255, 255), BorderSizePixel = 0,
			Size = UDim2.new(1, -46, 0, 10), Position = UDim2.new(0, 0, 0, 92), Parent = holder})
		round(hueBar, 999)
		mk("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
				ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
				ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0, 255, 255)),
				ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
				ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0)),
			}),
			Parent = hueBar,
		})
		local hueThumb = mk("Frame", {
			BackgroundColor3 = Color3.fromHSV(hue, 1, 1), BorderSizePixel = 0,
			Size = UDim2.fromOffset(8, 16), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(hue, 0, 0.5, 0), ZIndex = 3, Parent = hueBar,
		})
		round(hueThumb, 3)
		outline(hueThumb, Color3.fromRGB(255, 255, 255), 2)
		local preview = mk("Frame", {BackgroundColor3 = Color3.fromHSV(hue, sat, val), BorderSizePixel = 0,
			Size = UDim2.fromOffset(34, 34), Position = UDim2.new(1, -34, 0, 84), Parent = holder})
		round(preview, 8)
		outline(preview, T.Line, 1)
		local function refresh()
			local c = Color3.fromHSV(hue, sat, val)
			preview.BackgroundColor3 = c
			svThumb.BackgroundColor3 = c
			svGrad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromHSV(hue, 1, 1))
		end
		local function setSV(x, y)
			sat = math.clamp((x - sv.AbsolutePosition.X) / math.max(sv.AbsoluteSize.X, 1), 0, 1)
			val = math.clamp(1 - (y - sv.AbsolutePosition.Y) / math.max(sv.AbsoluteSize.Y, 1), 0, 1)
			svThumb.Position = UDim2.new(sat, 0, 1 - val, 0)
			refresh()
		end
		local function setHue(x)
			hue = math.clamp((x - hueBar.AbsolutePosition.X) / math.max(hueBar.AbsoluteSize.X, 1), 0, 1)
			hueThumb.Position = UDim2.new(hue, 0, 0.5, 0)
			refresh()
		end
		local mode = nil
		sv.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				mode = "sv"; setSV(input.Position.X, input.Position.Y)
			end
		end)
		hueBar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				mode = "hue"; setHue(input.Position.X)
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if mode and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				if mode == "sv" then setSV(input.Position.X, input.Position.Y) else setHue(input.Position.X) end
			end
		end)
		UserInputService.InputEnded:Connect(function() mode = nil end)
		return {get = function() return Color3.fromHSV(hue, sat, val) end}
	end

	-- ================= 通知系统 =================
	local notifHolder = mk("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(0, 300, 1, -20),
		Position = UDim2.new(1, -310, 0, 10), Parent = gui,
	})
	mk("UIListLayout", {Padding = UDim.new(0, 10), VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = notifHolder})

	local function notify(title, body, color)
		color = color or T.Accent
		local card = mk("Frame", {
			BackgroundColor3 = T.Card, BorderSizePixel = 0, Size = UDim2.fromOffset(300, 74), Parent = notifHolder,
		})
		round(card, 8)
		outline(card, T.Line, 1)
		local nbar = mk("Frame", {BackgroundColor3 = color, BorderSizePixel = 0,
			Size = UDim2.new(0, 4, 1, -16), Position = UDim2.new(0, 10, 0.5, -8), Parent = card})
		round(nbar, 2)
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = title, Font = Enum.Font.GothamBold, TextSize = 13,
			TextColor3 = T.Text, Position = UDim2.new(0, 26, 0, 12), Size = UDim2.new(1, -40, 0, 16),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = card,
		})
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = body or "", Font = Enum.Font.Gotham, TextSize = 12,
			TextColor3 = T.TextDim, Position = UDim2.new(0, 26, 0, 32), Size = UDim2.new(1, -40, 0, 28),
			TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Parent = card,
		})
		local progBg = mk("Frame", {BackgroundColor3 = T.CardTop, BorderSizePixel = 0,
			Size = UDim2.new(1, -20, 0, 3), Position = UDim2.new(0, 10, 1, -8), Parent = card})
		round(progBg, 2)
		local prog = mk("Frame", {BackgroundColor3 = color, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 1, 0), Parent = progBg})
		round(prog, 2)
		card.Position = UDim2.new(0, 320, 0, 0)
		tween(card, 0.4, {Position = UDim2.new(0, 0, 0, 0)}, Enum.EasingStyle.Back)
		task.delay(3.2, function()
			tween(prog, 0.8, {Size = UDim2.new(0, 0, 1, 0)}, Enum.EasingStyle.Linear)
		end)
		task.delay(4, function()
			tween(card, 0.3, {Position = UDim2.new(0, 320, 0, 0)}, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
			task.wait(0.3)
			card:Destroy()
		end)
	end

	-- ================= 页面切换 =================
	local pagesLast = 0

	function switchTab(index)
		if currentTab == index then return end
		local oldPage = pages[currentTab]
		local newPage = pages[index]
		local oldBtn = tabBtns[currentTab]
		local newBtn = tabBtns[index]
		currentTab = index
		tween(pill, 0.35, {Position = UDim2.new(0, 8, 0, 62 + (index - 1) * 42)}, Enum.EasingStyle.Quint)
		if oldBtn then tween(oldBtn.label, 0.2, {TextColor3 = T.TextDim}) end
		if newBtn then tween(newBtn.label, 0.2, {TextColor3 = T.Text}) end
		local dir = index > pagesLast and 1 or -1
		pagesLast = index
		if oldPage and oldPage.Visible then
			tween(oldPage, 0.22, {Position = UDim2.new(0, -30 * dir, 0, 0)}, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
			oldPage.Visible = false
		end
		newPage.Position = UDim2.new(0, 30 * dir, 0, 0)
		newPage.Visible = true
		tween(newPage, 0.3, {Position = UDim2.new(0, 0, 0, 0)}, Enum.EasingStyle.Quint)
	end

	-- ================= 内容：主面板 =================
	do
		local page = makePage(1)
		local card, body = section(page, 120)
		local avatar = mk("ImageLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromOffset(72, 72),
			Position = UDim2.new(0, 4, 0.5, -36), Parent = body,
		})
		round(avatar, 999)
		outline(avatar, T.Accent, 2)
		task.spawn(function()
			local ok, thumb = pcall(function()
				return player:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
			end)
			if ok and thumb then avatar.Image = thumb end
		end)
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "欢迎回来，" .. player.Name, Font = Enum.Font.GothamBold, TextSize = 17,
			TextColor3 = T.Text, Position = UDim2.new(0, 92, 0, 18), Size = UDim2.new(1, -100, 0, 22),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = body,
		})
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "这是一次零基础重绘的界面外壳，全部控件只改界面本身。",
			Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = T.TextDim,
			Position = UDim2.new(0, 92, 0, 44), Size = UDim2.new(1, -100, 0, 30),
			TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Parent = body,
		})
		local chip = mk("Frame", {BackgroundColor3 = T.CardTop, BorderSizePixel = 0,
			Size = UDim2.fromOffset(88, 22), Position = UDim2.new(0, 92, 0, 76), Parent = body})
		round(chip, 999)
		outline(chip, T.Line, 1)
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "v9 质感版", Font = Enum.Font.GothamBold, TextSize = 11,
			TextColor3 = T.Accent, Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center, Parent = chip,
		})
		local stats = {
			{t = "界面元素", v = "120+", c = T.Accent},
			{t = "动画曲线", v = "Quint", c = T.Good},
			{t = "特殊字符", v = "0", c = T.Warn},
		}
		for _, s in ipairs(stats) do
			local sc = mk("Frame", {
				BackgroundColor3 = T.Card, BorderSizePixel = 0,
				Size = UDim2.new(1, -8, 0, 84), Parent = page,
			})
			round(sc, 12)
			outline(sc, T.Line, 1)
			local sbar = mk("Frame", {BackgroundColor3 = s.c, BorderSizePixel = 0,
				Size = UDim2.new(0, 3, 0, 40), Position = UDim2.new(0, 14, 0.5, -20), Parent = sc})
			round(sbar, 2)
			mk("TextLabel", {
				BackgroundTransparency = 1, Text = s.t, Font = Enum.Font.Gotham, TextSize = 12,
				TextColor3 = T.TextFaint, Position = UDim2.new(0, 30, 0, 20), Size = UDim2.new(1, -40, 0, 16),
				TextXAlignment = Enum.TextXAlignment.Left, Parent = sc,
			})
			mk("TextLabel", {
				BackgroundTransparency = 1, Text = s.v, Font = Enum.Font.GothamBold, TextSize = 22,
				TextColor3 = T.Text, Position = UDim2.new(0, 30, 0, 40), Size = UDim2.new(1, -40, 0, 26),
				TextXAlignment = Enum.TextXAlignment.Left, Parent = sc,
			})
		end
	end

	-- ================= 内容：按钮 =================
	do
		local page = makePage(2)
		local card, body = section(page, 170, "常规按钮")
		local row = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Parent = body})
		mk("UIListLayout", {Padding = UDim.new(0, 10), FillDirection = Enum.FillDirection.Horizontal, Parent = row})
		local b1 = button(row, "主要操作", {width = 0.34, color = T.Accent, txtColor = Color3.fromRGB(12, 14, 20), stroke = T.Accent, hiColor = T.Accent})
		b1.LayoutOrder = 1
		local b2 = button(row, "次要操作", {width = 0.34})
		b2.LayoutOrder = 2
		local b3 = button(row, "危险操作", {width = 0.28, color = T.CardHi, txtColor = T.Bad, stroke = T.Bad})
		b3.LayoutOrder = 3
		b1.MouseButton1Click:Connect(function() notify("已点击", "主要操作被触发（仅界面反馈）", T.Accent) end)
		b2.MouseButton1Click:Connect(function() notify("已点击", "次要操作被触发（仅界面反馈）", T.Good) end)
		b3.MouseButton1Click:Connect(function() notify("已点击", "危险操作被触发（仅界面反馈）", T.Bad) end)

		local card2, body2 = section(page, 120, "图标按钮")
		local row2 = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Parent = body2})
		mk("UIListLayout", {Padding = UDim.new(0, 12), FillDirection = Enum.FillDirection.Horizontal, Parent = row2})
		for idx, ic in ipairs({"grid", "bell", "palette", "gear"}) do
			local ib = mk("TextButton", {Text = "", AutoButtonColor = false, BackgroundColor3 = T.CardTop,
				Size = UDim2.fromOffset(44, 44), Parent = row2, LayoutOrder = idx})
			round(ib, 10)
			outline(ib, T.Line, 1)
			local ih = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.fromOffset(20, 20),
				Position = UDim2.new(0.5, -10, 0.5, -10), Parent = ib})
			drawIcon(ic, ih, T.TextDim)
			ib.MouseEnter:Connect(function()
				tween(ib, 0.15, {BackgroundColor3 = T.CardTop})
				for _, f in ipairs(ih:GetDescendants()) do
					if f:IsA("Frame") and f.BackgroundColor3 ~= T.Card then
						tween(f, 0.15, {BackgroundColor3 = T.Accent})
					end
				end
			end)
			ib.MouseLeave:Connect(function()
				for _, f in ipairs(ih:GetDescendants()) do
					if f:IsA("Frame") and f.BackgroundColor3 ~= T.Card then
						tween(f, 0.2, {BackgroundColor3 = T.TextDim})
					end
				end
			end)
			press(ib, UDim2.fromOffset(40, 40), UDim2.fromOffset(44, 44))
		end
	end

	-- ================= 内容：滑块 =================
	do
		local page = makePage(3)
		local card, body = section(page, 160, "数值滑块")
		slider(body, "界面透明度", 0, 100, 60, "%", function(v)
			root.BackgroundTransparency = (1 - v / 100) * 0.6
		end)
		slider(body, "动画速度", 1, 10, 6, " 档", nil)

		local card2, body2 = section(page, 120, "说明")
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "拖动圆点调整数值，松手后自动取整。滑块只改变界面显示，不影响任何游戏内容。",
			Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = T.TextDim, TextWrapped = true,
			Size = UDim2.new(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top, Parent = body2,
		})
	end

	-- ================= 内容：下拉式 =================
	do
		local page = makePage(4)
		local card, body = section(page, 130, "下拉选择")
		dropdown(body, "界面主题", {"深空黑", "石墨灰", "曜石蓝", "暗夜绿"}, "深空黑", function(v)
			notify("主题切换", "已选择：" .. v .. "（仅界面演示）", T.Accent)
		end)
		local card2, body2 = section(page, 130, "多选项")
		dropdown(body2, "演示选项", {"方案一", "方案二", "方案三", "方案四", "方案五"}, "方案一", nil)
	end

	-- ================= 内容：输入框 =================
	do
		local page = makePage(5)
		local card, body = section(page, 170, "文本输入")
		textInput(body, "昵称", "输入昵称")
		textInput(body, "备注", "输入备注")
		local card2, body2 = section(page, 110, "说明")
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "点击输入框时边框会亮起主题色，失焦后恢复。内容只在本地显示。",
			Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = T.TextDim, TextWrapped = true,
			Size = UDim2.new(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top, Parent = body2,
		})
	end

	-- ================= 内容：标签 =================
	do
		local page = makePage(6)
		local card, body = section(page, 150, "状态标签")
		local tagsData = {
			{t = "稳定", c = T.Good}, {t = "测试中", c = T.Warn}, {t = "已停用", c = T.Bad},
			{t = "实验性", c = T.Purple}, {t = "热门", c = T.Orange},
		}
		local row = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Parent = body})
		mk("UIListLayout", {Padding = UDim.new(0, 8), FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center, Parent = row})
		for idx, tg in ipairs(tagsData) do
			local chip2 = mk("TextButton", {Text = "", AutoButtonColor = false, BackgroundColor3 = T.CardTop,
				Size = UDim2.fromOffset(78, 28), Parent = row, LayoutOrder = idx})
			round(chip2, 999)
			outline(chip2, tg.c, 1)
			mk("TextLabel", {
				BackgroundTransparency = 1, Text = tg.t, Font = Enum.Font.GothamBold, TextSize = 12,
				TextColor3 = tg.c, Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center, Parent = chip2,
			})
			press(chip2, UDim2.fromOffset(74, 26), UDim2.fromOffset(78, 28))
		end
		local card2, body2 = section(page, 110, "分隔线")
		mk("Frame", {BackgroundColor3 = T.Line, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 0.4, 0), Parent = body2})
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "细线分隔，保持扁平克制。", Font = Enum.Font.Gotham, TextSize = 12,
			TextColor3 = T.TextFaint, Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 0.4, 12),
			TextXAlignment = Enum.TextXAlignment.Center, Parent = body2,
		})
	end

	-- ================= 内容：按键绑定 =================
	do
		local page = makePage(7)
		local card, body = section(page, 170, "按键绑定")
		keybind(body, "开关界面", "RightShift", function(k)
			notify("绑定更新", "开关界面已绑定为 " .. k, T.Accent)
		end)
		keybind(body, "演示功能", "F", function(k)
			notify("绑定更新", "演示功能已绑定为 " .. k, T.Good)
		end)
		local card2, body2 = section(page, 110, "说明")
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "点击右侧按键名进入监听状态，边框呼吸闪烁，再按任意键完成绑定。",
			Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = T.TextDim, TextWrapped = true,
			Size = UDim2.new(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top, Parent = body2,
		})
	end

	-- ================= 内容：调色 =================
	do
		local page = makePage(8)
		local card, body = section(page, 200, "颜色选择器")
		colorPicker(body, "主题色", cfg.Accent)
		local card2, body2 = section(page, 110, "说明")
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "左侧大区域选深浅，下方色相条选色相，右下角实时预览。全部纯界面实现。",
			Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = T.TextDim, TextWrapped = true,
			Size = UDim2.new(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top, Parent = body2,
		})
	end

	-- ================= 内容：通知 =================
	do
		local page = makePage(9)
		local card, body = section(page, 180, "触发通知")
		local row = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Parent = body})
		mk("UIListLayout", {Padding = UDim.new(0, 10), FillDirection = Enum.FillDirection.Horizontal, Parent = row})
		local n1 = button(row, "普通", {width = 0.3})
		n1.LayoutOrder = 1
		n1.MouseButton1Click:Connect(function()
			notify("提示", "这是一条普通通知，右下角堆叠显示。", T.Accent)
		end)
		local n2 = button(row, "成功", {width = 0.3, color = T.CardHi, txtColor = T.Good, stroke = T.Good})
		n2.LayoutOrder = 2
		n2.MouseButton1Click:Connect(function()
			notify("成功", "操作已完成（仅界面演示）。", T.Good)
		end)
		local n3 = button(row, "警告", {width = 0.3, color = T.CardHi, txtColor = T.Warn, stroke = T.Warn})
		n3.LayoutOrder = 3
		n3.MouseButton1Click:Connect(function()
			notify("警告", "这是一条警告通知（仅界面演示）。", T.Warn)
		end)
		local card2, body2 = section(page, 110, "说明")
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "通知从右侧弹簧滑入，底部进度条走完后自动滑出，可多条堆叠。",
			Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = T.TextDim, TextWrapped = true,
			Size = UDim2.new(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top, Parent = body2,
		})
	end

	-- ================= 内容：设置 =================
	do
		local page = makePage(10)
		local card, body = section(page, 150, "主题色")
		local accents = {
			Color3.fromRGB(110, 168, 254), Color3.fromRGB(60, 210, 130),
			Color3.fromRGB(178, 132, 255), Color3.fromRGB(255, 150, 80), Color3.fromRGB(255, 92, 92),
		}
		local row = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Parent = body})
		mk("UIListLayout", {Padding = UDim.new(0, 10), FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center, Parent = row})
		for idx, c in ipairs(accents) do
			local sw = mk("TextButton", {Text = "", AutoButtonColor = false, BackgroundColor3 = c,
				Size = UDim2.fromOffset(32, 32), Parent = row, LayoutOrder = idx})
			round(sw, 999)
			outline(sw, T.Line, 1)
			sw.MouseButton1Click:Connect(function()
				cfg.Accent = c
				pillAccent.BackgroundColor3 = c
				brand.BackgroundColor3 = c
				notify("主题色", "已切换主题色（仅界面演示）", c)
			end)
			press(sw, UDim2.fromOffset(28, 28), UDim2.fromOffset(32, 32))
		end
		local card2, body2 = section(page, 130, "开关")
		toggle(body2, "界面动画", true, function(v)
			notify("动画", v and "动画已开启（仅界面演示）" or "动画已关闭（仅界面演示）", T.Accent)
		end)
	end

	-- ================= 开关逻辑 =================
	local windowVisible = true
	local function showWindow()
		root.Visible = true
		fit()
		root.Size = UDim2.fromOffset(fitW * 0.9, fitH * 0.9)
		root.BackgroundTransparency = 1
		tween(root, 0.35, {BackgroundTransparency = 0, Size = UDim2.fromOffset(fitW, fitH)}, Enum.EasingStyle.Back)
	end
	local function hideWindow()
		tween(root, 0.2, {BackgroundTransparency = 1}, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		task.wait(0.2)
		root.Visible = false
	end
	local function toggleWindow()
		if windowVisible then hideWindow() else showWindow() end
		windowVisible = not windowVisible
	end

	fab.MouseButton1Click:Connect(toggleWindow)
	closeBtn.MouseButton1Click:Connect(function()
		if windowVisible then
			hideWindow()
			windowVisible = false
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then return end
		if input.KeyCode == cfg.ToggleKey then
			toggleWindow()
		end
	end)

	-- ================= 启动 =================
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(cfg.WinW * 0.9, cfg.WinH * 0.9)
	task.wait(0.05)
	tween(root, 0.4, {BackgroundTransparency = 0, Size = UDim2.fromOffset(cfg.WinW, cfg.WinH)}, Enum.EasingStyle.Back)
	switchTab(1)
	notify("AT 脚本", "界面外壳 v9 加载完成，按 RightShift 开合。", T.Accent)
end)

-- ================= 出错兜底：屏幕上直接显示原因 =================
if not buildOk then
	local errText = tostring(buildErr)
	warn("[AT 脚本] 界面加载失败：" .. errText)
	local eg = Instance.new("ScreenGui")
	eg.Name = "AT_UI_Error"
	eg.ResetOnSpawn = false
	eg.Parent = player:WaitForChild("PlayerGui")
	local box = Instance.new("Frame")
	box.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	box.BorderSizePixel = 0
	box.Size = UDim2.new(0, 420, 0, 120)
	box.Position = UDim2.new(0.5, -210, 0.5, -60)
	box.Parent = eg
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = box
	local t1 = Instance.new("TextLabel")
	t1.BackgroundTransparency = 1
	t1.Text = "AT 界面加载失败"
	t1.Font = Enum.Font.GothamBold
	t1.TextSize = 15
	t1.TextColor3 = Color3.fromRGB(255, 92, 92)
	t1.Size = UDim2.new(1, -24, 0, 20)
	t1.Position = UDim2.new(0, 12, 0, 12)
	t1.TextXAlignment = Enum.TextXAlignment.Left
	t1.Parent = box
	local t2 = Instance.new("TextLabel")
	t2.BackgroundTransparency = 1
	t2.Text = errText
	t2.Font = Enum.Font.Gotham
	t2.TextSize = 11
	t2.TextColor3 = Color3.fromRGB(160, 160, 170)
	t2.TextWrapped = true
	t2.Size = UDim2.new(1, -24, 1, -48)
	t2.Position = UDim2.new(0, 12, 0, 38)
	t2.TextXAlignment = Enum.TextXAlignment.Left
	t2.TextYAlignment = Enum.TextYAlignment.Top
	t2.Parent = box
end
