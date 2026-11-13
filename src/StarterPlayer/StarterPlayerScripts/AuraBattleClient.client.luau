--!strict
-- Interfaz de la batalla de aura: VS + cuenta atrás, barras de los dos, botón gigante para pulsar (o ESPACIO/E/tocar)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local SYM = ReplicatedStorage:WaitForChild("SYM")
local AuraEvent = SYM:WaitForChild("Events"):WaitForChild("AuraBattle") :: RemoteEvent
local AudioCatalog = require(SYM:WaitForChild("AudioCatalog"))

local FONT = Enum.Font.FredokaOne
local INK = Color3.fromRGB(40, 25, 15)
local COLORS = { Color3.fromRGB(80, 170, 255), Color3.fromRGB(255, 90, 90) }

local gui = Instance.new("ScreenGui")
gui.Name = "SYM_AuraBattle"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 20
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local function label(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = size
	t.Position = pos
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Font = FONT
	t.Text = text
	t.TextScaled = true
	t.TextColor3 = color
	t.TextStrokeTransparency = 0
	t.TextStrokeColor3 = INK
	t.Parent = parent
	return t
end

local title = label(gui, "⚡ BATALLA DE AURA ⚡", UDim2.new(0.8, 0, 0.09, 0), UDim2.fromScale(0.5, 0.12), Color3.fromRGB(255, 215, 60))
local vs = label(gui, "", UDim2.new(0.9, 0, 0.06, 0), UDim2.fromScale(0.5, 0.2), Color3.new(1, 1, 1))
local big = label(gui, "", UDim2.new(0.5, 0, 0.2, 0), UDim2.fromScale(0.5, 0.45), Color3.new(1, 1, 1))

-- barras de aura
local bars: { { fill: Frame, num: TextLabel, name: TextLabel } } = {}
for i = 1, 2 do
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.new(0.42, 0, 0.05, 0)
	holder.Position = UDim2.fromScale(if i == 1 then 0.27 else 0.73, 0.28)
	holder.BackgroundColor3 = Color3.fromRGB(40, 35, 50)
	holder.Parent = gui
	local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, 12) c.Parent = holder
	local s = Instance.new("UIStroke") s.Thickness = 3 s.Color = INK s.Parent = holder
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0.5, 1)
	fill.AnchorPoint = Vector2.new(if i == 1 then 0 else 1, 0)
	fill.Position = UDim2.fromScale(if i == 1 then 0 else 1, 0)
	fill.BackgroundColor3 = COLORS[i]
	fill.Parent = holder
	local fc = Instance.new("UICorner") fc.CornerRadius = UDim.new(0, 12) fc.Parent = fill
	local num = label(holder, "0", UDim2.fromScale(0.3, 1.2), UDim2.fromScale(0.5, 0.5), Color3.new(1, 1, 1))
	local name = label(holder, "", UDim2.fromScale(1, 0.8), UDim2.fromScale(0.5, -0.6), COLORS[i])
	bars[i] = { fill = fill, num = num, name = name }
end

-- botón gigante (solo para los que luchan)
local press = Instance.new("TextButton")
press.AnchorPoint = Vector2.new(0.5, 0.5)
press.Size = UDim2.fromScale(0.32, 0.18)
press.Position = UDim2.fromScale(0.5, 0.78)
press.BackgroundColor3 = Color3.fromRGB(255, 200, 40)
press.Font = FONT
press.Text = "¡PULSA!"
press.TextScaled = true
press.TextColor3 = INK
press.Visible = false
press.Parent = gui
local pc = Instance.new("UICorner") pc.CornerRadius = UDim.new(0, 24) pc.Parent = press
local ps = Instance.new("UIStroke") ps.Thickness = 5 ps.Color = INK ps.ApplyStrokeMode = Enum.ApplyStrokeMode.Border ps.Parent = press
local hint = label(gui, "o ESPACIO / E / clic", UDim2.new(0.4, 0, 0.04, 0), UDim2.fromScale(0.5, 0.9), Color3.new(1, 1, 1))
hint.Visible = false
local sizeConstraint = Instance.new("UISizeConstraint") sizeConstraint.MaxSize = Vector2.new(520, 200) sizeConstraint.Parent = press

local fighting = false
local myPresses = 0
local function playTick(pitch: number)
	local s = Instance.new("Sound")
	s.SoundId = AudioCatalog.Tick
	s.Volume = 0.5
	s.PlaybackSpeed = pitch
	s.Parent = SoundService
	s:Play()
	task.delay(1, function() s:Destroy() end)
end
local function doPress()
	if not fighting then return end
	myPresses += 1
	AuraEvent:FireServer("press")
	playTick(1 + math.min(myPresses, 120) / 120)
	press.Size = UDim2.fromScale(0.29, 0.16)
	TweenService:Create(press, TweenInfo.new(0.08), { Size = UDim2.fromScale(0.32, 0.18) }):Play()
end
press.Activated:Connect(doPress)
UserInputService.InputBegan:Connect(function(input, processed)
	if not fighting then return end
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonA
		or input.UserInputType == Enum.UserInputType.MouseButton1 then
		if input.UserInputType == Enum.UserInputType.MouseButton1 and processed then return end -- el botón ya cuenta
		doPress()
	end
end)

local savedCam: { type: Enum.CameraType, cf: CFrame }? = nil
local function setCamera(on: boolean)
	local cam = workspace.CurrentCamera
	if on then
		savedCam = { type = cam.CameraType, cf = cam.CFrame }
		cam.CameraType = Enum.CameraType.Scriptable
		TweenService:Create(cam, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { CFrame = CFrame.lookAt(Vector3.new(0, 10, 30), Vector3.new(0, 4, 0)) }):Play()
	elseif savedCam then
		cam.CameraType = Enum.CameraType.Custom
		savedCam = nil
	end
end

local p1n, p2n = "", ""
AuraEvent.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any, d: any)
	if kind == "start" then
		local p1, p2 = a :: Player, b :: Player
		p1n, p2n = p1.DisplayName, p2.DisplayName
		fighting = false
		myPresses = 0
		gui.Enabled = true
		title.Text = "⚡ BATALLA DE AURA ⚡"
		vs.Text = p1n .. "  VS  " .. p2n
		bars[1].name.Text, bars[2].name.Text = p1n, p2n
		for i = 1, 2 do bars[i].fill.Size = UDim2.fromScale(0.5, 1) bars[i].num.Text = "0" end
		local amFighter = (player == p1 or player == p2)
		press.Visible = false
		hint.Visible = false
		setCamera(true)
		task.spawn(function()
			for n = (c :: number), 1, -1 do
				big.Text = tostring(n)
				big.TextColor3 = Color3.new(1, 1, 1)
				playTick(0.8)
				task.wait(1)
			end
		end)
		gui:SetAttribute("AmFighter", amFighter)
	elseif kind == "go" then
		big.Text = "¡YA!"
		big.TextColor3 = Color3.fromRGB(255, 215, 60)
		if gui:GetAttribute("AmFighter") then
			fighting = true
			press.Visible = true
			hint.Visible = true
		end
		task.delay(0.6, function() if big.Text == "¡YA!" then big.Text = "" end end)
	elseif kind == "update" then
		local c1, c2 = a :: number, b :: number
		local total = math.max(c1 + c2, 1)
		TweenService:Create(bars[1].fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(math.clamp(c1 / total, 0.05, 1), 1) }):Play()
		TweenService:Create(bars[2].fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(math.clamp(c2 / total, 0.05, 1), 1) }):Play()
		bars[1].num.Text, bars[2].num.Text = tostring(c1), tostring(c2)
	elseif kind == "end" then
		fighting = false
		press.Visible = false
		hint.Visible = false
		local winner = a :: Player?
		big.Text = "👑 " .. (if winner then winner.DisplayName else "¿?") .. " GANA"
		big.TextColor3 = Color3.fromRGB(255, 215, 60)
		bars[1].num.Text, bars[2].num.Text = tostring(c or 0), tostring(d or 0)
		local s = Instance.new("Sound")
		s.SoundId = AudioCatalog.PowerUp s.Volume = 0.8 s.Parent = SoundService s:Play()
		task.delay(2, function() s:Destroy() end)
		task.delay(2.5, function()
			gui.Enabled = false
			big.Text = ""
			setCamera(false)
		end)
	end
end)
