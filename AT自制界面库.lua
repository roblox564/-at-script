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
		-- 构建期间 gui 还没挂上，用 loading 标记防止连点两次导致双份界面叠加
		if ENV.__AT_HUB_LIVE.loading and os.clock() - (ENV.__AT_HUB_LIVE.loadingSince or 0) < 20 then
			alive = true
			return
		end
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
ENV.__AT_HUB_LIVE = { gui = nil, loading = true, loadingSince = os.clock() }

-- 版本号唯一出处：检查更新、关于页、加载提示都读这里，不会再各写各的对不上
local AT_VERSION = "v1.00180"

----------------------------------------------------------------
-- 设置记忆 · 主题 / FOV 跨重进保留（执行器支持写文件则落盘，否则仅本次会话生效）
----------------------------------------------------------------
local Prefs = { data = {} }
local PREF_FILE = "AT_Hub_prefs.json"
local okRF, rf = pcall(function() return readfile end)
local okWF, wf = pcall(function() return writefile end)
local okISF, isf = pcall(function() return isfile end)
local function prefsLoad()
	local ok, saved = pcall(function()
		if ENV.__AT_HUB_PREFS then return ENV.__AT_HUB_PREFS end
		if okRF and type(rf) == "function" and okISF and type(isf) == "function" and isf(PREF_FILE) then
			return game:GetService("HttpService"):JSONDecode(rf(PREF_FILE))
		end
	end)
	if ok and type(saved) == "table" then Prefs.data = saved end
end
local function prefsSave()
	ENV.__AT_HUB_PREFS = Prefs.data
	pcall(function()
		if okWF and type(wf) == "function" then
			wf(PREF_FILE, game:GetService("HttpService"):JSONEncode(Prefs.data))
		end
	end)
end
prefsLoad()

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
	-- 视觉基调：墨蓝夜色 + 电光靛蓝点缀（一套颜色管到底，不再东一块西一块）
	bgDark    = Color3.fromRGB(17, 19, 30),
	card      = Color3.fromRGB(34, 38, 58),
	cardHover = Color3.fromRGB(46, 51, 76),
	stroke    = Color3.fromRGB(255, 255, 255),
	txtMain   = Color3.fromRGB(255, 255, 255),
	txtDim    = Color3.fromRGB(176, 182, 205),
	txtFaint  = Color3.fromRGB(126, 132, 158),
	accent    = Color3.fromRGB(122, 138, 255),
	panel     = Color3.fromRGB(28, 32, 50),
	track     = Color3.fromRGB(62, 68, 96),
	font      = Enum.Font.GothamMedium,
	fontBold  = Enum.Font.GothamBold,
	radius    = 12,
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
			tween(row, 0.08, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = baseBg })
		end
	end)
	row.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			tween(row, CONF.tNorm, CONF.easeBack, CONF.dirOut, { BackgroundColor3 = hiBg })
		end
	end)
end

----------------------------------------------------------------
-- Widget · 胶囊开关
----------------------------------------------------------------
-- 快捷切换注册表：带 bindId 的开关登记进来，快捷面板和按键绑定远程拨动
local QuickReg = {}

local function makeSwitch(parent, initial, onToggle, bindId)
	local state = initial and true or false
	local bg = new("TextButton", {
		Size = UDim2.fromOffset(52, 28), BackgroundTransparency = 0.25,
		BackgroundColor3 = state and CONF.accent or Color3.fromRGB(70, 70, 70),
		Text = "", AutoButtonColor = false, BorderSizePixel = 0,
	}, parent)
	corner(bg, 13)
	hairline(bg, 0.85)
	local knob = new("Frame", {
		Size = UDim2.fromOffset(22, 22), Position = UDim2.new(0, state and 27 or 3, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = CONF.txtMain,
		BorderSizePixel = 0, ZIndex = 2,
	}, bg)
	corner(knob, 10)
	-- 旋钮微渐变，立体一点
	new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(225, 225, 225)),
		Rotation = 90,
	}, knob)
	-- 快捷切换：登记远程拨动入口（拨动时同步开关外观，不再只是改状态）
	if bindId then
		QuickReg[bindId] = {
			get = function() return state end,
			toggle = function()
				state = not state
				knob.Position = UDim2.new(0, state and 27 or 3, 0.5, 0)
				bg.BackgroundColor3 = state and CONF.accent or Color3.fromRGB(70, 70, 70)
				if onToggle then onToggle(state) end
				-- 状态变化广播：快捷面板的状态灯跟着亮灭
				if QuickReg.onChange then pcall(QuickReg.onChange, bindId, state) end
			end,
		}
	end
	bg.MouseButton1Click:Connect(function()
		state = not state
		-- 拉长再回弹的手感
		tween(knob, 0.18, CONF.easeOut, CONF.dirOut, { Size = UDim2.fromOffset(30, 20) })
		task.delay(0.18, function()
			tween(knob, 0.22, CONF.easeBack, CONF.dirOut, {
				Size = UDim2.fromOffset(20, 20),
				Position = UDim2.new(0, state and 27 or 3, 0.5, 0),
			})
			tween(bg, 0.22, CONF.easeOut, CONF.dirOut, {
				BackgroundColor3 = state and CONF.accent or Color3.fromRGB(70, 70, 70),
			})
			knob.BackgroundColor3 = CONF.txtMain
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
		Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = CONF.card,
		BackgroundTransparency = 0.1,
		Text = "", AutoButtonColor = false, BorderSizePixel = 0,
		LayoutOrder = order or 0,
	}, parentCard)
	pad(row, 14, 8, 14, 8)
	-- 卡片质感：纵向微渐变 + 发丝描边，渐变收轻一点不显脏（金属拉丝同族的哑光面板）
	new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(214, 214, 214)),
		Rotation = 90,
	}, row)
	hairline(row, 0.94)
	local label = new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -70, 1, 0), Text = title or "",
		TextColor3 = CONF.txtMain, Font = CONF.font,
		TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	if subtitle then
		label.Size = UDim2.new(1, -70, 0.55, 0)
		new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 22),
			Size = UDim2.new(1, -70, 0.45, 0), Text = subtitle,
			TextColor3 = CONF.txtDim, Font = CONF.font,
			TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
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
		Size = UDim2.new(0, w or 110, 0, 38), BackgroundColor3 = Color3.fromRGB(54, 60, 98),
		Text = text or "按钮", TextColor3 = CONF.txtMain, Font = CONF.font,
		TextSize = 14, AutoButtonColor = false, BorderSizePixel = 0,
	}, parent)
	corner(btn, 10)
	new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(198, 198, 198)),
		Rotation = 90,
	}, btn)
	hairline(btn, 0.9)
	hoverable(btn, Color3.fromRGB(54, 60, 98), Color3.fromRGB(74, 82, 132))
	btn.MouseButton1Click:Connect(function()
		tween(btn, 0.08, CONF.easeOut, CONF.dirOut, { Size = UDim2.new(0, btn.Size.Width.Offset - 3, 0, btn.Size.Height.Offset - 2) })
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
		if c:IsA("GuiObject") then table.insert(kids, c) end
	end
	if #kids >= 3 then kids[1]:Destroy() end
	-- 精简模式：更矮更透明，不挡游戏画面
	local mini = Prefs.data.notifmini == true
	local card = new("TextButton", {
		Size = UDim2.new(1, 0, 0, mini and 46 or 64), BackgroundColor3 = CONF.panel,
		BorderSizePixel = 0, BackgroundTransparency = mini and 0.25 or 1,
		Text = "", AutoButtonColor = false,
	}, Notify.holder)
	corner(card, 12)
	hairline(card)
	pad(card, 14, 10, 14, 10)
	-- 通知质感：左侧强调条 + 纵向微渐变
	new("Frame", {
		Size = UDim2.new(0, 3, 1, -16), Position = UDim2.new(0, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = CONF.txtMain, BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	}, card)
	new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 205, 205)),
		Rotation = 90,
	}, card)
	-- 点一下通知立即关掉
	card.MouseButton1Click:Connect(function()
		card:Destroy()
	end)
	new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18),
		Text = title or "通知", TextColor3 = CONF.txtMain, Font = CONF.fontBold,
		TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
	}, card)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, mini and 17 or 20),
		Size = UDim2.new(1, 0, 0, mini and 24 or 30), Text = body or "",
		TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = mini and 12 or 13,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
	}, card)
	-- 进入方向自适应：通知在底部时从下滑入，否则从右滑入
	local fromBottom = Notify.holder.AnchorPoint.Y == 1
	if fromBottom then
		card.Position = UDim2.new(card.Position.X.Scale, card.Position.X.Offset, 1.4, 0)
		tween(card, 0.35, CONF.easeBack, CONF.dirOut, { BackgroundTransparency = 0, Position = UDim2.new(0, 0, 1, 0) })
	else
		card.Position = UDim2.new(1.2, 0, card.Position.Y.Scale, card.Position.Y.Offset)
		tween(card, 0.35, CONF.easeBack, CONF.dirOut, { BackgroundTransparency = 0, Position = UDim2.new(0, 0, card.Position.Y.Scale, card.Position.Y.Offset) })
	end
	-- 底部倒计时进度条：3.2 秒自动关闭前有预期
	local prog = new("Frame", {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = CONF.txtMain,
		BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 3,
	}, card)
	tween(prog, 3.2, CONF.easeOut, CONF.dirOut, { Size = UDim2.new(0, 0, 0, 2) })
	task.delay(3.2, function()
		-- 手动点掉的通知不再重复补动画
		if not card.Parent then return end
		tween(card, 0.25, CONF.easeOut, CONF.dirOut, { BackgroundTransparency = 1 })
		task.delay(0.3, function() card:Destroy() end)
	end)
end

----------------------------------------------------------------
-- Window · 窗口外壳
----------------------------------------------------------------
local Win = { pages = {}, pageOrder = {} }
-- 连接生命周期：所有常驻连接统一登记，关闭界面时一并断开，不再后台空转
Win.conns = {}
-- 关界面前要恢复的一次性状态（飞行部件/夜视/无重力等）统一登记，关掉就还原
Win.onClose = {}
local function keepConn(c)
	table.insert(Win.conns, c)
	return c
end

-- 全局帧率计数：状态卡和信息卡共用这一个每帧连接，不再各开一个空转
-- 两个独立计数器，各消费方自己清零，互不抢帧
local fpsFrames, fpsFrames2 = 0, 0
keepConn(RunService.RenderStepped:Connect(function()
	fpsFrames = fpsFrames + 1
	fpsFrames2 = fpsFrames2 + 1
end))

local rootGui, canvas, body, sideBar, pageHost, titleBar
local island
local minimized = false
local pageButtons = {}
local currentPage = nil
local marker
local pageGen = 0
local sideW = 150

-- 通用滑块拖动：记录手指真实位置，手机/鼠标都跟手（设置页四个滑块此前用过期 Mouse 坐标，手机上一拖就飞）
local function bindSliderDrag(knob, track, fill, onRel, onRelease)
	local dragging = false
	local lastPos = nil
	knob.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			lastPos = Vector2.new(io.Position.X, io.Position.Y)
		end
	end)
	keepConn(UserInput.InputChanged:Connect(function(io)
		if dragging and (io.UserInputType == Enum.UserInputType.MouseMovement or io.UserInputType == Enum.UserInputType.Touch) then
			lastPos = Vector2.new(io.Position.X, io.Position.Y)
		end
	end))
	keepConn(UserInput.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			if dragging and onRelease then pcall(onRelease) end
			dragging = false
		end
	end))
	keepConn(RunService.RenderStepped:Connect(function()
		-- 收起或关掉界面后立刻停手，不再跟着手指改数值
		if dragging and canvas and canvas.Visible and not minimized then
			local px = lastPos and lastPos.X or Mouse.X
			local rel = math.clamp((px - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
			fill.Size = UDim2.new(rel, 0, 1, 0)
			knob.Position = UDim2.new(rel, 0, 0.5, 0)
			pcall(onRel, rel)
		end
	end))
end

function Win.playOpen()
	-- 记住当前尺寸：收起再展开不再被硬编码重置，小屏也不会被撑爆
	local sz = Win.lastSize or canvas.Size
	tween(canvas, 0.28, CONF.easeBack, CONF.dirOut, {
		GroupTransparency = 0, Size = sz,
	})
end

-- 最小化 / 还原：缩起来后顶部弹灵动岛
function Win.setMinimized(m)
	minimized = m
	if minimized then
		canvas.Visible = false
		if island then
			island.Size = UDim2.fromOffset(60, 30)
			island.Visible = true
			tween(island, 0.35, CONF.easeBack, CONF.dirOut, { Size = UDim2.fromOffset(120, 30) })
		end
	else
		if island then island.Visible = false end
		canvas.Visible = true
		Win.playOpen()
	end
end

function Win.playClose()
	tween(canvas, 0.2, CONF.easeOut, CONF.dirOut, { GroupTransparency = 1 })
	task.delay(0.22, function()
		-- 先把玩家页开着的功能恢复原状（飞行部件/夜视/无重力/X光等），不留孤儿状态
		for _, fn in ipairs(Win.onClose or {}) do
			pcall(fn)
		end
		Win.onClose = {}
		-- 断开所有常驻连接（拖拽/滑块/阴影/计数），关掉后后台不再空转
		for _, c in ipairs(Win.conns) do
			pcall(function() c:Disconnect() end)
		end
		Win.conns = {}
		-- 重生恢复连接也一并断开，避免旧实例残留
		if ENV.__AT_HUB_LIVE and ENV.__AT_HUB_LIVE.reapplyConn then
			pcall(function() ENV.__AT_HUB_LIVE.reapplyConn:Disconnect() end)
		end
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
	keepConn(UserInput.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
	-- 双击标题栏最小化/还原
	local lastClick = 0
	titleBar.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			local now = os.clock()
			if now - lastClick < 0.3 then
				Win.setMinimized(not minimized)
			end
			lastClick = now
		end
	end)
	keepConn(RunService.RenderStepped:Connect(function()
		if dragging and dragStart then
			local d = Mouse:GetLocation() - dragStart
			local goal = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			canvas.Position = canvas.Position:Lerp(goal, 0.35)
		end
	end))
	-- 拖动结束：靠近屏幕边缘自动吸附
	keepConn(RunService.RenderStepped:Connect(function()
		if not dragging and startPos and canvas.Position ~= startPos then
			local cam = workspace.CurrentCamera
			if cam then
				local vp = cam.ViewportSize
				local pos = canvas.Position
				local snapX, snapY = nil, nil
				if pos.X.Offset < 60 then snapX = 10 end
				if pos.X.Offset > vp.X - 60 then snapX = vp.X - canvas.AbsoluteSize.X - 10 end
				if pos.Y.Offset < 60 then snapY = 10 end
				if pos.Y.Offset > vp.Y - 60 then snapY = vp.Y - canvas.AbsoluteSize.Y - 10 end
				if snapX or snapY then
					tween(canvas, 0.25, CONF.easeBack, CONF.dirOut, {
						Position = UDim2.new(0, snapX or pos.X.Offset, 0, snapY or pos.Y.Offset),
					})
					startPos = nil
				end
			end
		end
	end))
end

function Win.build()
	-- 重复加载保护：先清掉旧界面，避免新旧叠加导致页签错乱、功能消失
	pcall(function()
		local pg = LP:FindFirstChildOfClass("PlayerGui")
		if pg then
			for _, g in ipairs(pg:GetChildren()) do
				if g:IsA("ScreenGui") and (g.Name == "ATHub" or g.Name == "ATHubError") then
					g:Destroy()
				end
			end
		end
	end)
	rootGui = new("ScreenGui", { Name = "ATHub", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	rootGui.Parent = LP:WaitForChild("PlayerGui")
	ENV.__AT_HUB_LIVE.gui = rootGui
	ENV.__AT_HUB_LIVE.loading = nil

	-- 窗口尺寸按屏幕自适应：按屏幕比例给足空间，不再被 232px 顶死（又小又挤的根源）
	local vpCam = workspace.CurrentCamera
	local vpSize = vpCam and vpCam.ViewportSize or Vector2.new(1024, 768)
	local winW = math.clamp(math.floor(vpSize.X * 0.4), 320, 520)
	local winH = math.clamp(math.floor(vpSize.Y * 0.62), 260, 560)
	Win.lastSize = UDim2.fromOffset(winW, winH)
	canvas = new("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(winW, winH), BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0, GroupTransparency = 1,
	}, rootGui)
	corner(canvas, 16)
	hairline(canvas)

	-- 窗口投影：双层柔影（轻薄款，不再糊成一坨黑边）
	local shadow1 = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = canvas.Position,
		Size = UDim2.new(0, winW + 28, 0, winH + 28),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.93,
		BorderSizePixel = 0, ZIndex = 0,
	}, rootGui)
	corner(shadow1, 24)
	local shadow2 = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = canvas.Position,
		Size = UDim2.new(0, winW + 10, 0, winH + 10),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.87,
		BorderSizePixel = 0, ZIndex = 0,
	}, rootGui)
	corner(shadow2, 18)
	-- 阴影跟随：位置没变就跳过，省掉每帧白做的属性写入
	local lastShadowPos = nil
	keepConn(RunService.RenderStepped:Connect(function()
		if canvas.Position ~= lastShadowPos or shadow1.Visible ~= canvas.Visible then
			lastShadowPos = canvas.Position
			shadow1.Position = canvas.Position
			shadow2.Position = canvas.Position
			shadow1.Visible = canvas.Visible
			shadow2.Visible = canvas.Visible
		end
	end))

	-- 金属拉丝底：明暗交替的金属光泽带（拉丝铝板在光下的感觉），仍是墨蓝一族
	Win.grad = new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(54, 59, 92)),
			ColorSequenceKeypoint.new(0.22, Color3.fromRGB(30, 34, 56)),
			ColorSequenceKeypoint.new(0.48, Color3.fromRGB(46, 51, 82)),
			ColorSequenceKeypoint.new(0.74, Color3.fromRGB(24, 27, 45)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(38, 42, 68)),
		}),
		Rotation = 135,
	}, canvas)

	-- 夜空布景：小月亮 + 碎星 + 远山剪影，垫在所有内容下面（ZIndex 0）
	local backdrop = new("Frame", {
		Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
		BorderSizePixel = 0, ZIndex = 0,
	}, canvas)
	-- 碎星：十几颗大小亮度不一的小星点，右上区域密一些
	math.randomseed(42)
	for s = 1, 14 do
		local star = new("Frame", {
			Position = UDim2.new(math.random(5, 95) / 100, 0, math.random(4, 55) / 100, 0),
			Size = UDim2.fromOffset(math.random(2, 3), math.random(2, 3)),
			BackgroundColor3 = Color3.fromRGB(235, 238, 255),
			BackgroundTransparency = math.random(4, 8) / 10, BorderSizePixel = 0, ZIndex = 0,
		}, backdrop)
		corner(star, 2)
	end
	-- 月亮：右上角一轮小而亮的圆月，柔光一圈
	local moonGlow = new("Frame", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 12),
		Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Color3.fromRGB(225, 228, 255),
		BackgroundTransparency = 0.9, BorderSizePixel = 0, ZIndex = 0,
	}, backdrop)
	corner(moonGlow, 20)
	local moon = new("Frame", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 12),
		Size = UDim2.fromOffset(22, 22), BackgroundColor3 = Color3.fromRGB(238, 240, 255),
		BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 0,
	}, backdrop)
	corner(moon, 11)
	-- 远山剪影：底部两坨深色圆弧，比背景更深一层，不抢戏
	local hill1 = new("Frame", {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, -30, 1, 8),
		Size = UDim2.new(0.7, 0, 0, 40), BackgroundColor3 = Color3.fromRGB(12, 13, 22),
		BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 0,
	}, backdrop)
	corner(hill1, 40)
	local hill2 = new("Frame", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 24, 1, 4),
		Size = UDim2.new(0.75, 0, 0, 30), BackgroundColor3 = Color3.fromRGB(14, 16, 27),
		BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 0,
	}, backdrop)
	corner(hill2, 34)
	-- 金属拉丝：一匹横向细纹织进底色里，深浅不一——拉丝质感的关键一层
	for s = 1, 18 do
		new("Frame", {
			Position = UDim2.new(0, 0, math.random(5, 97) / 100, 0),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = Color3.fromRGB(205, 212, 248),
			BackgroundTransparency = math.random(86, 96) / 100, BorderSizePixel = 0, ZIndex = 0,
		}, backdrop)
	end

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
	-- 标题左侧主题蓝圆点：一眼认出品牌色
	local logoDot = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(7, 7), BackgroundColor3 = CONF.accent,
		BorderSizePixel = 0,
	}, titleBar)
	corner(logoDot, 4)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0, 186, 1, 0),
		Text = "AT HUB", TextColor3 = CONF.txtMain, Font = CONF.fontBold,
		TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
	}, titleBar)
	-- 标题栏呼吸指示灯：像系统状态灯一样缓慢明灭
	local tDot = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0, -8, 0.5, 0),
		Size = UDim2.fromOffset(6, 6), BackgroundColor3 = CONF.accent,
		BackgroundTransparency = 0.3, BorderSizePixel = 0,
	}, titleBar)
	corner(tDot, 3)
	task.spawn(function()
		while tDot.Parent do
			tween(tDot, 1.2, CONF.easeOut, Enum.EasingDirection.InOut, { BackgroundTransparency = 0.75 })
			task.wait(1.2)
			tween(tDot, 1.2, CONF.easeOut, Enum.EasingDirection.InOut, { BackgroundTransparency = 0.3 })
			task.wait(1.2)
		end
	end)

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

	-- 最小化：一条短横线（悬停提亮，跟关闭键一个手感）
	local minBtn = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -42, 0.5, 0),
		Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 1, Text = "",
	}, titleBar)
	local minBar = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(12, 2), BackgroundColor3 = CONF.txtDim, BorderSizePixel = 0,
	}, minBtn)
	minBtn.MouseEnter:Connect(function()
		tween(minBar, CONF.tFast, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.txtMain, Size = UDim2.fromOffset(14, 2) })
	end)
	minBtn.MouseLeave:Connect(function()
		tween(minBar, CONF.tNorm, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = CONF.txtDim, Size = UDim2.fromOffset(12, 2) })
	end)
	minBtn.MouseButton1Click:Connect(function()
		Win.setMinimized(not minimized)
	end)

	-- 主体
	body = new("Frame", {
		Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 1, -36),
		BackgroundTransparency = 1,
	}, canvas)

	-- 侧栏（固定左侧边栏：半透明底色 + 右侧细线，页签不再各自带底）
	sideBar = new("Frame", {
		Size = UDim2.new(0, sideW, 1, 0), BackgroundColor3 = CONF.panel,
		BackgroundTransparency = 0.3, BorderSizePixel = 0,
	}, body)
	pad(sideBar, 10, 10, 6, 10)
	layout(sideBar, 4)
	new("Frame", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = CONF.txtMain,
		BackgroundTransparency = 0.92, BorderSizePixel = 0,
	}, sideBar)

	-- 页面容器（侧栏右侧为内容区）
	pageHost = new("Frame", {
		Position = UDim2.new(0, sideW, 0, 0), Size = UDim2.new(1, -sideW, 1, 0),
		BackgroundTransparency = 1, ClipsDescendants = true,
	}, body)

	Notify.init(rootGui)
	Win.makeIsland()
	Win.bindDrag()
	Win.playOpen()
end

----------------------------------------------------------------
-- Sidebar · 页签与滑动标记
----------------------------------------------------------------
-- 手绘矢量图标：每个页签一枚，纯 Frame 拼装（不用 emoji），选中染主题蓝、悬停提亮
local iconParts = {}
local function setIconColor(btn, color)
	for _, part in ipairs(iconParts[btn] or {}) do
		tween(part, CONF.tFast, CONF.easeOut, CONF.dirOut, { BackgroundColor3 = color })
	end
end
local function drawIcon(btn, name)
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(16, 16), BackgroundTransparency = 1, ZIndex = 2,
	}, btn)
	local parts = {}
	local function part(props, r)
		props.BackgroundColor3 = CONF.txtDim
		props.BorderSizePixel = 0
		props.ZIndex = 2
		local p = new("Frame", props, holder)
		corner(p, r or 2)
		table.insert(parts, p)
	end
	if name == "主页" then
		-- 小房子：菱形屋顶 + 方身
		part({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.fromOffset(8, 8), Rotation = 45 })
		part({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(9, 6) })
	elseif name == "玩家" then
		-- 人形：圆头 + 肩身
		part({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 1), Size = UDim2.fromOffset(6, 6) }, 3)
		part({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(11, 6) }, 3)
	elseif name == "在线玩家" then
		-- 双人：两个圆头小肩
		part({ Position = UDim2.fromOffset(1, 2), Size = UDim2.fromOffset(5, 5) }, 3)
		part({ Position = UDim2.fromOffset(0, 9), Size = UDim2.fromOffset(7, 4) }, 2)
		part({ Position = UDim2.fromOffset(10, 2), Size = UDim2.fromOffset(5, 5) }, 3)
		part({ Position = UDim2.fromOffset(9, 9), Size = UDim2.fromOffset(7, 4) }, 2)
	elseif name == "外观" then
		-- 画笔：斜杆 + 笔头
		part({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(3, 10), Rotation = 45 })
		part({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.72, 0.72), Size = UDim2.fromOffset(5, 5), Rotation = 45 })
	elseif name == "设置" then
		-- 双滑杆：两条轨道各带一个旋钮
		part({ Position = UDim2.fromOffset(2, 4), Size = UDim2.fromOffset(12, 2) })
		part({ Position = UDim2.fromOffset(8, 2), Size = UDim2.fromOffset(4, 6) }, 2)
		part({ Position = UDim2.fromOffset(2, 10), Size = UDim2.fromOffset(12, 2) })
		part({ Position = UDim2.fromOffset(4, 8), Size = UDim2.fromOffset(4, 6) }, 2)
	elseif name == "测试" then
		-- 烧杯：细颈 + 杯身
		part({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 1), Size = UDim2.fromOffset(2, 5) })
		part({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(10, 7) }, 3)
	end
	iconParts[btn] = parts
end
-- 侧栏页签与顶部页签的创建逻辑抽出来：首次创建和丢失重建共用同一套代码
local function attachSidebarBtn(e)
	local btn = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = CONF.cardHover,
		BackgroundTransparency = 1,
		Text = e.name, TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = e.order or #Win.pageOrder,
	}, sideBar)
	corner(btn, 8)
	pad(btn, 34, 0, 6, 0)
	drawIcon(btn, e.name)
	btn:SetAttribute("ATFullName", e.name)
	btn.MouseEnter:Connect(function()
		if not marker or btn.TextColor3 ~= CONF.txtMain then
			tween(btn, CONF.tFast, CONF.easeOut, CONF.dirOut, {
				TextColor3 = Color3.fromRGB(230, 230, 230), BackgroundTransparency = 0.45,
			})
			setIconColor(btn, Color3.fromRGB(230, 230, 230))
		end
	end)
	btn.MouseLeave:Connect(function()
		local isSel = false
		for _, e2 in ipairs(Win.pageOrder) do
			if e2.btn == btn and e2.page.Visible then isSel = true end
		end
		if not isSel then
			tween(btn, CONF.tNorm, CONF.easeOut, CONF.dirOut, {
				TextColor3 = CONF.txtDim, BackgroundTransparency = 1,
			})
			setIconColor(btn, CONF.txtDim)
		end
	end)
	pageButtons[btn] = e.page
	btn.MouseButton1Click:Connect(function() Win.showPage(e.page) end)
	e.btn = btn
	return btn
end

function Win.addPage(name, order)
	local page = new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = CONF.txtMain, ScrollBarImageTransparency = 0.72,
		BorderSizePixel = 0, Visible = false,
	}, pageHost)
	pad(page, 14, 12, 14, 12)
	layout(page, 8)
	local e = { page = page, name = name, order = order }
	table.insert(Win.pageOrder, e)
	attachSidebarBtn(e)
	return page
end

function Win.showPage(target)
	local prev = currentPage
	currentPage = target
	-- 方向：新页签在右边就从右滑入，在左边就从左滑入
	local dir = 1
	if prev and prev ~= target then
		local po, to
		for _, e in ipairs(Win.pageOrder) do
			if e.page == prev then po = e end
			if e.page == target then to = e end
		end
		if po and to and to.btn.LayoutOrder < po.btn.LayoutOrder then dir = -1 end
	end
	for _, e in ipairs(Win.pageOrder) do
		e.page.Visible = (e.page == target)
		e.btn.TextColor3 = (e.page == target) and CONF.txtMain or CONF.txtDim
		-- 页签选中染主题蓝，未选中回归透明底（侧栏整体一个底色，不再一块一块）
		tween(e.btn, CONF.tFast, CONF.easeOut, CONF.dirOut, {
			BackgroundTransparency = (e.page == target) and 0.05 or 1,
			BackgroundColor3 = (e.page == target) and CONF.accent or CONF.cardHover,
		})
		-- 图标同步：选中染主题蓝，未选回归灰
		setIconColor(e.btn, (e.page == target) and CONF.accent or CONF.txtDim)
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
	-- 瀑布渐显 + 方向滑入（更快更跟手）
	-- 原始状态记在属性里 + 代数计数：只有最新一次切页的延迟动画生效，
	-- 快速连点、切页中途收起都不会再把内容卡在透明态（整页消失的根源）
	pageGen = pageGen + 1
	local gen = pageGen
	local i = 0
	for _, child in ipairs(target:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextButton") then
			i = i + 1
			if child:GetAttribute("ATOrigT") == nil then
				child:SetAttribute("ATOrigT", child.BackgroundTransparency)
				child:SetAttribute("ATOrigX", child.Position.X.Scale)
				child:SetAttribute("ATOrigXo", child.Position.X.Offset)
				child:SetAttribute("ATOrigY", child.Position.Y.Scale)
				child:SetAttribute("ATOrigYo", child.Position.Y.Offset)
			end
			local orig = child:GetAttribute("ATOrigT")
			local origPos = UDim2.new(child:GetAttribute("ATOrigX"), child:GetAttribute("ATOrigXo"), child:GetAttribute("ATOrigY"), child:GetAttribute("ATOrigYo"))
			child.BackgroundTransparency = 1
			child.Position = UDim2.new(origPos.X.Scale, origPos.X.Offset + 12 * dir, origPos.Y.Scale, origPos.Y.Offset)
			-- 错峰封顶 0.25s：长页面后半段不再干等
			task.delay(math.min(i * 0.025, 0.25), function()
				-- 过期的动画直接跳过，由最新一次切页负责恢复
				if gen ~= pageGen or not child.Parent then return end
				pcall(function()
					tween(child, 0.2, CONF.easeOut, CONF.dirOut, { BackgroundTransparency = orig, Position = origPos })
				end)
			end)
		end
	end
	-- 兜底：0.4s 后把还没恢复的元素强制拉回原状，页面永不空白
	task.delay(0.4, function()
		if gen ~= pageGen then return end
		for _, child in ipairs(target:GetChildren()) do
			if child:IsA("Frame") or child:IsA("TextButton") then
				local orig = child:GetAttribute("ATOrigT")
				if orig and child.BackgroundTransparency ~= orig then
					pcall(function() child.BackgroundTransparency = orig end)
				end
			end
		end
	end)
end

function Win.attachMarker()
	marker = new("Frame", {
		Size = UDim2.new(0, 3, 0, 34), Position = UDim2.fromOffset(0, 0),
		BackgroundColor3 = CONF.txtMain, BackgroundTransparency = 0.5, BorderSizePixel = 0,
	}, sideBar)
	corner(marker, 2)
end

-- 页签自愈：页签被游戏脚本清掉或加载竞态弄丢时，整套重建回来
function Win.rebuildTabs()
	pcall(function()
		for _, e in ipairs(Win.pageOrder) do
			if e.btn then pcall(function() e.btn:Destroy() end) end
			e.btn = nil
		end
		pageButtons = {}
		if marker then pcall(function() marker:Destroy() end) marker = nil end
		for _, e in ipairs(Win.pageOrder) do
			attachSidebarBtn(e)
		end
		-- 重新套用精简名称
		if Prefs.data.sidecompact == true then Win.applySideCompact(true) end
		if sideBar and sideBar.Visible then Win.attachMarker() end
		if currentPage then Win.showPage(currentPage) end
	end)
end

function Win.finishSidebar()
	Win.attachMarker()
	if Win.pageOrder[1] then
		Win.showPage(Win.pageOrder[1].page)
	end
end

-- 页签体检：每 2 秒数一遍，少了就自动重建，页签再也不会一去不回
local lastHealNotify = 0
task.spawn(function()
	while rootGui and rootGui.Parent do
		task.wait(2)
		if not minimized then
			pcall(function()
				local total = #Win.pageOrder
				if total == 0 then return end
				local n = 0
				for _, e in ipairs(Win.pageOrder) do
					if e.btn and e.btn.Parent == sideBar then n = n + 1 end
				end
				if n < total then
					warn("[AT Hub] 页签丢失，自动重建")
					Win.rebuildTabs()
					-- 自愈不再只写控制台：弹一条限流通知，方便确认它在你的设备上真的生效
					if os.clock() - lastHealNotify > 30 then
						lastHealNotify = os.clock()
						Notify.show("AT Hub", "页签丢失已自动修复，若反复出现请截图给我")
					end
				end
			end)
		end
	end
end)

----------------------------------------------------------------
-- 模式切换 · 侧边栏精简 / 顶部标签栏（提升到全局层，重建页签也能复用）
----------------------------------------------------------------
-- 侧边栏精简：页签缩成两个字，省出内容空间
function Win.shortName(s)
	local okOff, e1 = pcall(utf8.offset, s, 2)
	if okOff and e1 then return s:sub(1, e1 - 1) end
	return s:sub(1, 6)
end

function Win.applySideCompact(on)
	pcall(function()
		sideW = on and 56 or 150
		if sideBar and pageHost then
			sideBar.Size = UDim2.new(0, sideW, 1, 0)
			pageHost.Position = UDim2.new(0, sideW, 0, 0)
			pageHost.Size = UDim2.new(1, -sideW, 1, 0)
		end
		for _, e in ipairs(Win.pageOrder) do
			if e.btn then
				local full = e.btn:GetAttribute("ATFullName") or e.name or e.btn.Text
				e.btn.Text = on and Win.shortName(full) or full
			end
		end
		if currentPage then Win.showPage(currentPage) end
	end)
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
		Text = "AT HUB  " .. AT_VERSION, TextColor3 = CONF.txtMain, Font = CONF.fontBold,
		TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left,
	}, verCard)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 26),
		Size = UDim2.new(0, 300, 0, 18), Text = "自研版 · 全新代码",
		TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, verCard)
	local checkBtn = makeButton(verCard, "检查更新", function()
		Notify.show("AT Hub", "正在检查更新…")
		task.spawn(function()
			-- 加时间戳穿透缓存：执行器缓存旧文件时也能拿到真正的云端版本
			local ok, remote = pcall(function()
				return game:HttpGet("https://raw.githubusercontent.com/roblox564/-at-script/main/AT_Lib.lua?nocache=" .. tostring(os.time()))
			end)
			-- 检查失败和「真是最新」必须分开说，不再糊弄
			if not ok or type(remote) ~= "string" or #remote < 100 then
				Notify.show("AT Hub", "检查失败：网络没通，稍后再试")
				return
			end
			-- 读云端文件里的版本号唯一出处，不抓正文里别的版本字样
			local remoteVer = remote:match('AT_VERSION = "(v1%.[0-9]+)"')
			if not remoteVer then
				Notify.show("AT Hub", "检查失败：读不到云端版本号")
			elseif remoteVer ~= AT_VERSION then
				Notify.show("AT Hub", "发现新版本 " .. remoteVer .. "，重新加载脚本即可更新")
			else
				Notify.show("AT Hub", "已是最新版本 " .. AT_VERSION)
			end
			-- 脉冲一圈：结束恢复原尺寸，不再点一次矮一截
			for _ = 1, 2 do
				tween(checkBtn, 0.2, CONF.easeOut, CONF.dirOut, { Size = UDim2.fromOffset(102, 41) })
				task.wait(0.2)
				tween(checkBtn, 0.2, CONF.easeBack, CONF.dirOut, { Size = UDim2.fromOffset(96, 38) })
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
		TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 13,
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
	Win.homeCards = { statRow = statRow }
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
			TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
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

	-- 每秒刷新：FPS/延迟用真实数据，不再用随机数装样子（帧率走全局共享计数）
	task.spawn(function()
		local hist = { {}, {}, {} }
		while rootGui and rootGui.Parent do
			local vals = {}
			vals[1] = fpsFrames
			fpsFrames = 0
			local okPing, ping = pcall(function() return Players.LocalPlayer:GetNetworkPing() end)
			vals[2] = okPing and math.max(1, math.floor(ping * 1000)) or 0
			vals[3] = #Players:GetPlayers()
			for i = 1, 3 do
				local s = stats[i]
				if s and s.val.Parent then
					-- 数字变化时轻弹一下，滚动感
					if s.val.Text ~= tostring(vals[i]) then
						s.val.Text = tostring(vals[i])
						s.val.Position = UDim2.fromOffset(0, 19)
						tween(s.val, 0.25, CONF.easeBack, CONF.dirOut, { Position = UDim2.fromOffset(0, 16) })
					end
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
	if Win.homeCards then Win.homeCards.infoCard = infoCard end
	corner(infoCard, 12)
	hairline(infoCard)
	pad(infoCard, 16, 10, 16, 10)
	local jobId = game.JobId ~= "" and game.JobId or "本地"
	new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, -110, 0, 20),
		Text = "服务器 ID: " .. jobId, TextColor3 = CONF.txtMain, Font = CONF.font,
		TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}, infoCard)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 24),
		Size = UDim2.new(1, -110, 0, 20),
		Text = "地图 ID: " .. tostring(game.PlaceId), TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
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
		tween(p, math.random(15, 30) / 10, CONF.easeOut, CONF.dirOut, { BackgroundTransparency = 1 })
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
		tween(p, dur, CONF.easeOut, CONF.dirOut, {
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
	tween(p, dur, CONF.easeOut, CONF.dirOut, {
		Position = UDim2.new(math.clamp(p.Position.X.Scale + drift / 1000, 0, 1), 0, 1.05, 0),
	})
	task.delay(dur, function() p:Destroy() end)
end

task.spawn(function()
	while rootGui and rootGui.Parent do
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
-- Widget II · 下拉 / 输入框 / 取色器（组件库补齐，手机直接操作）
----------------------------------------------------------------
-- 下拉选择：点开浮层选一项，选完自动收起
local function makeDropdown(parent, options, current, onPick)
	local btn = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(124, 30), BackgroundColor3 = CONF.panel,
		Text = "", AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 5,
	}, parent)
	corner(btn, 8)
	hairline(btn, 0.85)
	local label = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -32, 1, 0), Text = tostring(current),
		TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncated = true, ZIndex = 6,
	}, btn)
	new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1,
		Text = "▾", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 14, ZIndex = 6,
	}, btn)
	local popup, backdrop = nil, nil
	local function closePopup()
		if popup then pcall(function() popup:Destroy() end) popup = nil end
		if backdrop then pcall(function() backdrop:Destroy() end) backdrop = nil end
	end
	btn.MouseButton1Click:Connect(function()
		if popup then closePopup() return end
		-- 半透明遮罩：点别处直接收起
		backdrop = new("TextButton", {
			Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 0.35,
			BackgroundColor3 = Color3.new(0, 0, 0), Text = "", BorderSizePixel = 0, ZIndex = 55,
		}, rootGui)
		backdrop.MouseButton1Click:Connect(closePopup)
		popup = new("Frame", {
			Position = UDim2.fromOffset(btn.AbsolutePosition.X, btn.AbsolutePosition.Y + btn.AbsoluteSize.Y + 4),
			Size = UDim2.fromOffset(btn.AbsoluteSize.X, 0), AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = CONF.bgDark, BackgroundTransparency = 0.05,
			BorderSizePixel = 0, ZIndex = 60,
		}, rootGui)
		corner(popup, 10)
		hairline(popup, 0.8)
		layout(popup, 2)
		for _, opt in ipairs(options) do
			local ob = new("TextButton", {
				Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1,
				Text = "", AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 61,
			}, popup)
			new("TextLabel", {
				BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(1, -40, 1, 0), Text = tostring(opt),
				TextColor3 = (opt == current) and CONF.accent or CONF.txtMain,
				Font = (opt == current) and CONF.fontBold or CONF.font, TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 62,
			}, ob)
			if opt == current then
				new("TextLabel", {
					AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
					Size = UDim2.fromOffset(16, 16), BackgroundTransparency = 1,
					Text = "✓", TextColor3 = CONF.accent, Font = CONF.fontBold, TextSize = 14, ZIndex = 62,
				}, ob)
			end
			ob.MouseButton1Click:Connect(function()
				label.Text = tostring(opt)
				closePopup()
				if onPick then pcall(onPick, opt) end
			end)
		end
	end)
	return btn, label
end

-- 文本输入：行内输入框，手机键盘直接打字，失焦或回车提交
local function makeInput(parent, placeholder, initial, onSubmit, width)
	local box = new("TextBox", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(width or 150, 30), BackgroundColor3 = CONF.panel,
		Text = initial or "", PlaceholderText = placeholder or "输入…",
		PlaceholderColor3 = CONF.txtFaint, TextColor3 = CONF.txtMain,
		Font = CONF.font, TextSize = 13, ClearTextOnFocus = false,
		BorderSizePixel = 0, ZIndex = 5,
	}, parent)
	corner(box, 8)
	hairline(box, 0.85)
	pad(box, 8, 0, 8, 0)
	box.FocusLost:Connect(function(enter)
		if onSubmit then pcall(onSubmit, box.Text, enter) end
	end)
	return box
end

-- 取色器：一排预设色板，点选即用（不用手输 RGB）
local function makeColorPicker(parent, current, onPick)
	local colors = {
		{ "绿", { 60, 255, 120 } }, { "红", { 255, 80, 80 } }, { "蓝", { 80, 160, 255 } },
		{ "紫", { 180, 120, 255 } }, { "橙", { 255, 160, 60 } }, { "黄", { 255, 230, 80 } },
		{ "青", { 80, 220, 200 } }, { "白", { 255, 255, 255 } },
	}
	local host = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.new(0, 168, 1, 0), BackgroundTransparency = 1, ZIndex = 5,
	}, parent)
	layout(host, 4, Enum.FillDirection.Horizontal)
	for _, c in ipairs(colors) do
		local isSel = current and c[2][1] == current[1] and c[2][2] == current[2] and c[2][3] == current[3]
		local sw = new("TextButton", {
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
			Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Color3.fromRGB(c[2][1], c[2][2], c[2][3]),
			Text = "", BorderSizePixel = 0, ZIndex = 6,
		}, host)
		corner(sw, 9)
		local st = new("UIStroke", {
			Color = Color3.new(1, 1, 1), Thickness = isSel and 2.2 or 1,
			Transparency = isSel and 0 or 0.85,
		}, sw)
		sw.MouseButton1Click:Connect(function()
			st.Thickness = 2.2
			st.Transparency = 0
			for _, other in ipairs(host:GetChildren()) do
				if other:IsA("TextButton") and other ~= sw then
					local ost = other:FindFirstChildOfClass("UIStroke")
					if ost then ost.Thickness = 1 ost.Transparency = 0.85 end
				end
			end
			if onPick then pcall(onPick, c[2]) end
		end)
	end
	return host
end

----------------------------------------------------------------
-- QuickMenu · 快捷切换面板（不开界面也能一键开关常用功能）
----------------------------------------------------------------
local QUICK_DEFS = {
	{ id = "fly",   name = "飞行" },
	{ id = "nv",    name = "夜视" },
	{ id = "invis", name = "隐身" },
	{ id = "nc",    name = "穿墙" },
	{ id = "inf",   name = "无限跳" },
	{ id = "xr",    name = "X 光" },
	{ id = "ff",    name = "防摔落" },
	{ id = "grav",  name = "无重力" },
	{ id = "torch", name = "手电筒" },
	{ id = "esp",   name = "ESP" },
	{ id = "afk",   name = "防挂机" },
}
local QUICK_KEYS = { "F", "G", "H", "J", "K", "L", "T", "Y" }
local quickMenuHost = nil

local function quickBinds()
	if type(Prefs.data.quickbinds) ~= "table" then
		Prefs.data.quickbinds = { { id = "fly", key = "F" }, { id = "nv", key = "G" } }
	end
	return Prefs.data.quickbinds
end

local function quickName(id)
	for _, d in ipairs(QUICK_DEFS) do
		if d.id == id then return d.name end
	end
	return id
end

local function quickToggleById(id)
	local reg = QuickReg[id]
	if reg then pcall(reg.toggle) end
end

local function closeQuickMenu()
	QuickReg.onChange = nil
	if quickMenuHost then pcall(function() quickMenuHost:Destroy() end) quickMenuHost = nil end
end

local function buildQuickMenu()
	closeQuickMenu()
	if Prefs.data.quickpanel == false then return end
	local binds = quickBinds()
	local host = new("Frame", {
		Position = UDim2.new(0, 16, 0, 130), Size = UDim2.new(0, 208, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = CONF.bgDark,
		BackgroundTransparency = 0.12, BorderSizePixel = 0, ZIndex = 40,
	}, rootGui)
	corner(host, 12)
	hairline(host, 0.8)
	quickMenuHost = host
	-- 标题行：名字 + 计数
	local title = new("Frame", {
		Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, ZIndex = 41,
	}, host)
	pad(title, 12, 0, 12, 0)
	new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, -50, 1, 0), Text = "快捷切换",
		TextColor3 = CONF.txtMain, Font = CONF.fontBold, TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 42,
	}, title)
	new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(40, 20), BackgroundTransparency = 1, Text = #binds .. "/8",
		TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 42,
	}, title)
	-- 绑定行：点行即切换，点 × 解绑；行首状态灯亮灭跟功能走
	local stateDots = {}
	local function refreshDots()
		for id, dot in pairs(stateDots) do
			local reg = QuickReg[id]
			local on = reg and reg.get() or false
			dot.BackgroundColor3 = on and CONF.accent or Color3.fromRGB(70, 76, 100)
		end
	end
	QuickReg.onChange = function() refreshDots() end
	for bi, b in ipairs(binds) do
		local row = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = CONF.card,
			BackgroundTransparency = 0.35, Text = "", AutoButtonColor = false,
			BorderSizePixel = 0, ZIndex = 41,
		}, host)
		corner(row, 8)
		pad(row, 10, 0, 10, 0)
		-- 状态灯：亮=功能开着
		local dot = new("Frame", {
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
			Size = UDim2.fromOffset(8, 8), BackgroundColor3 = Color3.fromRGB(70, 76, 100),
			BorderSizePixel = 0, ZIndex = 42,
		}, row)
		corner(dot, 4)
		stateDots[b.id] = dot
		new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 0),
			Size = UDim2.new(1, -90, 1, 0), Text = quickName(b.id),
			TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncated = true, ZIndex = 42,
		}, row)
		-- 按键徽章：电脑上按这个键也能切
		local badge = new("Frame", {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -24, 0.5, 0),
			Size = UDim2.fromOffset(26, 20), BackgroundColor3 = CONF.panel,
			BorderSizePixel = 0, ZIndex = 42,
		}, row)
		corner(badge, 6)
		new("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Text = b.key,
			TextColor3 = CONF.txtMain, Font = CONF.fontBold, TextSize = 12, ZIndex = 43,
		}, badge)
		-- 解绑
		local del = new("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
			Size = UDim2.fromOffset(18, 18), BackgroundTransparency = 1,
			Text = "×", TextColor3 = CONF.txtFaint, Font = CONF.fontBold, TextSize = 15, ZIndex = 42,
		}, row)
		del.MouseButton1Click:Connect(function()
			table.remove(binds, bi)
			prefsSave()
			buildQuickMenu()
		end)
		row.MouseButton1Click:Connect(function()
			quickToggleById(b.id)
		end)
	end
	refreshDots()
	-- 添加行：依次把没绑的功能加进来，自动分配下一个按键
	local addRow = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1,
		Text = "＋ 添加功能", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 12,
		AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 41,
	}, host)
	addRow.MouseButton1Click:Connect(function()
		local binds2 = quickBinds()
		if #binds2 >= 8 then
			Notify.show("快捷切换", "最多绑 8 个，先删一个再加")
			return
		end
		local used, usedKey = {}, {}
		for _, b in ipairs(binds2) do
			used[b.id] = true
			usedKey[b.key] = true
		end
		local nextDef, nextKey = nil, nil
		for _, d in ipairs(QUICK_DEFS) do
			if not used[d.id] then nextDef = d break end
		end
		for _, k in ipairs(QUICK_KEYS) do
			if not usedKey[k] then nextKey = k break end
		end
		if not nextDef then
			Notify.show("快捷切换", "功能全绑上了")
			return
		end
		table.insert(binds2, { id = nextDef.id, key = nextKey or "F" })
		prefsSave()
		buildQuickMenu()
		Notify.show("快捷切换", "已添加「" .. nextDef.name .. "」")
	end)
end

----------------------------------------------------------------
-- Pages · 设置
----------------------------------------------------------------
local function PagesSettings()
	local page = Win.addPage("设置", 5)

	-- 分段标签条
	local seg = new("Frame", {
		Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = CONF.panel,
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
	local segBtns = {}
	for i, nm in ipairs(segNames) do
		local b = new("TextButton", {
			Size = UDim2.new(1/4, 0, 1, 0), BackgroundTransparency = 1,
			Text = nm, TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 14,
			LayoutOrder = i,
		}, segHost)
		segBtns[i] = b
		b.MouseButton1Click:Connect(function()
			tween(segMark, 0.28, CONF.easeOut, CONF.dirOut, {
				Position = UDim2.new((i - 1) / 4, 0, 0, 0),
			})
			for j = 1, 4 do
				if segBodies[j] then segBodies[j].Visible = (j == i) end
			end
			-- 选中页签加粗，其余常规
			for j = 1, 4 do
				if segBtns[j] then segBtns[j].Font = (j == i) and CONF.fontBold or CONF.font end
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
	local bTrack = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.new(0, 120, 0, 6), BackgroundColor3 = CONF.track, BorderSizePixel = 0, ZIndex = 3 }, brightRow)
	corner(bTrack, 3)
	local bFill = new("Frame", { Size = UDim2.new(0.5, 0, 1, 0), BackgroundColor3 = CONF.txtMain, BorderSizePixel = 0, ZIndex = 3 }, bTrack)
	corner(bFill, 3)
	local bKnob = new("TextButton", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = CONF.txtMain, Text = "", BorderSizePixel = 0, ZIndex = 4 }, bTrack)
	corner(bKnob, 8)
	-- 亮度记忆：松手存档，重进自动还原（重置偏好时一并清掉）
	local brightRel = 0.5
	local function applyBright(rel)
		brightRel = rel
		if Win.grad then
			-- 刻度与默认配色对齐：滑块正中就是默认的深紫夜色（44/40/78 → 26/24/46）
			local dr = math.floor(12 + rel * 64)
			local dg = math.floor(8 + rel * 64)
			local db = math.floor(14 + rel * 128)
			local mr = math.floor(2 + rel * 64)
			local mg = math.floor(0 + rel * 62)
			local mb = math.floor(0 + rel * 120)
			local lr = math.floor(0 + rel * 52)
			local lg = math.floor(0 + rel * 48)
			local lb = math.floor(0 + rel * 92)
			Win.grad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(dr, dg, db)),
				ColorSequenceKeypoint.new(0.55, Color3.fromRGB(mr, mg, mb)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(lr, lg, lb)),
			})
		end
	end
	bindSliderDrag(bKnob, bTrack, bFill, applyBright, function()
		Prefs.data.bright = brightRel
		prefsSave()
	end)
	-- 重进还原上次亮度
	if type(Prefs.data.bright) == "number" then
		local r = math.clamp(Prefs.data.bright, 0, 1)
		bFill.Size = UDim2.new(r, 0, 1, 0)
		bKnob.Position = UDim2.new(r, 0, 0.5, 0)
		applyBright(r)
	end

	-- 窗口大小滑块
	local sizeRow = makeRow(segBodies[1], 5, "窗口大小", "拖动调整窗口尺寸")
	local sTrack = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.new(0, 120, 0, 6), BackgroundColor3 = CONF.track, BorderSizePixel = 0, ZIndex = 3 }, sizeRow)
	corner(sTrack, 3)
	local sFill2 = new("Frame", { Size = UDim2.new(0.5, 0, 1, 0), BackgroundColor3 = CONF.txtMain, BorderSizePixel = 0, ZIndex = 3 }, sTrack)
	corner(sFill2, 3)
	local sKnob = new("TextButton", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = CONF.txtMain, Text = "", BorderSizePixel = 0, ZIndex = 4 }, sTrack)
	corner(sKnob, 8)
	-- 窗口大小记忆：松手存档，重进按当前窗口比例还原
	local sizeRel = 0.5
	local function applySize(rel)
		sizeRel = rel
		local w = math.floor(360 + rel * 280)
		-- 高宽比跟随当前窗口，不再写死旧尺寸的比例
		local ratio = (Win.lastSize and Win.lastSize.Height.Offset / math.max(Win.lastSize.Width.Offset, 1)) or 0.6
		local h = math.floor(w * ratio)
		if not minimized then
			canvas.Size = UDim2.fromOffset(w, h)
			Win.lastSize = canvas.Size
		end
	end
	bindSliderDrag(sKnob, sTrack, sFill2, applySize, function()
		Prefs.data.winsize = sizeRel
		prefsSave()
	end)
	if type(Prefs.data.winsize) == "number" then
		local r = math.clamp(Prefs.data.winsize, 0, 1)
		sFill2.Size = UDim2.new(r, 0, 1, 0)
		sKnob.Position = UDim2.new(r, 0, 0.5, 0)
		applySize(r)
	end

	-- 通知位置：顶部 / 底部
	local notifRow = makeRow(segBodies[1], 7, "通知在底部", "切换通知弹出的位置")
	makeSwitch(notifRow, false, function(on)
		pcall(function()
			if Notify.holder then
				if on then
					Notify.holder.AnchorPoint = Vector2.new(1, 1)
					Notify.holder.Position = UDim2.new(1, -16, 1, -16)
				else
					Notify.holder.AnchorPoint = Vector2.new(1, 0)
					Notify.holder.Position = UDim2.new(1, -16, 0, 16)
				end
			end
		end)
		Notify.show("设置", on and "通知已移到底部" or "通知已移回顶部")
	end)
	pinRight(notifRow)

	-- 通知精简：更矮更透明，不挡游戏画面
	local nminiRow = makeRow(segBodies[1], 9, "通知精简", "开=通知变小变透明")
	makeSwitch(nminiRow, Prefs.data.notifmini == true, function(on)
		Prefs.data.notifmini = on
		prefsSave()
		Notify.show("设置", on and "通知已切到精简模式" or "通知已恢复正常大小")
	end)
	pinRight(nminiRow)

	-- 主页精简：隐藏状态卡和信息卡
	local homeRow = makeRow(segBodies[1], 10, "主页精简", "开=隐藏状态卡和信息卡")
	makeSwitch(homeRow, Prefs.data.homeclean == true, function(on)
		Prefs.data.homeclean = on
		prefsSave()
		pcall(function()
			if Win.homeCards then
				if Win.homeCards.statRow then Win.homeCards.statRow.Visible = not on end
				if Win.homeCards.infoCard then Win.homeCards.infoCard.Visible = not on end
			end
		end)
		Notify.show("设置", on and "主页已精简" or "主页已恢复完整")
	end)
	pinRight(homeRow)
	if Prefs.data.homeclean == true and Win.homeCards then
		pcall(function()
			if Win.homeCards.statRow then Win.homeCards.statRow.Visible = false end
			if Win.homeCards.infoCard then Win.homeCards.infoCard.Visible = false end
		end)
	end

	-- 侧边栏精简：页签缩成两个字
	local compactRow = makeRow(segBodies[1], 11, "侧边栏精简", "开=页签缩成两个字")
	makeSwitch(compactRow, Prefs.data.sidecompact == true, function(on)
		Prefs.data.sidecompact = on
		prefsSave()
		Win.applySideCompact(on)
		Notify.show("设置", on and "侧边栏已精简" or "侧边栏已恢复完整")
	end)
	pinRight(compactRow)
	if Prefs.data.sidecompact == true then Win.applySideCompact(true) end

	-- 快捷面板：不开界面也能一键开关常用功能
	local qmRow = makeRow(segBodies[1], 14, "快捷面板", "屏幕角落一键开关飞行夜视等")
	makeSwitch(qmRow, Prefs.data.quickpanel ~= false, function(on)
		Prefs.data.quickpanel = on
		prefsSave()
		if on then buildQuickMenu() else closeQuickMenu() end
		Notify.show("设置", on and "快捷面板已开启" or "快捷面板已关闭")
	end)
	pinRight(qmRow)

	-- 配置方案：把当前功能开关组合存个名字，一键换回来（同名覆盖）
	local function profileList()
		if type(Prefs.data.profiles) ~= "table" then Prefs.data.profiles = {} end
		return Prefs.data.profiles
	end
	local function profileNames()
		local names = {}
		for _, p in ipairs(profileList()) do table.insert(names, p.name) end
		return names
	end
	local function profileStates()
		local states = {}
		for id, reg in pairs(QuickReg) do
			if type(reg) == "table" and reg.get then states[id] = reg.get() end
		end
		return states
	end
	local function applyProfile(p)
		local n = 0
		for id, want in pairs(p.states or {}) do
			local reg = QuickReg[id]
			if reg and reg.get and reg.get() ~= want then
				reg.toggle()
				n = n + 1
			end
		end
		Notify.show("配置方案", "已套用「" .. p.name .. "」" .. (n > 0 and ("，切了 " .. n .. " 项") or "，和当前一致"))
	end
	local saveRow = makeRow(segBodies[1], 15, "保存为方案", "给当前功能组合起个名字存下来")
	makeInput(saveRow, "方案名，如：战斗", "", function(text)
		text = string.gsub(text or "", "^%s+", "")
		text = string.gsub(text, "%s+$", "")
		if text == "" then
			Notify.show("配置方案", "先输个名字再保存")
			return
		end
		local states = profileStates()
		for _, p in ipairs(profileList()) do
			if p.name == text then
				p.states = states
				prefsSave()
				rebuildProfileDropdowns()
				Notify.show("配置方案", "「" .. text .. "」已更新")
				return
			end
		end
		table.insert(profileList(), { name = text, states = states })
		prefsSave()
		rebuildProfileDropdowns()
		Notify.show("配置方案", "已保存「" .. text .. "」")
	end, 130)
	-- 切换方案：下拉选一个，功能开关照着变
	local applyRow = makeRow(segBodies[1], 16, "切换方案", "选一个方案一键套用")
	local delRow = makeRow(segBodies[1], 17, "删除方案", "选一个方案点删除")
	local applyDd, delDd = nil, nil
	function rebuildProfileDropdowns()
		if applyDd then pcall(function() applyDd:Destroy() end) applyDd = nil end
		if delDd then pcall(function() delDd:Destroy() end) delDd = nil end
		local names = profileNames()
		if #names == 0 then
			applyDd = new("TextLabel", {
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
				Size = UDim2.fromOffset(124, 30), BackgroundTransparency = 1, Text = "还没有方案",
				TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6,
			}, applyRow)
			delDd = new("TextLabel", {
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
				Size = UDim2.fromOffset(124, 30), BackgroundTransparency = 1, Text = "还没有方案",
				TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6,
			}, delRow)
			return
		end
		applyDd = makeDropdown(applyRow, names, names[1], function(pick)
			for _, p in ipairs(profileList()) do
				if p.name == pick then applyProfile(p) break end
			end
		end)
		delDd = makeDropdown(delRow, names, names[1], function() end)
		makeButton(delRow, "删除", function()
			local pick = delDd and delDd:FindFirstChildOfClass("TextLabel")
			local name = nil
			-- 取下拉当前显示的文字
			if pick then name = pick.Text end
			for i, p in ipairs(profileList()) do
				if p.name == name then
					table.remove(profileList(), i)
					prefsSave()
					rebuildProfileDropdowns()
					Notify.show("配置方案", "已删除「" .. name .. "」")
					return
				end
			end
			Notify.show("配置方案", "先选一个要删的方案")
		end, 56)
		pinRight(delRow)
	end
	rebuildProfileDropdowns()

	-- 窗口透明度滑块
	local alphaRow = makeRow(segBodies[1], 12, "窗口透明度", "拖动调整窗口透不透")
	local aTrack = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.new(0, 120, 0, 6), BackgroundColor3 = CONF.track, BorderSizePixel = 0, ZIndex = 3 }, alphaRow)
	corner(aTrack, 3)
	local aFill = new("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = CONF.txtMain, BorderSizePixel = 0, ZIndex = 3 }, aTrack)
	corner(aFill, 3)
	local aKnob = new("TextButton", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = CONF.txtMain, Text = "", BorderSizePixel = 0, ZIndex = 4 }, aTrack)
	corner(aKnob, 8)
	-- 透明度记忆：松手存档，重进还原
	local alphaRel = 0
	bindSliderDrag(aKnob, aTrack, aFill, function(rel)
		alphaRel = rel
		canvas.BackgroundTransparency = rel * 0.6
	end, function()
		Prefs.data.alpha = alphaRel
		prefsSave()
	end)
	if type(Prefs.data.alpha) == "number" then
		local r = math.clamp(Prefs.data.alpha, 0, 1)
		aFill.Size = UDim2.new(r, 0, 1, 0)
		aKnob.Position = UDim2.new(r, 0, 0.5, 0)
		canvas.BackgroundTransparency = r * 0.6
	end

	-- 重置偏好：清空记忆的设置，外观一并回到默认
	local resetRow = makeRow(segBodies[1], 13, "恢复默认", "清空记忆并还原外观")
	makeButton(resetRow, "重置", function()
		Prefs.data = {}
		prefsSave()
		pcall(function()
			if Win.grad then
				Win.grad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(44, 40, 78)),
					ColorSequenceKeypoint.new(0.55, Color3.fromRGB(34, 31, 60)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(26, 24, 46)),
				})
			end
			if canvas then canvas.BackgroundTransparency = 0 end
			-- 亮度滑块回正中，和还原后的默认深紫一致
			bFill.Size = UDim2.new(0.5, 0, 1, 0)
			bKnob.Position = UDim2.new(0.5, 0, 0.5, 0)
			brightRel = 0.5
			-- 大小/透明度滑块一并回默认
			sizeRel = 0.5
			sFill2.Size = UDim2.new(0.5, 0, 1, 0)
			sKnob.Position = UDim2.new(0.5, 0, 0.5, 0)
			alphaRel = 0
			aFill.Size = UDim2.new(0, 0, 1, 0)
			aKnob.Position = UDim2.new(0, 0, 0.5, 0)
			Win.applySideCompact(false)
			if Win.homeCards then
				if Win.homeCards.statRow then Win.homeCards.statRow.Visible = true end
				if Win.homeCards.infoCard then Win.homeCards.infoCard.Visible = true end
			end
		end)
		Notify.show("设置", "已恢复默认外观，重新加载后全部还原")
	end, 56)
	pinRight(resetRow)

	-- 主题页：真彩主题已统一收进「外观」页，这里只留直达入口，不再放两套主题打架
	local themeRow = makeRow(segBodies[2], 1, "40 套真彩主题", "主题已统一收进「外观」页，点这里直达")
	makeButton(themeRow, "去换主题", function()
		for _, e in ipairs(Win.pageOrder) do
			if e.name == "外观" then
				Win.showPage(e.page)
				break
			end
		end
	end, 56)
	pinRight(themeRow)

	-- 特效页：效果卡片网格（带迷你预览，点击即选）
	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1,
		Text = "选择界面效果", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 0,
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
			BackgroundColor3 = CONF.bgDark, BorderSizePixel = 0,
		}, fxCard)
		corner(preview, 8)
		fxPreview(def, preview)
		new("TextLabel", {
			Position = UDim2.fromOffset(8, 66), Size = UDim2.new(1, -16, 0, 18),
			BackgroundTransparency = 1, Text = def.name,
			TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 13,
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

	-- 时间滑块：调整世界时间（白天/黑夜）
	local timeRow = makeRow(segBodies[3], 2, "世界时间", "拖动调整白天黑夜")
	local tTrack = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.new(0, 120, 0, 6), BackgroundColor3 = CONF.track, BorderSizePixel = 0, ZIndex = 3 }, timeRow)
	corner(tTrack, 3)
	local tFill = new("Frame", { Size = UDim2.new(0.5, 0, 1, 0), BackgroundColor3 = CONF.txtMain, BorderSizePixel = 0, ZIndex = 3 }, tTrack)
	corner(tFill, 3)
	local tKnob = new("TextButton", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = CONF.txtMain, Text = "", BorderSizePixel = 0, ZIndex = 4 }, tTrack)
	corner(tKnob, 8)
	bindSliderDrag(tKnob, tTrack, tFill, function(rel)
		pcall(function()
			game:GetService("Lighting").ClockTime = rel * 24
		end)
	end)

	-- 关于页
	makeRow(segBodies[4], 1, "AT Hub " .. AT_VERSION, "纯自制界面库 · 不基于任何第三方UI库")
	makeRow(segBodies[4], 2, "隐私承诺", "零数据回传：不收集、不上传任何使用数据")
	-- 版本历史：最近更新一览
	local hist = {
		"v1.00180 金属拉丝质感铺满窗口:光泽带渐变+18道拉丝细纹+卡片哑光面板",
		"v1.00179 侧栏手绘矢量图标(选中染蓝悬停提亮)+最小化键悬停手感",
		"v1.00178 关于页新增纯自制声明与零数据回传隐私承诺",
		"v1.00177 新增测试页：3D视口+视频测试+音频测试(音量倍速进度)",
		"v1.00176 固定左侧边栏+侧栏底色统一+页签选中态重做，删顶部页签模式",
		"v1.00175 配置方案保存切换删除+快捷面板状态灯",
		"v1.00174 快捷切换面板+下拉/输入框/取色器组件+ESP自选颜色+列表按名字过滤",
		"v1.00173 设置页主题入口统一进外观页+删过时灰阶色板+关于页瘦身+颜色统一走色板",
		"v1.00172 视觉系统重做：墨蓝夜色一套色系管到底+碎星夜空+卡片页签开关滑块全部统一",
		"v1.00171 窗口大小/透明度记忆——松手存档重进还原",
		"v1.00170 背景亮度记忆——松手存档重进还原",
		"v1.00169 窗口加大不再挤+设置滑块手机跟手+40套主题真彩色+按钮紫调统一",
		"v1.00168 深紫夜色主题+窗口月亮夜景，修好渐变乘法发黑的根源",
		"v1.00167 关窗自动还原移速/跳跃，不再卡在调高的数值",
		"v1.00166 通知卡底色对齐冷炭蓝调，补齐重做遗漏",
	}
	for hi, htext in ipairs(hist) do
		makeRow(segBodies[4], hi + 2, htext, "")
	end
	-- 更早的更新合并成一段话，不再一条一行把关于页撑得老长
	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, TextWrapped = true,
		Text = "更早版本（v1.00075 起）：飞行可上升、页签自愈、ESP全家桶、检查更新修复、通知倒计时、保存点3槽位、按距离排序等 40 余项更新，一路迭代至今。",
		TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = #hist + 3,
	}, segBodies[4])
	-- 分享：一键复制加载命令，方便发给朋友
	local shareRow = makeRow(segBodies[4], #hist + 4, "分享给朋友", "复制加载命令发给对方即可")
	makeButton(shareRow, "复制", function()
		local okClip, clip = pcall(function() return setclipboard end)
		if okClip and clip then
			pcall(clip, 'loadstring(game:HttpGet("https://raw.githubusercontent.com/roblox564/-at-script/main/AT_Lib.lua"))()')
			Notify.show("分享", "加载命令已复制，粘贴发给朋友就行")
		else
			Notify.show("分享", "当前环境不支持复制，手动输入加载命令即可")
		end
	end, 56)
	pinRight(shareRow)
end

----------------------------------------------------------------
-- Orb · 灵动岛（窗口收起后的顶部胶囊入口）
----------------------------------------------------------------
-- 灵动岛：窗口收起后顶部弹出胶囊，点击展开回主界面
function Win.makeIsland()
	island = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(120, 30), BackgroundColor3 = CONF.bgDark,
		Text = "", BorderSizePixel = 0, Visible = false, ZIndex = 50,
	}, rootGui)
	corner(island, 15)
	new("UIStroke", { Color = CONF.txtMain, Transparency = 0.7, Thickness = 1 }, island)
	-- 质感：纵向微渐变 + 悬停放大
	new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 190, 190)),
		Rotation = 90,
	}, island)
	local islandScale = new("UIScale", { Scale = 1 }, island)
	island.MouseEnter:Connect(function()
		tween(islandScale, 0.15, CONF.easeOut, CONF.dirOut, { Scale = 1.06 })
	end)
	island.MouseLeave:Connect(function()
		tween(islandScale, 0.2, CONF.easeOut, CONF.dirOut, { Scale = 1 })
	end)
	-- 左侧呼吸小圆点
	local dot = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 11, 0.5, 0),
		Size = UDim2.fromOffset(9, 9), BackgroundColor3 = Color3.fromRGB(120, 220, 140),
		BorderSizePixel = 0, ZIndex = 51,
	}, island)
	corner(dot, 5)
	task.spawn(function()
		while dot.Parent do
			tween(dot, 1.0, CONF.easeIn, Enum.EasingDirection.InOut, { BackgroundTransparency = 0.65 })
			task.wait(1.0)
			tween(dot, 1.0, CONF.easeOut, Enum.EasingDirection.InOut, { BackgroundTransparency = 0 })
			task.wait(1.0)
		end
	end)
	new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(84, 20), BackgroundTransparency = 1,
		Text = "AT HUB", TextColor3 = CONF.txtMain, Font = CONF.fontBold,
		TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 51,
	}, island)
	island.MouseButton1Click:Connect(function()
		Win.setMinimized(false)
	end)
end


----------------------------------------------------------------
-- Expansion II · 主题市场
----------------------------------------------------------------
-- 40 套主题：{名字, 暗点RGB, 中点RGB, 亮点RGB, 强调色RGB}——真彩色，不再是全灰
local function pack(n, d, m, l, a) return { name = n, dark = d, mid = m, light = l, accent = a } end
local function rgb3(c) return Color3.fromRGB(c[1], c[2], c[3]) end
local THEME_PACKS = {
	pack("夜紫",{44,40,78},{34,31,60},{26,24,46},{150,140,255}), pack("晨雾",{52,58,74},{66,74,94},{84,94,118},{200,215,255}), pack("曜石",{18,18,24},{28,28,38},{40,40,54},{255,255,255}), pack("墨玉",{16,34,28},{24,50,42},{34,70,58},{160,255,200}),
	pack("象牙",{120,118,110},{160,158,148},{205,203,195},{60,60,60}), pack("血月",{40,16,20},{64,24,30},{92,36,44},{255,80,80}), pack("深海",{10,24,44},{16,38,68},{24,56,98},{80,160,255}), pack("毒液",{18,36,20},{28,56,30},{40,80,44},{120,255,80}),
	pack("日落",{52,30,18},{84,48,26},{120,70,38},{255,160,60}), pack("赛博",{24,14,44},{38,22,70},{56,34,100},{200,80,255}), pack("沙漠",{70,54,34},{105,82,52},{145,114,74},{230,190,100}), pack("极地",{60,84,104},{88,120,146},{122,160,190},{140,220,255}),
	pack("熔岩",{40,18,14},{66,30,22},{96,46,34},{255,100,40}), pack("薄荷",{22,48,42},{34,72,62},{50,100,86},{100,230,180}), pack("玫瑰",{52,22,32},{80,34,48},{112,48,66},{255,120,160}), pack("鎏金",{48,38,18},{76,60,28},{108,86,42},{255,215,100}),
	pack("森林",{18,38,22},{28,58,34},{42,82,50},{100,220,120}), pack("紫晶",{34,20,52},{52,32,78},{74,46,108},{180,120,255}), pack("冰蓝",{20,36,52},{32,56,80},{46,78,110},{140,220,255}), pack("琥珀",{56,40,18},{88,62,28},{124,88,42},{255,190,80}),
	pack("钢青",{28,38,50},{44,58,76},{62,80,104},{150,180,220}), pack("樱粉",{56,34,44},{86,52,66},{120,74,92},{255,150,190}), pack("橄榄",{40,44,26},{62,68,40},{88,96,58},{180,210,100}), pack("靛蓝",{20,24,52},{32,38,80},{46,56,112},{100,120,255}),
	pack("珊瑚",{56,28,24},{86,44,38},{120,64,54},{255,130,120}), pack("松石",{16,44,48},{26,68,74},{38,96,104},{80,220,200}), pack("暗夜紫",{24,16,44},{38,26,70},{56,40,100},{160,100,255}), pack("青铜",{44,36,24},{68,56,38},{96,80,54},{200,170,110}),
	pack("月光",{30,34,52},{46,54,80},{66,78,112},{220,225,255}), pack("焰橙",{48,26,14},{76,42,22},{108,62,34},{255,140,50}), pack("青柠",{34,44,20},{54,68,32},{78,96,46},{180,255,80}), pack("蜜桃",{64,44,44},{96,66,64},{132,92,88},{255,170,180}),
	pack("海盐",{40,56,68},{62,84,100},{88,116,136},{190,230,255}), pack("抹茶",{36,46,34},{56,70,50},{80,98,70},{160,235,170}), pack("乌梅",{40,20,44},{62,32,68},{88,48,96},{210,140,255}), pack("焦糖",{56,38,24},{86,60,38},{120,86,56},{235,180,110}),
	pack("雾蓝",{30,42,58},{46,64,88},{66,90,122},{150,200,255}), pack("暖砂",{58,48,38},{88,74,58},{122,102,80},{240,205,150}), pack("紫藤",{44,32,58},{68,50,88},{96,72,122},{225,180,255}), pack("苔原",{30,42,38},{46,64,58},{66,90,82},{170,225,190})
}

local function applyThemePack(pack)
	if Win.grad then
		Win.grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rgb3(pack.dark)),
			ColorSequenceKeypoint.new(0.55, rgb3(pack.mid)),
			ColorSequenceKeypoint.new(1, rgb3(pack.light)),
		})
	end
	if pack.accent then
		CONF.accent = rgb3(pack.accent)
	end
end

local function PagesMarket()
	local page = Win.addPage("外观", 4)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Text = tostring(#THEME_PACKS) .. " 款主题 · 点击即换", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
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
			BackgroundColor3 = rgb3(pack.dark),
			Text = "", AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i,
		}, grid)
		corner(card, 10)
		hairline(card, 0.8)
		-- 悬停放大 + 描边提亮 + 底色变透（合并为一组事件，不再重复挂两遍）
		local cardStroke = card:FindFirstChildOfClass("UIStroke")
		local cardScale = new("UIScale", { Scale = 1 }, card)
		card.MouseEnter:Connect(function()
			tween(cardScale, 0.15, CONF.easeOut, CONF.dirOut, { Scale = 1.04 })
			tween(card, 0.12, CONF.easeOut, CONF.dirOut, { BackgroundTransparency = 0.15 })
			if cardStroke then tween(cardStroke, 0.15, CONF.easeOut, CONF.dirOut, { Transparency = 0.1 }) end
		end)
		card.MouseLeave:Connect(function()
			tween(cardScale, 0.2, CONF.easeOut, CONF.dirOut, { Scale = 1 })
			tween(card, 0.18, CONF.easeOut, CONF.dirOut, { BackgroundTransparency = 0 })
			if cardStroke then tween(cardStroke, 0.2, CONF.easeOut, CONF.dirOut, { Transparency = 0.8 }) end
		end)
		new("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, rgb3(pack.dark)),
				ColorSequenceKeypoint.new(1, rgb3(pack.light)),
			}),
			Rotation = 120,
		}, card)
		local barHost = new("Frame", {
			Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 10),
			BackgroundTransparency = 1, ZIndex = 3,
		}, card)
		layout(barHost, 3, Enum.FillDirection.Horizontal)
		local packCols = { pack.dark, pack.mid, pack.light, pack.accent }
		for ci, cc in ipairs(packCols) do
			local chip = new("Frame", {
				Size = UDim2.new(0.25, -3, 1, 0),
				BackgroundColor3 = rgb3(cc),
				BorderSizePixel = 0, LayoutOrder = ci, ZIndex = 3,
			}, barHost)
			corner(chip, 3)
		end
		new("TextLabel", {
			AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -6),
			Size = UDim2.new(1, -16, 0, 16), BackgroundTransparency = 1,
			Text = pack.name, TextColor3 = rgb3(pack.accent),
			Font = CONF.font, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
		}, card)
		card.MouseButton1Click:Connect(function()
			applyThemePack(pack)
			-- 记住选中的主题，下次加载自动套用
			Prefs.data.theme = i
			prefsSave()
			Notify.show("主题市场", "已切换到「" .. pack.name .. "」")
		end)
	end

	-- 随机主题：一键换装
	local rndBtn = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = CONF.card,
		Text = "随机主题", TextColor3 = CONF.txtMain, Font = CONF.fontBold,
		TextSize = 15, BorderSizePixel = 0, AutoButtonColor = false,
	}, page)
	corner(rndBtn, 10)
	hairline(rndBtn, 0.8)
	rndBtn.MouseButton1Click:Connect(function()
		local pick = math.random(1, #THEME_PACKS)
		applyThemePack(THEME_PACKS[pick])
		Prefs.data.theme = pick
		prefsSave()
		Notify.show("主题市场", "随机到「" .. THEME_PACKS[pick].name .. "」")
	end)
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
		TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, infoCard)
	local jumpLbl = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.new(0.5, 0, 0, 28),
		Size = UDim2.new(0.5, 0, 0, 18), Text = "跳跃 --",
		TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, infoCard)
	local statLbl = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(1, 0, 0, 16), Text = "帧率 -- · 延迟 --",
		TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, infoCard)
	local fpsCount = 0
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
				local okPing, ping = pcall(function() return plr:GetNetworkPing() end)
				local dt = workspace.DistributedGameTime or 0
				local mins = math.floor(dt / 60)
				local secs = math.floor(dt % 60)
				fpsCount = fpsFrames2
				fpsFrames2 = 0
				statLbl.Text = "帧率 " .. tostring(math.floor(fpsCount * 2)) .. " · 延迟 " .. (okPing and tostring(math.floor(ping * 1000)) .. "ms" or "--")
					.. " · 本局 " .. string.format("%d:%02d", mins, secs)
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
			Size = UDim2.new(0, 120, 0, 6), BackgroundColor3 = CONF.track,
			BorderSizePixel = 0, ZIndex = 3,
		}, row)
		corner(track, 3)
		local rel0 = (defaultV - minV) / (maxV - minV)
		local fill = new("Frame", {
			Size = UDim2.new(rel0, 0, 1, 0), BackgroundColor3 = CONF.txtMain,
			BorderSizePixel = 0, ZIndex = 3,
		}, track)
		corner(fill, 3)
		-- 填充条微渐变，亮部朝上
		new("UIGradient", {
			Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 200, 200)),
			Rotation = 90,
		}, fill)
		local knob = new("TextButton", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(rel0, 0, 0.5, 0),
			Size = UDim2.fromOffset(16, 16), BackgroundColor3 = CONF.txtMain,
			Text = "", BorderSizePixel = 0, ZIndex = 4,
		}, track)
		corner(knob, 8)
		hairline(knob, 0.7)
		local dragging = false
		local lastPos = nil
		knob.InputBegan:Connect(function(io)
			if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				-- 记住手指真实位置，不再依赖可能过期的 Mouse 坐标（手机上一点就归零的根源）
				lastPos = Vector2.new(io.Position.X, io.Position.Y)
			end
		end)
		keepConn(UserInput.InputChanged:Connect(function(io)
			if dragging and (io.UserInputType == Enum.UserInputType.MouseMovement or io.UserInputType == Enum.UserInputType.Touch) then
				lastPos = Vector2.new(io.Position.X, io.Position.Y)
			end
		end))
		keepConn(UserInput.InputEnded:Connect(function(io)
			if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end))
		keepConn(RunService.RenderStepped:Connect(function()
			-- 收起或关掉界面后立刻停手，不再跟着手指改数值
			if dragging and canvas and canvas.Visible and not minimized then
				local px = lastPos and lastPos.X or Mouse.X
				local rel = math.clamp((px - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
				fill.Size = UDim2.new(rel, 0, 1, 0)
				knob.Position = UDim2.new(rel, 0, 0.5, 0)
				local v = math.floor(minV + rel * (maxV - minV) + 0.5)
				if sub then sub.Text = tostring(v) end
				onApply(v)
			end
		end))
		return sub
	end

	-- 重生自动恢复：记住调过的速度/跳跃，角色重生后自动重新生效
	local reapplied = {}
	do
		if ENV.__AT_HUB_LIVE.reapplyConn then
			pcall(function() ENV.__AT_HUB_LIVE.reapplyConn:Disconnect() end)
		end
		ENV.__AT_HUB_LIVE.reapplyConn = LP.CharacterAdded:Connect(function(char)
			task.wait(0.3)
			pcall(function()
				local hum = char:FindFirstChildOfClass("Humanoid")
				if hum then
					if reapplied.speed then hum.WalkSpeed = reapplied.speed end
					if reapplied.jump then
						if hum.UseJumpPower == false then hum.UseJumpPower = true end
						hum.JumpPower = reapplied.jump
					end
				end
			end)
		end)
	end

	-- 每 0.5 秒循环生效：游戏把速度/跳跃改回去也马上补回来，调多少就是多少
	task.spawn(function()
		while rootGui and rootGui.Parent do
			task.wait(0.5)
			pcall(function()
				local hum = getHuman()
				if hum then
					if reapplied.speed and math.abs((hum.WalkSpeed or 16) - reapplied.speed) > 0.01 then
						hum.WalkSpeed = reapplied.speed
					end
					if reapplied.jump then
						if hum.UseJumpPower == false then hum.UseJumpPower = true end
						if math.abs((hum.JumpPower or 50) - reapplied.jump) > 0.01 then
							hum.JumpPower = reapplied.jump
						end
					end
				end
			end)
		end
	end)

	makeSlider(page, 2, "移动速度", 16, 500, 16, function(v)
		reapplied.speed = v
		pcall(function()
			local hum = getHuman()
			if hum then hum.WalkSpeed = v end
		end)
	end)

	makeSlider(page, 3, "跳跃力", 50, 500, 50, function(v)
		reapplied.jump = v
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

	-- 无限跳跃
	local infConn = nil
	local infRow = makeRow(page, 5, "无限跳跃", "空中可以再次起跳")
	makeSwitch(infRow, false, function(on)
		pcall(function()
			if on then
				infConn = UserInput.JumpRequest:Connect(function()
					local hum = getHuman()
					if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
				end)
			else
				if infConn then infConn:Disconnect() infConn = nil end
			end
		end)
		Notify.show("玩家", "无限跳跃" .. (on and " 已开启" or " 已关闭"))
	end, "inf")
	pinRight(infRow)

	-- 穿墙模式
	local ncConn = nil
	local ncRow = makeRow(page, 6, "穿墙模式", "关闭角色碰撞，直接穿过墙体")
	makeSwitch(ncRow, false, function(on)
		pcall(function()
			if on then
				ncConn = RunService.Stepped:Connect(function()
					local plr = Players.LocalPlayer
					local char = plr and plr.Character
					if char then
						for _, p in ipairs(char:GetChildren()) do
							if p:IsA("BasePart") then p.CanCollide = false end
						end
					end
				end)
			else
				if ncConn then ncConn:Disconnect() ncConn = nil end
			end
		end)
		Notify.show("玩家", "穿墙模式" .. (on and " 已开启" or " 已关闭"))
	end, "nc")
	pinRight(ncRow)

	-- 飞行模式
	local flyConn, flyJumpConn, flyParts = nil, nil, nil
	local flyUp = false
	local flyRow = makeRow(page, 7, "飞行模式", "悬空飞行 · 按住跳跃键往上飞")
	makeSwitch(flyRow, false, function(on)
		pcall(function()
			local char = Players.LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if on then
				if hrp then
					local bg = Instance.new("BodyGyro")
					bg.P = 9e4
					bg.MaxTorque = Vector3.new(9e5, 9e5, 9e5)
					bg.CFrame = hrp.CFrame
					bg.Parent = hrp
					local bv = Instance.new("BodyVelocity")
					bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
					bv.Velocity = Vector3.zero
					bv.Parent = hrp
					flyParts = { bg = bg, bv = bv }
					-- 按住跳跃键（手机跳跃钮 / 空格）持续上升
					flyJumpConn = UserInput.JumpRequest:Connect(function()
						flyUp = true
					end)
					flyConn = RunService.RenderStepped:Connect(function()
						local hum2 = getHuman()
						if hum2 and flyParts and flyParts.bv.Parent then
							local v = hum2.MoveDirection * 60
							local y = flyUp and 45 or 0
							flyUp = false
							flyParts.bv.Velocity = Vector3.new(v.X, y, v.Z)
						end
					end)
				end
			else
				if flyConn then flyConn:Disconnect() flyConn = nil end
				if flyJumpConn then flyJumpConn:Disconnect() flyJumpConn = nil end
				if flyParts then
					if flyParts.bg then flyParts.bg:Destroy() end
					if flyParts.bv then flyParts.bv:Destroy() end
					flyParts = nil
				end
			end
		end)
		Notify.show("玩家", "飞行模式" .. (on and " 已开启" or " 已关闭"))
	end, "fly")
	pinRight(flyRow)

	-- 夜视
	local nvFx = nil
	local nvRow = makeRow(page, 8, "夜视", "黑暗中看得清，画面带夜视绿")
	makeSwitch(nvRow, false, function(on)
		pcall(function()
			if on then
				nvFx = Instance.new("ColorCorrectionEffect")
				nvFx.Name = "ATNightVision"
				nvFx.Brightness = 0.2
				nvFx.Contrast = 0.3
				nvFx.Saturation = -0.4
				nvFx.TintColor = Color3.fromRGB(160, 255, 160)
				nvFx.Parent = game:GetService("Lighting")
			else
				if nvFx then nvFx:Destroy() nvFx = nil end
			end
		end)
		Notify.show("玩家", "夜视" .. (on and " 已开启" or " 已关闭"))
	end, "nv")
	pinRight(nvRow)

	-- X 光
	local xrConn, xrConns, xrMarks = nil, {}, {}
	local xrRow = makeRow(page, 9, "X 光", "隔墙看见其他玩家轮廓")
	-- 防摔落：下落过快时缓冲，防止摔死
	local ffConn = nil
	local ffRow = makeRow(page, 15, "防摔落", "高处掉落自动缓冲，不怕摔死")
	makeSwitch(ffRow, false, function(on)
		pcall(function()
			if on then
				ffConn = RunService.Heartbeat:Connect(function()
					local hum = getHuman()
					local root = hum and hum.RootPart
					if root and root.AssemblyLinearVelocity.Y < -120 then
						root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, -60, root.AssemblyLinearVelocity.Z)
					end
				end)
			else
				if ffConn then ffConn:Disconnect() ffConn = nil end
			end
		end)
		Notify.show("玩家", "防摔落" .. (on and " 已开启" or " 已关闭"))
	end, "ff")
	pinRight(ffRow)
	-- 无重力：全服重力置零，关闭恢复默认
	local gravOn = false
	local gravRow = makeRow(page, 16, "无重力", "全局重力归零，关闭恢复默认")
	makeSwitch(gravRow, false, function(on)
		gravOn = on
		pcall(function()
			game:GetService("Workspace").Gravity = on and 0 or 196.2
		end)
		Notify.show("玩家", on and "无重力已开启" or "重力已恢复")
	end, "grav")
	pinRight(gravRow)
	-- 隐身模式：本地把自己角色变透明（只有自己看不见自己）
	local invisOn = false
	local invisRow = makeRow(page, 17, "隐身模式", "本地隐藏自己的角色模型")
	makeSwitch(invisRow, false, function(on)
		invisOn = on
		pcall(function()
			local char = Players.LocalPlayer.Character
			if char then
				for _, p in ipairs(char:GetDescendants()) do
					if p:IsA("BasePart") or p:IsA("Decal") then
						p.LocalTransparencyModifier = on and 1 or 0
					end
				end
			end
		end)
		Notify.show("玩家", on and "隐身已开启（仅本地）" or "隐身已关闭")
	end, "invis")
	pinRight(invisRow)
	-- 手电筒：角色头顶挂光源，黑图探索不抓瞎
	local torchLight = nil
	local torchRow = makeRow(page, 18, "手电筒", "角色自带光源，黑暗地图好用")
	makeSwitch(torchRow, false, function(on)
		pcall(function()
			local char = Players.LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if on then
				if hrp and not torchLight then
					torchLight = Instance.new("PointLight")
					torchLight.Brightness = 2
					torchLight.Range = 24
					torchLight.Color = Color3.fromRGB(255, 240, 200)
					torchLight.Parent = hrp
				end
			else
				if torchLight then torchLight:Destroy() torchLight = nil end
			end
		end)
		Notify.show("玩家", on and "手电筒已开启" or "手电筒已关闭")
	end, "torch")
	pinRight(torchRow)
	local function xrClear()
		for _, h in pairs(xrMarks) do
			pcall(function() h:Destroy() end)
		end
		xrMarks = {}
	end
	local function xrMark(char)
		if char and not xrMarks[char] then
			local h = Instance.new("Highlight")
			h.FillTransparency = 1
			h.OutlineColor = Color3.fromRGB(255, 60, 60)
			h.OutlineTransparency = 0
			h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			h.Parent = char
			xrMarks[char] = h
		end
	end
	makeSwitch(xrRow, false, function(on)
		pcall(function()
			if on then
				for _, plr in ipairs(Players:GetPlayers()) do
					if plr ~= LP then
						xrMark(plr.Character)
						table.insert(xrConns, plr.CharacterAdded:Connect(function(char)
							xrMark(char)
						end))
					end
				end
				xrConn = Players.PlayerAdded:Connect(function(plr)
					xrMark(plr.Character)
					table.insert(xrConns, plr.CharacterAdded:Connect(function(char)
						xrMark(char)
					end))
				end)
			else
				if xrConn then xrConn:Disconnect() xrConn = nil end
				for _, c in ipairs(xrConns) do c:Disconnect() end
				xrConns = {}
				xrClear()
			end
		end)
		Notify.show("玩家", "X 光" .. (on and " 已开启" or " 已关闭"))
	end, "xr")
	pinRight(xrRow)

	-- 关界面统一收尾：开着的功能恢复原状，不留飞行部件、光源、特效和后台循环
	table.insert(Win.onClose, function()
		if infConn then pcall(function() infConn:Disconnect() end) infConn = nil end
		if ncConn then pcall(function() ncConn:Disconnect() end) ncConn = nil end
		if flyConn then pcall(function() flyConn:Disconnect() end) flyConn = nil end
		if flyJumpConn then pcall(function() flyJumpConn:Disconnect() end) flyJumpConn = nil end
		if flyParts then
			if flyParts.bg then pcall(function() flyParts.bg:Destroy() end) end
			if flyParts.bv then pcall(function() flyParts.bv:Destroy() end) end
			flyParts = nil
		end
		if ffConn then pcall(function() ffConn:Disconnect() end) ffConn = nil end
		if nvFx then pcall(function() nvFx:Destroy() end) nvFx = nil end
		if torchLight then pcall(function() torchLight:Destroy() end) torchLight = nil end
		if xrConn then pcall(function() xrConn:Disconnect() end) xrConn = nil end
		for _, c in ipairs(xrConns) do pcall(function() c:Disconnect() end) end
		xrConns = {}
		xrClear()
		if gravOn then
			gravOn = false
			pcall(function() game:GetService("Workspace").Gravity = 196.2 end)
		end
		-- 移速/跳跃同样还原：关窗后不再卡在调高的数值上（重开界面滑块与实际值一致）
		if reapplied.speed or reapplied.jump then
			reapplied.speed, reapplied.jump = nil, nil
			pcall(function()
				local hum = getHuman()
				if hum then
					hum.WalkSpeed = 16
					if hum.UseJumpPower == false then hum.UseJumpPower = true end
					hum.JumpPower = 50
				end
			end)
		end
		if invisOn then
			invisOn = false
			pcall(function()
				local char = Players.LocalPlayer.Character
				if char then
					for _, p in ipairs(char:GetDescendants()) do
						if p:IsA("BasePart") or p:IsA("Decal") then p.LocalTransparencyModifier = 0 end
					end
				end
			end)
		end
	end)

	-- ===== ESP 全家桶：玩家 ESP（含名字/距离细项）、NPC 透视、可互动物品 =====
	local espOn, espNameOn, espDistOn = false, false, false
	local npcOn, itemOn = false, false
	local espMarks, espLabels = {}, {}
	local npcMarks, itemMarks = {}, {}
	-- ESP 颜色：可自选，重进记住上次的颜色
	local espColor = { 60, 255, 120 }
	if type(Prefs.data.espcolor) == "table" and #Prefs.data.espcolor == 3 then
		espColor = Prefs.data.espcolor
	end
	local function espApplyColor()
		for _, h in pairs(espMarks) do
			pcall(function()
				h.FillColor = Color3.fromRGB(espColor[1], espColor[2], espColor[3])
				h.OutlineColor = Color3.fromRGB(
					math.floor(espColor[1] * 0.6 + 255 * 0.4),
					math.floor(espColor[2] * 0.6 + 255 * 0.4),
					math.floor(espColor[3] * 0.6 + 255 * 0.4))
			end)
		end
		for _, g in pairs(espLabels) do
			pcall(function()
				local t = g:FindFirstChild("ATLabel")
				if t then t.TextColor3 = Color3.fromRGB(espColor[1], espColor[2], espColor[3]) end
			end)
		end
	end

	local function espClear()
		for _, h in pairs(espMarks) do pcall(function() h:Destroy() end) end
		espMarks = {}
		for _, g in pairs(espLabels) do pcall(function() g:Destroy() end) end
		espLabels = {}
	end
	local function espMark(plr)
		if plr == LP then return end
		local cur = espMarks[plr]
		if cur and cur.Parent then return end
		local char = plr.Character
		if not char then espMarks[plr] = nil return end
		local h = Instance.new("Highlight")
		h.FillTransparency = 0.6
		h.FillColor = Color3.fromRGB(espColor[1], espColor[2], espColor[3])
		h.OutlineColor = Color3.fromRGB(
			math.floor(espColor[1] * 0.6 + 255 * 0.4),
			math.floor(espColor[2] * 0.6 + 255 * 0.4),
			math.floor(espColor[3] * 0.6 + 255 * 0.4))
		h.OutlineTransparency = 0.1
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		h.Parent = char
		espMarks[plr] = h
	end
	local function espLabel(plr)
		local char = plr.Character
		local head = char and char:FindFirstChild("Head")
		local g = espLabels[plr]
		if not (espNameOn or espDistOn) or not head then
			if g then pcall(function() g:Destroy() end) espLabels[plr] = nil end
			return
		end
		if not g or g.Parent ~= head then
			if g then pcall(function() g:Destroy() end) end
			g = Instance.new("BillboardGui")
			g.Size = UDim2.new(0, 140, 0, 36)
			g.StudsOffset = Vector3.new(0, 2.8, 0)
			g.AlwaysOnTop = true
			g.MaxDistance = 800
			local t = Instance.new("TextLabel")
			t.Name = "ATLabel"
			t.Size = UDim2.new(1, 0, 1, 0)
			t.BackgroundTransparency = 1
			t.Font = Enum.Font.GothamBold
			t.TextSize = 13
			t.TextColor3 = Color3.fromRGB(espColor[1], espColor[2], espColor[3])
			t.TextStrokeTransparency = 0.4
			t.Parent = g
			g.Adornee = head
			g.Parent = head
			espLabels[plr] = g
		end
		local t = g:FindFirstChild("ATLabel")
		if t then
			local dist = ""
			if espDistOn then
				local myChar = LP.Character
				local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if myHRP and hrp then
					dist = "\n" .. tostring(math.floor((hrp.Position - myHRP.Position).Magnitude)) .. "m"
				end
			end
			t.Text = (espNameOn and plr.Name or "") .. dist
		end
	end

	local function npcClear()
		for _, h in pairs(npcMarks) do pcall(function() h:Destroy() end) end
		npcMarks = {}
	end
	local function npcScan()
		local alive = {}
		for _, mdl in ipairs(workspace:GetDescendants()) do
			if mdl:IsA("Model") and mdl:FindFirstChildOfClass("Humanoid") and not Players:GetPlayerFromCharacter(mdl) then
				alive[mdl] = true
				if not npcMarks[mdl] or not npcMarks[mdl].Parent then
					if npcMarks[mdl] then pcall(function() npcMarks[mdl]:Destroy() end) end
					local h = Instance.new("Highlight")
					h.FillTransparency = 0.65
					h.FillColor = Color3.fromRGB(255, 150, 50)
					h.OutlineColor = Color3.fromRGB(255, 190, 110)
					h.OutlineTransparency = 0.1
					h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					h.Parent = mdl
					npcMarks[mdl] = h
				end
			end
		end
		for m, h in pairs(npcMarks) do
			if not alive[m] then
				pcall(function() h:Destroy() end)
				npcMarks[m] = nil
			end
		end
	end

	local function itemClear()
		for _, h in pairs(itemMarks) do pcall(function() h:Destroy() end) end
		itemMarks = {}
	end
	local function itemScan()
		local alive = {}
		for _, d in ipairs(workspace:GetDescendants()) do
			local target = nil
			if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
				local p = d.Parent
				if p then
					target = p:FindFirstChildOfClass("Model") or p
				end
			end
			if target and (target:IsA("BasePart") or target:IsA("Model")) then
				alive[target] = true
				if not itemMarks[target] or not itemMarks[target].Parent then
					if itemMarks[target] then pcall(function() itemMarks[target]:Destroy() end) end
					local h = Instance.new("Highlight")
					h.FillTransparency = 0.78
					h.FillColor = Color3.fromRGB(255, 230, 80)
					h.OutlineColor = Color3.fromRGB(255, 240, 140)
					h.OutlineTransparency = 0.1
					h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					h.Parent = target
					itemMarks[target] = h
				end
			end
		end
		for t, h in pairs(itemMarks) do
			if not alive[t] then
				pcall(function() h:Destroy() end)
				itemMarks[t] = nil
			end
		end
	end

	-- 玩家 ESP 总开关
	local espRow = makeRow(page, 19, "玩家 ESP", "隔墙描边所有玩家，下面还能细调")
	makeSwitch(espRow, false, function(on)
		espOn = on
		if on then
			for _, plr in ipairs(Players:GetPlayers()) do
				espMark(plr)
			end
		else
			espClear()
		end
		Notify.show("玩家", "玩家 ESP" .. (on and " 已开启" or " 已关闭"))
	end, "esp")
	pinRight(espRow)

	-- ESP 颜色：取色器点选即换，正在显示的描边一起变色
	local espColorRow = makeRow(page, 22, "ESP 颜色", "点色块换描边和头顶标签颜色")
	makeColorPicker(espColorRow, espColor, function(c)
		espColor = c
		Prefs.data.espcolor = c
		prefsSave()
		espApplyColor()
	end)

	-- ESP 细项：头顶名字
	local espNameRow = makeRow(page, 20, "ESP 显示名字", "头顶显示玩家名字")
	makeSwitch(espNameRow, false, function(on)
		espNameOn = on
		Notify.show("玩家", "ESP 名字" .. (on and " 已开启" or " 已关闭"))
	end)
	pinRight(espNameRow)

	-- ESP 细项：头顶距离
	local espDistRow = makeRow(page, 21, "ESP 显示距离", "头顶显示与你相距多少米")
	makeSwitch(espDistRow, false, function(on)
		espDistOn = on
		Notify.show("玩家", "ESP 距离" .. (on and " 已开启" or " 已关闭"))
	end)
	pinRight(espDistRow)

	-- NPC 透视总开关
	local npcRow = makeRow(page, 22, "NPC 透视", "隔墙描边所有 NPC 和怪物")
	makeSwitch(npcRow, false, function(on)
		npcOn = on
		if on then npcScan() else npcClear() end
		Notify.show("玩家", "NPC 透视" .. (on and " 已开启" or " 已关闭"))
	end)
	pinRight(npcRow)

	-- 可互动物品总开关
	local itemRow = makeRow(page, 23, "可互动物品", "描边能按 E 或点击交互的东西")
	makeSwitch(itemRow, false, function(on)
		itemOn = on
		if on then itemScan() else itemClear() end
		Notify.show("玩家", "可互动物品" .. (on and " 已开启" or " 已关闭"))
	end)
	pinRight(itemRow)

	-- ESP 巡检：每秒刷新一次，重生/新玩家/新 NPC 都能跟上；界面关闭时清干净
	task.spawn(function()
		while rootGui and rootGui.Parent do
			task.wait(1)
			pcall(function()
				if espOn then
					local alive = {}
					for _, plr in ipairs(Players:GetPlayers()) do
						if plr ~= LP then
							alive[plr] = true
							espMark(plr)
							espLabel(plr)
						end
					end
					for plr in pairs(espMarks) do
						if not alive[plr] then
							pcall(function() espMarks[plr]:Destroy() end)
							espMarks[plr] = nil
						end
					end
				end
				if npcOn then npcScan() end
				if itemOn then itemScan() end
			end)
		end
		pcall(espClear)
		pcall(npcClear)
		pcall(itemClear)
	end)

	-- 保存点传送 · 3 槽位
	local savedSlots = { nil, nil, nil }
	local slotIdx = 1
	local tpRow = makeRow(page, 10, "保存点传送", "3 个槽位独立记录位置")
	local tpSave = makeButton(tpRow, "保存", function()
		pcall(function()
			local char = Players.LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp then savedSlots[slotIdx] = hrp.CFrame end
		end)
		Notify.show("玩家", savedSlots[slotIdx] and ("槽位" .. slotIdx .. " 已保存") or "保存失败")
	end, 50)
	tpSave.AnchorPoint = Vector2.new(1, 0.5)
	tpSave.Position = UDim2.new(1, -132, 0.5, 0)
	local tpSlot = makeButton(tpRow, "槽位1", function()
		slotIdx = slotIdx % 3 + 1
		tpSlot.Text = "槽位" .. slotIdx
	end, 50)
	tpSlot.AnchorPoint = Vector2.new(1, 0.5)
	tpSlot.Position = UDim2.new(1, -76, 0.5, 0)
	local tpBack = makeButton(tpRow, "传回", function()
		pcall(function()
			local char = Players.LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp and savedSlots[slotIdx] then
				hrp.CFrame = savedSlots[slotIdx] + Vector3.new(0, 3, 0)
				Notify.show("玩家", "已传回槽位" .. slotIdx)
			else
				Notify.show("玩家", "槽位" .. slotIdx .. " 还没有保存点，先点保存")
			end
		end)
	end, 50)
	tpBack.AnchorPoint = Vector2.new(1, 0.5)
	tpBack.Position = UDim2.new(1, -14, 0.5, 0)

	-- 防挂机
	local afkOn = false
	local afkRow = makeRow(page, 11, "防挂机", "防止因挂机被踢出服务器")
	makeSwitch(afkRow, false, function(on)
		afkOn = on
		if on then
			task.spawn(function()
				-- 界面关闭后循环退出，不再后台空转
				while afkOn and rootGui and rootGui.Parent do
					pcall(function()
						local vu = game:GetService("VirtualUser")
						vu:CaptureController()
						vu:ClickButton(Vector2.new(0, 0))
					end)
					task.wait(240)
				end
			end)
		end
		Notify.show("玩家", "防挂机" .. (on and " 已开启" or " 已关闭"))
	end, "afk")
	pinRight(afkRow)

	-- 视野 FOV 滑块
	local fovRow = makeRow(page, 12, "视野 FOV", "拖动调整镜头视野")
	local fTrack = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.new(0, 120, 0, 6), BackgroundColor3 = CONF.track, BorderSizePixel = 0, ZIndex = 3 }, fovRow)
	corner(fTrack, 3)
	local fFill = new("Frame", { Size = UDim2.new(0.4, 0, 1, 0), BackgroundColor3 = CONF.txtMain, BorderSizePixel = 0, ZIndex = 3 }, fTrack)
	corner(fFill, 3)
	local fKnob = new("TextButton", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.4, 0, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = CONF.txtMain, Text = "", BorderSizePixel = 0, ZIndex = 4 }, fTrack)
	corner(fKnob, 8)
	local fDrag = false
	local fLastPos = nil
	fKnob.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			fDrag = true
			fLastPos = Vector2.new(io.Position.X, io.Position.Y)
		end
	end)
	keepConn(UserInput.InputChanged:Connect(function(io)
		if fDrag and (io.UserInputType == Enum.UserInputType.MouseMovement or io.UserInputType == Enum.UserInputType.Touch) then
			fLastPos = Vector2.new(io.Position.X, io.Position.Y)
		end
	end))
	keepConn(UserInput.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			-- 松手时记住本次 FOV，下次加载自动恢复
			if fDrag then
				Prefs.data.fov = fFill.Size.Scale
				prefsSave()
			end
			fDrag = false
		end
	end))
	keepConn(RunService.RenderStepped:Connect(function()
		-- 收起或关掉界面后立刻停手，视角不再跟着手指忽大忽小
		if fDrag and canvas and canvas.Visible and not minimized then
			local px = fLastPos and fLastPos.X or Mouse.X
			local rel = math.clamp((px - fTrack.AbsolutePosition.X) / math.max(fTrack.AbsoluteSize.X, 1), 0, 1)
			fFill.Size = UDim2.new(rel, 0, 1, 0)
			fKnob.Position = UDim2.new(rel, 0, 0.5, 0)
			pcall(function()
				local cam = workspace.CurrentCamera
				if cam then cam.FieldOfView = 70 + rel * 50 end
			end)
		end
	end))
	-- 恢复上次保存的 FOV
	do
		local savedRel = tonumber(Prefs.data.fov)
		if savedRel then
			local rel = math.clamp(savedRel, 0, 1)
			fFill.Size = UDim2.new(rel, 0, 1, 0)
			fKnob.Position = UDim2.new(rel, 0, 0.5, 0)
			pcall(function()
				local cam = workspace.CurrentCamera
				if cam then cam.FieldOfView = 70 + rel * 50 end
			end)
		end
	end

	-- 回到出生点
	local spRow = makeRow(page, 13, "回到出生点", "传回地图出生位置")
	local spBtn = makeButton(spRow, "回去", function()
		pcall(function()
			local char = Players.LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local sp = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
			if hrp and sp then
				hrp.CFrame = sp.CFrame + Vector3.new(0, 5, 0)
				Notify.show("玩家", "已回到出生点")
			else
				Notify.show("玩家", "没找到出生点")
			end
		end)
	end, 56)
	pinRight(spRow)

	-- 重新加入服务器
	local rjRow = makeRow(page, 14, "重新加入", "退出并重进当前服务器")
	local rjBtn = makeButton(rjRow, "重进", function()
		Notify.show("玩家", "正在重新加入…")
		task.delay(0.6, function()
			pcall(function()
				game:GetService("TeleportService"):Teleport(game.PlaceId, LP)
			end)
		end)
	end, 56)
	pinRight(rjRow)
end

----------------------------------------------------------------
-- Pages · 玩家列表
----------------------------------------------------------------
local refreshList
local function PagesPlayers()
	local page = Win.addPage("在线玩家", 3)

	local rfRow = makeRow(page, 1, "玩家列表", "点玩家一行传送到他身边")
	-- 在线人数：随刷新实时更新
	local cntLbl = new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(0, 60, 1, 0),
		Text = "--", TextColor3 = CONF.txtDim, Font = CONF.font,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right,
	}, rfRow)
	local rfBtn = makeButton(rfRow, "刷新", function()
		if refreshList then refreshList() end
		Notify.show("玩家", "列表已刷新")
	end, 56)
	pinRight(rfRow)

	local listHost = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, LayoutOrder = 3,
	}, page)
	layout(listHost, 8)

	-- 名字过滤：输入名字只显示匹配的玩家（留空显示全部）
	local nameFilter = ""
	local filterRow = makeRow(page, 3, "按名字过滤", "输入名字回车，留空显示全部")
	makeInput(filterRow, "输入玩家名…", "", function(text)
		nameFilter = string.lower(text or "")
		if refreshList then refreshList() end
	end, 150)

	-- 排序方式：下拉选择（默认 / 最近优先）
	local sortOn = false
	local sortRow = makeRow(page, 2, "排序方式", "选最近优先时离你最近的排最前")
	makeDropdown(sortRow, { "默认", "最近优先" }, "默认", function(pick)
		sortOn = (pick == "最近优先")
		if refreshList then refreshList() end
		Notify.show("玩家列表", sortOn and "已按距离排序" or "已恢复默认排序")
	end)

	refreshList = function()
		for _, c in ipairs(listHost:GetChildren()) do
			if c:IsA("TextButton") then c:Destroy() end
		end
		pcall(function()
			local myChar = Players.LocalPlayer.Character
			local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")
			local entries = {}
			for _, plr in ipairs(Players:GetPlayers()) do
				-- 名字过滤：填了关键字就只留匹配的（不区分大小写）
				if nameFilter == "" or string.find(string.lower(plr.Name), nameFilter, 1, true) then
					local dist = "--"
					local distNum = math.huge
					if plr ~= LP and myHRP then
						local c2 = plr.Character
						local h = c2 and c2:FindFirstChild("HumanoidRootPart")
						if h then
							distNum = (h.Position - myHRP.Position).Magnitude
							dist = tostring(math.floor(distNum)) .. "m"
						end
					end
					table.insert(entries, { plr = plr, dist = dist, distNum = distNum })
				end
			end
			if sortOn then
				table.sort(entries, function(a, b) return a.distNum < b.distNum end)
			end
			local n = 0
			for ni, e in ipairs(entries) do
				n = ni
				local plr, dist = e.plr, e.dist
				local row = new("TextButton", {
					Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = CONF.card,
					Text = "", AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = ni,
				}, listHost)
				corner(row, 10)
				hairline(row, 0.9)
				hoverable(row, CONF.card, CONF.cardHover)
				new("TextLabel", {
					BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 0),
					Size = UDim2.new(0.6, 0, 1, 0), Text = plr.Name,
					TextColor3 = CONF.txtMain, Font = CONF.font, TextSize = 15,
					TextXAlignment = Enum.TextXAlignment.Left,
				}, row)
				new("TextLabel", {
					BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.new(0.3, 0, 1, 0),
					Text = (plr == LP) and "我" or dist,
					TextColor3 = CONF.txtFaint, Font = CONF.font, TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Right,
				}, row)
				if plr ~= LP then
					-- 观察：切换镜头跟拍该玩家，再点回到自己
					local watchBtn = new("TextButton", {
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -70, 0.5, 0), Size = UDim2.new(0, 40, 0, 26),
						BackgroundColor3 = Color3.fromRGB(42, 47, 70), BackgroundTransparency = 0.3,
						Text = "观察", TextColor3 = CONF.txtDim, Font = CONF.font, TextSize = 11,
						AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 3,
					}, row)
					corner(watchBtn, 8)
					watchBtn.MouseButton1Click:Connect(function()
						pcall(function()
							local cam = workspace.CurrentCamera
							local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
							local myHum = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
							if cam and hum then
								if cam.CameraSubject == hum then
									if myHum then cam.CameraSubject = myHum end
									Notify.show("观察", "已回到自己视角")
								else
									cam.CameraSubject = hum
									Notify.show("观察", "正在观察 " .. plr.Name)
								end
							end
						end)
					end)
					row.MouseButton1Click:Connect(function()
						pcall(function()
							local h = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
							local mc = Players.LocalPlayer.Character
							local mine = mc and mc:FindFirstChild("HumanoidRootPart")
							if h and mine then
								mine.CFrame = h.CFrame + Vector3.new(2, 2, 2)
								Notify.show("玩家", "已传送到 " .. plr.Name)
							end
						end)
					end)
				end
			end
			cntLbl.Text = "在线 " .. tostring(n)
		end)
	end
	refreshList()

	-- 页面可见时每 5 秒自动刷新列表（界面关闭后循环退出，不再空转）
	task.spawn(function()
		while rootGui and rootGui.Parent do
			task.wait(5)
			pcall(function()
				if page.Visible then refreshList() end
			end)
		end
	end)
end

----------------------------------------------------------------
-- 启动
----------------------------------------------------------------
local function safeBuild(tag, fn)
	local ok, err = pcall(fn)
	if not ok then
		pcall(function()
			Notify.show(tag .. " 出错", tostring(err))
		end)
		warn("[AT Hub] " .. tag .. " error: " .. tostring(err))
	end
	return ok
end

-- 兜底报错：任何启动错误都在屏幕上弹红卡，不再无声空白
local function fatalReport(err)
	warn("[AT Hub] 启动出错: " .. tostring(err))
	-- 启动失败立刻解除加载锁，不用干等 20 秒就能重新加载
	pcall(function() ENV.__AT_HUB_LIVE = nil end)
	pcall(function()
		local pg = LP:FindFirstChildOfClass("PlayerGui")
		if not pg then return end
		local g = Instance.new("ScreenGui")
		g.Name = "ATHubError"
		g.ResetOnSpawn = false
		g.Parent = pg
		local card = Instance.new("Frame")
		card.AnchorPoint = Vector2.new(0.5, 0.5)
		card.Position = UDim2.fromScale(0.5, 0.82)
		card.Size = UDim2.new(0, 380, 0, 64)
		card.BackgroundColor3 = Color3.fromRGB(60, 16, 16)
		card.BorderSizePixel = 0
		card.Parent = g
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 12)
		c.Parent = card
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, -16, 1, 0)
		t.Position = UDim2.fromOffset(8, 0)
		t.Text = "AT Hub 启动出错: " .. tostring(err)
		t.TextColor3 = Color3.fromRGB(255, 120, 120)
		t.Font = Enum.Font.Gotham
		t.TextSize = 13
		t.TextWrapped = true
		t.Parent = card
		task.delay(8, function() g:Destroy() end)
	end)
end

----------------------------------------------------------------
-- Pages · 测试（3D / 视频 / 音频）
----------------------------------------------------------------
local function PagesTest()
	local page = Win.addPage("测试", 6)

	-- 通用小滑块：轨道+填充+旋钮，拖动实时回调
	local function miniSlider(parent, y, h, onRel)
		local track = new("Frame", {
			Position = UDim2.new(0, 14, 0, y), Size = UDim2.new(1, -28, 0, h or 6),
			BackgroundColor3 = CONF.track, BackgroundTransparency = 0.2, BorderSizePixel = 0,
		}, parent)
		corner(track, 3)
		local fill = new("Frame", {
			Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = CONF.accent, BorderSizePixel = 0,
		}, track)
		corner(fill, 3)
		local knob = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
			Size = UDim2.fromOffset(14, 14), BackgroundColor3 = CONF.txtMain, BorderSizePixel = 0,
		}, track)
		corner(knob, 7)
		bindSliderDrag(knob, track, fill, onRel)
		return track, fill, knob
	end

	local function cardTitle(parent, text, h)
		local card = new("Frame", {
			Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = CONF.card, BorderSizePixel = 0,
		}, parent)
		corner(card, 12)
		hairline(card)
		new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 10),
			Size = UDim2.new(1, -28, 0, 18), Text = text, TextColor3 = CONF.txtMain,
			Font = CONF.fontBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
		}, card)
		return card
	end

	-- ===== 3D 测试：视口里转一圈几何体，手指拖着转 =====
	local card3d = cardTitle(page, "3D 测试", 250)
	local vp = new("ViewportFrame", {
		Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 1, -84),
		BackgroundColor3 = CONF.panel, BackgroundTransparency = 0.15, BorderSizePixel = 0,
		Ambient = Color3.fromRGB(130, 136, 160), LightColor = Color3.fromRGB(255, 255, 255),
	}, card3d)
	corner(vp, 8)
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local cam = Instance.new("Camera")
	cam.Parent = vp
	vp.CurrentCamera = cam
	local ground = Instance.new("Part")
	ground.Size = Vector3.new(16, 0.4, 16); ground.Position = Vector3.new(0, -2.2, 0)
	ground.Color = Color3.fromRGB(24, 27, 42); ground.Anchored = true; ground.Parent = world
	local shapes = {}
	local specs = {
		{ Enum.PartType.Block, CONF.accent, Vector3.new(2, 2, 2), Vector3.new(-2.8, 0, 0) },
		{ Enum.PartType.Ball, Color3.fromRGB(255, 255, 255), Vector3.new(2.4, 2.4, 2.4), Vector3.new(0, 0, 0) },
		{ Enum.PartType.Cylinder, Color3.fromRGB(96, 106, 150), Vector3.new(2, 3.2, 2), Vector3.new(2.8, 0, 0) },
	}
	for _, s in ipairs(specs) do
		local p = Instance.new("Part")
		p.Shape = s[1]; p.Color = s[2]; p.Size = s[3]; p.Position = s[4]
		p.Anchored = true; p.Material = Enum.Material.SmoothPlastic
		p.Parent = world
		table.insert(shapes, p)
	end
	local spin3d = true
	local yaw3d = 0.6
	keepConn(RunService.RenderStepped:Connect(function(dt)
		if not vp.Visible then return end
		if spin3d then yaw3d = yaw3d + dt * 0.7 end
		local r = 11
		cam.CFrame = CFrame.new(Vector3.new(math.sin(yaw3d) * r, 4.2, math.cos(yaw3d) * r), Vector3.new(0, 0, 0))
		shapes[2].Position = Vector3.new(0, math.sin(os.clock() * 1.6) * 0.5, 0)
	end))
	-- 拖动视角：手指在视口上左右滑就是转镜头
	local dragYaw = nil
	vp.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			dragYaw = io.Position.X
		end
	end)
	keepConn(UserInput.InputChanged:Connect(function(io)
		if dragYaw and (io.UserInputType == Enum.UserInputType.MouseMovement or io.UserInputType == Enum.UserInputType.Touch) then
			yaw3d = yaw3d - (io.Position.X - dragYaw) * 0.01
			dragYaw = io.Position.X
		end
	end))
	keepConn(UserInput.InputEnded:Connect(function()
		dragYaw = nil
	end))
	local btn3d
	btn3d = makeButton(card3d, spin3d and "暂停旋转" or "开始旋转", function()
		spin3d = not spin3d
		btn3d.Text = spin3d and "暂停旋转" or "开始旋转"
	end, 110)
	btn3d.Position = UDim2.new(1, -124, 1, -46)

	-- ===== 视频测试：真 VideoFrame，资源被限制时兜底代码动画 =====
	local cardV = cardTitle(page, "视频测试", 250)
	local vf = new("VideoFrame", {
		Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 1, -84),
		BackgroundColor3 = CONF.panel, BorderSizePixel = 0, Looped = true,
		VideoId = "rbxassetid://9120386436",
	}, cardV)
	corner(vf, 8)
	local vFallback = new("TextLabel", {
		Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 1, -84),
		BackgroundColor3 = CONF.panel, BorderSizePixel = 0, Visible = false,
		Text = "视频资源被平台限制，加载不出来\n下面用代码动画顶上", TextColor3 = CONF.txtDim,
		Font = CONF.font, TextSize = 13, TextWrapped = true,
	}, cardV)
	corner(vFallback, 8)
	local vBar = new("Frame", {
		Position = UDim2.new(0, 0, 1, -6), Size = UDim2.new(0, 0, 0, 6),
		BackgroundColor3 = CONF.accent, BorderSizePixel = 0, Visible = false, ZIndex = 3,
	}, vFallback)
	local vPlaying = true
	task.spawn(function()
		task.wait(4)
		if vf.IsLoaded then
			vf:Play()
		else
			vf.Visible = false
			vFallback.Visible = true
			vBar.Visible = true
		end
	end)
	keepConn(RunService.RenderStepped:Connect(function()
		if vFallback.Visible and vPlaying then
			vBar.Size = UDim2.new((os.clock() % 3) / 3, 0, 0, 6)
		end
	end))
	local btnV
	btnV = makeButton(cardV, "暂停", function()
		vPlaying = not vPlaying
		if vf.Visible then
			if vPlaying then vf:Play() else vf:Pause() end
		end
		btnV.Text = vPlaying and "暂停" or "播放"
	end, 90)
	btnV.Position = UDim2.new(1, -104, 1, -46)

	-- ===== 音频测试：内置音效 + 音量/倍速/进度 =====
	local cardA = cardTitle(page, "音频测试", 250)
	local sounds = {
		{ "电子音", "rbxasset://sounds/electronicpingshort.wav" },
		{ "人声", "rbxasset://sounds/uuhhh.mp3" },
		{ "水花", "rbxasset://sounds/impact_water.mp3" },
	}
	local snd = Instance.new("Sound")
	snd.SoundId = sounds[1][2]
	snd.Volume = 0.6
	snd.Parent = game:GetService("SoundService")
	local aVol, aSpeed = 0.6, 1
	local aFillRef
	local aBar = new("Frame", {
		Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 0, 8),
		BackgroundColor3 = CONF.track, BackgroundTransparency = 0.2, BorderSizePixel = 0,
	}, cardA)
	corner(aBar, 4)
	local aFill = new("Frame", {
		Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = CONF.accent, BorderSizePixel = 0,
	}, aBar)
	corner(aFill, 4)
	aFillRef = aFill
	keepConn(RunService.RenderStepped:Connect(function()
		if snd.IsPlaying and snd.TimeLength > 0 then
			aFillRef.Size = UDim2.new(math.clamp(snd.TimePosition / snd.TimeLength, 0, 1), 0, 1, 0)
		end
	end))
	-- 音量
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 52),
		Size = UDim2.new(0, 60, 0, 16), Text = "音量", TextColor3 = CONF.txtDim,
		Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
	}, cardA)
	local volTrack, volFill, volKnob = miniSlider(cardA, 74, 6, function(rel)
		aVol = rel
		snd.Volume = rel
	end)
	volFill.Size = UDim2.new(aVol, 0, 1, 0)
	volKnob.Position = UDim2.new(aVol, 0, 0.5, 0)
	-- 倍速
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 96),
		Size = UDim2.new(0, 60, 0, 16), Text = "倍速", TextColor3 = CONF.txtDim,
		Font = CONF.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
	}, cardA)
	local spdTrack, spdFill, spdKnob = miniSlider(cardA, 118, 6, function(rel)
		aSpeed = 0.5 + rel * 1.5
		snd.PlaybackSpeed = aSpeed
	end)
	local spdInit = (aSpeed - 0.5) / 1.5
	spdFill.Size = UDim2.new(spdInit, 0, 1, 0)
	spdKnob.Position = UDim2.new(spdInit, 0, 0.5, 0)
	-- 音效选择 + 播放
	local sndRow = new("Frame", {
		Position = UDim2.new(0, 14, 1, -52), Size = UDim2.new(1, -28, 0, 40),
		BackgroundTransparency = 1,
	}, cardA)
	layout(sndRow, 8, Enum.FillDirection.Horizontal)
	for i, s in ipairs(sounds) do
		makeButton(sndRow, s[1], function()
			snd.SoundId = s[2]
			snd.PlaybackSpeed = aSpeed
			snd.Volume = aVol
			snd:Play()
		end, 86)
	end
	local btnA
	btnA = makeButton(cardA, "播放", function()
		if snd.IsPlaying then
			snd:Stop()
			btnA.Text = "播放"
			aFillRef.Size = UDim2.new(0, 0, 1, 0)
		else
			snd.PlaybackSpeed = aSpeed
			snd.Volume = aVol
			snd:Play()
			btnA.Text = "停止"
		end
	end, 90)
	btnA.Position = UDim2.new(1, -104, 1, -46)
end

-- 窗口先建、页面后挂：修复市场页在窗口前创建导致内容挂空的问题
local okBoot, errBoot = pcall(function()
	Win.build()
	safeBuild("主页", PagesHome)
	safeBuild("玩家页", PagesPlayer)
	safeBuild("玩家列表", PagesPlayers)
	safeBuild("设置页", PagesSettings)
	safeBuild("主题市场", PagesMarket)
	safeBuild("测试页", PagesTest)
	-- 套用上次保存的主题
	local savedTheme = tonumber(Prefs.data.theme)
	if savedTheme and THEME_PACKS[savedTheme] then
		pcall(function() applyThemePack(THEME_PACKS[savedTheme]) end)
	end
	Win.finishSidebar()
	-- 快捷面板：页面全建好、开关都登记完再挂出来
	pcall(buildQuickMenu)
end)
if not okBoot then fatalReport(errBoot) end

-- 快捷键：RightShift 一键开合界面；绑定的按键直接开关对应功能
pcall(function()
	UserInput.InputBegan:Connect(function(io, gp)
		if gp then return end
		if io.KeyCode == Enum.KeyCode.RightShift then
			Win.setMinimized(not minimized)
			return
		end
		-- 快捷键绑定：电脑上按绑定键，不开界面也能切
		local kn = io.KeyCode and io.KeyCode.Name
		if kn and kn ~= "Unknown" then
			for _, b in ipairs(quickBinds()) do
				if b.key == kn then
					quickToggleById(b.id)
					break
				end
			end
		end
	end)
end)

-- 透明度兜底：打开动画若被中断，1.2 秒后强制显示窗口内容
task.delay(1.2, function()
	pcall(function()
		if canvas and canvas.GroupTransparency > 0.05 then
			canvas.GroupTransparency = 0
		end
	end)
end)

pcall(function()
	-- 加载完成时报出页签数量：一眼核对脚本是不是新版、页签建没建出来
	Notify.show("AT Hub", AT_VERSION .. " 加载完成 · 页签 " .. tostring(#Win.pageOrder) .. " 个")
end)
