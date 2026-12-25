--[[
    AT HUB — 自研界面库 · 基础框架
    v2.0.5  错误面板升级：复制错误 + 重新启动
    加载即自启动，弹出主界面。
    本版为基础框架：窗口 / 页签 / 基础组件 / 通知，后续版本在此基础上扩展。
]]

local AT_VERSION = "v2.0.5"

-- ============================================================
-- 服务
-- ============================================================
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui")

-- 跨加载防重复：清掉旧界面和旧恢复钮（每次执行都是新环境，局部变量不可靠）
do
	local oldGui = PlayerGui:FindFirstChild("ATHub")
	if oldGui then oldGui:Destroy() end
	local oldHub = PlayerGui:FindFirstChild("ATHubRestore")
	if oldHub then oldHub:Destroy() end
end

-- ============================================================
-- 配置（银灰渐变浅色系：黑到白过渡，不压屏幕）
-- ============================================================
local CONF = {
	version    = AT_VERSION,
	-- 窗口渐变两端（上深下浅，冷灰调）
	gradTop    = Color3.fromRGB(70, 74, 86),
	gradBottom = Color3.fromRGB(138, 142, 152),
	panel      = Color3.fromRGB(255, 255, 255), -- 侧栏：半透明白
	panelT     = 0.85,
	card       = Color3.fromRGB(255, 255, 255), -- 卡片：半透明白
	cardT      = 0.72,
	cardHoverT = 0.58,
	accent     = Color3.fromRGB(80, 100, 235),
	txtMain    = Color3.fromRGB(30, 32, 40),
	txtSub     = Color3.fromRGB(76, 80, 92),
	txtDim     = Color3.fromRGB(110, 114, 126),
	stroke     = Color3.fromRGB(255, 255, 255), -- 描边：半透明白
	strokeT    = 0.55,
	danger     = Color3.fromRGB(220, 60, 60),
	font       = Enum.Font.GothamMedium,
	fontBold   = Enum.Font.GothamBold,
}

-- ============================================================
-- 工具
-- ============================================================
local function new(cls, props, parent)
	local inst = Instance.new(cls)
	for k, v in pairs(props or {}) do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function corner(parent, r)
	return new("UICorner", { CornerRadius = UDim.new(0, r or 10) }, parent)
end

local function stroke(parent, color, thickness, transparency)
	return new("UIStroke", {
		Color = color or CONF.stroke,
		Thickness = thickness or 1,
		Transparency = transparency or CONF.strokeT,
	}, parent)
end

-- 统一缓动：所有状态变化都走这里，避免生硬跳变
local EASE = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
-- 弹性缓动：用于弹出、开关、通知等需要活力的地方，带自然回弹
local EASE_POP = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
-- 悬停微交互：快而轻
local EASE_HOVER = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function tween(inst, props, info)
	TweenService:Create(inst, info or EASE, props):Play()
end

-- ============================================================
-- 窗口
-- ============================================================
local Win = {}
local gui, main, topBar, sideBar, content
local hubBtn -- 关闭后屏幕角落的恢复入口
local minimized = false
local WIN_W, WIN_H, TOP_H, SIDE_W = 430, 290, 32, 96

local function buildWindow()
	-- 防重复加载：先清掉旧界面
	if gui then gui:Destroy() end

	gui = new("ScreenGui", {
		Name = "ATHub",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, PlayerGui)

	main = new("Frame", {
		Name = "Main",
		Size = UDim2.fromOffset(WIN_W, WIN_H),
		Position = UDim2.new(0.5, -WIN_W / 2, 0.5, -WIN_H / 2),
		BackgroundColor3 = CONF.gradTop,
		BorderSizePixel = 0,
		Active = true,
	}, gui)
	corner(main, 12)
	stroke(main)
	-- 黑到白渐变：上深下浅，整体不压屏幕
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(CONF.gradTop, CONF.gradBottom),
	}, main)

	-- ---- 顶部栏 ----
	topBar = new("Frame", {
		Name = "TopBar",
		Size = UDim2.new(1, 0, 0, TOP_H),
		BackgroundTransparency = 1,
	}, main)

	new("TextLabel", {
		Name = "Title",
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -120, 1, 0),
		BackgroundTransparency = 1,
		Text = "AT HUB   " .. CONF.version,
		TextColor3 = CONF.txtMain,
		Font = CONF.fontBold,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, topBar)

	-- 拖动热区：只覆盖标题区域，和按钮分离，防止拖动误触
	local dragPad = new("Frame", {
		Name = "DragPad",
		Size = UDim2.new(1, -120, 1, 0),
		BackgroundTransparency = 1,
	}, topBar)

	-- 最小化键（手绘：一条横线）
	local minBtn = new("TextButton", {
		Name = "MinBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -46, 0.5, 0),
		Size = UDim2.fromOffset(32, 32),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	}, topBar)
	local minLine = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(10, 2),
		BackgroundColor3 = CONF.txtSub,
		BorderSizePixel = 0,
		Name = "Line",
	}, minBtn)

	-- 关闭键（手绘：两条斜线成叉）
	local closeBtn = new("TextButton", {
		Name = "CloseBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(32, 32),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	}, topBar)
	local closeX1, closeX2
	for i = 1, 2 do
		local line = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(10, 2),
			Rotation = (i == 1) and 45 or -45,
			BackgroundColor3 = CONF.txtSub,
			BorderSizePixel = 0,
			Name = "X" .. i,
		}, closeBtn)
		if i == 1 then closeX1 = line else closeX2 = line end
	end

	minBtn.MouseEnter:Connect(function()
		tween(minLine, { BackgroundColor3 = CONF.txtMain, Size = UDim2.fromOffset(12, 2) }, EASE_HOVER)
	end)
	minBtn.MouseLeave:Connect(function()
		tween(minLine, { BackgroundColor3 = CONF.txtSub, Size = UDim2.fromOffset(10, 2) }, EASE_HOVER)
	end)
	closeBtn.MouseEnter:Connect(function()
		tween(closeX1, { BackgroundColor3 = CONF.danger, Size = UDim2.fromOffset(12, 2) }, EASE_HOVER)
		tween(closeX2, { BackgroundColor3 = CONF.danger, Size = UDim2.fromOffset(12, 2) }, EASE_HOVER)
	end)
	closeBtn.MouseLeave:Connect(function()
		tween(closeX1, { BackgroundColor3 = CONF.txtSub, Size = UDim2.fromOffset(10, 2) }, EASE_HOVER)
		tween(closeX2, { BackgroundColor3 = CONF.txtSub, Size = UDim2.fromOffset(10, 2) }, EASE_HOVER)
	end)

	-- ---- 侧栏 ----
	sideBar = new("Frame", {
		Name = "SideBar",
		Position = UDim2.fromOffset(0, TOP_H),
		Size = UDim2.new(0, SIDE_W, 1, -TOP_H),
		BackgroundColor3 = CONF.panel,
		BackgroundTransparency = CONF.panelT,
		BorderSizePixel = 0,
	}, main)
	new("UIListLayout", {
		Padding = UDim.new(0, 3),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, sideBar)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 5),
		PaddingTop = UDim.new(0, 6),
	}, sideBar)

	-- 侧栏与内容区分隔线（挂 main，不进列表）
	local sideLine = new("Frame", {
		Name = "SideLine",
		Position = UDim2.fromOffset(SIDE_W - 1, TOP_H),
		Size = UDim2.new(0, 1, 1, -TOP_H),
		BackgroundColor3 = CONF.stroke,
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
	}, main)

	-- ---- 内容区（透出窗口渐变）----
	content = new("Frame", {
		Name = "Content",
		Position = UDim2.fromOffset(SIDE_W, TOP_H),
		Size = UDim2.new(1, -SIDE_W, 1, -TOP_H),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, main)

	-- ---- 按钮行为 ----
	minBtn.MouseButton1Click:Connect(function()
		minimized = not minimized
		sideBar.Visible = not minimized
		content.Visible = not minimized
		sideLine.Visible = not minimized
		tween(main, { Size = minimized and UDim2.fromOffset(WIN_W, TOP_H) or UDim2.fromOffset(WIN_W, WIN_H) }, EASE_POP)
	end)
	closeBtn.MouseButton1Click:Connect(function()
		gui.Enabled = false
		if hubBtn then hubBtn.Visible = true end
	end)

	-- ---- 拖动（只挂标题热区，防按钮误触拖动）----
	local dragging = false
	local dragStart, startPos
	dragPad.InputBegan:Connect(function(input)
		if not input or not input.Position then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = main.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging or not input or not input.Position then return end
		local delta = input.Position - dragStart
		main.Position = UDim2.new(
			startPos.X.Scale, startPos.X.Offset + delta.X,
			startPos.Y.Scale, startPos.Y.Offset + delta.Y
		)
	end)
	UserInputService.InputEnded:Connect(function(input)
		if not input then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)

	-- ---- 弹出动画：从略小放大到位 ----
	main.Size = UDim2.fromOffset(WIN_W - 36, WIN_H - 26)
	tween(main, { Size = UDim2.fromOffset(WIN_W, WIN_H) }, EASE_POP)
end

-- 关闭后的恢复入口：屏幕右下角小圆钮，点它重新打开
local function buildHub()
	local hubGui = new("ScreenGui", {
		Name = "ATHubRestore",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, PlayerGui)
	hubBtn = new("TextButton", {
		Name = "RestoreBtn",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -14, 1, -14),
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = CONF.accent,
		Text = "AT",
		TextColor3 = Color3.fromRGB(255, 255, 255),
		Font = CONF.fontBold,
		TextSize = 14,
		BorderSizePixel = 0,
		Visible = false,
		AutoButtonColor = false,
	}, hubGui)
	corner(hubBtn, 20)
	hubBtn.MouseEnter:Connect(function()
		tween(hubBtn, { BackgroundColor3 = Color3.fromRGB(100, 120, 250), Size = UDim2.fromOffset(44, 44) }, EASE_HOVER)
	end)
	hubBtn.MouseLeave:Connect(function()
		tween(hubBtn, { BackgroundColor3 = CONF.accent, Size = UDim2.fromOffset(40, 40) }, EASE_HOVER)
	end)
	hubBtn.MouseButton1Click:Connect(function()
		minimized = false
		sideBar.Visible = true
		content.Visible = true
		gui.Enabled = true
		hubBtn.Visible = false
		-- 重新弹出
		main.Size = UDim2.fromOffset(WIN_W - 36, WIN_H - 26)
		tween(main, { Size = UDim2.fromOffset(WIN_W, WIN_H) }, EASE_POP)
	end)
end

-- ============================================================
-- 页签系统
-- ============================================================
local tabs = {}
local tabOrder = 0
local activeTab = nil

local function selectTab(tab)
	activeTab = tab
	for _, t in ipairs(tabs) do
		local isActive = (t == tab)
		t.page.Visible = isActive
		tween(t.btn, {
			BackgroundColor3 = CONF.panel,
			BackgroundTransparency = isActive and 0.7 or 1,
		})
		tween(t.label, { TextColor3 = isActive and CONF.accent or CONF.txtSub })
		tween(t.indicator, { BackgroundTransparency = isActive and 0 or 1 })
		if isActive then
			-- 内容页轻微上滑 + 微缩放淡入
			t.page.Position = UDim2.fromOffset(0, 10)
			t.scale.Scale = 0.98
			tween(t.page, { Position = UDim2.fromOffset(0, 0) }, EASE_POP)
			tween(t.scale, { Scale = 1 }, EASE_POP)
		end
	end
end

function Win.createTab(name)
	tabOrder = tabOrder + 1

	local btn = new("TextButton", {
		Name = "Tab_" .. name,
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = CONF.panel,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		BorderSizePixel = 0,
		LayoutOrder = tabOrder,
	}, sideBar)
	corner(btn, 8)
	-- 左侧选中指示条
	local indicator = new("Frame", {
		Name = "Indicator",
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.new(0, 3, 1, -12),
		BackgroundColor3 = CONF.accent,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, btn)
	corner(indicator, 2)
	local label = new("TextLabel", {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -10, 1, 0),
		BackgroundTransparency = 1,
		Text = name,
		TextColor3 = CONF.txtSub,
		Font = CONF.font,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, btn)

	local page = new("ScrollingFrame", {
		Name = "Page_" .. name,
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = CONF.accent,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false,
	}, content)
	new("UIListLayout", {
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, page)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
		PaddingTop = UDim.new(0, 10),
		PaddingBottom = UDim.new(0, 10),
	}, page)
	local scale = new("UIScale", { Scale = 1 }, page)

	local tab = { name = name, btn = btn, label = label, indicator = indicator, page = page, scale = scale }
	table.insert(tabs, tab)

	btn.MouseButton1Click:Connect(function()
		selectTab(tab)
	end)

	if not activeTab then
		selectTab(tab)
	end
	return page
end

-- ============================================================
-- 基础组件
-- ============================================================
local UI = {}

-- 文本
function UI.makeLabel(parent, text, size, color)
	return new("TextLabel", {
		Size = UDim2.new(1, 0, 0, (size or 12) + 5),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = color or CONF.txtSub,
		Font = CONF.font,
		TextSize = size or 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
	}, parent)
end

-- 分段标题
function UI.makeSection(parent, title)
	local holder = new("Frame", {
		Size = UDim2.new(1, 0, 0, 19),
		BackgroundTransparency = 1,
	}, parent)
	new("TextLabel", {
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, 0, 0, 13),
		BackgroundTransparency = 1,
		Text = title,
		TextColor3 = CONF.accent,
		Font = CONF.fontBold,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, holder)
	new("Frame", {
		Position = UDim2.fromOffset(0, 17),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = CONF.stroke,
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
	}, holder)
	return holder
end

-- 按钮
function UI.makeButton(parent, text, callback)
	local btn = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundColor3 = CONF.card,
		BackgroundTransparency = CONF.cardT,
		Text = text,
		TextColor3 = CONF.txtMain,
		Font = CONF.fontBold,
		TextSize = 12,
		BorderSizePixel = 0,
		AutoButtonColor = false,
	}, parent)
	corner(btn, 8)
	btn.MouseEnter:Connect(function()
		tween(btn, { BackgroundTransparency = CONF.cardHoverT }, EASE_HOVER)
	end)
	btn.MouseLeave:Connect(function()
		tween(btn, { BackgroundTransparency = CONF.cardT }, EASE_HOVER)
	end)
	btn.MouseButton1Click:Connect(function()
		if callback then callback() end
	end)
	return btn
end

-- 开关
function UI.makeSwitch(parent, text, default, callback)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = CONF.card,
		BackgroundTransparency = CONF.cardT,
		BorderSizePixel = 0,
	}, parent)
	corner(row, 8)
	new("TextLabel", {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -58, 1, 0),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = CONF.txtMain,
		Font = CONF.font,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, row)

	local state = default and true or false
	local track = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(34, 18),
		BackgroundColor3 = state and CONF.accent or Color3.fromRGB(168, 172, 182),
		BorderSizePixel = 0,
	}, row)
	corner(track, 9)
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = state and UDim2.new(1, -16, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
	}, track)
	corner(knob, 7)

	local function apply(withAnim)
		local targetColor = state and CONF.accent or Color3.fromRGB(168, 172, 182)
		local targetPos = state and UDim2.new(1, -16, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
		if withAnim then
			tween(track, { BackgroundColor3 = targetColor })
			tween(knob, { Position = targetPos }, EASE_POP)
		else
			track.BackgroundColor3 = targetColor
			knob.Position = targetPos
		end
	end

	local btn = new("TextButton", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
	}, row)
	btn.MouseButton1Click:Connect(function()
		state = not state
		apply(true)
		if callback then callback(state) end
	end)

	local handle = {}
	function handle:Set(v)
		state = v and true or false
		apply(false)
	end
	function handle:Get()
		return state
	end
	return handle
end

-- 滑块
function UI.makeSlider(parent, text, minVal, maxVal, default, callback)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = CONF.card,
		BackgroundTransparency = CONF.cardT,
		BorderSizePixel = 0,
	}, parent)
	corner(row, 8)
	local value = default or minVal
	local label = new("TextLabel", {
		Position = UDim2.fromOffset(10, 3),
		Size = UDim2.new(1, -20, 0, 15),
		BackgroundTransparency = 1,
		Text = text .. ":  " .. tostring(value),
		TextColor3 = CONF.txtMain,
		Font = CONF.font,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, row)

	local barBg = new("Frame", {
		Position = UDim2.fromOffset(10, 25),
		Size = UDim2.new(1, -20, 0, 5),
		BackgroundColor3 = Color3.fromRGB(168, 172, 182),
		BorderSizePixel = 0,
	}, row)
	corner(barBg, 3)
	local fill = new("Frame", {
		Size = UDim2.new((value - minVal) / (maxVal - minVal), 0, 1, 0),
		BackgroundColor3 = CONF.accent,
		BorderSizePixel = 0,
	}, barBg)
	corner(fill, 3)

	local function setFromX(x)
		local rel = 0
		if barBg.AbsoluteSize.X > 0 then
			rel = math.clamp((x - barBg.AbsolutePosition.X) / barBg.AbsoluteSize.X, 0, 1)
		end
		value = math.floor(minVal + (maxVal - minVal) * rel + 0.5)
		fill.Size = UDim2.new(rel, 0, 1, 0)
		label.Text = text .. ":  " .. tostring(value)
		if callback then callback(value) end
	end

	barBg.InputBegan:Connect(function(input)
		if input and input.Position then setFromX(input.Position.X) end
	end)
	barBg.InputChanged:Connect(function(input)
		if input and input.Position then setFromX(input.Position.X) end
	end)
	return row
end

-- ============================================================
-- 通知
-- ============================================================
local Notify = {}
function Notify.show(title, text)
	local card = new("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 10),
		Size = UDim2.fromOffset(190, 46),
		BackgroundColor3 = CONF.card,
		BackgroundTransparency = CONF.cardT,
		BorderSizePixel = 0,
	}, gui)
	corner(card, 8)
	local cardStroke = stroke(card)
	new("TextLabel", {
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(1, -20, 0, 13),
		BackgroundTransparency = 1,
		Text = title,
		TextColor3 = CONF.accent,
		Font = CONF.fontBold,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, card)
	new("TextLabel", {
		Position = UDim2.fromOffset(10, 22),
		Size = UDim2.new(1, -20, 0, 18),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = CONF.txtSub,
		Font = CONF.font,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
	}, card)
	-- 弹性滑入
	card.Position = UDim2.new(1, 210, 0, 10)
	tween(card, { Position = UDim2.new(1, -12, 0, 10) }, EASE_POP)
	-- 到点后淡出再销毁
	task.delay(3, function()
		tween(card, { BackgroundTransparency = 1 }, EASE)
		tween(cardStroke, { Transparency = 1 }, EASE)
		task.delay(0.25, function()
			card:Destroy()
		end)
	end)
end

-- ============================================================
-- 对外 API
-- ============================================================
local AT = {}

function AT.createTab(name)
	return Win.createTab(name)
end

AT.makeLabel = UI.makeLabel
AT.makeSection = UI.makeSection
AT.makeButton = UI.makeButton
AT.makeSwitch = UI.makeSwitch
AT.makeSlider = UI.makeSlider
AT.notify = Notify.show

function AT.show()
	if gui then gui.Enabled = true end
	if hubBtn then hubBtn.Visible = false end
end

function AT.hide()
	if gui then gui.Enabled = false end
end

AT.version = AT_VERSION

-- ============================================================
-- 自启动（带错误可见化：启动失败时屏幕显示原因，可复制错误、可重新启动）
-- ============================================================
local function bootAll()
	buildWindow()
	buildHub()

	local home = Win.createTab("主页")
	AT.makeSection(home, "AT HUB " .. AT_VERSION .. " · 基础框架")
	AT.makeLabel(home, "从零重写的基础框架已启动。加载即用，自启动正常。", 12, CONF.txtMain)
	AT.makeLabel(home, "本版包含：窗口拖动 / 最小化 / 关闭、页签系统、按钮 / 开关 / 滑块 / 文本组件、通知。", 12)
	AT.makeButton(home, "测试通知", function()
		AT.notify("AT HUB", "通知组件正常")
	end)
	AT.makeSwitch(home, "示例开关", false, function(v)
		AT.notify("示例开关", v and "已开启" or "已关闭")
	end)
	AT.makeSlider(home, "示例滑块", 0, 100, 50, nil)
end

-- 错误面板：显示原因 + 复制错误 + 重新启动
local function showErrPanel(errStr)
	local errText = "AT HUB 启动失败 " .. AT_VERSION .. "\n" .. tostring(errStr)
	warn("[AT HUB] 启动失败:", errStr)

	local errGui = Instance.new("ScreenGui")
	errGui.Name = "ATHubError"
	errGui.ResetOnSpawn = false
	errGui.Parent = PlayerGui

	local box = Instance.new("Frame")
	box.Size = UDim2.new(0.9, 0, 0, 150)
	box.Position = UDim2.new(0.05, 0, 0.38, 0)
	box.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
	box.BorderSizePixel = 0
	box.Parent = errGui
	local boxCorner = Instance.new("UICorner")
	boxCorner.CornerRadius = UDim.new(0, 10)
	boxCorner.Parent = box

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -16, 0, 24)
	title.Position = UDim2.new(0, 8, 0, 4)
	title.BackgroundTransparency = 1
	title.Text = "AT HUB 启动失败 " .. AT_VERSION
	title.TextColor3 = Color3.fromRGB(255, 120, 120)
	title.TextSize = 15
	title.Font = CONF.fontBold
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = box

	local msg = Instance.new("TextLabel")
	msg.Size = UDim2.new(1, -16, 1, -70)
	msg.Position = UDim2.new(0, 8, 0, 28)
	msg.BackgroundTransparency = 1
	msg.Text = tostring(errStr)
	msg.TextColor3 = Color3.fromRGB(230, 230, 235)
	msg.TextSize = 13
	msg.TextWrapped = true
	msg.TextXAlignment = Enum.TextXAlignment.Left
	msg.TextYAlignment = Enum.TextYAlignment.Top
	msg.Parent = box

	-- 复制错误：把完整错误文本放进剪贴板，方便直接粘贴反馈
	local copyBtn = Instance.new("TextButton")
	copyBtn.Size = UDim2.new(0.48, 0, 0, 30)
	copyBtn.Position = UDim2.new(0, 8, 1, -36)
	copyBtn.BackgroundColor3 = CONF.accent
	copyBtn.Text = "复制错误"
	copyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	copyBtn.TextSize = 14
	copyBtn.Font = CONF.fontBold
	copyBtn.BorderSizePixel = 0
	copyBtn.AutoButtonColor = false
	copyBtn.Parent = box
	local copyCorner = Instance.new("UICorner")
	copyCorner.CornerRadius = UDim.new(0, 8)
	copyCorner.Parent = copyBtn
	copyBtn.MouseButton1Click:Connect(function()
		local copied = false
		if type(setclipboard) == "function" then
			copied = pcall(setclipboard, errText) or copied
		end
		if not copied and type(toclipboard) == "function" then
			copied = pcall(toclipboard, errText) or copied
		end
		copyBtn.Text = copied and "已复制" or "复制失败"
		task.delay(1.5, function()
			copyBtn.Text = "复制错误"
		end)
	end)

	-- 重新启动：清掉旧界面，重新走一遍完整启动流程
	local reBtn = Instance.new("TextButton")
	reBtn.Size = UDim2.new(0.48, 0, 0, 30)
	reBtn.Position = UDim2.new(0.52, 0, 1, -36)
	reBtn.BackgroundColor3 = Color3.fromRGB(60, 62, 72)
	reBtn.Text = "重新启动"
	reBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	reBtn.TextSize = 14
	reBtn.Font = CONF.fontBold
	reBtn.BorderSizePixel = 0
	reBtn.AutoButtonColor = false
	reBtn.Parent = box
	local reCorner = Instance.new("UICorner")
	reCorner.CornerRadius = UDim.new(0, 8)
	reCorner.Parent = reBtn
	reBtn.MouseButton1Click:Connect(function()
		local old1 = PlayerGui:FindFirstChild("ATHub")
		if old1 then old1:Destroy() end
		local old2 = PlayerGui:FindFirstChild("ATHubRestore")
		if old2 then old2:Destroy() end
		gui, hubBtn = nil, nil
		errGui:Destroy()
		local ok2, err2 = pcall(bootAll)
		if not ok2 then
			showErrPanel(err2)
		end
	end)
end

local ok, startupErr = pcall(bootAll)
if not ok then
	showErrPanel(startupErr)
end

return AT
