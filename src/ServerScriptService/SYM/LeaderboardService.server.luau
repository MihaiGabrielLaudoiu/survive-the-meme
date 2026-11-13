--!strict
local Players = game:GetService("Players")

local LeaderboardService = {}

local function setupLeaderstats(player: Player)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
	end

	for _, statName in ipairs({ "Wins", "Survives", "Coins" }) do
		if not leaderstats:FindFirstChild(statName) then
			local val = Instance.new("IntValue")
			val.Name = statName
			val.Value = 0
			val.Parent = leaderstats
		end
	end
end

Players.PlayerAdded:Connect(setupLeaderstats)
for _, p in ipairs(Players:GetPlayers()) do
	setupLeaderstats(p)
end

return LeaderboardService
