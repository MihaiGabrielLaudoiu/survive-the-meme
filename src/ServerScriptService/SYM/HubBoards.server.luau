--!strict
-- Tablones de ranking del hub: top 5 de los jugadores de este servidor, refresco cada 5 s
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MemeLibrary = require(ReplicatedStorage:WaitForChild("SYM"):WaitForChild("MemeLibrary"))

local boards = workspace:WaitForChild("SYM_Map"):WaitForChild("Hub"):WaitForChild("Boards")

local STAT_BOARDS = {
	Board_Victorias = "Wins",
	Board_Monedas = "Coins",
	Board_Racha = "Survives",
}

local function rowsLabel(boardName: string): TextLabel?
	local board = boards:FindFirstChild(boardName)
	local paper = board and board:FindFirstChild("Paper")
	local gui = paper and paper:FindFirstChild("List")
	return gui and gui:FindFirstChild("Rows") :: TextLabel?
end

local function statOf(player: Player, stat: string): number
	local ls = player:FindFirstChild("leaderstats")
	local v = ls and ls:FindFirstChild(stat) :: IntValue?
	return v and v.Value or 0
end

local function refresh()
	for boardName, stat in pairs(STAT_BOARDS) do
		local label = rowsLabel(boardName)
		if label then
			local list = Players:GetPlayers()
			table.sort(list, function(a, b) return statOf(a, stat) > statOf(b, stat) end)
			local lines = {}
			for i = 1, 5 do
				local p = list[i]
				lines[i] = if p then string.format("%d. %s  %d", i, p.DisplayName, statOf(p, stat)) else i .. ". ---"
			end
			label.Text = table.concat(lines, "\n")
		end
	end
	local index = rowsLabel("Board_Indice")
	if index then
		index.Text = string.format("%d memes por descubrir\n\nEscribe su nombre:\n¡aunque falles letras, sale el más parecido!", #MemeLibrary.Memes)
		index.TextXAlignment = Enum.TextXAlignment.Center
	end
end

while true do
	refresh()
	task.wait(5)
end
