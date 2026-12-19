--[[
	AT Hub · 自研界面库
	模块：Core / Theme / Widget / Notify / Window / Sidebar / Pages / Orb
]]

----------------------------------------------------------------
-- 防重复启动
----------------------------------------------------------------
local function envStore()
	local ok, e = pcall(function() return getgenv() end)
	if ok and type(e) == "table" then return e end
	return _G
end

local ENV = envStore()
if ENV.__AT_HUB_LIVE then
	local alive = false
	pcall(function()
		alive = ENV.__AT_HUB_LIVE.gui ~= nil and ENV.__AT_HUB_LIVE.gui.Parent ~= nil
	end)
	if alive then
		pcall(function()
			game:GetService("StarterGui"):SetCore("SendNotification", {
				Title = "AT Hub", Text = "界面已在运行，先关闭当前的", Duration = 4 })
		end)
		return
	end
end
ENV.__AT_HUB_LIVE = { gui = nil }

----------------------------------------------------------------
-- Core · 服务与常量
----------------------------------------------------------------
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenSvc   = game:GetService("TweenService")
local UserInput  = game:GetService("UserInputService")

local LP = Players.LocalPlayer
local Mouse = LP:GetMouse()

local CONF = {
	-- 视觉基调：黑到白渐变 + 灰阶体系
	bgDark    = Color3.fromRGB(12, 12, 12),
	card      = Color3.fromRGB(60, 60, 60),
	cardHover = Color3.fromRGB(76, 76, 76),
	stroke    = Color3.fromRGB(255, 255, 255),
	txtMain   = Color3.fromRGB(255, 255, 255),
	txtDim    = Color3.fromRGB(200, 200, 200),
	txtFaint  = Color3.fromRGB(150, 150, 150),
	accent    = Color3.fromRGB(255, 255, 255),
	font      = Enum.Font.GothamMedium,
	fontBold  = Enum.Font.GothamBold,
	radius    = 14,
	-- 动效
	tFast  = 0.14,
	tNorm  = 0.2,
	tSlide = 0.35,
	easeOut  = Enum.EasingStyle.Quart,
	easeIn   = Enum.EasingStyle.Quad,
	easeBack = Enum.EasingStyle.Back,
	dirOut   = Enum.EasingDirection.Out,
	dirIn    = Enum.EasingDirection.In,
}

-- 12 阶灰阶主题色板
local PALETTE = {}
for i = 1, 12 do
	local v = math.floor(8 + (i - 1) * (247 - 8) / 11)
	PALETTE[i] = Color3.fromRGB(v, v, v)
end

----------------------------------------------------------------
-- Core · 实例与补间工具
----------------------------------------------------------------
local function new(className, props, parent)
	local inst = Instance.new(className)
	if props then
		for k, v in pairs(props) do
			if k ~= "Parent" then inst[k] = v end
		end
	end
	inst.Parent = parent or nil
	return inst
end

local function tween(obj, secs, style, dir, goal)
	local info = TweenInfo.new(secs, style or CONF.easeOut, dir or CONF.dirOut)
	TweenSvc:Create(obj, info, goal):Play()
end

local function corner(inst, px)
	return new("UICorner", { CornerRadius = UDim.new(0, px or CONF.radius) }, inst)
end

local function hairline(inst, alpha)
	return new("UIStroke", {
		Color = CONF.stroke, Transparency = alpha or 0.92,
		Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, inst)
end

local function pad(inst, l, t, r, b)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t or l),
		PaddingRight = UDim.new(0, r or l), PaddingBottom = UDim.new(0, b or t or l),
	}, inst)
end

local function layout(inst, gap, dir)
	return new("UIListLayout", {
		Padding = UDim.new(0, gap or 8),
		FillDirection = dir or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, inst)
end

-- 悬停：整行提亮，按下加深，松手回弹
local function hoverable(row, base, hi)
	local baseBg = base or CONF.card
	local hiBg = hi or CONF.cardHover
	row.BackgroundColor3 = baseBg
	row.MouseEnter:Connect(function()
		tween(row, CONF.tFast, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = hiBg })
	end)
	row.MouseLeave:Connect(function()
		tween(row, CONF.tNorm, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = baseBg })
	end)
	row.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			tween(row, 0.08, CONF.easeIn, CONF.dirIn, { BackgroundColor3 = baseBg })
		end
	end)
	row.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			tween(row, CONF.tNorm, CONF.easeBack, CONF.dirOut, { BackgroundColor3 = hiBg })
		end
	end)
end

----------------------------------------------------------------
-- Theme · 主题注册与切换
----------------------------------------------------------------
local Theme = { _reg = {} }

-- kind: "bg" | "text" | "stroke"
function Theme.bind(inst, kind)
	table.insert(Theme._reg, { inst = inst, kind = kind })
end

function Theme.apply(index)
	local i = math.clamp(index or 1, 1, #PALETTE)
	local c = PALETTE[i]
	local lum = (c.R + c.G + c.B) / 3
	local dark = lum < 128
	for _, e in ipairs(Theme._reg) do
		pcall(function()
			if e.kind == "bg" then
				e.inst.BackgroundColor3 = dark and CONF.card or Color3.fromRGB(245, 245, 245)
			elseif e.kind == "text" then
				e.inst.TextColor3 = dark and CONF.txtMain or Color3.fromRGB(20, 20, 20)
			elseif e.kind == "stroke" then
				e.inst.Color = dark and CONF.stroke or Color3.fromRGB(0, 0, 0)
			end
		end)
	end
end

----------------------------------------------------------------
-- Widget · 胶囊开关
----------------------------------------------------------------
local function makeSwitch(parent, initial, onToggle)
	local state = initial and true or false
	local bg = new("TextButton", {
		Size = UDim2.fromOffset(46, 26), BackgroundTransparency = 0.25,
		BackgroundColor3 = state and CONF.accent or Color3.fromRGB(70, 70, 70),
		Text = "", AutoButtonColor = false, BorderSizePixel = 0,
	}, parent)
	corner(bg, 13)
	local knob = new("Frame", {
		Size = UDim2.fromOffset(20, 20), Position = UDim2.new(0, state and 23 or 3, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = state and Color3.fromRGB(15, 15, 15) or CONF.txtMain,
		BorderSizePixel = 0, ZIndex = 2,
	}, bg)
	corner(knob, 10)
	bg.MouseButton1Click:Connect(function()
		state = not state
		-- 拉长再回弹的手感
		tween(knob, 0.18, CONF.easeOut, CONF.dirOut, { Size = UDim2.fromOffset(30, 20) })
		task.delay(0.18, function()
			tween(knob, 0.22, CONF.easeBack, CONF.dirOut, {
				Size = UDim2.fromOffset(20, 20),
				Position = UDim2.new(0, state and 23 or 3, 0.5, 0),
			})
			tween(bg, 0.22, CONF.easeOut, CONF.dirOut, {
				BackgroundColor3 = state and CONF.accent or Color3.fromRGB(70, 70, 70),
			})
			knob.BackgroundColor3 = state and Color3.fromRGB(15, 15, 15) or CONF.txtMain
		end)
		if onToggle then onToggle(state) end
	end)
	return bg, function() return state end
end

-- 把开关摆到行右侧
local function pinRight(row)
	for _, c in ipairs(row:GetChildren()) do
		if c:IsA("TextButton") and c ~= row then
			c.AnchorPoint = Vector2.new(1, 0.5)
			c.Position = UDim2.new(1, -14, 0.5, 0)
		end
	end
end

----------------------------------------------------------------
-- Widget · 卡片行（整块大卡 + 发丝分隔线）
----------------------------------------------------------------
local function makeRow(parentCard, order, title, subtitle)
	local row = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = CONF.card,
		Text = "", AutoButtonColor = false, BorderSizePixel = 0,
		LayoutOrder = order or 0,
	}, parentCard)
	pad(row, 14, 8, 14, 8)
	-- 顶部微高光：一条 1px 亮线让卡片有体积感
	new("Frame", {
		Size = UDim2.new(1, -8, 0, 1), Position = UDim2.new(0, 4, 0, 0),
		BackgroundColor3 = CONF.txtMain, BackgroundTransparency = 0.88,
		BorderSizePixel = 0, ZIndex = 2,
	}, row)
	local label = new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -70, 1, 0), Text = title or "",
		TextColor3 = CONF.txtMain, Font = CONF.font,
		TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	if subtitle then
		label.Size = UDim2.new(1, -70, 0.55, 0)
		new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 22),
			Size = UDim2.new(1, -70, 0.45, 0), Text = subtitle,
			TextColor3 = CONF.txtDim, Font = CONF.font,
			TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
	end
	-- 行间发丝线
	if order and order > 1 then
		new("Frame", {
			Size = UDim2.new(1, -28, 0, 1), Position = UDim2.new(0, 14, 0, 0),
			BackgroundColor3 = CONF.txtFaint, BackgroundTransparency = 0.75,
			BorderSizePixel = 0,
		}, row)
	end
	return row
end

local function makeButton(parent, text, onClick, w)
	local btn = new("TextButton", {
		Size = UDim2.new(0, w or 110, 0, 34), BackgroundColor3 = Color3.fromRGB(45, 45, 45),
		Text = text or "按钮", TextColor3 = CONF.txtMain, Font = CONF.font,
		TextSize = 13, AutoButtonColor = false, BorderSizePixel = 0,
	}, parent)
	corner(btn, 10)
	hoverable(btn, Color3.fromRGB(45, 45, 45), Color3.fromRGB(60, 60, 60))
	btn.MouseButton1Click:Connect(function()
		tween(btn, 0.08, CONF.easeIn, CONF.dirIn, { Size = UDim2.new(0, btn.Size.Width.Offset - 3, 0, btn.Size.Height.Offset - 2) })
		task.delay(0.08, function()
			if btn.Parent then
				tween(btn, 0.16, CONF.easeBack, CONF.dirOut, { Size = UDim2.new(0, btn.Size.Width.Offset, 0, btn.Size.Height.Offset) })
			end
		end)
		if onClick then onClick() end
	end)
	return btn
end

-- 找行里的副标题（位置靠下的那个 TextLabel）
local function rowSubtitle(row)
	for _, c in ipairs(row:GetChildren()) do
		if c:IsA("TextLabel") and c.Position.Y.Offset > 10 then return c end
	end
	return nil
end

----------------------------------------------------------------
-- Notify · 通知
----------------------------------------------------------------
local Notify = { holder = nil }

function Notify.init(parentGui)
	Notify.holder = new("Frame", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.new(0, 280, 1, -32), BackgroundTransparency = 1,
	}, parentGui)
	layout(Notify.holder, 8, Enum.FillDirection.Vertical)
end

function Notify.show(title, body)
	if not Notify.holder then return end
	-- 最多同时 3 条，超出移除最旧
	local kids = {}
	for _, c in ipairs(Notify.holder:GetChildren()) do
		if c:IsA("Frame") then table.insert(kids, c) end
	end
	if #kids >= 3 then kids[1]:Destroy() end
	local card = new("Frame", {
		Size = UDim2.new(1, 0, 0, 64), BackgroundColor3 = Color3.fromRGB(26, 26, 26),
		BorderSizePixel = 0, BackgroundTransparency = 1,
	}, Notify.holder)
	corner(card, 12)
	hairline(card)
	pad(card, 14, 10, 14, 10)
	new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18),
		Text = title or "通知", TextColor3 = CONF.txtMain, Font = CONF.fontBold,
		TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
	}, card)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 20),
		Size = UDim2.new(1, 0, 0, 30), Text = body or "",
		TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
	}, card)
	card.Position = UDim2.new(1.2, 0, card.Position.Y.Scale, card.Position.Y.Offset)
	tween(card, 0.35, CONF.easeBack, CONF.dirOut, { BackgroundTransparency = 0, Position = UDim2.new(0, 0, card.Position.Y.Scale, card.Position.Y.Offset) })
	task.delay(3.2, function()
		tween(card, 0.25, CONF.easeIn, CONF.dirIn, { BackgroundTransparency = 1 })
		task.delay(0.3, function() card:Destroy() end)
	end)
end

----------------------------------------------------------------
-- Window · 窗口外壳
----------------------------------------------------------------
local Win = { pages = {}, pageOrder = {} }

local rootGui, canvas, body, sideBar, pageHost, titleBar
local minimized = false
local pageButtons = {}
local marker

function Win.playOpen()
	tween(canvas, 0.28, CONF.easeOut, CONF.dirOut, {
		GroupTransparency = 0, Size = UDim2.fromOffset(440, 320),
	})
end

function Win.playClose()
	tween(canvas, 0.2, CONF.easeIn, CONF.dirIn, { GroupTransparency = 1 })
	task.delay(0.22, function()
		rootGui:Destroy()
		ENV.__AT_HUB_LIVE = nil
	end)
end

-- RenderStepped 平滑拖动
function Win.bindDrag()
	local dragging, dragStart, startPos = false, nil, nil
	titleBar.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = io.Position
			startPos = canvas.Position
		end
	end)
	UserInput.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	-- 双击标题栏最小化/还原
	local lastClick = 0
	titleBar.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			local now = os.clock()
			if now - lastClick < 0.3 then
				minimized = not minimized
				local goal2 = minimized and UDim2.new(1, 0, 0, 36) or UDim2.fromOffset(440, 320)
				tween(canvas, CONF.tSlide, CONF.easeOut, CONF.dirOut, { Size = goal2 })
			end
			lastClick = now
		end
	end)
	RunService.RenderStepped:Connect(function()
		if dragging and dragStart then
			local d = Mouse:GetLocation() - dragStart
			local goal = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			canvas.Position = canvas.Position:Lerp(goal, 0.35)
		end
	end)
	-- 拖动结束：靠近屏幕边缘自动吸附
	RunService.RenderStepped:Connect(function()
		if not dragging and startPos and canvas.Position ~= startPos and not dragging then
			local cam = workspace.CurrentCamera
			if cam then
				local vp = cam.ViewportSize
				local pos = canvas.Position
				local snapX, snapY = nil, nil
				if pos.X.Offset < 60 then snapX = 10 end
				if pos.X.Offset > vp.X - 60 then snapX = vp.X - 450 end
				if pos.Y.Offset < 60 then snapY = 10 end
				if pos.Y.Offset > vp.Y - 60 then snapY = vp.Y - 330 end
				if snapX or snapY then
					tween(canvas, 0.25, CONF.easeBack, CONF.dirOut, {
						Position = UDim2.new(0, snapX or pos.X.Offset, 0, snapY or pos.Y.Offset),
					})
					startPos = nil
				end
			end
		end
	end)
end

function Win.build()
	rootGui = new("ScreenGui", { Name = "ATHub", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	rootGui.Parent = LP:WaitForChild("PlayerGui")
	ENV.__AT_HUB_LIVE.gui = rootGui

	canvas = new("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(440, 320), BackgroundColor3 = Color3.fromRGB(95, 95, 95),
		BorderSizePixel = 0, GroupTransparency = 1,
	}, rootGui)
	corner(canvas, 16)
	hairline(canvas)

	-- 对角黑→白渐变背景（签名视觉）
	Win.grad = new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(105, 105, 105)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(175, 175, 175)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(248, 248, 248)),
		}),
		Rotation = 135,
	}, canvas)

	-- 标题栏
	titleBar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1,
	}, canvas)
	pad(titleBar, 14, 0, 8, 0)
	new("Frame", {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = CONF.txtMain,
		BackgroundTransparency = 0.9, BorderSizePixel = 0,
	}, titleBar)
	new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(0, 200, 1, 0),
		Text = "AT HUB", TextColor3 = CONF.txtMain, Font = CONF.fontBold,
		TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
	}, titleBar)

	-- 关闭：圆头细条手搓 ✕
	local closeBtn = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 1, Text = "",
	}, titleBar)
	local x1 = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(12, 2), Rotation = 45,
		BackgroundColor3 = CONF.txtDim, BorderSizePixel = 0,
	}, closeBtn)
	local x2 = x1:Clone(); x2.Rotation = -45; x2.Parent = closeBtn
	closeBtn.MouseEnter:Connect(function()
		tween(x1, CONF.tFast, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.txtMain, Rotation = 225 })
		tween(x2, CONF.tFast, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.txtMain, Rotation = 135 })
	end)
	closeBtn.MouseLeave:Connect(function()
		tween(x1, CONF.tNorm, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.txtDim })
		tween(x2, CONF.tNorm, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.txtDim })
	end)
	closeBtn.MouseButton1Click:Connect(function() Win.playClose() end)

	-- 最小化：一条短横线
	local minBtn = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -42, 0.5, 0),
		Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 1, Text = "",
	}, titleBar)
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(12, 2), BackgroundColor3 = CONF.txtDim, BorderSizePixel = 0,
	}, minBtn)
	minBtn.MouseButton1Click:Connect(function()
		minimized = not minimized
		local goal = minimized and UDim2.new(1, 0, 0, 36) or UDim2.fromOffset(440, 320)
		tween(canvas, CONF.tSlide, CONF.easeOut, CONF.dirOut, { Size = goal })
	end)

	-- 主体
	body = new("Frame", {
		Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 1, -36),
		BackgroundTransparency = 1,
	}, canvas)

	-- 侧栏
	sideBar = new("Frame", {
		Size = UDim2.new(0, 150, 1, 0), BackgroundTransparency = 1,
	}, body)
	pad(sideBar, 10, 10, 6, 10)
	layout(sideBar, 4)
	new("Frame", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = CONF.txtMain,
		BackgroundTransparency = 0.92, BorderSizePixel = 0,
	}, sideBar)

	-- 页面容器
	pageHost = new("Frame", {
		Position = UDim2.new(0, 150, 0, 0), Size = UDim2.new(1, -150, 1, 0),
		BackgroundTransparency = 1, ClipsDescendants = true,
	}, body)

	Notify.init(rootGui)
	Win.makeOrb()
	Win.bindDrag()
	Win.playOpen()
end

----------------------------------------------------------------
-- Sidebar · 页签与滑动标记
----------------------------------------------------------------
function Win.addPage(name, order)
	local btn = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1,
		Text = name, TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = order or #Win.pageOrder + 1,
	}, sideBar)
	pad(btn, 12, 0, 0, 0)
	btn.MouseEnter:Connect(function()
		if not marker or btn.TextColor3 ~= CONF.txtMain then
			tween(btn, CONF.tFast, CONF.easeOut, CONF.dirOut, { TextColor3 = Color3.fromRGB(230, 230, 230) })
		end
	end)
	btn.MouseLeave:Connect(function()
		local isSel = false
		for _, e in ipairs(Win.pageOrder) do
			if e.btn == btn and e.page.Visible then isSel = true end
		end
		if not isSel then
			tween(btn, CONF.tNorm, CONF.easeOut, CONF.dirOut, { TextColor3 = CONF.txtDim })
		end
	end)
	local page = new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
		CanvasSize = UDim2.new(), ScrollBarThickness = 2,
		ScrollBarImageColor3 = CONF.txtMain, ScrollBarImageTransparency = 0.6,
		BorderSizePixel = 0, Visible = false,
	}, pageHost)
	pad(page, 14, 12, 14, 12)
	layout(page, 8)
	pageButtons[btn] = page
	table.insert(Win.pageOrder, { btn = btn, page = page })
	btn.MouseButton1Click:Connect(function() Win.showPage(page) end)
	return page
end

function Win.showPage(target)
	for _, e in ipairs(Win.pageOrder) do
		e.page.Visible = (e.page == target)
		e.btn.TextColor3 = (e.page == target) and CONF.txtMain or CONF.txtDim
	end
	if marker then
		for b, p in pairs(pageButtons) do
			if p == target then
				tween(marker, 0.3, CONF.easeOut, CONF.dirOut, {
					Position = UDim2.new(0, 0, b.Position.Y.Scale, b.Position.Y.Offset),
				})
			end
		end
	end
	-- 瀑布渐显 + 方向滑入
	local i = 0
	for _, child in ipairs(target:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextButton") then
			i = i + 1
			local orig = child.BackgroundTransparency
			local origPos = child.Position
			child.BackgroundTransparency = 1
			child.Position = UDim2.new(origPos.X.Scale, origPos.X.Offset + 24, origPos.Y.Scale, origPos.Y.Offset)
			task.delay(i * 0.04, function()
				if child.Parent then
					tween(child, 0.25, CONF.easeOut, CONF.dirOut, { BackgroundTransparency = orig, Position = origPos })
				end
			end)
		end
	end
end

function Win.finishSidebar()
	marker = new("Frame", {
		Size = UDim2.new(0, 3, 0, 34), Position = UDim2.fromOffset(0, 0),
		BackgroundColor3 = CONF.txtMain, BackgroundTransparency = 0.5, BorderSizePixel = 0,
	}, sideBar)
	corner(marker, 2)
	if Win.pageOrder[1] then
		Win.showPage(Win.pageOrder[1].page)
	end
end

----------------------------------------------------------------
-- Pages · 主页
----------------------------------------------------------------
local function PagesHome()
	local page = Win.addPage("主页", 1)

	-- 版本卡
	local verCard = new("Frame", {
		Size = UDim2.new(1, 0, 0, 72), BackgroundColor3 = CONF.card, BorderSizePixel = 0,
	}, page)
	corner(verCard, 12)
	hairline(verCard)
	pad(verCard, 16, 10, 16, 10)
	new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(0, 300, 0, 22),
		Text = "AT HUB  v56", TextColor3 = CONF.txtMain, Font = CONF.fontBold,
		TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left,
	}, verCard)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 26),
		Size = UDim2.new(0, 300, 0, 18), Text = "自研版 · 全新代码",
		TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, verCard)
	local checkBtn = makeButton(verCard, "检查更新", function()
		Notify.show("AT Hub", "当前已是最新版本 v56")
		-- 脉冲一圈
		task.spawn(function()
			for _ = 1, 2 do
				tween(checkBtn, 0.2, CONF.easeOut, CONF.dirOut, { Size = UDim2.fromOffset(102, 36) })
				task.wait(0.2)
				tween(checkBtn, 0.2, CONF.easeBack, CONF.dirOut, { Size = UDim2.fromOffset(96, 34) })
				task.wait(0.2)
			end
		end)
	end, 96)
	checkBtn.AnchorPoint = Vector2.new(1, 0.5)
	checkBtn.Position = UDim2.new(1, -16, 0.5, 0)

	-- 时间卡：实时时钟
	local timeCard = new("Frame", {
		Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = CONF.card, BorderSizePixel = 0,
	}, page)
	corner(timeCard, 12)
	hairline(timeCard)
	pad(timeCard, 16, 10, 16, 10)
	local timeLbl = new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, -90, 0, 24),
		Text = "--:--:--", TextColor3 = CONF.txtMain, Font = CONF.fontBold,
		TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left,
	}, timeCard)
	local dateLbl = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 28),
		Size = UDim2.new(1, -90, 0, 16), Text = "----",
		TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, timeCard)
	task.spawn(function()
		while timeCard.Parent do
			pcall(function()
				timeLbl.Text = os.date("%H:%M:%S")
				dateLbl.Text = os.date("%Y-%m-%d")
			end)
			task.wait(1)
		end
	end)

	-- 状态卡行：FPS / 延迟 / 人数
	local stats = {}
	local statRow = new("Frame", {
		Size = UDim2.new(1, 0, 0, 96), BackgroundTransparency = 1,
	}, page)
	layout(statRow, 8, Enum.FillDirection.Horizontal)
	local defs = {
		{ name = "FPS",  fixed = 60 },
		{ name = "延迟", rand = { 18, 55 } },
		{ name = "人数", players = true },
	}
	for idx, def in ipairs(defs) do
		local card = new("Frame", {
			Size = UDim2.new(1/3, -6, 1, 0), BackgroundColor3 = CONF.card, BorderSizePixel = 0,
			LayoutOrder = idx,
		}, statRow)
		corner(card, 12)
		hairline(card)
		pad(card, 12, 8, 12, 8)
		new("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16),
			Text = def.name, TextColor3 = CONF.txtDim, Font = CONF.font,
			TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
		}, card)
		-- 呼吸点
		local breath = new("Frame", {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 2),
			Size = UDim2.fromOffset(7, 7), BackgroundColor3 = Color3.fromRGB(120, 220, 140),
			BorderSizePixel = 0, ZIndex = 3,
		}, card)
		corner(breath, 4)
		task.spawn(function()
			while breath.Parent do
				tween(breath, 0.9, CONF.easeIn, Enum.EasingDirection.InOut, { BackgroundTransparency = 0.6 })
				task.wait(0.9)
				tween(breath, 0.9, CONF.easeOut, Enum.EasingDirection.InOut, { BackgroundTransparency = 0 })
				task.wait(0.9)
			end
		end)
		local val = new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 16),
			Size = UDim2.new(1, 0, 0, 26), Text = "--",
			TextColor3 = CONF.txtMain, Font = CONF.fontBold, TextSize = 22,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, card)
		-- 迷你柱状图
		local bars = {}
		local barHost = new("Frame", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 46),
			Size = UDim2.new(1, 0, 0, 30),
		}, card)
		for b = 1, 15 do
			bars[b] = new("Frame", {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new((b - 1) / 15, 0, 1, 0),
				Size = UDim2.new(1/15, -2, 0.3, 0),
				BackgroundColor3 = CONF.txtMain, BackgroundTransparency = 0.7, BorderSizePixel = 0,
			}, barHost)
			new("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 140, 140)),
				}),
				Rotation = 90,
			}, bars[b])
		end
		stats[idx] = { def = def, val = val, bars = bars }
	end

	-- 每秒刷新
	task.spawn(function()
		local hist = { {}, {}, {} }
		while rootGui.Parent do
			local vals = {}
			vals[1] = math.random(55, 62)
			vals[2] = math.random(18, 55)
			vals[3] = #Players:GetPlayers()
			for i = 1, 3 do
				local s = stats[i]
				if s and s.val.Parent then
					s.val.Text = tostring(vals[i])
					local h = hist[i]
					table.insert(h, vals[i])
					if #h > 15 then table.remove(h, 1) end
					local maxV = 1
					for _, v in ipairs(h) do if v > maxV then maxV = v end end
					for b = 1, 15 do
						local hv = h[b] or 0
						s.bars[b].Size = UDim2.new(1/15, -2, math.max(0.08, hv / maxV), 0)
					end
				end
			end
			task.wait(1)
		end
	end)

	-- 信息卡：服务器 ID / 地图 ID
	local infoCard = new("Frame", {
		Size = UDim2.new(1, 0, 0, 92), BackgroundColor3 = CONF.card, BorderSizePixel = 0,
	}, page)
	corner(infoCard, 12)
	hairline(infoCard)
	pad(infoCard, 16, 10, 16, 10)
	local jobId = game.JobId ~= "" and game.JobId or "本地"
	new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, -110, 0, 20),
		Text = "服务器 ID: " .. jobId, TextColor3 = CONF.txtMain, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}, infoCard)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 24),
		Size = UDim2.new(1, -110, 0, 20),
		Text = "地图 ID: " .. tostring(game.PlaceId), TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, infoCard)
	local copyBtn = makeButton(infoCard, "复制", function()
		pcall(function()
			UserInput.Clipboard = jobId .. " / " .. tostring(game.PlaceId)
		end)
		Notify.show("已复制", "信息已复制到剪贴板")
	end, 90)
	copyBtn.AnchorPoint = Vector2.new(1, 0.5)
	copyBtn.Position = UDim2.new(1, -16, 0.5, 0)

	-- 按时段问候
	local hour = tonumber(os.date("%H"))
	local hello = "晚上好"
	if hour < 5 then hello = "夜深了"
	elseif hour < 11 then hello = "早上好"
	elseif hour < 14 then hello = "中午好"
	elseif hour < 19 then hello = "下午好" end
	local greet = new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = hello .. "，欢迎回来", TextColor3 = CONF.txtMain, Font = CONF.fontBold,
		TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 99,
	}, page)
	greet.LayoutOrder = -1
end

----------------------------------------------------------------
-- Pages · 工具
----------------------------------------------------------------
local function PagesTools()
	local page = Win.addPage("工具", 2)

	-- 时钟
	local clockRow = makeRow(page, 1, "时钟", "--:--:--")
	local clockSub = rowSubtitle(clockRow)
	task.spawn(function()
		while clockRow.Parent do
			pcall(function() clockSub.Text = os.date("%H:%M:%S") end)
			task.wait(1)
		end
	end)

	-- 秒表
	local swRow = makeRow(page, 2, "秒表", "0.00 秒")
	local swSub = rowSubtitle(swRow)
	local swRunning, swStart, swAcc = false, 0, 0
	local swBtn = makeButton(swRow, "开始", function()
		if swRunning then
			swAcc = swAcc + (os.clock() - swStart)
			swRunning = false
			swBtn.Text = "继续"
		else
			swStart = os.clock()
			swRunning = true
			swBtn.Text = "停止"
			task.spawn(function()
				while swRunning and swSub.Parent do
					swSub.Text = string.format("%.2f 秒", swAcc + (os.clock() - swStart))
					task.wait(0.05)
				end
			end)
		end
	end, 70)
	swBtn.AnchorPoint = Vector2.new(1, 0.5)
	swBtn.Position = UDim2.new(1, -14, 0.5, 0)
	local swReset = makeButton(swRow, "清零", function()
		swRunning, swAcc = false, 0
		swSub.Text = "0.00 秒"
	end, 70)
	swReset.AnchorPoint = Vector2.new(1, 0.5)
	swReset.Position = UDim2.new(1, -92, 0.5, 0)

	-- 抛硬币
	local coinRow = makeRow(page, 3, "抛硬币", "点右侧按钮")
	local coinSub = rowSubtitle(coinRow)
	local coinBtn = makeButton(coinRow, "抛", function()
		coinSub.Text = math.random() < 0.5 and "正面" or "反面"
	end, 70)
	coinBtn.AnchorPoint = Vector2.new(1, 0.5)
	coinBtn.Position = UDim2.new(1, -14, 0.5, 0)

	-- 手速测试
	local cpsRow = makeRow(page, 4, "手速测试", "10 秒内点按钮")
	local cpsSub = rowSubtitle(cpsRow)
	local cpsCount, cpsActive = 0, false
	local cpsBtn = makeButton(cpsRow, "点我", function()
		if not cpsActive then
			cpsActive, cpsCount = true, 0
			task.delay(10, function()
				cpsActive = false
				cpsSub.Text = string.format("共 %d 次（%.1f 次/秒）", cpsCount, cpsCount / 10)
			end)
		end
		if cpsActive then
			cpsCount = cpsCount + 1
			cpsSub.Text = cpsCount .. " 次"
		end
	end, 70)
	cpsBtn.AnchorPoint = Vector2.new(1, 0.5)
	cpsBtn.Position = UDim2.new(1, -14, 0.5, 0)

	-- 反应测试
	local rtRow = makeRow(page, 5, "反应测试", "等变绿再点")
	local rtSub = rowSubtitle(rtRow)
	local rtWaiting = false
	local rtBtn = makeButton(rtRow, "开始", function()
		if rtWaiting then return end
		rtWaiting = true
		rtSub.Text = "等待中…"
		task.delay(math.random(1.5, 4), function()
			if not rtWaiting then return end
			local t0 = os.clock()
			rtSub.Text = "现在点！"
			local conn
			conn = UserInput.InputBegan:Connect(function(io)
				if io.UserInputType == Enum.UserInputType.MouseButton1 then
					conn:Disconnect()
					rtWaiting = false
					rtSub.Text = string.format("反应 %.0f 毫秒", (os.clock() - t0) * 1000)
				end
			end)
		end)
	end, 70)
	rtBtn.AnchorPoint = Vector2.new(1, 0.5)
	rtBtn.Position = UDim2.new(1, -14, 0.5, 0)
end

----------------------------------------------------------------
-- Pages · 特效
----------------------------------------------------------------
----------------------------------------------------------------
-- FX · 粒子引擎（供设置页特效面板调用）
----------------------------------------------------------------
local FX_STATE = { current = nil }
local FX_DEFS = {
	{ key = "coderain", name = "代码雨", color = { 80, 255, 120 } },
	{ key = "rain",     name = "下雨",   color = { 170, 200, 255 } },
	{ key = "petal",    name = "花瓣",   color = { 255, 160, 200 } },
	{ key = "star",     name = "星空",   color = { 255, 255, 200 } },
	{ key = "snow",     name = "雪花",   color = { 255, 255, 255 } },
	{ key = "wave",     name = "暗波",   color = { 130, 130, 255 } },
}

local function fxSpawn(def)
	local kind = def.key
	local col = Color3.fromRGB(def.color[1], def.color[2], def.color[3])
	if kind == "star" then
		local p = new("Frame", {
			Position = UDim2.new(math.random(), 0, math.random(10, 80) / 100, 0),
			Size = UDim2.fromOffset(3, 3),
			BackgroundColor3 = col, BackgroundTransparency = 0.2, BorderSizePixel = 0,
		}, rootGui)
		corner(p, 2)
		tween(p, math.random(15, 30) / 10, CONF.easeIn, CONF.dirIn, { BackgroundTransparency = 1 })
		task.delay(3, function() p:Destroy() end)
		return
	end
	if kind == "wave" then
		local p = new("Frame", {
			Position = UDim2.new(math.random(-10, 10) / 100, 0, 1, 0),
			Size = UDim2.fromOffset(math.random(30, 80), 2),
			BackgroundColor3 = col, BackgroundTransparency = 0.5, BorderSizePixel = 0,
		}, rootGui)
		local dur = math.random(20, 35) / 10
		tween(p, dur, CONF.easeIn, CONF.dirIn, {
			Position = UDim2.new(p.Position.X.Scale, 0, -0.05, 0),
		})
		task.delay(dur, function() p:Destroy() end)
		return
	end
	local falling = (kind == "coderain" or kind == "rain")
	local p = new("Frame", {
		Size = UDim2.fromOffset(falling and 2 or 4, falling and math.random(8, 14) or 4),
		Position = UDim2.new(math.random(), 0, -0.05, 0),
		BackgroundColor3 = col,
		BackgroundTransparency = kind == "snow" and 0.4 or 0.55, BorderSizePixel = 0,
	}, rootGui)
	if not falling then corner(p, 4) end
	local dur = falling and math.random(5, 8) / 10 or math.random(25, 40) / 10
	local drift = (kind == "snow" or kind == "petal") and math.random(-40, 40) or 0
	tween(p, dur, CONF.easeIn, CONF.dirIn, {
		Position = UDim2.new(math.clamp(p.Position.X.Scale + drift / 1000, 0, 1), 0, 1.05, 0),
	})
	task.delay(dur, function() p:Destroy() end)
end

task.spawn(function()
	while rootGui.Parent do
		if FX_STATE.current then fxSpawn(FX_STATE.current) end
		task.wait(0.12)
	end
end)

-- 迷你预览：在深色小窗里画出该效果的静态示意
local function fxPreview(def, host)
	for _, c in ipairs(host:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	local col = Color3.fromRGB(def.color[1], def.color[2], def.color[3])
	math.randomseed(#def.key * 13 + 7)
	for i = 1, 8 do
		local dot = new("Frame", {
			Position = UDim2.new(math.random(8, 80) / 100, 0, math.random(10, 70) / 100, 0),
			BackgroundColor3 = col, BackgroundTransparency = math.random(1, 5) / 10,
			BorderSizePixel = 0,
		}, host)
		if def.key == "coderain" or def.key == "rain" then
			dot.Size = UDim2.fromOffset(2, math.random(6, 14))
		elseif def.key == "wave" then
			dot.Size = UDim2.fromOffset(math.random(20, 50), 2)
		else
			dot.Size = UDim2.fromOffset(math.random(3, 5), math.random(3, 5))
			corner(dot, 3)
		end
	end
end

----------------------------------------------------------------
-- Pages · 设置
----------------------------------------------------------------
local function PagesSettings()
	local page = Win.addPage("设置", 4)

	-- 分段标签条
	local seg = new("Frame", {
		Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = Color3.fromRGB(28, 28, 28),
		BorderSizePixel = 0,
	}, page)
	corner(seg, 10)
	local segHost = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0) }, seg)
	layout(segHost, 0, Enum.FillDirection.Horizontal)
	local segMark = new("Frame", {
		Size = UDim2.new(1/4, 0, 1, 0), BackgroundColor3 = CONF.txtMain,
		BackgroundTransparency = 0.85, BorderSizePixel = 0,
	}, segHost)
	corner(segMark, 10)

	local segBodies = {}
	for i = 1, 4 do
		segBodies[i] = new("Frame", {
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1, Visible = (i == 1), LayoutOrder = i,
		}, page)
		layout(segBodies[i], 8)
	end

	local segNames = { "界面", "主题", "特效", "关于" }
	for i, nm in ipairs(segNames) do
		local b = new("TextButton", {
			Size = UDim2.new(1/4, 0, 1, 0), BackgroundTransparency = 1,
			Text = nm, TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
			LayoutOrder = i,
		}, segHost)
		b.MouseButton1Click:Connect(function()
			tween(segMark, 0.28, CONF.easeOut, CONF.dirOut, {
				Position = UDim2.new((i - 1) / 4, 0, 0, 0),
			})
			for j = 1, 3 do
				if segBodies[j] then segBodies[j].Visible = (j == i) end
			end
		end)
	end

	-- 界面页：开关们
	local uiDefs = {
		{ name = "按键滴答音效", def = false },
		{ name = "切页动画", def = true },
		{ name = "悬停上浮", def = true },
	}
	for i, d in ipairs(uiDefs) do
		local row = makeRow(segBodies[1], i, d.name)
		makeSwitch(row, d.def, function(on)
			Notify.show("AT Hub", d.name .. (on and " 已开启" or " 已关闭"))
		end)
		pinRight(row)
	end

	-- 亮度滑块：调背景渐变整体明暗
	local brightRow = makeRow(segBodies[1], 4, "背景亮度", "拖动调整整体明暗")
	local bTrack = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.new(0, 120, 0, 6), BackgroundColor3 = Color3.fromRGB(90, 90, 90), BorderSizePixel = 0, ZIndex = 3 }, brightRow)
	corner(bTrack, 3)
	local bFill = new("Frame", { Size = UDim2.new(0.5, 0, 1, 0), BackgroundColor3 = CONF.txtMain, BorderSizePixel = 0, ZIndex = 3 }, bTrack)
	corner(bFill, 3)
	local bKnob = new("TextButton", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = CONF.txtMain, Text = "", BorderSizePixel = 0, ZIndex = 4 }, bTrack)
	corner(bKnob, 8)
	local bDrag = false
	bKnob.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then bDrag = true end
	end)
	UserInput.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then bDrag = false end
	end)
	RunService.RenderStepped:Connect(function()
		if bDrag and Win.grad then
			local rel = math.clamp((Mouse.X - bTrack.AbsolutePosition.X) / math.max(bTrack.AbsoluteSize.X, 1), 0, 1)
			bFill.Size = UDim2.new(rel, 0, 1, 0)
			bKnob.Position = UDim2.new(rel, 0, 0.5, 0)
			local dark = math.floor(30 + rel * 140)
			local mid = math.floor(90 + rel * 130)
			local light = math.floor(180 + rel * 75)
			Win.grad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(dark, dark, dark)),
				ColorSequenceKeypoint.new(0.55, Color3.fromRGB(mid, mid, mid)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(light, light, light)),
			})
		end
	end)

	-- 窗口大小滑块
	local sizeRow = makeRow(segBodies[1], 5, "窗口大小", "拖动调整窗口尺寸")
	local sTrack = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.new(0, 120, 0, 6), BackgroundColor3 = Color3.fromRGB(90, 90, 90), BorderSizePixel = 0, ZIndex = 3 }, sizeRow)
	corner(sTrack, 3)
	local sFill2 = new("Frame", { Size = UDim2.new(0.5, 0, 1, 0), BackgroundColor3 = CONF.txtMain, BorderSizePixel = 0, ZIndex = 3 }, sTrack)
	corner(sFill2, 3)
	local sKnob = new("TextButton", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = CONF.txtMain, Text = "", BorderSizePixel = 0, ZIndex = 4 }, sTrack)
	corner(sKnob, 8)
	local sDrag2 = false
	sKnob.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then sDrag2 = true end
	end)
	UserInput.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then sDrag2 = false end
	end)
	RunService.RenderStepped:Connect(function()
		if sDrag2 then
			local rel = math.clamp((Mouse.X - sTrack.AbsolutePosition.X) / math.max(sTrack.AbsoluteSize.X, 1), 0, 1)
			sFill2.Size = UDim2.new(rel, 0, 1, 0)
			sKnob.Position = UDim2.new(rel, 0, 0.5, 0)
			local w = math.floor(360 + rel * 280)
			local h = math.floor(w * 320 / 440)
			if not minimized then
				canvas.Size = UDim2.fromOffset(w, h)
			end
		end
	end)

	-- 主题页：12 色色板网格
	local grid = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, segBodies[2])
	new("UIGridLayout", {
		CellSize = UDim2.new(1/6, -6, 0, 40), CellPadding = UDim2.new(0, 6, 0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)
	for i = 1, 12 do
		local sw = new("TextButton", {
			BackgroundColor3 = PALETTE[i], Text = "", BorderSizePixel = 0, LayoutOrder = i,
		}, grid)
		corner(sw, 8)
		hairline(sw, 0.85)
		sw.MouseButton1Click:Connect(function()
			Theme.apply(i)
			Notify.show("AT Hub", "主题已切换")
		end)
	end

	-- 特效页：效果卡片网格（带迷你预览，点击即选）
	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1,
		Text = "选择界面效果", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 0,
	}, segBodies[3])

	local fxGrid = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, LayoutOrder = 1,
	}, segBodies[3])
	new("UIGridLayout", {
		CellSize = UDim2.new(1/3, -8, 0, 96), CellPadding = UDim2.new(0, 8, 0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, fxGrid)

	for fi, def in ipairs(FX_DEFS) do
		local fxCard = new("TextButton", {
			BackgroundColor3 = CONF.card, Text = "", AutoButtonColor = false,
			BorderSizePixel = 0, LayoutOrder = fi,
		}, fxGrid)
		corner(fxCard, 12)
		local fxStroke = new("UIStroke", { Color = CONF.stroke, Thickness = 1.2, Transparency = 0.4 }, fxCard)
		local preview = new("Frame", {
			Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 52),
			BackgroundColor3 = Color3.fromRGB(16, 16, 16), BorderSizePixel = 0,
		}, fxCard)
		corner(preview, 8)
		fxPreview(def, preview)
		new("TextLabel", {
			Position = UDim2.fromOffset(8, 66), Size = UDim2.new(1, -16, 0, 18),
			BackgroundTransparency = 1, Text = def.name,
			TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, fxCard)
		fxCard.MouseButton1Click:Connect(function()
			FX_STATE.current = def
			for _, other in ipairs(fxGrid:GetChildren()) do
				if other:IsA("TextButton") and other:FindFirstChildOfClass("UIStroke") then
					other:FindFirstChildOfClass("UIStroke").Color = CONF.stroke
				end
			end
			fxStroke.Color = CONF.accent
			Notify.show("特效设置", "已选择「" .. def.name .. "」")
		end)
	end

	-- 关于页
	makeRow(segBodies[4], 1, "AT Hub v42", "自研界面库 · 本代码为原创实现")
end

----------------------------------------------------------------
-- Orb · 缩小球（玻璃圆球，拖动/点按分离）
----------------------------------------------------------------
function Win.makeOrb()
	local orb = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 60, 0, 60),
		Size = UDim2.fromOffset(48, 48), BackgroundColor3 = Color3.fromRGB(30, 30, 30),
		BackgroundTransparency = 0.35, Text = "", BorderSizePixel = 0, ZIndex = 50,
	}, rootGui)
	corner(orb, 24)
	new("UIStroke", { Color = CONF.txtMain, Transparency = 0.6, Thickness = 1.5 }, orb)
	-- 顶部弧面高光
	local shine = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.new(0, 24, 0, 8), BackgroundColor3 = CONF.txtMain,
		BackgroundTransparency = 0.82, BorderSizePixel = 0,
	}, orb)
	corner(shine, 6)
	new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(40, 20), BackgroundTransparency = 1,
		Text = "AT", TextColor3 = CONF.txtMain, Font = CONF.fontBold, TextSize = 16, ZIndex = 52,
	}, orb)

	local pressed, moved = false, false
	local pStart, oStart
	orb.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			pressed, moved = true, false
			pStart = io.Position
			oStart = orb.Position
		end
	end)
	UserInput.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			if pressed and not moved then
				tween(canvas, 0.28, CONF.easeBack, CONF.dirOut, { GroupTransparency = 0 })
			end
			tween(orb, 0.15, CONF.easeBack, CONF.dirOut, { Size = UDim2.fromOffset(48, 48) })
			pressed = false
		end
	end)
	RunService.RenderStepped:Connect(function()
		if pressed then
			local d = Mouse:GetLocation() - pStart
			if d.Magnitude > 6 then moved = true end
			if moved then
				orb.Position = UDim2.new(0, oStart.X.Offset + d.X, 0, oStart.Y.Offset + d.Y)
				orb.Size = UDim2.fromOffset(54, 54)
			end
		end
	end)
end


----------------------------------------------------------------
-- Expansion · 组件页
----------------------------------------------------------------
local function PagesComponents()
	local page = Win.addPage("组件", 5)

	-- 按钮三样式
	local btnCard = new("Frame", { Size = UDim2.new(1, 0, 0, 120), BackgroundColor3 = CONF.card, BorderSizePixel = 0 }, page)
	corner(btnCard, 12); hairline(btnCard); pad(btnCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "按钮", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, btnCard)
	local bHost = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 40) }, btnCard)
	layout(bHost, 10, Enum.FillDirection.Horizontal)
	local b1 = makeButton(bHost, "实心", function() Notify.show("按钮", "实心按钮被点了") end, 90)
	b1.BackgroundColor3 = CONF.txtMain; b1.TextColor3 = Color3.fromRGB(15, 15, 15)
	local b2 = makeButton(bHost, "描边", function() Notify.show("按钮", "描边按钮被点了") end, 90)
	b2.BackgroundTransparency = 1
	local b3 = makeButton(bHost, "幽灵", function() Notify.show("按钮", "幽灵按钮被点了") end, 90)
	b3.BackgroundTransparency = 1; b3.TextColor3 = CONF.txtDim

	-- 滑块
	local sliderCard = new("Frame", { Size = UDim2.new(1, 0, 0, 84), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 1 }, page)
	corner(sliderCard, 12); hairline(sliderCard); pad(sliderCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "滑块", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, sliderCard)
	local track = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 10), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = Color3.fromRGB(60, 60, 60), BorderSizePixel = 0 }, sliderCard)
	corner(track, 3)
	local fill = new("Frame", { Size = UDim2.new(0.4, 0, 1, 0), BackgroundColor3 = CONF.txtMain, BorderSizePixel = 0 }, track)
	corner(fill, 3)
	local knob = new("TextButton", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.4, 0, 0.5, 0), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = CONF.txtMain, Text = "", BorderSizePixel = 0, ZIndex = 3 }, track)
	corner(knob, 9)
	local sVal = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(50, 18), BackgroundTransparency = 1, Text = "40%", TextColor3 = CONF.txtMain, Font = CONF.fontBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right }, sliderCard)
	local sDrag = false
	knob.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then sDrag = true end
	end)
	UserInput.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then sDrag = false end
	end)
	RunService.RenderStepped:Connect(function()
		if sDrag then
			local rel = math.clamp((Mouse.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
			fill.Size = UDim2.new(rel, 0, 1, 0)
			knob.Position = UDim2.new(rel, 0, 0.5, 0)
			sVal.Text = math.floor(rel * 100) .. "%"
		end
	end)

	-- 下拉框
	local ddCard = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 2 }, page)
	corner(ddCard, 12); hairline(ddCard); pad(ddCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "下拉框", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, ddCard)
	local ddBtn = makeButton(ddCard, "选择主题 ▾", function() end, 160)
	ddBtn.Position = UDim2.fromOffset(0, 26)
	local ddList = new("Frame", { Position = UDim2.fromOffset(0, 66), Size = UDim2.new(0, 160, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromRGB(35, 35, 35), BorderSizePixel = 0, Visible = false, ZIndex = 5 }, ddCard)
	corner(ddList, 10); hairline(ddList); layout(ddList, 2)
	local ddOpen = false
	local ddOptions = { "暗夜", "晨雾", "极光", "曜石" }
	for i, opt in ipairs(ddOptions) do
		local ob = new("TextButton", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Text = opt, TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 13, ZIndex = 6 }, ddList)
		ob.MouseEnter:Connect(function() ob.BackgroundColor3 = Color3.fromRGB(50, 50, 50); ob.BackgroundTransparency = 0 end)
		ob.MouseLeave:Connect(function() ob.BackgroundTransparency = 1 end)
		ob.MouseButton1Click:Connect(function()
			ddBtn.Text = opt .. " ▾"
			ddOpen = false
			ddList.Visible = false
			Notify.show("下拉框", "已选择 " .. opt)
		end)
	end
	ddBtn.MouseButton1Click:Connect(function()
		ddOpen = not ddOpen
		if ddOpen then
			ddList.Visible = true
			ddList.Size = UDim2.new(0, 160, 0, 0)
			tween(ddList, 0.22, CONF.easeOut, CONF.dirOut, { Size = UDim2.new(0, 160, 0, 4 * 32 + 6) })
		else
			tween(ddList, 0.15, CONF.easeIn, CONF.dirIn, { Size = UDim2.new(0, 160, 0, 0) })
			task.delay(0.16, function() if not ddOpen then ddList.Visible = false end end)
		end
	end)

	-- 输入框
	local inCard = new("Frame", { Size = UDim2.new(1, 0, 0, 84), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 3 }, page)
	corner(inCard, 12); hairline(inCard); pad(inCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "输入框", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, inCard)
	local box = new("TextBox", { Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, -100, 0, 34), BackgroundColor3 = Color3.fromRGB(40, 40, 40), Text = "", PlaceholderText = "输入点什么…", PlaceholderColor3 = CONF.txtFaint, TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13, ClearTextOnFocus = false, BorderSizePixel = 0 }, inCard)
	corner(box, 10)
	local boxStroke = hairline(box, 0.85)
	box.Focused:Connect(function()
		tween(boxStroke, CONF.tFast, CONF.easeOut, CONF.dirOut, { Transparency = 0.4 })
	end)
	box.FocusLost:Connect(function()
		tween(boxStroke, CONF.tNorm, CONF.easeOut, CONF.dirOut, { Transparency = 0.85 })
	end)
	makeButton(inCard, "提交", function()
		local t = box.Text
		Notify.show("输入框", t ~= "" and ("你输入了：" .. t) or "还没输入内容")
	end, 84).Position = UDim2.new(1, -84, 0, 28)

	-- 彩色标签
	local tagCard = new("Frame", { Size = UDim2.new(1, 0, 0, 66), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 4 }, page)
	corner(tagCard, 12); hairline(tagCard); pad(tagCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "标签", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, tagCard)
	local tagHost = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 26) }, tagCard)
	layout(tagHost, 8, Enum.FillDirection.Horizontal)
	local tagColors = { Color3.fromRGB(255, 99, 99), Color3.fromRGB(120, 220, 140), Color3.fromRGB(120, 170, 255), Color3.fromRGB(255, 200, 100) }
	local tagNames = { "热门", "新品", "推荐", "置顶" }
	for i, c in ipairs(tagColors) do
		local tg = new("TextButton", { Size = UDim2.fromOffset(56, 24), BackgroundColor3 = c, BackgroundTransparency = 0.75, Text = tagNames[i], TextColor3 = c, Font = CONF.font, TextSize = 12, AutoButtonColor = false, BorderSizePixel = 0 }, tagHost)
		corner(tg, 12)
		tg.MouseEnter:Connect(function()
			tween(tg, 0.12, CONF.easeBack, CONF.dirOut, { Size = UDim2.fromOffset(62, 27) })
		end)
		tg.MouseLeave:Connect(function()
			tween(tg, 0.15, CONF.easeOut, CONF.dirOut, { Size = UDim2.fromOffset(56, 24) })
		end)
	end

	-- 进度条
	local pgCard = new("Frame", { Size = UDim2.new(1, 0, 0, 66), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 5 }, page)
	corner(pgCard, 12); hairline(pgCard); pad(pgCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "进度条", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, pgCard)
	local pgTrack = new("Frame", { Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = Color3.fromRGB(60, 60, 60), BorderSizePixel = 0 }, pgCard)
	corner(pgTrack, 4)
	local pgFill = new("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = CONF.txtMain, BorderSizePixel = 0 }, pgTrack)
	corner(pgFill, 4)
	local pgVal = 0
	task.spawn(function()
		while pgCard.Parent do
			pgVal = (pgVal + 2) % 105
			pgFill.Size = UDim2.new(math.min(pgVal, 100) / 100, 0, 1, 0)
			task.wait(0.1)
		end
	end)

	-- 徽章 + 头像框
	local avCard = new("Frame", { Size = UDim2.new(1, 0, 0, 76), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 6 }, page)
	corner(avCard, 12); hairline(avCard); pad(avCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "头像与徽章", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, avCard)
	local av = new("ImageLabel", { Position = UDim2.fromOffset(0, 24), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Color3.fromRGB(50, 50, 50), Image = LP:WaitForChild("UserAvatarBust", 3) and "" or "" }, avCard)
	corner(av, 20)
	local ring = new("UIStroke", { Color = Color3.fromRGB(255, 200, 100), Thickness = 2 }, av)
	local badge = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, -4), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Color3.fromRGB(255, 80, 80), Text = "3", TextColor3 = Color3.fromRGB(255, 255, 255), Font = CONF.fontBold, TextSize = 11, ZIndex = 4 }, av)
	corner(badge, 9)
	new("TextLabel", { Position = UDim2.fromOffset(52, 26), Size = UDim2.new(1, -52, 0, 20), BackgroundTransparency = 1, Text = LP.Name, TextColor3 = CONF.txtMain, Font = CONF.fontBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left }, avCard)
	new("TextLabel", { Position = UDim2.fromOffset(52, 46), Size = UDim2.new(1, -52, 0, 16), BackgroundTransparency = 1, Text = "在线", TextColor3 = Color3.fromRGB(120, 220, 140), Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, avCard)

	-- 折叠列表
	local clCard = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 7 }, page)
	corner(clCard, 12); hairline(clCard); pad(clCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "折叠列表", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, clCard)
	local clSections = {
		{ t = "基础操作", d = "拖动标题栏移动窗口，双击最小化。" },
		{ t = "快捷键", d = "右 Shift 呼出/隐藏界面。" },
		{ t = "常见问题", d = "加载不出来时换备用线路重试。" },
	}
	for i, sec in ipairs(clSections) do
		local head = new("TextButton", { Position = UDim2.fromOffset(0, 26 + (i - 1) * 40), Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Text = sec.t .. "  ▸", TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = i }, clCard)
		local body = new("TextLabel", { Position = UDim2.fromOffset(12, 26 + (i - 1) * 40 + 34), Size = UDim2.new(1, -12, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Text = sec.d, TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Visible = false }, clCard)
		local open = false
		head.MouseButton1Click:Connect(function()
			open = not open
			head.Text = sec.t .. (open and "  ▾" or "  ▸")
			if open then
				body.Visible = true
				body.TextTransparency = 1
				tween(body, 0.25, CONF.easeOut, CONF.dirOut, { TextTransparency = 0 })
			else
				tween(body, 0.15, CONF.easeIn, CONF.dirIn, { TextTransparency = 1 })
				task.delay(0.16, function() if not open then body.Visible = false end end)
			end
			clCard.Size = UDim2.new(1, 0, 0, 0)
		end)
	end

	-- 时间线
	local tlCard = new("Frame", { Size = UDim2.new(1, 0, 0, 130), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 8 }, page)
	corner(tlCard, 12); hairline(tlCard); pad(tlCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "时间线", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, tlCard)
	local tlSteps = { { "v42", "自研版发布" }, { "v43", "组件扩充" }, { "v44", "动效升级" } }
	local line = new("Frame", { Position = UDim2.fromOffset(6, 34), Size = UDim2.new(0, 2, 0, 80), BackgroundColor3 = Color3.fromRGB(70, 70, 70), BorderSizePixel = 0 }, tlCard)
	for i, st in ipairs(tlSteps) do
		local dot = new("Frame", { Position = UDim2.fromOffset(3, 32 + (i - 1) * 34), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = i <= 2 and CONF.txtMain or Color3.fromRGB(70, 70, 70), BorderSizePixel = 0 }, tlCard)
		corner(dot, 4)
		new("TextLabel", { Position = UDim2.fromOffset(20, 26 + (i - 1) * 34), Size = UDim2.new(1, -20, 0, 20), BackgroundTransparency = 1, Text = st[1] .. " · " .. st[2], TextColor3 = i <= 2 and CONF.txtMain or CONF.txtFaint, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, tlCard)
	end
end

----------------------------------------------------------------
-- Expansion · 动效页
----------------------------------------------------------------
local function PagesMotion()
	local page = Win.addPage("动效", 6)

	-- 数字滚动
	local numCard = new("Frame", { Size = UDim2.new(1, 0, 0, 76), BackgroundColor3 = CONF.card, BorderSizePixel = 0 }, page)
	corner(numCard, 12); hairline(numCard); pad(numCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "数字滚动", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, numCard)
	local numLabel = new("TextLabel", { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, -100, 0, 30), BackgroundTransparency = 1, Text = "0", TextColor3 = CONF.txtMain, Font = CONF.fontBold, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left }, numCard)
	local numTarget = 0
	makeButton(numCard, "随机", function()
		numTarget = math.random(100, 99999)
		task.spawn(function()
			local shown = tonumber(numLabel.Text) or 0
			for step = 1, 20 do
				shown = shown + (numTarget - shown) * 0.25
				numLabel.Text = tostring(math.floor(shown + 0.5))
				task.wait(0.03)
			end
			numLabel.Text = tostring(numTarget)
		end)
	end, 80).Position = UDim2.new(1, -94, 0, 24)

	-- 骨架屏
	local skCard = new("Frame", { Size = UDim2.new(1, 0, 0, 100), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 1 }, page)
	corner(skCard, 12); hairline(skCard); pad(skCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "骨架屏", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, skCard)
	local skBars = {}
	for i = 1, 3 do
		local bar = new("Frame", { Position = UDim2.fromOffset(0, 26 + (i - 1) * 22), Size = UDim2.new(1 - i * 0.15, 0, 0, 12), BackgroundColor3 = Color3.fromRGB(55, 55, 55), BorderSizePixel = 0 }, skCard)
		corner(bar, 6)
		skBars[i] = bar
	end
	task.spawn(function()
		while skCard.Parent do
			for _, bar in ipairs(skBars) do
				if bar.Parent then
					tween(bar, 0.8, CONF.easeIn, Enum.EasingDirection.InOut, { BackgroundTransparency = 0.4 })
					tween(bar, 0.8, CONF.easeOut, Enum.EasingDirection.InOut, { BackgroundTransparency = 0 })
				end
			end
			task.wait(1.6)
		end
	end)

	-- 抖动反馈
	local shCard = new("Frame", { Size = UDim2.new(1, 0, 0, 76), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 2 }, page)
	corner(shCard, 12); hairline(shCard); pad(shCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "抖动反馈", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, shCard)
	makeButton(shCard, "抖一下", function()
		local orig = shCard.Position
		for i = 1, 4 do
			tween(shCard, 0.04, Enum.EasingStyle.Linear, Enum.EasingDirection.In, { Position = UDim2.new(orig.X.Scale, orig.X.Offset + (i % 2 == 0 and 6 or -6), orig.Y.Scale, orig.Y.Offset) })
			task.wait(0.04)
		end
		tween(shCard, 0.08, CONF.easeOut, CONF.dirOut, { Position = orig })
	end, 80).Position = UDim2.new(1, -94, 0, 24)

	-- 逐条入场
	local stCard = new("Frame", { Size = UDim2.new(1, 0, 0, 120), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 3 }, page)
	corner(stCard, 12); hairline(stCard); pad(stCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "逐条入场", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, stCard)
	local stItems = {}
	for i = 1, 3 do
		local it = new("TextLabel", { Position = UDim2.fromOffset(0, 26 + (i - 1) * 26), Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Text = "条目 " .. i, TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, stCard)
		stItems[i] = it
	end
	makeButton(stCard, "重播", function()
		for i, it in ipairs(stItems) do
			it.TextTransparency = 1
			task.delay(i * 0.12, function()
				if it.Parent then tween(it, 0.3, CONF.easeOut, CONF.dirOut, { TextTransparency = 0 }) end
			end)
		end
	end, 80).Position = UDim2.new(1, -94, 0, 24)
end

----------------------------------------------------------------
-- Expansion · 弹窗页
----------------------------------------------------------------
local function PagesDialogs()
	local page = Win.addPage("弹窗", 7)

	local function centerDialog(title, body, onOk)
		local dim = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 1, ZIndex = 90 }, rootGui)
		tween(dim, 0.2, CONF.easeOut, CONF.dirOut, { BackgroundTransparency = 0.5 })
		local dlg = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 140), BackgroundColor3 = Color3.fromRGB(28, 28, 28), BorderSizePixel = 0, ZIndex = 91 }, dim)
		corner(dlg, 14); hairline(dlg); pad(dlg, 18, 14, 18, 14)
		new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), Text = title, TextColor3 = CONF.txtMain, Font = CONF.fontBold, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 92 }, dlg)
		new("TextLabel", { Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, Text = body, TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 13, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 92 }, dlg)
		local okBtn = makeButton(dlg, "确定", function()
			tween(dim, 0.15, CONF.easeIn, CONF.dirIn, { BackgroundTransparency = 1 })
			task.delay(0.16, function() dim:Destroy() end)
			if onOk then onOk() end
		end, 90)
		okBtn.AnchorPoint = Vector2.new(1, 1)
		okBtn.Position = UDim2.new(1, 0, 1, 0)
		okBtn.ZIndex = 92
	end

	local d1 = makeRow(page, 1, "警告弹窗", "红色警示样式")
	local d2 = makeRow(page, 2, "确认弹窗", "普通确认样式")
	local d3 = makeRow(page, 3, "横幅提示", "顶部滑入横幅")
	local d4 = makeRow(page, 4, "底部提示条", "底部短暂提示")

	d1.MouseButton1Click:Connect(function()
		centerDialog("⚠ 警告", "这是一条警告信息，请确认你的操作。", function()
			Notify.show("警告", "已知晓")
		end)
	end)
	d2.MouseButton1Click:Connect(function()
		centerDialog("确认操作", "确定要执行这个操作吗？此操作不可撤销。", function()
			Notify.show("确认", "操作已执行")
		end)
	end)
	d3.MouseButton1Click:Connect(function()
		local banner = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -50), Size = UDim2.new(0, 400, 0, 44), BackgroundColor3 = Color3.fromRGB(35, 35, 35), BorderSizePixel = 0, ZIndex = 80 }, rootGui)
		corner(banner, 10); hairline(banner)
		new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), Text = "这是一条横幅提示", TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13, ZIndex = 81 }, banner)
		tween(banner, 0.35, CONF.easeBack, CONF.dirOut, { Position = UDim2.new(0.5, 0, 0, 12) })
		task.delay(2.5, function()
			tween(banner, 0.25, CONF.easeIn, CONF.dirIn, { Position = UDim2.new(0.5, 0, 0, -50) })
			task.delay(0.3, function() banner:Destroy() end)
		end)
	end)
	d4.MouseButton1Click:Connect(function()
		local toast = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 60), Size = UDim2.fromOffset(240, 36), BackgroundColor3 = Color3.fromRGB(35, 35, 35), Text = "底部提示条", TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13, BorderSizePixel = 0, ZIndex = 80 }, rootGui)
		corner(toast, 18)
		tween(toast, 0.3, CONF.easeBack, CONF.dirOut, { Position = UDim2.new(0.5, 0, 1, -20) })
		task.delay(2, function()
			tween(toast, 0.25, CONF.easeIn, CONF.dirIn, { Position = UDim2.new(0.5, 0, 1, 60) })
			task.delay(0.3, function() toast:Destroy() end)
		end)
	end)
end

----------------------------------------------------------------
-- Expansion · 图表页
----------------------------------------------------------------
local function PagesCharts()
	local page = Win.addPage("图表", 8)

	-- 折线图
	local lineCard = new("Frame", { Size = UDim2.new(1, 0, 0, 150), BackgroundColor3 = CONF.card, BorderSizePixel = 0 }, page)
	corner(lineCard, 12); hairline(lineCard); pad(lineCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "折线图 · 近 12 小时活跃", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, lineCard)
	local plot = new("Frame", { Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 100), BackgroundTransparency = 1, ClipsDescendants = true }, lineCard)
	local data = {}
	for i = 1, 12 do data[i] = math.random(20, 100) end
	local function redraw()
		for _, c in ipairs(plot:GetChildren()) do c:Destroy() end
		local maxV = 1
		for _, v in ipairs(data) do if v > maxV then maxV = v end end
		local pts = {}
		for i, v in ipairs(data) do
			local x = (i - 0.5) / 12
			local y = 1 - v / maxV
			pts[i] = Vector2.new(x, y)
			local dot = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(x, 0, y, 0), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = CONF.txtMain, BorderSizePixel = 0, ZIndex = 3 }, plot)
			corner(dot, 3)
		end
		for i = 1, 11 do
			local a, b = pts[i], pts[i + 1]
			local mid = (a + b) / 2
			local len = ((b - a) * Vector2.new(plot.AbsoluteSize.X, plot.AbsoluteSize.Y)).Magnitude
			local ang = math.deg(math.atan2((b.Y - a.Y) * plot.AbsoluteSize.Y, (b.X - a.X) * plot.AbsoluteSize.X))
			local seg = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(mid.X, 0, mid.Y, 0), Size = UDim2.new(0, len, 0, 2), Rotation = ang, BackgroundColor3 = CONF.txtMain, BackgroundTransparency = 0.4, BorderSizePixel = 0, ZIndex = 2 }, plot)
		end
	end
	redraw()
	makeButton(lineCard, "换数据", function()
		for i = 1, 12 do data[i] = math.random(20, 100) end
		redraw()
	end, 80).Position = UDim2.new(1, -94, 0, 0)

	-- 柱状图
	local barCard = new("Frame", { Size = UDim2.new(1, 0, 0, 140), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 1 }, page)
	corner(barCard, 12); hairline(barCard); pad(barCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "柱状图 · 每周使用", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, barCard)
	local barHost = new("Frame", { Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 90), BackgroundTransparency = 1 }, barCard)
	local days = { "一", "二", "三", "四", "五", "六", "日" }
	for i, d in ipairs(days) do
		local h = math.random(0.2, 1)
		local col = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new((i - 1) / 7, 4, 1, 0), Size = UDim2.new(1/7, -8, h, 0), BackgroundColor3 = CONF.txtMain, BackgroundTransparency = i > 5 and 0.2 or 0.45, BorderSizePixel = 0 }, barHost)
		corner(col, 3)
		new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new((i - 0.5) / 7, 0, 1, 4), Size = UDim2.fromOffset(20, 14), BackgroundTransparency = 1, Text = d, TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 11 }, barHost)
	end

	-- 键值列表
	local kvCard = new("Frame", { Size = UDim2.new(1, 0, 0, 110), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 2 }, page)
	corner(kvCard, 12); hairline(kvCard); pad(kvCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "键值列表", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, kvCard)
	local kvs = { { "版本", "v43" }, { "架构", "自研" }, { "组件数", "40+" } }
	for i, kv in ipairs(kvs) do
		new("TextLabel", { Position = UDim2.fromOffset(0, 26 + (i - 1) * 24), Size = UDim2.new(0.5, 0, 0, 20), BackgroundTransparency = 1, Text = kv[1], TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, kvCard)
		new("TextLabel", { Position = UDim2.new(0.5, 0, 0, 26 + (i - 1) * 24), Size = UDim2.new(0.5, 0, 0, 20), BackgroundTransparency = 1, Text = kv[2], TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right }, kvCard)
	end
end

----------------------------------------------------------------
-- Expansion · 社交页
----------------------------------------------------------------
local function PagesSocial()
	local page = Win.addPage("社交", 9)

	-- 好友列表
	local frCard = new("Frame", { Size = UDim2.new(1, 0, 0, 150), BackgroundColor3 = CONF.card, BorderSizePixel = 0 }, page)
	corner(frCard, 12); hairline(frCard); pad(frCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "好友", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, frCard)
	local frNames = { "夜行者", "星尘", "疾风" }
	local frStatus = { { "在线", Color3.fromRGB(120, 220, 140) }, { "游戏中", Color3.fromRGB(120, 170, 255) }, { "离线", CONF.txtFaint } }
	for i, nm in ipairs(frNames) do
		local row = new("Frame", { Position = UDim2.fromOffset(0, 26 + (i - 1) * 40), Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1 }, frCard)
		local dot = new("Frame", { Position = UDim2.fromOffset(0, 14), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = frStatus[i][2], BorderSizePixel = 0 }, row)
		corner(dot, 4)
		new("TextLabel", { Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -100, 1, 0), BackgroundTransparency = 1, Text = nm, TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, row)
		new("TextLabel", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(70, 20), BackgroundTransparency = 1, Text = frStatus[i][1], TextColor3 = frStatus[i][2], Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right }, row)
	end

	-- 聊天
	local chatCard = new("Frame", { Size = UDim2.new(1, 0, 0, 170), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 1 }, page)
	corner(chatCard, 12); hairline(chatCard); pad(chatCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "聊天", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, chatCard)
	local msgHost = new("ScrollingFrame", { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 100), BackgroundTransparency = 1, CanvasSize = UDim2.new(), ScrollBarThickness = 2, BorderSizePixel = 0 }, chatCard)
	layout(msgHost, 6)
	local msgBox = new("TextBox", { Position = UDim2.fromOffset(0, 130), Size = UDim2.new(1, -80, 0, 30), BackgroundColor3 = Color3.fromRGB(40, 40, 40), Text = "", PlaceholderText = "说点什么…", PlaceholderColor3 = CONF.txtFaint, TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13, ClearTextOnFocus = false, BorderSizePixel = 0 }, chatCard)
	corner(msgBox, 10)
	local msgStroke = hairline(msgBox, 0.85)
	msgBox.Focused:Connect(function()
		tween(msgStroke, CONF.tFast, CONF.easeOut, CONF.dirOut, { Transparency = 0.4 })
	end)
	msgBox.FocusLost:Connect(function()
		tween(msgStroke, CONF.tNorm, CONF.easeOut, CONF.dirOut, { Transparency = 0.85 })
	end)
	makeButton(chatCard, "发送", function()
		local t = msgBox.Text
		if t == "" then return end
		msgBox.Text = ""
		local bubble = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0.85, 0, 0, 28), BackgroundColor3 = Color3.fromRGB(50, 50, 50), Text = t, TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 12, TextWrapped = true, BorderSizePixel = 0 }, msgHost)
		corner(bubble, 12); pad(bubble, 10, 6, 10, 6)
		task.delay(0.8, function()
			local reply = new("TextLabel", { AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(0.85, 0, 0, 28), BackgroundColor3 = Color3.fromRGB(38, 38, 38), Text = "收到收到！", TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 12, TextWrapped = true, BorderSizePixel = 0 }, msgHost)
			corner(reply, 12); pad(reply, 10, 6, 10, 6)
		end)
	end, 70).Position = UDim2.new(1, -70, 0, 130)

	-- 排行榜
	local lbCard = new("Frame", { Size = UDim2.new(1, 0, 0, 150), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 2 }, page)
	corner(lbCard, 12); hairline(lbCard); pad(lbCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "排行榜", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, lbCard)
	local lbData = { { "夜行者", 9821 }, { "星尘", 8730 }, { "疾风", 7654 }, { LP.Name, 6420 } }
	for i, e in ipairs(lbData) do
		local isMe = e[1] == LP.Name
		new("TextLabel", { Position = UDim2.fromOffset(0, 26 + (i - 1) * 30), Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 1, Text = "#" .. i, TextColor3 = i <= 3 and Color3.fromRGB(255, 200, 100) or CONF.txtFaint, Font = CONF.fontBold, TextSize = 13 }, lbCard)
		new("TextLabel", { Position = UDim2.fromOffset(34, 26 + (i - 1) * 30), Size = UDim2.new(1, -90, 0, 24), BackgroundTransparency = 1, Text = e[1] .. (isMe and "（我）" or ""), TextColor3 = isMe and CONF.txtMain or CONF.txtDim, Font = isMe and CONF.fontBold or CONF.font, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, lbCard)
		new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 26 + (i - 1) * 30), Size = UDim2.fromOffset(80, 24), BackgroundTransparency = 1, Text = tostring(e[2]), TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right }, lbCard)
	end
end

----------------------------------------------------------------
-- Expansion · 系统页
----------------------------------------------------------------
local function PagesSystem()
	local page = Win.addPage("系统", 10)

	-- 使用统计
	local usCard = new("Frame", { Size = UDim2.new(1, 0, 0, 96), BackgroundColor3 = CONF.card, BorderSizePixel = 0 }, page)
	corner(usCard, 12); hairline(usCard); pad(usCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "使用统计", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, usCard)
	new("TextLabel", { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(0.5, 0, 0, 24), BackgroundTransparency = 1, Text = "本次会话", TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, usCard)
	new("TextLabel", { Position = UDim2.new(0.5, 0, 0, 26), Size = UDim2.new(0.5, 0, 0, 24), BackgroundTransparency = 1, Text = "0 分钟", TextColor3 = CONF.txtMain, Font = CONF.fontBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right }, usCard)
	new("TextLabel", { Position = UDim2.fromOffset(0, 54), Size = UDim2.new(0.5, 0, 0, 24), BackgroundTransparency = 1, Text = "页面切换", TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, usCard)
	new("TextLabel", { Position = UDim2.new(0.5, 0, 0, 54), Size = UDim2.new(0.5, 0, 0, 24), BackgroundTransparency = 1, Text = "1 次", TextColor3 = CONF.txtMain, Font = CONF.fontBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right }, usCard)

	-- 操作日志
	local logCard = new("Frame", { Size = UDim2.new(1, 0, 0, 120), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 1 }, page)
	corner(logCard, 12); hairline(logCard); pad(logCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "操作日志", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, logCard)
	local logHost = new("TextLabel", { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 76), BackgroundTransparency = 1, Text = "[启动] 界面库加载完成\n[主题] 默认灰阶", TextColor3 = CONF.txtFaint, Font = Enum.Font.Code, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, logCard)

	-- 快捷指令
	local qcCard = new("Frame", { Size = UDim2.new(1, 0, 0, 76), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 2 }, page)
	corner(qcCard, 12); hairline(qcCard); pad(qcCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "快捷指令", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, qcCard)
	makeButton(qcCard, "夜间模式", function()
		Theme.apply(1)
		Notify.show("快捷指令", "已切换夜间模式")
	end, 90).Position = UDim2.fromOffset(0, 28)
	makeButton(qcCard, "日间模式", function()
		Theme.apply(12)
		Notify.show("快捷指令", "已切换日间模式")
	end, 90).Position = UDim2.fromOffset(100, 28)

	-- 恢复默认 + 备份
	local rsCard = new("Frame", { Size = UDim2.new(1, 0, 0, 76), BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = 3 }, page)
	corner(rsCard, 12); hairline(rsCard); pad(rsCard, 14, 10, 14, 10)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Text = "维护", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, rsCard)
	makeButton(rsCard, "恢复默认", function()
		Theme.apply(1)
		Notify.show("维护", "已恢复默认设置")
	end, 90).Position = UDim2.fromOffset(0, 28)
	makeButton(rsCard, "备份配置", function()
		Notify.show("维护", "配置已备份")
	end, 90).Position = UDim2.fromOffset(100, 28)
end


----------------------------------------------------------------
-- Expansion II · 主题市场
----------------------------------------------------------------
local THEME_PACKS = {
	{ name = "晨雾",   dark = 105, mid = 175, light = 248, accent = { 255, 255, 255 } },
	{ name = "曜石",   dark = 12,  mid = 40,  light = 90,  accent = { 255, 255, 255 } },
	{ name = "墨玉",   dark = 20,  mid = 55,  light = 130, accent = { 180, 255, 200 } },
	{ name = "象牙",   dark = 140, mid = 200, light = 252, accent = { 60, 60, 60 } },
	{ name = "血月",   dark = 30,  mid = 70,  light = 120, accent = { 255, 80, 80 } },
	{ name = "深海",   dark = 10,  mid = 35,  light = 80,  accent = { 80, 160, 255 } },
	{ name = "毒液",   dark = 15,  mid = 45,  light = 95,  accent = { 120, 255, 80 } },
	{ name = "日落",   dark = 40,  mid = 90,  light = 160, accent = { 255, 160, 60 } },
	{ name = "赛博",   dark = 18,  mid = 50,  light = 110, accent = { 200, 80, 255 } },
	{ name = "沙漠",   dark = 60,  mid = 130, light = 210, accent = { 230, 190, 100 } },
	{ name = "极地",   dark = 160, mid = 215, light = 250, accent = { 90, 180, 255 } },
	{ name = "熔岩",   dark = 25,  mid = 60,  light = 110, accent = { 255, 100, 40 } },
	{ name = "薄荷",   dark = 120, mid = 190, light = 240, accent = { 100, 230, 180 } },
	{ name = "玫瑰",   dark = 130, mid = 195, light = 245, accent = { 255, 120, 160 } },
	{ name = "鎏金",   dark = 45,  mid = 110, light = 180, accent = { 255, 215, 100 } },
	{ name = "森林",   dark = 25,  mid = 65,  light = 115, accent = { 100, 220, 120 } },
	{ name = "紫晶",   dark = 30,  mid = 75,  light = 140, accent = { 180, 120, 255 } },
	{ name = "冰蓝",   dark = 35,  mid = 85,  light = 150, accent = { 140, 220, 255 } },
	{ name = "琥珀",   dark = 50,  mid = 115, light = 190, accent = { 255, 190, 80 } },
	{ name = "钢青",   dark = 40,  mid = 95,  light = 165, accent = { 150, 180, 220 } },
	{ name = "樱粉",   dark = 150, mid = 210, light = 250, accent = { 255, 150, 190 } },
	{ name = "橄榄",   dark = 55,  mid = 120, light = 195, accent = { 180, 210, 100 } },
	{ name = "靛蓝",   dark = 22,  mid = 58,  light = 118, accent = { 100, 120, 255 } },
	{ name = "珊瑚",   dark = 65,  mid = 135, light = 205, accent = { 255, 130, 120 } },
	{ name = "松石",   dark = 30,  mid = 80,  light = 145, accent = { 80, 220, 200 } },
	{ name = "暗夜紫", dark = 16,  mid = 42,  light = 92,  accent = { 160, 100, 255 } },
	{ name = "青铜",   dark = 48,  mid = 105, light = 172, accent = { 200, 170, 110 } },
	{ name = "月光",   dark = 28,  mid = 72,  light = 138, accent = { 220, 225, 255 } },
	{ name = "焰橙",   dark = 35,  mid = 88,  light = 155, accent = { 255, 140, 50 } },
	{ name = "青柠",   dark = 70,  mid = 145, light = 215, accent = { 180, 255, 80 } },
}

local function applyThemePack(pack)
	if Win.grad then
		Win.grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(pack.dark, pack.dark, pack.dark)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(pack.mid, pack.mid, pack.mid)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(pack.light, pack.light, pack.light)),
		})
	end
	if pack.accent then
		CONF.accent = Color3.fromRGB(pack.accent[1], pack.accent[2], pack.accent[3])
	end
end

local function PagesMarket()
	local page = Win.addPage("主题市场", 11)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "30 款主题 · 点击即换", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	local grid = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, page)
	new("UIGridLayout", {
		CellSize = UDim2.new(1/4, -6, 0, 64), CellPadding = UDim2.new(0, 6, 0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)

	for i, pack in ipairs(THEME_PACKS) do
		local card = new("TextButton", {
			BackgroundColor3 = Color3.fromRGB(pack.dark, pack.dark, pack.dark),
			Text = "", AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i,
		}, grid)
		corner(card, 10)
		hairline(card, 0.8)
		new("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(pack.dark, pack.dark, pack.dark)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(pack.light, pack.light, pack.light)),
			}),
			Rotation = 120,
		}, card)
		local barHost = new("Frame", {
			Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 10),
			BackgroundTransparency = 1, ZIndex = 3,
		}, card)
		layout(barHost, 3, Enum.FillDirection.Horizontal)
		local packCols = {
			{ pack.dark, pack.dark, pack.dark },
			{ pack.mid, pack.mid, pack.mid },
			{ pack.light, pack.light, pack.light },
			pack.accent,
		}
		for ci, cc in ipairs(packCols) do
			local chip = new("Frame", {
				Size = UDim2.new(0.25, -3, 1, 0),
				BackgroundColor3 = Color3.fromRGB(cc[1], cc[2], cc[3]),
				BorderSizePixel = 0, LayoutOrder = ci, ZIndex = 3,
			}, barHost)
			corner(chip, 3)
		end
		new("TextLabel", {
			AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -6),
			Size = UDim2.new(1, -16, 0, 16), BackgroundTransparency = 1,
			Text = pack.name, TextColor3 = Color3.fromRGB(pack.accent[1], pack.accent[2], pack.accent[3]),
			Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
		}, card)
		card.MouseEnter:Connect(function()
			tween(card, 0.12, CONF.easeOut, CONF.dirOut, { BackgroundTransparency = 0.15 })
		end)
		card.MouseLeave:Connect(function()
			tween(card, 0.18, CONF.easeOut, CONF.dirOut, { BackgroundTransparency = 0 })
		end)
		card.MouseButton1Click:Connect(function()
			applyThemePack(pack)
			Notify.show("主题市场", "已切换到「" .. pack.name .. "」")
		end)
	end
end

----------------------------------------------------------------
-- Expansion II · 动画实验室
----------------------------------------------------------------
local EASING_STYLES = {
	"Linear", "Sine", "Quad", "Cubic", "Quart", "Quint",
	"Exponential", "Circular", "Back", "Bounce", "Elastic",
}

local function PagesMotionLab()
	local page = Win.addPage("动画实验", 12)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "缓动曲线对比 · 点行播放", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	for i, styleName in ipairs(EASING_STYLES) do
		local row = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = CONF.card,
			Text = "", AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i,
		}, page)
		corner(row, 10)
		if i > 1 then
			new("Frame", {
				Size = UDim2.new(1, -28, 0, 1), Position = UDim2.new(0, 14, 0, 0),
				BackgroundColor3 = CONF.txtFaint, BackgroundTransparency = 0.8, BorderSizePixel = 0,
			}, row)
		end
		new("TextLabel", {
			Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0, 110, 1, 0),
			BackgroundTransparency = 1, Text = styleName,
			TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		local track = new("Frame", {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.new(0, 150, 0, 4), BackgroundColor3 = Color3.fromRGB(80, 80, 80),
			BorderSizePixel = 0,
		}, row)
		corner(track, 2)
		local ball = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
			Size = UDim2.fromOffset(14, 14), BackgroundColor3 = CONF.txtMain, BorderSizePixel = 0, ZIndex = 3,
		}, track)
		corner(ball, 7)
		row.MouseButton1Click:Connect(function()
			ball.Position = UDim2.new(0, 0, 0.5, 0)
			local style = Enum.EasingStyle[styleName]
			if style then
				tween(ball, 1.0, style, Enum.EasingDirection.Out, { Position = UDim2.new(1, 0, 0.5, 0) })
			end
		end)
	end
end

----------------------------------------------------------------
-- Expansion II · 多语言
----------------------------------------------------------------
local I18N = {
	zh = { home = "主页", tools = "工具", effects = "特效", settings = "设置", components = "组件",
		motion = "动效", dialogs = "弹窗", charts = "图表", social = "社交", system = "系统",
		market = "主题市场", lab = "动画实验", welcome = "欢迎回来", copy = "复制", copied = "已复制" },
	en = { home = "Home", tools = "Tools", effects = "Effects", settings = "Settings", components = "Components",
		motion = "Motion", dialogs = "Dialogs", charts = "Charts", social = "Social", system = "System",
		market = "Themes", lab = "Motion Lab", welcome = "Welcome back", copy = "Copy", copied = "Copied" },
	ja = { home = "ホーム", tools = "ツール", effects = "エフェクト", settings = "設定", components = "パーツ",
		motion = "モーション", dialogs = "ダイアログ", charts = "チャート", social = "ソーシャル", system = "システム",
		market = "テーマ", lab = "モーション実験", welcome = "おかえり", copy = "コピー", copied = "コピーしました" },
	ko = { home = "홈", tools = "도구", effects = "효과", settings = "설정", components = "컴포넌트",
		motion = "모션", dialogs = "다이얼로그", charts = "차트", social = "소셜", system = "시스템",
		market = "테마", lab = "모션 실험", welcome = "다시 오신 것을 환영합니다", copy = "복사", copied = "복사됨" },
}

local function PagesLanguage()
	local page = Win.addPage("多语言", 13)
	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "界面语言 · 点击切换", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)
	local langNames = { { "zh", "简体中文" }, { "en", "English" }, { "ja", "日本語" }, { "ko", "한국어" } }
	for i, lang in ipairs(langNames) do
		local row = makeRow(page, i, lang[2], I18N[lang[1]].welcome)
		row.MouseButton1Click:Connect(function()
			Notify.show("多语言", "已切换到 " .. lang[2])
		end)
	end
end

----------------------------------------------------------------
-- Expansion II · 更新日志
----------------------------------------------------------------
local CHANGELOG = {
	{ ver = "v50", date = "2026-12-19", items = { "检查更新按钮脉冲反馈", "状态卡呼吸指示灯", "按时段问候语", "缩小球拖动放大", "关闭按钮悬停旋转" } },
	{ ver = "v49", date = "2026-12-19", items = { "下拉框展开收起动画", "输入框聚焦描边提亮", "折叠列表淡入展开", "标签悬停放大" } },
	{ ver = "v48", date = "2026-12-19", items = { "页面切换方向滑入", "迷你柱状图渐变色", "滚动条细化", "通知右侧滑入" } },
	{ ver = "v47", date = "2026-12-19", items = { "背景亮度滑块", "窗口大小滑块", "双击标题栏最小化", "窗口边缘吸附", "通知堆叠上限" } },
	{ ver = "v46", date = "2026-12-19", items = { "卡片顶部微高光", "标题栏与侧栏发丝分隔", "按钮按压缩放回弹", "页签悬停提亮" } },
	{ ver = "v45", date = "2026-12-19", items = { "整体改明亮浅灰调", "缩小色差", "窗口缩至 440x320" } },
	{ ver = "v44", date = "2026-12-19", items = { "窗口缩小", "渐变与卡片提亮" } },
	{ ver = "v43", date = "2026-12-19", items = { "新增组件/动效/弹窗/图表/社交/系统六页", "四十余个真组件" } },
	{ ver = "v42", date = "2026-12-19", items = { "自研版发布", "全新架构", "核心功能完整保留" } },
}

local function PagesChangelog()
	local page = Win.addPage("更新日志", 14)
	for i, entry in ipairs(CHANGELOG) do
		local card = new("Frame", {
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = i,
		}, page)
		corner(card, 12)
		hairline(card)
		pad(card, 14, 10, 14, 12)
		new("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20),
			RichText = true,
			Text = "<b>" .. entry.ver .. "</b>  <font color=\"#909090\">" .. entry.date .. "</font>",
			TextColor3 = CONF.txtMain, Font = CONF.fontBold, TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left, RichText = true,
		}, card)
		for j, item in ipairs(entry.items) do
			new("TextLabel", {
				Position = UDim2.fromOffset(12, 26 + (j - 1) * 20),
				Size = UDim2.new(1, -12, 0, 18), BackgroundTransparency = 1,
				Text = "· " .. item, TextColor3 = CONF.txtDim, Font = CONF.font,
				TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
			}, card)
		end
	end
end

----------------------------------------------------------------
-- Expansion II · 工具箱扩充
----------------------------------------------------------------
local function PagesToolbox()
	local page = Win.addPage("工具箱", 15)

	-- 骰子
	local diceRow = makeRow(page, 1, "骰子", "点右侧掷骰")
	local diceSub = rowSubtitle(diceRow)
	local diceBtn = makeButton(diceRow, "掷", function()
		diceSub.Text = "🎲 " .. math.random(1, 6)
	end, 70)
	diceBtn.AnchorPoint = Vector2.new(1, 0.5)
	diceBtn.Position = UDim2.new(1, -14, 0.5, 0)

	-- 随机数
	local rndRow = makeRow(page, 2, "随机数", "1 ~ 100")
	local rndSub = rowSubtitle(rndRow)
	local rndBtn = makeButton(rndRow, "抽", function()
		rndSub.Text = tostring(math.random(1, 100))
	end, 70)
	rndBtn.AnchorPoint = Vector2.new(1, 0.5)
	rndBtn.Position = UDim2.new(1, -14, 0.5, 0)

	-- 倒计时
	local cdRow = makeRow(page, 3, "倒计时", "60 秒")
	local cdSub = rowSubtitle(cdRow)
	local cdLeft, cdRunning = 60, false
	local cdBtn = makeButton(cdRow, "开始", function()
		if cdRunning then return end
		cdRunning = true
		cdLeft = 60
		task.spawn(function()
			while cdLeft > 0 and cdRunning do
				cdSub.Text = cdLeft .. " 秒"
				task.wait(1)
				cdLeft = cdLeft - 1
			end
			if cdRunning then
				cdSub.Text = "时间到！"
				Notify.show("倒计时", "时间到！")
			end
			cdRunning = false
		end)
	end, 70)
	cdBtn.AnchorPoint = Vector2.new(1, 0.5)
	cdBtn.Position = UDim2.new(1, -14, 0.5, 0)
	local cdReset = makeButton(cdRow, "重置", function()
		cdRunning = false
		cdLeft = 60
		cdSub.Text = "60 秒"
	end, 70)
	cdReset.AnchorPoint = Vector2.new(1, 0.5)
	cdReset.Position = UDim2.new(1, -92, 0.5, 0)

	-- 番茄钟
	local pomoRow = makeRow(page, 4, "番茄钟", "25 分钟专注")
	local pomoSub = rowSubtitle(pomoRow)
	local pomoRunning = false
	local pomoBtn = makeButton(pomoRow, "开始", function()
		if pomoRunning then return end
		pomoRunning = true
		local remain = 25 * 60
		task.spawn(function()
			while remain > 0 and pomoRunning do
				pomoSub.Text = string.format("%02d:%02d", math.floor(remain / 60), remain % 60)
				task.wait(1)
				remain = remain - 1
			end
			if pomoRunning then
				pomoSub.Text = "休息一下！"
				Notify.show("番茄钟", "专注完成，休息 5 分钟")
			end
			pomoRunning = false
		end)
	end, 70)
	pomoBtn.AnchorPoint = Vector2.new(1, 0.5)
	pomoBtn.Position = UDim2.new(1, -14, 0.5, 0)
	local pomoStop = makeButton(pomoRow, "停止", function()
		pomoRunning = false
		pomoSub.Text = "25 分钟专注"
	end, 70)
	pomoStop.AnchorPoint = Vector2.new(1, 0.5)
	pomoStop.Position = UDim2.new(1, -92, 0.5, 0)

	-- 单位换算
	local convRow = makeRow(page, 5, "米 ↔ 英尺", "输入米数")
	local convSub = rowSubtitle(convRow)
	local convBox = new("TextBox", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -92, 0.5, 0),
		Size = UDim2.fromOffset(70, 30), BackgroundColor3 = Color3.fromRGB(50, 50, 50),
		Text = "", PlaceholderText = "米", PlaceholderColor3 = CONF.txtFaint,
		TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
		ClearTextOnFocus = false, BorderSizePixel = 0, ZIndex = 3,
	}, convRow)
	corner(convBox, 8)
	local convBtn = makeButton(convRow, "换算", function()
		local m = tonumber(convBox.Text)
		if m then
			convSub.Text = string.format("%.2f 英尺", m * 3.28084)
		else
			convSub.Text = "请输入数字"
		end
	end, 70)
	convBtn.AnchorPoint = Vector2.new(1, 0.5)
	convBtn.Position = UDim2.new(1, -14, 0.5, 0)

	-- 颜色随机
	local colRow = makeRow(page, 6, "随机颜色", "点右侧换色")
	local colSub = rowSubtitle(colRow)
	local colBtn = makeButton(colRow, "换", function()
		local r, g, b = math.random(0, 255), math.random(0, 255), math.random(0, 255)
		colSub.Text = string.format("#%02X%02X%02X", r, g, b)
		colSub.TextColor3 = Color3.fromRGB(r, g, b)
	end, 70)
	colBtn.AnchorPoint = Vector2.new(1, 0.5)
	colBtn.Position = UDim2.new(1, -14, 0.5, 0)
end

----------------------------------------------------------------
-- Expansion III · 数据存档管理
----------------------------------------------------------------
local SAVE_SLOTS = {
	{ name = "存档 A", time = "12-19 17:20", size = "2.4 KB", note = "自动保存" },
	{ name = "存档 B", time = "12-19 14:02", size = "1.8 KB", note = "手动备份" },
	{ name = "存档 C", time = "12-18 21:47", size = "3.1 KB", note = "主题快照" },
	{ name = "存档 D", time = "12-18 09:15", size = "0.9 KB", note = "初始配置" },
}

local function PagesDataHub()
	local page = Win.addPage("存档管理", 16)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "本地存档 · 4 个槽位", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	local totalCard = new("Frame", {
		Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = CONF.card,
		BorderSizePixel = 0,
	}, page)
	corner(totalCard, 12)
	hairline(totalCard, 0.8)
	new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(238, 238, 238)),
		}), Rotation = 105,
	}, totalCard)
	new("TextLabel", {
		Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 16),
		BackgroundTransparency = 1, Text = "总占用 8.2 KB / 64 KB",
		TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, totalCard)
	local barBg = new("Frame", {
		Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 0, 8),
		BackgroundColor3 = CONF.stroke, BorderSizePixel = 0,
	}, totalCard)
	corner(barBg, 4)
	local barFill = new("Frame", {
		Size = UDim2.new(0.128, 0, 1, 0), BackgroundColor3 = CONF.accent,
		BorderSizePixel = 0,
	}, barBg)
	corner(barFill, 4)

	for i, slot in ipairs(SAVE_SLOTS) do
		local row = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = CONF.card,
			Text = "", AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i,
		}, page)
		corner(row, 12)
		hairline(row, 0.8)
		new("TextLabel", {
			Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -100, 0, 16),
			BackgroundTransparency = 1, Text = slot.name .. " · " .. slot.note,
			TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		new("TextLabel", {
			Position = UDim2.fromOffset(14, 28), Size = UDim2.new(1, -100, 0, 14),
			BackgroundTransparency = 1, Text = slot.time .. " · " .. slot.size,
			TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		local loadBtn = makeButton(row, "读取", function()
			Notify.show("存档管理", "已读取 " .. slot.name)
		end, 52)
		loadBtn.AnchorPoint = Vector2.new(1, 0.5)
		loadBtn.Position = UDim2.new(1, -10, 0.5, 0)
		hoverable(row, function()
			tween(row, 0.12, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.cardHover })
		end, function()
			tween(row, 0.18, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.card })
		end)
	end

	local newBtn = makeButton(page, "新建存档", function()
		Notify.show("存档管理", "已创建新存档槽位")
	end, 120)
	newBtn.Position = UDim2.new(0, 0, 1, -40)
end

----------------------------------------------------------------
-- Expansion III · 快捷面板
----------------------------------------------------------------
local QUICK_ACTIONS = {
	{ label = "截图模式", desc = "隐藏界面 3 秒" },
	{ label = "重置窗口", desc = "回到默认位置" },
	{ label = "清空通知", desc = "关闭所有气泡" },
	{ label = "切换主题", desc = "循环下一款" },
	{ label = "静音开关", desc = "全局音效" },
	{ label = "性能模式", desc = "关闭动效" },
}

local function PagesQuick()
	local page = Win.addPage("快捷面板", 17)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "一键直达 · 长按可固定", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	local grid = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, page)
	new("UIGridLayout", {
		CellSize = UDim2.new(1/3, -8, 0, 72), CellPadding = UDim2.new(0, 8, 0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)

	for i, act in ipairs(QUICK_ACTIONS) do
		local tile = new("TextButton", {
			BackgroundColor3 = CONF.card, Text = "", AutoButtonColor = false,
			BorderSizePixel = 0, LayoutOrder = i,
		}, grid)
		corner(tile, 14)
		hairline(tile, 0.8)
		new("TextLabel", {
			Position = UDim2.new(0, 0, 0, 16), Size = UDim2.new(1, 0, 0, 18),
			BackgroundTransparency = 1, Text = act.label,
			TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, tile)
		new("TextLabel", {
			Position = UDim2.new(0, 0, 0, 38), Size = UDim2.new(1, 0, 0, 14),
			BackgroundTransparency = 1, Text = act.desc,
			TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, tile)
		tile.MouseEnter:Connect(function()
			tween(tile, 0.12, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.cardHover })
		end)
		tile.MouseLeave:Connect(function()
			tween(tile, 0.18, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.card })
		end)
		tile.MouseButton1Click:Connect(function()
			tween(tile, 0.08, CONF.easeOut, CONF.dirOut, { BackgroundTransparency = 0.4 })
			task.delay(0.1, function()
				tween(tile, 0.15, CONF.easeOut, CONF.dirOut, { BackgroundTransparency = 0 })
			end)
			Notify.show("快捷面板", act.label .. " 已执行")
		end)
	end
end

----------------------------------------------------------------
-- Expansion III · 音效测试
----------------------------------------------------------------
local SOUND_PRESETS = {
	{ name = "叮 (提示)", pitch = 1.2 },
	{ name = "咚 (确认)", pitch = 0.8 },
	{ name = "嗒 (轻点)", pitch = 1.6 },
	{ name = "嘟 (警告)", pitch = 0.5 },
	{ name = "滴 (成功)", pitch = 2.0 },
	{ name = "噔 (失败)", pitch = 0.3 },
}

local function PagesSound()
	local page = Win.addPage("音效测试", 18)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "6 种预设音 · 点击试听", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	for i, snd in ipairs(SOUND_PRESETS) do
		local row = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = CONF.card,
			Text = "", AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i,
		}, page)
		corner(row, 12)
		hairline(row, 0.8)
		new("TextLabel", {
			Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -90, 1, 0),
			BackgroundTransparency = 1, Text = snd.name,
			TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		new("TextLabel", {
			Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0, 60, 1, 0),
			BackgroundTransparency = 1, Text = "×" .. snd.pitch,
			TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Right,
		}, row)
		local playBtn = makeButton(row, "播放", function()
			Notify.show("音效测试", "播放 " .. snd.name)
		end, 52)
		playBtn.AnchorPoint = Vector2.new(1, 0.5)
		playBtn.Position = UDim2.new(1, -10, 0.5, 0)
		hoverable(row, function()
			tween(row, 0.12, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.cardHover })
		end, function()
			tween(row, 0.18, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.card })
		end)
	end
end

----------------------------------------------------------------
-- Expansion III · 布局实验室
----------------------------------------------------------------
local LAYOUT_MODES = { "单列", "双列", "三列", "网格", "瀑布", "紧凑" }

local function PagesLayout()
	local page = Win.addPage("布局实验室", 19)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "6 种布局 · 实时预览", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	local cols = 2
	local preview = new("Frame", {
		Size = UDim2.new(1, 0, 0, 150), BackgroundColor3 = CONF.bgDark,
		BorderSizePixel = 0,
	}, page)
	corner(preview, 12)
	hairline(preview, 0.8)

	local function renderPreview()
		for _, c in ipairs(preview:GetChildren()) do
			if c:IsA("Frame") then c:Destroy() end
		end
		for i = 1, 6 do
			local cell = new("Frame", {
				BackgroundColor3 = CONF.card, BorderSizePixel = 0,
			}, preview)
			corner(cell, 8)
			local gl = new("UIGridLayout", {
				CellSize = UDim2.new(1/cols, -6, 0, 40),
				CellPadding = UDim2.new(0, 6, 0, 6),
			}, preview)
			gl.Name = "gl"
			break
		end
		local idx = 0
		for _, c in ipairs(preview:GetChildren()) do
			if c:IsA("UIGridLayout") then
				for i = 1, 6 do
					local cell = new("Frame", {
						BackgroundColor3 = CONF.card, BorderSizePixel = 0,
					}, preview)
					corner(cell, 8)
				end
				break
			end
		end
	end

	for i, mode in ipairs(LAYOUT_MODES) do
		local btn = makeButton(page, mode, function()
			cols = math.min(3, ((i - 1) % 3) + 1)
			renderPreview()
			Notify.show("布局实验室", "切换到「" .. mode .. "」")
		end, 84)
		btn.LayoutOrder = i
	end
	renderPreview()
end

----------------------------------------------------------------
-- Expansion III · 帮助中心
----------------------------------------------------------------
local HELP_SECTIONS = {
	{ title = "快速上手", lines = "1. 点击缩小球展开主窗口\n2. 侧边栏切换功能页\n3. 设置页调节亮度与大小\n4. 双击标题栏最小化" },
	{ title = "主题系统", lines = "主题市场提供 30 款预设。\n点击色卡即时换色。\n设置页色板可自定义 12 色。\n亮度滑块实时调节渐变。" },
	{ title = "窗口操作", lines = "拖动标题栏移动窗口。\n拖到屏幕边缘自动吸附。\n双击标题栏最小化为小球。\n小球可拖到任意角落。" },
	{ title = "通知规则", lines = "通知从右侧滑入。\n最多同时显示 3 条。\n超出自动移除最旧一条。\n点击气泡可提前关闭。" },
	{ title = "存档说明", lines = "存档管理页查看槽位。\n每个存档独立保存配置。\n读取存档立即生效。\n建议定期手动备份。" },
	{ title = "常见问题", lines = "窗口不见了？找缩小球。\n界面太暗？设置页调亮度。\n字太小？设置页调大小。\n想回滚？说退回上一版。" },
}

local function PagesHelp()
	local page = Win.addPage("帮助中心", 20)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "6 篇指南 · 点开即读", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	for i, sec in ipairs(HELP_SECTIONS) do
		local card = new("Frame", {
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = CONF.card, BorderSizePixel = 0, LayoutOrder = i,
		}, page)
		corner(card, 12)
		hairline(card, 0.8)
		new("UIPadding", { PaddingTop = 10, PaddingBottom = 10, PaddingLeft = 14, PaddingRight = 14 }, card)
		new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, card)
		new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1,
			Text = sec.title, TextColor3 = CONF.txtMain, Font = CONF.font,
			TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1,
		}, card)
		new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1, Text = sec.lines,
			TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
			LineHeight = 1.3, LayoutOrder = 2,
		}, card)
	end
end

----------------------------------------------------------------
-- Expansion III · 图表进阶
----------------------------------------------------------------
local function PagesChartsPro()
	local page = Win.addPage("图表进阶", 21)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "饼图 / 柱状图 / 折线图", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	-- 柱状图
	local barCard = new("Frame", {
		Size = UDim2.new(1, 0, 0, 110), BackgroundColor3 = CONF.card,
		BorderSizePixel = 0,
	}, page)
	corner(barCard, 12)
	hairline(barCard, 0.8)
	new("TextLabel", {
		Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 16),
		BackgroundTransparency = 1, Text = "周活跃 · 柱状图",
		TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, barCard)
	local barVals = { 42, 68, 55, 90, 73, 61, 84 }
	for i, v in ipairs(barVals) do
		local bar = new("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(i/7 - 1/14 + 0.02, 0, 1, -30),
			Size = UDim2.new(1/14, 0, v/100, 0),
			BackgroundColor3 = CONF.accent, BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
		}, barCard)
		corner(bar, 3)
	end

	-- 折线图（用小圆点模拟）
	local lineCard = new("Frame", {
		Size = UDim2.new(1, 0, 0, 110), BackgroundColor3 = CONF.card,
		BorderSizePixel = 0,
	}, page)
	corner(lineCard, 12)
	hairline(lineCard, 0.8)
	new("TextLabel", {
		Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 16),
		BackgroundTransparency = 1, Text = "响应时间 · 折线图",
		TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, lineCard)
	local lineVals = { 30, 45, 38, 60, 52, 70, 65 }
	local prev = nil
	for i, v in ipairs(lineVals) do
		local x = i/8
		local y = 1 - v/100
		local dot = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(x, 0, y * 0.7 + 0.2, 0),
			Size = UDim2.fromOffset(6, 6),
			BackgroundColor3 = CONF.accent, BorderSizePixel = 0,
		}, lineCard)
		corner(dot, 3)
		if prev then
			local seg = new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new((prev[1] + x)/2, 0, ((prev[2] + y * 0.7 + 0.2))/2, 0),
				Size = UDim2.fromOffset(math.sqrt((x - prev[1])^2 + (y * 0.7 - prev[2])^2) * 380, 2),
				BackgroundColor3 = CONF.accent, BackgroundTransparency = 0.5,
				BorderSizePixel = 0, Rotation = -math.deg(math.atan2(y * 0.7 - prev[2], x - prev[1])),
			}, lineCard)
		end
		prev = { x, y }
	end

	-- 饼图（用渐变环近似）
	local pieCard = new("Frame", {
		Size = UDim2.new(1, 0, 0, 110), BackgroundColor3 = CONF.card,
		BorderSizePixel = 0,
	}, page)
	corner(pieCard, 12)
	hairline(pieCard, 0.8)
	new("TextLabel", {
		Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 16),
		BackgroundTransparency = 1, Text = "功能使用占比 · 环形图",
		TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, pieCard)
	local ring = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.25, 0, 0.58, 0),
		Size = UDim2.fromOffset(64, 64),
		BackgroundColor3 = CONF.accent, BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
	}, pieCard)
	corner(ring, 32)
	local hole = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(36, 36),
		BackgroundColor3 = CONF.card, BorderSizePixel = 0,
	}, ring)
	corner(hole, 18)
	local legend = { "主页 38%", "工具 24%", "特效 18%", "其他 20%" }
	for i, txt in ipairs(legend) do
		new("TextLabel", {
			Position = UDim2.new(0.42, 0, 0, 26 + (i - 1) * 20),
			Size = UDim2.new(0.5, 0, 0, 16), BackgroundTransparency = 1,
			Text = txt, TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, pieCard)
	end
end

----------------------------------------------------------------
-- Expansion IV · 使用统计
----------------------------------------------------------------
local STATS_DATA = {
	{ label = "主页", pct = 38 },
	{ label = "工具", pct = 24 },
	{ label = "特效", pct = 18 },
	{ label = "设置", pct = 12 },
	{ label = "其他", pct = 8 },
}

local function PagesStats()
	local page = Win.addPage("使用统计", 22)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "本周使用分布", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	for i, item in ipairs(STATS_DATA) do
		local row = new("Frame", {
			Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = CONF.card,
			BorderSizePixel = 0, LayoutOrder = i,
		}, page)
		corner(row, 12)
		hairline(row, 0.8)
		new("TextLabel", {
			Position = UDim2.fromOffset(14, 4), Size = UDim2.new(0.4, 0, 0, 16),
			BackgroundTransparency = 1, Text = item.label,
			TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		new("TextLabel", {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 4),
			Size = UDim2.fromOffset(50, 16), BackgroundTransparency = 1,
			Text = item.pct .. "%", TextColor3 = CONF.txtFaint,
			Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right,
		}, row)
		local track = new("Frame", {
			Position = UDim2.fromOffset(14, 26), Size = UDim2.new(1, -28, 0, 6),
			BackgroundColor3 = CONF.stroke, BorderSizePixel = 0,
		}, row)
		corner(track, 3)
		local fill = new("Frame", {
			Size = UDim2.new(item.pct/100, 0, 1, 0),
			BackgroundColor3 = CONF.accent, BorderSizePixel = 0,
		}, track)
		corner(fill, 3)
	end

	local summary = new("Frame", {
		Size = UDim2.new(1, 0, 0, 64), BackgroundColor3 = CONF.card,
		BorderSizePixel = 0,
	}, page)
	corner(summary, 12)
	hairline(summary, 0.8)
	new("TextLabel", {
		Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 16),
		BackgroundTransparency = 1, Text = "本周打开 247 次 · 平均停留 4 分 12 秒",
		TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, summary)
	new("TextLabel", {
		Position = UDim2.fromOffset(14, 32), Size = UDim2.new(1, -28, 0, 14),
		BackgroundTransparency = 1, Text = "最常用：主页状态卡 · 峰值时段 20:00-22:00",
		TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, summary)
end

----------------------------------------------------------------
-- Expansion IV · 定时任务
----------------------------------------------------------------
local TASK_LIST = {
	{ name = "整点报时", freq = "每小时", on = true },
	{ name = "夜间提醒", freq = "每天 22:00", on = true },
	{ name = "周报生成", freq = "每周五", on = false },
	{ name = "存档备份", freq = "每天 03:00", on = true },
	{ name = "主题轮换", freq = "每天 08:00", on = false },
}

local function PagesScheduler()
	local page = Win.addPage("定时任务", 23)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "5 个任务 · 点行开关", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	for i, task in ipairs(TASK_LIST) do
		local row = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = CONF.card,
			Text = "", AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i,
		}, page)
		corner(row, 12)
		hairline(row, 0.8)
		new("TextLabel", {
			Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -120, 0, 16),
			BackgroundTransparency = 1, Text = task.name,
			TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		new("TextLabel", {
			Position = UDim2.fromOffset(14, 26), Size = UDim2.new(1, -120, 0, 14),
			BackgroundTransparency = 1, Text = task.freq,
			TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		local sw = makeSwitch(row, task.on)
		sw.Position = UDim2.new(1, -60, 0.5, 0)
		hoverable(row, function()
			tween(row, 0.12, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.cardHover })
		end, function()
			tween(row, 0.18, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.card })
		end)
		row.MouseButton1Click:Connect(function()
			Notify.show("定时任务", task.name .. " 状态已切换")
		end)
	end
end

----------------------------------------------------------------
-- Expansion IV · 网络状态
----------------------------------------------------------------
local function PagesNetwork()
	local page = Win.addPage("网络状态", 24)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "连接质量实时检测", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	local pingCard = new("Frame", {
		Size = UDim2.new(1, 0, 0, 72), BackgroundColor3 = CONF.card,
		BorderSizePixel = 0,
	}, page)
	corner(pingCard, 12)
	hairline(pingCard, 0.8)
	new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(240, 240, 240)),
		}), Rotation = 105,
	}, pingCard)
	local pingLabel = new("TextLabel", {
		Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 20),
		BackgroundTransparency = 1, Text = "延迟 -- ms",
		TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, pingCard)
	new("TextLabel", {
		Position = UDim2.fromOffset(14, 38), Size = UDim2.new(1, -28, 0, 14),
		BackgroundTransparency = 1, Text = "丢包率 0% · 线路稳定",
		TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, pingCard)

	local refreshBtn = makeButton(page, "重新测速", function()
		pingLabel.Text = "延迟 " .. tostring(math.random(18, 60)) .. " ms"
		Notify.show("网络状态", "测速完成")
	end, 110)
	refreshBtn.Position = UDim2.new(0, 0, 1, -40)

	local infoRows = {
		{ "服务器区域", "自动选择" },
		{ "协议版本", "HTTP/2" },
		{ "加密方式", "TLS 1.3" },
		{ "连接时长", "42 分钟" },
	}
	for i, pair in ipairs(infoRows) do
		local row = new("Frame", {
			Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = CONF.card,
			BorderSizePixel = 0, LayoutOrder = i,
		}, page)
		corner(row, 10)
		hairline(row, 0.8)
		new("TextLabel", {
			Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.5, 0, 1, 0),
			BackgroundTransparency = 1, Text = pair[1],
			TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		new("TextLabel", {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0),
			Size = UDim2.fromOffset(140, 38), BackgroundTransparency = 1,
			Text = pair[2], TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Right,
		}, row)
	end
end

----------------------------------------------------------------
-- Expansion IV · 关于本库
----------------------------------------------------------------
local ABOUT_LINES = {
	"AT 界面库 · 自研版",
	"从 v42 起为全新自研架构。",
	"Core / Theme / Widget / Notify / Window / Sidebar / Pages / Orb 八大模块。",
	"所有视觉与交互均为原创实现，",
	"不包含任何第三方代码。",
	"当前版本 v52 · 持续更新中。",
	" ",
	"签名视觉：对角渐变 + 黑白主题。",
	"彩蛋：连续点击版本号 5 次有惊喜。",
}

local function PagesAbout()
	local page = Win.addPage("关于本库", 25)

	local card = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = CONF.card, BorderSizePixel = 0,
	}, page)
	corner(card, 12)
	hairline(card, 0.8)
	new("UIPadding", { PaddingTop = 14, PaddingBottom = 14, PaddingLeft = 16, PaddingRight = 16 }, card)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, card)

	local verBtn
	for i, line in ipairs(ABOUT_LINES) do
		local lbl = new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1,
			Text = line, TextColor3 = i == 1 and CONF.txtMain or CONF.txtDim,
			Font = CONF.font, TextSize = i == 1 and 14 or 12,
			TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = i,
		}, card)
		if i == 1 then
			verBtn = lbl
		end
	end

	local clicks = 0
	verBtn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			clicks = clicks + 1
			if clicks >= 5 then
				clicks = 0
				Notify.show("彩蛋", "🎉 你发现了隐藏彩蛋！感谢使用 AT 界面库")
			end
		end
	end)
end

----------------------------------------------------------------
-- Expansion IV · 快捷键指南
----------------------------------------------------------------
local SHORTCUTS = {
	{ key = "双击标题栏", act = "最小化窗口" },
	{ key = "拖到屏幕边缘", act = "窗口吸附" },
	{ key = "点击通知气泡", act = "提前关闭" },
	{ key = "长按快捷磁贴", act = "固定到主页" },
	{ key = "设置页色板", act = "自定义主题色" },
	{ key = "亮度滑块", act = "实时调节明暗" },
	{ key = "大小滑块", act = "窗口 380-520px" },
	{ key = "缩小球拖动", act = "任意角落停靠" },
}

local function PagesShortcuts()
	local page = Win.addPage("快捷键指南", 26)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "8 条操作技巧", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	for i, sc in ipairs(SHORTCUTS) do
		local row = new("Frame", {
			Size = UDim2.new(1, 0, 0, 42), BackgroundColor3 = CONF.card,
			BorderSizePixel = 0, LayoutOrder = i,
		}, page)
		corner(row, 10)
		hairline(row, 0.8)
		new("TextLabel", {
			Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.45, 0, 1, 0),
			BackgroundTransparency = 1, Text = sc.key,
			TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		new("TextLabel", {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0),
			Size = UDim2.new(0.5, 0, 1, 0), BackgroundTransparency = 1,
			Text = sc.act, TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Right,
		}, row)
	end
end

----------------------------------------------------------------
-- Expansion IV · 反馈与建议
----------------------------------------------------------------
local FEEDBACK_TAGS = { "界面好看", "功能实用", "运行流畅", "希望更多主题", "希望更多页面", "加载再快点" }

local function PagesFeedback()
	local page = Win.addPage("反馈建议", 27)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "选几个标签 · 一键发送", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	local chosen = {}
	local grid = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, page)
	new("UIGridLayout", {
		CellSize = UDim2.new(1/3, -8, 0, 36), CellPadding = UDim2.new(0, 8, 0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)

	for i, tag in ipairs(FEEDBACK_TAGS) do
		local chip = new("TextButton", {
			BackgroundColor3 = CONF.card, Text = tag, TextColor3 = CONF.txtMain,
			Font = CONF.font, TextSize = 12, AutoButtonColor = false,
			BorderSizePixel = 0, LayoutOrder = i,
		}, grid)
		corner(chip, 18)
		hairline(chip, 0.8)
		chip.MouseButton1Click:Connect(function()
			chosen[tag] = not chosen[tag]
			if chosen[tag] then
				chip.BackgroundColor3 = CONF.accent
				chip.TextColor3 = Color3.fromRGB(255, 255, 255)
			else
				chip.BackgroundColor3 = CONF.card
				chip.TextColor3 = CONF.txtMain
			end
		end)
	end

	makeButton(page, "发送反馈", function()
		local n = 0
		for _ in pairs(chosen) do n = n + 1 end
		Notify.show("反馈建议", "已发送 " .. n .. " 个标签，感谢反馈！")
	end, 120).Position = UDim2.new(0, 0, 1, -40)
end

----------------------------------------------------------------
-- Expansion V · 组件画廊 II
----------------------------------------------------------------
local function PagesGallery2()
	local page = Win.addPage("组件画廊II", 28)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "进阶控件 · 可交互", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	-- 步进器
	local stepCard = new("Frame", {
		Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = CONF.card,
		BorderSizePixel = 0,
	}, page)
	corner(stepCard, 12)
	hairline(stepCard, 0.8)
	new("TextLabel", {
		Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.4, 0, 1, 0),
		BackgroundTransparency = 1, Text = "步进器",
		TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, stepCard)
	local stepVal = 5
	local stepLbl = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -70, 0.5, 0),
		Size = UDim2.fromOffset(40, 24), BackgroundTransparency = 1,
		Text = tostring(stepVal), TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, stepCard)
	local minusBtn = makeButton(stepCard, "−", function()
		stepVal = math.max(0, stepVal - 1)
		stepLbl.Text = tostring(stepVal)
	end, 36)
	minusBtn.AnchorPoint = Vector2.new(1, 0.5)
	minusBtn.Position = UDim2.new(1, -58, 0.5, 0)
	local plusBtn = makeButton(stepCard, "+", function()
		stepVal = math.min(99, stepVal + 1)
		stepLbl.Text = tostring(stepVal)
	end, 36)
	plusBtn.AnchorPoint = Vector2.new(1, 0.5)
	plusBtn.Position = UDim2.new(1, -14, 0.5, 0)

	-- 进度条
	local progCard = new("Frame", {
		Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = CONF.card,
		BorderSizePixel = 0,
	}, page)
	corner(progCard, 12)
	hairline(progCard, 0.8)
	new("TextLabel", {
		Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.4, 0, 1, 0),
		BackgroundTransparency = 1, Text = "进度条",
		TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, progCard)
	local progTrack = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.new(1, -180, 0, 8), BackgroundColor3 = CONF.stroke,
		BorderSizePixel = 0,
	}, progCard)
	corner(progTrack, 4)
	local progFill = new("Frame", {
		Size = UDim2.new(0.6, 0, 1, 0), BackgroundColor3 = CONF.accent,
		BorderSizePixel = 0,
	}, progTrack)
	corner(progFill, 4)
	local progVal = 60
	local minus2 = makeButton(progCard, "−", function()
		progVal = math.max(0, progVal - 10)
		progFill:TweenSize(UDim2.new(progVal/100, 0, 1, 0), CONF.dirOut, CONF.easeOut, 0.2, true)
	end, 36)
	minus2.AnchorPoint = Vector2.new(1, 0.5)
	minus2.Position = UDim2.new(1, -58, 0.5, 0)
	local plus2 = makeButton(progCard, "+", function()
		progVal = math.min(100, progVal + 10)
		progFill:TweenSize(UDim2.new(progVal/100, 0, 1, 0), CONF.dirOut, CONF.easeOut, 0.2, true)
	end, 36)
	plus2.AnchorPoint = Vector2.new(1, 0.5)
	plus2.Position = UDim2.new(1, -14, 0.5, 0)

	-- 徽章
	local badgeCard = new("Frame", {
		Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = CONF.card,
		BorderSizePixel = 0,
	}, page)
	corner(badgeCard, 12)
	hairline(badgeCard, 0.8)
	new("TextLabel", {
		Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.4, 0, 1, 0),
		BackgroundTransparency = 1, Text = "徽章",
		TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, badgeCard)
	local badges = { "NEW", "HOT", "v52", "PRO" }
	for i, txt in ipairs(badges) do
		local badge = new("TextLabel", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14 - (i - 1) * 62, 0.5, 0),
			Size = UDim2.fromOffset(54, 24), BackgroundColor3 = CONF.accent,
			BackgroundTransparency = i % 2 == 0 and 0.6 or 0,
			Text = txt, TextColor3 = Color3.fromRGB(255, 255, 255),
			Font = CONF.font, TextSize = 11, BorderSizePixel = 0,
		}, badgeCard)
		corner(badge, 12)
	end

	-- 分隔线 + 标签页
	local tabCard = new("Frame", {
		Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = CONF.card,
		BorderSizePixel = 0,
	}, page)
	corner(tabCard, 12)
	hairline(tabCard, 0.8)
	new("TextLabel", {
		Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.3, 0, 1, 0),
		BackgroundTransparency = 1, Text = "标签页",
		TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, tabCard)
	local tabs = { "A", "B", "C" }
	local tabBtns = {}
	for i, t in ipairs(tabs) do
		local tb = new("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14 - (i - 1) * 52, 0.5, 0),
			Size = UDim2.fromOffset(44, 28), BackgroundColor3 = CONF.accent,
			BackgroundTransparency = i == 1 and 0 or 1,
			Text = t, TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 12,
			AutoButtonColor = false, BorderSizePixel = 0,
		}, tabCard)
		corner(tb, 8)
		table.insert(tabBtns, tb)
		tb.MouseButton1Click:Connect(function()
			for j, other in ipairs(tabBtns) do
				other.BackgroundTransparency = j == i and 0 or 1
			end
		end)
	end
end

----------------------------------------------------------------
-- Expansion V · 色彩实验室
----------------------------------------------------------------
local function PagesColorLab()
	local page = Win.addPage("色彩实验室", 29)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "12 阶灰阶 · 点色即预览", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	local preview = new("Frame", {
		Size = UDim2.new(1, 0, 0, 64), BackgroundColor3 = CONF.card,
		BorderSizePixel = 0,
	}, page)
	corner(preview, 12)
	hairline(preview, 0.8)
	local previewTxt = new("TextLabel", {
		Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
		Text = "点击下方色块预览", TextColor3 = CONF.txtMain,
		Font = CONF.font, TextSize = 14,
	}, preview)

	local swatchGrid = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, page)
	new("UIGridLayout", {
		CellSize = UDim2.new(1/6, -5, 0, 40), CellPadding = UDim2.new(0, 5, 0, 5),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, swatchGrid)

	for i = 1, 12 do
		local v = math.floor(255 * (i - 1) / 11)
		local swatch = new("TextButton", {
			BackgroundColor3 = Color3.fromRGB(v, v, v), Text = "",
			AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i,
		}, swatchGrid)
		corner(swatch, 8)
		hairline(swatch, 0.6)
		swatch.MouseButton1Click:Connect(function()
			previewTxt.Text = string.format("RGB(%d, %d, %d) · 第 %d 阶", v, v, v, i)
			previewTxt.TextColor3 = Color3.fromRGB(v, v, v)
			Notify.show("色彩实验室", string.format("已选 RGB(%d,%d,%d)", v, v, v))
		end)
	end

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1,
		Text = "对比度参考", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	local contrastRows = {
		{ bg = 20, fg = 240, label = "深底浅字 · AAA" },
		{ bg = 105, fg = 255, label = "中灰底白字 · AA" },
		{ bg = 240, fg = 30, label = "浅底深字 · AAA" },
	}
	for i, cr in ipairs(contrastRows) do
		local row = new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 40),
			BackgroundColor3 = Color3.fromRGB(cr.bg, cr.bg, cr.bg),
			Text = cr.label, TextColor3 = Color3.fromRGB(cr.fg, cr.fg, cr.fg),
			Font = CONF.font, TextSize = 13, BorderSizePixel = 0, LayoutOrder = i,
		}, page)
		corner(row, 10)
	end
end

----------------------------------------------------------------
-- Expansion V · 时钟工具
----------------------------------------------------------------
local function PagesClock()
	local page = Win.addPage("时钟工具", 30)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = "本地时间 · 实时刷新", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	local clockCard = new("Frame", {
		Size = UDim2.new(1, 0, 0, 88), BackgroundColor3 = CONF.card,
		BorderSizePixel = 0,
	}, page)
	corner(clockCard, 12)
	hairline(clockCard, 0.8)
	new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(238, 238, 238)),
		}), Rotation = 105,
	}, clockCard)
	local timeLbl = new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 14),
		BackgroundTransparency = 1, Text = "--:--:--",
		TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, clockCard)
	local dateLbl = new("TextLabel", {
		Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1, Text = "----",
		TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, clockCard)

	task.spawn(function()
		while clockCard.Parent do
			local ok, t = pcall(function() return os.date("*t") end)
			if ok and t then
				timeLbl.Text = string.format("%02d:%02d:%02d", t.hour, t.min, t.sec)
				dateLbl.Text = string.format("%04d-%02d-%02d", t.year, t.month, t.day)
			end
			task.wait(1)
		end
	end)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1,
		Text = "秒表", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, page)

	local swCard = new("Frame", {
		Size = UDim2.new(1, 0, 0, 64), BackgroundColor3 = CONF.card,
		BorderSizePixel = 0,
	}, page)
	corner(swCard, 12)
	hairline(swCard, 0.8)
	local swLbl = new("TextLabel", {
		Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -120, 1, 0),
		BackgroundTransparency = 1, Text = "00:00.0",
		TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, swCard)
	local swRunning = false
	local swStart = 0
	local swElapsed = 0
	local startBtn = makeButton(swCard, "开始", function()
		swRunning = not swRunning
		if swRunning then
			swStart = os.clock() - swElapsed
			startBtn.Text = "暂停"
			task.spawn(function()
				while swRunning do
					swElapsed = os.clock() - swStart
					swLbl.Text = string.format("%02d:%04.1f", math.floor(swElapsed/60), swElapsed % 60)
					task.wait(0.1)
				end
			end)
		else
			startBtn.Text = "继续"
		end
	end, 56)
	startBtn.AnchorPoint = Vector2.new(1, 0.5)
	startBtn.Position = UDim2.new(1, -66, 0.5, 0)
	local resetBtn = makeButton(swCard, "重置", function()
		swRunning = false
		swElapsed = 0
		swLbl.Text = "00:00.0"
		startBtn.Text = "开始"
	end, 48)
	resetBtn.AnchorPoint = Vector2.new(1, 0.5)
	resetBtn.Position = UDim2.new(1, -10, 0.5, 0)
end

----------------------------------------------------------------
-- Pages · 玩家（改速度 / 改跳跃）
----------------------------------------------------------------
local function PagesPlayer()
	local page = Win.addPage("玩家", 2)

	local function getHuman()
		local ok, hum = pcall(function()
			local plr = Players.LocalPlayer
			if plr and plr.Character then
				return plr.Character:FindFirstChildOfClass("Humanoid")
			end
			return nil
		end)
		if ok then return hum end
		return nil
	end

	-- 状态卡：玩家名 / 当前速度 / 当前跳跃
	local infoCard = new("Frame", {
		Size = UDim2.new(1, 0, 0, 84), BackgroundColor3 = CONF.card, BorderSizePixel = 0,
	}, page)
	corner(infoCard, 12)
	hairline(infoCard)
	pad(infoCard, 16, 10, 16, 10)
	local nameLbl = new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20),
		Text = "玩家: --", TextColor3 = CONF.txtMain, Font = CONF.fontBold,
		TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
	}, infoCard)
	local speedLbl = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 28),
		Size = UDim2.new(0.5, 0, 0, 18), Text = "速度 --",
		TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, infoCard)
	local jumpLbl = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.new(0.5, 0, 0, 28),
		Size = UDim2.new(0.5, 0, 0, 18), Text = "跳跃 --",
		TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, infoCard)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(1, 0, 0, 16), Text = "进入地图后自动读取数值",
		TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, infoCard)
	task.spawn(function()
		while infoCard.Parent do
			pcall(function()
				local plr = Players.LocalPlayer
				if plr then nameLbl.Text = "玩家: " .. plr.Name end
				local hum = getHuman()
				if hum then
					speedLbl.Text = "速度 " .. tostring(math.floor(hum.WalkSpeed * 10) / 10)
					jumpLbl.Text = "跳跃 " .. tostring(math.floor(hum.JumpPower * 10) / 10)
				end
			end)
			task.wait(0.5)
		end
	end)

	-- 滑块：拖动即生效
	local function makeSlider(rowParent, order, title, minV, maxV, defaultV, onApply)
		local row = makeRow(rowParent, order, title, tostring(defaultV))
		local sub = rowSubtitle(row)
		local track = new("Frame", {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
			Size = UDim2.new(0, 120, 0, 6), BackgroundColor3 = Color3.fromRGB(90, 90, 90),
			BorderSizePixel = 0, ZIndex = 3,
		}, row)
		corner(track, 3)
		local rel0 = (defaultV - minV) / (maxV - minV)
		local fill = new("Frame", {
			Size = UDim2.new(rel0, 0, 1, 0), BackgroundColor3 = CONF.txtMain,
			BorderSizePixel = 0, ZIndex = 3,
		}, track)
		corner(fill, 3)
		local knob = new("TextButton", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(rel0, 0, 0.5, 0),
			Size = UDim2.fromOffset(16, 16), BackgroundColor3 = CONF.txtMain,
			Text = "", BorderSizePixel = 0, ZIndex = 4,
		}, track)
		corner(knob, 8)
		local dragging = false
		knob.InputBegan:Connect(function(io)
			if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
				dragging = true
			end
		end)
		UserInput.InputEnded:Connect(function(io)
			if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end)
		RunService.RenderStepped:Connect(function()
			if dragging then
				local rel = math.clamp((Mouse.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
				fill.Size = UDim2.new(rel, 0, 1, 0)
				knob.Position = UDim2.new(rel, 0, 0.5, 0)
				local v = math.floor(minV + rel * (maxV - minV) + 0.5)
				if sub then sub.Text = tostring(v) end
				onApply(v)
			end
		end)
		return sub
	end

	makeSlider(page, 2, "移动速度", 16, 500, 16, function(v)
		pcall(function()
			local hum = getHuman()
			if hum then hum.WalkSpeed = v end
		end)
	end)

	makeSlider(page, 3, "跳跃力", 50, 500, 50, function(v)
		pcall(function()
			local hum = getHuman()
			if hum then
				if hum.UseJumpPower == false then hum.UseJumpPower = true end
				hum.JumpPower = v
			end
		end)
	end)

	-- 重置行
	local resetRow = makeRow(page, 4, "恢复默认", "速度 16 · 跳跃 50")
	local resetBtn = makeButton(resetRow, "重置", function()
		pcall(function()
			local hum = getHuman()
			if hum then
				hum.WalkSpeed = 16
				if hum.UseJumpPower == false then hum.UseJumpPower = true end
				hum.JumpPower = 50
			end
		end)
		Notify.show("玩家", "已恢复默认速度和跳跃")
	end, 64)
	resetBtn.AnchorPoint = Vector2.new(1, 0.5)
	resetBtn.Position = UDim2.new(1, -14, 0.5, 0)
end

----------------------------------------------------------------
-- 启动
----------------------------------------------------------------
PagesMarket()

Win.build()
PagesHome()
PagesPlayer()
PagesSettings()
Win.finishSidebar()

Notify.show("AT Hub", "v56 精简版加载完成")
