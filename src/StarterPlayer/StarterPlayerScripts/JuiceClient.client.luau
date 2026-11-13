--!strict
-- Sensación de juego: monedas que saltan, golpes que se notan, "¡CASI!", confeti, rachas,
-- y los botones de Códigos, tienda de Robux y Revivir. Interfaz propia (SYM_Juice) para no tocar SYM_UI.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local SYM = ReplicatedStorage:WaitForChild("SYM")
local Events = SYM:WaitForChild("Events")
local AudioCatalog = require(SYM:WaitForChild("AudioCatalog"))
local Monetization = require(SYM:WaitForChild("Monetization"))

local UIFolder = SYM:WaitForChild("UI")
local UITheme = require(UIFolder:WaitForChild("UITheme"))
local UIComponents = require(UIFolder:WaitForChild("UIComponents"))
local UIAnimator = require(UIFolder:WaitForChild("UIAnimator"))
local C = UITheme.Colors

local CoinsAwarded = Events:WaitForChild("CoinsAwarded") :: RemoteEvent
local PlayerDamaged = Events:WaitForChild("PlayerDamaged") :: RemoteEvent
local MemeAnnounced = Events:WaitForChild("MemeAnnounced") :: RemoteEvent
local RoundStateChanged = Events:WaitForChild("RoundStateChanged") :: RemoteEvent
local RedeemCode = Events:WaitForChild("RedeemCode") :: RemoteFunction

local FONT = UITheme.Fonts.Display
local INK = C.Ink

------------------------------------------------------------------ utilidades de interfaz
local gui = Instance.new("ScreenGui")
gui.Name = "SYM_Juice"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 15
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent: Instance, r: number)
	UIComponents.AddCorner(parent, r)
end

local function stroke(parent: Instance, thickness: number, color: Color3?)
	UIComponents.AddStroke(parent, thickness, color)
end

local function label(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3?): TextLabel
	return UIComponents.AddText(parent, text, size, pos, color or C.White, true, FONT)
end

local function sound(id: string?, volume: number)
	if not id or id == "" or UITheme.Settings.Muted then return end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume * (UITheme.Settings.SfxVolume / 0.75)
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function() s:Destroy() end)
	task.delay(6, function() if s.Parent then s:Destroy() end end)
end

local function clickSfx()
	sound(AudioCatalog.Tick, 0.45)
end

local function button(parent: Instance, text: string, color: Color3, size: UDim2, pos: UDim2): TextButton
	return UIComponents.CreateArcadeButton({
		parent = parent,
		text = text,
		color = color,
		size = size,
		pos = pos,
		onClickSfx = clickSfx,
	})
end

local function pop(inst: GuiObject, scale: number)
	UIAnimator.Pop(inst, scale)
end

------------------------------------------------------------------ contador de monedas y racha
local hudBottomLeft = Instance.new("Frame")
hudBottomLeft.Name = "CoinsAndStreak"
hudBottomLeft.Size = UDim2.fromOffset(290, 48)
hudBottomLeft.Position = UDim2.new(0, 14, 1, -62)
hudBottomLeft.BackgroundTransparency = 1
hudBottomLeft.Parent = gui

local coinBox = Instance.new("Frame")
coinBox.Name = "CoinPill"
coinBox.Size = UDim2.fromOffset(168, 46)
coinBox.BackgroundColor3 = C.DarkBg
coinBox.Parent = hudBottomLeft
corner(coinBox, 14)
stroke(coinBox, 3, INK)
UIComponents.CreateBadgeIcon(coinBox, "coin", UDim2.fromOffset(32, 32), UDim2.fromOffset(8, 7))
local coinText = label(coinBox, "0", UDim2.new(1, -50, 0, 34), UDim2.fromOffset(44, 6), C.Yellow)
coinText.TextXAlignment = Enum.TextXAlignment.Left

local streakPill = Instance.new("Frame")
streakPill.Name = "StreakPill"
streakPill.Size = UDim2.fromOffset(108, 42)
streakPill.Position = UDim2.fromOffset(176, 2)
streakPill.BackgroundColor3 = C.DarkBg
streakPill.Visible = false
streakPill.Parent = hudBottomLeft
corner(streakPill, 14)
stroke(streakPill, 3, C.Orange)
local streakText = label(streakPill, "RACHA 0", UDim2.new(1, -12, 1, -6), UDim2.fromOffset(6, 3), C.Orange)

local function formatNumber(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	return (out:gsub("^%.", ""))
end

local shownCoins = 0
local function bindCoins()
	local ls = player:WaitForChild("leaderstats", 30)
	local coins = ls and ls:WaitForChild("Coins", 30) :: IntValue?
	if not coins then return end
	local function update()
		local target = coins.Value
		local from = shownCoins
		shownCoins = target
		if target > from then pop(coinText, 1.25) end
		-- cuenta rápida hacia el valor nuevo
		local steps = 12
		for i = 1, steps do
			coinText.Text = formatNumber(from + (target - from) * i / steps)
			task.wait(0.02)
		end
		coinText.Text = formatNumber(target)
	end
	coins.Changed:Connect(function() task.spawn(update) end)
	shownCoins = coins.Value
	coinText.Text = formatNumber(coins.Value)
end
task.spawn(bindCoins)

------------------------------------------------------------------ textos flotantes
local floatCount = 0
local function floatText(text: string, color: Color3, anchor: UDim2?)
	floatCount += 1
	local slot = floatCount % 4
	local t = label(gui, text, UDim2.fromOffset(300, 40), anchor or UDim2.new(0, 20, 1, -120 - slot * 34), color)
	t.TextXAlignment = Enum.TextXAlignment.Left
	pop(t, 1.6)
	local goal = { Position = t.Position - UDim2.fromOffset(0, 70), TextTransparency = 1, TextStrokeTransparency = 1 }
	TweenService:Create(t, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.6), goal):Play()
	task.delay(2.4, function() t:Destroy() end)
end

local function bigText(text: string, color: Color3)
	local t = label(gui, text, UDim2.new(0.6, 0, 0, 70), UDim2.new(0.2, 0, 0.3, 0), color)
	pop(t, 2)
	TweenService:Create(t, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.7), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.6, function() t:Destroy() end)
end

CoinsAwarded.OnClientEvent:Connect(function(amount: number, reason: string)
	floatText("+" .. amount .. " 🪙  " .. reason, Color3.fromRGB(255, 225, 70))
	sound(AudioCatalog.PowerUp, 0.35)
end)

local function updateStreakPill()
	local streak = player:GetAttribute("SYM_Streak")
	if type(streak) == "number" and streak > 0 then
		streakPill.Visible = true
		streakText.Text = "RACHA " .. tostring(streak)
		if streak > 1 then
			UIAnimator.Pop(streakPill, 1.18)
			bigText("¡RACHA x" .. streak .. "!", C.Orange)
		end
	else
		streakPill.Visible = false
	end
end
player:GetAttributeChangedSignal("SYM_Streak"):Connect(updateStreakPill)
updateStreakPill()

------------------------------------------------------------------ golpes: sacudida y destello
local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.fromRGB(255, 40, 40)
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.ZIndex = 0
flash.Parent = gui
local vignette = Instance.new("UIGradient")
vignette.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.25, 0.9),
	NumberSequenceKeypoint.new(0.75, 0.9),
	NumberSequenceKeypoint.new(1, 0),
})
vignette.Parent = flash

local function screenFlash(color: Color3, strength: number, gradient: boolean)
	flash.BackgroundColor3 = color
	vignette.Enabled = gradient
	flash.BackgroundTransparency = 1 - strength
	TweenService:Create(flash, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
end

local shakeUntil, shakePower = 0, 0
local function shake(power: number, seconds: number)
	shakePower = math.max(shakePower, power)
	shakeUntil = math.max(shakeUntil, os.clock() + seconds)
end
RunService:BindToRenderStep("SYM_Shake", Enum.RenderPriority.Camera.Value + 1, function()
	local left = shakeUntil - os.clock()
	if left <= 0 then
		shakePower = 0
		return
	end
	local p = shakePower * math.min(1, left * 4)
	local cam = workspace.CurrentCamera
	cam.CFrame *= CFrame.Angles(math.rad((math.random() - 0.5) * p), math.rad((math.random() - 0.5) * p), 0)
end)

PlayerDamaged.OnClientEvent:Connect(function(_hp: number, maxHp: number, damage: number)
	if damage > 0 then
		local strength = math.clamp(damage / math.max(maxHp, 1), 0.15, 0.6)
		screenFlash(Color3.fromRGB(255, 40, 40), strength, true)
		shake(1.5 + strength * 4, 0.3)
	end
end)

------------------------------------------------------------------ invocación: destello y zoom
MemeAnnounced.OnClientEvent:Connect(function()
	screenFlash(Color3.new(1, 1, 1), 0.55, false)
	shake(1.2, 0.25)
	local cam = workspace.CurrentCamera
	local base = cam.FieldOfView
	cam.FieldOfView = base + 12
	TweenService:Create(cam, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { FieldOfView = base }):Play()
end)

------------------------------------------------------------------ "¡CASI!" al esquivar por poco
local lastNearMiss = 0
local function watchTelegraph(part: Instance)
	if part.Name ~= "SYM_Telegraph" or not part:IsA("BasePart") then return end
	local center = part.Position
	local radius = part.Size.Y / 2
	part.Destroying:Once(function()
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then return end
		local d = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(center.X, 0, center.Z)).Magnitude
		if d > radius and d <= radius + 6 and os.clock() - lastNearMiss > 1.5 then
			lastNearMiss = os.clock()
			bigText("😮 ¡CASI!", Color3.fromRGB(120, 230, 255))
			sound(AudioCatalog.DashWhoosh, 0.6)
		end
	end)
end
workspace.ChildAdded:Connect(watchTelegraph)

------------------------------------------------------------------ recogibles (monedas, bobinas, botiquines) que giran y flotan
local CollectionService = game:GetService("CollectionService")
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for _, m in ipairs(CollectionService:GetTagged("SYM_Pickup")) do
		local baseY = m:GetAttribute("BaseY")
		if m:IsA("Model") and m.PrimaryPart and type(baseY) == "number" then
			local pos = m:GetPivot().Position
			local spin = if m:GetAttribute("Coin") then 3 else 1.5
			m:PivotTo(CFrame.new(pos.X, baseY + math.sin(t * 2 + pos.X) * 0.5, pos.Z) * CFrame.Angles(0, t * spin, 0))
		end
	end
end)

------------------------------------------------------------------ confeti al final de ronda
local CONFETTI = { Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 210, 60), Color3.fromRGB(90, 200, 255), Color3.fromRGB(120, 230, 100), Color3.fromRGB(230, 120, 255) }
local function confetti()
	local count = if UITheme.Settings.HighEffects then 65 else 24
	for _ = 1, count do
		local c = Instance.new("Frame")
		c.Size = UDim2.fromOffset(math.random(8, 14), math.random(12, 20))
		c.Position = UDim2.new(math.random(), 0, 0, -30)
		c.BackgroundColor3 = CONFETTI[math.random(#CONFETTI)]
		c.BorderSizePixel = 0
		c.Rotation = math.random(0, 360)
		c.Parent = gui
		local fall = math.random(18, 32) / 10
		TweenService:Create(c, TweenInfo.new(fall, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(c.Position.X.Scale + (math.random() - 0.5) * 0.2, 0, 1.1, 0),
			Rotation = c.Rotation + math.random(-540, 540),
		}):Play()
		task.delay(fall, function() c:Destroy() end)
	end
end

RoundStateChanged.OnClientEvent:Connect(function(state: string, _timer: number, _message: string, outcome: string?)
	if state == "Results" and (outcome == "win" or outcome == "survived") then
		confetti()
	end
end)

------------------------------------------------------------------ ventanas: códigos y tienda
local modalBoxes: { [Frame]: Frame } = {}
local function modal(title: string, accent: Color3?): (Frame, Frame)
	local back, box, body = UIComponents.CreateModal(gui, title, accent or C.Yellow, 460, 360, clickSfx)
	modalBoxes[back] = box
	return back, body
end

local function open(back: Frame)
	local box = modalBoxes[back]
	if box then
		UIAnimator.OpenModal(back, box)
	else
		back.Visible = true
	end
end

-- Códigos
local codesBack, codesBody = modal("CÓDIGOS PROMO", C.Coral)
local codeBox = Instance.new("TextBox")
codeBox.Size = UDim2.new(1, 0, 0, 56)
codeBox.BackgroundColor3 = Color3.new(1, 1, 1)
codeBox.PlaceholderText = "Escribe un código"
codeBox.Text = ""
codeBox.Font = FONT
codeBox.TextScaled = true
codeBox.TextColor3 = INK
codeBox.ClearTextOnFocus = false
codeBox.ZIndex = 23
codeBox.Parent = codesBody
corner(codeBox, 12)
stroke(codeBox, 3)
local codeResult = label(codesBody, "Síguenos para conseguir códigos nuevos", UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, 70), INK)
codeResult.TextStrokeTransparency = 1
codeResult.ZIndex = 23
local redeemBtn = button(codesBody, "CANJEAR", Color3.fromRGB(80, 200, 90), UDim2.new(1, 0, 0, 60), UDim2.fromOffset(0, 120))
redeemBtn.ZIndex = 23
redeemBtn.MouseButton1Click:Connect(function()
	local ok, ok2, msg = pcall(function() return RedeemCode:InvokeServer(codeBox.Text) end)
	if not ok then
		codeResult.Text = "No se pudo canjear, prueba otra vez"
		return
	end
	codeResult.Text = msg or ""
	codeResult.TextColor3 = if ok2 then Color3.fromRGB(40, 150, 50) else Color3.fromRGB(200, 50, 40)
	if ok2 then confetti() end
end)

-- Tienda de Robux: solo lo que ya tiene id
local storeBack, storeBody = modal("TIENDA ROBUX", C.Blue)
local list = Instance.new("ScrollingFrame")
list.Size = UDim2.fromScale(1, 1)
list.BackgroundTransparency = 1
list.ScrollBarThickness = 6
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.ZIndex = 23
list.Parent = storeBody
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 8)
layout.Parent = list

local anyForSale = false
local function storeRow(item: Monetization.Item, isPass: boolean)
	if item.id == 0 then return end
	anyForSale = true
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -10, 0, 64)
	row.BackgroundColor3 = Color3.new(1, 1, 1)
	row.ZIndex = 23
	row.Parent = list
	corner(row, 12)
	stroke(row, 2)
	local name = label(row, item.icon .. " " .. item.name, UDim2.new(0.62, 0, 0, 30), UDim2.fromOffset(10, 4), INK)
	name.TextStrokeTransparency = 1
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.ZIndex = 24
	local desc = label(row, item.desc, UDim2.new(0.62, 0, 0, 22), UDim2.fromOffset(10, 36), Color3.fromRGB(110, 90, 70))
	desc.TextStrokeTransparency = 1
	desc.TextXAlignment = Enum.TextXAlignment.Left
	desc.ZIndex = 24
	local buy = button(row, "R$ " .. item.price, Color3.fromRGB(60, 170, 255), UDim2.new(0.33, 0, 0, 48), UDim2.new(0.65, 0, 0, 8))
	buy.ZIndex = 24
	buy.MouseButton1Click:Connect(function()
		if isPass then
			MarketplaceService:PromptGamePassPurchase(player, item.id)
		else
			MarketplaceService:PromptProductPurchase(player, item.id)
		end
	end)
	if isPass then
		local function refresh()
			if player:GetAttribute("SYM_Pass_" .. item.key) then
				buy.Text = "✔ TUYO"
				buy.BackgroundColor3 = Color3.fromRGB(120, 200, 120)
				buy.Active = false
			end
		end
		player:GetAttributeChangedSignal("SYM_Pass_" .. item.key):Connect(refresh)
		refresh()
	end
end
for _, item in ipairs(Monetization.Passes) do storeRow(item, true) end
for _, item in ipairs(Monetization.Products) do
	if item.key ~= "Revive" then storeRow(item, false) end
end

------------------------------------------------------------------ botones laterales (derecha)
local side = Instance.new("Frame")
side.Name = "SideButtons"
side.BackgroundTransparency = 1
side.AnchorPoint = Vector2.new(1, 0.5)
side.Position = UDim2.new(1, -12, 0.5, 0)
side.Size = UDim2.fromOffset(136, 220)
side.Parent = gui
local sideLayout = Instance.new("UIListLayout")
sideLayout.Padding = UDim.new(0, 8)
sideLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
sideLayout.VerticalAlignment = Enum.VerticalAlignment.Center
sideLayout.Parent = side

local codesBtn = UIComponents.CreateArcadeButton({
	parent = side,
	text = "Códigos",
	color = C.Coral,
	size = UDim2.fromOffset(130, 44),
	iconKind = "ticket",
	pill = true,
	onClickSfx = clickSfx,
})
codesBtn.MouseButton1Click:Connect(function() open(codesBack) end)
if anyForSale then
	local storeBtn = UIComponents.CreateArcadeButton({
		parent = side,
		text = "Tienda",
		color = C.Blue,
		size = UDim2.fromOffset(130, 44),
		iconKind = "gem",
		pill = true,
		onClickSfx = clickSfx,
	})
	storeBtn.MouseButton1Click:Connect(function() open(storeBack) end)
end
local double = Monetization.Find(Monetization.Passes, "key", "DoubleCoins")
if double then
	local x2 = UIComponents.CreateArcadeButton({
		parent = side,
		text = "x2 Monedas",
		color = C.Yellow,
		textColor = INK,
		size = UDim2.fromOffset(130, 44),
		iconKind = "x2",
		pill = true,
		onClickSfx = clickSfx,
	})
	x2.MouseButton1Click:Connect(function() MarketplaceService:PromptGamePassPurchase(player, double.id) end)
	local function hideIfOwned() x2.Visible = not player:GetAttribute("SYM_Pass_DoubleCoins") end
	player:GetAttributeChangedSignal("SYM_Pass_DoubleCoins"):Connect(hideIfOwned)
	hideIfOwned()
end

------------------------------------------------------------------ revivir al caer en mitad de la ronda
local revive = Monetization.Find(Monetization.Products, "key", "Revive")
if revive then
	local reviveBtn = button(gui, "💖 ¡REVIVIR! R$ " .. revive.price, Color3.fromRGB(240, 70, 120), UDim2.fromOffset(300, 70), UDim2.new(0.5, -150, 0.62, 0))
	reviveBtn.Visible = false
	reviveBtn.MouseButton1Click:Connect(function()
		MarketplaceService:PromptProductPurchase(player, revive.id)
	end)
	-- se oculta solo si la compra se completa: si cancela, puede volver a intentarlo
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, purchased)
		if userId == player.UserId and productId == revive.id and purchased then
			reviveBtn.Visible = false
		end
	end)
	local reviveToken = 0
	local function onCharacter(char: Model)
		local hum = char:WaitForChild("Humanoid") :: Humanoid
		hum.Died:Connect(function()
			if SYM:GetAttribute("RoundActive") then
				reviveBtn.Visible = true
				pop(reviveBtn, 1.4)
				-- cada muerte tiene su token: el temporizador de una muerte anterior no oculta el botón nuevo
				reviveToken += 1
				local token = reviveToken
				task.delay(8, function() if reviveToken == token then reviveBtn.Visible = false end end)
			end
		end)
	end
	if player.Character then task.spawn(onCharacter, player.Character) end
	player.CharacterAdded:Connect(onCharacter)
end
