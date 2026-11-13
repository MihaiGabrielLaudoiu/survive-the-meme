--!strict
-- Botón ▶ JUGAR: solo se ve en el hub; te lleva al pad de matchmaking (el servidor decide si se puede)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local SYM = ReplicatedStorage:WaitForChild("SYM")
local GoToQueue = SYM:WaitForChild("Events"):WaitForChild("GoToQueue") :: RemoteEvent

local gui = Instance.new("ScreenGui")
gui.Name = "SYM_PlayButton"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local btn = Instance.new("TextButton")
btn.AnchorPoint = Vector2.new(0.5, 1)
btn.Position = UDim2.new(0.5, 0, 1, -120)
btn.Size = UDim2.fromOffset(230, 64)
btn.BackgroundColor3 = Color3.fromRGB(70, 200, 90)
btn.Font = Enum.Font.FredokaOne
btn.Text = "▶ JUGAR"
btn.TextScaled = true
btn.TextColor3 = Color3.new(1, 1, 1)
btn.TextStrokeTransparency = 0
btn.TextStrokeColor3 = Color3.fromRGB(40, 25, 15)
btn.Visible = false
btn.Parent = gui
local corner = Instance.new("UICorner") corner.CornerRadius = UDim.new(0, 16) corner.Parent = btn
local stroke = Instance.new("UIStroke") stroke.Thickness = 4 stroke.Color = Color3.fromRGB(40, 25, 15)
stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border stroke.Parent = btn
local pad = Instance.new("UIPadding") pad.PaddingTop = UDim.new(0, 6) pad.PaddingBottom = UDim.new(0, 6) pad.Parent = btn

btn.MouseButton1Click:Connect(function()
	GoToQueue:FireServer()
	btn.Size = UDim2.fromOffset(210, 58)
	TweenService:Create(btn, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(230, 64) }):Play()
end)

-- se enseña en el hub (lejos de la arena) y fuera del pad; late suave para llamar la atención
local function queuePad(): BasePart?
	local hub = workspace:FindFirstChild("SYM_Map") and workspace.SYM_Map:FindFirstChild("Hub")
	local mm = hub and hub:FindFirstChild("MatchmakingZone")
	return mm and mm:FindFirstChild("QueuePad") :: BasePart?
end
task.spawn(function()
	local t = 0
	while true do
		task.wait(0.25)
		t += 0.25
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local inHub = hrp ~= nil and hrp.Position.Z > 950 and not player:GetAttribute("SYM_DesignMode")
		local p = queuePad()
		local onPad = false
		if hrp and p then
			local d = hrp.Position - p.Position
			onPad = math.abs(d.X) < p.Size.X / 2 and math.abs(d.Z) < p.Size.Z / 2
		end
		btn.Visible = inHub and not onPad
		if btn.Visible then
			stroke.Thickness = 4 + math.abs(math.sin(t * 3)) * 2
		end
	end
end)
