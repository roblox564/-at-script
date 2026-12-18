--[[
	AT 脚本 · 纯界面外壳 v13（科幻主控版）
	=========================================================
	声明：这只是一个界面外壳。所有按钮、开关、滑块都只改变界面本身，
	不包含任何注入、脚本执行或游戏修改功能。仅用于界面设计练习与展示。

	v13 按反馈全面放开：
	- 渐变：深空藏蓝渐变背景、青紫渐变 LOGO 文字和按钮
	- 动画：页签淡入、开关滑动、通知滑入滑出、悬停描边过渡
	- 图标：左侧菜单每项配 Frame 手绘几何小图标
	- 玻璃卡片：半透明深蓝 + 浅描边，科幻主控台质感
	=========================================================
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

-- ================= 配置 =================
local cfg = {
	Title = "AT SCRIPT",
	SubTitle = "INTERFACE SHELL",
	ToggleKey = Enum.KeyCode.RightShift,
}

-- ================= 主题 =================
local T = {
	BgTop     = Color3.fromRGB(7, 11, 22),
	BgBottom  = Color3.fromRGB(16, 24, 48),
	Glass     = Color3.fromRGB(20, 28, 52),
	GlassHi   = Color3.fromRGB(30, 42, 78),
	Stroke    = Color3.fromRGB(60, 80, 130),
	Text      = Color3.fromRGB(230, 240, 255),
	TextDim   = Color3.fromRGB(140, 155, 190),
	TextFaint = Color3.fromRGB(90, 105, 140),
	Accent    = Color3.fromRGB(0, 212, 255),
	Accent2   = Color3.fromRGB(123, 92, 255),
	Good      = Color3.fromRGB(46, 220, 150),
	Bad       = Color3.fromRGB(255, 92, 110),
	Warn      = Color3.fromRGB(255, 190, 80),
}

-- ================= 工具 =================
local function mk(class, props)
	local obj = Instance.new(class)
	for k, v in pairs(props) do
		obj[k] = v
	end
	return obj
end

local function round(obj, r)
	mk("UICorner", {CornerRadius = UDim.new(0, r), Parent = obj})
end

local function outline(obj, color, thickness)
	return mk("UIStroke", {Color = color, Thickness = thickness, Parent = obj})
end

local function gradient(obj, c1, c2, rot)
	return mk("UIGradient", {
		Color = ColorSequence.new(c1, c2),
		Rotation = rot or 0,
		Parent = obj,
	})
end

local function pad(parent, l, t, r, b)
	mk("UIPadding", {
		PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t),
		PaddingRight = UDim.new(0, r), PaddingBottom = UDim.new(0, b), Parent = parent,
	})
end

local function tw(obj, props, dur)
	local t = TweenService:Create(obj, TweenInfo.new(dur or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	t:Play()
	return t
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

	-- 悬浮圆钮（青紫渐变，AT 字样）
	local fab = mk("TextButton", {
		Name = "Fab", Text = "AT", AutoButtonColor = false,
		Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255), Size = UDim2.fromOffset(46, 46),
		Position = UDim2.new(1, -66, 1, -66), Parent = gui,
	})
	round(fab, 999)
	gradient(fab, T.Accent, T.Accent2, 45)

	-- 全屏主菜单（深空渐变背景）
	local root = mk("Frame", {
		Name = "Root", BackgroundColor3 = T.BgTop, BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0), Parent = gui,
	})
	local bgGrad = gradient(root, T.BgTop, T.BgBottom, 100)

	-- 背景渐变缓慢旋转（唯一的循环动画）
	task.spawn(function()
		while root.Parent do
			local t = TweenService:Create(bgGrad, TweenInfo.new(12, Enum.EasingStyle.Linear), {Rotation = bgGrad.Rotation + 180})
			t:Play()
			t.Completed:Wait()
		end
	end)

	-- 顶部：渐变 LOGO + 版本 + 关闭
	local logo = mk("TextLabel", {
		BackgroundTransparency = 1, Text = cfg.Title, Font = Enum.Font.GothamBold, TextSize = 32,
		TextColor3 = Color3.fromRGB(255, 255, 255), Position = UDim2.new(0, 28, 0, 26), Size = UDim2.new(0, 400, 0, 40),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = root,
	})
	gradient(logo, T.Accent, T.Accent2, 0)
	mk("TextLabel", {
		BackgroundTransparency = 1, Text = cfg.SubTitle, Font = Enum.Font.Gotham, TextSize = 12,
		TextColor3 = T.TextFaint, Position = UDim2.new(0, 30, 0, 68), Size = UDim2.new(0, 400, 0, 16),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = root,
	})
	mk("TextLabel", {
		BackgroundTransparency = 1, Text = "v13", Font = Enum.Font.GothamBold, TextSize = 13,
		TextColor3 = T.Accent, Position = UDim2.new(1, -160, 0, 30), Size = UDim2.new(0, 60, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Right, Parent = root,
	})

	-- 关闭按钮（两条线交叉）
	local closeBtn = mk("TextButton", {Text = "", AutoButtonColor = false, BackgroundColor3 = T.Glass,
		BackgroundTransparency = 0.15, BorderSizePixel = 0, Size = UDim2.fromOffset(30, 30),
		Position = UDim2.new(1, -58, 0, 24), Parent = root})
	round(closeBtn, 6)
	local closeSt = outline(closeBtn, T.Stroke, 1)
	local x1 = mk("Frame", {BackgroundColor3 = T.TextDim, BorderSizePixel = 0,
		Size = UDim2.fromOffset(12, 2), Position = UDim2.new(0.5, -6, 0.5, -1), Rotation = 45, Parent = closeBtn})
	local x2 = mk("Frame", {BackgroundColor3 = T.TextDim, BorderSizePixel = 0,
		Size = UDim2.fromOffset(12, 2), Position = UDim2.new(0.5, -6, 0.5, -1), Rotation = -45, Parent = closeBtn})
	closeBtn.MouseEnter:Connect(function()
		tw(x1, {BackgroundColor3 = T.Bad}, 0.15)
		tw(x2, {BackgroundColor3 = T.Bad}, 0.15)
		tw(closeSt, {Color = T.Bad}, 0.15)
	end)
	closeBtn.MouseLeave:Connect(function()
		tw(x1, {BackgroundColor3 = T.TextDim}, 0.15)
		tw(x2, {BackgroundColor3 = T.TextDim}, 0.15)
		tw(closeSt, {Color = T.Stroke}, 0.15)
	end)

	-- ================= 左侧大字菜单（带手绘图标） =================
	local tabs = {"主面板", "按钮", "滑块", "下拉式", "输入框", "标签", "按键绑定", "通知", "设置"}

	local menuCol = mk("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(0, 280, 1, -128), Position = UDim2.new(0, 28, 0, 128), Parent = root,
	})
	mk("UIListLayout", {Padding = UDim.new(0, 4), Parent = menuCol})

	local tabBtns = {}
	local currentTab = 0

	-- 手绘几何小图标：全部用 Frame 拼
	local function buildIcon(name, holder)
		local parts = {}
		local function part(w, h, x, y, isRound)
			local f = mk("Frame", {BackgroundColor3 = T.TextFaint, BorderSizePixel = 0,
				Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(x, y), Parent = holder})
			if isRound then round(f, 999) end
			table.insert(parts, f)
			return f
		end
		if name == "主面板" then
			part(6, 6, 0, 0); part(6, 6, 10, 0); part(6, 6, 0, 10); part(6, 6, 10, 10)
		elseif name == "按钮" then
			part(16, 6, 0, 5, true)
		elseif name == "滑块" then
			part(16, 2, 0, 2, true); part(16, 2, 0, 7, true); part(16, 2, 0, 12, true)
		elseif name == "下拉式" then
			part(16, 2, 0, 3, true); part(10, 2, 3, 7, true); part(4, 2, 6, 11, true)
		elseif name == "输入框" then
			part(16, 2, 0, 0); part(16, 2, 0, 14); part(2, 14, 0, 1); part(2, 14, 14, 1)
		elseif name == "标签" then
			part(8, 8, 4, 4, true)
		elseif name == "按键绑定" then
			part(10, 10, 3, 3)
		elseif name == "通知" then
			part(2, 16, 3, 0); part(6, 6, 9, 5, true)
		elseif name == "设置" then
			part(6, 6, 5, 5, true); part(4, 4, 6, -1); part(4, 4, 6, 13); part(4, 4, -1, 6); part(4, 4, 13, 6)
		end
		return parts
	end

	for i, name in ipairs(tabs) do
		local btn = mk("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 52), Parent = menuCol, LayoutOrder = i,
		})
		local glow = mk("Frame", {BackgroundColor3 = T.Accent, BackgroundTransparency = 0.65, BorderSizePixel = 0,
			Size = UDim2.new(0, 8, 0, 36), Position = UDim2.new(0, -2, 0.5, -18), Visible = false, Parent = btn})
		round(glow, 4)
		local mark = mk("Frame", {BackgroundColor3 = T.Accent, BorderSizePixel = 0,
			Size = UDim2.new(0, 4, 0, 28), Position = UDim2.new(0, 0, 0.5, -14), Visible = false, Parent = btn})
		round(mark, 2)
		local iconHolder = mk("Frame", {BackgroundTransparency = 1,
			Size = UDim2.fromOffset(18, 18), Position = UDim2.new(0, 14, 0.5, -9), Parent = btn})
		local parts = buildIcon(name, iconHolder)
		local lb = mk("TextLabel", {
			BackgroundTransparency = 1, Text = name, Font = Enum.Font.GothamBold, TextSize = 20,
			TextColor3 = T.TextDim, Position = UDim2.new(0, 44, 0, 0), Size = UDim2.new(1, -44, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = btn,
		})
		tabBtns[i] = {btn = btn, label = lb, mark = mark, glow = glow, parts = parts}
		btn.MouseEnter:Connect(function()
			if currentTab ~= i then
				tw(lb, {TextColor3 = T.Text}, 0.15)
				for _, p in ipairs(parts) do tw(p, {BackgroundColor3 = T.TextDim}, 0.15) end
			end
		end)
		btn.MouseLeave:Connect(function()
			if currentTab ~= i then
				tw(lb, {TextColor3 = T.TextDim}, 0.15)
				for _, p in ipairs(parts) do tw(p, {BackgroundColor3 = T.TextFaint}, 0.15) end
			end
		end)
		btn.MouseButton1Click:Connect(function()
			switchTab(i)
		end)
	end

	-- ================= 右侧内容区 =================
	local content = mk("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -356, 1, -156), Position = UDim2.new(0, 328, 0, 128), Parent = root,
	})
	mk("Frame", {BackgroundColor3 = T.Stroke, BackgroundTransparency = 0.4, BorderSizePixel = 0,
		Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(0, -24, 0, 0), Parent = content})

	local pageTitle = mk("TextLabel", {
		BackgroundTransparency = 1, Text = "", Font = Enum.Font.GothamBold, TextSize = 26,
		TextColor3 = T.Text, Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(1, 0, 0, 36),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = content,
	})

	-- CanvasGroup 承载页面，切换时整体淡入
	local pageHost = mk("CanvasGroup", {
		BackgroundTransparency = 1, GroupTransparency = 0,
		Size = UDim2.new(1, 0, 1, -52), Position = UDim2.new(0, 0, 0, 52), Parent = content,
	})

	local pages = {}

	local function makePage(index)
		local page = mk("Frame", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
			Visible = false, Parent = pageHost,
		})
		mk("UIListLayout", {Padding = UDim.new(0, 12), Parent = page})
		pages[index] = page
		return page
	end

	local function section(page, height, titleText)
		local card = mk("Frame", {
			BackgroundColor3 = T.Glass, BackgroundTransparency = 0.15, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, height), Parent = page,
		})
		round(card, 10)
		outline(card, T.Stroke, 1)
		local inner = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = card})
		pad(inner, 16, 12, 16, 12)
		if titleText then
			mk("TextLabel", {
				BackgroundTransparency = 1, Text = titleText, Font = Enum.Font.GothamBold, TextSize = 12,
				TextColor3 = T.TextFaint, Size = UDim2.new(1, 0, 0, 16),
				TextXAlignment = Enum.TextXAlignment.Left, Parent = inner,
			})
			local body = mk("Frame", {BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 1, -28), Position = UDim2.new(0, 0, 0, 28), Parent = inner})
			return card, body
		end
		return card, inner
	end

	-- ================= 组件 =================
	local function button(parent, text, opts)
		opts = opts or {}
		local h = opts.height or 38
		local color = opts.color or T.GlassHi
		local btn = mk("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = color,
			Size = UDim2.new(opts.width or 0, opts.wOff or 0, 0, h), Parent = parent,
		})
		round(btn, 6)
		local st = outline(btn, T.Stroke, 1)
		if opts.primary then
			btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			gradient(btn, T.Accent, T.Accent2, 0)
		end
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = text, Font = Enum.Font.GothamBold, TextSize = 13,
			TextColor3 = opts.txtColor or T.Text, Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center, Parent = btn,
		})
		btn.MouseEnter:Connect(function()
			tw(st, {Color = opts.primary and Color3.fromRGB(255, 255, 255) or T.Accent, Thickness = 1.5}, 0.15)
		end)
		btn.MouseLeave:Connect(function()
			tw(st, {Color = T.Stroke, Thickness = 1}, 0.15)
		end)
		return btn
	end

	local function toggle(parent, text, default, callback)
		local state = default or false
		local holder = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), Parent = parent})
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = text, Font = Enum.Font.Gotham, TextSize = 13,
			TextColor3 = T.Text, Size = UDim2.new(1, -60, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = holder,
		})
		local track = mk("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = state and T.Accent or T.GlassHi,
			Size = UDim2.fromOffset(42, 22), Position = UDim2.new(1, -42, 0.5, -11), Parent = holder,
		})
		round(track, 999)
		outline(track, T.Stroke, 1)
		local knob = mk("Frame", {
			BackgroundColor3 = state and Color3.fromRGB(255, 255, 255) or T.TextDim, BorderSizePixel = 0,
			Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = state and UDim2.new(1, -11, 0.5, 0) or UDim2.new(0, 11, 0.5, 0), Parent = track,
		})
		round(knob, 999)
		local function set(s, silent)
			state = s
			track.BackgroundColor3 = s and T.Accent or T.GlassHi
			tw(knob, {Position = s and UDim2.new(1, -11, 0.5, 0) or UDim2.new(0, 11, 0.5, 0)}, 0.15)
			knob.BackgroundColor3 = s and Color3.fromRGB(255, 255, 255) or T.TextDim
			if not silent and callback then callback(s) end
		end
		track.MouseButton1Click:Connect(function() set(not state) end)
		return {set = set, get = function() return state end}
	end

	local function slider(parent, text, min, max, default, suffix, callback)
		local holder = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 46), Parent = parent})
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = text, Font = Enum.Font.Gotham, TextSize = 13,
			TextColor3 = T.Text, Size = UDim2.new(1, -90, 0, 18),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = holder,
		})
		local valLabel = mk("TextLabel", {
			BackgroundTransparency = 1, Text = tostring(default) .. (suffix or ""),
			Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = T.Accent,
			Position = UDim2.new(1, -90, 0, 0), Size = UDim2.new(0, 90, 0, 18),
			TextXAlignment = Enum.TextXAlignment.Right, Parent = holder,
		})
		local bar = mk("Frame", {
			BackgroundColor3 = T.GlassHi, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 6), Position = UDim2.new(0, 0, 0, 30), Parent = holder,
		})
		round(bar, 999)
		local pct0 = (default - min) / (max - min)
		local fill = mk("Frame", {BackgroundColor3 = Color3.fromRGB(255, 255, 255), BorderSizePixel = 0,
			Size = UDim2.new(pct0, 0, 1, 0), Parent = bar})
		round(fill, 999)
		gradient(fill, T.Accent, T.Accent2, 0)
		local thumb = mk("Frame", {
			BackgroundColor3 = Color3.fromRGB(255, 255, 255), BorderSizePixel = 0,
			Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(pct0, 0, 0.5, 0), Parent = bar,
		})
		round(thumb, 999)
		outline(thumb, T.Accent, 1)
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
			end
		end)
		return {get = function() return value end}
	end

	local function dropdown(parent, text, options, default, callback)
		local holder = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40),
			ZIndex = 10, Parent = parent})
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = text, Font = Enum.Font.Gotham, TextSize = 13,
			TextColor3 = T.Text, Size = UDim2.new(1, 0, 0, 18),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = holder,
		})
		local open = false
		local chosen = default or options[1]
		local head = mk("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = T.Glass, BackgroundTransparency = 0.15,
			Size = UDim2.new(1, 0, 0, 34), Position = UDim2.new(0, 0, 0, 20), ZIndex = 2, Parent = holder,
		})
		round(head, 6)
		local headSt = outline(head, T.Stroke, 1)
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
			BackgroundColor3 = T.Glass, BackgroundTransparency = 0.05, BorderSizePixel = 0, ClipsDescendants = true,
			Size = UDim2.new(1, 0, 0, 0), Position = UDim2.new(0, 0, 0, 56), ZIndex = 2, Parent = holder,
		})
		round(listFrame, 6)
		outline(listFrame, T.Stroke, 1)
		mk("UIListLayout", {Padding = UDim.new(0, 2), Parent = listFrame})
		pad(listFrame, 4, 4, 4, 4)
		for idx, opt in ipairs(options) do
			local item = mk("TextButton", {
				Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 28), ZIndex = 3, Parent = listFrame, LayoutOrder = idx,
			})
			round(item, 4)
			mk("TextLabel", {
				BackgroundTransparency = 1, Text = tostring(opt), Font = Enum.Font.Gotham, TextSize = 12,
				TextColor3 = T.TextDim, Position = UDim2.new(0, 10, 0, 0), Size = UDim2.new(1, -16, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = item,
			})
			item.MouseEnter:Connect(function()
				item.BackgroundColor3 = T.GlassHi; item.BackgroundTransparency = 0
			end)
			item.MouseLeave:Connect(function()
				item.BackgroundTransparency = 1
			end)
			item.MouseButton1Click:Connect(function()
				chosen = opt
				headLabel.Text = tostring(opt)
				open = false
				listFrame.Size = UDim2.new(1, 0, 0, 0)
				if callback then callback(opt) end
			end)
		end
		head.MouseEnter:Connect(function()
			tw(headSt, {Color = T.Accent}, 0.15)
		end)
		head.MouseLeave:Connect(function()
			tw(headSt, {Color = T.Stroke}, 0.15)
		end)
		head.MouseButton1Click:Connect(function()
			open = not open
			if open then
				listFrame.Size = UDim2.new(1, 0, 0, #options * 30 + 8)
			else
				listFrame.Size = UDim2.new(1, 0, 0, 0)
			end
		end)
		return {get = function() return chosen end}
	end

	local function textInput(parent, text, placeholder)
		local holder = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 56), Parent = parent})
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = text, Font = Enum.Font.Gotham, TextSize = 13,
			TextColor3 = T.Text, Size = UDim2.new(1, 0, 0, 18),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = holder,
		})
		local box = mk("TextBox", {
			BackgroundColor3 = T.Glass, BackgroundTransparency = 0.15, Text = "", PlaceholderText = placeholder or "请输入内容",
			PlaceholderColor3 = T.TextFaint, Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = T.Text,
			Size = UDim2.new(1, 0, 0, 32), Position = UDim2.new(0, 0, 0, 22),
			TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, Parent = holder,
		})
		round(box, 6)
		local st = outline(box, T.Stroke, 1)
		pad(box, 12, 0, 12, 0)
		box.Focused:Connect(function()
			tw(st, {Color = T.Accent, Thickness = 1.5}, 0.15)
		end)
		box.FocusLost:Connect(function()
			tw(st, {Color = T.Stroke, Thickness = 1}, 0.15)
		end)
		return box
	end

	local function keybind(parent, text, defaultKey, callback)
		local holder = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), Parent = parent})
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = text, Font = Enum.Font.Gotham, TextSize = 13,
			TextColor3 = T.Text, Size = UDim2.new(1, -100, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = holder,
		})
		local listening = false
		local btn = mk("TextButton", {
			Text = defaultKey or "无", AutoButtonColor = false, Font = Enum.Font.GothamBold, TextSize = 12,
			TextColor3 = T.Text, BackgroundColor3 = T.GlassHi,
			Size = UDim2.fromOffset(90, 26), Position = UDim2.new(1, -90, 0.5, -13), Parent = holder,
		})
		round(btn, 6)
		local st = outline(btn, T.Stroke, 1)
		btn.MouseButton1Click:Connect(function()
			if listening then return end
			listening = true
			btn.Text = "按下按键"
			tw(st, {Color = T.Accent}, 0.15)
		end)
		UserInputService.InputBegan:Connect(function(input, processed)
			if listening and not processed and input.UserInputType == Enum.UserInputType.Keyboard then
				listening = false
				local keyName = input.KeyCode.Name
				btn.Text = keyName
				tw(st, {Color = T.Stroke}, 0.15)
				if callback then callback(keyName) end
			end
		end)
		return btn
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
		local holderF = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.fromOffset(300, 74), Parent = notifHolder})
		local card = mk("CanvasGroup", {
			BackgroundColor3 = T.Glass, BackgroundTransparency = 0.15, BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(340, 0), Parent = holderF,
		})
		round(card, 10)
		outline(card, T.Stroke, 1)
		tw(card, {Position = UDim2.fromOffset(0, 0)}, 0.25)
		local nbar = mk("Frame", {BackgroundColor3 = Color3.fromRGB(255, 255, 255), BorderSizePixel = 0,
			Size = UDim2.new(0, 4, 1, -16), Position = UDim2.new(0, 10, 0.5, -8), Parent = card})
		round(nbar, 2)
		gradient(nbar, T.Accent, T.Accent2, 90)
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
		task.delay(3.5, function()
			local t = tw(card, {GroupTransparency = 1}, 0.3)
			t.Completed:Wait()
			holderF:Destroy()
		end)
	end

	-- ================= 页面切换 =================
	function switchTab(index)
		if currentTab == index then return end
		local oldBtn = tabBtns[currentTab]
		local newBtn = tabBtns[index]
		if oldBtn then
			oldBtn.mark.Visible = false
			oldBtn.glow.Visible = false
			oldBtn.label.TextColor3 = T.TextDim
			for _, p in ipairs(oldBtn.parts) do tw(p, {BackgroundColor3 = T.TextFaint}, 0.15) end
		end
		currentTab = index
		newBtn.mark.Visible = true
		newBtn.glow.Visible = true
		tw(newBtn.label, {TextColor3 = T.Text}, 0.15)
		for _, p in ipairs(newBtn.parts) do tw(p, {BackgroundColor3 = T.Accent}, 0.15) end
		pageTitle.Text = tabs[index]
		for i, page in pairs(pages) do
			page.Visible = (i == index)
		end
		pageHost.GroupTransparency = 1
		tw(pageHost, {GroupTransparency = 0}, 0.2)
	end

	-- ================= 九个演示页 =================
	do
		-- 1 主面板
		local page = makePage(1)
		local card, body = section(page, 110)
		do
			mk("TextLabel", {
				BackgroundTransparency = 1, Text = "欢迎回来", Font = Enum.Font.GothamBold, TextSize = 18,
				TextColor3 = T.Text, Size = UDim2.new(1, 0, 0, 24),
				TextXAlignment = Enum.TextXAlignment.Left, Parent = body,
			})
			mk("TextLabel", {
				BackgroundTransparency = 1, Text = "这是 v13 科幻主控版界面外壳", Font = Enum.Font.Gotham, TextSize = 13,
				TextColor3 = T.TextDim, Position = UDim2.new(0, 0, 0, 28), Size = UDim2.new(1, 0, 0, 18),
				TextXAlignment = Enum.TextXAlignment.Left, Parent = body,
			})
		end
		local card2, body2 = section(page, 80, "概览")
		local chips = {{"界面元素 120+"}, {"页面 9"}, {"版本 v13"}}
		for i, c in ipairs(chips) do
			local chip = mk("Frame", {
				BackgroundColor3 = T.GlassHi, BorderSizePixel = 0,
				Size = UDim2.new(1/3, -8, 0, 34), Position = UDim2.new((i-1)/3, 4, 0, 4), Parent = body2,
			})
			round(chip, 6)
			outline(chip, T.Stroke, 1)
			mk("TextLabel", {
				BackgroundTransparency = 1, Text = c[1], Font = Enum.Font.Gotham, TextSize = 12,
				TextColor3 = T.TextDim, Size = UDim2.fromScale(1, 1), Parent = chip,
			})
		end

		-- 2 按钮
		local page = makePage(2)
		local card, body = section(page, 120, "常规按钮")
		local b1 = button(body, "主要操作", {width = 0.3, primary = true, txtColor = Color3.fromRGB(255, 255, 255)})
		b1.MouseButton1Click:Connect(function() notify("已点击", "主要操作被触发（仅界面反馈）", T.Accent) end)
		local b2 = button(body, "次要操作", {width = 0.3})
		b2.Position = UDim2.new(0.32, 0, 0, 0)
		b2.MouseButton1Click:Connect(function() notify("已点击", "次要操作被触发（仅界面反馈）", T.Accent) end)
		local b3 = button(body, "危险操作", {width = 0.3, txtColor = T.Bad})
		b3.Position = UDim2.new(0.64, 0, 0, 0)
		b3.MouseButton1Click:Connect(function() notify("已点击", "危险操作被触发（仅界面反馈）", T.Bad) end)
		local card2, body2 = section(page, 70, "说明")
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "悬停时描边亮起青色，带 0.15 秒过渡。", Font = Enum.Font.Gotham, TextSize = 12,
			TextColor3 = T.TextDim, Size = UDim2.new(1, 0, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = body2,
		})

		-- 3 滑块
		local page = makePage(3)
		local card, body = section(page, 130, "数值滑块")
		slider(body, "窗口透明度", 0, 100, 80, "%")
		slider(body, "音量", 0, 200, 100, "")
		local card2, body2 = section(page, 70, "说明")
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "滑块跟手拖动，松手即停。", Font = Enum.Font.Gotham, TextSize = 12,
			TextColor3 = T.TextDim, Size = UDim2.new(1, 0, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = body2,
		})

		-- 4 下拉式
		local page = makePage(4)
		local card, body = section(page, 130, "下拉选择")
		dropdown(body, "主题", {"深空蓝", "星云紫", "极光青"}, "深空蓝", function(v)
			notify("主题切换", "已选择：" .. v .. "（仅界面演示）", T.Accent)
		end)
		local card2, body2 = section(page, 100, "多选项")
		toggle(body2, "选项一", false)
		toggle(body2, "选项二", false)

		-- 5 输入框
		local page = makePage(5)
		local card, body = section(page, 120, "文本输入")
		textInput(body, "昵称", "请输入内容")
		local card2, body2 = section(page, 70, "说明")
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "聚焦时边框亮起青色，失焦恢复。", Font = Enum.Font.Gotham, TextSize = 12,
			TextColor3 = T.TextDim, Size = UDim2.new(1, 0, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = body2,
		})

		-- 6 标签
		local page = makePage(6)
		local card, body = section(page, 110, "状态标签")
		local chipData = {{"已连接", T.Good}, {"待机", T.Warn}, {"离线", T.Bad}, {"默认", T.TextDim}}
		for i, c in ipairs(chipData) do
			local chip = mk("Frame", {
				BackgroundColor3 = T.GlassHi, BorderSizePixel = 0,
				Size = UDim2.fromOffset(78, 26), Position = UDim2.new(0, (i-1) * 86, 0, 4), Parent = body,
			})
			round(chip, 999)
			outline(chip, c[2], 1)
			mk("TextLabel", {
				BackgroundTransparency = 1, Text = c[1], Font = Enum.Font.GothamBold, TextSize = 11,
				TextColor3 = c[2], Size = UDim2.fromScale(1, 1), Parent = chip,
			})
		end
		local card2, body2 = section(page, 70, "分隔线")
		mk("Frame", {BackgroundColor3 = T.Stroke, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 0, 10), Parent = body2})

		-- 7 按键绑定
		local page = makePage(7)
		local card, body = section(page, 100, "按键绑定")
		keybind(body, "开关界面", "RightShift", function(k)
			notify("绑定更新", "开关界面已绑定为 " .. k, T.Accent)
		end)
		local card2, body2 = section(page, 70, "说明")
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "点击后按任意键完成绑定。", Font = Enum.Font.Gotham, TextSize = 12,
			TextColor3 = T.TextDim, Size = UDim2.new(1, 0, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = body2,
		})

		-- 8 通知
		local page = makePage(8)
		local card, body = section(page, 100, "触发通知")
		local nb = button(body, "发一条通知", {width = 0.4, primary = true, txtColor = Color3.fromRGB(255, 255, 255)})
		nb.MouseButton1Click:Connect(function()
			notify("提示", "这是一条普通通知，右下角堆叠显示。", T.Accent)
		end)
		local card2, body2 = section(page, 70, "说明")
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "通知从右侧滑入，几秒后淡出消失。", Font = Enum.Font.Gotham, TextSize = 12,
			TextColor3 = T.TextDim, Size = UDim2.new(1, 0, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = body2,
		})

		-- 9 设置
		local page = makePage(9)
		local card, body = section(page, 90, "常规")
		toggle(body, "示例开关", true)
		local card2, body2 = section(page, 90, "关于")
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "版本：v13 科幻主控版", Font = Enum.Font.Gotham, TextSize = 12,
			TextColor3 = T.TextDim, Size = UDim2.new(1, 0, 0, 18),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = body2,
		})
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "性质：纯界面外壳", Font = Enum.Font.Gotham, TextSize = 12,
			TextColor3 = T.TextDim, Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 0, 18),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = body2,
		})
	end

	switchTab(1)

	-- ================= 开合逻辑 =================
	local visible = true
	local function setShell(v)
		visible = v
		root.Visible = v
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then return end
		if input.KeyCode == cfg.ToggleKey then
			setShell(not visible)
		end
	end)

	fab.MouseButton1Click:Connect(function() setShell(true) end)
	closeBtn.MouseButton1Click:Connect(function() setShell(false) end)

	notify("AT 脚本", "界面外壳 v13 加载完成，按 RightShift 开合。", T.Accent)
end)

if not buildOk then
	local playerGui = player:WaitForChild("PlayerGui")
	local errGui = Instance.new("ScreenGui")
	errGui.Name = "AT_UI_Error"
	errGui.ResetOnSpawn = false
	errGui.DisplayOrder = 1000
	errGui.Parent = playerGui
	local box = Instance.new("Frame")
	box.BackgroundColor3 = Color3.fromRGB(18, 20, 30)
	box.Size = UDim2.fromOffset(420, 120)
	box.Position = UDim2.new(0.5, 0, 0.5, 0)
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Parent = errGui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = box
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 92, 110)
	stroke.Thickness = 1
	stroke.Parent = box
	local msg = Instance.new("TextLabel")
	msg.BackgroundTransparency = 1
	msg.Size = UDim2.new(1, -24, 1, -24)
	msg.Position = UDim2.new(0, 12, 0, 12)
	msg.Font = Enum.Font.Gotham
	msg.TextSize = 13
	msg.TextColor3 = Color3.fromRGB(230, 240, 255)
	msg.TextWrapped = true
	msg.TextXAlignment = Enum.TextXAlignment.Left
	msg.TextYAlignment = Enum.TextYAlignment.Top
	msg.Text = "AT 界面外壳加载出错：" .. tostring(buildErr)
	msg.Parent = box
end
