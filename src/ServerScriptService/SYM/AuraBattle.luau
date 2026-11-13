--!strict
-- Batalla de aura: los dos últimos se quedan congelados frente a frente y gana quien más pulse en 8 s.
-- El que pierde queda eliminado. GameManager para el caos (memes y eventos) mientras dura.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SYM = ReplicatedStorage:WaitForChild("SYM")
local Config = require(SYM:WaitForChild("Config"))
local AuraEvent = SYM:WaitForChild("Events"):WaitForChild("AuraBattle") :: RemoteEvent

local DamageService = require(script.Parent:WaitForChild("DamageService"))

local INTRO_SECONDS = 3
local BATTLE_SECONDS = 8
local MIN_PRESS_GAP = 0.045 -- ~22 pulsaciones/s como mucho: un autoclicker no gana por goleada
local COLORS = { Color3.fromRGB(80, 170, 255), Color3.fromRGB(255, 90, 90) }

local AuraBattle = {}

local active = false
local fighters: { Player } = {}
local counts: { [Player]: number } = {}
local lastPress: { [Player]: number } = {}

AuraEvent.OnServerEvent:Connect(function(player: Player, action: any)
	if action ~= "press" or not active or counts[player] == nil then return end
	local now = os.clock()
	if lastPress[player] and now - lastPress[player] < MIN_PRESS_GAP then return end
	lastPress[player] = now
	counts[player] += 1
end)

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function addAura(root: BasePart, color: Color3): (ParticleEmitter, Highlight?)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "SYM_AuraBattle"
	pe.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	pe.LightEmission = 0.2 -- sin deslumbrar (nada de neon)
	pe.Rate = 15
	pe.Lifetime = NumberRange.new(0.5, 0.9)
	pe.Speed = NumberRange.new(4, 8)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
	pe.Parent = root
	local hl: Highlight? = nil
	local char = root.Parent
	if char then
		hl = Instance.new("Highlight")
		hl.Name = "SYM_AuraHighlight"
		hl.FillTransparency = 0.75
		hl.OutlineColor = color
		hl.FillColor = color
		hl.Parent = char
	end
	return pe, hl
end

-- Bloquea ~13 s. Devuelve el ganador (o nil si alguno se fue).
function AuraBattle.Run(p1: Player, p2: Player): Player?
	if active then return nil end
	local r1, r2 = rootOf(p1), rootOf(p2)
	if not r1 or not r2 then return nil end
	active = true
	fighters = { p1, p2 }
	counts = { [p1] = 0, [p2] = 0 }
	lastPress = {}

	-- frente a frente en el centro, congelados e invulnerables
	local y = Config.ArenaFloorY + 4
	local spots = { Vector3.new(-9, y, 0), Vector3.new(9, y, 0) }
	local auras = {}
	for i, p in ipairs(fighters) do
		local r = rootOf(p) :: BasePart
		r.Anchored = true
		r.CFrame = CFrame.lookAt(spots[i], spots[3 - i])
		DamageService.SetInvulnerable(p, INTRO_SECONDS + BATTLE_SECONDS + 4)
		local pe, hl = addAura(r, COLORS[i])
		auras[i] = { pe = pe, hl = hl }
	end

	AuraEvent:FireAllClients("start", p1, p2, INTRO_SECONDS, BATTLE_SECONDS)
	task.wait(INTRO_SECONDS)
	AuraEvent:FireAllClients("go")
	local t0 = os.clock()
	while os.clock() - t0 < BATTLE_SECONDS do
		task.wait(0.2)
		if not p1.Parent or not p2.Parent then break end
		local c1, c2 = counts[p1], counts[p2]
		local total = math.max(c1 + c2, 1)
		-- el aura crece con tu parte de las pulsaciones
		for i, p in ipairs(fighters) do
			local share = counts[p] / total
			auras[i].pe.Rate = 15 + share * 120
			auras[i].pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 + share * 2.5), NumberSequenceKeypoint.new(1, 0) })
		end
		AuraEvent:FireAllClients("update", c1, c2)
	end
	active = false

	local c1, c2 = counts[p1] or 0, counts[p2] or 0
	local winner: Player? = nil
	if p1.Parent and not p2.Parent then winner = p1
	elseif p2.Parent and not p1.Parent then winner = p2
	elseif c1 ~= c2 then winner = if c1 > c2 then p1 else p2
	else winner = if math.random() < 0.5 then p1 else p2 end
	local loser = if winner == p1 then p2 else p1
	AuraEvent:FireAllClients("end", winner, loser, c1, c2)

	task.wait(1.5)
	for i, p in ipairs(fighters) do
		local r = rootOf(p)
		if r then r.Anchored = false end
		if auras[i].pe then auras[i].pe:Destroy() end
		if auras[i].hl then auras[i].hl:Destroy() end
	end
	if loser and loser.Parent then
		DamageService.ApplyDamage(loser, 999, Vector3.yAxis, 0, "Batalla de aura", true)
	end
	fighters = {}
	counts = {}
	return winner
end

function AuraBattle.IsActive(): boolean
	return active
end

Players.PlayerRemoving:Connect(function(p)
	lastPress[p] = nil
end)

return AuraBattle
