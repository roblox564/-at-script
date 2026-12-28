--[[
╔══════════════════════════════════════════════════════════╗
║  殺UI · 标杆版 v1.0.0                                     ║
║  纯界面外壳 · 深色科技风 · 手机优先                        ║
║  零网络请求 · 图标程序化绘制 · 配置仅存本地                 ║
║  本文件是给 DeepSeek 的参照标杆：照这个质量做              ║
╚══════════════════════════════════════════════════════════╝
]]

local VERSION = "1.0.0"
local UI_NAME = "ShaUI_Benchmark"

--═══════════════════════════════════════════
-- [01] 服务与基础环境（全部带保护，缺什么也不炸）
--═══════════════════════════════════════════
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local function safeService(name)
	local ok, srv = pcall(function() return game:GetService(name) end)
	if ok then return srv end
	return nil
end
local GuiService = safeService("GuiService")

-- 屏幕尺寸读取：读不到就给安全默认值，绝不因环境差异炸启动
local function getViewport()
	local ok, size = pcall(function()
		local cam = workspace.CurrentCamera
		if cam and cam.ViewportSize then return cam.ViewportSize end
		return nil
	end)
	if ok and size then return size.X, size.Y end
	local ok2, inset = pcall(function()
		if GuiService then return GuiService:GetGuiInset() end
	end)
	if ok2 and inset then return 720, 1280 end
	return 720, 1280
end

--═══════════════════════════════════════════
-- [02] 主题（一处配置全局生效）
--═══════════════════════════════════════════
local Theme = {
	bg        = Color3.fromRGB(5, 6, 10),      -- 窗口底：深蓝黑
	panel     = Color3.fromRGB(22, 24, 34),    -- 卡片：比底亮一档
	panel2    = Color3.fromRGB(32, 35, 48),    -- 卡片悬停
	line      = Color3.fromRGB(255, 255, 255), -- 描边（配透明度用）
	accent    = Color3.fromRGB(255, 46, 70),   -- 主色：红
	accent2   = Color3.fromRGB(59, 158, 255),  -- 点缀：蓝
	txt       = Color3.fromRGB(237, 234, 240),
	muted     = Color3.fromRGB(154, 150, 166),
	good      = Color3.fromRGB(74, 222, 159),
}
local LINE_OP = 0.10
local PANEL_OP = 0.96

--═══════════════════════════════════════════
-- [03] 全局状态（所有变量先赋初值，杜绝 nil 比较）
--═══════════════════════════════════════════
local clamp = math.clamp or function(v, a, b) if v < a then return a elseif v > b then return b end return v end

local State = {
	minimized = false,
	closed = false,
	currentPage = "home",
	notifyMax = 5,          -- 通知上限，先赋值再用
	notifyCount = 0,
	accent = Theme.accent,  -- 当前主色（设置页可换）
	scale = 1,              -- 窗口缩放（设置页可调）
	transparency = 0.04,    -- 卡片透明度
	corner = 14,            -- 圆角
	dragging = false,
	dragStart = nil,
	winStart = nil,
	config = "默认配置",
}

--═══════════════════════════════════════════
-- [04] 实例工厂（先定义，后面才能引用——顺序是铁律）
--═══════════════════════════════════════════
local function New(className, props, parent)
	local inst = Instance.new(className)
	if props then
		for k, v in pairs(props) do
			if k ~= "Parent" then
				inst[k] = v
			end
		end
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	elseif parent then
		inst.Parent = parent
	end
	return inst
end

local function Corner(inst, radius)
	New("UICorner", { CornerRadius = UDim.new(0, radius or State.corner), Parent = inst })
end

local function Stroke(inst, color, opacity, thickness)
	return New("UIStroke", {
		Color = color or Theme.line,
		Transparency = opacity or LINE_OP,
		Thickness = thickness or 1,
		Parent = inst,
	})
end

local function Gradient(inst, c1, c2, rot)
	New("UIGradient", {
		Color = ColorSequence.new(c1, c2),
		Rotation = rot or 90,
		Parent = inst,
	})
end

local function tween(inst, ti, props)
	local t = TweenService:Create(inst, TweenInfo.new(ti[1], ti[2] or Enum.EasingStyle.Quint, ti[3] or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

-- 缓动预设
local EASE_FAST  = {0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out}
local EASE_POP   = {0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out}
local EASE_SOFT  = {0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut}

--═══════════════════════════════════════════
-- [05] 程序化图标（纯 Frame 绘制，禁 emoji 禁外部图片）
--═══════════════════════════════════════════
local Icons = {}

-- 主页：小房子 = 三角屋顶 + 方屋身
function Icons.home(parent, size, color)
	local s = size
	New("Frame", { -- 屋身
		BackgroundColor3 = color, BorderSizePixel = 0,
		Position = UDim2.new(0.25, 0, 0.45, 0), Size = UDim2.new(0.5, 0, 0.42, 0), Parent = parent,
	})
	New("Frame", { -- 屋顶（旋转 45° 的方块取一半视觉）
		BackgroundColor3 = color, BorderSizePixel = 0, Rotation = 45,
		Position = UDim2.new(0.32, 0, 0.08, 0), Size = UDim2.new(0.36, 0, 0.36, 0), Parent = parent,
	})
end

-- 组件：四个小方块
function Icons.grid(parent, size, color)
	for i = 1, 4 do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		New("Frame", {
			BackgroundColor3 = color, BorderSizePixel = 0,
			Position = UDim2.new(col * 0.55 + 0.075, 0, row * 0.55 + 0.075, 0),
			Size = UDim2.new(0.4, 0, 0.4, 0), Parent = parent,
		})
	end
end

-- 设置：圆环 + 齿牙
function Icons.gear(parent, size, color)
	New("Frame", { -- 环心
		BackgroundColor3 = color, BorderSizePixel = 0,
		Position = UDim2.new(0.3, 0, 0.3, 0), Size = UDim2.new(0.4, 0, 0.4, 0), Parent = parent,
	})
	New("UIStroke", { Color = color, Thickness = math.max(2, size * 0.12), Parent = parent })
	for i = 1, 4 do -- 四向齿
		local ang = (i - 1) * 90
		local bar = New("Frame", {
			BackgroundColor3 = color, BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Size = UDim2.new(1, 0, 0.16, 0), Parent = parent,
		})
		bar.Rotation = ang
	end
end

-- 通知：铃铛 = 圆顶 + 梯形身
function Icons.bell(parent, size, color)
	New("Frame", {
		BackgroundColor3 = color, BorderSizePixel = 0,
		Position = UDim2.new(0.25, 0, 0.2, 0), Size = UDim2.new(0.5, 0, 0.5, 0), Parent = parent,
	})
	New("Frame", {
		BackgroundColor3 = color, BorderSizePixel = 0,
		Position = UDim2.new(0.15, 0, 0.62, 0), Size = UDim2.new(0.7, 0, 0.14, 0), Parent = parent,
	})
	New("Frame", {
		BackgroundColor3 = color, BorderSizePixel = 0,
		Position = UDim2.new(0.44, 0, 0.8, 0), Size = UDim2.new(0.12, 0, 0.12, 0), Parent = parent,
	})
end

--═══════════════════════════════════════════
-- [06] 通知系统（滑入滑出，上限保护）
--═══════════════════════════════════════════
local notifyHolder -- 后面构建窗口时创建，先声明

local function notify(text, kind)
	local limit = State.notifyMax or 5
	if State.notifyCount >= limit then
		return
	end
	State.notifyCount = State.notifyCount + 1

	local color = kind == "good" and Theme.good or (kind == "blue" and Theme.accent2 or State.accent)
	local card = New("Frame", {
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 30, 0, 8),
		Size = UDim2.new(0, 210, 0, 44),
		Parent = notifyHolder,
	})
	Corner(card, 10)
	Stroke(card, color, 0.35)
	New("Frame", { -- 左侧色条
		BackgroundColor3 = color, BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0.2, 0), Size = UDim2.new(0, 3, 0.6, 0), Parent = card,
	})
	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 0), Size = UDim2.new(1, -24, 1, 0),
		Font = Enum.Font.GothamMedium, Text = tostring(text), TextColor3 = Theme.txt,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Parent = card,
	})

	tween(card, EASE_POP, { Position = UDim2.new(1, -10, 0, 8) })
	task.delay(2.6, function()
		local out = tween(card, EASE_FAST, { Position = UDim2.new(1, 30, 0, 8) })
		task.delay(0.3, function()
			card:Destroy()
			State.notifyCount = math.max(0, State.notifyCount - 1)
		end)
	end)
end

--═══════════════════════════════════════════
-- [07] 组件库（每个都真实可用）
--═══════════════════════════════════════════
local Comp = {}

-- 开关：整卡可点，圆钮滑动
function Comp.toggle(parent, label, default, callback)
	local value = default or false
	local card = New("TextButton", {
		BackgroundColor3 = Theme.panel, BackgroundTransparency = 1 - PANEL_OP,
		BorderSizePixel = 0, Text = "", AutoButtonColor = false,
		Size = UDim2.new(1, 0, 0, 46), Parent = parent,
	})
	Corner(card)
	Stroke(card, Theme.line, LINE_OP)

	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 0), Size = UDim2.new(1, -90, 1, 0),
		Font = Enum.Font.GothamMedium, Text = label, TextColor3 = Theme.txt,
		TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Parent = card,
	})

	local track = New("Frame", {
		BackgroundColor3 = Theme.panel2, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.new(0, 46, 0, 24), Parent = card,
	})
	Corner(track, 12)
	Stroke(track, Theme.line, LINE_OP)
	local knob = New("Frame", {
		BackgroundColor3 = Theme.muted, BorderSizePixel = 0,
		Position = UDim2.new(0, 3, 0.5, -9), Size = UDim2.new(0, 18, 0, 18), Parent = track,
	})
	Corner(knob, 9)

	local function render(animate)
		local ti = animate and EASE_FAST or {0, Enum.EasingStyle.Linear}
		if value then
			tween(track, ti, { BackgroundColor3 = State.accent })
			tween(knob, ti, { Position = UDim2.new(1, -21, 0.5, -9), BackgroundColor3 = Color3.fromRGB(255, 255, 255) })
		else
			tween(track, ti, { BackgroundColor3 = Theme.panel2 })
			tween(knob, ti, { Position = UDim2.new(0, 3, 0.5, -9), BackgroundColor3 = Theme.muted })
		end
	end
	render(false)

	card.MouseButton1Click:Connect(function()
		value = not value
		render(true)
		notify(label .. (value and "：开" or "：关"), value and "good" or nil)
		if callback then callback(value) end
	end)
	return card
end

-- 滑块：可拖动，数值实时显示
function Comp.slider(parent, label, minV, maxV, default, suffix, callback)
	local value = default or minV
	local card = New("Frame", {
		BackgroundColor3 = Theme.panel, BackgroundTransparency = 1 - PANEL_OP,
		BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 64), Parent = parent,
	})
	Corner(card)
	Stroke(card, Theme.line, LINE_OP)

	local valLabel = New("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8), Size = UDim2.new(0, 80, 0, 18),
		Font = Enum.Font.GothamBold, Text = tostring(value) .. (suffix or ""), TextColor3 = State.accent,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, Parent = card,
	})
	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 12, 0, 8), Size = UDim2.new(1, -110, 0, 18),
		Font = Enum.Font.GothamMedium, Text = label, TextColor3 = Theme.txt,
		TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Parent = card,
	})

	local track = New("Frame", {
		BackgroundColor3 = Theme.panel2, BorderSizePixel = 0,
		Position = UDim2.new(0, 14, 0, 38), Size = UDim2.new(1, -28, 0, 8), Parent = card,
	})
	Corner(track, 4)
	local fill = New("Frame", {
		BackgroundColor3 = State.accent, BorderSizePixel = 0,
		Size = UDim2.new(0.5, 0, 1, 0), Parent = track,
	})
	Corner(fill, 4)
	local knob = New("Frame", {
		BackgroundColor3 = Color3.fromRGB(255, 255, 255), BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(0, 18, 0, 18), Parent = track,
	})
	Corner(knob, 9)
	Stroke(knob, State.accent, 0.2, 2)

	local function setFromPct(pct)
		pct = clamp(pct, 0, 1)
		value = math.floor(minV + (maxV - minV) * pct + 0.5)
		fill.Size = UDim2.new(pct, 0, 1, 0)
		knob.Position = UDim2.new(pct, 0, 0.5, 0)
		valLabel.Text = tostring(value) .. (suffix or "")
		if callback then callback(value) end
	end
	setFromPct((value - minV) / (maxV - minV))

	local draggingSlider = false
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingSlider = true
			local abs = track.AbsolutePosition
			local w = track.AbsoluteSize.X
			if w > 0 then
				setFromPct((input.Position.X - abs.X) / w)
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if draggingSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local abs = track.AbsolutePosition
			local w = track.AbsoluteSize.X
			if w > 0 then
				setFromPct((input.Position.X - abs.X) / w)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingSlider = false
		end
	end)
	return card
end

-- 下拉（单选）
function Comp.dropdown(parent, label, options, default, callback)
	local value = default or options[1]
	local open = false
	local card = New("Frame", {
		BackgroundColor3 = Theme.panel, BackgroundTransparency = 1 - PANEL_OP,
		BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 46), Parent = parent,
	})
	Corner(card)
	Stroke(card, Theme.line, LINE_OP)

	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 0), Size = UDim2.new(1, -140, 1, 0),
		Font = Enum.Font.GothamMedium, Text = label, TextColor3 = Theme.txt,
		TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Parent = card,
	})
	local btn = New("TextButton", {
		BackgroundColor3 = Theme.panel2, BorderSizePixel = 0, Text = "",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.new(0, 110, 0, 30), Parent = card,
		AutoButtonColor = false,
	})
	Corner(btn, 8)
	Stroke(btn, State.accent2, 0.4)
	local btnLabel = New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 0), Size = UDim2.new(1, -34, 1, 0),
		Font = Enum.Font.GothamMedium, Text = value, TextColor3 = Theme.txt,
		TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = btn,
	})
	New("TextLabel", { -- 箭头
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0, 14, 0, 14),
		Font = Enum.Font.GothamBold, Text = "v", TextColor3 = Theme.muted,
		TextSize = 12, Parent = btn,
	})

	local list = New("Frame", {
		BackgroundColor3 = Theme.panel, BackgroundTransparency = 0.02,
		BorderSizePixel = 0, Visible = false,
		Position = UDim2.new(0, 0, 0, 48), Size = UDim2.new(1, 0, 0, #options * 34 + 8), Parent = card,
		ZIndex = 5,
	})
	Corner(list, 10)
	Stroke(list, State.accent2, 0.3)
	New("UIListLayout", { Padding = UDim.new(0, 2), Parent = list })

	for _, opt in ipairs(options) do
		local item = New("TextButton", {
			BackgroundColor3 = Theme.panel2, BackgroundTransparency = 1,
			BorderSizePixel = 0, Text = "",
			Size = UDim2.new(1, -8, 0, 30), Parent = list,
			ZIndex = 6, AutoButtonColor = false,
		})
		New("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 12, 0, 0), Size = UDim2.new(1, -20, 1, 0),
			Font = Enum.Font.GothamMedium, Text = opt,
			TextColor3 = opt == value and State.accent2 or Theme.txt,
			TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, Parent = item, ZIndex = 6,
		})
		item.MouseEnter:Connect(function()
			item.BackgroundTransparency = 0.7
		end)
		item.MouseLeave:Connect(function()
			item.BackgroundTransparency = 1
		end)
		item.MouseButton1Click:Connect(function()
			value = opt
			btnLabel.Text = opt
			list.Visible = false
			open = false
			notify(label .. " → " .. opt, "blue")
			if callback then callback(opt) end
		end)
	end

	btn.MouseButton1Click:Connect(function()
		open = not open
		list.Visible = open
	end)
	return card
end

-- 按钮
function Comp.button(parent, text, isPrimary, callback)
	local btn = New("TextButton", {
		BackgroundColor3 = isPrimary and State.accent or Theme.panel2,
		BorderSizePixel = 0, Text = "",
		Size = UDim2.new(1, 0, 0, 44), Parent = parent,
		AutoButtonColor = false,
	})
	Corner(btn, 10)
	if isPrimary then
		Gradient(btn, State.accent, Color3.fromRGB(217, 20, 48), 135)
	else
		Stroke(btn, Theme.line, LINE_OP)
	end
	New("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0),
		Font = Enum.Font.GothamBold, Text = text, TextColor3 = isPrimary and Color3.fromRGB(255,255,255) or Theme.txt,
		TextSize = 14, Parent = btn,
	})
	btn.MouseEnter:Connect(function()
		tween(btn, EASE_FAST, { BackgroundTransparency = 0.12 })
	end)
	btn.MouseLeave:Connect(function()
		tween(btn, EASE_FAST, { BackgroundTransparency = 0 })
	end)
	btn.MouseButton1Click:Connect(function()
		tween(btn, {0.08, Enum.EasingStyle.Quad}, { Size = UDim2.new(1, -6, 0, 41) })
		task.delay(0.1, function()
			tween(btn, EASE_FAST, { Size = UDim2.new(1, 0, 0, 44) })
		end)
		if callback then callback() end
	end)
	return btn
end

-- 输入框
function Comp.input(parent, placeholder, callback)
	local box = New("TextBox", {
		BackgroundColor3 = Theme.panel, BackgroundTransparency = 1 - PANEL_OP,
		BorderSizePixel = 0, Text = "",
		PlaceholderText = placeholder or "输入…", PlaceholderColor3 = Theme.muted,
		Font = Enum.Font.GothamMedium, TextColor3 = Theme.txt, TextSize = 14,
		Size = UDim2.new(1, 0, 0, 42), Parent = parent,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	Corner(box, 10)
	Stroke(box, Theme.line, LINE_OP)
	box.FocusLost:Connect(function(enter)
		local txt = box.Text
		if txt and #txt > 0 then
			notify("已输入：" .. txt, "blue")
			if callback then callback(txt, enter) end
		end
	end)
	return box
end

--═══════════════════════════════════════════
-- [08] 错误面板（红字 + 复制 + 重启）
--═══════════════════════════════════════════
local buildWindow -- 前置声明，重启按钮在运行时调用

local function showErrorPanel(errText)
	local okGui, root = pcall(function()
		local old = playerGui:FindFirstChild(UI_NAME .. "_ERR")
		if old then old:Destroy() end
		local gui = New("ScreenGui", { Name = UI_NAME .. "_ERR", ResetOnSpawn = false, Parent = playerGui })
		return gui
	end)
	if not okGui then return end

	local panel = New("Frame", {
		BackgroundColor3 = Color3.fromRGB(12, 8, 12), BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(0, 340, 0, 190), Parent = root,
	})
	Corner(panel, 14)
	Stroke(panel, State.accent, 0.3, 1.5)
	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, 12), Size = UDim2.new(1, -32, 0, 22),
		Font = Enum.Font.GothamBold, Text = "启动出错 v" .. VERSION, TextColor3 = State.accent,
		TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Parent = panel,
	})
	local body = New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, 40), Size = UDim2.new(1, -32, 0, 84),
		Font = Enum.Font.Gotham, Text = tostring(errText), TextColor3 = Theme.txt,
		TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, Parent = panel,
	})

	local copyBtn = New("TextButton", {
		BackgroundColor3 = Theme.accent2, BorderSizePixel = 0, Text = "",
		Position = UDim2.new(0, 16, 1, -52), Size = UDim2.new(0.5, -24, 0, 38), Parent = panel,
		AutoButtonColor = false,
	})
	Corner(copyBtn, 10)
	New("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0),
		Font = Enum.Font.GothamBold, Text = "复制错误", TextColor3 = Color3.fromRGB(255,255,255),
		TextSize = 13, Parent = copyBtn,
	})
	copyBtn.MouseButton1Click:Connect(function()
		local copied = false
		pcall(function()
			if setclipboard then
				setclipboard(tostring(errText))
				copied = true
			end
		end)
		if not copied then
			pcall(function()
				body.Text = "复制失败，请截图本面板\n" .. tostring(errText)
			end)
		else
			notify("错误已复制", "good")
		end
	end)

	local restartBtn = New("TextButton", {
		BackgroundColor3 = Theme.panel2, BorderSizePixel = 0, Text = "",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 1, -52), Size = UDim2.new(0.5, -24, 0, 38), Parent = panel,
		AutoButtonColor = false,
	})
	Corner(restartBtn, 10)
	Stroke(restartBtn, Theme.line, LINE_OP)
	New("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0),
		Font = Enum.Font.GothamBold, Text = "重新启动", TextColor3 = Theme.txt,
		TextSize = 13, Parent = restartBtn,
	})
	restartBtn.MouseButton1Click:Connect(function()
		root:Destroy()
		-- 重新走一遍完整启动
		if buildWindow then
			pcall(buildWindow)
		end
	end)
end

--═══════════════════════════════════════════
-- [09] 主构建（整体包保护，出错走错误面板）
--═══════════════════════════════════════════
local win, content, sidebar, titleBar, reopenBtn
local navButtons = {}
local pageFrames = {}
local configList

local function applyAccent(color)
	State.accent = color
	notify("主色已切换", "blue")
end

buildWindow = function()
	-- 防重复：先清旧界面
	pcall(function()
		local old = playerGui:FindFirstChild(UI_NAME)
		if old then old:Destroy() end
	end)

	local vw, vh = getViewport()
	-- 手机适配：按屏幕缩放，竖屏不撑爆
	local scale = clamp(math.min(vw / 460, vh / 640, 1.15), 0.72, 1.15)
	State.scale = scale
	local W = math.floor(430 * scale)
	local H = math.floor(300 * scale)

	local root = New("ScreenGui", { Name = UI_NAME, ResetOnSpawn = false, Parent = playerGui })
	win = New("Frame", {
		Name = "Window",
		BackgroundColor3 = Theme.bg, BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 0, 0, 0),
		Parent = root,
	})
	Corner(win, State.corner)
	Stroke(win, State.line, 0.14, 1)

	-- 打开动画：从略小弹到位
	win.Size = UDim2.new(0, W * 0.85, 0, H * 0.85)
	tween(win, EASE_POP, { Size = UDim2.new(0, W, 0, H) })

	--── 标题栏 ──
	titleBar = New("Frame", {
		Name = "TitleBar",
		BackgroundColor3 = Theme.panel, BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 44), Parent = win,
	})
	New("UICorner", { CornerRadius = UDim.new(0, State.corner), Parent = titleBar })
	New("Frame", { -- 补直角
		BackgroundColor3 = titleBar.BackgroundColor3, BackgroundTransparency = 0.35,
		BorderSizePixel = 0, Position = UDim2.new(0, 0, 1, -10), Size = UDim2.new(1, 0, 0, 10), Parent = titleBar,
	})

	local iconHolder = New("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 12, 0.5, -9), Size = UDim2.new(0, 18, 0, 18), Parent = titleBar,
	})
	New("Frame", { -- logo 方块
		BackgroundColor3 = State.accent, BorderSizePixel = 0,
		Position = UDim2.new(0.2, 0, 0.2, 0), Size = UDim2.new(0.6, 0, 0.6, 0), Parent = iconHolder,
	})
	New("UICorner", { CornerRadius = UDim.new(0, 4), Parent = iconHolder })

	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 38, 0, 0), Size = UDim2.new(0, 160, 1, 0),
		Font = Enum.Font.GothamBold, Text = "殺UI", TextColor3 = Theme.txt,
		TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Parent = titleBar,
	})
	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 76, 0, 0), Size = UDim2.new(0, 80, 1, 0),
		Font = Enum.Font.Gotham, Text = "v" .. VERSION, TextColor3 = Theme.muted,
		TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, Parent = titleBar,
	})

	--── 窗口控制键 ──
	local function ctrlBtn(xOffset, color, glyph)
		local b = New("TextButton", {
			BackgroundColor3 = Theme.panel2, BackgroundTransparency = 1,
			BorderSizePixel = 0, Text = "",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, xOffset, 0.5, 0), Size = UDim2.new(0, 34, 0, 30), Parent = titleBar,
			AutoButtonColor = false,
		})
		Corner(b, 8)
		New("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0),
			Font = Enum.Font.GothamBold, Text = glyph, TextColor3 = color,
			TextSize = 14, Parent = b,
		})
		b.MouseEnter:Connect(function()
			tween(b, EASE_FAST, { BackgroundTransparency = 0.75 })
		end)
		b.MouseLeave:Connect(function()
			tween(b, EASE_FAST, { BackgroundTransparency = 1 })
		end)
		return b
	end

	local closeBtn = ctrlBtn(-10, Theme.txt, "×")
	closeBtn.MouseEnter:Connect(function()
		tween(closeBtn, EASE_FAST, { BackgroundColor3 = State.accent })
	end)
	closeBtn.MouseLeave:Connect(function()
		tween(closeBtn, EASE_FAST, { BackgroundColor3 = Theme.panel2 })
	end)
	local minBtn = ctrlBtn(-50, Theme.txt, "—")

	--── 配置方案下拉 ──
	local cfgBtn = New("TextButton", {
		BackgroundColor3 = Theme.panel2, BackgroundTransparency = 1,
		BorderSizePixel = 0, Text = "",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -96, 0.5, 0), Size = UDim2.new(0, 96, 0, 30), Parent = titleBar,
		AutoButtonColor = false,
	})
	Corner(cfgBtn, 8)
	Stroke(cfgBtn, Theme.accent2, 0.4)
	local cfgLabel = New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 0), Size = UDim2.new(1, -20, 1, 0),
		Font = Enum.Font.GothamMedium, Text = State.config, TextColor3 = Theme.txt,
		TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, Parent = cfgBtn,
	})
	configList = New("Frame", {
		BackgroundColor3 = Theme.panel, BackgroundTransparency = 0.02,
		BorderSizePixel = 0, Visible = false,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 46), Size = UDim2.new(0, 130, 0, 3 * 32 + 8), Parent = win,
		ZIndex = 8,
	})
	Corner(configList, 10)
	Stroke(configList, Theme.accent2, 0.3)
	New("UIListLayout", { Padding = UDim.new(0, 2), Parent = configList })
	for _, cfgName in ipairs({ "默认配置", "方案A", "方案B" }) do
		local item = New("TextButton", {
			BackgroundColor3 = Theme.panel2, BackgroundTransparency = 1,
			BorderSizePixel = 0, Text = "",
			Size = UDim2.new(1, -8, 0, 28), Parent = configList, ZIndex = 9, AutoButtonColor = false,
		})
		New("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 12, 0, 0), Size = UDim2.new(1, -20, 1, 0),
			Font = Enum.Font.GothamMedium, Text = cfgName,
			TextColor3 = cfgName == State.config and Theme.accent2 or Theme.txt,
			TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, Parent = item, ZIndex = 9,
		})
		item.MouseButton1Click:Connect(function()
			State.config = cfgName
			cfgLabel.Text = cfgName
			configList.Visible = false
			notify("已切换：" .. cfgName, "blue")
		end)
	end
	cfgBtn.MouseButton1Click:Connect(function()
		configList.Visible = not configList.Visible
	end)

	--── 侧栏 ──
	sidebar = New("Frame", {
		Name = "Sidebar",
		BackgroundColor3 = Theme.panel, BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, 44), Size = UDim2.new(0, 108, 1, -44), Parent = win,
	})
	New("UIStroke", { Color = Theme.line, Transparency = LINE_OP, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })

	local navDefs = {
		{ id = "home", label = "主页", icon = Icons.home },
		{ id = "comp", label = "组件", icon = Icons.grid },
		{ id = "set",  label = "设置", icon = Icons.gear },
	}
	for i, def in ipairs(navDefs) do
		local btn = New("TextButton", {
			BackgroundColor3 = Theme.panel2, BackgroundTransparency = 1,
			BorderSizePixel = 0, Text = "",
			Position = UDim2.new(0, 6, 0, 10 + (i - 1) * 52),
			Size = UDim2.new(1, -12, 0, 44), Parent = sidebar,
			AutoButtonColor = false,
		})
		Corner(btn, 10)
		local indicator = New("Frame", { -- 选中指示条
			BackgroundColor3 = Theme.accent2, BorderSizePixel = 0,
			Position = UDim2.new(0, 0, 0.25, 0), Size = UDim2.new(0, 3, 0.5, 0),
			Visible = false, Parent = btn,
		})
		local ic = New("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 10, 0.5, -9), Size = UDim2.new(0, 18, 0, 18), Parent = btn,
		})
		def.icon(ic, 18, Theme.muted)
		New("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 36, 0, 0), Size = UDim2.new(1, -42, 1, 0),
			Font = Enum.Font.GothamMedium, Text = def.label, TextColor3 = Theme.muted,
			TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, Parent = btn,
		})
		navButtons[def.id] = { btn = btn, indicator = indicator, iconHolder = ic, iconFn = def.icon, label = def.label }
	end

	--── 内容区 ──
	content = New("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 108, 0, 44), Size = UDim2.new(1, -108, 1, -44), Parent = win,
	})
	New("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12), Parent = content })

	-- 三个页面容器
	for _, pid in ipairs({ "home", "comp", "set" }) do
		local pf = New("ScrollingFrame", {
			Name = "Page_" .. pid,
			BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.accent2,
			CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
			Visible = false, Parent = content,
		})
		New("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = pf })
		pageFrames[pid] = pf
	end

	--── 通知容器 ──
	notifyHolder = New("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 54), Size = UDim2.new(0, 220, 0, 300), Parent = root,
	})
	New("UIListLayout", { Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = notifyHolder })

	--── 关闭后的小圆钮 ──
	reopenBtn = New("TextButton", {
		Name = "ReopenBtn",
		BackgroundColor3 = Theme.accent, BorderSizePixel = 0, Text = "",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -16), Size = UDim2.new(0, 46, 0, 46),
		Visible = false, Parent = root,
		AutoButtonColor = false,
	})
	Corner(reopenBtn, 23)
	Gradient(reopenBtn, State.accent, Color3.fromRGB(217, 20, 48), 135)
	New("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0),
		Font = Enum.Font.GothamBold, Text = "殺", TextColor3 = Color3.fromRGB(255,255,255),
		TextSize = 18, Parent = reopenBtn,
	})

	--══════════════════════════════════════
	-- [10] 页面内容
	--══════════════════════════════════════
	-- 主页
	local home = pageFrames.home
	local hero = New("Frame", {
		BackgroundColor3 = Theme.panel, BackgroundTransparency = 1 - PANEL_OP,
		BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 96), Parent = home, LayoutOrder = 1,
	})
	Corner(hero)
	Stroke(hero, Theme.line, LINE_OP)
	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 12), Size = UDim2.new(1, -28, 0, 30),
		Font = Enum.Font.GothamBold, Text = "欢迎回来", TextColor3 = Theme.txt,
		TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, Parent = hero,
	})
	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 44), Size = UDim2.new(1, -28, 0, 40),
		Font = Enum.Font.Gotham, Text = "这是标杆版界面：深色科技风，全部组件真实可用。左边切页，上面换配置。", TextColor3 = Theme.muted,
		TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Parent = hero,
	})

	local statRow = New("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 64), Parent = home, LayoutOrder = 2,
	})
	New("UIGridLayout", { CellSize = UDim2.new(0.333, -4, 1, 0), CellPadding = UDim2.new(0, 6, 0, 0), Parent = statRow })
	local stats = {
		{ v = "99+", l = "在线", c = Theme.accent2 },
		{ v = "30", l = "功能", c = State.accent },
		{ v = "24h", l = "更新", c = Theme.good },
	}
	for _, st in ipairs(stats) do
		local cell = New("Frame", {
			BackgroundColor3 = Theme.panel, BackgroundTransparency = 1 - PANEL_OP,
			BorderSizePixel = 0, Parent = statRow,
		})
		Corner(cell, 10)
		Stroke(cell, Theme.line, LINE_OP)
		New("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 0, 0, 8), Size = UDim2.new(1, 0, 0, 26),
			Font = Enum.Font.GothamBold, Text = st.v, TextColor3 = st.c,
			TextSize = 20, Parent = cell,
		})
		New("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 0, 0, 36), Size = UDim2.new(1, 0, 0, 16),
			Font = Enum.Font.Gotham, Text = st.l, TextColor3 = Theme.muted,
			TextSize = 11, Parent = cell,
		})
	end

	Comp.button(home, "去组件页逛逛", true, function()
		switchPage("comp")
	end)
	Comp.toggle(home, "示例开关", false, function(v)
		-- 演示回调
	end)

	-- 组件页
	local comp = pageFrames.comp
	New("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 0,
		Font = Enum.Font.GothamBold, Text = "组件展示（全部真实可用）", TextColor3 = Theme.muted,
		TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, Parent = comp,
	})
	Comp.toggle(comp, "开关组件", true, nil)
	Comp.slider(comp, "滑块组件", 0, 100, 50, "", nil)
	Comp.dropdown(comp, "单选下拉", { "选项一", "选项二", "选项三" }, "选项一", nil)
	Comp.button(comp, "普通按钮", false, nil)
	Comp.button(comp, "主要按钮", true, nil)
	Comp.input(comp, "点这里输入文字…", nil)

	-- 设置页
	local set = pageFrames.set
	New("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 0,
		Font = Enum.Font.GothamBold, Text = "设置", TextColor3 = Theme.muted,
		TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, Parent = set,
	})
	Comp.dropdown(set, "主色", { "红", "蓝", "绿", "紫" }, "红", function(opt)
		local map = {
			["红"] = Color3.fromRGB(255, 46, 70),
			["蓝"] = Color3.fromRGB(59, 158, 255),
			["绿"] = Color3.fromRGB(74, 222, 159),
			["紫"] = Color3.fromRGB(167, 108, 255),
		}
		applyAccent(map[opt] or Theme.accent)
	end)
	Comp.slider(set, "卡片透明度", 0, 60, 4, "%", function(v)
		State.transparency = v / 100
	end)
	Comp.slider(set, "圆角", 4, 24, 14, "px", function(v)
		State.corner = v
	end)
	Comp.slider(set, "窗口大小", 70, 115, math.floor(State.scale * 100), "%", function(v)
		State.scale = v / 100
	end)

	--══════════════════════════════════════
	-- [11] 切页逻辑（带保险：动画没跑完也强制显示）
	--══════════════════════════════════════
	function switchPage(pid)
		State.currentPage = pid
		for id, pf in pairs(pageFrames) do
			pf.Visible = (id == pid)
			if id == pid then
				pf.Position = UDim2.new(0, 0, 0, 8)
				tween(pf, EASE_SOFT, { Position = UDim2.new(0, 0, 0, 0) })
				-- 保险：0.6 秒内没显示出来就强制显示
				task.delay(0.6, function()
					if pf.Visible then
						pf.Position = UDim2.new(0, 0, 0, 0)
					end
				end)
			end
		end
		for id, nb in pairs(navButtons) do
			local selected = (id == pid)
			nb.indicator.Visible = selected
			tween(nb.btn, EASE_FAST, { BackgroundTransparency = selected and 0.75 or 1 })
			-- 图标与文字换色
			for _, child in ipairs(nb.btn:GetDescendants()) do
				if child:IsA("TextLabel") then
					tween(child, EASE_FAST, { TextColor3 = selected and Theme.txt or Theme.muted })
				end
			end
		end
	end

	-- 导航点击
	for id, nb in pairs(navButtons) do
		nb.btn.MouseButton1Click:Connect(function()
			switchPage(id)
		end)
	end

	--── 最小化 / 关闭 ──
	minBtn.MouseButton1Click:Connect(function()
		State.minimized = not State.minimized
		if State.minimized then
			tween(sidebar, EASE_FAST, { BackgroundTransparency = 1 })
			sidebar.Visible = false
			content.Visible = false
			tween(win, EASE_SOFT, { Size = UDim2.new(0, W, 0, 44) })
			notify("已最小化，再点一次恢复", "blue")
		else
			sidebar.Visible = true
			content.Visible = true
			tween(sidebar, EASE_FAST, { BackgroundTransparency = 0.5 })
			tween(win, EASE_POP, { Size = UDim2.new(0, W, 0, H) })
		end
	end)

	closeBtn.MouseButton1Click:Connect(function()
		State.closed = true
		-- 关闭动画：缩小到 0.85 倍再隐藏（普通 Frame 没有 GroupTransparency）
		tween(win, EASE_FAST, { Size = UDim2.new(0, W * 0.85, 0, H * 0.85) })
		task.delay(0.25, function()
			win.Visible = false
			reopenBtn.Visible = true
		end)
	end)

	reopenBtn.MouseButton1Click:Connect(function()
		State.closed = false
		reopenBtn.Visible = false
		win.Visible = true
		win.Size = UDim2.new(0, W * 0.85, 0, H * 0.85)
		tween(win, EASE_POP, { Size = UDim2.new(0, W, 0, H) })
	end)

	--── 拖动（只认标题栏，位置全程钳制在屏幕内）──
	titleBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			State.dragging = true
			State.dragStart = Vector2.new(input.Position.X, input.Position.Y)
			State.winStart = win.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if State.dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local dx = input.Position.X - State.dragStart.X
			local dy = input.Position.Y - State.dragStart.Y
			local sx, sy = State.winStart.X.Scale, State.winStart.Y.Scale
			local ox, oy = State.winStart.X.Offset + dx, State.winStart.Y.Offset + dy
			-- 钳制：标题栏永远留在屏幕内
			local halfW = W / 2
			local halfH = H / 2
			ox = clamp(ox, -halfW + 60, halfW - 60)
			oy = clamp(oy, -halfH + 30, halfH - 30)
			win.Position = UDim2.new(sx, ox, sy, oy)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			State.dragging = false
		end
	end)

	-- 启动完成
	switchPage("home")
	notify("殺UI v" .. VERSION .. " 已启动", "good")
end

--═══════════════════════════════════════════
-- [12] 启动入口（整体保护 + 错误可见化）
--═══════════════════════════════════════════
local ok, err = pcall(buildWindow)
if not ok then
	showErrorPanel(err)
end
