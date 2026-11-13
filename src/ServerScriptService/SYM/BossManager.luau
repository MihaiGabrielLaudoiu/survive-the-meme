--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")

local SYM = ReplicatedStorage:WaitForChild("SYM")
local Config = require(SYM:WaitForChild("Config"))
local Events = SYM:WaitForChild("Events")

local BossFightStarted = Events:WaitForChild("BossFightStarted") :: RemoteEvent
local BossHealthUpdated = Events:WaitForChild("BossHealthUpdated") :: RemoteEvent
local BossDefeated = Events:WaitForChild("BossDefeated") :: RemoteEvent
local PlaySoundEffect = Events:WaitForChild("PlaySoundEffect") :: RemoteEvent

local DamageService = require(script.Parent:WaitForChild("DamageService"))
local PlayerService = require(script.Parent:WaitForChild("PlayerService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local MapManager = require(script.Parent:WaitForChild("MapManager"))

export type BossDef = {
	id: string,
	displayName: string,
	modelName: string,
	maxHp: number,
	color: Color3,
	ambient: Color3,
	clockTime: number,
	phaseNames: { string },
	introAlert: string,
}

local BOSS_DEFS: { [string]: BossDef } = {
	ChaosKing = {
		id = "ChaosKing",
		displayName = "EL REY DEL CAOS",
		modelName = "ChaosKing",
		maxHp = 450,
		color = Color3.fromRGB(185, 70, 255),
		ambient = Color3.fromRGB(120, 50, 170),
		clockTime = 23,
		phaseNames = { "FASE 1: PRESENTACIÓN", "FASE 2: CAOS DESATADO", "FASE 3: CAOS MÁXIMO" },
		introAlert = "👑 ¡EL REY DEL CAOS HA INVADIDO LA ARENA!",
	},
	VolcanicTitan = {
		id = "VolcanicTitan",
		displayName = "EL TITÁN VOLCÁNICO",
		modelName = "VolcanicTitan",
		maxHp = 450,
		color = Color3.fromRGB(255, 95, 25),
		ambient = Color3.fromRGB(185, 60, 25),
		clockTime = 18.8,
		phaseNames = { "FASE 1: DESPERTAR", "FASE 2: ERUPCIÓN", "FASE 3: ERUPCIÓN FINAL" },
		introAlert = "🌋 ¡EL TITÁN VOLCÁNICO EMERGE DEL MAGMA!",
	},
	SupremeGlitch = {
		id = "SupremeGlitch",
		displayName = "EL GLITCH SUPREMO",
		modelName = "SupremeGlitch",
		maxHp = 450,
		color = Color3.fromRGB(0, 240, 255),
		ambient = Color3.fromRGB(50, 120, 175),
		clockTime = 1,
		phaseNames = { "FASE 1: SISTEMA INICIADO", "FASE 2: ERROR CRÍTICO", "FASE 3: SOBRECARGA" },
		introAlert = "💻 ¡ERROR CRÍTICO: EL GLITCH SUPREMO HA TOMADO EL CONTROL!",
	},
}

local BossManager = {}
BossManager.ActiveBoss = nil :: Model?
local tempObjects: { Instance } = {}
local encounterToken = 0

local function trackTemp(inst: Instance)
	table.insert(tempObjects, inst)
end

local function clearTempObjects()
	for _, obj in ipairs(tempObjects) do
		if obj and obj.Parent then obj:Destroy() end
	end
	table.clear(tempObjects)
end

local function spawnTelegraphCircle(pos: Vector3, radius: number, color: Color3, duration: number)
	local ring = Instance.new("Part")
	ring.Name = "SYM_BossTemp_Telegraph"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.4, radius * 2, radius * 2)
	ring.CFrame = CFrame.new(pos.X, Config.ArenaFloorY + 0.35, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Material = Enum.Material.SmoothPlastic
	ring.Color = color
	ring.Transparency = 0.45
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Parent = workspace
	trackTemp(ring)
	Debris:AddItem(ring, duration)
	return ring
end

local function spawnTempObstacle(pos: Vector3, size: Vector3, color: Color3, material: Enum.Material, duration: number)
	local p = Instance.new("Part")
	p.Name = "SYM_BossTemp_Obstacle"
	p.Size = size
	p.Position = pos
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = true
	p.Parent = workspace
	trackTemp(p)
	Debris:AddItem(p, duration)
	return p
end

local function executeShockwaveAttack(origin: Vector3, radius: number, damage: number, kb: number, color: Color3, label: string, token: number)
	spawnTelegraphCircle(origin, radius, color, 1.05)
	task.delay(1.0, function()
		if token ~= encounterToken then return end
		for _, p in ipairs(PlayerService.GetAlivePlayers()) do
			local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if h and (h.Position - origin).Magnitude <= radius then
				DamageService.ApplyDamage(p, damage, h.Position - origin, kb, label)
			end
		end
	end)
end

local function executeTargetedZonesAttack(count: number, radius: number, damage: number, kb: number, color: Color3, label: string, spawnObs: boolean, token: number)
	local alive = PlayerService.GetAlivePlayers()
	if #alive == 0 then return end
	local targets: { Vector3 } = {}
	for i = 1, count do
		local p = alive[((i - 1) % #alive) + 1]
		local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if h then
			local offset = Vector3.new(math.random(-8, 8), 0, math.random(-8, 8))
			local tPos = Vector3.new(
				math.clamp(h.Position.X + offset.X, -85, 85),
				Config.ArenaFloorY,
				math.clamp(h.Position.Z + offset.Z, -85, 85)
			)
			table.insert(targets, tPos)
			spawnTelegraphCircle(tPos, radius, color, 1.15)
		end
	end
	task.delay(1.1, function()
		if token ~= encounterToken then return end
		for _, tPos in ipairs(targets) do
			if spawnObs then
				spawnTempObstacle(tPos + Vector3.new(0, 6, 0), Vector3.new(6, 12, 6), color, Enum.Material.Slate, 4.5)
			end
			for _, p in ipairs(PlayerService.GetAlivePlayers()) do
				local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if h and (h.Position - tPos).Magnitude <= radius then
					DamageService.ApplyDamage(p, damage, h.Position - tPos, kb, label)
				end
			end
		end
	end)
end

function BossManager.PickBossForMap(mapName: string): string
	if mapName == "Isla Volcanica" then
		return "VolcanicTitan"
	elseif mapName == "Ciudad de Memes" or mapName == "Ciudad Futurista" or mapName == "Laboratorio Secreto" then
		return "SupremeGlitch"
	end
	local all = { "ChaosKing", "VolcanicTitan", "SupremeGlitch" }
	return all[math.random(1, #all)]
end

function BossManager.GetBossInfo(bossId: string): BossDef?
	return BOSS_DEFS[bossId]
end

function BossManager.SpawnBoss(bossType: string): Model?
	BossManager.ClearBoss()
	encounterToken += 1
	local myToken = encounterToken

	local def = BOSS_DEFS[bossType] or BOSS_DEFS.ChaosKing
	local bossFolder = ServerStorage:FindFirstChild("SYM") and ServerStorage.SYM:FindFirstChild("BossModels")
	local fallbackFolder = ServerStorage:FindFirstChild("SYM") and ServerStorage.SYM:FindFirstChild("MemeModels")
	local template = (bossFolder and bossFolder:FindFirstChild(def.modelName))
		or (fallbackFolder and fallbackFolder:FindFirstChild("Shrek"))
	if not template then return nil end

	local bossModel = template:Clone()
	bossModel.Name = "SYM_BOSS_" .. def.id
	local ext = bossModel:GetExtentsSize()
	local maxDim = math.max(ext.X, ext.Y, ext.Z)
	if maxDim > 0.05 then
		pcall(function() bossModel:ScaleTo(bossModel:GetScale() * (26 / maxDim)) end)
	end

	for _, desc in ipairs(bossModel:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
		elseif desc:IsA("LuaSourceContainer") then
			desc:Destroy()
		end
	end

	-- Aura visual del jefe
	if bossModel.PrimaryPart then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "SYM_BossAura"
		pe.Color = ColorSequence.new(def.color)
		pe.Rate = 18
		pe.Speed = NumberRange.new(2, 5)
		pe.Lifetime = NumberRange.new(0.8, 1.5)
		pe.Size = NumberSequence.new(1.5, 0)
		pe.Parent = bossModel.PrimaryPart
	end

	bossModel:PivotTo(CFrame.new(0, 14, 0))
	bossModel.Parent = workspace
	BossManager.ActiveBoss = bossModel

	local maxHp = def.maxHp
	local curHp = maxHp
	local currentPhase = 1

	BossFightStarted:FireAllClients(def.displayName, maxHp, def.phaseNames[1], def.introAlert)
	PlaySoundEffect:FireAllClients("SummonAnnounce")

	Lighting.ClockTime = def.clockTime
	Lighting.Ambient = def.ambient

	task.spawn(function()
		local t = 0
		local dt = 1 / 30
		local nextAttackAt = 2.0
		local rewardsGiven = false

		while myToken == encounterToken and bossModel.Parent and curHp > 0 do
			task.wait(dt)
			t += dt
			-- La vida baja progresivamente durante la supervivencia (45s total)
			curHp = math.max(0, curHp - (10 * dt))

			local ratio = curHp / maxHp
			local newPhase = if ratio <= 0.33 then 3 elseif ratio <= 0.66 then 2 else 1
			if newPhase ~= currentPhase then
				currentPhase = newPhase
				PlaySoundEffect:FireAllClients("SummonAnnounce")
				BossHealthUpdated:FireAllClients(curHp, maxHp, currentPhase, def.phaseNames[currentPhase], "⚠️ ¡CAMBIO DE FASE!")
			elseif math.floor(t * 10) % 5 == 0 then
				BossHealthUpdated:FireAllClients(curHp, maxHp, currentPhase, def.phaseNames[currentPhase])
			end

			-- Movimiento según jefe y fase
			local speedMult = 1 + (currentPhase - 1) * 0.35
			local radius = if def.id == "SupremeGlitch" and currentPhase >= 2 then 50 else 42
			local pos = Vector3.new(
				math.sin(t * 1.1 * speedMult) * radius,
				12 + math.sin(t * 2.5) * 3,
				math.cos(t * 1.1 * speedMult) * radius
			)
			bossModel:PivotTo(CFrame.lookAt(pos, Vector3.new(0, 12, 0)))

			-- Ataques telegrafiados según fase
			if t >= nextAttackAt then
				local cooldown = if currentPhase == 3 then 2.6 elseif currentPhase == 2 then 3.2 else 4.0
				nextAttackAt = t + cooldown

				if currentPhase == 1 then
					executeShockwaveAttack(Vector3.new(pos.X, Config.ArenaFloorY, pos.Z), 32, 25, 80, def.color, def.displayName, myToken)
				elseif currentPhase == 2 then
					executeTargetedZonesAttack(4, 15, 28, 85, def.color, def.displayName, def.id ~= "ChaosKing", myToken)
				else
					executeShockwaveAttack(Vector3.new(pos.X, Config.ArenaFloorY, pos.Z), 34, 30, 95, def.color, def.displayName, myToken)
					executeTargetedZonesAttack(5, 16, 30, 90, def.color, def.displayName, def.id == "VolcanicTitan", myToken)
				end
			end
		end

		local defeatedCleanly = (myToken == encounterToken and curHp <= 0)
		clearTempObjects()
		if bossModel and bossModel.Parent then bossModel:Destroy() end
		if BossManager.ActiveBoss == bossModel then BossManager.ActiveBoss = nil end
		MapManager.ApplyLighting(MapManager.CurrentMapName)

		if defeatedCleanly and not rewardsGiven then
			rewardsGiven = true
			for _, p in ipairs(PlayerService.GetAlivePlayers()) do
				ProgressionService.AddCoins(p, 150)
			end
			BossDefeated:FireAllClients(def.displayName)
		end
	end)

	return bossModel
end

function BossManager.ClearBoss()
	encounterToken += 1
	clearTempObjects()
	if BossManager.ActiveBoss and BossManager.ActiveBoss.Parent then
		BossManager.ActiveBoss:Destroy()
	end
	BossManager.ActiveBoss = nil
	pcall(function()
		MapManager.ApplyLighting(MapManager.CurrentMapName)
	end)
end

return BossManager
