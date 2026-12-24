--[[
    AT HUB — 自研界面库 · 基础框架
    v2.0.0  从零重写版
    加载即自启动，弹出主界面。
    本版为基础框架：窗口 / 页签 / 基础组件 / 通知，后续版本在此基础上扩展。
]]

local AT_VERSION = "v2.0.0"

-- ============================================================
-- 服务
-- ============================================================
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- ============================================================
-- 配置（墨蓝夜色系）
-- ============================================================
local CONF = {
	version    = AT_VERSION,
	bg         = Color3.fromRGB(16, 18, 28),
	panel      = Color3.fromRGB(24, 27, 42),
	card       = Color3.fromRGB(32, 36, 56),
	cardHover  = Color3.fromRGB(40, 45, 68),
	accent     = Color3.fromRGB(122, 138, 255),
	accentDim  = Color3.fromRGB(90, 104, 200),
	txtMain    = Color3.fromRGB(235, 238, 250),
	txtSub     = Color3.fromRGB(150, 156, 185),
	txtDim     = Color3.fromRGB(100, 106, 135),
	stroke     = Color3.fromRGB(55, 60, 90),
	danger     = Color3.fromRGB(255, 92, 92),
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

local function stroke(parent, color, thickness)
	return new("UIStroke", { Color = color or CONF.stroke, Thickness = thickness or 1 }, parent)
end

-- ============================================================
-- 窗口
-- ============================================================
local Win = {}
local gui, main, topBar, sideBar, content
local minimized = false
local WIN_W, WIN_H, TOP_H, SIDE_W = 520, 360, 40, 118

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
		BackgroundColor3 = CONF.bg,
		BorderSizePixel = 0,
		Active = true,
	}, gui)
	corner(main, 14)
	stroke(main, CONF.stroke, 1)

	-- ---- 顶部栏 ----
	topBar = new("Frame", {
		Name = "TopBar",
		Size = UDim2.new(1, 0, 0, TOP_H),
		BackgroundTransparency = 1,
	}, main)

	new("TextLabel", {
		Name = "Title",
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -100, 1, 0),
		BackgroundTransparency = 1,
		Text = "AT HUB   " .. CONF.version,
		TextColor3 = CONF.txtMain,
		Font = CONF.fontBold,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, topBar)

	-- 最小化键（手绘：一条横线）
	local minBtn = new("TextButton", {
		Name = "MinBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -44, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	}, topBar)
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(12, 2),
		BackgroundColor3 = CONF.txtSub,
		BorderSizePixel = 0,
		Name = "Line",
	}, minBtn)

	-- 关闭键（手绘：两条斜线成叉）
	local closeBtn = new("TextButton", {
		Name = "CloseBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	}, topBar)
	for i = 1, 2 do
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(12, 2),
			Rotation = (i == 1) and 45 or -45,
			BackgroundColor3 = CONF.txtSub,
			BorderSizePixel = 0,
			Name = "X" .. i,
		}, closeBtn)
	end

	-- ---- 侧栏 ----
	sideBar = new("Frame", {
		Name = "SideBar",
		Position = UDim2.fromOffset(0, TOP_H),
		Size = UDim2.new(0, SIDE_W, 1, -TOP_H),
		BackgroundColor3 = CONF.panel,
		BorderSizePixel = 0,
	}, main)
	new("UIListLayout", {
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, sideBar)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 6),
		PaddingTop = UDim.new(0, 8),
	}, sideBar)

	-- 侧栏与内容区分隔线（挂 main，不进列表）
	new("Frame", {
		Name = "SideLine",
		Position = UDim2.fromOffset(SIDE_W - 1, TOP_H),
		Size = UDim2.new(0, 1, 1, -TOP_H),
		BackgroundColor3 = CONF.stroke,
		BorderSizePixel = 0,
	}, main)

	-- ---- 内容区 ----
	content = new("Frame", {
		Name = "Content",
		Position = UDim2.fromOffset(SIDE_W, TOP_H),
		Size = UDim2.new(1, -SIDE_W, 1, -TOP_H),
		BackgroundColor3 = CONF.bg,
		BorderSizePixel = 0,
	}, main)

	-- ---- 按钮行为 ----
	minBtn.MouseButton1Click:Connect(function()
		minimized = not minimized
		sideBar.Visible = not minimized
		content.Visible = not minimized
		main.Size = minimized and UDim2.fromOffset(WIN_W, TOP_H) or UDim2.fromOffset(WIN_W, WIN_H)
	end)
	closeBtn.MouseButton1Click:Connect(function()
		gui.Enabled = false
	end)

	-- ---- 拖动 ----
	local dragging = false
	local dragStart, startPos
	topBar.InputBegan:Connect(function(input)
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
		t.page.Visible = (t == tab)
		t.btn.BackgroundColor3 = (t == tab) and CONF.card or CONF.panel
		t.label.TextColor3 = (t == tab) and CONF.accent or CONF.txtSub
	end
end

function Win.createTab(name)
	tabOrder = tabOrder + 1

	local btn = new("TextButton", {
		Name = "Tab_" .. name,
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = CONF.panel,
		Text = "",
		AutoButtonColor = false,
		BorderSizePixel = 0,
		LayoutOrder = tabOrder,
	}, sideBar)
	corner(btn, 8)
	local label = new("TextLabel", {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -10, 1, 0),
		BackgroundTransparency = 1,
		Text = name,
		TextColor3 = CONF.txtSub,
		Font = CONF.font,
		TextSize = 13,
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
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, page)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
		PaddingTop = UDim.new(0, 14),
		PaddingBottom = UDim.new(0, 14),
	}, page)

	local tab = { name = name, btn = btn, label = label, page = page }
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
		Size = UDim2.new(1, 0, 0, (size or 14) + 6),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = color or CONF.txtSub,
		Font = CONF.font,
		TextSize = size or 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
	}, parent)
end

-- 分段标题
function UI.makeSection(parent, title)
	local holder = new("Frame", {
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
	}, parent)
	new("TextLabel", {
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Text = title,
		TextColor3 = CONF.accent,
		Font = CONF.fontBold,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, holder)
	new("Frame", {
		Position = UDim2.fromOffset(0, 20),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = CONF.stroke,
		BorderSizePixel = 0,
	}, holder)
	return holder
end

-- 按钮
function UI.makeButton(parent, text, callback)
	local btn = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundColor3 = CONF.card,
		Text = text,
		TextColor3 = CONF.txtMain,
		Font = CONF.fontBold,
		TextSize = 14,
		BorderSizePixel = 0,
		AutoButtonColor = false,
	}, parent)
	corner(btn, 10)
	btn.MouseEnter:Connect(function()
		btn.BackgroundColor3 = CONF.cardHover
	end)
	btn.MouseLeave:Connect(function()
		btn.BackgroundColor3 = CONF.card
	end)
	btn.MouseButton1Click:Connect(function()
		if callback then callback() end
	end)
	return btn
end

-- 开关
function UI.makeSwitch(parent, text, default, callback)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = CONF.card,
		BorderSizePixel = 0,
	}, parent)
	corner(row, 10)
	new("TextLabel", {
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -70, 1, 0),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = CONF.txtMain,
		Font = CONF.font,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, row)

	local state = default and true or false
	local track = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(40, 22),
		BackgroundColor3 = state and CONF.accent or CONF.stroke,
		BorderSizePixel = 0,
	}, row)
	corner(track, 11)
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = state and UDim2.new(1, -20, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
	}, track)
	corner(knob, 9)

	local btn = new("TextButton", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
	}, row)
	btn.MouseButton1Click:Connect(function()
		state = not state
		track.BackgroundColor3 = state and CONF.accent or CONF.stroke
		knob.Position = state and UDim2.new(1, -20, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
		if callback then callback(state) end
	end)

	local handle = {}
	function handle:Set(v)
		state = v and true or false
		track.BackgroundColor3 = state and CONF.accent or CONF.stroke
		knob.Position = state and UDim2.new(1, -20, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
	end
	function handle:Get()
		return state
	end
	return handle
end

-- 滑块
function UI.makeSlider(parent, text, minVal, maxVal, default, callback)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 48),
		BackgroundColor3 = CONF.card,
		BorderSizePixel = 0,
	}, parent)
	corner(row, 10)
	local value = default or minVal
	local label = new("TextLabel", {
		Position = UDim2.fromOffset(12, 4),
		Size = UDim2.new(1, -24, 0, 18),
		BackgroundTransparency = 1,
		Text = text .. ":  " .. tostring(value),
		TextColor3 = CONF.txtMain,
		Font = CONF.font,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, row)

	local barBg = new("Frame", {
		Position = UDim2.fromOffset(12, 30),
		Size = UDim2.new(1, -24, 0, 6),
		BackgroundColor3 = CONF.stroke,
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
		Position = UDim2.new(1, -12, 0, 12),
		Size = UDim2.fromOffset(220, 56),
		BackgroundColor3 = CONF.panel,
		BorderSizePixel = 0,
	}, gui)
	corner(card, 10)
	stroke(card, CONF.stroke, 1)
	new("TextLabel", {
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.new(1, -24, 0, 16),
		BackgroundTransparency = 1,
		Text = title,
		TextColor3 = CONF.accent,
		Font = CONF.fontBold,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, card)
	new("TextLabel", {
		Position = UDim2.fromOffset(12, 28),
		Size = UDim2.new(1, -24, 0, 20),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = CONF.txtSub,
		Font = CONF.font,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
	}, card)
	task.delay(3, function()
		card:Destroy()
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
end

function AT.hide()
	if gui then gui.Enabled = false end
end

AT.version = AT_VERSION

-- ============================================================
-- 自启动
-- ============================================================
buildWindow()

local home = Win.createTab("主页")
AT.makeSection(home, "AT HUB " .. AT_VERSION .. " · 基础框架")
AT.makeLabel(home, "从零重写的基础框架已启动。加载即用，自启动正常。", 13, CONF.txtMain)
AT.makeLabel(home, "本版包含：窗口拖动 / 最小化 / 关闭、页签系统、按钮 / 开关 / 滑块 / 文本组件、通知。", 13)
AT.makeButton(home, "测试通知", function()
	AT.notify("AT HUB", "通知组件正常")
end)
AT.makeSwitch(home, "示例开关", false, function(v)
	AT.notify("示例开关", v and "已开启" or "已关闭")
end)
AT.makeSlider(home, "示例滑块", 0, 100, 50, nil)

return AT
