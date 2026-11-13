--!strict
-- Lo que escribe el invocador lo ven todos en vivo: un bocadillo sobre su cabeza con el texto
-- (filtrado por Roblox en el servidor) y el meme que saldría ("shre → SHREK EL OGRO").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local SYM = ReplicatedStorage:WaitForChild("SYM")
local Events = SYM:WaitForChild("Events")
local InvokerTyping = Events:WaitForChild("InvokerTyping") :: RemoteEvent
local MemeAnnounced = Events:WaitForChild("MemeAnnounced") :: RemoteEvent

local FONT = Enum.Font.FredokaOne

------------------------------------------------------------------ envío (solo el invocador)
local prompt = player:WaitForChild("PlayerGui"):WaitForChild("SYM_UI"):WaitForChild("PromptFrame")
local inputBox = prompt:WaitForChild("InputBox") :: TextBox
local pending: string? = nil
local lastSent = ""
inputBox:GetPropertyChangedSignal("Text"):Connect(function()
	if prompt.Visible then pending = inputBox.Text end
end)
task.spawn(function()
	while true do
		task.wait(0.3)
		if pending and pending ~= lastSent then
			lastSent = pending
			InvokerTyping:FireServer(pending)
		end
		pending = nil
	end
end)
prompt:GetPropertyChangedSignal("Visible"):Connect(function()
	if prompt.Visible then lastSent = "" end
end)

------------------------------------------------------------------ bocadillo (todos)
local bubbles: { [Player]: BillboardGui } = {}

local function clear(p: Player)
	local b = bubbles[p]
	if b then b:Destroy() end
	bubbles[p] = nil
end

local function bubbleFor(p: Player): BillboardGui?
	local head = p.Character and p.Character:FindFirstChild("Head")
	if not head then return nil end
	local b = bubbles[p]
	if b and b.Parent == head then return b end
	clear(p)
	b = Instance.new("BillboardGui")
	b.Name = "SYM_TypingBubble"
	b.Size = UDim2.fromOffset(260, 74)
	b.StudsOffset = Vector3.new(0, 4.2, 0)
	b.AlwaysOnTop = true
	b.MaxDistance = 250
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(255, 244, 220)
	frame.Parent = b
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(40, 25, 15)
	stroke.Parent = frame
	local typed = Instance.new("TextLabel")
	typed.Name = "Typed"
	typed.BackgroundTransparency = 1
	typed.Size = UDim2.new(1, -16, 0.55, 0)
	typed.Position = UDim2.fromOffset(8, 4)
	typed.Font = FONT
	typed.TextScaled = true
	typed.TextColor3 = Color3.fromRGB(40, 25, 15)
	typed.Parent = frame
	local guess = Instance.new("TextLabel")
	guess.Name = "Guess"
	guess.BackgroundTransparency = 1
	guess.Size = UDim2.new(1, -16, 0.38, 0)
	guess.Position = UDim2.new(0, 8, 0.58, 0)
	guess.Font = FONT
	guess.TextScaled = true
	guess.TextColor3 = Color3.fromRGB(230, 70, 60)
	guess.Parent = frame
	b.Parent = head
	bubbles[p] = b
	return b
end

local hideTokens: { [Player]: number } = {}
InvokerTyping.OnClientEvent:Connect(function(p: Player, shown: string, guess: string)
	if typeof(p) ~= "Instance" or not p:IsA("Player") then return end
	if shown == "" then clear(p) return end
	local b = bubbleFor(p)
	if not b then return end
	local frame = b:FindFirstChildOfClass("Frame") :: Frame
	local typed = frame:FindFirstChild("Typed") :: TextLabel
	local g = frame:FindFirstChild("Guess") :: TextLabel
	typed.Text = "✍️ " .. shown .. "…"
	g.Text = if guess ~= "" then "→ " .. guess else ""
	-- pequeño bote en cada letra nueva
	frame.Size = UDim2.fromScale(1.08, 1.08)
	TweenService:Create(frame, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Size = UDim2.fromScale(1, 1) }):Play()
	local token = (hideTokens[p] or 0) + 1
	hideTokens[p] = token
	task.delay(4, function()
		if hideTokens[p] == token then clear(p) end
	end)
end)

-- al invocar (o al acabar el turno) se quita el bocadillo
MemeAnnounced.OnClientEvent:Connect(function()
	for p in pairs(bubbles) do clear(p) end
end)
Players.PlayerRemoving:Connect(clear)
