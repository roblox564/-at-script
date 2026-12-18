--[[
	AT 脚本 · 纯界面外壳 v14（液态玻璃版）
	=========================================================
	声明：这只是一个界面外壳。所有按钮、开关、滑块都只改变界面本身，
	不包含任何注入、脚本执行或游戏修改功能。仅用于界面设计练习与展示。

	v14 照液态玻璃示例重做：
	- 白玻璃面板 + 流动渐变描边（蓝-浅蓝-粉循环，永不停）
	- 顶部灵动岛：AT 名字 + FPS + 延迟实时显示
	- 点击音效、开合屏幕模糊
	- 界面只放 PlayerGui，不含任何执行器专用入口
	- v14 追加：雪花层（开界面飘雪，设置页可关）+ 灵动岛渐变文字
	- v14 追加：防延迟点击（容器不挡点击，按钮按下即触发）
	- v14 追加：特效页（关闭/代码雨/下雨/花瓣/星空/雪花/错误，卡片内实时预览，选中全屏生效）
	- v14 追加：弹簧手感动画（菜单指示条弹簧滑动、开关和通知带过冲、悬停轻微回弹）

	-- 改这里就能调样式：
	-- 1. C 颜色表：改整体配色
	-- 2. THEME_BLUE / THEME_MID / THEME_PINK：改流动渐变三色
	-- 3. DUR 各时长：改动画速度
	-- 4. ISLAND_W / ISLAND_H：改灵动岛大小
	=========================================================
]]

-- 等待游戏加载完成，避免刚进游戏时服务还没准备好
if not game:IsLoaded() then game.Loaded:Wait() end

-- ==================== 服务与常用变量 ====================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local LP = Players.LocalPlayer

-- 统一管理连接，退出时一起断开，防止内存泄漏
local connections = {}
local function connect(sig, fn)
	local c = sig:Connect(fn)
	table.insert(connections, c)
	return c
end

-- ==================== 颜色表 ====================
-- 想换配色基本只需要改这里
local C = {
	panel   = Color3.fromRGB(255, 255, 255),   -- 面板底色
	btn     = Color3.fromRGB(255, 255, 255),   -- 按钮底色
	text    = Color3.fromRGB(15, 15, 18),      -- 主文字颜色
	dim     = Color3.fromRGB(120, 120, 130),   -- 次要文字颜色
	dim2    = Color3.fromRGB(80, 80, 90),      -- 更暗的文字颜色
	divider = Color3.fromRGB(200, 200, 210),   -- 分割线颜色
}

-- 流动渐变用到的三种主题色
local THEME_BLUE = Color3.fromRGB(0, 140, 255)
local THEME_MID  = Color3.fromRGB(90, 200, 255)
local THEME_PINK = Color3.fromRGB(255, 90, 200)

-- 动画时长集中管理（秒）
local DUR = {
	fade     = 0.2,   -- 页签切换淡入
	knob     = 0.3,   -- 开关圆钮弹簧滑动
	notifyIn = 0.35,  -- 通知弹簧滑入
	notifyOut = 0.3,  -- 通知淡出
	blur     = 0.25,  -- 开合模糊过渡
	hover    = 0.12,  -- 悬停过渡
	spring   = 0.35,  -- 弹簧缓动（带过冲回弹）
	springFast = 0.25, -- 快速弹簧（悬停缩放）
}

-- 灵动岛尺寸
local ISLAND_W = 202
local ISLAND_H = 32

-- 根据时间生成一段循环渐变颜色
local function themeSeq(t)
	t = (t or 0) % 3
	local seg = math.floor(t)
	local k = t - seg
	k = k * k * (3 - 2 * k)

	local a, b, c
	if seg == 0 then
		a = THEME_BLUE:Lerp(THEME_MID, k)
		b = THEME_MID:Lerp(THEME_PINK, k)
		c = THEME_PINK:Lerp(THEME_BLUE, k)
	elseif seg == 1 then
		a = THEME_MID:Lerp(THEME_PINK, k)
		b = THEME_PINK:Lerp(THEME_BLUE, k)
		c = THEME_BLUE:Lerp(THEME_MID, k)
	else
		a = THEME_PINK:Lerp(THEME_BLUE, k)
		b = THEME_BLUE:Lerp(THEME_MID, k)
		c = THEME_MID:Lerp(THEME_PINK, k)
	end

	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, a),
		ColorSequenceKeypoint.new(0.5, b),
		ColorSequenceKeypoint.new(1, c),
	})
end

-- 所有正在流动的渐变都放这里，每帧统一更新
local activeGradients = {}
local labelGradients = {}
local themeClock = 0

-- 给一个对象加流动渐变描边
local function makeAnimatedStroke(parent, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness or 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = parent

	local grad = Instance.new("UIGradient")
	grad.Color = themeSeq(themeClock * 0.8)
	grad.Rotation = 0
	grad.Parent = stroke

	table.insert(activeGradients, grad)
	return stroke, grad
end

-- 给任意 GuiObject 加圆角的小工具
local function addCorner(obj, px)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px or 16)
	c.Parent = obj
	return c
end

-- 打开主界面时给屏幕加一点模糊，关闭时恢复
local BlurFX = Instance.new("BlurEffect")
BlurFX.Name = "AT_BlurFX"
BlurFX.Size = 0
BlurFX.Enabled = false
BlurFX.Parent = Lighting

-- ==================== 主构建（包保护，出错可见） ====================
local buildOk, buildErr = pcall(function()

	-- 清理旧界面
	local playerGui = LP:WaitForChild("PlayerGui")
	local oldGui = playerGui:FindFirstChild("AT_UI_Shell")
	if oldGui then oldGui:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "AT_UI_Shell"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 999
	gui.Parent = playerGui

	-- 根节点（透明容器）
	local Root = Instance.new("Frame")
	Root.Name = "Root"
	Root.Size = UDim2.fromScale(1, 1)
	Root.BackgroundTransparency = 1
	Root.BorderSizePixel = 0
	Root.Active = false
	Root.Parent = gui

	-- 背景层：浅灰白柔和竖向渐变
	local BG = Instance.new("Frame")
	BG.Name = "Background"
	BG.Size = UDim2.fromScale(1, 1)
	BG.BackgroundColor3 = Color3.fromRGB(240, 242, 248)
	BG.BorderSizePixel = 0
	BG.Active = false
	BG.Parent = Root
	local bgGrad = Instance.new("UIGradient")
	bgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(240, 242, 248)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(225, 230, 245)),
	})
	bgGrad.Rotation = 90
	bgGrad.Parent = BG

	-- ==================== 环境特效层 ====================
	-- 泛化的全屏特效层：特效页选中哪个，开界面就播哪个
	local fxLayer = Instance.new("CanvasGroup")
	fxLayer.Name = "FxLayer"
	fxLayer.Size = UDim2.fromScale(1, 1)
	fxLayer.BackgroundTransparency = 1
	fxLayer.BorderSizePixel = 0
	fxLayer.ZIndex = 200
	fxLayer.Visible = false
	fxLayer.GroupTransparency = 1
	fxLayer.Active = false
	fxLayer.Parent = Root

	-- 特效主题色
	local FX_COLORS = {
		["代码雨"] = Color3.fromRGB(60, 220, 120),
		["下雨"] = Color3.fromRGB(90, 170, 255),
		["花瓣"] = Color3.fromRGB(255, 120, 180),
		["星空"] = Color3.fromRGB(255, 210, 90),
		["雪花"] = Color3.fromRGB(240, 245, 255),
		["错误"] = Color3.fromRGB(255, 80, 90),
	}
	local FX_COUNTS = {
		["代码雨"] = 40, ["下雨"] = 50, ["花瓣"] = 30,
		["星空"] = 40, ["雪花"] = 45, ["错误"] = 12,
	}
	local RAIN_CHARS = {"0", "1", "A", "T", "#", "+"}

	local fxParticles = {}
	local miniParticles = {}
	local currentFx = "雪花"

	local function clearFxParticles()
		for _, p in ipairs(fxParticles) do
			if p.inst and p.inst.Parent then p.inst:Destroy() end
		end
		fxParticles = {}
	end

	-- 造一批粒子（全屏层和卡片预览窗共用同一套逻辑）
	local function buildFxParticles(name, parent, count, zBase, bucket)
		local color = FX_COLORS[name] or Color3.new(1, 1, 1)
		for _ = 1, count do
			local inst
			if name == "代码雨" then
				inst = Instance.new("TextLabel")
				inst.BackgroundTransparency = 1
				inst.Text = RAIN_CHARS[math.random(#RAIN_CHARS)]
				inst.Font = Enum.Font.Code
				inst.TextSize = math.random(10, 16)
				inst.TextColor3 = color
				inst.TextTransparency = 0.2 + math.random() * 0.4
			elseif name == "错误" then
				inst = Instance.new("Frame")
				inst.Size = UDim2.fromOffset(math.random(40, 120), math.random(4, 8))
				local errColors = {
					Color3.fromRGB(255, 80, 90),
					Color3.fromRGB(80, 220, 130),
					Color3.fromRGB(90, 160, 255),
				}
				inst.BackgroundColor3 = errColors[math.random(#errColors)]
			else
				inst = Instance.new("Frame")
				if name == "下雨" then
					inst.Size = UDim2.fromOffset(2, 12)
					inst.BackgroundColor3 = color
					inst.BackgroundTransparency = 0.3
				else
					local size = math.random(3, 7)
					inst.Size = UDim2.fromOffset(size, size)
					inst.BackgroundColor3 = color
					inst.BackgroundTransparency = 0.15 + math.random() * 0.35
					addCorner(inst, 999)
				end
			end
			inst.BorderSizePixel = 0
			inst.AnchorPoint = Vector2.new(0.5, 0.5)
			inst.Position = UDim2.fromScale(math.random(), math.random())
			inst.ZIndex = zBase or 201
			inst.Active = false
			inst.Parent = parent

			local p = {inst = inst, kind = name, x = math.random(), y = math.random()}
			if name == "代码雨" then
				p.fall = 0.25 + math.random() * 0.35
			elseif name == "下雨" then
				p.fall = 0.5 + math.random() * 0.4
				p.drift = 0.04 + math.random() * 0.08
			elseif name == "花瓣" then
				p.fall = 0.08 + math.random() * 0.12
				p.swayFreq = 1.2 + math.random() * 2.2
				p.swayAmp = 0.01 + math.random() * 0.02
				p.swayPhase = math.random() * math.pi * 2
			elseif name == "星空" then
				p.twFreq = 1 + math.random() * 3
				p.twPhase = math.random() * math.pi * 2
				p.baseT = 0.2 + math.random() * 0.5
			elseif name == "雪花" then
				p.fall = 0.1 + math.random() * 0.15
				p.swayFreq = 1.2 + math.random() * 2.2
				p.swayAmp = 0.004 + math.random() * 0.018
				p.swayPhase = math.random() * math.pi * 2
				p.rot = (math.random() - 0.5) * 90
				p.rotSpeed = (math.random() - 0.5) * 60
			elseif name == "错误" then
				p.blinkFreq = 2 + math.random() * 6
				p.blinkPhase = math.random() * math.pi * 2
			end
			table.insert(bucket, p)
		end
	end

	-- 单个粒子每帧更新
	local function stepParticle(p, dt)
		local inst = p.inst
		if not (inst and inst.Parent) then return end
		local kind = p.kind
		if kind == "代码雨" or kind == "下雨" then
			p.y = p.y + p.fall * dt
			if kind == "下雨" then
				p.x = p.x + p.drift * dt * 0.3
				if p.x > 1.1 then p.x = -0.1 end
			end
			if p.y > 1.1 then
				p.y = -0.1
				p.x = math.random()
			end
			inst.Position = UDim2.fromScale(p.x, p.y)
		elseif kind == "花瓣" or kind == "雪花" then
			p.y = p.y + p.fall * dt
			p.swayPhase = p.swayPhase + p.swayFreq * dt
			if p.y > 1.15 then
				p.y = -0.15
				p.x = math.random()
				p.swayPhase = math.random() * math.pi * 2
			end
			inst.Position = UDim2.fromScale(p.x + math.sin(p.swayPhase) * p.swayAmp, p.y)
			if p.rotSpeed then
				p.rot = p.rot + p.rotSpeed * dt
				inst.Rotation = p.rot
			end
		elseif kind == "星空" then
			p.twPhase = p.twPhase + p.twFreq * dt
			inst.BackgroundTransparency = math.clamp(p.baseT + (math.sin(p.twPhase) * 0.5 + 0.5) * 0.7, 0, 1)
			-- 偶尔来一颗流星
			if not p.meteor and math.random() < dt * 0.12 then
				p.meteor = 0.5
				p.mx = 0.5 + math.random() * 0.5
				p.my = 0.25 + math.random() * 0.3
			end
			if p.meteor then
				p.meteor = p.meteor - dt
				p.x = p.x + p.mx * dt
				p.y = p.y + p.my * dt
				if p.x > 1.05 or p.y > 1.05 then
					p.x = math.random() * 0.5
					p.y = math.random() * 0.4
					p.meteor = nil
				end
				inst.Position = UDim2.fromScale(p.x, p.y)
			end
		elseif kind == "错误" then
			p.blinkPhase = p.blinkPhase + p.blinkFreq * dt
			inst.BackgroundTransparency = (math.sin(p.blinkPhase) > 0.2) and 0.1 or 0.95
		end
	end

	connect(RunService.RenderStepped, function(dt)
		if fxLayer.Visible then
			for _, p in ipairs(fxParticles) do
				stepParticle(p, dt)
			end
		end
		for _, p in ipairs(miniParticles) do
			stepParticle(p, dt)
		end
	end)

	local fxTweenToken = 0
	local function setFx(alpha, duration)
		if alpha > 0 and currentFx == "关闭" then return end
		fxTweenToken = fxTweenToken + 1
		local token = fxTweenToken
		if alpha > 0 and not fxLayer.Visible then
			clearFxParticles()
			buildFxParticles(currentFx, fxLayer, FX_COUNTS[currentFx] or 30, 201, fxParticles)
			fxLayer.Visible = true
			fxLayer.GroupTransparency = 1
		end
		local tw = TweenService:Create(fxLayer,
			TweenInfo.new(duration or 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{GroupTransparency = 1 - alpha})
		tw:Play()
		tw.Completed:Connect(function()
			if token ~= fxTweenToken then return end
			if alpha <= 0 then
				fxLayer.Visible = false
				clearFxParticles()
			end
		end)
	end

	-- 特效页点卡片时调用：切换全屏特效
	local fxChangedCallback = nil
	local function switchFx(name)
		currentFx = name
		fxTweenToken = fxTweenToken + 1
		local token = fxTweenToken
		if name ~= "关闭" and Root.Visible then
			clearFxParticles()
			buildFxParticles(name, fxLayer, FX_COUNTS[name] or 30, 201, fxParticles)
			fxLayer.Visible = true
			fxLayer.GroupTransparency = 1
			TweenService:Create(fxLayer, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{GroupTransparency = 0}):Play()
		else
			local tw = TweenService:Create(fxLayer, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{GroupTransparency = 1})
			tw:Play()
			tw.Completed:Connect(function()
				if token ~= fxTweenToken then return end
				fxLayer.Visible = false
				clearFxParticles()
			end)
		end
		if fxChangedCallback then fxChangedCallback(name) end
	end

	-- ==================== 点击音效 ====================
	local sound1 = Instance.new("Sound")
	sound1.SoundId = "rbxassetid://9120091126"
	sound1.Volume = 0.4
	sound1.Parent = gui

	local sound2 = Instance.new("Sound")
	sound2.SoundId = "rbxassetid://18141499866"
	sound2.Volume = 0.4
	sound2.Parent = gui

	local function playClickSound()
		sound1.TimePosition = 0
		sound2.TimePosition = 0
		sound1:Play()
		sound2:Play()
	end

	local function hookButton(btn)
		if btn:IsA("TextButton") or btn:IsA("ImageButton") then
			connect(btn.Activated, playClickSound)
		end
	end
	connect(gui.DescendantAdded, hookButton)

	-- ==================== 顶部灵动岛 ====================
	local Island = Instance.new("Frame")
	Island.AnchorPoint = Vector2.new(0.5, 0)
	Island.Position = UDim2.new(0.5, 0, 0, 14)
	Island.Size = UDim2.fromOffset(ISLAND_W, ISLAND_H)
	Island.BackgroundColor3 = C.panel
	Island.BackgroundTransparency = 0.35
	Island.BorderSizePixel = 0
	Island.ZIndex = 50
	Island.Parent = Root

	addCorner(Island, ISLAND_H / 2)
	makeAnimatedStroke(Island, 1.5)

	local IslandInner = Instance.new("CanvasGroup")
	IslandInner.Name = "IslandInner"
	IslandInner.Size = UDim2.fromScale(1, 1)
	IslandInner.BackgroundTransparency = 1
	IslandInner.BorderSizePixel = 0
	IslandInner.GroupTransparency = 0
	IslandInner.Parent = Island

	-- 左侧名字
	local NinjaLabel = Instance.new("TextLabel")
	NinjaLabel.AnchorPoint = Vector2.new(0, 0.5)
	NinjaLabel.Position = UDim2.new(0, 13, 0.5, 0)
	NinjaLabel.Size = UDim2.fromOffset(40, 20)
	NinjaLabel.BackgroundTransparency = 1
	NinjaLabel.Text = "AT"
	NinjaLabel.TextColor3 = C.text
	NinjaLabel.TextSize = 13
	NinjaLabel.Font = Enum.Font.GothamBold
	NinjaLabel.TextXAlignment = Enum.TextXAlignment.Left
	NinjaLabel.ZIndex = 52
	NinjaLabel.Parent = IslandInner

	local nameGrad = Instance.new("UIGradient")
	nameGrad.Color = themeSeq(themeClock * 0.8)
	nameGrad.Rotation = 0
	nameGrad.Parent = NinjaLabel
	table.insert(labelGradients, nameGrad)

	-- 文字描边也挂流动渐变（照示例的 Contextual 描边做法）
	local nameStroke = Instance.new("UIStroke")
	nameStroke.Thickness = 1
	nameStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	nameStroke.Color = Color3.new(1, 1, 1)
	nameStroke.Parent = NinjaLabel
	local nameStrokeGrad = Instance.new("UIGradient")
	nameStrokeGrad.Color = themeSeq(themeClock * 0.8)
	nameStrokeGrad.Rotation = 0
	nameStrokeGrad.Parent = nameStroke
	table.insert(labelGradients, nameStrokeGrad)

	-- 分割线一
	local Div1 = Instance.new("Frame")
	Div1.AnchorPoint = Vector2.new(0.5, 0.5)
	Div1.Position = UDim2.new(0, 62, 0.5, 0)
	Div1.Size = UDim2.fromOffset(1, 13)
	Div1.BackgroundColor3 = C.divider
	Div1.BackgroundTransparency = 0.3
	Div1.BorderSizePixel = 0
	Div1.ZIndex = 52
	Div1.Parent = IslandInner

	-- FPS 数字
	local FpsLabel = Instance.new("TextLabel")
	FpsLabel.AnchorPoint = Vector2.new(0, 0.5)
	FpsLabel.Position = UDim2.new(0, 72, 0.5, 0)
	FpsLabel.Size = UDim2.fromOffset(30, 20)
	FpsLabel.BackgroundTransparency = 1
	FpsLabel.Text = "--"
	FpsLabel.TextColor3 = C.text
	FpsLabel.TextSize = 13
	FpsLabel.Font = Enum.Font.Gotham
	FpsLabel.TextXAlignment = Enum.TextXAlignment.Left
	FpsLabel.ZIndex = 52
	FpsLabel.Parent = IslandInner

	-- FPS 单位
	local FpsUnit = Instance.new("TextLabel")
	FpsUnit.AnchorPoint = Vector2.new(0, 0.5)
	FpsUnit.Position = UDim2.new(0, 104, 0.5, 0)
	FpsUnit.Size = UDim2.fromOffset(24, 20)
	FpsUnit.BackgroundTransparency = 1
	FpsUnit.Text = "FPS"
	FpsUnit.TextColor3 = C.dim
	FpsUnit.TextSize = 10
	FpsUnit.Font = Enum.Font.Gotham
	FpsUnit.TextXAlignment = Enum.TextXAlignment.Left
	FpsUnit.ZIndex = 52
	FpsUnit.Parent = IslandInner

	-- 分割线二
	local Div2 = Instance.new("Frame")
	Div2.AnchorPoint = Vector2.new(0.5, 0.5)
	Div2.Position = UDim2.new(0, 136, 0.5, 0)
	Div2.Size = UDim2.fromOffset(1, 13)
	Div2.BackgroundColor3 = C.divider
	Div2.BackgroundTransparency = 0.3
	Div2.BorderSizePixel = 0
	Div2.ZIndex = 52
	Div2.Parent = IslandInner

	-- 延迟数字
	local PingLabel = Instance.new("TextLabel")
	PingLabel.AnchorPoint = Vector2.new(0, 0.5)
	PingLabel.Position = UDim2.new(0, 146, 0.5, 0)
	PingLabel.Size = UDim2.fromOffset(30, 20)
	PingLabel.BackgroundTransparency = 1
	PingLabel.Text = "--"
	PingLabel.TextColor3 = C.text
	PingLabel.TextSize = 13
	PingLabel.Font = Enum.Font.Gotham
	PingLabel.TextXAlignment = Enum.TextXAlignment.Left
	PingLabel.ZIndex = 52
	PingLabel.Parent = IslandInner

	-- 延迟单位
	local PingUnit = Instance.new("TextLabel")
	PingUnit.AnchorPoint = Vector2.new(0, 0.5)
	PingUnit.Position = UDim2.new(0, 176, 0.5, 0)
	PingUnit.Size = UDim2.fromOffset(22, 20)
	PingUnit.BackgroundTransparency = 1
	PingUnit.Text = "ms"
	PingUnit.TextColor3 = C.dim
	PingUnit.TextSize = 10
	PingUnit.Font = Enum.Font.Gotham
	PingUnit.TextXAlignment = Enum.TextXAlignment.Left
	PingUnit.ZIndex = 52
	PingUnit.Parent = IslandInner

	-- ==================== LOGO 区 ====================
	local Title = Instance.new("TextLabel")
	Title.BackgroundTransparency = 1
	Title.Text = "AT SCRIPT"
	Title.Font = Enum.Font.GothamBold
	Title.TextSize = 30
	Title.TextColor3 = C.text
	Title.Position = UDim2.new(0, 28, 0, 64)
	Title.Size = UDim2.new(0, 400, 0, 38)
	Title.TextXAlignment = Enum.TextXAlignment.Left
	Title.Parent = Root

	local titleGrad = Instance.new("UIGradient")
	titleGrad.Color = themeSeq(themeClock * 0.8)
	titleGrad.Rotation = 0
	titleGrad.Parent = Title
	table.insert(labelGradients, titleGrad)

	local SubTitle = Instance.new("TextLabel")
	SubTitle.BackgroundTransparency = 1
	SubTitle.Text = "LIQUID GLASS SHELL"
	SubTitle.Font = Enum.Font.Gotham
	SubTitle.TextSize = 11
	SubTitle.TextColor3 = C.dim
	SubTitle.Position = UDim2.new(0, 30, 0, 102)
	SubTitle.Size = UDim2.new(0, 400, 0, 14)
	SubTitle.TextXAlignment = Enum.TextXAlignment.Left
	SubTitle.Parent = Root

	-- 右上角版本号 + 关闭叉
	local VerLabel = Instance.new("TextLabel")
	VerLabel.BackgroundTransparency = 1
	VerLabel.Text = "v14"
	VerLabel.Font = Enum.Font.GothamBold
	VerLabel.TextSize = 13
	VerLabel.TextColor3 = THEME_BLUE
	VerLabel.Position = UDim2.new(1, -160, 0, 26)
	VerLabel.Size = UDim2.new(0, 60, 0, 18)
	VerLabel.TextXAlignment = Enum.TextXAlignment.Right
	VerLabel.Parent = Root

	local closeBtn = Instance.new("TextButton")
	closeBtn.Text = ""
	closeBtn.AutoButtonColor = false
	closeBtn.BackgroundColor3 = C.panel
	closeBtn.BackgroundTransparency = 0.35
	closeBtn.BorderSizePixel = 0
	closeBtn.Size = UDim2.fromOffset(30, 30)
	closeBtn.Position = UDim2.new(1, -58, 0, 20)
	closeBtn.Parent = Root
	addCorner(closeBtn, 8)
	makeAnimatedStroke(closeBtn, 1.5)

	local x1 = Instance.new("Frame")
	x1.BackgroundColor3 = C.dim
	x1.BorderSizePixel = 0
	x1.Size = UDim2.fromOffset(12, 2)
	x1.Position = UDim2.new(0.5, -6, 0.5, -1)
	x1.Rotation = 45
	x1.Parent = closeBtn
	local x2 = x1:Clone()
	x2.Rotation = -45
	x2.Parent = closeBtn
	connect(closeBtn.MouseEnter, function()
		x1.BackgroundColor3 = Color3.fromRGB(220, 70, 70)
		x2.BackgroundColor3 = Color3.fromRGB(220, 70, 70)
	end)
	connect(closeBtn.MouseLeave, function()
		x1.BackgroundColor3 = C.dim
		x2.BackgroundColor3 = C.dim
	end)

	-- ==================== 左侧菜单 ====================
	local tabs = {"主面板", "按钮", "滑块", "下拉式", "输入框", "标签", "按键绑定", "通知", "特效", "设置"}

	local menuCol = Instance.new("Frame")
	menuCol.BackgroundTransparency = 1
	menuCol.Size = UDim2.new(0, 240, 1, -180)
	menuCol.Position = UDim2.new(0, 28, 0, 136)
	menuCol.Parent = Root
	local menuLayout = Instance.new("UIListLayout")
	menuLayout.Padding = UDim.new(0, 6)
	menuLayout.Parent = menuCol

	local tabBtns = {}
	local currentTab = 0

	for i, name in ipairs(tabs) do
		local btn = Instance.new("TextButton")
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.BackgroundColor3 = C.panel
		btn.BackgroundTransparency = 0.55
		btn.BorderSizePixel = 0
		btn.Size = UDim2.new(1, 0, 0, 44)
		btn.Parent = menuCol
		btn.LayoutOrder = i
		addCorner(btn, 12)
		local stroke = makeAnimatedStroke(btn, 1.5)

		local lb = Instance.new("TextLabel")
		lb.BackgroundTransparency = 1
		lb.Text = name
		lb.Font = Enum.Font.GothamBold
		lb.TextSize = 15
		lb.TextColor3 = C.dim
		lb.Position = UDim2.new(0, 16, 0, 0)
		lb.Size = UDim2.new(1, -16, 1, 0)
		lb.TextXAlignment = Enum.TextXAlignment.Left
		lb.Parent = btn

		tabBtns[i] = {btn = btn, label = lb, stroke = stroke}

		connect(btn.MouseEnter, function()
			if currentTab ~= i then
				TweenService:Create(lb, TweenInfo.new(DUR.hover), {TextColor3 = C.text}):Play()
			end
		end)
		connect(btn.MouseLeave, function()
			if currentTab ~= i then
				TweenService:Create(lb, TweenInfo.new(DUR.hover), {TextColor3 = C.dim}):Play()
			end
		end)
		connect(btn.MouseButton1Down, function()
			switchTab(i)
		end)
	end

	-- 菜单滑动高亮条：点页签时弹簧滑到目标项（带一点过冲回弹）
	local menuOverlay = Instance.new("Frame")
	menuOverlay.BackgroundTransparency = 1
	menuOverlay.Size = UDim2.new(0, 240, 1, -180)
	menuOverlay.Position = UDim2.new(0, 28, 0, 136)
	menuOverlay.BorderSizePixel = 0
	menuOverlay.Active = false
	menuOverlay.Parent = Root

	local menuIndicator = Instance.new("Frame")
	menuIndicator.BackgroundColor3 = Color3.new(1, 1, 1)
	menuIndicator.BorderSizePixel = 0
	menuIndicator.Size = UDim2.fromOffset(4, 28)
	menuIndicator.Position = UDim2.new(0, 6, 0, 8)
	menuIndicator.ZIndex = 5
	menuIndicator.Active = false
	menuIndicator.Parent = menuOverlay
	addCorner(menuIndicator, 2)
	local indicatorGrad = Instance.new("UIGradient")
	indicatorGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, THEME_BLUE),
		ColorSequenceKeypoint.new(1, THEME_PINK),
	})
	indicatorGrad.Rotation = 90
	indicatorGrad.Parent = menuIndicator
	table.insert(labelGradients, indicatorGrad)

	-- 每项高 44、间距 6，第 index 项的顶部偏移就是 (index-1)*50
	local function moveIndicator(index)
		local targetY = (index - 1) * 50 + 8
		TweenService:Create(menuIndicator, TweenInfo.new(DUR.spring, Enum.EasingStyle.Spring),
			{Position = UDim2.new(0, 6, 0, targetY)}):Play()
	end

	-- ==================== 右侧内容区 ====================
	local content = Instance.new("Frame")
	content.BackgroundTransparency = 1
	content.Size = UDim2.new(1, -312, 1, -180)
	content.Position = UDim2.new(0, 296, 0, 136)
	content.Parent = Root

	local pageTitle = Instance.new("TextLabel")
	pageTitle.BackgroundTransparency = 1
	pageTitle.Text = ""
	pageTitle.Font = Enum.Font.GothamBold
	pageTitle.TextSize = 24
	pageTitle.TextColor3 = C.text
	pageTitle.Position = UDim2.new(0, 0, 0, 0)
	pageTitle.Size = UDim2.new(1, 0, 0, 34)
	pageTitle.TextXAlignment = Enum.TextXAlignment.Left
	pageTitle.Parent = content

	-- 内容用 CanvasGroup 承载，方便整体淡入淡出
	local pageHost = Instance.new("CanvasGroup")
	pageHost.BackgroundTransparency = 1
	pageHost.Size = UDim2.new(1, 0, 1, -50)
	pageHost.Position = UDim2.new(0, 0, 0, 50)
	pageHost.GroupTransparency = 0
	pageHost.Parent = content

	local pages = {}

	local function makePage(index)
		local page = Instance.new("Frame")
		page.BackgroundTransparency = 1
		page.Size = UDim2.fromScale(1, 1)
		page.Visible = false
		page.Parent = pageHost
		local l = Instance.new("UIListLayout")
		l.Padding = UDim.new(0, 12)
		l.Parent = page
		pages[index] = page
		return page
	end

	local function section(page, height, titleText)
		local card = Instance.new("Frame")
		card.BackgroundColor3 = C.panel
		card.BackgroundTransparency = 0.35
		card.BorderSizePixel = 0
		card.Size = UDim2.new(1, 0, 0, height)
		card.Parent = page
		addCorner(card, 16)
		makeAnimatedStroke(card, 1.5)

		local inner = Instance.new("Frame")
		inner.BackgroundTransparency = 1
		inner.Size = UDim2.fromScale(1, 1)
		inner.Parent = card
		local p = Instance.new("UIPadding")
		p.PaddingLeft = UDim.new(0, 16)
		p.PaddingTop = UDim.new(0, 12)
		p.PaddingRight = UDim.new(0, 16)
		p.PaddingBottom = UDim.new(0, 12)
		p.Parent = inner

		if titleText then
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Text = titleText
			t.Font = Enum.Font.GothamBold
			t.TextSize = 12
			t.TextColor3 = C.dim
			t.Size = UDim2.new(1, 0, 0, 16)
			t.TextXAlignment = Enum.TextXAlignment.Left
			t.Parent = inner
			local body = Instance.new("Frame")
			body.BackgroundTransparency = 1
			body.Size = UDim2.new(1, 0, 1, -28)
			body.Position = UDim2.new(0, 0, 0, 28)
			body.Parent = inner
			return card, body
		end
		return card, inner
	end

	-- ==================== 组件 ====================
	local function button(parent, text, opts)
		opts = opts or {}
		local h = opts.height or 38
		local btn = Instance.new("TextButton")
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.BackgroundColor3 = C.btn
		btn.BackgroundTransparency = opts.primary and 0.1 or 0.35
		btn.BorderSizePixel = 0
		btn.Size = UDim2.new(opts.width or 0, opts.wOff or 0, 0, h)
		btn.Parent = parent
		addCorner(btn, 12)
		local stroke = makeAnimatedStroke(btn, opts.primary and 2.5 or 1.5)

		local lb = Instance.new("TextLabel")
		lb.BackgroundTransparency = 1
		lb.Text = text
		lb.Font = Enum.Font.GothamBold
		lb.TextSize = 13
		lb.TextColor3 = opts.primary and THEME_BLUE or C.text
		lb.Size = UDim2.fromScale(1, 1)
		lb.TextXAlignment = Enum.TextXAlignment.Center
		lb.Parent = btn

		local btnScale = Instance.new("UIScale")
		btnScale.Parent = btn

		connect(btn.MouseEnter, function()
			TweenService:Create(btn, TweenInfo.new(DUR.hover),
				{BackgroundTransparency = opts.primary and 0.0 or 0.15}):Play()
			TweenService:Create(btnScale, TweenInfo.new(DUR.springFast, Enum.EasingStyle.Spring),
				{Scale = 1.03}):Play()
		end)
		connect(btn.MouseLeave, function()
			TweenService:Create(btn, TweenInfo.new(DUR.hover),
				{BackgroundTransparency = opts.primary and 0.1 or 0.35}):Play()
			TweenService:Create(btnScale, TweenInfo.new(DUR.springFast, Enum.EasingStyle.Spring),
				{Scale = 1}):Play()
		end)
		return btn
	end

	local function toggle(parent, text, default, callback)
		local state = default or false
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.new(1, 0, 0, 30)
		holder.Parent = parent

		local lb = Instance.new("TextLabel")
		lb.BackgroundTransparency = 1
		lb.Text = text
		lb.Font = Enum.Font.Gotham
		lb.TextSize = 13
		lb.TextColor3 = C.text
		lb.Size = UDim2.new(1, -60, 1, 0)
		lb.TextXAlignment = Enum.TextXAlignment.Left
		lb.Parent = holder

		local track = Instance.new("TextButton")
		track.Text = ""
		track.AutoButtonColor = false
		track.BackgroundColor3 = state and THEME_BLUE or C.panel
		track.BackgroundTransparency = state and 0.1 or 0.35
		track.BorderSizePixel = 0
		track.Size = UDim2.fromOffset(42, 22)
		track.Position = UDim2.new(1, -42, 0.5, -11)
		track.Parent = holder
		addCorner(track, 999)
		makeAnimatedStroke(track, 1.5)

		local knob = Instance.new("Frame")
		knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		knob.BorderSizePixel = 0
		knob.Size = UDim2.fromOffset(16, 16)
		knob.AnchorPoint = Vector2.new(0.5, 0.5)
		knob.Position = state and UDim2.new(1, -11, 0.5, 0) or UDim2.new(0, 11, 0.5, 0)
		knob.Parent = track
		addCorner(knob, 999)

		local function set(s, silent)
			state = s
			TweenService:Create(knob, TweenInfo.new(DUR.knob, Enum.EasingStyle.Spring),
				{Position = s and UDim2.new(1, -11, 0.5, 0) or UDim2.new(0, 11, 0.5, 0)}):Play()
			TweenService:Create(track, TweenInfo.new(DUR.knob),
				{BackgroundColor3 = s and THEME_BLUE or C.panel,
				 BackgroundTransparency = s and 0.1 or 0.35}):Play()
			if not silent and callback then callback(s) end
		end
		connect(track.MouseButton1Down, function() set(not state) end)
		return {set = set, get = function() return state end}
	end

	local function slider(parent, text, min, max, default, suffix, callback)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.new(1, 0, 0, 46)
		holder.Parent = parent

		local lb = Instance.new("TextLabel")
		lb.BackgroundTransparency = 1
		lb.Text = text
		lb.Font = Enum.Font.Gotham
		lb.TextSize = 13
		lb.TextColor3 = C.text
		lb.Size = UDim2.new(1, -90, 0, 18)
		lb.TextXAlignment = Enum.TextXAlignment.Left
		lb.Parent = holder

		local valLabel = Instance.new("TextLabel")
		valLabel.BackgroundTransparency = 1
		valLabel.Text = tostring(default) .. (suffix or "")
		valLabel.Font = Enum.Font.GothamBold
		valLabel.TextSize = 13
		valLabel.TextColor3 = THEME_BLUE
		valLabel.Position = UDim2.new(1, -90, 0, 0)
		valLabel.Size = UDim2.new(0, 90, 0, 18)
		valLabel.TextXAlignment = Enum.TextXAlignment.Right
		valLabel.Parent = holder

		local bar = Instance.new("TextButton")
		bar.Text = ""
		bar.AutoButtonColor = false
		bar.BackgroundColor3 = C.panel
		bar.BackgroundTransparency = 0.35
		bar.BorderSizePixel = 0
		bar.Size = UDim2.new(1, 0, 0, 10)
		bar.Position = UDim2.new(0, 0, 0, 28)
		bar.Parent = holder
		addCorner(bar, 999)
		makeAnimatedStroke(bar, 1)

		local fill = Instance.new("Frame")
		fill.BackgroundColor3 = Color3.new(1, 1, 1)
		fill.BorderSizePixel = 0
		fill.Size = UDim2.new((default - min) / (max - min), 0, 1, 0)
		fill.Parent = bar
		addCorner(fill, 999)
		local fillGrad = Instance.new("UIGradient")
		fillGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, THEME_BLUE),
			ColorSequenceKeypoint.new(1, THEME_PINK),
		})
		fillGrad.Rotation = 0
		fillGrad.Parent = fill
		table.insert(labelGradients, fillGrad)

		local thumb = Instance.new("Frame")
		thumb.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		thumb.BorderSizePixel = 0
		thumb.Size = UDim2.fromOffset(16, 16)
		thumb.AnchorPoint = Vector2.new(0.5, 0.5)
		thumb.Position = UDim2.new((default - min) / (max - min), 0, 0.5, 0)
		thumb.Parent = bar
		addCorner(thumb, 999)
		local thumbStroke = Instance.new("UIStroke")
		thumbStroke.Color = C.divider
		thumbStroke.Thickness = 1
		thumbStroke.Parent = thumb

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
		connect(bar.InputBegan, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				down = true
				setFromX(input.Position.X)
			end
		end)
		connect(UIS.InputChanged, function(input)
			if down and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				setFromX(input.Position.X)
			end
		end)
		connect(UIS.InputEnded, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				down = false
			end
		end)
		return {get = function() return value end}
	end

	local function dropdown(parent, text, options, default, callback)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.new(1, 0, 0, 40)
		holder.ZIndex = 10
		holder.Parent = parent

		local lb = Instance.new("TextLabel")
		lb.BackgroundTransparency = 1
		lb.Text = text
		lb.Font = Enum.Font.Gotham
		lb.TextSize = 13
		lb.TextColor3 = C.text
		lb.Size = UDim2.new(1, 0, 0, 18)
		lb.TextXAlignment = Enum.TextXAlignment.Left
		lb.Parent = holder

		local open = false
		local chosen = default or options[1]

		local head = Instance.new("TextButton")
		head.Text = ""
		head.AutoButtonColor = false
		head.BackgroundColor3 = C.panel
		head.BackgroundTransparency = 0.35
		head.BorderSizePixel = 0
		head.Size = UDim2.new(1, 0, 0, 34)
		head.Position = UDim2.new(0, 0, 0, 20)
		head.ZIndex = 2
		head.Parent = holder
		addCorner(head, 12)
		makeAnimatedStroke(head, 1.5)

		local headLabel = Instance.new("TextLabel")
		headLabel.BackgroundTransparency = 1
		headLabel.Text = tostring(chosen)
		headLabel.Font = Enum.Font.Gotham
		headLabel.TextSize = 13
		headLabel.TextColor3 = C.text
		headLabel.Position = UDim2.new(0, 12, 0, 0)
		headLabel.Size = UDim2.new(1, -40, 1, 0)
		headLabel.TextXAlignment = Enum.TextXAlignment.Left
		headLabel.ZIndex = 3
		headLabel.Parent = head

		local chevL = Instance.new("Frame")
		chevL.BackgroundColor3 = C.dim
		chevL.BorderSizePixel = 0
		chevL.Size = UDim2.fromOffset(8, 2)
		chevL.Position = UDim2.new(1, -22, 0.5, -1)
		chevL.Rotation = 45
		chevL.ZIndex = 3
		chevL.Parent = head
		local chevR = chevL:Clone()
		chevR.Rotation = -45
		chevR.Position = UDim2.new(1, -18, 0.5, -1)
		chevR.Parent = head

		local listFrame = Instance.new("Frame")
		listFrame.BackgroundColor3 = C.panel
		listFrame.BackgroundTransparency = 0.1
		listFrame.BorderSizePixel = 0
		listFrame.ClipsDescendants = true
		listFrame.Size = UDim2.new(1, 0, 0, 0)
		listFrame.Position = UDim2.new(0, 0, 0, 56)
		listFrame.ZIndex = 2
		listFrame.Parent = holder
		addCorner(listFrame, 12)
		makeAnimatedStroke(listFrame, 1.5)
		local ll = Instance.new("UIListLayout")
		ll.Padding = UDim.new(0, 2)
		ll.Parent = listFrame
		local lp = Instance.new("UIPadding")
		lp.PaddingLeft = UDim.new(0, 4)
		lp.PaddingTop = UDim.new(0, 4)
		lp.PaddingRight = UDim.new(0, 4)
		lp.PaddingBottom = UDim.new(0, 4)
		lp.Parent = listFrame

		for idx, opt in ipairs(options) do
			local item = Instance.new("TextButton")
			item.Text = ""
			item.AutoButtonColor = false
			item.BackgroundTransparency = 1
			item.Size = UDim2.new(1, 0, 0, 28)
			item.ZIndex = 3
			item.Parent = listFrame
			item.LayoutOrder = idx
			addCorner(item, 8)

			local il = Instance.new("TextLabel")
			il.BackgroundTransparency = 1
			il.Text = tostring(opt)
			il.Font = Enum.Font.Gotham
			il.TextSize = 12
			il.TextColor3 = C.dim
			il.Position = UDim2.new(0, 10, 0, 0)
			il.Size = UDim2.new(1, -16, 1, 0)
			il.TextXAlignment = Enum.TextXAlignment.Left
			il.ZIndex = 4
			il.Parent = item

			connect(item.MouseEnter, function()
				item.BackgroundColor3 = Color3.fromRGB(235, 240, 250)
				item.BackgroundTransparency = 0
			end)
			connect(item.MouseLeave, function()
				item.BackgroundTransparency = 1
			end)
			connect(item.MouseButton1Down, function()
				chosen = opt
				headLabel.Text = tostring(opt)
				open = false
				listFrame.Size = UDim2.new(1, 0, 0, 0)
				if callback then callback(opt) end
			end)
		end

		connect(head.MouseButton1Down, function()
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
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.new(1, 0, 0, 56)
		holder.Parent = parent

		local lb = Instance.new("TextLabel")
		lb.BackgroundTransparency = 1
		lb.Text = text
		lb.Font = Enum.Font.Gotham
		lb.TextSize = 13
		lb.TextColor3 = C.text
		lb.Size = UDim2.new(1, 0, 0, 18)
		lb.TextXAlignment = Enum.TextXAlignment.Left
		lb.Parent = holder

		local box = Instance.new("TextBox")
		box.BackgroundColor3 = C.panel
		box.BackgroundTransparency = 0.35
		box.Text = ""
		box.PlaceholderText = placeholder or "请输入内容"
		box.PlaceholderColor3 = C.dim
		box.Font = Enum.Font.Gotham
		box.TextSize = 13
		box.TextColor3 = C.text
		box.Size = UDim2.new(1, 0, 0, 32)
		box.Position = UDim2.new(0, 0, 0, 22)
		box.TextXAlignment = Enum.TextXAlignment.Left
		box.ClearTextOnFocus = false
		box.Parent = holder
		addCorner(box, 12)
		local st = makeAnimatedStroke(box, 1.5)
		local bp = Instance.new("UIPadding")
		bp.PaddingLeft = UDim.new(0, 12)
		bp.PaddingRight = UDim.new(0, 12)
		bp.Parent = box

		connect(box.Focused, function()
			st.Thickness = 2.5
		end)
		connect(box.FocusLost, function()
			st.Thickness = 1.5
		end)
		return box
	end

	local function keybind(parent, text, defaultKey, callback)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.new(1, 0, 0, 34)
		holder.Parent = parent

		local lb = Instance.new("TextLabel")
		lb.BackgroundTransparency = 1
		lb.Text = text
		lb.Font = Enum.Font.Gotham
		lb.TextSize = 13
		lb.TextColor3 = C.text
		lb.Size = UDim2.new(1, -100, 1, 0)
		lb.TextXAlignment = Enum.TextXAlignment.Left
		lb.Parent = holder

		local listening = false
		local btn = Instance.new("TextButton")
		btn.Text = defaultKey or "无"
		btn.AutoButtonColor = false
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 12
		btn.TextColor3 = C.text
		btn.BackgroundColor3 = C.panel
		btn.BackgroundTransparency = 0.35
		btn.BorderSizePixel = 0
		btn.Size = UDim2.fromOffset(90, 26)
		btn.Position = UDim2.new(1, -90, 0.5, -13)
		btn.Parent = holder
		addCorner(btn, 10)
		local st = makeAnimatedStroke(btn, 1.5)

		connect(btn.MouseButton1Down, function()
			if listening then return end
			listening = true
			btn.Text = "按下按键"
			st.Thickness = 2.5
		end)
		connect(UIS.InputBegan, function(input, processed)
			if listening and not processed and input.UserInputType == Enum.UserInputType.Keyboard then
				listening = false
				local keyName = input.KeyCode.Name
				btn.Text = keyName
				st.Thickness = 1.5
				if callback then callback(keyName) end
			end
		end)
		return btn
	end

	-- ==================== 通知系统 ====================
	local notifHolder = Instance.new("Frame")
	notifHolder.BackgroundTransparency = 1
	notifHolder.Size = UDim2.new(0, 300, 1, -20)
	notifHolder.Position = UDim2.new(1, -310, 0, 10)
	notifHolder.Parent = gui
	local nl = Instance.new("UIListLayout")
	nl.Padding = UDim.new(0, 10)
	nl.VerticalAlignment = Enum.VerticalAlignment.Bottom
	nl.HorizontalAlignment = Enum.HorizontalAlignment.Right
	nl.Parent = notifHolder

	local function notify(title, body)
		local card = Instance.new("Frame")
		card.BackgroundColor3 = C.panel
		card.BackgroundTransparency = 0.2
		card.BorderSizePixel = 0
		card.Size = UDim2.fromOffset(300, 74)
		card.Parent = notifHolder
		addCorner(card, 12)
		makeAnimatedStroke(card, 1.5)

		local nbar = Instance.new("Frame")
		nbar.BackgroundColor3 = Color3.new(1, 1, 1)
		nbar.BorderSizePixel = 0
		nbar.Size = UDim2.new(0, 4, 1, -16)
		nbar.Position = UDim2.new(0, 10, 0.5, -8)
		nbar.Parent = card
		addCorner(nbar, 2)
		local nbarGrad = Instance.new("UIGradient")
		nbarGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, THEME_BLUE),
			ColorSequenceKeypoint.new(1, THEME_PINK),
		})
		nbarGrad.Rotation = 90
		nbarGrad.Parent = nbar
		table.insert(labelGradients, nbarGrad)

		local nt = Instance.new("TextLabel")
		nt.BackgroundTransparency = 1
		nt.Text = title
		nt.Font = Enum.Font.GothamBold
		nt.TextSize = 13
		nt.TextColor3 = C.text
		nt.Position = UDim2.new(0, 26, 0, 12)
		nt.Size = UDim2.new(1, -40, 0, 16)
		nt.TextXAlignment = Enum.TextXAlignment.Left
		nt.Parent = card

		local nb = Instance.new("TextLabel")
		nb.BackgroundTransparency = 1
		nb.Text = body or ""
		nb.Font = Enum.Font.Gotham
		nb.TextSize = 12
		nb.TextColor3 = C.dim
		nb.Position = UDim2.new(0, 26, 0, 32)
		nb.Size = UDim2.new(1, -40, 0, 28)
		nb.TextXAlignment = Enum.TextXAlignment.Left
		nb.TextWrapped = true
		nb.Parent = card

		-- 弹簧滑入（带过冲）
		local target = card.Position
		card.Position = UDim2.new(1, 20, target.Y.Scale, target.Y.Offset)
		TweenService:Create(card, TweenInfo.new(DUR.notifyIn, Enum.EasingStyle.Spring),
			{Position = target}):Play()

		task.delay(3.5, function()
			local out = TweenService:Create(card, TweenInfo.new(DUR.notifyOut),
				{BackgroundTransparency = 1})
			out:Play()
			out.Completed:Wait()
			card:Destroy()
		end)
	end

	-- ==================== 页面切换 ====================
	function switchTab(index)
		if currentTab == index then return end
		local oldBtn = tabBtns[currentTab]
		local newBtn = tabBtns[index]
		if oldBtn then
			oldBtn.stroke.Thickness = 1.5
			oldBtn.label.TextColor3 = C.dim
		end
		currentTab = index
		newBtn.stroke.Thickness = 2.5
		newBtn.label.TextColor3 = THEME_BLUE
		moveIndicator(index)
		pageTitle.Text = tabs[index]
		for i, page in pairs(pages) do
			page.Visible = (i == index)
		end
		-- 内容淡入
		pageHost.GroupTransparency = 1
		TweenService:Create(pageHost, TweenInfo.new(DUR.fade), {GroupTransparency = 0}):Play()
	end

	-- ==================== 九个演示页 ====================
	do
		-- 1 主面板
		local page = makePage(1)
		local card, body = section(page, 110)
		do
			local w = Instance.new("TextLabel")
			w.BackgroundTransparency = 1
			w.Text = "欢迎回来"
			w.Font = Enum.Font.GothamBold
			w.TextSize = 18
			w.TextColor3 = C.text
			w.Size = UDim2.new(1, 0, 0, 24)
			w.TextXAlignment = Enum.TextXAlignment.Left
			w.Parent = body
			local ws = Instance.new("TextLabel")
			ws.BackgroundTransparency = 1
			ws.Text = "这是 v14 液态玻璃版界面外壳"
			ws.Font = Enum.Font.Gotham
			ws.TextSize = 13
			ws.TextColor3 = C.dim
			ws.Position = UDim2.new(0, 0, 0, 28)
			ws.Size = UDim2.new(1, 0, 0, 18)
			ws.TextXAlignment = Enum.TextXAlignment.Left
			ws.Parent = body
		end
		local card2, body2 = section(page, 80, "概览")
		local chips = {"界面元素 120+", "页面 10", "版本 v14"}
		for i, c in ipairs(chips) do
			local chip = Instance.new("Frame")
			chip.BackgroundColor3 = C.panel
			chip.BackgroundTransparency = 0.35
			chip.BorderSizePixel = 0
			chip.Size = UDim2.new(1/3, -8, 0, 34)
			chip.Position = UDim2.new((i-1)/3, 4, 0, 4)
			chip.Parent = body2
			addCorner(chip, 10)
			makeAnimatedStroke(chip, 1.5)
			local cl = Instance.new("TextLabel")
			cl.BackgroundTransparency = 1
			cl.Text = c
			cl.Font = Enum.Font.Gotham
			cl.TextSize = 12
			cl.TextColor3 = C.dim
			cl.Size = UDim2.fromScale(1, 1)
			cl.Parent = chip
		end

		-- 2 按钮
		local page = makePage(2)
		local card, body = section(page, 120, "常规按钮")
		local b1 = button(body, "主要操作", {width = 0.3, primary = true})
		b1.MouseButton1Down:Connect(function() notify("已点击", "主要操作被触发（仅界面反馈）") end)
		local b2 = button(body, "次要操作", {width = 0.3})
		b2.Position = UDim2.new(0.32, 0, 0, 0)
		b2.MouseButton1Down:Connect(function() notify("已点击", "次要操作被触发（仅界面反馈）") end)
		local b3 = button(body, "危险操作", {width = 0.3})
		b3.Position = UDim2.new(0.64, 0, 0, 0)
		b3.MouseButton1Down:Connect(function() notify("已点击", "危险操作被触发（仅界面反馈）") end)
		local card2, body2 = section(page, 70, "说明")
		local d = Instance.new("TextLabel")
		d.BackgroundTransparency = 1
		d.Text = "按钮点击有音效，悬停渐变过渡。"
		d.Font = Enum.Font.Gotham
		d.TextSize = 12
		d.TextColor3 = C.dim
		d.Size = UDim2.new(1, 0, 1, 0)
		d.TextXAlignment = Enum.TextXAlignment.Left
		d.Parent = body2

		-- 3 滑块
		local page = makePage(3)
		local card, body = section(page, 130, "数值滑块")
		slider(body, "窗口透明度", 0, 100, 80, "%")
		slider(body, "音量", 0, 200, 100, "")
		local card2, body2 = section(page, 70, "说明")
		local d = Instance.new("TextLabel")
		d.BackgroundTransparency = 1
		d.Text = "滑块跟手拖动，松手即停。"
		d.Font = Enum.Font.Gotham
		d.TextSize = 12
		d.TextColor3 = C.dim
		d.Size = UDim2.new(1, 0, 1, 0)
		d.TextXAlignment = Enum.TextXAlignment.Left
		d.Parent = body2

		-- 4 下拉式
		local page = makePage(4)
		local card, body = section(page, 130, "下拉选择")
		dropdown(body, "主题", {"液态玻璃", "晨雾白", "浅海蓝"}, "液态玻璃", function(v)
			notify("主题切换", "已选择：" .. v .. "（仅界面演示）")
		end)
		local card2, body2 = section(page, 100, "多选项")
		toggle(body2, "选项一", false)
		toggle(body2, "选项二", false)

		-- 5 输入框
		local page = makePage(5)
		local card, body = section(page, 120, "文本输入")
		textInput(body, "昵称", "请输入内容")
		local card2, body2 = section(page, 70, "说明")
		local d = Instance.new("TextLabel")
		d.BackgroundTransparency = 1
		d.Text = "聚焦时描边加粗亮起。"
		d.Font = Enum.Font.Gotham
		d.TextSize = 12
		d.TextColor3 = C.dim
		d.Size = UDim2.new(1, 0, 1, 0)
		d.TextXAlignment = Enum.TextXAlignment.Left
		d.Parent = body2

		-- 6 标签
		local page = makePage(6)
		local card, body = section(page, 110, "状态标签")
		local chipData = {
			{"已连接", Color3.fromRGB(46, 160, 110)},
			{"待机", Color3.fromRGB(220, 160, 50)},
			{"离线", Color3.fromRGB(220, 70, 70)},
			{"默认", C.dim},
		}
		for i, c in ipairs(chipData) do
			local chip = Instance.new("Frame")
			chip.BackgroundColor3 = C.panel
			chip.BackgroundTransparency = 0.35
			chip.BorderSizePixel = 0
			chip.Size = UDim2.fromOffset(78, 26)
			chip.Position = UDim2.new(0, (i-1) * 86, 0, 4)
			chip.Parent = body
			addCorner(chip, 999)
			local cs = Instance.new("UIStroke")
			cs.Color = c[2]
			cs.Thickness = 1
			cs.Parent = chip
			local cl = Instance.new("TextLabel")
			cl.BackgroundTransparency = 1
			cl.Text = c[1]
			cl.Font = Enum.Font.GothamBold
			cl.TextSize = 11
			cl.TextColor3 = c[2]
			cl.Size = UDim2.fromScale(1, 1)
			cl.Parent = chip
		end
		local card2, body2 = section(page, 70, "分隔线")
		local sep = Instance.new("Frame")
		sep.BackgroundColor3 = C.divider
		sep.BorderSizePixel = 0
		sep.Size = UDim2.new(1, 0, 0, 1)
		sep.Position = UDim2.new(0, 0, 0, 10)
		sep.Parent = body2

		-- 7 按键绑定
		local page = makePage(7)
		local card, body = section(page, 100, "按键绑定")
		keybind(body, "开关界面", "RightShift", function(k)
			notify("绑定更新", "开关界面已绑定为 " .. k)
		end)
		local card2, body2 = section(page, 70, "说明")
		local d = Instance.new("TextLabel")
		d.BackgroundTransparency = 1
		d.Text = "点击后按任意键完成绑定。"
		d.Font = Enum.Font.Gotham
		d.TextSize = 12
		d.TextColor3 = C.dim
		d.Size = UDim2.new(1, 0, 1, 0)
		d.TextXAlignment = Enum.TextXAlignment.Left
		d.Parent = body2

		-- 8 通知
		local page = makePage(8)
		local card, body = section(page, 100, "触发通知")
		local nb = button(body, "发一条通知", {width = 0.4, primary = true})
		nb.MouseButton1Down:Connect(function()
			notify("提示", "这是一条普通通知，右下角堆叠显示。")
		end)
		local card2, body2 = section(page, 70, "说明")
		local d = Instance.new("TextLabel")
		d.BackgroundTransparency = 1
		d.Text = "通知从右侧滑入，几秒后自动淡出。"
		d.Font = Enum.Font.Gotham
		d.TextSize = 12
		d.TextColor3 = C.dim
		d.Size = UDim2.new(1, 0, 1, 0)
		d.TextXAlignment = Enum.TextXAlignment.Left
		d.Parent = body2

		-- 9 特效
		local page = makePage(9)
		local card, body = section(page, 470, "选择界面效果")
		local effectDefs = {
			{"关闭", Color3.fromRGB(150, 155, 165)},
			{"代码雨", Color3.fromRGB(60, 220, 120)},
			{"下雨", Color3.fromRGB(90, 170, 255)},
			{"花瓣", Color3.fromRGB(255, 120, 180)},
			{"星空", Color3.fromRGB(255, 210, 90)},
			{"雪花", Color3.fromRGB(240, 245, 255)},
			{"错误", Color3.fromRGB(255, 80, 90)},
		}
		local fxCardStrokes = {}
		for i, def in ipairs(effectDefs) do
			local col = (i - 1) % 3
			local row = math.floor((i - 1) / 3)
			local ecard = Instance.new("TextButton")
			ecard.Text = ""
			ecard.AutoButtonColor = false
			ecard.BackgroundColor3 = C.panel
			ecard.BackgroundTransparency = 0.35
			ecard.BorderSizePixel = 0
			ecard.Size = UDim2.new(1/3, -8, 0, 130)
			ecard.Position = UDim2.new(col / 3, 4, 0, row * 140)
			ecard.Parent = body
			addCorner(ecard, 12)
			local estroke = Instance.new("UIStroke")
			estroke.Color = C.divider
			estroke.Thickness = 1
			estroke.Parent = ecard
			fxCardStrokes[def[1]] = estroke

			-- 悬停轻微放大回弹 + 选中缩放脉冲
			local escale = Instance.new("UIScale")
			escale.Parent = ecard
			connect(ecard.MouseEnter, function()
				TweenService:Create(escale, TweenInfo.new(DUR.springFast, Enum.EasingStyle.Spring),
					{Scale = 1.03}):Play()
			end)
			connect(ecard.MouseLeave, function()
				TweenService:Create(escale, TweenInfo.new(DUR.springFast, Enum.EasingStyle.Spring),
					{Scale = 1}):Play()
			end)

			-- 预览小窗：动画直接在框里跑
			local preview = Instance.new("Frame")
			preview.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
			preview.BorderSizePixel = 0
			preview.ClipsDescendants = true
			preview.Size = UDim2.new(1, -16, 0, 78)
			preview.Position = UDim2.new(0, 8, 0, 8)
			preview.Active = false
			preview.Parent = ecard
			addCorner(preview, 8)

			if def[1] == "关闭" then
				for k = 1, 3 do
					dot = Instance.new("Frame")
					dot.BackgroundColor3 = Color3.fromRGB(110, 115, 125)
					dot.BorderSizePixel = 0
					dot.Size = UDim2.fromOffset(4, 4)
					dot.AnchorPoint = Vector2.new(0.5, 0.5)
					dot.Position = UDim2.new(0.2 + k * 0.2, 0, 0.5, 0)
					dot.Parent = preview
					addCorner(dot, 999)
				end
			else
				local counts = {["代码雨"] = 8, ["下雨"] = 10, ["花瓣"] = 6, ["星空"] = 8, ["雪花"] = 9, ["错误"] = 4}
				buildFxParticles(def[1], preview, counts[def[1]] or 6, 1, miniParticles)
			end

			local nl = Instance.new("TextLabel")
			nl.BackgroundTransparency = 1
			nl.Text = def[1]
			nl.Font = Enum.Font.GothamBold
			nl.TextSize = 12
			nl.TextColor3 = C.text
			nl.Position = UDim2.new(0, 10, 1, -26)
			nl.Size = UDim2.new(1, -20, 0, 18)
			nl.TextXAlignment = Enum.TextXAlignment.Left
			nl.Parent = ecard
			local dot2 = Instance.new("Frame")
			dot2.BackgroundColor3 = def[2]
			dot2.BorderSizePixel = 0
			dot2.Size = UDim2.fromOffset(6, 6)
			dot2.AnchorPoint = Vector2.new(0.5, 0.5)
			dot2.Position = UDim2.new(1, -16, 1, -21)
			dot2.Parent = ecard
			addCorner(dot2, 999)

			connect(ecard.MouseButton1Down, function()
				-- 选中缩放脉冲：先顶到 1.04，再弹簧回 1
				escale.Scale = 1.04
				TweenService:Create(escale, TweenInfo.new(DUR.spring, Enum.EasingStyle.Spring),
					{Scale = 1}):Play()
				switchFx(def[1])
			end)
		end

		-- 选中态描边刷新
		local function refreshFxStrokes(selected)
			for name, st in pairs(fxCardStrokes) do
				if name == selected then
					st.Color = FX_COLORS[name] or Color3.fromRGB(150, 155, 165)
					st.Thickness = 2.5
				else
					st.Color = C.divider
					st.Thickness = 1
				end
			end
		end
		fxChangedCallback = refreshFxStrokes
		refreshFxStrokes(currentFx)

		local card2, body2 = section(page, 70, "说明")
		local d = Instance.new("TextLabel")
		d.BackgroundTransparency = 1
		d.Text = "点卡片切换特效，选中的全屏播放，预览窗里就是实际效果。"
		d.Font = Enum.Font.Gotham
		d.TextSize = 12
		d.TextColor3 = C.dim
		d.Size = UDim2.new(1, 0, 1, 0)
		d.TextXAlignment = Enum.TextXAlignment.Left
		d.Parent = body2

		-- 10 设置
		local page = makePage(10)
		local card, body = section(page, 120, "常规")
		toggle(body, "示例开关", true)
		local fxHint = Instance.new("TextLabel")
		fxHint.BackgroundTransparency = 1
		fxHint.Text = "界面特效在「特效」页设置"
		fxHint.Font = Enum.Font.Gotham
		fxHint.TextSize = 12
		fxHint.TextColor3 = C.dim
		fxHint.Position = UDim2.new(0, 0, 0, 40)
		fxHint.Size = UDim2.new(1, 0, 0, 18)
		fxHint.TextXAlignment = Enum.TextXAlignment.Left
		fxHint.Parent = body
		local card2, body2 = section(page, 90, "关于")
		local a1 = Instance.new("TextLabel")
		a1.BackgroundTransparency = 1
		a1.Text = "版本：v14 液态玻璃版"
		a1.Font = Enum.Font.Gotham
		a1.TextSize = 12
		a1.TextColor3 = C.dim
		a1.Size = UDim2.new(1, 0, 0, 18)
		a1.TextXAlignment = Enum.TextXAlignment.Left
		a1.Parent = body2
		local a2 = Instance.new("TextLabel")
		a2.BackgroundTransparency = 1
		a2.Text = "性质：纯界面外壳"
		a2.Font = Enum.Font.Gotham
		a2.TextSize = 12
		a2.TextColor3 = C.dim
		a2.Position = UDim2.new(0, 0, 0, 22)
		a2.Size = UDim2.new(1, 0, 0, 18)
		a2.TextXAlignment = Enum.TextXAlignment.Left
		a2.Parent = body2
	end

	switchTab(1)

	-- ==================== 悬浮圆钮 ====================
	local fab = Instance.new("TextButton")
	fab.Name = "Fab"
	fab.Text = "AT"
	fab.AutoButtonColor = false
	fab.Font = Enum.Font.GothamBold
	fab.TextSize = 13
	fab.TextColor3 = Color3.fromRGB(255, 255, 255)
	fab.BackgroundColor3 = THEME_BLUE
	fab.Size = UDim2.fromOffset(46, 46)
	fab.Position = UDim2.new(1, -66, 1, -66)
	fab.Visible = false
	fab.Parent = gui
	addCorner(fab, 999)

	-- ==================== 全局渐变刷新 + FPS/延迟 ====================
	local gradientRotation = 0
	local fpsFrames = 0
	local fpsAccum = 0
	local pingAccum = 0

	connect(RunService.RenderStepped, function(dt)
		themeClock = themeClock + dt
		gradientRotation = (gradientRotation + 150 * dt) % 360

		local seq = themeSeq(themeClock * 0.8)
		local off = math.sin(themeClock * 1.1) * 0.10
		local drift = math.cos(themeClock * 0.9) * 0.04

		for i = #activeGradients, 1, -1 do
			local g = activeGradients[i]
			if g and g.Parent then
				g.Color = seq
				g.Rotation = gradientRotation
				g.Offset = Vector2.new(off, drift)
			else
				table.remove(activeGradients, i)
			end
		end

		for i = #labelGradients, 1, -1 do
			local g = labelGradients[i]
			if g and g.Parent then
				g.Color = seq
			else
				table.remove(labelGradients, i)
			end
		end

		-- FPS：每秒刷新一次
		fpsFrames = fpsFrames + 1
		fpsAccum = fpsAccum + dt
		if fpsAccum >= 1 then
			FpsLabel.Text = tostring(math.floor(fpsFrames / fpsAccum + 0.5))
			fpsFrames = 0
			fpsAccum = 0
		end

		-- 延迟：每 2 秒刷新一次
		pingAccum = pingAccum + dt
		if pingAccum >= 2 then
			pingAccum = 0
			local ok, ping = pcall(function() return LP:GetNetworkPing() end)
			if ok then
				PingLabel.Text = tostring(math.floor(ping * 1000 + 0.5))
			end
		end
	end)

	-- ==================== 开合逻辑 ====================
	local visible = true
	local blurTweenIn = TweenService:Create(BlurFX, TweenInfo.new(DUR.blur), {Size = 8})
	local blurTweenOut = TweenService:Create(BlurFX, TweenInfo.new(DUR.blur), {Size = 0})

	local function setShell(v)
		visible = v
		if v then
			Root.Visible = true
			BlurFX.Enabled = true
			blurTweenIn:Play()
			fab.Visible = false
			setFx(1, 0.5)
		else
			blurTweenOut:Play()
			fab.Visible = true
			setFx(0, 0.5)
			task.delay(DUR.blur, function()
				if not visible then
					Root.Visible = false
					BlurFX.Enabled = false
				end
			end)
		end
	end

	connect(UIS.InputBegan, function(input, processed)
		if processed then return end
		if input.KeyCode == Enum.KeyCode.RightShift then
			setShell(not visible)
		end
	end)

	connect(fab.MouseButton1Down, function() setShell(true) end)
	connect(closeBtn.MouseButton1Down, function() setShell(false) end)

	notify("AT 脚本", "界面外壳 v14 加载完成，按 RightShift 开合。")
end)

-- 统一断开连接（构建失败时也要清理）
if not buildOk then
	for _, c in ipairs(connections) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(connections)
	BlurFX:Destroy()

	local playerGui = LP:WaitForChild("PlayerGui")
	local errGui = Instance.new("ScreenGui")
	errGui.Name = "AT_UI_Error"
	errGui.ResetOnSpawn = false
	errGui.DisplayOrder = 1000
	errGui.Parent = playerGui
	local box = Instance.new("Frame")
	box.BackgroundColor3 = Color3.fromRGB(250, 250, 250)
	box.Size = UDim2.fromOffset(420, 120)
	box.Position = UDim2.new(0.5, 0, 0.5, 0)
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Parent = errGui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = box
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(220, 70, 70)
	stroke.Thickness = 1
	stroke.Parent = box
	local msg = Instance.new("TextLabel")
	msg.BackgroundTransparency = 1
	msg.Size = UDim2.new(1, -24, 1, -24)
	msg.Position = UDim2.new(0, 12, 0, 12)
	msg.Font = Enum.Font.Gotham
	msg.TextSize = 13
	msg.TextColor3 = Color3.fromRGB(40, 40, 44)
	msg.TextWrapped = true
	msg.TextXAlignment = Enum.TextXAlignment.Left
	msg.TextYAlignment = Enum.TextYAlignment.Top
	msg.Text = "AT 界面外壳加载出错：" .. tostring(buildErr)
	msg.Parent = box
end
