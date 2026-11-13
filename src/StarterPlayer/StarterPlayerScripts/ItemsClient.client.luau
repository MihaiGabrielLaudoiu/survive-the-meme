--!strict
-- Ventanas de Objetos (comprar / equipar hasta 3) y Ruleta diaria. Botones en el lateral de SYM_Juice.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local SYM = ReplicatedStorage:WaitForChild("SYM")
local ItemCatalog = require(SYM:WaitForChild("ItemCatalog"))
local AudioCatalog = require(SYM:WaitForChild("AudioCatalog"))
local ItemAction = SYM:WaitForChild("Events"):WaitForChild("ItemAction") :: RemoteFunction

local UIFolder = SYM:WaitForChild("UI")
local UITheme = require(UIFolder:WaitForChild("UITheme"))
local UIComponents = require(UIFolder:WaitForChild("UIComponents"))
local UIAnimator = require(UIFolder:WaitForChild("UIAnimator"))
local C = UITheme.Colors

local FONT = UITheme.Fonts.Display
local INK = C.Ink
local PAPER = C.LightPanel

local juice = player:WaitForChild("PlayerGui"):WaitForChild("SYM_Juice")
local side = juice:WaitForChild("SideButtons")

------------------------------------------------------------------ piezas de interfaz
local function corner(p: Instance, r: number)
	UIComponents.AddCorner(p, r)
end

local function stroke(p: Instance, t: number)
	UIComponents.AddStroke(p, t, INK)
end

local function text(parent: Instance, str: string, size: UDim2, pos: UDim2, color: Color3?, outline: boolean?): TextLabel
	return UIComponents.AddText(parent, str, size, pos, color or INK, outline == true, FONT)
end

local function sound(id: string?, volume: number, pitch: number?)
	if not id or id == "" or UITheme.Settings.Muted then return end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume * (UITheme.Settings.SfxVolume / 0.75)
	s.PlaybackSpeed = pitch or 1
	s.Parent = SoundService
	s:Play()
	task.delay(3, function() s:Destroy() end)
end

local function clickSfx()
	sound(AudioCatalog.Tick, 0.45)
end

local function button(parent: Instance, str: string, color: Color3, size: UDim2, pos: UDim2): TextButton
	return UIComponents.CreateArcadeButton({
		parent = parent,
		text = str,
		color = color,
		size = size,
		pos = pos,
		onClickSfx = clickSfx,
	})
end

-- Vista 3D del objeto, girando
local spinning: { [ViewportFrame]: Model } = {}
local function preview(parent: Instance, id: string, size: UDim2, pos: UDim2): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Size = size
	vp.Position = pos
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(200, 200, 200)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.Parent = parent
	local model = ItemCatalog.BuildModel(id)
	model.Parent = vp
	local cf, ext = model:GetBoundingBox()
	model:PivotTo(model:GetPivot() * CFrame.new(-model:GetPivot():PointToObjectSpace(cf.Position)) * CFrame.Angles(0.25, 0.55, -0.45))
	local cam = Instance.new("Camera")
	local dist = math.max(ext.X, ext.Y, ext.Z) * 0.72 + 0.35
	cam.CFrame = CFrame.lookAt(Vector3.new(0, dist * 0.22, dist), Vector3.zero)
	cam.Parent = vp
	vp.CurrentCamera = cam
	spinning[vp] = model
	vp.Destroying:Once(function() spinning[vp] = nil end)
	return vp
end
local function isAncestorVisible(inst: Instance): boolean
	local cur: Instance? = inst
	while cur do
		if cur:IsA("GuiObject") and not cur.Visible then return false end
		cur = cur.Parent
	end
	return true
end
RunService.RenderStepped:Connect(function(dt)
	for vp, model in pairs(spinning) do
		if isAncestorVisible(vp) then
			model:PivotTo(model:GetPivot() * CFrame.Angles(0, dt * 1.2, 0))
		end
	end
end)

local modalBoxes: { [Frame]: Frame } = {}
local function modal(title: string, w: number, h: number): (Frame, Frame, TextLabel)
	local accent = if title == "OBJETOS" then C.Orange else C.Purple
	local back, box, outerBody = UIComponents.CreateModal(juice, title, accent, w, h, clickSfx)
	modalBoxes[back] = box
	local info = text(outerBody, "", UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 0), C.MutedText)
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.ZIndex = 33
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(0, 30)
	body.Size = UDim2.new(1, 0, 1, -34)
	body.ZIndex = 33
	body.Parent = outerBody
	return back, body, info
end

------------------------------------------------------------------ estado
local state: any = nil
local refreshObjects: () -> () = function() end
local refreshSpin: () -> () = function() end

-- Monedas en vivo (el estado del servidor solo se pide al abrir ventanas)
local function coinsNow(): number
	local ls = player:FindFirstChild("leaderstats")
	local c = ls and ls:FindFirstChild("Coins") :: IntValue?
	return if c then c.Value else 0
end

local function call(action: string, arg: string?): (boolean, string)
	local ok, success, msg, newState = pcall(function() return ItemAction:InvokeServer(action, arg) end)
	if not ok then return false, "Sin conexión, prueba otra vez" end
	if newState then state = newState end
	refreshObjects()
	refreshSpin()
	return success, msg
end

------------------------------------------------------------------ ventana de objetos
local objBack, objBody, objInfo = modal("OBJETOS", 760, 520)
local grid = Instance.new("ScrollingFrame")
grid.Size = UDim2.fromScale(1, 1)
grid.BackgroundTransparency = 1
grid.ScrollBarThickness = 6
grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
grid.CanvasSize = UDim2.new()
grid.Parent = objBody
local gl = Instance.new("UIGridLayout")
gl.CellSize = UDim2.fromOffset(170, 220)
gl.CellPadding = UDim2.fromOffset(12, 12)
gl.Parent = grid

local cards: { [string]: { status: TextLabel, action: TextButton } } = {}
for _, item in ipairs(ItemCatalog.Items) do
	local card = Instance.new("Frame")
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	card.Parent = grid
	corner(card, 14)
	stroke(card, 3)
	local band = Instance.new("Frame")
	band.Size = UDim2.new(1, 0, 0, 8)
	band.BackgroundColor3 = ItemCatalog.RarityColors[item.rarity] or Color3.new(1, 1, 1)
	band.BorderSizePixel = 0
	band.Parent = card
	corner(band, 4)
	preview(card, item.id, UDim2.new(1, 0, 0, 96), UDim2.fromOffset(0, 10))
	text(card, item.name, UDim2.new(1, -12, 0, 24), UDim2.fromOffset(6, 104))
	local desc = text(card, item.desc .. " · " .. item.uses .. " usos", UDim2.new(1, -12, 0, 30), UDim2.fromOffset(6, 128), Color3.fromRGB(110, 90, 70))
	desc.TextWrapped = true
	local status = text(card, item.rarity, UDim2.new(1, -12, 0, 16), UDim2.fromOffset(6, 158), ItemCatalog.RarityColors[item.rarity])
	local action = button(card, "", Color3.fromRGB(80, 200, 90), UDim2.new(1, -16, 0, 38), UDim2.new(0, 8, 1, -46))
	action.MouseButton1Click:Connect(function()
		if not state then return end
		local owned = state.owned[item.id]
		local equipped = table.find(state.loadout, item.id) ~= nil
		local ok, msg
		if not owned then
			ok, msg = call("buy", item.id)
		elseif equipped then
			ok, msg = call("unequip", item.id)
		else
			ok, msg = call("equip", item.id)
		end
		if msg ~= "" then objInfo.Text = msg end
		if ok then sound(AudioCatalog.Tick, 0.5) end
	end)
	cards[item.id] = { status = status, action = action }
end

refreshObjects = function()
	if not state then return end
	objInfo.Text = string.format("Llevas %d de %d objetos a la ronda · %d monedas", #state.loadout, ItemCatalog.MaxLoadout, coinsNow())
	for _, item in ipairs(ItemCatalog.Items) do
		local c = cards[item.id]
		local owned = state.owned[item.id]
		local equipped = table.find(state.loadout, item.id) ~= nil
		if not owned then
			c.action.Text = "Comprar " .. item.price
			c.action.BackgroundColor3 = if coinsNow() >= item.price then Color3.fromRGB(255, 180, 40) else Color3.fromRGB(170, 160, 150)
		elseif equipped then
			c.action.Text = "Equipado"
			c.action.BackgroundColor3 = Color3.fromRGB(80, 200, 90)
		else
			c.action.Text = "Equipar"
			c.action.BackgroundColor3 = Color3.fromRGB(60, 150, 255)
		end
	end
end

------------------------------------------------------------------ ruleta diaria
local spinBack, spinBody, spinInfo = modal("RULETA Y CAJAS", 760, 500)
local window = Instance.new("Frame")
window.Size = UDim2.new(1, 0, 0, 170)
window.BackgroundColor3 = Color3.fromRGB(60, 45, 40)
window.ClipsDescendants = true
window.Parent = spinBody
corner(window, 14)
stroke(window, 3)
local strip = Instance.new("Frame")
strip.BackgroundTransparency = 1
strip.Size = UDim2.new(0, 0, 1, 0)
strip.Parent = window
local marker = Instance.new("Frame")
marker.AnchorPoint = Vector2.new(0.5, 0)
marker.Position = UDim2.fromScale(0.5, 0)
marker.Size = UDim2.new(0, 6, 1, 0)
marker.BackgroundColor3 = Color3.fromRGB(255, 220, 60)
marker.BorderSizePixel = 0
marker.ZIndex = 5
marker.Parent = window

local CARD_W, CARD_GAP = 130, 10
-- flat = tarjeta del carrete sin vista 3D: solo la tarjeta final lleva ViewportFrame (38 a la vez hacían ir mal la ruleta)
local function prizeCard(kind: string, id: string?, coins: number, flat: boolean?): Frame
	local f = Instance.new("Frame")
	f.Size = UDim2.new(0, CARD_W, 1, -20)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(f, 12)
	local item = id and ItemCatalog.Get(id)
	if (kind == "item" or kind == "duplicate") and item then
		f.BackgroundColor3 = ItemCatalog.RarityColors[item.rarity] or Color3.new(1, 1, 1)
		if flat then
			text(f, item.name, UDim2.new(1, -8, 0.6, 0), UDim2.new(0, 4, 0.2, 0), Color3.new(1, 1, 1), true)
		else
			preview(f, item.id, UDim2.new(1, 0, 0.7, 0), UDim2.new())
			text(f, item.name, UDim2.new(1, -8, 0.25, 0), UDim2.new(0, 4, 0.72, 0), Color3.new(1, 1, 1), true)
		end
	else
		f.BackgroundColor3 = Color3.fromRGB(255, 205, 60)
		text(f, "+" .. coins, UDim2.new(1, -8, 0.5, 0), UDim2.new(0, 4, 0.15, 0), Color3.new(1, 1, 1), true)
		text(f, "monedas", UDim2.new(1, -8, 0.22, 0), UDim2.new(0, 4, 0.68, 0), INK)
	end
	return f
end

-- Caja elegida en la ventana: la diaria gratis o una de pago con monedas
local selected: ItemCatalog.Case = ItemCatalog.DailyCase

local function randomCard(): Frame
	local total = 0
	for _, p in ipairs(selected.prizes) do total += p.weight end
	local r = math.random() * total
	for _, p in ipairs(selected.prizes) do
		r -= p.weight
		if r <= 0 then
			return if p.item then prizeCard("item", p.item, 0, true) else prizeCard("coins", nil, p.coins or 0, true)
		end
	end
	return prizeCard("coins", nil, 50, true)
end

local function buildStrip(final: Frame?, finalIndex: number)
	strip:ClearAllChildren()
	for i = 1, finalIndex + 4 do
		local card = if i == finalIndex and final then final else randomCard()
		card.Position = UDim2.new(0, (i - 1) * (CARD_W + CARD_GAP), 0, 10)
		card.Parent = strip
	end
	strip.Position = UDim2.new(0, 0, 0, 0)
end
buildStrip(nil, 6)

-- Selector de caja y probabilidades
local tabs = Instance.new("Frame")
tabs.BackgroundTransparency = 1
tabs.Size = UDim2.new(1, 0, 0, 44)
tabs.Position = UDim2.fromOffset(0, 180)
tabs.Parent = spinBody
local tl = Instance.new("UIListLayout")
tl.FillDirection = Enum.FillDirection.Horizontal
tl.Padding = UDim.new(0, 8)
tl.Parent = tabs
local oddsLabel = text(spinBody, "", UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 302), Color3.fromRGB(110, 90, 70))
oddsLabel.TextWrapped = true

local spinBtn = button(spinBody, "GIRAR", Color3.fromRGB(80, 200, 90), UDim2.new(0.5, 0, 0, 56), UDim2.new(0.25, 0, 0, 232))
local result = text(spinBody, "", UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 330), INK)
local spinningNow = false


local tabButtons: { [string]: TextButton } = {}
local function selectCase(case: ItemCatalog.Case)
	if spinningNow then return end
	selected = case
	for id, b in pairs(tabButtons) do
		local stroke = b:FindFirstChildOfClass("UIStroke")
		if stroke then stroke.Thickness = if id == case.id then 5 else 2 end
	end
	local parts = {}
	for _, o in ipairs(ItemCatalog.Odds(case)) do
		table.insert(parts, o.label .. " " .. o.percent .. "%")
	end
	oddsLabel.Text = "Probabilidades: " .. table.concat(parts, " · ")
	buildStrip(nil, 6)
end
for _, case in ipairs({ ItemCatalog.DailyCase, table.unpack(ItemCatalog.Cases) }) do
	local label = if case.price > 0 then case.name .. " · " .. case.price else "Diaria gratis"
	local b = button(tabs, label, case.color, UDim2.new(0.32, 0, 1, 0), UDim2.new())
	b.MouseButton1Click:Connect(function() selectCase(case) end)
	tabButtons[case.id] = b
end

local function formatWait(s: number): string
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	return if h > 0 then string.format("%dh %02dm", h, m) else string.format("%dm %02ds", m, s % 60)
end

local spinReadyAt = 0
refreshSpin = function()
	if not state then return end
	spinReadyAt = os.clock() + state.spinIn
end
task.spawn(function()
	while true do
		local left = math.max(0, math.floor(spinReadyAt - os.clock()))
		if not spinningNow and state then
			if selected.price > 0 then
				local enough = coinsNow() >= selected.price
				spinBtn.Text = "ABRIR · " .. selected.price .. " monedas"
				spinBtn.BackgroundColor3 = if enough then selected.color else Color3.fromRGB(170, 160, 150)
				spinInfo.Text = "Abre cajas con las monedas que ganas jugando"
			elseif left <= 0 then
				spinBtn.Text = "GIRAR GRATIS"
				spinBtn.BackgroundColor3 = Color3.fromRGB(80, 200, 90)
				spinInfo.Text = "Una tirada gratis cada día: monedas u objetos"
			else
				spinBtn.Text = "Vuelve en " .. formatWait(left)
				spinBtn.BackgroundColor3 = Color3.fromRGB(170, 160, 150)
			end
		end
		task.wait(0.5)
	end
end)

-- Confeti propio de la ventana (sin depender de otros scripts)
local function burst(color: Color3)
	for _ = 1, 40 do
		local c = Instance.new("Frame")
		c.Size = UDim2.fromOffset(math.random(8, 14), math.random(10, 18))
		c.Position = UDim2.fromScale(0.5, 0.4)
		c.BackgroundColor3 = if math.random() < 0.5 then color else Color3.fromRGB(255, 220, 60)
		c.BorderSizePixel = 0
		c.Rotation = math.random(0, 360)
		c.ZIndex = 50
		c.Parent = spinBack
		local a = math.random() * math.pi * 2
		local d = math.random(150, 380)
		TweenService:Create(c, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, math.cos(a) * d, 0.4, math.sin(a) * d),
			Rotation = c.Rotation + math.random(-360, 360),
			BackgroundTransparency = 1,
		}):Play()
		task.delay(1.2, function() c:Destroy() end)
	end
end

spinBtn.MouseButton1Click:Connect(function()
	if spinningNow or not state then return end
	local case = selected
	if case.price <= 0 and spinReadyAt - os.clock() > 0 then return end
	if case.price > 0 and coinsNow() < case.price then
		result.Text = "Te faltan monedas: ¡sobrevive rondas para ganar más!"
		return
	end
	spinningNow = true
	spinBtn.Text = "..."
	result.Text = ""
	local ok, msg
	if case.price > 0 then
		ok, msg = call("open", case.id)
	else
		ok, msg = call("spin")
	end
	if not ok then
		result.Text = msg or "No se pudo girar, prueba otra vez"
		spinningNow = false
		return
	end
	local kind, id, coins = string.match(msg or "", "^(%w+)|(%w*)|(%d+)$")
	-- respuesta rara del servidor: que la ruleta no se quede bloqueada para siempre
	id = id or ""
	coins = coins or "0"
	local card = prizeCard(kind or "coins", if id ~= "" then id else nil, tonumber(coins) or 0)
	local finalIndex = 34
	buildStrip(card, finalIndex)
	local center = window.AbsoluteSize.X / 2
	local startX = 0
	local targetX = -((finalIndex - 1) * (CARD_W + CARD_GAP) + CARD_W / 2 - center) + math.random(-40, 40)
	local tween = TweenService:Create(strip, TweenInfo.new(5.5, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = UDim2.new(0, targetX, 0, 0) })
	-- clic al pasar cada tarjeta; sube de tono según frena para crear tensión
	local lastSlot = 0
	local conn = RunService.RenderStepped:Connect(function()
		local x = strip.Position.X.Offset
		local slot = math.floor((-x + center) / (CARD_W + CARD_GAP))
		if slot ~= lastSlot then
			lastSlot = slot
			local progress = math.clamp((x - startX) / (targetX - startX), 0, 1)
			sound(AudioCatalog.Tick, 0.3 + progress * 0.3, 1 + progress * 0.7)
		end
	end)
	tween:Play()
	tween.Completed:Wait()
	conn:Disconnect()

	local item = id ~= "" and ItemCatalog.Get(id :: string)
	local rarityColor = if item then (ItemCatalog.RarityColors[item.rarity] or Color3.new(1, 1, 1)) else Color3.fromRGB(255, 205, 60)
	if kind == "item" and item then
		result.Text = "¡Te ha tocado " .. item.name .. "!"
	elseif kind == "duplicate" and item then
		result.Text = item.name .. " ya era tuyo: +" .. coins .. " monedas"
	else
		result.Text = "¡+" .. coins .. " monedas!"
	end
	-- destello del color de la rareza y sonido según lo bueno que sea
	local glow = Instance.new("Frame")
	glow.Size = UDim2.fromScale(1, 1)
	glow.BackgroundColor3 = rarityColor
	glow.BackgroundTransparency = 0.2
	glow.ZIndex = 4
	glow.Parent = window
	TweenService:Create(glow, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
	task.delay(0.9, function() glow:Destroy() end)
	local epic = item and item.rarity == "Épico" and kind == "item"
	sound(if epic then AudioCatalog.SummonAnnounce else AudioCatalog.PowerUp, 0.8)
	burst(rarityColor)
	local scale = Instance.new("UIScale")
	scale.Scale = if epic then 1.5 else 1.3
	scale.Parent = card
	TweenService:Create(scale, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1.08 }):Play()
	spinningNow = false
end)

selectCase(ItemCatalog.DailyCase)

------------------------------------------------------------------ botones del lateral
local function sideButton(labelText: string, color: Color3, previewId: string?): TextButton
	local b = UIComponents.CreateArcadeButton({
		parent = side,
		text = "",
		color = color,
		size = UDim2.fromOffset(130, 44),
		onClickSfx = clickSfx,
	})
	if previewId then
		local badge = Instance.new("Frame")
		badge.Size = UDim2.fromOffset(30, 30)
		badge.Position = UDim2.new(0, 7, 0.5, -15)
		badge.BackgroundColor3 = C.DarkBg
		badge.BackgroundTransparency = 0.15
		badge.ZIndex = b.ZIndex + 2
		badge.Parent = b
		corner(badge, 999)
		local vp = preview(badge, previewId, UDim2.fromScale(1.15, 1.15), UDim2.fromScale(-0.075, -0.075))
		vp.ZIndex = badge.ZIndex + 1
	end
	local xOff = if previewId then 42 else 10
	local lbl = text(b, labelText, UDim2.new(1, -(xOff + 8), 1, -10), UDim2.new(0, xOff, 0, 3), C.White, true)
	lbl.TextXAlignment = if previewId then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	lbl.ZIndex = b.ZIndex + 2
	local tc = Instance.new("UITextSizeConstraint")
	tc.MaxTextSize = 16
	tc.Parent = lbl
	return b
end

local objBtn = sideButton("Objetos", C.Orange, "espada")
objBtn.LayoutOrder = -2
objBtn.MouseButton1Click:Connect(function()
	call("state")
	UIAnimator.OpenModal(objBack, modalBoxes[objBack])
end)
local spinSide = sideButton("Ruleta", C.Purple, "varita")
spinSide.LayoutOrder = -1
spinSide.MouseButton1Click:Connect(function()
	call("state")
	UIAnimator.OpenModal(spinBack, modalBoxes[spinBack])
end)

task.delay(3, function() call("state") end)
