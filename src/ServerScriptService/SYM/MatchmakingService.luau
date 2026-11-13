--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SYM = ReplicatedStorage:WaitForChild("SYM")
local Events = SYM:WaitForChild("Events")
local MatchmakingState = Events:WaitForChild("MatchmakingState") :: RemoteEvent
local PlaySoundEffect = Events:WaitForChild("PlaySoundEffect") :: RemoteEvent

local MatchmakingService = {}

MatchmakingService.MAX_PLAYERS = 20
MatchmakingService.MAX_WAIT_SECONDS = 20
MatchmakingService.MIN_PLAYERS = 1

local queuedSet: { [Player]: boolean } = {}
local queuedList: { Player } = {}
local matchLocked = false

local function getZoneParts(): (BasePart?, BasePart?)
	local hub = workspace:FindFirstChild("SYM_Map") and workspace.SYM_Map:FindFirstChild("Hub")
	local mm = hub and hub:FindFirstChild("MatchmakingZone")
	local pad = mm and mm:FindFirstChild("QueuePad") :: BasePart?
	local board = mm and mm:FindFirstChild("StatusBoard") :: BasePart?
	return pad, board
end

local function isInsidePad(player: Player, pad: BasePart): boolean
	if player:GetAttribute("SYM_DesignMode") then return false end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hum or hum.Health <= 0 or not hrp then
		return false
	end
	local minX = (pad:GetAttribute("MinX") :: number?) or (pad.Position.X - pad.Size.X / 2)
	local maxX = (pad:GetAttribute("MaxX") :: number?) or (pad.Position.X + pad.Size.X / 2)
	local minZ = (pad:GetAttribute("MinZ") :: number?) or (pad.Position.Z - pad.Size.Z / 2)
	local maxZ = (pad:GetAttribute("MaxZ") :: number?) or (pad.Position.Z + pad.Size.Z / 2)
	local minY = (pad:GetAttribute("MinY") :: number?) or 0
	local maxY = (pad:GetAttribute("MaxY") :: number?) or 25
	local p = hrp.Position
	return p.X >= minX and p.X <= maxX and p.Z >= minZ and p.Z <= maxZ and p.Y >= minY and p.Y <= maxY
end

local function updateVisuals(state: string, count: number, timeLeft: number, statusText: string)
	local pad, board = getZoneParts()
	if pad then
		if count >= MatchmakingService.MAX_PLAYERS or state == "Starting" then
			pad.Color = Color3.fromRGB(245, 190, 45)
		elseif count > 0 then
			pad.Color = Color3.fromRGB(55, 205, 105)
		else
			pad.Color = Color3.fromRGB(46, 165, 85)
		end
	end
	if board then
		for _, gui in ipairs(board:GetChildren()) do
			if gui:IsA("SurfaceGui") then
				local bg = gui:FindFirstChild("Frame")
				local countLbl = bg and bg:FindFirstChild("CountLabel") :: TextLabel?
				local timerLbl = bg and bg:FindFirstChild("TimerLabel") :: TextLabel?
				if countLbl then
					countLbl.Text = string.format("%d / %d JUGADORES", count, MatchmakingService.MAX_PLAYERS)
				end
				if timerLbl then
					timerLbl.Text = statusText
					timerLbl.TextColor3 = if state == "Starting"
						then Color3.fromRGB(255, 220, 75)
						elseif count > 0 then Color3.fromRGB(110, 240, 145)
						else Color3.fromRGB(185, 195, 215)
				end
			end
		end
	end

	-- Sync per-player HUD state
	for _, p in ipairs(Players:GetPlayers()) do
		MatchmakingState:FireClient(p, state, count, MatchmakingService.MAX_PLAYERS, timeLeft, statusText, queuedSet[p] == true)
	end
end

local function refreshQueue()
	if matchLocked then return end
	local pad = select(1, getZoneParts())
	if not pad then return end

	-- Remove players who left server, died, or walked out
	for i = #queuedList, 1, -1 do
		local p = queuedList[i]
		if not p:IsDescendantOf(Players) or not isInsidePad(p, pad) then
			queuedSet[p] = nil
			table.remove(queuedList, i)
		end
	end

	-- Add newly entered players up to MAX_PLAYERS
	for _, p in ipairs(Players:GetPlayers()) do
		if #queuedList >= MatchmakingService.MAX_PLAYERS then break end
		if not queuedSet[p] and isInsidePad(p, pad) then
			queuedSet[p] = true
			table.insert(queuedList, p)
		end
	end
end

Players.PlayerRemoving:Connect(function(player)
	queuedSet[player] = nil
	local idx = table.find(queuedList, player)
	if idx then table.remove(queuedList, idx) end
end)

function MatchmakingService.GetQueuedCount(): number
	return #queuedList
end

function MatchmakingService.AwaitNextMatch(nextMapName: string): { Player }
	matchLocked = false
	table.clear(queuedSet)
	table.clear(queuedList)

	local timeLeft = MatchmakingService.MAX_WAIT_SECONDS
	local lastCount = -1
	local lastWholeSec = -1

	while true do
		refreshQueue()
		local count = #queuedList

		if count >= MatchmakingService.MAX_PLAYERS then
			matchLocked = true
			updateVisuals("Starting", count, 0, "¡SALA LLENA (20/20)! INICIANDO...")
			for _, p in ipairs(queuedList) do
				PlaySoundEffect:FireClient(p, "SummonAnnounce")
			end
			task.wait(2)
			break
		end

		if count < MatchmakingService.MIN_PLAYERS then
			timeLeft = MatchmakingService.MAX_WAIT_SECONDS
			if count ~= lastCount then
				lastCount = count
				updateVisuals("Waiting", count, timeLeft, "ENTRA EN LA ZONA VERDE PARA JUGAR • MAPA: " .. nextMapName)
			end
		else
			local whole = math.ceil(timeLeft)
			if count ~= lastCount or whole ~= lastWholeSec then
				lastCount = count
				lastWholeSec = whole
				updateVisuals("Countdown", count, whole, string.format("INICIA EN %ds • MAPA: %s", whole, nextMapName))
				if whole <= 5 and whole >= 1 then
					for _, p in ipairs(queuedList) do
						PlaySoundEffect:FireClient(p, "SelectPlayer")
					end
				end
			end
			-- si ya están en el pad todos los del servidor, no tiene sentido esperar más
			if count >= #Players:GetPlayers() and timeLeft > 5 then
				timeLeft = 5
			end
			if timeLeft <= 0 then
				-- Final check that we still have >= MIN_PLAYERS
				refreshQueue()
				if #queuedList >= MatchmakingService.MIN_PLAYERS then
					matchLocked = true
					updateVisuals("Starting", #queuedList, 0, "¡PARTIDA COMENZANDO!")
					for _, p in ipairs(queuedList) do
						PlaySoundEffect:FireClient(p, "SummonAnnounce")
					end
					task.wait(1.5)
					break
				else
					timeLeft = MatchmakingService.MAX_WAIT_SECONDS
				end
			end
			timeLeft -= 0.2
		end

		task.wait(0.2)
	end

	-- Snapshot valid participants and clear queue for next cycle
	local participants: { Player } = {}
	for _, p in ipairs(queuedList) do
		if p:IsDescendantOf(Players) and not p:GetAttribute("SYM_DesignMode") then
			table.insert(participants, p)
		end
	end
	table.clear(queuedSet)
	table.clear(queuedList)
	matchLocked = false
	updateVisuals("InProgress", 0, 0, "PARTIDA EN CURSO — ESPERA LA SIGUIENTE RONDA")
	return participants
end

return MatchmakingService
