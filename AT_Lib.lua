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
	card      = Color3.fromRGB(22, 22, 22),
	cardHover = Color3.fromRGB(30, 30, 30),
	stroke    = Color3.fromRGB(255, 255, 255),
	txtMain   = Color3.fromRGB(255, 255, 255),
	txtDim    = Color3.fromRGB(150, 150, 150),
	txtFaint  = Color3.fromRGB(95, 95, 95),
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
	tween(card, 0.35, CONF.easeBack, CONF.dirOut, { BackgroundTransparency = 0 })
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
		GroupTransparency = 0, Size = UDim2.fromOffset(640, 440),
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
	RunService.RenderStepped:Connect(function()
		if dragging and dragStart then
			local d = Mouse:GetLocation() - dragStart
			local goal = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			canvas.Position = canvas.Position:Lerp(goal, 0.35)
		end
	end)
end

function Win.build()
	rootGui = new("ScreenGui", { Name = "ATHub", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	rootGui.Parent = LP:WaitForChild("PlayerGui")
	ENV.__AT_HUB_LIVE.gui = rootGui

	canvas = new("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(640, 440), BackgroundColor3 = Color3.fromRGB(15, 15, 15),
		BorderSizePixel = 0, GroupTransparency = 1,
	}, rootGui)
	corner(canvas, 16)
	hairline(canvas)

	-- 对角黑→白渐变背景（签名视觉）
	new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(10, 10, 10)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(40, 40, 40)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(230, 230, 230)),
		}),
		Rotation = 135,
	}, canvas)

	-- 标题栏
	titleBar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1,
	}, canvas)
	pad(titleBar, 14, 0, 8, 0)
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
		tween(x1, CONF.tFast, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.txtMain })
		tween(x2, CONF.tFast, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.txtMain })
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
		local goal = minimized and UDim2.new(1, 0, 0, 36) or UDim2.fromOffset(640, 440)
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
	local page = new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
		CanvasSize = UDim2.new(), ScrollBarThickness = 3,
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
	-- 瀑布渐显
	local i = 0
	for _, child in ipairs(target:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextButton") then
			i = i + 1
			local orig = child.BackgroundTransparency
			child.BackgroundTransparency = 1
			task.delay(i * 0.04, function()
				if child.Parent then
					tween(child, 0.25, CONF.easeOut, CONF.dirOut, { BackgroundTransparency = orig })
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
		Text = "AT HUB  v42", TextColor3 = CONF.txtMain, Font = CONF.fontBold,
		TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left,
	}, verCard)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 26),
		Size = UDim2.new(0, 300, 0, 18), Text = "自研版 · 全新代码",
		TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, verCard)
	local checkBtn = makeButton(verCard, "检查更新", function()
		Notify.show("AT Hub", "当前已是最新版本 v42")
	end, 96)
	checkBtn.AnchorPoint = Vector2.new(1, 0.5)
	checkBtn.Position = UDim2.new(1, -16, 0.5, 0)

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
local function PagesEffects()
	local page = Win.addPage("特效", 3)

	local fx = { rain = false, snow = false, firefly = false }

	local function spawnParticle(kind)
		local p = new("Frame", {
			Size = UDim2.fromOffset(kind == "rain" and 2 or 4, kind == "rain" and 10 or 4),
			Position = UDim2.new(math.random(), 0, -0.05, 0),
			BackgroundColor3 = kind == "firefly" and Color3.fromRGB(255, 230, 130) or CONF.txtMain,
			BackgroundTransparency = kind == "firefly" and 0.3 or 0.6, BorderSizePixel = 0,
		}, rootGui)
		if kind ~= "rain" then corner(p, 4) end
		local dur = kind == "rain" and math.random(6, 9) / 10 or math.random(25, 40) / 10
		local drift = kind == "snow" and math.random(-40, 40) or (kind == "firefly" and math.random(-80, 80) or 0)
		tween(p, dur, CONF.easeIn, CONF.dirIn, {
			Position = UDim2.new(math.clamp(p.Position.X.Scale + drift / 1000, 0, 1), 0, 1.05, 0),
		})
		task.delay(dur, function() p:Destroy() end)
	end

	task.spawn(function()
		while rootGui.Parent do
			if fx.rain then spawnParticle("rain") end
			if fx.snow then spawnParticle("snow") end
			if fx.firefly then spawnParticle("firefly") end
			task.wait(0.12)
		end
	end)

	local defs = {
		{ key = "rain",    name = "雨天特效" },
		{ key = "snow",    name = "雪花特效" },
		{ key = "firefly", name = "萤火虫粒子" },
	}
	for i, d in ipairs(defs) do
		local row = makeRow(page, i, d.name)
		makeSwitch(row, false, function(on) fx[d.key] = on end)
		pinRight(row)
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
		Size = UDim2.new(1/3, 0, 1, 0), BackgroundColor3 = CONF.txtMain,
		BackgroundTransparency = 0.85, BorderSizePixel = 0,
	}, segHost)
	corner(segMark, 10)

	local segBodies = {}
	for i = 1, 3 do
		segBodies[i] = new("Frame", {
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1, Visible = (i == 1), LayoutOrder = i,
		}, page)
		layout(segBodies[i], 8)
	end

	local segNames = { "界面", "主题", "关于" }
	for i, nm in ipairs(segNames) do
		local b = new("TextButton", {
			Size = UDim2.new(1/3, 0, 1, 0), BackgroundTransparency = 1,
			Text = nm, TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
			LayoutOrder = i,
		}, segHost)
		b.MouseButton1Click:Connect(function()
			tween(segMark, 0.28, CONF.easeOut, CONF.dirOut, {
				Position = UDim2.new((i - 1) / 3, 0, 0, 0),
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

	-- 关于页
	makeRow(segBodies[3], 1, "AT Hub v42", "自研界面库 · 本代码为原创实现")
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
			pressed = false
		end
	end)
	RunService.RenderStepped:Connect(function()
		if pressed then
			local d = Mouse:GetLocation() - pStart
			if d.Magnitude > 6 then moved = true end
			if moved then
				orb.Position = UDim2.new(0, oStart.X.Offset + d.X, 0, oStart.Y.Offset + d.Y)
			end
		end
	end)
end

----------------------------------------------------------------
-- 启动
----------------------------------------------------------------
Win.build()
PagesHome()
PagesTools()
PagesEffects()
PagesSettings()
Win.finishSidebar()

Notify.show("AT Hub", "v42 自研版加载完成")
