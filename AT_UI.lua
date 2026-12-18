--[[
	AT 脚本 · 纯界面外壳 v11（全屏主菜单）
	=========================================================
	声明：这只是一个界面外壳。所有按钮、开关、滑块都只改变界面本身，
	不包含任何注入、脚本执行或游戏修改功能。仅用于界面设计练习与展示。

	v11 彻底换骨架，不再是居中小窗口加侧边栏：
	- 全屏主菜单：像游戏启动界面，左上大 LOGO，左侧大字菜单
	- HUD 细节：四角角标、顶部细线、右上版本号
	- 无渐变、无动画、无图标：延续 v10 的三条原则
	=========================================================
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

-- ================= 配置 =================
local cfg = {
	Title = "AT SCRIPT",
	SubTitle = "INTERFACE SHELL",
	Accent = Color3.fromRGB(77, 141, 253),
	ToggleKey = Enum.KeyCode.RightShift,
}

-- ================= 主题 =================
local T = {
	Bg        = Color3.fromRGB(8, 9, 12),
	Card      = Color3.fromRGB(17, 19, 24),
	CardHi    = Color3.fromRGB(26, 29, 36),
	Line      = Color3.fromRGB(44, 48, 58),
	Text      = Color3.fromRGB(240, 241, 244),
	TextDim   = Color3.fromRGB(140, 145, 158),
	TextFaint = Color3.fromRGB(88, 93, 105),
	Good      = Color3.fromRGB(76, 190, 126),
	Bad       = Color3.fromRGB(235, 90, 90),
	Warn      = Color3.fromRGB(235, 180, 90),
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

local function pad(parent, l, t, r, b)
	mk("UIPadding", {
		PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t),
		PaddingRight = UDim.new(0, r), PaddingBottom = UDim.new(0, b), Parent = parent,
	})
end

-- HUD 角标：一个 L 形（两条细线）
local function cornerMark(parent, xScale, yScale, xOff, yOff, rotX, rotY)
	local holder = mk("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(22, 22),
		Position = UDim2.new(xScale, xOff, yScale, yOff),
		Parent = parent,
	})
	mk("Frame", {BackgroundColor3 = T.Accent, BorderSizePixel = 0,
		Size = UDim2.new(0, 22, 0, 2), Position = UDim2.fromScale(0, 0),
		Rotation = rotX or 0, Parent = holder})
	mk("Frame", {BackgroundColor3 = T.Accent, BorderSizePixel = 0,
		Size = UDim2.new(0, 2, 0, 22), Position = UDim2.fromScale(0, 0),
		Rotation = rotY or 0, Parent = holder})
	return holder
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

	-- 悬浮圆钮（纯色，AT 字样）
	local fab = mk("TextButton", {
		Name = "Fab", Text = "AT", AutoButtonColor = false,
		Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Color3.fromRGB(8, 10, 14),
		BackgroundColor3 = T.Accent, Size = UDim2.fromOffset(46, 46),
		Position = UDim2.new(1, -66, 1, -66), Parent = gui,
	})
	round(fab, 999)

	-- 全屏主菜单
	local root = mk("Frame", {
		Name = "Root", BackgroundColor3 = T.Bg, BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0), Parent = gui,
	})

	-- 四角 HUD 角标
	cornerMark(root, 0, 0, 14, 14)
	cornerMark(root, 1, 0, -36, 14, 90, 90)
	cornerMark(root, 0, 1, 14, -36, -90, -90)
	cornerMark(root, 1, 1, -36, -36, 180, 180)

	-- 顶部：LOGO + 版本 + 关闭
	mk("Frame", {BackgroundColor3 = T.Line, BorderSizePixel = 0,
		Size = UDim2.new(1, -56, 0, 1), Position = UDim2.new(0, 28, 0, 96), Parent = root})

	mk("TextLabel", {
		BackgroundTransparency = 1, Text = cfg.Title, Font = Enum.Font.GothamBold, TextSize = 34,
		TextColor3 = T.Text, Position = UDim2.new(0, 28, 0, 30), Size = UDim2.new(0, 400, 0, 40),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = root,
	})
	mk("TextLabel", {
		BackgroundTransparency = 1, Text = cfg.SubTitle, Font = Enum.Font.Gotham, TextSize = 12,
		TextColor3 = T.TextFaint, Position = UDim2.new(0, 30, 0, 70), Size = UDim2.new(0, 400, 0, 16),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = root,
	})
	mk("TextLabel", {
		BackgroundTransparency = 1, Text = "v11", Font = Enum.Font.GothamBold, TextSize = 13,
		TextColor3 = T.Accent, Position = UDim2.new(1, -160, 0, 30), Size = UDim2.new(0, 60, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Right, Parent = root,
	})

	-- 关闭按钮（两条线交叉）
	local closeBtn = mk("TextButton", {Text = "", AutoButtonColor = false, BackgroundColor3 = T.Card,
		BorderSizePixel = 0, Size = UDim2.fromOffset(30, 30), Position = UDim2.new(1, -58, 0, 24), Parent = root})
	round(closeBtn, 6)
	local x1 = mk("Frame", {BackgroundColor3 = T.TextDim, BorderSizePixel = 0,
		Size = UDim2.fromOffset(12, 2), Position = UDim2.new(0.5, -6, 0.5, -1), Rotation = 45, Parent = closeBtn})
	local x2 = mk("Frame", {BackgroundColor3 = T.TextDim, BorderSizePixel = 0,
		Size = UDim2.fromOffset(12, 2), Position = UDim2.new(0.5, -6, 0.5, -1), Rotation = -45, Parent = closeBtn})
	closeBtn.MouseEnter:Connect(function()
		x1.BackgroundColor3 = T.Bad; x2.BackgroundColor3 = T.Bad
	end)
	closeBtn.MouseLeave:Connect(function()
		x1.BackgroundColor3 = T.TextDim; x2.BackgroundColor3 = T.TextDim
	end)

	-- ================= 左侧大字菜单 =================
	local tabs = {"主面板", "按钮", "滑块", "下拉式", "输入框", "标签", "按键绑定", "通知", "设置"}

	local menuCol = mk("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(0, 280, 1, -128), Position = UDim2.new(0, 28, 0, 128), Parent = root,
	})
	mk("UIListLayout", {Padding = UDim.new(0, 4), Parent = menuCol})

	local tabBtns = {}
	local currentTab = 0

	for i, name in ipairs(tabs) do
		local btn = mk("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 52), Parent = menuCol, LayoutOrder = i,
		})
		local mark = mk("Frame", {BackgroundColor3 = T.Accent, BorderSizePixel = 0,
			Size = UDim2.new(0, 4, 0, 24), Position = UDim2.new(0, 0, 0.5, -12), Visible = false, Parent = btn})
		local lb = mk("TextLabel", {
			BackgroundTransparency = 1, Text = name, Font = Enum.Font.GothamBold, TextSize = 20,
			TextColor3 = T.TextDim, Position = UDim2.new(0, 18, 0, 0), Size = UDim2.new(1, -18, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = btn,
		})
		tabBtns[i] = {btn = btn, label = lb, mark = mark}
		btn.MouseEnter:Connect(function()
			if currentTab ~= i then lb.TextColor3 = T.Text end
		end)
		btn.MouseLeave:Connect(function()
			if currentTab ~= i then lb.TextColor3 = T.TextDim end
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
	mk("Frame", {BackgroundColor3 = T.Line, BorderSizePixel = 0,
		Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(0, -24, 0, 0), Parent = content})

	local pageTitle = mk("TextLabel", {
		BackgroundTransparency = 1, Text = "", Font = Enum.Font.GothamBold, TextSize = 26,
		TextColor3 = T.Text, Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(1, 0, 0, 36),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = content,
	})

	local pageHost = mk("Frame", {
		BackgroundTransparency = 1,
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
			BackgroundColor3 = T.Card, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, height), Parent = page,
		})
		round(card, 6)
		outline(card, T.Line, 1)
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
		local color = opts.color or T.CardHi
		local btn = mk("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = color,
			Size = UDim2.new(opts.width or 0, opts.wOff or 0, 0, h), Parent = parent,
		})
		round(btn, 4)
		outline(btn, opts.stroke or T.Line, 1)
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = text, Font = Enum.Font.GothamBold, TextSize = 13,
			TextColor3 = opts.txtColor or T.Text, Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center, Parent = btn,
		})
		if not opts.flat then
			btn.MouseEnter:Connect(function() btn.BackgroundColor3 = opts.hiColor or T.Line end)
			btn.MouseLeave:Connect(function() btn.BackgroundColor3 = color end)
		end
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
			Text = "", AutoButtonColor = false, BackgroundColor3 = state and T.Accent or T.CardHi,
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
			track.BackgroundColor3 = s and T.Accent or T.CardHi
			knob.Position = s and UDim2.new(1, -11, 0.5, 0) or UDim2.new(0, 11, 0.5, 0)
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
			BackgroundColor3 = T.CardHi, BorderSizePixel = 0,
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
			Text = "", AutoButtonColor = false, BackgroundColor3 = T.CardHi,
			Size = UDim2.new(1, 0, 0, 34), Position = UDim2.new(0, 0, 0, 20), ZIndex = 2, Parent = holder,
		})
		round(head, 4)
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
			Size = UDim2.new(1, 0, 0, 0), Position = UDim2.new(0, 0, 0, 56), ZIndex = 2, Parent = holder,
		})
		round(listFrame, 4)
		outline(listFrame, T.Line, 1)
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
				item.BackgroundColor3 = T.Line; item.BackgroundTransparency = 0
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
			BackgroundColor3 = T.CardHi, Text = "", PlaceholderText = placeholder or "请输入内容",
			PlaceholderColor3 = T.TextFaint, Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = T.Text,
			Size = UDim2.new(1, 0, 0, 32), Position = UDim2.new(0, 0, 0, 22),
			TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, Parent = holder,
		})
		round(box, 4)
		local st = outline(box, T.Line, 1)
		pad(box, 12, 0, 12, 0)
		box.Focused:Connect(function()
			st.Color = T.Accent
			st.Thickness = 1.5
		end)
		box.FocusLost:Connect(function()
			st.Color = T.Line
			st.Thickness = 1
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
			TextColor3 = T.Text, BackgroundColor3 = T.CardHi,
			Size = UDim2.fromOffset(90, 26), Position = UDim2.new(1, -90, 0.5, -13), Parent = holder,
		})
		round(btn, 4)
		local st = outline(btn, T.Line, 1)
		btn.MouseButton1Click:Connect(function()
			if listening then return end
			listening = true
			btn.Text = "按下按键"
			st.Color = T.Accent
		end)
		UserInputService.InputBegan:Connect(function(input, processed)
			if listening and not processed and input.UserInputType == Enum.UserInputType.Keyboard then
				listening = false
				local keyName = input.KeyCode.Name
				btn.Text = keyName
				st.Color = T.Line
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
		local card = mk("Frame", {
			BackgroundColor3 = T.Card, BorderSizePixel = 0, Size = UDim2.fromOffset(300, 74), Parent = notifHolder,
		})
		round(card, 4)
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
		task.delay(3.5, function()
			card:Destroy()
		end)
	end

	-- ================= 页面切换 =================
	function switchTab(index)
		if currentTab == index then return end
		local oldBtn = tabBtns[currentTab]
		local newBtn = tabBtns[index]
		if oldBtn then
			oldBtn.mark.Visible = false
			oldBtn.label.TextColor3 = T.TextDim
		end
		currentTab = index
		newBtn.mark.Visible = true
		newBtn.label.TextColor3 = T.Text
		pageTitle.Text = tabs[index]
		for i, page in pairs(pages) do
			page.Visible = (i == index)
		end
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
				BackgroundTransparency = 1, Text = "这是 v11 全屏主菜单版界面外壳", Font = Enum.Font.Gotham, TextSize = 13,
				TextColor3 = T.TextDim, Position = UDim2.new(0, 0, 0, 28), Size = UDim2.new(1, 0, 0, 18),
				TextXAlignment = Enum.TextXAlignment.Left, Parent = body,
			})
		end
		local card2, body2 = section(page, 80, "概览")
		local chips = {{"界面元素 120+"}, {"页面 9"}, {"版本 v11"}}
		for i, c in ipairs(chips) do
			local chip = mk("Frame", {
				BackgroundColor3 = T.CardHi, BorderSizePixel = 0,
				Size = UDim2.new(1/3, -8, 0, 34), Position = UDim2.new((i-1)/3, 4, 0, 4), Parent = body2,
			})
			round(chip, 4)
			outline(chip, T.Line, 1)
			mk("TextLabel", {
				BackgroundTransparency = 1, Text = c[1], Font = Enum.Font.Gotham, TextSize = 12,
				TextColor3 = T.TextDim, Size = UDim2.fromScale(1, 1), Parent = chip,
			})
		end

		-- 2 按钮
		local page = makePage(2)
		local card, body = section(page, 120, "常规按钮")
		local b1 = button(body, "主要操作", {width = 0.3, color = T.Accent, txtColor = Color3.fromRGB(8, 10, 14), hiColor = Color3.fromRGB(99, 156, 253)})
		b1.MouseButton1Click:Connect(function() notify("已点击", "主要操作被触发（仅界面反馈）", T.Accent) end)
		local b2 = button(body, "次要操作", {width = 0.3})
		b2.Position = UDim2.new(0.32, 0, 0, 0)
		b2.MouseButton1Click:Connect(function() notify("已点击", "次要操作被触发（仅界面反馈）", T.Accent) end)
		local b3 = button(body, "危险操作", {width = 0.3, txtColor = T.Bad})
		b3.Position = UDim2.new(0.64, 0, 0, 0)
		b3.MouseButton1Click:Connect(function() notify("已点击", "危险操作被触发（仅界面反馈）", T.Bad) end)
		local card2, body2 = section(page, 70, "说明")
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "按钮悬停直接变色，无过渡动画。", Font = Enum.Font.Gotham, TextSize = 12,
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
		dropdown(body, "主题", {"暗夜黑", "曜石黑", "雾灰蓝"}, "暗夜黑", function(v)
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
			BackgroundTransparency = 1, Text = "聚焦时边框亮起主题色，失焦恢复。", Font = Enum.Font.Gotham, TextSize = 12,
			TextColor3 = T.TextDim, Size = UDim2.new(1, 0, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = body2,
		})

		-- 6 标签
		local page = makePage(6)
		local card, body = section(page, 110, "状态标签")
		local chipData = {{"已连接", T.Good}, {"待机", T.Warn}, {"离线", T.Bad}, {"默认", T.TextDim}}
		for i, c in ipairs(chipData) do
			local chip = mk("Frame", {
				BackgroundColor3 = T.CardHi, BorderSizePixel = 0,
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
		mk("Frame", {BackgroundColor3 = T.Line, BorderSizePixel = 0,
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
		local nb = button(body, "发一条通知", {width = 0.4, color = T.Accent, txtColor = Color3.fromRGB(8, 10, 14), hiColor = Color3.fromRGB(99, 156, 253)})
		nb.MouseButton1Click:Connect(function()
			notify("提示", "这是一条普通通知，右下角堆叠显示。", T.Accent)
		end)
		local card2, body2 = section(page, 70, "说明")
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "通知直接出现，几秒后自动消失。", Font = Enum.Font.Gotham, TextSize = 12,
			TextColor3 = T.TextDim, Size = UDim2.new(1, 0, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left, Parent = body2,
		})

		-- 9 设置
		local page = makePage(9)
		local card, body = section(page, 90, "常规")
		toggle(body, "示例开关", true)
		local card2, body2 = section(page, 90, "关于")
		mk("TextLabel", {
			BackgroundTransparency = 1, Text = "版本：v11 全屏主菜单版", Font = Enum.Font.Gotham, TextSize = 12,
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

	notify("AT 脚本", "界面外壳 v11 加载完成，按 RightShift 开合。", T.Accent)
end)

if not buildOk then
	local playerGui = player:WaitForChild("PlayerGui")
	local errGui = Instance.new("ScreenGui")
	errGui.Name = "AT_UI_Error"
	errGui.ResetOnSpawn = false
	errGui.DisplayOrder = 1000
	errGui.Parent = playerGui
	local box = Instance.new("Frame")
	box.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	box.Size = UDim2.fromOffset(420, 120)
	box.Position = UDim2.new(0.5, 0, 0.5, 0)
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Parent = errGui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = box
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(235, 90, 90)
	stroke.Thickness = 1
	stroke.Parent = box
	local msg = Instance.new("TextLabel")
	msg.BackgroundTransparency = 1
	msg.Size = UDim2.new(1, -24, 1, -24)
	msg.Position = UDim2.new(0, 12, 0, 12)
	msg.Font = Enum.Font.Gotham
	msg.TextSize = 13
	msg.TextColor3 = Color3.fromRGB(240, 240, 242)
	msg.TextWrapped = true
	msg.TextXAlignment = Enum.TextXAlignment.Left
	msg.TextYAlignment = Enum.TextYAlignment.Top
	msg.Text = "AT 界面外壳加载出错：" .. tostring(buildErr)
	msg.Parent = box
end
