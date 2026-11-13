--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local SYM = ReplicatedStorage:WaitForChild("SYM")
local Events = SYM:WaitForChild("Events")
local MatchmakingState = Events:WaitForChild("MatchmakingState") :: RemoteEvent

local UIFolder = SYM:WaitForChild("UI")
local UITheme = require(UIFolder:WaitForChild("UITheme"))
local UIComponents = require(UIFolder:WaitForChild("UIComponents"))
local UIAnimator = require(UIFolder:WaitForChild("UIAnimator"))
local C = UITheme.Colors

local screen = Instance.new("ScreenGui")
screen.Name = "SYM_MatchmakingUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 12
screen.Parent = playerGui

local banner = Instance.new("Frame")
banner.Name = "QueueBanner"
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Size = UDim2.new(0.88, 0, 0, 56)
banner.Position = UDim2.new(0.5, 0, 0, 64)
banner.BackgroundColor3 = C.DarkBg
banner.BackgroundTransparency = 0.05
banner.Visible = false
banner.Parent = screen

local sizeConstraint = Instance.new("UISizeConstraint")
sizeConstraint.MaxSize = Vector2.new(380, 58)
sizeConstraint.MinSize = Vector2.new(250, 50)
sizeConstraint.Parent = banner

UIComponents.AddCorner(banner, UITheme.Radii.Medium)
local stroke = UIComponents.AddStroke(banner, UITheme.Strokes.Normal, C.Green)

local dot = Instance.new("Frame")
dot.Size = UDim2.fromOffset(12, 12)
dot.Position = UDim2.new(0, 14, 0.5, -6)
dot.BackgroundColor3 = C.Green
dot.Parent = banner
UIComponents.AddCorner(dot, 999)
UIComponents.AddStroke(dot, 2, C.Ink)

local title = UIComponents.AddText(banner, "EN COLA • 1/20 JUGADORES", UDim2.new(1, -44, 0.5, 0), UDim2.fromOffset(34, 4), C.Green, true)
title.TextXAlignment = Enum.TextXAlignment.Left

local sub = UIComponents.AddText(banner, "INICIA EN 20s", UDim2.new(1, -44, 0.42, 0), UDim2.new(0, 34, 0.52, 0), C.White, true, UITheme.Fonts.Body)
sub.TextXAlignment = Enum.TextXAlignment.Left

local wasVisible = false
local lastCount = -1

MatchmakingState.OnClientEvent:Connect(function(state: string, count: number, maxPlayers: number, timeLeft: number, statusText: string, isQueued: boolean)
	if isQueued and (state == "Countdown" or state == "Starting") then
		banner.Visible = true
		if not wasVisible or count ~= lastCount then
			UIAnimator.Pop(banner, 1.08)
		end
		wasVisible = true
		lastCount = count
		title.Text = string.format("APUNTADO • %d / %d JUGADORES", count, maxPlayers)
		sub.Text = statusText
		if state == "Starting" or timeLeft <= 5 then
			stroke.Color = C.Yellow
			dot.BackgroundColor3 = C.Yellow
			title.TextColor3 = C.Yellow
		else
			stroke.Color = C.Green
			dot.BackgroundColor3 = C.Green
			title.TextColor3 = C.Green
		end
	else
		banner.Visible = false
		wasVisible = false
		lastCount = -1
	end
end)
