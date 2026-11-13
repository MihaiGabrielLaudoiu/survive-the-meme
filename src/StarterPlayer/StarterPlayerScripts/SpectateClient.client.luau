--!strict
-- Espectador: quien cae durante la ronda ve a los que siguen vivos. ◀ ▶ (o las flechas) cambian de jugador.
-- El servidor marca el atributo SYM_Alive del jugador (true vivo, false eliminado, nil no juega) en PlayerService.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local SYM = ReplicatedStorage:WaitForChild("SYM")

local gui = Instance.new("ScreenGui")
gui.Name = "SYM_Spectate"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 1)
panel.Position = UDim2.new(0.5, 0, 1, -76)
panel.Size = UDim2.fromOffset(380, 62)
panel.BackgroundColor3 = Color3.fromRGB(24, 28, 45)
panel.BackgroundTransparency = 0.12
panel.Visible = false
panel.Parent = gui
local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 16)
panelCorner.Parent = panel
local panelStroke = Instance.new("UIStroke")
panelStroke.Color = Color3.fromRGB(255, 215, 70)
panelStroke.Thickness = 2
panelStroke.Parent = panel

local function arrowButton(text: string, x: number): TextButton
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.new(x, 0, 0.5, 0)
	b.Size = UDim2.fromOffset(52, 46)
	b.BackgroundColor3 = Color3.fromRGB(255, 215, 70)
	b.Font = Enum.Font.FredokaOne
	b.Text = text
	b.TextSize = 26
	b.TextColor3 = Color3.fromRGB(40, 30, 20)
	b.AutoButtonColor = true
	b.Parent = panel
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = b
	return b
end
local prevButton = arrowButton("◀", 0.1)
local nextButton = arrowButton("▶", 0.9)

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.new(0.2, 0, 0, 4)
title.Size = UDim2.new(0.6, 0, 0, 18)
title.Font = Enum.Font.GothamBold
title.Text = "ESPECTANDO"
title.TextSize = 13
title.TextColor3 = Color3.fromRGB(255, 215, 70)
title.Parent = panel

local nameLabel = Instance.new("TextLabel")
nameLabel.BackgroundTransparency = 1
nameLabel.Position = UDim2.new(0.2, 0, 0, 22)
nameLabel.Size = UDim2.new(0.6, 0, 0, 34)
nameLabel.Font = Enum.Font.FredokaOne
nameLabel.TextScaled = true
nameLabel.TextColor3 = Color3.new(1, 1, 1)
nameLabel.TextStrokeTransparency = 0.4
nameLabel.Text = ""
nameLabel.Parent = panel

local active = false
local current: Player? = nil
local streamedAt = 0

local function aliveTargets(): { Player }
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and p:GetAttribute("SYM_Alive") == true and p.Character and p.Character:FindFirstChildOfClass("Humanoid") then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a, b) return a.UserId < b.UserId end)
	return list
end

-- La cámara sigue al personaje observado; sin objetivo, vuelve al propio
local function setSubject(target: Player?)
	local camera = workspace.CurrentCamera
	if not camera then return end
	local hum = if target and target.Character then target.Character:FindFirstChildOfClass("Humanoid") else nil
	if not hum then
		local own = player.Character
		hum = if own then own:FindFirstChildOfClass("Humanoid") else nil
	end
	if hum then camera.CameraSubject = hum end
end

local function step(direction: number)
	local list = aliveTargets()
	if #list == 0 then
		current = nil
		return
	end
	local i = if current then (table.find(list, current) or 0) else 0
	current = list[((i - 1 + direction) % #list) + 1]
end

prevButton.Activated:Connect(function() step(-1) end)
nextButton.Activated:Connect(function() step(1) end)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not active then return end
	if input.KeyCode == Enum.KeyCode.Left then step(-1)
	elseif input.KeyCode == Enum.KeyCode.Right then step(1) end
end)

local function shouldSpectate(): boolean
	return SYM:GetAttribute("RoundActive") == true and player:GetAttribute("SYM_Alive") == false
end

task.spawn(function()
	while true do
		task.wait(0.25)
		if shouldSpectate() then
			local list = aliveTargets()
			if not current or not table.find(list, current) then current = list[1] end
			if not active then
				active = true
				panel.Visible = true
			end
			if current then
				nameLabel.Text = current.DisplayName
				setSubject(current)
				-- la arena queda lejos del hub: se pide que se cargue alrededor de a quien se observa
				local hrp = current.Character and current.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp and os.clock() - streamedAt > 2 then
					streamedAt = os.clock()
					local pos = hrp.Position
					task.spawn(function() pcall(function() player:RequestStreamAroundAsync(pos) end) end)
				end
			else
				nameLabel.Text = "Nadie más en pie"
				setSubject(nil)
			end
		elseif active then
			active = false
			panel.Visible = false
			current = nil
			setSubject(nil)
		end
	end
end)
