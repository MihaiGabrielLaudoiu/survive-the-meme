--!strict
-- Componentes reutilizables estilo "Arcade Cartoon Meme" (sin emojis sueltos)
local UITheme = require(script.Parent:WaitForChild("UITheme"))
local UIAnimator = require(script.Parent:WaitForChild("UIAnimator"))

local UIComponents = {}
local C = UITheme.Colors

function UIComponents.AddCorner(p: Instance, r: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or UITheme.Radii.Medium)
	c.Parent = p
	return c
end

function UIComponents.AddStroke(p: Instance, thickness: number?, color: Color3?): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or UITheme.Strokes.Normal
	s.Color = color or C.Ink
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
	return s
end

function UIComponents.AddPadding(p: Instance, l: number?, r: number?, t: number?, b: number?): UIPadding
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, l or 8)
	pad.PaddingRight = UDim.new(0, r or 8)
	pad.PaddingTop = UDim.new(0, t or 6)
	pad.PaddingBottom = UDim.new(0, b or 6)
	pad.Parent = p
	return pad
end

function UIComponents.AddText(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3?, outline: boolean?, font: Enum.Font?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = size
	lbl.Position = pos
	lbl.Font = font or UITheme.Fonts.Display
	lbl.Text = text
	lbl.TextScaled = true
	lbl.TextColor3 = color or C.White
	lbl.TextStrokeTransparency = if outline == false then 1 else 0
	lbl.TextStrokeColor3 = C.Ink
	lbl.Parent = parent
	return lbl
end

-- Iconos vectoriales/geométricos limpios construidos con Frame + UICorner + UIStroke
function UIComponents.CreateBadgeIcon(parent: Instance, kind: string, size: UDim2, pos: UDim2?): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Icon_" .. kind
	holder.BackgroundTransparency = 1
	holder.Size = size
	holder.Position = pos or UDim2.new(0, 0, 0, 0)
	holder.Parent = parent

	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = holder

	if kind == "coin" then
		local disc = Instance.new("Frame")
		disc.Size = UDim2.fromScale(0.86, 0.86)
		disc.Position = UDim2.fromScale(0.5, 0.5)
		disc.AnchorPoint = Vector2.new(0.5, 0.5)
		disc.BackgroundColor3 = C.Yellow
		disc.Parent = holder
		UIComponents.AddCorner(disc, 999)
		UIComponents.AddStroke(disc, 2, C.Ink)
		local sym = UIComponents.AddText(disc, "$", UDim2.fromScale(0.7, 0.75), UDim2.fromScale(0.15, 0.12), C.Ink, false)
		sym.TextStrokeTransparency = 1
	elseif kind == "gem" then
		local gem = Instance.new("Frame")
		gem.Size = UDim2.fromScale(0.66, 0.66)
		gem.Position = UDim2.fromScale(0.5, 0.5)
		gem.AnchorPoint = Vector2.new(0.5, 0.5)
		gem.Rotation = 45
		gem.BackgroundColor3 = Color3.fromRGB(110, 225, 255)
		gem.Parent = holder
		UIComponents.AddCorner(gem, 4)
		UIComponents.AddStroke(gem, 2, C.Ink)
		local inner = Instance.new("Frame")
		inner.Size = UDim2.fromScale(0.45, 0.45)
		inner.Position = UDim2.fromScale(0.16, 0.16)
		inner.BackgroundColor3 = Color3.fromRGB(220, 250, 255)
		inner.BackgroundTransparency = 0.25
		inner.BorderSizePixel = 0
		inner.Parent = gem
		UIComponents.AddCorner(inner, 2)
	elseif kind == "ticket" then
		local t = Instance.new("Frame")
		t.Size = UDim2.fromScale(0.88, 0.6)
		t.Position = UDim2.fromScale(0.5, 0.5)
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Rotation = -10
		t.BackgroundColor3 = C.Yellow
		t.Parent = holder
		UIComponents.AddCorner(t, 5)
		UIComponents.AddStroke(t, 2, C.Ink)
		local line = Instance.new("Frame")
		line.Size = UDim2.fromScale(0.55, 0.22)
		line.Position = UDim2.fromScale(0.22, 0.39)
		line.BackgroundColor3 = C.Ink
		line.BorderSizePixel = 0
		line.Parent = t
		UIComponents.AddCorner(line, 2)
	elseif kind == "book" then
		local bk = Instance.new("Frame")
		bk.Size = UDim2.fromScale(0.72, 0.82)
		bk.Position = UDim2.fromScale(0.5, 0.5)
		bk.AnchorPoint = Vector2.new(0.5, 0.5)
		bk.BackgroundColor3 = C.White
		bk.Parent = holder
		UIComponents.AddCorner(bk, 5)
		UIComponents.AddStroke(bk, 2, C.Ink)
		local spine = Instance.new("Frame")
		spine.Size = UDim2.fromScale(0.22, 1)
		spine.BackgroundColor3 = C.Yellow
		spine.BorderSizePixel = 0
		spine.Parent = bk
		UIComponents.AddCorner(spine, 3)
		for i = 1, 3 do
			local bar = Instance.new("Frame")
			bar.Size = UDim2.fromScale(0.52, 0.12)
			bar.Position = UDim2.fromScale(0.34, 0.18 + (i - 1) * 0.24)
			bar.BackgroundColor3 = C.Ink
			bar.BorderSizePixel = 0
			bar.Parent = bk
			UIComponents.AddCorner(bar, 2)
		end
	elseif kind == "gear" then
		-- Icono limpio de 3 deslizadores (Ajustes)
		for i = 1, 3 do
			local y = 0.2 + (i - 1) * 0.28
			local bar = Instance.new("Frame")
			bar.Size = UDim2.fromScale(0.76, 0.12)
			bar.Position = UDim2.fromScale(0.12, y)
			bar.BackgroundColor3 = C.Ink
			bar.BorderSizePixel = 0
			bar.Parent = holder
			UIComponents.AddCorner(bar, 999)

			local knobX = if i == 2 then 0.62 else (if i == 1 then 0.28 else 0.45)
			local knob = Instance.new("Frame")
			knob.Size = UDim2.fromScale(0.24, 0.24)
			knob.Position = UDim2.fromScale(knobX, y - 0.06)
			knob.BackgroundColor3 = C.Blue
			knob.Parent = holder
			UIComponents.AddCorner(knob, 999)
			UIComponents.AddStroke(knob, 2, C.Ink)
		end
	elseif kind == "trophy" then
		local cup = Instance.new("Frame")
		cup.Size = UDim2.fromScale(0.68, 0.56)
		cup.Position = UDim2.fromScale(0.5, 0.38)
		cup.AnchorPoint = Vector2.new(0.5, 0.5)
		cup.BackgroundColor3 = C.Yellow
		cup.Parent = holder
		UIComponents.AddCorner(cup, 8)
		UIComponents.AddStroke(cup, 2, C.Ink)
		local base = Instance.new("Frame")
		base.Size = UDim2.fromScale(0.5, 0.2)
		base.Position = UDim2.fromScale(0.5, 0.8)
		base.AnchorPoint = Vector2.new(0.5, 0.5)
		base.BackgroundColor3 = C.YellowDark
		base.Parent = holder
		UIComponents.AddCorner(base, 3)
		UIComponents.AddStroke(base, 2, C.Ink)
	elseif kind == "x2" then
		local pill = Instance.new("Frame")
		pill.Size = UDim2.fromScale(0.9, 0.65)
		pill.Position = UDim2.fromScale(0.5, 0.5)
		pill.AnchorPoint = Vector2.new(0.5, 0.5)
		pill.BackgroundColor3 = C.Yellow
		pill.Parent = holder
		UIComponents.AddCorner(pill, 8)
		UIComponents.AddStroke(pill, 2, C.Ink)
		UIComponents.AddText(pill, "x2", UDim2.fromScale(0.9, 0.85), UDim2.fromScale(0.05, 0.08), C.White, true)
	end

	return holder
end

export type ArcadeButtonOpts = {
	parent: Instance,
	text: string,
	color: Color3?,
	size: UDim2,
	pos: UDim2?,
	radius: number?,
	textColor: Color3?,
	iconKind: string?,
	pill: boolean?,
	onClickSfx: (() -> ())?,
}

function UIComponents.CreateArcadeButton(opts: ArcadeButtonOpts): TextButton
	local bgColor = opts.color or C.Blue
	local btn = Instance.new("TextButton")
	btn.Size = opts.size
	btn.Position = opts.pos or UDim2.new()
	btn.BackgroundColor3 = C.White
	btn.AutoButtonColor = false
	btn.Font = UITheme.Fonts.Display
	btn.Text = ""
	btn.ClipsDescendants = false
	btn.Parent = opts.parent
	UIComponents.AddCorner(btn, opts.radius or UITheme.Radii.Medium)
	UIComponents.AddStroke(btn, 2.5, C.Ink)

	-- Gradiente vertical vivo (arriba luminoso, abajo intenso)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, bgColor:Lerp(C.White, 0.22)),
		ColorSequenceKeypoint.new(0.55, bgColor),
		ColorSequenceKeypoint.new(1, UITheme.Darken(bgColor, 0.82)),
	})
	grad.Parent = btn

	-- Brillo superior sutil estilo cartoon
	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.Size = UDim2.new(1, -12, 0.26, 0)
	gloss.Position = UDim2.new(0, 6, 0, 3)
	gloss.BackgroundColor3 = C.White
	gloss.BackgroundTransparency = 0.72
	gloss.BorderSizePixel = 0
	gloss.ZIndex = btn.ZIndex + 1
	gloss.Parent = btn
	UIComponents.AddCorner(gloss, 999)

	-- Borde inferior sombreado tipo 3D
	local lip = Instance.new("Frame")
	lip.Name = "BottomLip"
	lip.Size = UDim2.new(1, 0, 0, 4)
	lip.Position = UDim2.new(0, 0, 1, -4)
	lip.BackgroundColor3 = UITheme.Darken(bgColor, 0.6)
	lip.BorderSizePixel = 0
	lip.ZIndex = btn.ZIndex + 1
	lip.Parent = btn
	UIComponents.AddCorner(lip, 6)

	if opts.pill then
		if opts.iconKind then
			local badge = Instance.new("Frame")
			badge.Size = UDim2.fromOffset(30, 30)
			badge.Position = UDim2.new(0, 7, 0.5, -15)
			badge.BackgroundColor3 = C.DarkBg
			badge.BackgroundTransparency = 0.15
			badge.ZIndex = btn.ZIndex + 2
			badge.Parent = btn
			UIComponents.AddCorner(badge, 999)
			local icon = UIComponents.CreateBadgeIcon(badge, opts.iconKind, UDim2.fromScale(0.76, 0.76), UDim2.fromScale(0.12, 0.12))
			icon.ZIndex = badge.ZIndex + 1
		end
		local xOff = if opts.iconKind then 42 else 10
		local lbl = UIComponents.AddText(btn, opts.text, UDim2.new(1, -(xOff + 8), 1, -10), UDim2.new(0, xOff, 0, 3), opts.textColor or C.White, opts.textColor == nil)
		lbl.Name = "Label"
		lbl.TextXAlignment = if opts.iconKind then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
		lbl.ZIndex = btn.ZIndex + 2
		local tc = Instance.new("UITextSizeConstraint")
		tc.MaxTextSize = 16
		tc.Parent = lbl
	elseif opts.iconKind then
		local icon = UIComponents.CreateBadgeIcon(btn, opts.iconKind, UDim2.new(0.62, 0, 0.44, 0), UDim2.new(0.5, 0, 0.12, 0))
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.ZIndex = btn.ZIndex + 2
		local lbl = UIComponents.AddText(btn, opts.text, UDim2.new(1, -10, 0.32, 0), UDim2.new(0, 5, 0.58, 0), opts.textColor or C.White, true)
		lbl.Name = "Label"
		lbl.ZIndex = btn.ZIndex + 2
		local tc = Instance.new("UITextSizeConstraint")
		tc.MaxTextSize = 15
		tc.Parent = lbl
	else
		local lbl = UIComponents.AddText(btn, opts.text, UDim2.new(1, -12, 1, -10), UDim2.new(0, 6, 0, 3), opts.textColor or C.White, true)
		lbl.Name = "Label"
		lbl.ZIndex = btn.ZIndex + 2
		local tc = Instance.new("UITextSizeConstraint")
		tc.MaxTextSize = 16
		tc.Parent = lbl
	end

	UIAnimator.BindButton(btn, opts.onClickSfx)
	return btn
end

function UIComponents.CreateModal(parent: Instance, title: string, accentColor: Color3, maxW: number, maxH: number, onCloseSfx: (() -> ())?): (Frame, Frame, Frame)
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.new(0, 0, 0)
	back.BackgroundTransparency = 0.45
	back.Visible = false
	back.ZIndex = 30
	back.Parent = parent

	local box = Instance.new("Frame")
	box.Name = "ModalBox"
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromScale(0.9, 0.84)
	box.BackgroundColor3 = C.LightPanel
	box.ZIndex = 31
	box.Parent = back
	UIComponents.AddCorner(box, UITheme.Radii.Large)
	UIComponents.AddStroke(box, UITheme.Strokes.Thick, C.Ink)

	local sc = Instance.new("UISizeConstraint")
	sc.MaxSize = Vector2.new(maxW, maxH)
	sc.MinSize = Vector2.new(280, 260)
	sc.Parent = box

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 52)
	header.BackgroundColor3 = accentColor
	header.ZIndex = 32
	header.Parent = box
	UIComponents.AddCorner(header, UITheme.Radii.Large)
	UIComponents.AddStroke(header, UITheme.Strokes.Normal, C.Ink)

	local titleLbl = UIComponents.AddText(header, title, UDim2.new(1, -64, 1, -8), UDim2.new(0, 14, 0, 4), C.White, true)
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.ZIndex = 33

	local closeBtn = UIComponents.CreateArcadeButton({
		parent = header,
		text = "X",
		color = C.Coral,
		size = UDim2.fromOffset(40, 40),
		pos = UDim2.new(1, -46, 0.5, -20),
		radius = 12,
		onClickSfx = onCloseSfx,
	})
	closeBtn.ZIndex = 34
	closeBtn.Activated:Connect(function()
		UIAnimator.CloseModal(back, box)
	end)

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Size = UDim2.new(1, -20, 1, -64)
	body.Position = UDim2.new(0, 10, 0, 58)
	body.ZIndex = 32
	body.Parent = box

	return back, box, body
end

return UIComponents
