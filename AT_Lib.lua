--[[
    █████╗ ████████╗    ██╗     ██╗██████╗
   ██╔══██╗╚══██╔══╝    ██║     ██║╚════██╗
   ███████║   ██║       ██║     ██║ █████╔╝
   ██╔══██║   ██║       ██║     ██║██╔═══╝
   ██║  ██║   ██║       ╚██████╔╝╚██████╔╝
   ╚═╝  ╚═╝   ╚═╝        ╚═════╝  ╚═════╝

    AT Lib v1.0 · 自制纯界面库（原创实现）
    ────────────────────────────────────────────
    纯 UI 界面外壳，仅供界面设计练习与展示。
    所有控件只改界面本身：按钮只弹提示、开关只切动画，
    无任何注入、脚本执行、远程加载或游戏修改功能。
    本文件从零编写，未复制任何第三方库代码。
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- ══════════════ 主题（AT 液态玻璃风） ══════════════

local Theme = {
	Background = Color3.fromRGB(243, 246, 252),
	Glass = Color3.fromRGB(255, 255, 255),
	Text = Color3.fromRGB(33, 37, 47),
	SubText = Color3.fromRGB(126, 133, 148),
	Line = Color3.fromRGB(222, 228, 240),
	FlowA = Color3.fromRGB(0, 140, 255),
	FlowB = Color3.fromRGB(90, 200, 255),
	FlowC = Color3.fromRGB(255, 90, 200),
	On = Color3.fromRGB(0, 140, 255),
	Off = Color3.fromRGB(213, 219, 231),
	Font = Enum.Font.GothamMedium,
	FontBold = Enum.Font.GothamBold,
	ClickSound = "rbxassetid://9120091126",
}

-- ══════════════ 基础工具 ══════════════

local function make(className, props)
	local inst = Instance.new(className)
	local parent = nil
	for k, v in pairs(props) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	inst.Parent = parent
	return inst
end

local function round(inst, r)
	make("UICorner", { CornerRadius = UDim.new(0, r or 12), Parent = inst })
end

local function playClick()
	local s = Instance.new("Sound")
	s.SoundId = Theme.ClickSound
	s.Volume = 0.45
	s.Parent = PlayerGui
	s:Play()
	Debris:AddItem(s, 3)
end

-- 弹簧缓动（Back Out 自带回弹过冲）
local SPRING = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SOFT = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function spring(obj, props, info)
	TweenService:Create(obj, info or SPRING, props):Play()
end

-- 流动渐变描边：一条渲染循环统一驱动所有注册的渐变
local flowList = {}
local flowConn = nil

local function flowStroke(parent, thickness, transparency)
	local stroke = make("UIStroke", {
		Thickness = thickness or 2,
		Transparency = transparency or 0.15,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
	local grad = make("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Theme.FlowA),
			ColorSequenceKeypoint.new(0.5, Theme.FlowB),
			ColorSequenceKeypoint.new(1, Theme.FlowC),
		}),
		Rotation = 0,
		Parent = stroke,
	})
	table.insert(flowList, { grad = grad, speed = 70 + math.random(0, 40), phase = math.random() * 360 })
	if not flowConn then
		flowConn = RunService.RenderStepped:Connect(function(t)
			for _, item in ipairs(flowList) do
				if item.grad.Parent then
					item.grad.Rotation = (t * item.speed + item.phase) % 360
				end
			end
		end)
	end
	return stroke
end

-- 悬停回弹（UIScale 1 → 1.03 → 1）
local function hoverPop(btn)
	local sc = make("UIScale", { Scale = 1 }, btn)
	btn.MouseEnter:Connect(function()
		spring(sc, { Scale = 1.03 })
	end)
	btn.MouseLeave:Connect(function()
		spring(sc, { Scale = 1 })
	end)
	return sc
end

-- 拖动（鼠标 + 触屏）
local function enableDrag(handle, target)
	local dragging = false
	local dragStart, startPos
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = target.Position
		end
	end)
	handle.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			target.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end)
end

-- ══════════════ 窗口 ══════════════

local ATLib = {}
ATLib._windows = {}

function ATLib.CreateWindow(cfg)
	cfg = cfg or {}

	local screen = make("ScreenGui", {
		Name = "ATLib_" .. (cfg.Folder or "Main"),
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = PlayerGui,
	})

	-- 打开按钮：胶囊 + 流动描边 + 可拖动
	local openBtn = make("TextButton", {
		Size = UDim2.fromOffset(136, 44),
		Position = UDim2.new(0, 26, 0.5, -22),
		BackgroundColor3 = Theme.Glass,
		BackgroundTransparency = 0.25,
		Text = (cfg.OpenIcon or "🌐") .. "  " .. (cfg.OpenTitle or "打开"),
		TextSize = 16,
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		AutoButtonColor = false,
		Parent = screen,
	})
	round(openBtn, cfg.CornerRadius or 14)
	flowStroke(openBtn, cfg.StrokeThickness or 2, 0.1)
	hoverPop(openBtn)
	enableDrag(openBtn, openBtn)

	-- 主窗口
	local root = make("Frame", {
		Size = cfg.Size or UDim2.fromOffset(560, 380),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Background,
		BackgroundTransparency = 0.1,
		Visible = false,
		Parent = screen,
	})
	round(root, 18)
	flowStroke(root, 2, 0.2)
	local rootScale = make("UIScale", { Scale = 0.86 }, root)

	local blur = make("BlurEffect", { Size = 0, Parent = Lighting })

	local opened = false
	local function setOpen(state)
		opened = state
		if opened then
			root.Visible = true
			rootScale.Scale = 0.86
			spring(rootScale, { Scale = 1 })
			TweenService:Create(blur, TweenInfo.new(0.25), { Size = 14 }):Play()
		else
			spring(rootScale, { Scale = 0.86 })
			TweenService:Create(blur, TweenInfo.new(0.25), { Size = 0 }):Play()
			task.delay(0.26, function()
				if not opened then
					root.Visible = false
				end
			end)
		end
	end

	openBtn.MouseButton1Down:Connect(function()
		playClick()
		setOpen(not opened)
	end)

	-- 标题栏
	local titleBar = make("Frame", {
		Size = UDim2.new(1, 0, 0, 50),
		BackgroundColor3 = Theme.Glass,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Parent = root,
	})
	round(titleBar, 18)
	make("TextLabel", {
		Position = UDim2.new(0, 16, 0, 7),
		Size = UDim2.new(1, -80, 0, 18),
		BackgroundTransparency = 1,
		Text = cfg.Title or "AT 窗口",
		TextSize = 16,
		Font = Theme.FontBold,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = titleBar,
	})
	make("TextLabel", {
		Position = UDim2.new(0, 16, 0, 27),
		Size = UDim2.new(1, -80, 0, 14),
		BackgroundTransparency = 1,
		Text = cfg.Author or "",
		TextSize = 12,
		Font = Theme.Font,
		TextColor3 = Theme.SubText,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = titleBar,
	})

	local closeBtn = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = Theme.Off,
		BackgroundTransparency = 0.4,
		Text = "✕",
		TextSize = 14,
		Font = Theme.FontBold,
		TextColor3 = Theme.SubText,
		AutoButtonColor = false,
		Parent = titleBar,
	})
	round(closeBtn, 99)
	closeBtn.MouseButton1Down:Connect(function()
		playClick()
		setOpen(false)
	end)

	-- 侧边栏 + 内容区
	local sideFrac = cfg.SideBarWidth or 0.34
	local sidebar = make("Frame", {
		Position = UDim2.new(0, 0, 0, 50),
		Size = UDim2.new(sideFrac, 0, 1, -50),
		BackgroundTransparency = 1,
		Parent = root,
	})
	local content = make("Frame", {
		Position = UDim2.new(sideFrac, 0, 0, 50),
		Size = UDim2.new(1 - sideFrac, 0, 1, -50),
		BackgroundTransparency = 1,
		Parent = root,
	})

	-- 选中高亮条：单条弹簧滑动
	local highlight = make("Frame", {
		Size = UDim2.new(1, -12, 0, 38),
		Position = UDim2.new(0, 6, 0, 6),
		BackgroundColor3 = Theme.On,
		BackgroundTransparency = 0.86,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = sidebar,
	})
	round(highlight, 10)

	make("UIListLayout", {
		Padding = UDim.new(0, 8),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = sidebar,
	})

	local win = {}
	local pages = {}
	local tabBtns = {}

	local function moveToTab(i, animate)
		local btn = tabBtns[i]
		if not btn then
			return
		end
		local y = btn.AbsolutePosition.Y - sidebar.AbsolutePosition.Y
		local target = UDim2.new(0, 6, 0, math.max(y, 6))
		if animate then
			spring(highlight, { Position = target })
		else
			highlight.Position = target
		end
		for idx, b in ipairs(tabBtns) do
			b.TextColor3 = (idx == i) and Theme.On or Theme.Text
		end
		for idx, p in ipairs(pages) do
			p.Visible = (idx == i)
		end
	end

	function win:Tab(t)
		t = t or {}
		local index = #pages + 1

		local page = make("ScrollingFrame", {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Visible = false,
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 3,
			Parent = content,
		})
		make("UIPadding", {
			PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10),
			PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10),
			Parent = page,
		})
		make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = page })

		local btn = make("TextButton", {
			Size = UDim2.new(1, -12, 0, 38),
			BackgroundColor3 = Theme.Glass,
			BackgroundTransparency = 1,
			Text = (t.Icon and (t.Icon .. "  ") or "") .. (t.Title or "页签"),
			TextSize = 14,
			Font = Theme.FontBold,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Center,
			AutoButtonColor = false,
			ZIndex = 2,
			LayoutOrder = index,
			Parent = sidebar,
		})
		round(btn, 10)
		hoverPop(btn)
		btn.MouseButton1Down:Connect(function()
			playClick()
			moveToTab(index, true)
		end)

		pages[index] = page
		tabBtns[index] = btn
		task.defer(moveToTab, index, false)

		local tabObj = {}

		-- 通用卡片
		local function newCard(minHeight)
			local card = make("Frame", {
				BackgroundColor3 = Theme.Glass,
				BackgroundTransparency = 0.35,
				Size = UDim2.new(1, -8, 0, minHeight or 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BorderSizePixel = 0,
				Parent = page,
			})
			round(card, 14)
			make("UIStroke", { Color = Theme.Line, Thickness = 1, Transparency = 0.4, Parent = card })
			make("UIPadding", {
				PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
				PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9),
				Parent = card,
			})
			return card
		end

		local function addTitle(card, text)
			return make("TextLabel", {
				Size = UDim2.new(1, -64, 0, 16),
				BackgroundTransparency = 1,
				Text = text or "",
				TextSize = 14,
				Font = Theme.FontBold,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = card,
			})
		end

		local function addDesc(card, text)
			if not text or text == "" then
				return nil
			end
			return make("TextLabel", {
				Position = UDim2.new(0, 0, 0, 20),
				Size = UDim2.new(1, -64, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Text = text,
				TextSize = 12,
				Font = Theme.Font,
				TextColor3 = Theme.SubText,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = card,
			})
		end

		function tabObj:Section(t)
			t = t or {}
			local card = newCard()
			local label = make("TextLabel", {
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Text = t.Title or "",
				TextSize = 13,
				Font = Theme.Font,
				TextColor3 = Theme.SubText,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = card,
			})
			return label
		end

		function tabObj:Button(t)
			t = t or {}
			local card = newCard()
			addTitle(card, t.Title)
			addDesc(card, t.Desc)
			hoverPop(card)
			card.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					playClick()
					if t.Callback then
						t.Callback()
					end
				end
			end)
			return card
		end

		function tabObj:Toggle(t)
			t = t or {}
			local card = newCard()
			addTitle(card, t.Title)
			addDesc(card, t.Desc)

			local state = t.Value == true
			local track = make("Frame", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 0, 0, 1),
				Size = UDim2.fromOffset(44, 24),
				BackgroundColor3 = state and Theme.On or Theme.Off,
				BorderSizePixel = 0,
				Parent = card,
			})
			round(track, 99)
			local knob = make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = state and UDim2.new(1, -13, 0.5, 0) or UDim2.new(0, 13, 0.5, 0),
				Size = UDim2.fromOffset(18, 18),
				BackgroundColor3 = Color3.fromRGB(255, 255, 255),
				BorderSizePixel = 0,
				Parent = track,
			})
			round(knob, 99)

			local function set(state2)
				state = state2
				spring(knob, {
					Position = state2 and UDim2.new(1, -13, 0.5, 0) or UDim2.new(0, 13, 0.5, 0),
				})
				spring(track, { BackgroundColor3 = state2 and Theme.On or Theme.Off })
				if t.Callback then
					t.Callback(state2)
				end
			end

			local hit = make("TextButton", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 0, 0, 0),
				Size = UDim2.fromOffset(52, 30),
				BackgroundTransparency = 1,
				Text = "",
				Parent = card,
			})
			hit.MouseButton1Down:Connect(function()
				playClick()
				set(not state)
			end)
			return { Set = set, Get = function() return state end }
		end

		function tabObj:Slider(t)
			t = t or {}
			local cfgV = t.Value or {}
			local minV = cfgV.Min or 1
			local maxV = cfgV.Max or 5
			local value = cfgV.Default or minV

			local card = newCard(78)
			addTitle(card, t.Title)
			local valueLabel = make("TextLabel", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 0, 0, 0),
				Size = UDim2.fromOffset(40, 16),
				BackgroundTransparency = 1,
				Text = tostring(value),
				TextSize = 13,
				Font = Theme.FontBold,
				TextColor3 = Theme.On,
				TextXAlignment = Enum.TextXAlignment.Right,
				Parent = card,
			})

			local bar = make("Frame", {
				Position = UDim2.new(0, 4, 0, 48),
				Size = UDim2.new(1, -8, 0, 6),
				BackgroundColor3 = Theme.Off,
				BorderSizePixel = 0,
				Parent = card,
			})
			round(bar, 99)
			local fill = make("Frame", {
				Size = UDim2.new((value - minV) / (maxV - minV), 0, 1, 0),
				BackgroundColor3 = Theme.On,
				BorderSizePixel = 0,
				Parent = bar,
			})
			round(fill, 99)
			local knob = make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new((value - minV) / (maxV - minV), 0, 0.5, 0),
				Size = UDim2.fromOffset(18, 18),
				BackgroundColor3 = Color3.fromRGB(255, 255, 255),
				BorderSizePixel = 0,
				Parent = bar,
			})
			round(knob, 99)
			make("UIStroke", { Color = Theme.On, Thickness = 2, Transparency = 0.3, Parent = knob })

			local function apply(v)
				v = math.clamp(v, minV, maxV)
				value = v
				local alpha = (v - minV) / (maxV - minV)
				fill.Size = UDim2.new(alpha, 0, 1, 0)
				knob.Position = UDim2.new(alpha, 0, 0.5, 0)
				valueLabel.Text = tostring(v)
				if t.Callback then
					t.Callback(v)
				end
			end

			local sliding = false
			local function fromX(x)
				local alpha = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
				apply(minV + alpha * (maxV - minV))
			end
			bar.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					sliding = true
					playClick()
					fromX(input.Position.X)
				end
			end)
			bar.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					sliding = false
				end
			end)
			UserInputService.InputChanged:Connect(function(input)
				if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
					fromX(input.Position.X)
				end
			end)
			return { Set = apply, Get = function() return value end }
		end

		function tabObj:Paragraph(t)
			t = t or {}
			local card = newCard()
			addTitle(card, t.Title)
			local desc = make("TextLabel", {
				Position = UDim2.new(0, 0, 0, 20),
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Text = t.Desc or "",
				TextSize = 12,
				Font = Theme.Font,
				TextColor3 = Theme.SubText,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = card,
			})
			return {
				SetDesc = function(text)
					desc.Text = text
				end,
			}
		end


		function tabObj:Dropdown(t)
			t = t or {}
			local options = t.Options or {}
			local card = newCard()
			addTitle(card, t.Title)

			local current = t.Default or (options[1] and tostring(options[1]) or "")
			local selBtn = make("TextButton", {
				Position = UDim2.new(0, 0, 0, 22),
				Size = UDim2.new(1, 0, 0, 30),
				BackgroundColor3 = Theme.Glass,
				BackgroundTransparency = 0.2,
				Text = current .. "  ▾",
				TextSize = 13,
				Font = Theme.Font,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				AutoButtonColor = false,
				Parent = card,
			})
			round(selBtn, 9)
			make("UIPadding", { PaddingLeft = UDim.new(0, 8), Parent = selBtn })

			local list = make("Frame", {
				Position = UDim2.new(0, 0, 0, 56),
				Size = UDim2.new(1, 0, 0, 0),
				BackgroundTransparency = 1,
				Visible = false,
				Parent = card,
			})
			make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

			local expanded = false
			for i, opt in ipairs(options) do
				local ob = make("TextButton", {
					Size = UDim2.new(1, 0, 0, 26),
					BackgroundColor3 = Theme.Glass,
					BackgroundTransparency = 0.25,
					Text = tostring(opt),
					TextSize = 12,
					Font = Theme.Font,
					TextColor3 = Theme.Text,
					AutoButtonColor = false,
					LayoutOrder = i,
					Parent = list,
				})
				round(ob, 8)
				ob.MouseButton1Down:Connect(function()
					playClick()
					current = tostring(opt)
					selBtn.Text = current .. "  ▾"
					expanded = false
					list.Visible = false
					if t.Callback then
						t.Callback(current)
					end
				end)
			end

			selBtn.MouseButton1Down:Connect(function()
				playClick()
				expanded = not expanded
				list.Visible = expanded
			end)

			return { Get = function() return current end }
		end

		function tabObj:Input(t)
			t = t or {}
			local card = newCard()
			addTitle(card, t.Title)

			local box = make("TextBox", {
				Position = UDim2.new(0, 0, 0, 22),
				Size = UDim2.new(1, 0, 0, 30),
				BackgroundColor3 = Theme.Glass,
				BackgroundTransparency = 0.2,
				Text = "",
				PlaceholderText = t.Placeholder or "输入…",
				PlaceholderColor3 = Theme.SubText,
				TextSize = 13,
				Font = Theme.Font,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				ClearTextOnFocus = false,
				Parent = card,
			})
			round(box, 9)
			make("UIPadding", { PaddingLeft = UDim.new(0, 8), Parent = box })

			box.FocusLost:Connect(function(enterPressed)
				if enterPressed and t.Callback then
					t.Callback(box.Text)
				end
			end)

			return { Get = function() return box.Text end }
		end

		return tabObj
	end

	function win:SelectTab(i)
		moveToTab(i, true)
	end

	-- 通知弹窗：弹簧缩放入场，到时退场销毁
	local holder = make("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 14),
		Size = UDim2.new(0, 250, 1, -28),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	make("UIListLayout", {
		Padding = UDim.new(0, 8),
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = holder,
	})

	function win:Notify(t)
		t = t or {}
		local toast = make("Frame", {
			BackgroundColor3 = Theme.Glass,
			BackgroundTransparency = 0.15,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BorderSizePixel = 0,
			Parent = holder,
		})
		round(toast, 14)
		flowStroke(toast, 1.5, 0.35)
		make("UIPadding", {
			PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
			PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9),
			Parent = toast,
		})
		make("TextLabel", {
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Text = t.Title or "通知",
			TextSize = 14,
			Font = Theme.FontBold,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = toast,
		})
		if t.Content and t.Content ~= "" then
			make("TextLabel", {
				Position = UDim2.new(0, 0, 0, 20),
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Text = t.Content,
				TextSize = 12,
				Font = Theme.Font,
				TextColor3 = Theme.SubText,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = toast,
			})
		end

		local sc = make("UIScale", { Scale = 0.7 }, toast)
		spring(sc, { Scale = 1 })

		task.delay(t.Duration or 3, function()
			local tw = TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.7 })
			tw:Play()
			tw.Completed:Wait()
			toast:Destroy()
		end)
	end

	table.insert(ATLib._windows, win)
	return win
end

-- ══════════════════════════════════════════════
-- 演示界面：AT 脚本主界面（纯展示，无真实功能）
-- ══════════════════════════════════════════════

local Window = ATLib.CreateWindow({
	Title = "AT脚本",
	Author = "AT SCRIPT · v14",
	Folder = "AT-HUB",
	OpenTitle = "AT",
	OpenIcon = "⚡",
	Size = UDim2.fromOffset(560, 380),
})

-- ── 主面板 ──
local mainTab = Window:Tab({ Title = "主面板", Icon = "🏠" })
mainTab:Section({ Title = "欢迎使用 AT 脚本 · 本界面为纯展示外壳，所有开关按钮只改界面本身" })

local status = mainTab:Paragraph({
	Title = "运行状态",
	Desc = "版本: v14\n状态: 待机\n模式: 纯界面外壳",
})

mainTab:Button({
	Title = "一键开始",
	Desc = "演示按钮：点击只弹提示",
	Callback = function()
		Window:Notify({ Title = "已开始", Content = "演示：本界面无真实功能", Duration = 3 })
		status:SetDesc("版本: v14\n状态: 运行中（演示）\n模式: 纯界面外壳")
	end,
})

mainTab:Button({
	Title = "全部停止",
	Callback = function()
		Window:Notify({ Title = "已停止", Content = "演示：本次运行 0 秒", Duration = 3 })
		status:SetDesc("版本: v14\n状态: 待机\n模式: 纯界面外壳")
	end,
})

mainTab:Button({
	Title = "刷新数据",
	Callback = function()
		Window:Notify({ Title = "数据已刷新", Duration = 2 })
	end,
})

mainTab:Toggle({ Title = "自动瞄准", Desc = "纯展示开关", Value = false, Callback = function() end })
mainTab:Toggle({ Title = "透视框", Desc = "纯展示开关", Value = false, Callback = function() end })
mainTab:Toggle({ Title = "飞行", Desc = "纯展示开关", Value = false, Callback = function() end })

-- ── 按钮页 ──
local btnTab = Window:Tab({ Title = "按钮", Icon = "🔘" })
btnTab:Section({ Title = "按钮样式展示：点击只弹通知" })
btnTab:Button({
	Title = "普通按钮",
	Desc = "带说明文字的按钮",
	Callback = function()
		Window:Notify({ Title = "按钮触发", Content = "普通按钮被点击", Duration = 2 })
	end,
})
btnTab:Button({
	Title = "主要操作",
	Desc = "常用的高频操作位",
	Callback = function()
		Window:Notify({ Title = "主要操作", Content = "已执行（演示）", Duration = 2 })
	end,
})
btnTab:Button({
	Title = "危险操作",
	Desc = "确认类操作的样式",
	Callback = function()
		Window:Notify({ Title = "危险操作", Content = "已忽略（演示）", Duration = 2 })
	end,
})

-- ── 滑块页 ──
local sliderTab = Window:Tab({ Title = "滑块", Icon = "🎚" })
sliderTab:Section({ Title = "滑块样式展示：只改界面数值" })
sliderTab:Slider({ Title = "界面透明度", Value = { Default = 80, Min = 10, Max = 100 }, Callback = function() end })
sliderTab:Slider({ Title = "动画速度", Value = { Default = 3, Min = 1, Max = 5 }, Callback = function() end })
sliderTab:Slider({ Title = "音效音量", Value = { Default = 45, Min = 0, Max = 100 }, Callback = function() end })

-- ── 下拉式页 ──
local ddTab = Window:Tab({ Title = "下拉式", Icon = "📂" })
ddTab:Section({ Title = "下拉选择样式展示" })
ddTab:Dropdown({
	Title = "主题风格",
	Options = { "液态玻璃", "深空", "暖白" },
	Default = "液态玻璃",
	Callback = function() end,
})
ddTab:Dropdown({
	Title = "语言",
	Options = { "简体中文", "English", "日本語" },
	Default = "简体中文",
	Callback = function() end,
})

-- ── 输入框页 ──
local inputTab = Window:Tab({ Title = "输入框", Icon = "⌨" })
inputTab:Section({ Title = "输入框样式展示：内容只留在界面内" })
inputTab:Input({ Title = "昵称", Placeholder = "输入昵称…", Callback = function() end })
inputTab:Input({ Title = "备注", Placeholder = "输入备注…", Callback = function() end })

-- ── 标签页 ──
local labelTab = Window:Tab({ Title = "标签", Icon = "🏷" })
labelTab:Section({ Title = "使用提示" })
labelTab:Section({ Title = "本界面为纯 UI 外壳，所有控件只改界面本身" })
labelTab:Section({ Title = "加载后点屏幕边的 AT 按钮开合窗口" })
labelTab:Section({ Title = "AT 按钮可以按住拖到顺手的位置" })

-- ── 按键绑定页 ──
local keyTab = Window:Tab({ Title = "按键绑定", Icon = "🎮" })
keyTab:Section({ Title = "绑定展示：只显示按键名，不监听键盘" })
keyTab:Button({
	Title = "开合界面：RightShift",
	Desc = "点击更换（演示）",
	Callback = function()
		Window:Notify({ Title = "按键绑定", Content = "演示：不监听键盘", Duration = 2 })
	end,
})
keyTab:Button({
	Title = "特效开关：F",
	Desc = "点击更换（演示）",
	Callback = function()
		Window:Notify({ Title = "按键绑定", Content = "演示：不监听键盘", Duration = 2 })
	end,
})

-- ── 通知页 ──
local notifyTab = Window:Tab({ Title = "通知", Icon = "🔔" })
notifyTab:Section({ Title = "通知样式展示" })
notifyTab:Button({
	Title = "普通通知",
	Callback = function()
		Window:Notify({ Title = "普通通知", Content = "这是一条普通通知", Duration = 3 })
	end,
})
notifyTab:Button({
	Title = "带内容通知",
	Callback = function()
		Window:Notify({ Title = "带内容通知", Content = "标题下面可以带一段说明文字", Duration = 4 })
	end,
})
notifyTab:Button({
	Title = "长时通知",
	Callback = function()
		Window:Notify({ Title = "长时通知", Content = "这条会停留 6 秒", Duration = 6 })
	end,
})

-- ── 特效页 ──
local fxTab = Window:Tab({ Title = "特效", Icon = "✨" })
fxTab:Section({ Title = "特效卡展示：选中卡描边变主题色" })

local fxNames = { "关闭", "代码雨", "下雨", "花瓣", "星空", "雪花", "错误" }
local selectedStroke = nil
for _, fxName in ipairs(fxNames) do
	local card = fxTab:Button({
		Title = fxName,
		Desc = "点击选中（演示：不做全屏特效）",
		Callback = function()
			if selectedStroke then
				selectedStroke.Color = Theme.Line
			end
			selectedStroke = card:FindFirstChildOfClass("UIStroke")
			if selectedStroke then
				selectedStroke.Color = Theme.On
			end
			Window:Notify({ Title = "特效: " .. fxName, Content = "演示：仅界面提示", Duration = 2 })
		end,
	})
end

-- ── 设置页 ──
local setTab = Window:Tab({ Title = "设置", Icon = "⚙" })
setTab:Section({ Title = "界面设置" })
setTab:Toggle({ Title = "雪花特效", Value = true, Callback = function() end })
setTab:Toggle({ Title = "点击音效", Value = true, Callback = function() end })
setTab:Toggle({ Title = "流动描边", Value = true, Callback = function() end })

Window:SelectTab(1)

return ATLib
