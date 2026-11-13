--!strict
-- Animaciones y microinteracciones centralizadas con limpieza automática
local TweenService = game:GetService("TweenService")

local UIAnimator = {}
local activeTweens: { [Instance]: Tween } = {}

local function playTween(target: Instance, info: TweenInfo, props: { [string]: any }): Tween
	if activeTweens[target] then
		activeTweens[target]:Cancel()
	end
	local tw = TweenService:Create(target, info, props)
	activeTweens[target] = tw
	tw.Completed:Once(function()
		if activeTweens[target] == tw then
			activeTweens[target] = nil
		end
	end)
	tw:Play()
	return tw
end

local function ensureScale(inst: GuiObject): UIScale
	local s = inst:FindFirstChild("UIAnimScale") :: UIScale?
	if not s then
		s = Instance.new("UIScale")
		s.Name = "UIAnimScale"
		s.Scale = 1
		s.Parent = inst
	end
	return s
end

function UIAnimator.Pop(inst: GuiObject, startScale: number?)
	local sc = ensureScale(inst)
	sc.Scale = startScale or 1.22
	playTween(sc, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
end

function UIAnimator.BindButton(btn: GuiButton, onClickSfx: (() -> ())?)
	if btn:GetAttribute("SYM_AnimBound") then return end
	btn:SetAttribute("SYM_AnimBound", true)
	local sc = ensureScale(btn)
	local conns: { RBXScriptConnection } = {}

	table.insert(conns, btn.MouseEnter:Connect(function()
		if not btn.Active then return end
		playTween(sc, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.06 })
	end))
	table.insert(conns, btn.MouseLeave:Connect(function()
		playTween(sc, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
	end))
	table.insert(conns, btn.MouseButton1Down:Connect(function()
		if not btn.Active then return end
		playTween(sc, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.94 })
	end))
	table.insert(conns, btn.MouseButton1Up:Connect(function()
		if not btn.Active then return end
		playTween(sc, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.03 })
	end))
	if onClickSfx then
		table.insert(conns, btn.Activated:Connect(function()
			if btn.Active then onClickSfx() end
		end))
	end
	btn.Destroying:Once(function()
		for _, c in conns do c:Disconnect() end
		activeTweens[sc] = nil
	end)
end

function UIAnimator.OpenModal(backdrop: Frame, box: Frame)
	backdrop.Visible = true
	backdrop.BackgroundTransparency = 1
	playTween(backdrop, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.45 })
	local sc = ensureScale(box)
	sc.Scale = 0.84
	playTween(sc, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
end

function UIAnimator.CloseModal(backdrop: Frame, box: Frame)
	local sc = ensureScale(box)
	playTween(sc, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.88 })
	local tw = playTween(backdrop, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 })
	tw.Completed:Once(function(state)
		-- si se volvió a abrir antes de acabar el cierre, el tween se canceló: no ocultar
		if state == Enum.PlaybackState.Completed and backdrop.BackgroundTransparency >= 0.95 then
			backdrop.Visible = false
		end
	end)
end

function UIAnimator.Shake(inst: GuiObject, amplitude: number?)
	local amp = amplitude or 8
	local orig = inst.Position
	task.spawn(function()
		for i = 1, 5 do
			if not inst.Parent then return end
			local dir = if i % 2 == 0 then 1 else -1
			local decay = (6 - i) / 5
			inst.Position = UDim2.new(orig.X.Scale, orig.X.Offset + dir * amp * decay, orig.Y.Scale, orig.Y.Offset)
			task.wait(0.035)
		end
		if inst.Parent then inst.Position = orig end
	end)
end

return UIAnimator
