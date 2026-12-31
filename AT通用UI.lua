--!nocheck
-- =========================================================================
-- AT SCRIPT · 通用 UI v2.5（Septus 风格：纯黑极简 + 侧栏导航）
-- 结构：左侧栏（主页/功能/设置）+ 白色滑动标记 + 内容区滑动入场
-- 功能：飞行 / 速度 / 跳跃 / 夜视 / 玩家透视 / NPC透视 / 防摔 + 快捷控制面板 + 方向键
-- 适配：手机居中自适应 / 可拖拽 / 折叠徽章 / 右下角通知
-- 配色取自 Septus Hub 源码实值：Main #000 Card #0F0F0F Item #161616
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
-- 1. 主题（Septus 实值）与强调色系统
-- =========================================================================
local Theme = {
	Bg        = Color3.fromRGB(0, 0, 0),
	Card      = Color3.fromRGB(15, 15, 15),
	Item      = Color3.fromRGB(22, 22, 22),
	ItemHover = Color3.fromRGB(31, 31, 31),
	Input     = Color3.fromRGB(10, 10, 10),
	Text      = Color3.fromRGB(245, 245, 245),
	Sub       = Color3.fromRGB(145, 145, 145),
	Muted     = Color3.fromRGB(130, 130, 130),
	Accent    = Color3.fromRGB(45, 125, 245),
	SwitchOn  = Color3.fromRGB(46, 213, 115),
	SwitchOff = Color3.fromRGB(38, 38, 38),
	Green     = Color3.fromRGB(46, 213, 115),
	Red       = Color3.fromRGB(225, 29, 52),
	Stroke    = Color3.fromRGB(150, 150, 150),
	Fast      = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Norm      = TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Smooth    = TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
}
local AnimOn = true

-- 强调色注册表：换色时统一刷新
local accentEls = {}
local function bindAccent(inst, prop)
	table.insert(accentEls, { i = inst, p = prop })
end
local function setAccent(c)
	Theme.Accent = c
	for _, e in ipairs(accentEls) do e.i[e.p] = c end
end

-- =========================================================================
-- 2. 基础控件
-- =========================================================================
local function tw(i, info, props)
	local t = TweenService:Create(i, info, props); t:Play(); return t
end
local function corner(i, r)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = i; return c
end
local function stroke(i, col, tr, th)
	local s = Instance.new("UIStroke"); s.Color = col or Theme.Stroke
	s.Transparency = tr or 0.82; s.Thickness = th or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = i; return s
end
local function label(p, pos, size, text, ts, col, bold, align)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1; l.Position = pos; l.Size = size
	l.Font = bold and Enum.Font.GothamBold or Enum.Font.GothamMedium
	l.TextSize = ts or 12; l.TextColor3 = col or Theme.Text; l.Text = text or ""
	l.TextXAlignment = align or Enum.TextXAlignment.Left; l.ZIndex = 22; l.Parent = p
	return l
end
local function frame(p, pos, size, opts)
	opts = opts or {}
	local f = Instance.new("Frame")
	f.BackgroundColor3 = opts.Color or Theme.Card
	f.BackgroundTransparency = opts.Transparency or 0
	f.BorderSizePixel = 0; f.Position = pos; f.Size = size
	f.ZIndex = opts.ZIndex or 10; f.Parent = p
	if opts.Radius then corner(f, opts.Radius) end
	if opts.Stroke ~= false then stroke(f, opts.StrokeColor, opts.StrokeTrans, opts.StrokeThick) end
	return f
end
-- 按压回弹（极简：轻微缩放）
local function pressFX(b)
	b.MouseButton1Down:Connect(function()
		if not AnimOn then return end
		tw(b, Theme.Fast, { Size = b.Size - UDim2.fromOffset(4, 2) })
	end)
	b.MouseButton1Up:Connect(function()
		tw(b, Theme.Fast, { Size = b.Size + UDim2.fromOffset(4, 2) })
	end)
	b.MouseLeave:Connect(function()
		tw(b, Theme.Fast, { Size = b.Size })
	end)
end
-- 面板登记（透明度统一控制用）
local panels = {}
local function regPanel(f) table.insert(panels, f) end
-- 简单投影
local function cardShadow(f, blur)
	local sh = Instance.new("Frame")
	sh.BackgroundColor3 = Color3.new(0, 0, 0); sh.BackgroundTransparency = 0.72
	sh.BorderSizePixel = 0; sh.ZIndex = f.ZIndex - 1
	sh.Parent = f.Parent
	corner(sh, 10)
	return sh
end

-- =========================================================================
-- 3. GUI / 缩放 / 居中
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

local WIN_W, WIN_H = 800, 540
local curScale = 0.9
local applyWinSize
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

-- =========================================================================
-- 4. 右下角通知（Septus 式）
-- =========================================================================
local notif = frame(holder, UDim2.new(1, -16, 1, -16), UDim2.fromOffset(240, 56), {
	Color = Theme.Card, Radius = 8, ZIndex = 200, StrokeColor = Theme.Stroke, StrokeTrans = 0.85,
})
notif.AnchorPoint = Vector2.new(1, 1); notif.Visible = false
regPanel(notif)
local notifTitle = label(notif, UDim2.fromOffset(12, 8), UDim2.fromOffset(216, 16), "提示", 12, Theme.Text, true)
local notifText = label(notif, UDim2.fromOffset(12, 26), UDim2.fromOffset(216, 14), "", 11, Theme.Sub)
notifText.ZIndex = 202
local notifToken = 0
local function notify(title, msg)
	notifToken += 1; local tk = notifToken
	notifTitle.Text = title; notifText.Text = msg
	notif.Visible = true; notif.Position = UDim2.new(1, -16, 1, 10)
	tw(notif, Theme.Smooth, { Position = UDim2.new(1, -16, 1, -16) })
	task.delay(1.8, function()
		if notifToken == tk then
			tw(notif, Theme.Norm, { Position = UDim2.new(1, -16, 1, 10) })
			task.delay(0.3, function() if notifToken == tk then notif.Visible = false end end)
		end
	end)
end
local function showToast(msg) notify("提示", msg) end -- 兼容旧调用

-- =========================================================================
-- 5. 折叠徽章
-- =========================================================================
local badge = Instance.new("TextButton")
badge.Text = ""; badge.AutoButtonColor = false
badge.BackgroundColor3 = Theme.Card
badge.AnchorPoint = Vector2.new(0, 1); badge.Position = UDim2.new(0, 16, 1, -16)
badge.Size = UDim2.fromOffset(56, 56); badge.Visible = false
badge.ZIndex = 85; badge.Parent = holder
corner(badge, 10); stroke(badge, Theme.Stroke, 0.7, 1)
label(badge, UDim2.fromOffset(0, 8), UDim2.fromScale(1, 24), "AT", 16, Theme.Text, true, Enum.TextXAlignment.Center)
local badgeSub = label(badge, UDim2.fromOffset(0, 32), UDim2.fromScale(1, 14), "展开", 9, Theme.Accent, true, Enum.TextXAlignment.Center)
bindAccent(badgeSub, "TextColor3")

-- =========================================================================
-- 6. 主窗口（纯黑 + 圆角10 + 顶栏 + 侧栏）
-- =========================================================================
local shadow = Instance.new("Frame")
shadow.BackgroundColor3 = Color3.new(0, 0, 0); shadow.BackgroundTransparency = 0.68
shadow.BorderSizePixel = 0; shadow.AnchorPoint = Vector2.new(0.5, 0.5)
shadow.Position = UDim2.new(0.5, 0, 0.5, 8); shadow.Size = UDim2.fromOffset(WIN_W, WIN_H)
shadow.ZIndex = 8; shadow.Parent = holder
corner(shadow, 10)

local win = Instance.new("Frame")
win.BackgroundColor3 = Theme.Bg
win.BorderSizePixel = 0; win.Active = false
win.AnchorPoint = Vector2.new(0.5, 0.5); win.Position = UDim2.new(0.5, 0, 0.5, 0)
win.Size = UDim2.fromOffset(WIN_W, WIN_H); win.ClipsDescendants = true
win.ZIndex = 10; win.Parent = holder
corner(win, 10)
stroke(win, Theme.Stroke, 0.85, 1)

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
	tw(win, Theme.Smooth, { BackgroundTransparency = 0, Size = winSize(1) })
end)

-- 顶栏
local header = Instance.new("Frame")
header.BackgroundColor3 = Theme.Card; header.BorderSizePixel = 0
header.Position = UDim2.fromOffset(0, 0); header.Size = UDim2.new(1, 0, 0, 52)
header.ZIndex = 12; header.Parent = win
corner(header, 10)

local headerFlat = Instance.new("Frame") -- 盖住顶栏底部圆角
headerFlat.BackgroundColor3 = Theme.Card; headerFlat.BorderSizePixel = 0
headerFlat.Position = UDim2.fromOffset(0, 26); headerFlat.Size = UDim2.new(1, 0, 0, 26)
headerFlat.ZIndex = 12; headerFlat.Parent = header

-- Logo 图标（手绘：外框六边形 + 内圈）
local logoBox = frame(header, UDim2.fromOffset(14, 11), UDim2.fromOffset(30, 30), {
	Color = Theme.Item, Radius = 8, ZIndex = 14, StrokeTrans = 0.8,
})
local logoInner = frame(logoBox, UDim2.fromOffset(9, 9), UDim2.fromOffset(12, 12), {
	Color = Theme.Accent, Radius = 3, ZIndex = 15, Stroke = false,
})
bindAccent(logoInner, "BackgroundColor3")
label(header, UDim2.fromOffset(54, 10), UDim2.fromOffset(200, 20), "AT SCRIPT", 15, Theme.Text, true)
label(header, UDim2.fromOffset(54, 30), UDim2.fromOffset(200, 12), "通用脚本界面", 10, Theme.Muted)
local verLabel = label(header, UDim2.new(1, -110, 0, 18), UDim2.fromOffset(90, 16), "v2.5", 11, Theme.Muted, false, Enum.TextXAlignment.Right)

-- 关闭按钮（手绘 X）
local closeBtn = Instance.new("TextButton")
closeBtn.Text = ""; closeBtn.AutoButtonColor = false
closeBtn.BackgroundColor3 = Theme.Item
closeBtn.AnchorPoint = Vector2.new(1, 0); closeBtn.Position = UDim2.new(1, -14, 0, 11)
closeBtn.Size = UDim2.fromOffset(30, 30); closeBtn.ZIndex = 14; closeBtn.Parent = header
corner(closeBtn, 8)
local x1 = frame(closeBtn, UDim2.new(0.5, -8, 0.5, -1), UDim2.fromOffset(16, 2), { Color = Theme.Sub, Radius = 1, ZIndex = 15, Stroke = false })
x1.Rotation = 45
local x2 = frame(closeBtn, UDim2.new(0.5, -8, 0.5, -1), UDim2.fromOffset(16, 2), { Color = Theme.Sub, Radius = 1, ZIndex = 15, Stroke = false })
x2.Rotation = -45
pressFX(closeBtn)

-- =========================================================================
-- 7. 侧栏 + 白色滑动标记
-- =========================================================================
local sidebar = Instance.new("Frame")
sidebar.BackgroundColor3 = Theme.Bg; sidebar.BorderSizePixel = 0
sidebar.Position = UDim2.fromOffset(0, 52); sidebar.Size = UDim2.new(0, 150, 1, -52)
sidebar.ZIndex = 12; sidebar.Parent = win

local marker = Instance.new("Frame")
marker.BackgroundColor3 = Color3.fromRGB(255, 255, 255); marker.BackgroundTransparency = 0.92
marker.BorderSizePixel = 0; marker.Position = UDim2.fromOffset(15, 12)
marker.Size = UDim2.new(1, -30, 0, 34); marker.ZIndex = 13; marker.Parent = sidebar
corner(marker, 7)

local views, tabBtns = {}, {}
local function makeTab(name, posY, text)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Text = text; btn.Font = Enum.Font.GothamMedium; btn.TextSize = 14
	btn.TextColor3 = Theme.Sub; btn.TextXAlignment = Enum.TextXAlignment.Left
	btn.AutoButtonColor = false; btn.BackgroundTransparency = 1
	btn.Position = UDim2.new(0, 15, 0, posY); btn.Size = UDim2.new(1, -30, 0, 34)
	btn.ZIndex = 14; btn.Parent = sidebar
	local view = Instance.new("Frame")
	view.Name = name; view.BackgroundTransparency = 1; view.BorderSizePixel = 0
	view.Position = UDim2.new(0, 166, 0, 12); view.Size = UDim2.new(1, -182, 1, -24)
	view.ZIndex = 12; view.Visible = false; view.Parent = win
	views[name] = view; tabBtns[name] = btn
	return btn
end
makeTab("home", 12, "主页")
makeTab("feat", 50, "功能")
makeTab("set", 88, "设置")

local activeTab = "home"
local switchTab -- 前向声明
local function moveMarker(btn, animate)
	local goal = btn.Position
	if animate and AnimOn then
		tw(marker, Theme.Smooth, { Position = goal })
	else
		marker.Position = goal
	end
end
switchTab = function(name)
	if name == activeTab then return end
	local prev, order = activeTab, { home = 1, feat = 2, set = 3 }
	local dir = (order[name] or 0) >= (order[prev] or 0) and 1 or -1
	activeTab = name
	for n, b in pairs(tabBtns) do
		b.TextColor3 = (n == name) and Theme.Text or Theme.Sub
	end
	moveMarker(tabBtns[name], true)
	for n, v in pairs(views) do
		if n == name then
			v.Visible = true
			if AnimOn then
				v.Position = UDim2.new(0, 166, 0, 12 + 14 * dir)
				tw(v, Theme.Smooth, { Position = UDim2.new(0, 166, 0, 12) })
			end
		else
			v.Visible = false
		end
	end
end
for n, b in pairs(tabBtns) do
	b.MouseButton1Click:Connect(function() switchTab(n) end)
end
tabBtns.home.TextColor3 = Theme.Text
marker.Position = tabBtns.home.Position
views.home.Visible = true

-- =========================================================================
-- 8. 内容控件：分区卡 / 行 / 开关 / 滑条
-- =========================================================================
local function sectCard(parent, iconDraw, title, desc)
	local card = frame(parent, UDim2.new(1, 0, 0, 0), UDim2.new(1, 0, 0, 0), {
		Color = Theme.Card, Radius = 8, ZIndex = 14, StrokeTrans = 0.9,
	})
	card.AutomaticSize = Enum.AutomaticSize.Y
	regPanel(card)
	if iconDraw then
		local holder2 = Instance.new("Frame")
		holder2.BackgroundTransparency = 1; holder2.Position = UDim2.fromOffset(14, 14)
		holder2.Size = UDim2.fromOffset(18, 18); holder2.ZIndex = 15; holder2.Parent = card
		iconDraw(holder2)
	end
	label(card, UDim2.fromOffset(iconDraw and 40 or 14, 12), UDim2.new(1, -160, 0, 16), title, 14, Theme.Text, true)
	label(card, UDim2.fromOffset(iconDraw and 40 or 14, 30), UDim2.new(1, -160, 0, 14), desc, 11, Theme.Muted)
	local list = Instance.new("Frame")
	list.BackgroundTransparency = 1; list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(14, 50); list.Size = UDim2.new(1, -28, 0, 0)
	list.AutomaticSize = Enum.AutomaticSize.Y
	list.ZIndex = 15; list.Parent = card
	local ll = Instance.new("UIListLayout")
	ll.Padding = UDim.new(0, 8); ll.SortOrder = Enum.SortOrder.LayoutLayoutOrder or Enum.SortOrder.LayoutOrder
	ll.Parent = list
	return card, list
end

local function addRow(list, title, desc, layoutOrder)
	local row = Instance.new("Frame")
	row.BackgroundColor3 = Theme.Item; row.BorderSizePixel = 0
	row.Size = UDim2.new(1, 0, 0, 44)
	row.ZIndex = 16; row.Parent = list
	corner(row, 7)
	label(row, UDim2.fromOffset(12, 8), UDim2.new(1, -140, 0, 16), title, 13, Theme.Text, true)
	if desc then
		label(row, UDim2.fromOffset(12, 25), UDim2.new(1, -140, 0, 13), desc, 11, Theme.Muted)
	end
	row.MouseEnter:Connect(function() row.BackgroundColor3 = Theme.ItemHover end)
	row.MouseLeave:Connect(function() row.BackgroundColor3 = Theme.Item end)
	return row
end

-- 胶囊开关 40x22
local function mkSwitch(row)
	local sw = Instance.new("TextButton")
	sw.Text = ""; sw.AutoButtonColor = false
	sw.BackgroundColor3 = Theme.SwitchOff
	sw.AnchorPoint = Vector2.new(1, 0.5); sw.Position = UDim2.new(1, -12, 0.5, 0)
	sw.Size = UDim2.fromOffset(40, 22); sw.ZIndex = 18; sw.Parent = row
	corner(sw, 999)
	local knob = Instance.new("Frame")
	knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255); knob.BorderSizePixel = 0
	knob.Position = UDim2.fromOffset(3, 3); knob.Size = UDim2.fromOffset(16, 16)
	knob.ZIndex = 19; knob.Parent = sw
	corner(knob, 999)
	local state = false
	local api = {}
	function api.set(on, silent)
		state = on
		sw.BackgroundColor3 = on and Theme.SwitchOn or Theme.SwitchOff
		knob.Position = on and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3)
		if not silent and AnimOn then
			tw(knob, Theme.Fast, { Position = on and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3) })
		end
	end
	function api.get() return state end
	function api.toggle() api.set(not state) end
	sw.MouseButton1Click:Connect(function() api.toggle() end)
	return api
end

-- 滑条行（标题+数值 / 轨道 / 可拖动）
local function mkSliderRow(list, title, min, max, init, onChange, layoutOrder)
	local row = Instance.new("Frame")
	row.BackgroundColor3 = Theme.Item; row.BorderSizePixel = 0
	row.Size = UDim2.new(1, 0, 0, 56)
	row.ZIndex = 16; row.Parent = list
	corner(row, 7)
	label(row, UDim2.fromOffset(12, 8), UDim2.new(1, -140, 0, 16), title, 13, Theme.Text, true)
	local valLabel = label(row, UDim2.new(1, -70, 0, 8), UDim2.fromOffset(58, 16), tostring(init), 12, Theme.Text, true, Enum.TextXAlignment.Right)
	local slider = Instance.new("TextButton")
	slider.Text = ""; slider.AutoButtonColor = false
	slider.BackgroundColor3 = Theme.SwitchOff
	slider.Position = UDim2.fromOffset(12, 36); slider.Size = UDim2.new(1, -24, 0, 6)
	slider.ZIndex = 17; slider.Parent = row
	corner(slider, 999)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Theme.Accent; fill.BorderSizePixel = 0
	fill.Size = UDim2.new((init - min) / (max - min), 0, 1, 0)
	fill.ZIndex = 18; fill.Parent = slider; corner(fill, 999)
	bindAccent(fill, "BackgroundColor3")
	local knob = Instance.new("Frame")
	knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255); knob.BorderSizePixel = 0
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.new((init - min) / (max - min), 0, 0.5, 0)
	knob.Size = UDim2.fromOffset(14, 14); knob.ZIndex = 19; knob.Parent = slider
	corner(knob, 999)
	local api = {}
	local function setV(v, silent)
		v = math.clamp(math.floor(v + 0.5), min, max)
		local r = (v - min) / (max - min)
		fill.Size = UDim2.new(r, 0, 1, 0)
		knob.Position = UDim2.new(r, 0, 0.5, 0)
		valLabel.Text = tostring(v)
		if onChange then onChange(v) end
		return v
	end
	api.set = setV
	api.get = function() return tonumber(valLabel.Text) end
	local function byX(x)
		local left = slider.AbsolutePosition.X
		local w = math.max(1, slider.AbsoluteSize.X)
		setV(min + math.clamp((x - left) / w, 0, 1) * (max - min))
	end
	slider.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then byX(i.Position.X) end
	end)
	slider.InputChanged:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
			if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or #UserInputService:GetTouches() > 0 then byX(i.Position.X) end
		end
	end)
	return api
end

-- 数值输入行（输入框 + 应用按钮）
local function mkInputRow(list, title, init, onApply, layoutOrder)
	local row = Instance.new("Frame")
	row.BackgroundColor3 = Theme.Item; row.BorderSizePixel = 0
	row.Size = UDim2.new(1, 0, 0, 44)
	row.ZIndex = 16; row.Parent = list
	corner(row, 7)
	label(row, UDim2.fromOffset(12, 14), UDim2.new(1, -160, 0, 16), title, 13, Theme.Text, true)
	local box = Instance.new("TextBox")
	box.Text = tostring(init); box.PlaceholderText = "输入数值"
	box.PlaceholderColor3 = Theme.Muted; box.TextColor3 = Theme.Text
	box.Font = Enum.Font.GothamMedium; box.TextSize = 12
	box.BackgroundColor3 = Theme.Input
	box.AnchorPoint = Vector2.new(1, 0.5); box.Position = UDim2.new(1, -104, 0.5, 0)
	box.Size = UDim2.fromOffset(84, 28)
	box.ZIndex = 18; box.Parent = row; corner(box, 7); stroke(box, Theme.Stroke, 0.85, 1)
	local btn = Instance.new("TextButton")
	btn.Text = "应用"; btn.Font = Enum.Font.GothamBold; btn.TextSize = 12
	btn.TextColor3 = Theme.Text; btn.AutoButtonColor = false
	btn.BackgroundColor3 = Theme.Accent
	btn.AnchorPoint = Vector2.new(1, 0.5); btn.Position = UDim2.new(1, -12, 0.5, 0)
	btn.Size = UDim2.fromOffset(84, 28)
	btn.ZIndex = 18; btn.Parent = row; corner(btn, 7)
	bindAccent(btn, "BackgroundColor3")
	pressFX(btn)
	btn.MouseButton1Click:Connect(function() onApply(box) end)
	box.FocusLost:Connect(function(enter) if enter then onApply(box) end end)
	return box
end

-- =========================================================================
-- 9. 主页视图（服务器信息）
-- =========================================================================
do
	local card, list = sectCard(views.home, function(h)
		local c = frame(h, UDim2.fromOffset(0, 0), UDim2.fromOffset(18, 18), { Color = Theme.Accent, Radius = 9, ZIndex = 16, Stroke = false })
		bindAccent(c, "BackgroundColor3")
	end, "服务器状态", "当前服务器实时信息")
	local rowOnline = addRow(list, "连接状态", "脚本已加载并运行")
	local onlineTag = label(rowOnline, UDim2.new(1, -80, 0, 13), UDim2.fromOffset(60, 16), "在线", 12, Theme.Green, true, Enum.TextXAlignment.Right)
	local rowPlr = addRow(list, "玩家数量", "当前服务器玩家人数")
	local plrTag = label(rowPlr, UDim2.new(1, -80, 0, 13), UDim2.fromOffset(60, 13), tostring(#Players:GetPlayers()), 12, Theme.Text, true, Enum.TextXAlignment.Right)
	local rowFps = addRow(list, "帧率", "实时帧率监控")
	local fpsTag = label(rowFps, UDim2.new(1, -80, 0, 13), UDim2.fromOffset(60, 13), "60 FPS", 12, Theme.Text, true, Enum.TextXAlignment.Right)
	local frames = 0; local lastT = os.clock()
	RunService.RenderStepped:Connect(function()
		frames += 1
		local now = os.clock()
		if now - lastT >= 1 then
			fpsTag.Text = frames .. " FPS"
			frames = 0; lastT = now
		end
	end)
	task.spawn(function()
		while gui.Parent do
			plrTag.Text = tostring(#Players:GetPlayers())
			task.wait(3)
		end
	end)
end

-- =========================================================================
-- 10. 功能视图（开关 + 滑条 + 输入；逻辑在第 12 节接线）
-- =========================================================================
local swFly, swNV, swNpc, swPlr, swNoFall
local spdSlider, jmpSlider
do
	local cardMove, listMove = sectCard(views.feat, function(h)
		frame(h, UDim2.fromOffset(2, 6), UDim2.fromOffset(14, 2), { Color = Theme.Text, Radius = 1, ZIndex = 16, Stroke = false })
		frame(h, UDim2.fromOffset(6, 10), UDim2.fromOffset(10, 2), { Color = Theme.Text, Radius = 1, ZIndex = 16, Stroke = false })
		frame(h, UDim2.fromOffset(10, 14), UDim2.fromOffset(6, 2), { Color = Theme.Text, Radius = 1, ZIndex = 16, Stroke = false })
	end, "移动", "飞行与移动参数")

	local rowFly = addRow(listMove, "飞行", "方向跟镜头走，配合快捷面板升降")
	swFly = mkSwitch(rowFly)
	spdSlider = mkSliderRow(listMove, "移动速度", 8, 200, 16, nil)
	mkInputRow(listMove, "速度输入", 16, function(box)
		local n = tonumber(box.Text)
		if n then spdSlider.set(n); showToast("速度 " .. spdSlider.get()) else showToast("请输入 8~200 的数字") end
	end)
	jmpSlider = mkSliderRow(listMove, "跳跃高度", 8, 200, 50, nil)
	mkInputRow(listMove, "跳跃输入", 50, function(box)
		local n = tonumber(box.Text)
		if n then jmpSlider.set(n); showToast("跳跃 " .. jmpSlider.get()) else showToast("请输入 8~200 的数字") end
	end)

	local cardVis, listVis = sectCard(views.feat, function(h)
		frame(h, UDim2.fromOffset(1, 5), UDim2.fromOffset(16, 8), { Color = Theme.Text, Radius = 4, ZIndex = 16, Stroke = false })
		frame(h, UDim2.fromOffset(6, 8), UDim2.fromOffset(6, 6), { Color = Theme.Bg, Radius = 3, ZIndex = 17, Stroke = false })
	end, "视觉", "透视与画面增强")
	local rowNV = addRow(listVis, "夜视", "提亮黑暗环境")
	swNV = mkSwitch(rowNV)
	local rowPlr = addRow(listVis, "玩家透视", "隔墙显示其他玩家轮廓")
	swPlr = mkSwitch(rowPlr)
	local rowNpc = addRow(listVis, "NPC 透视", "隔墙显示 NPC 轮廓")
	swNpc = mkSwitch(rowNpc)
	local rowNoFall = addRow(listVis, "防摔", "落地不受摔伤")
	swNoFall = mkSwitch(rowNoFall)
	swNoFall.set(true, true)
end

-- =========================================================================
-- 11. 设置视图（强调色 / 动画 / 透明度 / 重置）
-- =========================================================================
local swAnim
local winT = 0 -- 窗口透明度
do
	local cardTheme, listTheme = sectCard(views.set, function(h)
		local c = frame(h, UDim2.fromOffset(0, 0), UDim2.fromOffset(18, 18), { Color = Theme.Accent, Radius = 9, ZIndex = 16, Stroke = false })
		bindAccent(c, "BackgroundColor3")
	end, "主题", "整体强调色，应用到开关、滑条与高亮")
	local rowAccent = addRow(listTheme, "强调色", "点击切换")
	local dots = { Color3.fromRGB(225, 29, 52), Color3.fromRGB(45, 125, 245), Color3.fromRGB(155, 100, 245), Color3.fromRGB(0, 225, 225), Color3.fromRGB(255, 130, 200) }
	for i, c in ipairs(dots) do
		local d = Instance.new("TextButton")
		d.Text = ""; d.AutoButtonColor = false
		d.BackgroundColor3 = c
		d.Position = UDim2.new(1, -12 - (5 - i + 1) * 30, 0.5, -9)
		d.Size = UDim2.fromOffset(18, 18); d.ZIndex = 18; d.Parent = rowAccent
		corner(d, 999)
		local ring = stroke(d, Theme.Text, 1, 1.5); ring.Enabled = (c == Theme.Accent)
		d.MouseButton1Click:Connect(function()
			setAccent(c)
			for _, other in ipairs(rowAccent:GetChildren()) do
				local s = other:IsA("Frame") and other:FindFirstChildOfClass("UIStroke")
			end
			for _, ch in ipairs(rowAccent:GetChildren()) do
				if ch:IsA("TextButton") then
					local s = ch:FindFirstChildOfClass("UIStroke")
					if s then s.Enabled = (ch == d) end
				end
			end
			showToast("强调色已切换")
		end)
	end
	local rowAnim = addRow(listTheme, "动画效果", "关闭后页面切换与按压动画暂停")
	swAnim = mkSwitch(rowAnim)
	swAnim.set(true, true)
	local ptSlider = mkSliderRow(listTheme, "界面透明度", 0, 100, 0, function(v)
		winT = v / 100 * 0.6
		win.BackgroundTransparency = winT
	end)

	local cardReset = frame(views.set, UDim2.new(1, 0, 0, 0), UDim2.new(1, 0, 0, 0), {
		Color = Theme.Card, Radius = 8, ZIndex = 14, StrokeTrans = 0.9,
	})
	cardReset.AutomaticSize = Enum.AutomaticSize.Y
	local resetBtn = Instance.new("TextButton")
	resetBtn.Text = "重置全部"; resetBtn.Font = Enum.Font.GothamBold; resetBtn.TextSize = 13
	resetBtn.TextColor3 = Theme.Text; resetBtn.AutoButtonColor = false
	resetBtn.BackgroundColor3 = Theme.Item
	resetBtn.Position = UDim2.fromOffset(14, 14); resetBtn.Size = UDim2.new(1, -28, 0, 40)
	resetBtn.ZIndex = 16; resetBtn.Parent = cardReset
	corner(resetBtn, 7)
	pressFX(resetBtn)
	resetBtn.MouseButton1Click:Connect(function()
		spdSlider.set(16); jmpSlider.set(50)
		swFly.set(false, true); swNV.set(false, true)
		swPlr.set(false, true); swNpc.set(false, true)
		swNoFall.set(true, true); swAnim.set(true, true)
		winT = 0; win.BackgroundTransparency = 0
		setAccent(Color3.fromRGB(45, 125, 245))
		for _, ch in ipairs(rowAccent:GetChildren()) do
			if ch:IsA("TextButton") then
				local s = ch:FindFirstChildOfClass("UIStroke")
				if s then s.Enabled = (ch.BackgroundColor3 == Theme.Accent) end
			end
		end
		showToast("已恢复默认设置")
	end)
end

-- 关闭按钮
doClose = nil -- 前向声明，第 13 节赋值
closeBtn.MouseButton1Click:Connect(function() if doClose then doClose() end end)

-- =========================================================================
-- 12. 折叠 / 拖拽
-- =========================================================================
local setMin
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
		tw(win, Theme.Smooth, { BackgroundTransparency = winT, Size = winSize(1) })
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
-- 13. 功能核心（速度 / 飞行 / 夜视 / 透视 / 防摔）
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
-- 14. 界面接线（开关 ↔ 功能）
-- =========================================================================
local function syncSliders()
	spdSlider.set(Extras.Speed)
	jmpSlider.set(Extras.Jump)
end
swFly.MouseButton1Click:Connect(function()
	setFly(not Extras.Fly)
	swFly.set(Extras.Fly, true)
	syncSliders()
end)
swNV.MouseButton1Click:Connect(function()
	setNV(not Extras.NV)
	swNV.set(Extras.NV, true)
end)
swPlr.MouseButton1Click:Connect(function()
	Extras.Plr = not Extras.Plr
	swPlr.set(Extras.Plr, true)
	if not Extras.Plr then
		for m in pairs(espEntries) do if Players:GetPlayerFromCharacter(m) then removeEsp(m) end end
	end
end)
swNpc.MouseButton1Click:Connect(function()
	Extras.Npc = not Extras.Npc
	swNpc.set(Extras.Npc, true)
	if not Extras.Npc then
		for m in pairs(espEntries) do if not Players:GetPlayerFromCharacter(m) then removeEsp(m) end end
	end
end)
swNoFall.MouseButton1Click:Connect(function()
	Extras.NoFall = not Extras.NoFall
	swNoFall.set(Extras.NoFall, true)
end)
swAnim.MouseButton1Click:Connect(function()
	AnimOn = swAnim.get()
end)

-- =========================================================================
-- 15. 快捷控制面板（默认收起，含速度滑条 + 直接输入 + 升降）
-- =========================================================================
local ctrl = frame(holder, UDim2.new(0, 82, 1, -16), UDim2.fromOffset(208, 310), {
	Color = Theme.Card, Radius = 10, ZIndex = 95, StrokeTrans = 0.85,
})
ctrl.AnchorPoint = Vector2.new(0, 1); ctrl.Visible = false
regPanel(ctrl)
label(ctrl, UDim2.fromOffset(12, 8), UDim2.fromOffset(180, 16), "快捷控制", 11, Theme.Sub, true)

local function cbtn(x, y, text, fn)
	local b = Instance.new("TextButton")
	b.Text = text; b.Font = Enum.Font.GothamBold; b.TextSize = 11
	b.TextColor3 = Theme.Text; b.AutoButtonColor = false
	b.BackgroundColor3 = Theme.Item
	b.Position = UDim2.fromOffset(x, y); b.Size = UDim2.fromOffset(88, 26)
	b.ZIndex = 96; b.Parent = ctrl; corner(b, 7)
	b.MouseButton1Click:Connect(fn)
	pressFX(b)
	return b
end

local bFly = cbtn(10, 30, "飞行:关", function()
	setFly(not Extras.Fly)
	bFly.Text = Extras.Fly and "飞行:开" or "飞行:关"
	bFly.BackgroundColor3 = Extras.Fly and Theme.Accent or Theme.Item
	swFly.set(Extras.Fly, true)
end)
local bNV = cbtn(104, 30, "夜视:关", function()
	setNV(not Extras.NV)
	bNV.Text = Extras.NV and "夜视:开" or "夜视:关"
	bNV.BackgroundColor3 = Extras.NV and Theme.Accent or Theme.Item
	swNV.set(Extras.NV, true)
end)
local bNpc = cbtn(10, 60, "NPC:关", function()
	Extras.Npc = not Extras.Npc
	bNpc.Text = Extras.Npc and "NPC:开" or "NPC:关"
	bNpc.BackgroundColor3 = Extras.Npc and Theme.Accent or Theme.Item
	swNpc.set(Extras.Npc, true)
	if not Extras.Npc then for m in pairs(espEntries) do if not Players:GetPlayerFromCharacter(m) then removeEsp(m) end end end
end)
local bPlr = cbtn(104, 60, "玩家:关", function()
	Extras.Plr = not Extras.Plr
	bPlr.Text = Extras.Plr and "玩家:开" or "玩家:关"
	bPlr.BackgroundColor3 = Extras.Plr and Theme.Accent or Theme.Item
	swPlr.set(Extras.Plr, true)
	if not Extras.Plr then for m in pairs(espEntries) do if Players:GetPlayerFromCharacter(m) then removeEsp(m) end end end
end)

-- 速度：滑动条 + 直接输入
local spdLabel = label(ctrl, UDim2.fromOffset(12, 94), UDim2.fromOffset(180, 14), "移动速度：16", 10, Theme.Sub, true)
local slider = Instance.new("TextButton")
slider.Text = ""; slider.AutoButtonColor = false
slider.BackgroundColor3 = Theme.SwitchOff
slider.Position = UDim2.fromOffset(10, 112); slider.Size = UDim2.fromOffset(186, 8)
slider.ZIndex = 96; slider.Parent = ctrl; corner(slider, 999)
local fill = Instance.new("Frame")
fill.BackgroundColor3 = Theme.Accent; fill.BorderSizePixel = 0
fill.Size = UDim2.new((Extras.Speed - 8) / 192, 0, 1, 0); fill.ZIndex = 97; fill.Parent = slider; corner(fill, 999)
bindAccent(fill, "BackgroundColor3")

local spdInput
local function setSpeed(v)
	v = math.clamp(math.floor(v + 0.5), 8, 200)
	Extras.Speed = v; applyStats()
	local r = (v - 8) / 192
	fill.Size = UDim2.new(r, 0, 1, 0)
	spdLabel.Text = "移动速度：" .. v
	spdSlider.set(v)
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
spdInput.BackgroundColor3 = Theme.Input
spdInput.Position = UDim2.fromOffset(10, 128); spdInput.Size = UDim2.fromOffset(88, 28)
spdInput.ZIndex = 96; spdInput.Parent = ctrl; corner(spdInput, 7); stroke(spdInput, Theme.Stroke, 0.85, 1)

local applyBtn = Instance.new("TextButton")
applyBtn.Text = "应用"; applyBtn.Font = Enum.Font.GothamBold; applyBtn.TextSize = 12
applyBtn.TextColor3 = Theme.Text; applyBtn.AutoButtonColor = false
applyBtn.BackgroundColor3 = Theme.Accent
applyBtn.Position = UDim2.fromOffset(104, 128); applyBtn.Size = UDim2.fromOffset(92, 28)
applyBtn.ZIndex = 96; applyBtn.Parent = ctrl; corner(applyBtn, 7)
bindAccent(applyBtn, "BackgroundColor3")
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
jSlider.BackgroundColor3 = Theme.SwitchOff
jSlider.Position = UDim2.fromOffset(10, 180); jSlider.Size = UDim2.fromOffset(186, 8)
jSlider.ZIndex = 96; jSlider.Parent = ctrl; corner(jSlider, 999)
local jFill = Instance.new("Frame")
jFill.BackgroundColor3 = Theme.Accent; jFill.BorderSizePixel = 0
jFill.Size = UDim2.new((Extras.Jump - 8) / 192, 0, 1, 0); jFill.ZIndex = 97; jFill.Parent = jSlider; corner(jFill, 999)
bindAccent(jFill, "BackgroundColor3")

local jmpInput
local function setJump(v)
	v = math.clamp(math.floor(v + 0.5), 8, 200)
	Extras.Jump = v; applyStats()
	local r = (v - 8) / 192
	jFill.Size = UDim2.new(r, 0, 1, 0)
	jmpLabel.Text = "跳跃高度：" .. v
	jmpSlider.set(v)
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
jmpInput.BackgroundColor3 = Theme.Input
jmpInput.Position = UDim2.fromOffset(10, 196); jmpInput.Size = UDim2.fromOffset(88, 28)
jmpInput.ZIndex = 96; jmpInput.Parent = ctrl; corner(jmpInput, 7); stroke(jmpInput, Theme.Stroke, 0.85, 1)

local jApplyBtn = Instance.new("TextButton")
jApplyBtn.Text = "应用"; jApplyBtn.Font = Enum.Font.GothamBold; jApplyBtn.TextSize = 12
jApplyBtn.TextColor3 = Theme.Text; jApplyBtn.AutoButtonColor = false
jApplyBtn.BackgroundColor3 = Theme.Accent
jApplyBtn.Position = UDim2.fromOffset(104, 196); jApplyBtn.Size = UDim2.fromOffset(92, 28)
jApplyBtn.ZIndex = 96; jApplyBtn.Parent = ctrl; corner(jApplyBtn, 7)
bindAccent(jApplyBtn, "BackgroundColor3")
pressFX(jApplyBtn)
local function applyJumpInput()
	local n = tonumber(jmpInput.Text)
	if n then setJump(n) else showToast("请输入 8~200 的数字") end
end
jApplyBtn.MouseButton1Click:Connect(applyJumpInput)
jmpInput.FocusLost:Connect(function(enter) if enter then applyJumpInput() end end)

-- 上升/下降按住持续生效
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
	b.BackgroundColor3 = Theme.Item
	b.Position = UDim2.fromOffset(x, y); b.Size = UDim2.fromOffset(38, 38)
	b.ZIndex = 96; b.Parent = dpad; corner(b, 8)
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
toggle.BackgroundColor3 = Theme.Item
toggle.AnchorPoint = Vector2.new(0, 1); toggle.Position = UDim2.new(0, 82, 1, -16)
toggle.Size = UDim2.fromOffset(62, 26); toggle.ZIndex = 96; toggle.Parent = holder
corner(toggle, 999)
pressFX(toggle)
toggle.MouseButton1Click:Connect(function()
	ctrl.Visible = not ctrl.Visible
	dpad.Visible = ctrl.Visible and Extras.Fly
	toggle.Position = ctrl.Visible and UDim2.new(0, 82, 1, -332) or UDim2.new(0, 82, 1, -16)
end)

-- 飞行开关联动显示方向键
local origSetFly = setFly
setFly = function(on)
	origSetFly(on)
	dpad.Visible = on and ctrl.Visible
	bFly.Text = on and "飞行:开" or "飞行:关"
	bFly.BackgroundColor3 = on and Theme.Accent or Theme.Item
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

notify("AT SCRIPT", "v2.5 已就绪")
