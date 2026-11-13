--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Debris = game:GetService("Debris")
local CollectionService = game:GetService("CollectionService")
local AudioCatalog = require(game:GetService("ReplicatedStorage"):WaitForChild("SYM"):WaitForChild("AudioCatalog"))
local TweenService = game:GetService("TweenService")

local SYM = ReplicatedStorage:WaitForChild("SYM")
local Config = require(SYM:WaitForChild("Config"))
local MemeLibrary = require(SYM:WaitForChild("MemeLibrary"))

local DamageService = require(script.Parent:WaitForChild("DamageService"))
local PlayerService = require(script.Parent:WaitForChild("PlayerService"))
local Breakables = require(script.Parent:WaitForChild("Breakables"))

local MemeFactory = {}
MemeFactory.Active = false

local FLOOR_Y = Config.ArenaFloorY or 0

export type Hazard = {
	Model: Model,
	Meme: MemeLibrary.Meme,
	Stop: () -> nil,
}

-- Comportamientos que van por el aire: se animan ladeándose en vez de andando
local FLYING_BEHAVIORS: { [string]: boolean } = { aerial_dive = true, bomber = true, rainbow_trail = true }

local function rootOf(p: Player): BasePart?
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Jugador vivo más cercano: cada meme persigue a quien tiene al lado, no siempre al mismo
local function nearestRoot(from: Vector3): BasePart?
	local best: BasePart?, bestDist = nil, math.huge
	for _, p in ipairs(PlayerService.GetAlivePlayers()) do
		local r = rootOf(p)
		if r then
			local d = (r.Position - from).Magnitude
			if d < bestDist then best, bestDist = r, d end
		end
	end
	return best
end

local function pickRandomRoot(): BasePart?
	local alive = PlayerService.GetAlivePlayers()
	if #alive == 0 then return nil end
	return rootOf(alive[math.random(#alive)])
end

local function spawnRingTelegraph(pos: Vector3, radius: number, color: Color3, duration: number)
	local ring = Instance.new("Part")
	ring.Name = "SYM_Telegraph"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.4, radius * 2, radius * 2)
	ring.CFrame = CFrame.new(pos.X, FLOOR_Y + 0.3, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	-- peligro siempre en rojo (se ve sobre asfalto, lava o césped); el color del meme va en el borde
	ring.Material = Enum.Material.SmoothPlastic
	ring.Color = Color3.fromRGB(255, 60, 60)
	ring.Transparency = 0.4
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring:SetAttribute("SYM_Duration", duration)
	local rim = ring:Clone()
	rim.Name = "Rim"
	rim.Size = Vector3.new(0.3, radius * 2 + 1.6, radius * 2 + 1.6)
	rim.CFrame = ring.CFrame - Vector3.new(0, 0.05, 0)
	rim.Color = color
	rim.Transparency = 0.15
	rim.Parent = ring
	ring.Parent = workspace
	Debris:AddItem(ring, duration)
	return ring
end

local function damageInRadius(center: Vector3, radius: number, meme: MemeLibrary.Meme, label: string?)
	if not MemeFactory.Active then return end
	Breakables.Blast(center, radius, 55)
	for _, p in ipairs(PlayerService.GetAlivePlayers()) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			local delta = Vector3.new(hrp.Position.X - center.X, 0, hrp.Position.Z - center.Z)
			if delta.Magnitude <= radius then
				local dir = if delta.Magnitude > 0.01 then delta.Unit else Vector3.new(1, 0, 0)
				DamageService.ApplyDamage(p, meme.damage, dir, meme.knockback, label or meme.display)
			end
		end
	end
end

-- .Unit de un vector nulo da NaN y el modelo desaparece
local function safeUnit(v: Vector3): Vector3
	return if v.Magnitude > 0.01 then v.Unit else Vector3.zero
end

-- Velocidad: solo se restaura si nadie la ha cambiado desde que la pusimos (power-ups, eventos)
local function slowPlayer(hum: Humanoid, speed: number, seconds: number?)
	if hum.WalkSpeed > speed then
		hum:SetAttribute("SYM_SpeedBeforeSlow", hum.WalkSpeed)
	end
	hum.WalkSpeed = speed
	if seconds then
		task.delay(seconds, function()
			if hum.Parent and hum.WalkSpeed == speed then
				hum.WalkSpeed = hum:GetAttribute("SYM_SpeedBeforeSlow") or 16
			end
		end)
	end
end

local function unslowPlayer(hum: Humanoid, speed: number)
	if hum.WalkSpeed == speed then
		hum.WalkSpeed = hum:GetAttribute("SYM_SpeedBeforeSlow") or 16
	end
end

local function prepareModel(model: Model, meme: MemeLibrary.Meme, position: Vector3): number
	local ext = model:GetExtentsSize()
	local maxDim = math.max(ext.X, ext.Y, ext.Z)
	if maxDim > 0 then
		pcall(function()
			model:ScaleTo(model:GetScale() * (meme.targetScale / maxDim))
		end)
	end
	ext = model:GetExtentsSize()

	-- Rig de animación: una raíz anclada (la que mueven los runners con PivotTo) y un cuerpo soldado
	-- colgado de un Motor6D. El cliente (HazardAnimator) mueve Motor6D.Transform para que el meme
	-- camine, bote y se incline sin tocar la posición real que usa el servidor.
	local boxCFrame = model:GetBoundingBox()
	local rootCFrame = CFrame.new(boxCFrame.Position) * model:GetPivot().Rotation
	local root = Instance.new("Part")
	root.Name = "SYM_Root"
	local body = Instance.new("Part")
	body.Name = "SYM_Body"
	for _, anchor in ipairs({ root, body }) do
		anchor.Size = Vector3.new(1, 1, 1)
		anchor.Transparency = 1
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.Massless = true
		anchor.CFrame = rootCFrame
	end
	root.Anchored = true
	-- Los modelos con esqueleto conservan sus Motor6D (el cliente les mueve brazos y piernas);
	-- solo se suelda al cuerpo lo que no cuelga ya de otra pieza.
	local needsClothingHum = (model:FindFirstChildOfClass("Shirt")
		or model:FindFirstChildOfClass("Pants")
		or model:FindFirstChildOfClass("ShirtGraphic")
		or model:FindFirstChildOfClass("BodyColors")) ~= nil
	local descendants = model:GetDescendants()
	local jointed: { [Instance]: boolean } = {}
	for _, desc in ipairs(descendants) do
		if desc:IsA("LuaSourceContainer") then
			desc:Destroy()
		elseif desc:IsA("Humanoid") then
			if needsClothingHum then
				desc.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				desc.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
				desc.RequiresNeck = false
				desc.BreakJointsOnDeath = false
				desc.PlatformStand = true
				pcall(function() (desc :: any).EvaluateStateMachine = false end)
			else
				desc:Destroy()
			end
		elseif desc:IsA("JointInstance") or desc:IsA("WeldConstraint") then
			local joint = desc :: any
			local p0, p1 = joint.Part0, joint.Part1
			if p0 and p1 and p0 ~= p1 and p0:IsDescendantOf(model) and p1:IsDescendantOf(model) and not jointed[p1] then
				jointed[p1] = true
			else
				desc:Destroy()
			end
		end
	end
	for _, desc in ipairs(descendants) do
		if desc:IsA("BasePart") then
			desc.Anchored = false
			desc.CanCollide = false
			desc.Massless = true
			-- los golpes van por distancia: sin toques ni consultas; sin sombra en piezas pequeñas
			desc.CanTouch = false
			desc.CanQuery = false
			if desc.Size.Magnitude < 6 then desc.CastShadow = false end
			if not jointed[desc] then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = body
				weld.Part1 = desc
				weld.Parent = desc
			end
		end
	end
	local motor = Instance.new("Motor6D")
	motor.Name = "SYM_Wobble"
	motor.Part0 = root
	motor.Part1 = body
	motor.Parent = root
	root.Parent = model
	body.Parent = model
	model.PrimaryPart = root
	model:SetAttribute("SYM_Height", ext.Y)
	model:SetAttribute("SYM_Fly", FLYING_BEHAVIORS[meme.behavior] == true)
	-- Con streaming activado un modelo puede llegar a trozos; los hazards se envían enteros y siempre
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	CollectionService:AddTag(model, "SYM_Hazard")
	model.Name = "SYM_Hazard_" .. meme.id
	local pivotY = FLOOR_Y + ext.Y / 2
	model:PivotTo(CFrame.lookAt(Vector3.new(position.X, pivotY, position.Z), Vector3.new(0, pivotY, 0)))
	model:SetAttribute("SYM_Hazard", meme.id)
	return ext.Y / 2
end

---------------------------------------------------------------- 1. CRISTIANO RONALDO (SIUU)
local function runSiuu(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt = 1 / 30
	local state, stateTimer = "patrol", 0
	local patrolTarget = Vector3.new(0, FLOOR_Y, 0)
	repeat
		task.wait(dt)
		stateTimer += dt
		local pos = model:GetPivot().Position
		if state == "patrol" then
			local flatDist = (Vector3.new(patrolTarget.X, 0, patrolTarget.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
			if flatDist > 5 and stateTimer < 3.5 then
				local step = safeUnit(patrolTarget - pos) * meme.speed * dt
				pos = Vector3.new(pos.X + step.X, FLOOR_Y + model:GetExtentsSize().Y / 2, pos.Z + step.Z)
				model:PivotTo(CFrame.lookAt(pos, Vector3.new(patrolTarget.X, pos.Y, patrolTarget.Z)))
			else
				state = "charging"
				stateTimer = 0
			end
		elseif state == "charging" then
			local wobble = math.sin(stateTimer * 20) * 0.5
			model:PivotTo(CFrame.new(pos.X + wobble, pos.Y, pos.Z))
			if stateTimer >= 1.0 then
				state = "jump_slam"
				stateTimer = 0
			end
		elseif state == "jump_slam" then
			local jumpY = FLOOR_Y + model:GetExtentsSize().Y / 2 + math.sin(math.clamp(stateTimer * 3.14, 0, 3.14)) * 18
			model:PivotTo(CFrame.new(pos.X, jumpY, pos.Z))
			if stateTimer >= 1.0 and MemeFactory.Active then
				local ring = Instance.new("Part")
				ring.Shape = Enum.PartType.Cylinder
				ring.Material = Enum.Material.SmoothPlastic
				ring.Color = Color3.fromRGB(255, 220, 40)
				ring.Transparency = 0.2
				ring.Anchored = true
				ring.CanCollide = false
				ring.Size = Vector3.new(0.6, 6, 6)
				ring.CFrame = CFrame.new(pos.X, FLOOR_Y + 0.5, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
				ring.Parent = workspace
				Breakables.Blast(Vector3.new(pos.X, FLOOR_Y, pos.Z), meme.attackRadius * 0.7, 70)
				task.spawn(function()
					local maxR = meme.attackRadius
					local curR = 6
					for _ = 1, 16 do
						task.wait(1 / 30)
						curR += (maxR - curR) * 0.25
						if ring.Parent then
							ring.Size = Vector3.new(0.6, curR * 2, curR * 2)
							ring.Transparency = 0.2 + (curR / maxR) * 0.7
						end
					end
					ring:Destroy()
				end)
				for _, player in ipairs(PlayerService.GetAlivePlayers()) do
					local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					if hrp then
						local dist = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
						if dist <= meme.attackRadius then
							DamageService.ApplyDamage(player, meme.damage, (hrp.Position - pos).Unit, meme.knockback, "SIUUU (Cristiano)")
						end
					end
				end
				local alive = PlayerService.GetAlivePlayers()
				local tHrp = pickRandomRoot()
				patrolTarget = tHrp and tHrp.Position or Vector3.new(math.random(-50, 50), FLOOR_Y, math.random(-50, 50))
				state = "patrol"
				stateTimer = 0
			end
		end
	until stopSignal()
end

---------------------------------------------------------------- 2. MESSI (DRIBBLE)
local function runDribble(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, t, kickTimer = 1 / 30, 0, 0
	repeat
		task.wait(dt)
		t += dt
		kickTimer += dt
		local pos = model:GetPivot().Position
		local alive = PlayerService.GetAlivePlayers()
		local targetHrp, minDist = nil, math.huge
		for _, p in ipairs(alive) do
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				local d = (hrp.Position - pos).Magnitude
				if d < minDist then minDist = d; targetHrp = hrp end
			end
		end
		if targetHrp then
			local tpos = targetHrp.Position
			local flat = (Vector3.new(tpos.X, 0, tpos.Z) - Vector3.new(pos.X, 0, pos.Z))
			local perp = safeUnit(Vector3.new(-flat.Z, 0, flat.X))
			local zig = perp * math.sin(t * 8) * 12
			local moveVec = (safeUnit(flat) * meme.speed + zig) * dt
			pos = Vector3.new(pos.X + moveVec.X, FLOOR_Y + model:GetExtentsSize().Y / 2, pos.Z + moveVec.Z)
			model:PivotTo(CFrame.lookAt(pos, Vector3.new(tpos.X, pos.Y, tpos.Z)))
			if MemeFactory.Active and minDist <= meme.attackRadius then
				local pl = Players:GetPlayerFromCharacter(targetHrp.Parent)
				if pl then DamageService.ApplyDamage(pl, meme.damage, safeUnit(flat), meme.knockback, "Regate de Messi") end
			end
			if kickTimer >= 3.2 and MemeFactory.Active then
				kickTimer = 0
				local ball = Instance.new("Part")
				ball.Shape = Enum.PartType.Ball
				ball.Size = Vector3.new(2.4, 2.4, 2.4)
				ball.Color = Color3.fromRGB(255, 255, 255)
				ball.Material = Enum.Material.SmoothPlastic
				ball.Position = pos + Vector3.new(0, 1.5, 0)
				ball.Anchored = true
				ball.CanCollide = false
				ball.Parent = workspace
				task.spawn(function()
					local bdir = safeUnit(tpos - ball.Position)
					for _ = 1, 26 do
						task.wait(1 / 30)
						if not ball.Parent then break end
						ball.Position = ball.Position + bdir * 60 * (1 / 30)
						for _, p in ipairs(PlayerService.GetAlivePlayers()) do
							local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
							if h and (h.Position - ball.Position).Magnitude <= 5 then
								DamageService.ApplyDamage(p, 25, bdir, 70, "Disparo de Messi")
								ball:Destroy()
								break
							end
						end
					end
					if ball.Parent then ball:Destroy() end
				end)
			end
		end
	until stopSignal()
end

---------------------------------------------------------------- 3. TRIPPI TROPPI (SHAPESHIFTER)
local function runShapeshifter(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, t = 1 / 30, 0
	-- la escala con la que nació (ya ajustada a su tamaño): el pulso va sobre ella, sin realimentarse
	local baseScale = model:GetScale()
	local lastScaleAt = 0
	repeat
		task.wait(dt)
		t += dt
		local pos = model:GetPivot().Position
		-- reescalar 92 piezas es caro de replicar: ~6 veces por segundo basta para que se vea latir
		if t - lastScaleAt >= 0.16 then
			lastScaleAt = t
			local scaleMod = 1 + math.sin(t * 5) * 0.4
			pcall(function() model:ScaleTo(baseScale * scaleMod) end)
		end

		local alive = PlayerService.GetAlivePlayers()
		local targetHrp = nearestRoot(model:GetPivot().Position)
		if targetHrp then
			local tpos = targetHrp.Position
			local dir = (Vector3.new(tpos.X, 0, tpos.Z) - Vector3.new(pos.X, 0, pos.Z))
			local spiral = safeUnit(Vector3.new(-dir.Z, 0, dir.X)) * math.cos(t * 6) * 10
			local step = (safeUnit(dir) * meme.speed + spiral) * dt
			pos = Vector3.new(pos.X + step.X, FLOOR_Y + model:GetExtentsSize().Y / 2, pos.Z + step.Z)
			model:PivotTo(CFrame.lookAt(pos, pos + safeUnit(dir)))

			if MemeFactory.Active and dir.Magnitude <= meme.attackRadius then
				local pl = Players:GetPlayerFromCharacter(targetHrp.Parent)
				if pl then DamageService.ApplyDamage(pl, meme.damage, safeUnit(dir), meme.knockback, "Mutación Trippi Troppi") end
			end
		end
	until stopSignal()
end

---------------------------------------------------------------- 4. BOMBOMBINI GUSINI (AERIAL DIVE)
local function runAerialDive(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, t, diveTimer = 1 / 30, 0, 0
	local state = "fly" -- fly -> diving -> recovering
	local diveTarget = Vector3.new(0, FLOOR_Y, 0)
	repeat
		task.wait(dt)
		t += dt
		diveTimer += dt
		local pos = model:GetPivot().Position
		if state == "fly" then
			local fx = math.cos(t * 0.8) * 65
			local fz = math.sin(t * 0.8) * 65
			model:PivotTo(CFrame.lookAt(Vector3.new(fx, 40, fz), Vector3.new(fx - math.sin(t * 0.8), 40, fz + math.cos(t * 0.8))))
			if diveTimer >= 4 and MemeFactory.Active then
				diveTimer = 0
				local alive = PlayerService.GetAlivePlayers()
				local tH = pickRandomRoot()
				diveTarget = tH and tH.Position or Vector3.new(0, FLOOR_Y, 0)
				state = "diving"
				-- aviso donde va a caer en picado, mientras dura el picado
				local diveTime = (diveTarget - pos).Magnitude / math.max(meme.speed * 1.5, 1)
				spawnRingTelegraph(Vector3.new(diveTarget.X, FLOOR_Y, diveTarget.Z), meme.attackRadius, Color3.fromRGB(255, 170, 60), diveTime + 0.3)
			end
		elseif state == "diving" then
			local diff = (diveTarget - pos)
			if diff.Magnitude > 6 then
				local step = diff.Unit * meme.speed * 1.5 * dt
				pos = pos + step
				model:PivotTo(CFrame.lookAt(pos, diveTarget))
			else
				state = "recovering"
				diveTimer = 0
				Breakables.Blast(diveTarget, meme.attackRadius, 80)
				local boom = Instance.new("Explosion")
				-- sin esto la explosión rompe las articulaciones y mata al instante (se salta escudos y DamageService)
				boom.DestroyJointRadiusPercent = 0
				boom.Position = diveTarget
				boom.BlastRadius = meme.attackRadius
				boom.BlastPressure = 0
				boom.Parent = workspace
				for _, pl in ipairs(PlayerService.GetAlivePlayers()) do
					local h = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
					if h and (h.Position - diveTarget).Magnitude <= meme.attackRadius then
						DamageService.ApplyDamage(pl, meme.damage, (h.Position - diveTarget).Unit, meme.knockback, "Picado Bombombini Gusini")
					end
				end
			end
		elseif state == "recovering" then
			pos = pos + Vector3.new(0, 30 * dt, 0)
			model:PivotTo(CFrame.new(pos))
			if pos.Y >= 40 then state = "fly"; diveTimer = 0 end
		end
	until stopSignal()
end

---------------------------------------------------------------- 5. BRR BRR PATAPIM (EARTHQUAKE ROOTS)
local function runEarthquakeRoots(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, stompTimer = 1 / 30, 0
	repeat
		task.wait(dt)
		stompTimer += dt
		local pos = model:GetPivot().Position
		local alive = PlayerService.GetAlivePlayers()
		local tH = nearestRoot(model:GetPivot().Position)
		if tH then
			local flat = (Vector3.new(tH.Position.X, 0, tH.Position.Z) - Vector3.new(pos.X, 0, pos.Z))
			if flat.Magnitude > 8 then
				pos = pos + safeUnit(flat) * meme.speed * dt
				model:PivotTo(CFrame.lookAt(pos, Vector3.new(tH.Position.X, pos.Y, tH.Position.Z)))
			end
		end
		if stompTimer >= 4 and MemeFactory.Active then
			stompTimer = 0
			for _, p in ipairs(PlayerService.GetAlivePlayers()) do
				local h = rootOf(p)
				if h then
					local spot = h.Position
					spawnRingTelegraph(spot, 4, Color3.fromRGB(120, 220, 60), 0.9)
					task.delay(0.9, function()
						if stopSignal() or not MemeFactory.Active then return end
						local root = Instance.new("Part")
						root.Size = Vector3.new(3, 10, 3)
						root.Material = Enum.Material.Wood
						root.Color = Color3.fromRGB(60, 110, 35)
						root.Position = Vector3.new(spot.X, FLOOR_Y + 1, spot.Z)
						root.Anchored = true
						root.CanCollide = false
						root.Parent = workspace
						Debris:AddItem(root, 2.5)
						local now = rootOf(p)
						if now and (Vector3.new(now.Position.X, 0, now.Position.Z) - Vector3.new(spot.X, 0, spot.Z)).Magnitude <= 4 then
							DamageService.ApplyDamage(p, meme.damage, Vector3.new(0, 1, 0), meme.knockback, "Raíces Patapim")
						end
					end)
				end
			end
		end
	until stopSignal()
end

---------------------------------------------------------------- 6. CHIMPANZINI BANANINI (BANANA LAUNCHER)
local function runBananaLauncher(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, dropTimer = 1 / 30, 0
	repeat
		task.wait(dt)
		dropTimer += dt
		local pos = model:GetPivot().Position
		local angle = math.sin(os.clock() * 3) * math.pi
		pos = pos + Vector3.new(math.cos(angle), 0, math.sin(angle)) * meme.speed * dt
		model:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(math.cos(angle), 0, math.sin(angle))))

		if dropTimer >= 2.5 and MemeFactory.Active then
			dropTimer = 0
			local peel = Instance.new("Part")
			peel.Shape = Enum.PartType.Cylinder
			peel.Size = Vector3.new(0.4, 3, 3)
			peel.Color = Color3.fromRGB(255, 230, 20)
			peel.Material = Enum.Material.SmoothPlastic
			peel.CFrame = CFrame.new(pos.X, FLOOR_Y + 0.2, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
			peel.Anchored = true
			peel.CanCollide = false
			peel.Parent = workspace
			Debris:AddItem(peel, 8)
			task.spawn(function()
				while peel.Parent do
					task.wait(0.1)
					for _, p in ipairs(PlayerService.GetAlivePlayers()) do
						local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
						if h and (h.Position - peel.Position).Magnitude <= 3.5 then
							DamageService.ApplyDamage(p, meme.damage, Vector3.new(math.random(-1, 1), 0.5, math.random(-1, 1)).Unit, meme.knockback, "Plátano Chimpanzini")
							peel:Destroy()
							break
						end
					end
				end
			end)
		end
	until stopSignal()
end

---------------------------------------------------------------- 7. CAPPUCCINO ASSASSINO (NINJA DASH)
local function runNinjaDash(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, dashTimer = 1 / 30, 0
	repeat
		task.wait(dt)
		dashTimer += dt
		if dashTimer >= 3.0 and MemeFactory.Active then
			dashTimer = 0
			local alive = PlayerService.GetAlivePlayers()
			local targetH = pickRandomRoot()
			if targetH then
				local marked = targetH.Position
				spawnRingTelegraph(marked, 5, Color3.fromRGB(170, 60, 255), 0.7)
				task.wait(0.7)
				if stopSignal() or not targetH.Parent then continue end
				if (targetH.Position - marked).Magnitude > 6 then
					model:PivotTo(CFrame.lookAt(marked, targetH.Position))
					continue
				end
				local behindPos = targetH.Position - targetH.CFrame.LookVector * 4
				model:PivotTo(CFrame.lookAt(behindPos, targetH.Position))
				local pl = Players:GetPlayerFromCharacter(targetH.Parent)
				if pl then
					DamageService.ApplyDamage(pl, meme.damage, targetH.CFrame.LookVector, meme.knockback, "Katana Cappuccino")
				end
			end
		end
	until stopSignal()
end

---------------------------------------------------------------- 8. LIRILI LARILA (SONIC SLOW)
local function runSonicSlow(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, t = 1 / 30, 0
	repeat
		task.wait(dt)
		t += dt
		local pos = model:GetPivot().Position
		local alive = PlayerService.GetAlivePlayers()
		local tH = nearestRoot(model:GetPivot().Position)
		if tH then
			local flat = (Vector3.new(tH.Position.X, 0, tH.Position.Z) - Vector3.new(pos.X, 0, pos.Z))
			pos = pos + safeUnit(flat) * meme.speed * dt
			model:PivotTo(CFrame.lookAt(pos, Vector3.new(tH.Position.X, pos.Y, tH.Position.Z)))
			if MemeFactory.Active and flat.Magnitude <= meme.attackRadius then
				for _, pl in ipairs(alive) do
					local h = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
					local hum = pl.Character and pl.Character:FindFirstChildOfClass("Humanoid")
					if h and (h.Position - pos).Magnitude <= meme.attackRadius then
						DamageService.ApplyDamage(pl, meme.damage, safeUnit(flat), meme.knockback, "Onda Lirili Larila")
						if hum then slowPlayer(hum, 6, 2.5) end
					end
				end
			end
		end
	until stopSignal()
end

---------------------------------------------------------------- 9. DOGE (COIN STORM)
local function runCoinStorm(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, coinTimer = 1 / 30, 0
	repeat
		task.wait(dt)
		coinTimer += dt
		local pos = model:GetPivot().Position
		pos = pos + Vector3.new(math.cos(os.clock() * 4), 0, math.sin(os.clock() * 4)) * meme.speed * dt
		model:PivotTo(CFrame.new(pos))
		if coinTimer >= 2.8 and MemeFactory.Active then
			coinTimer = 0
			for _ = 1, 5 do
				local coin = Instance.new("Part")
				coin.Shape = Enum.PartType.Cylinder
				coin.Size = Vector3.new(0.6, 2.5, 2.5)
				coin.Color = Color3.fromRGB(255, 215, 0)
				coin.Material = Enum.Material.SmoothPlastic
				coin.Position = pos + Vector3.new(math.random(-15, 15), 10, math.random(-15, 15))
				coin.Anchored = false
				coin.CanCollide = true
				coin.Parent = workspace
				-- la física la lleva el servidor: un cliente cercano no puede mover la moneda contra otros
				coin:SetNetworkOwner(nil)
				Debris:AddItem(coin, 5)
				coin.Touched:Connect(function(hit)
					local p = Players:GetPlayerFromCharacter(hit.Parent)
					if p and PlayerService.IsAlive(p) then
						DamageService.ApplyDamage(p, meme.damage, (hit.Position - pos).Unit, meme.knockback, "Doge Coin Explosion")
						coin:Destroy()
					end
				end)
			end
		end
	until stopSignal()
end

---------------------------------------------------------------- 10. GRUMPY CAT (DEPRESSION AURA)
local function runDepressionAura(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt = 1 / 30
	repeat
		task.wait(dt)
		local pos = model:GetPivot().Position
		if MemeFactory.Active then
			for _, p in ipairs(PlayerService.GetAlivePlayers()) do
				local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if h and (h.Position - pos).Magnitude <= meme.attackRadius then
					DamageService.ApplyDamage(p, meme.damage * dt * 2, Vector3.zero, 0, "Aura Grumpy Cat")
					if hum then slowPlayer(hum, 6) end
				elseif hum then
					unslowPlayer(hum, 6)
				end
			end
		end
	until stopSignal()
end

---------------------------------------------------------------- 11. NYAN CAT (RAINBOW TRAIL)
local function runRainbowTrail(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, t = 1 / 30, 0
	local colors = { Color3.fromRGB(255, 0, 0), Color3.fromRGB(255, 127, 0), Color3.fromRGB(255, 255, 0), Color3.fromRGB(0, 255, 0), Color3.fromRGB(0, 0, 255), Color3.fromRGB(139, 0, 255) }
	repeat
		task.wait(dt)
		t += dt
		local pos = Vector3.new(math.cos(t * 1.2) * 70, 8, math.sin(t * 1.2) * 70)
		model:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(-math.sin(t * 1.2), 0, math.cos(t * 1.2))))
		if MemeFactory.Active and math.floor(t * 30) % 3 == 0 then
			local dot = Instance.new("Part")
			dot.Shape = Enum.PartType.Ball
			dot.Size = Vector3.new(3, 3, 3)
			dot.Material = Enum.Material.SmoothPlastic
			dot.Color = colors[math.random(#colors)]
			dot.Position = pos
			dot.Anchored = true
			dot.CanCollide = false
			dot.Parent = workspace
			Debris:AddItem(dot, 4.5)
			task.spawn(function()
				while dot.Parent do
					task.wait(0.1)
					for _, p in ipairs(PlayerService.GetAlivePlayers()) do
						local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
						if h and (h.Position - dot.Position).Magnitude <= 4 then
							DamageService.ApplyDamage(p, meme.damage, safeUnit(h.Position - dot.Position), meme.knockback, "Arcoíris Nyan Cat")
							dot:Destroy()
							break
						end
					end
				end
			end)
		end
	until stopSignal()
end

---------------------------------------------------------------- 12. PEPE (TOXIC BUBBLES)
local function runToxicBubbles(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, bubbleTimer = 1 / 30, 0
	repeat
		task.wait(dt)
		bubbleTimer += dt
		if bubbleTimer >= 2.5 and MemeFactory.Active then
			bubbleTimer = 0
			local pos = model:GetPivot().Position
			local bubble = Instance.new("Part")
			bubble.Shape = Enum.PartType.Ball
			bubble.Size = Vector3.new(3.5, 3.5, 3.5)
			bubble.Color = Color3.fromRGB(80, 220, 60)
			bubble.Transparency = 0.4
			bubble.Material = Enum.Material.ForceField
			bubble.Position = pos + Vector3.new(0, 2, 0)
			bubble.Anchored = true
			bubble.CanCollide = false
			bubble.Parent = workspace
			Debris:AddItem(bubble, 6)
			task.spawn(function()
				local angle = math.random() * math.pi * 2
				local bdir = Vector3.new(math.cos(angle), 0, math.sin(angle))
				for _ = 1, 60 do
					task.wait(1 / 30)
					if not bubble.Parent then break end
					bubble.Position = bubble.Position + bdir * 25 * (1 / 30)
					for _, p in ipairs(PlayerService.GetAlivePlayers()) do
						local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
						if h and (h.Position - bubble.Position).Magnitude <= 4.5 then
							DamageService.ApplyDamage(p, meme.damage, bdir, meme.knockback, "Burbuja Tóxica Pepe")
							bubble:Destroy()
							break
						end
					end
				end
			end)
		end
	until stopSignal()
end

---------------------------------------------------------------- 13. SHREK (SWAMP SLAM - MÍTICO)
local function runSwampSlam(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, slamTimer = 1 / 30, 0
	repeat
		task.wait(dt)
		slamTimer += dt
		local pos = model:GetPivot().Position
		local alive = PlayerService.GetAlivePlayers()
		local tH = nearestRoot(model:GetPivot().Position)
		if tH then
			local flat = (Vector3.new(tH.Position.X, 0, tH.Position.Z) - Vector3.new(pos.X, 0, pos.Z))
			pos = pos + safeUnit(flat) * meme.speed * dt
			model:PivotTo(CFrame.lookAt(pos, Vector3.new(tH.Position.X, pos.Y, tH.Position.Z)))
		end
		if slamTimer >= 3.5 and MemeFactory.Active then
			slamTimer = 0
			spawnRingTelegraph(pos, meme.attackRadius, Color3.fromRGB(110, 200, 40), 0.8)
			task.wait(0.8)
			if stopSignal() then break end
			pos = model:GetPivot().Position
			Breakables.Blast(pos, meme.attackRadius, 65)
			-- Pantano sísmico expansivo
			local mud = Instance.new("Part")
			mud.Shape = Enum.PartType.Cylinder
			mud.Size = Vector3.new(0.6, meme.attackRadius * 2, meme.attackRadius * 2)
			mud.Color = Color3.fromRGB(80, 110, 40)
			mud.Material = Enum.Material.Mud
			mud.CFrame = CFrame.new(pos.X, FLOOR_Y + 0.3, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
			mud.Anchored = true
			mud.CanCollide = false
			mud.Parent = workspace
			Debris:AddItem(mud, 3.5)
			for _, p in ipairs(PlayerService.GetAlivePlayers()) do
				local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if h and (h.Position - pos).Magnitude <= meme.attackRadius then
					DamageService.ApplyDamage(p, meme.damage, (h.Position - pos).Unit, meme.knockback, "Pisotón de Shrek")
				end
			end
		end
	until stopSignal()
end

---------------------------------------------------------------- 14. RICKROLL (DANCE BLAST - MÍTICO)
local function runDanceBlast(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, spin, noteTimer = 1 / 30, 0, 0
	repeat
		task.wait(dt)
		spin += math.rad(450) * dt
		noteTimer += dt
		local pos = model:GetPivot().Position
		pos = pos + Vector3.new(math.sin(os.clock() * 2), 0, math.cos(os.clock() * 2)) * meme.speed * dt
		model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, spin, 0))

		if noteTimer >= 2.0 and MemeFactory.Active then
			noteTimer = 0
			for i = 1, 6 do
				local a = (i / 6) * math.pi * 2
				local note = Instance.new("Part")
				note.Size = Vector3.new(1.8, 1.8, 1.8)
				note.Color = Color3.fromRGB(255, 120, 50)
				note.Material = Enum.Material.SmoothPlastic
				note.Position = pos + Vector3.new(0, 2, 0)
				note.Anchored = true
				note.CanCollide = false
				note.Parent = workspace
				Debris:AddItem(note, 3)
				task.spawn(function()
					local dir = Vector3.new(math.cos(a), 0, math.sin(a))
					for _ = 1, 30 do
						task.wait(1 / 30)
						if not note.Parent then break end
						if not MemeFactory.Active then note:Destroy() break end
						note.Position = note.Position + dir * 40 * (1 / 30)
						for _, pl in ipairs(PlayerService.GetAlivePlayers()) do
							local h = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
							if h and (h.Position - note.Position).Magnitude <= 3.5 then
								DamageService.ApplyDamage(pl, meme.damage, dir, meme.knockback, "Notas Sónicas Rickroll")
								note:Destroy()
								break
							end
						end
					end
				end)
			end
		end
	until stopSignal()
end

---------------------------------------------------------------- 15-21. OTROS RUNNERS (Chaser, Whirlwind, Ricochet, Bomber, Puddle, Mewing)
local function runChaser(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt = 1 / 30
	repeat
		task.wait(dt)
		local pos = model:GetPivot().Position
		local alive = PlayerService.GetAlivePlayers()
		local tH = nearestRoot(model:GetPivot().Position)
		if tH then
			local flat = (Vector3.new(tH.Position.X, 0, tH.Position.Z) - Vector3.new(pos.X, 0, pos.Z))
			pos = pos + safeUnit(flat) * math.min(meme.speed * dt, flat.Magnitude)
			model:PivotTo(CFrame.lookAt(pos, Vector3.new(tH.Position.X, pos.Y, tH.Position.Z)))
			if MemeFactory.Active and flat.Magnitude <= meme.attackRadius then
				local pl = Players:GetPlayerFromCharacter(tH.Parent)
				if pl then DamageService.ApplyDamage(pl, meme.damage, safeUnit(flat), meme.knockback, meme.display) end
			end
		end
	until stopSignal()
end

local function runWhirlwind(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, spin = 1 / 30, 0
	repeat
		task.wait(dt)
		spin += math.rad(720) * dt
		local pos = model:GetPivot().Position
		model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, spin, 0))
		if MemeFactory.Active then
			for _, p in ipairs(PlayerService.GetAlivePlayers()) do
				local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if h and (h.Position - pos).Magnitude <= meme.attackRadius then
					local diff = (h.Position - pos)
					DamageService.ApplyDamage(p, meme.damage, (diff.Unit + Vector3.new(0, 0.7, 0)).Unit, meme.knockback, "Torbellino Ballerina")
				end
			end
		end
	until stopSignal()
end

local function runRicochet(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt = 1 / 30
	local a = math.random() * math.pi * 2
	local dir = Vector3.new(math.cos(a), 0, math.sin(a)).Unit
	repeat
		task.wait(dt)
		local pos = model:GetPivot().Position + dir * meme.speed * dt
		if pos.Magnitude > Config.ArenaRadius - 10 then
			dir = -dir
		end
		model:PivotTo(CFrame.lookAt(pos, pos + dir))
		if MemeFactory.Active then
			for _, p in ipairs(PlayerService.GetAlivePlayers()) do
				local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if h and (h.Position - pos).Magnitude <= meme.attackRadius then
					DamageService.ApplyDamage(p, meme.damage, dir, meme.knockback, "Embestida Tralalero")
				end
			end
		end
	until stopSignal()
end

local function runBomber(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, a, timer = 1 / 30, 0, 0
	repeat
		task.wait(dt)
		a += dt * 0.7
		timer += dt
		local pos = Vector3.new(math.cos(a) * 70, 42, math.sin(a) * 70)
		model:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(-math.sin(a), 0, math.cos(a))))
		if timer >= 3.5 and MemeFactory.Active then
			timer = 0
			local alive = PlayerService.GetAlivePlayers()
			local tPos = (function() local r = pickRandomRoot() return r and r.Position or Vector3.new(0, FLOOR_Y, 0) end)()
			-- la bomba cae justo donde marca el aviso, tras un momento para apartarse
			-- 0,7 s colgada + ~0,65 s de caída desde 42 studs: el aviso dura 2 s para cubrirlo con margen
			spawnRingTelegraph(Vector3.new(tPos.X, FLOOR_Y, tPos.Z), meme.attackRadius, Color3.fromRGB(60, 60, 60), 2)
			local bomb = Instance.new("Part")
			bomb.Shape = Enum.PartType.Ball
			bomb.Size = Vector3.new(3, 3, 3)
			bomb.Color = Color3.fromRGB(30, 30, 30)
			bomb.Position = Vector3.new(tPos.X, 42, tPos.Z)
			bomb.Anchored = true
			task.delay(0.7, function()
				if bomb.Parent then
					bomb.Anchored = false
					bomb:SetNetworkOwner(nil)
				end
			end)
			bomb.Parent = workspace
			Debris:AddItem(bomb, 4)
			local exploded = false
			bomb.Touched:Connect(function()
				if exploded then return end
				exploded = true
				Breakables.Blast(bomb.Position, meme.attackRadius, 90)
				local ex = Instance.new("Explosion")
				-- sin esto la explosión rompe las articulaciones y mata al instante (se salta escudos y DamageService)
				ex.DestroyJointRadiusPercent = 0
				ex.BlastPressure = 0 -- el empuje ya lo da DamageService
				ex.Position = bomb.Position
				ex.BlastRadius = meme.attackRadius
				ex.Parent = workspace
				for _, pl in ipairs(PlayerService.GetAlivePlayers()) do
					local h = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
					if h and (h.Position - bomb.Position).Magnitude <= meme.attackRadius then
						DamageService.ApplyDamage(pl, meme.damage, (h.Position - bomb.Position).Unit, meme.knockback, "Bomba Crocodilo")
					end
				end
				bomb:Destroy()
			end)
		end
	until stopSignal()
end

local function runPuddle(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt = 1 / 30
	repeat
		task.wait(dt)
		local pos = model:GetPivot().Position
		if MemeFactory.Active then
			for _, p in ipairs(PlayerService.GetAlivePlayers()) do
				local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if h and (h.Position - pos).Magnitude <= meme.attackRadius then
					DamageService.ApplyDamage(p, meme.damage * dt * 2, Vector3.zero, 0, "Fango Grimace")
				end
			end
		end
	until stopSignal()
end

local function runMewingAura(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt = 1 / 30
	repeat
		task.wait(dt)
		local pos = model:GetPivot().Position
		if MemeFactory.Active then
			for _, p in ipairs(PlayerService.GetAlivePlayers()) do
				local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if h and (h.Position - pos).Magnitude <= meme.attackRadius then
					DamageService.ApplyDamage(p, meme.damage * dt * 1.5, Vector3.zero, 0, "Mewing Sigma")
					if hum then slowPlayer(hum, 9) end
				elseif hum then
					unslowPlayer(hum, 9)
				end
			end
		end
	until stopSignal()
end

---------------------------------------------------------------- MAPEO COMPLETO DE RUNNERS
---------------------------------------------------------------- NUEVOS COMPORTAMIENTOS (10 MEMES)


-- Congela a un jugador dentro de un bloque de hielo (quieto) y luego el hielo estalla en cubitos
local function freezePlayer(p: Player, seconds: number)
	local char = p.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hrp or char:FindFirstChild("SYM_IceBlock") then return end
	local ice = Instance.new("Part")
	ice.Name = "SYM_IceBlock"
	ice.Size = Vector3.new(5, 7, 5)
	ice.Color = Color3.fromRGB(170, 225, 255)
	ice.Material = Enum.Material.SmoothPlastic
	ice.Transparency = 0.35
	ice.Anchored = true
	ice.CanCollide = false
	ice.CanQuery = false
	ice.CanTouch = false
	ice.CFrame = hrp.CFrame * CFrame.new(0, 0.5, 0)
	ice.Parent = char
	hrp.Anchored = true
	task.delay(seconds, function()
		if hrp.Parent then hrp.Anchored = false end
		if ice.Parent then
			for _ = 1, 8 do
				local shard = Instance.new("Part")
				shard.Size = Vector3.new(1, 1, 1)
				shard.Color = ice.Color
				shard.Material = Enum.Material.SmoothPlastic
				shard.Transparency = 0.3
				shard.CanCollide = false
				shard.CanQuery = false
				shard.CanTouch = false
				shard.CFrame = ice.CFrame * CFrame.new((math.random() - 0.5) * 4, (math.random() - 0.5) * 6, (math.random() - 0.5) * 4)
				shard.Parent = workspace
				shard.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * 30, 20, (math.random() - 0.5) * 30)
				Debris:AddItem(shard, 1.5)
			end
			ice:Destroy()
		end
	end)
end

local function runFreezeBlast(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt = 1 / 30
	local timer = 0
	local targetAngle = math.random() * math.pi * 2
	repeat
		task.wait(dt)
		timer += dt
		local pos = model:GetPivot().Position
		local nextPos = Vector3.new(
			pos.X + math.cos(targetAngle) * meme.speed * dt,
			pos.Y,
			pos.Z + math.sin(targetAngle) * meme.speed * dt
		)
		if Vector3.new(nextPos.X, 0, nextPos.Z).Magnitude > (Config.ArenaRadius - 12) then
			targetAngle += math.pi * 0.75
		else
			model:PivotTo(CFrame.lookAt(nextPos, nextPos + Vector3.new(math.cos(targetAngle), 0, math.sin(targetAngle))))
		end
		if MemeFactory.Active and timer >= 3.0 then
			timer = 0
			spawnRingTelegraph(pos, meme.attackRadius, meme.color, 0.85)
			task.delay(0.75, function()
				if stopSignal() or not MemeFactory.Active then return end
				local blastPos = pos
				for _, p in ipairs(PlayerService.GetAlivePlayers()) do
					local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if h and (h.Position - blastPos).Magnitude <= meme.attackRadius then
						if DamageService.ApplyDamage(p, meme.damage, h.Position - blastPos, 0, meme.display) then
							freezePlayer(p, 1.5) -- ¡congelado!
						end
					end
				end
			end)
		end
	until stopSignal()
end

local function runCosmicOrbit(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt = 1 / 30
	local orbitAngle = 0
	local orbs: { Part } = {}
	for i = 1, 3 do
		local orb = Instance.new("Part")
		orb.Name = "SYM_CosmicOrb"
		orb.Shape = Enum.PartType.Ball
		orb.Size = Vector3.new(3.2, 3.2, 3.2)
		orb.Material = Enum.Material.SmoothPlastic
		orb.Color = meme.color
		orb.Anchored = true
		orb.CanCollide = false
		orb.CanQuery = false
		orb.Parent = model
		table.insert(orbs, orb)
	end
	repeat
		task.wait(dt)
		orbitAngle += dt * 3.2
		local pos = model:GetPivot().Position
		local moveVec = Vector3.new(math.cos(orbitAngle * 0.3), 0, math.sin(orbitAngle * 0.3)) * (meme.speed * 0.65 * dt)
		local nextPos = pos + moveVec
		if Vector3.new(nextPos.X, 0, nextPos.Z).Magnitude > (Config.ArenaRadius - 18) then
			nextPos = Vector3.new(pos.X * 0.9, pos.Y, pos.Z * 0.9)
		end
		model:PivotTo(CFrame.new(nextPos) * CFrame.Angles(0, orbitAngle, 0))
		for idx, orb in ipairs(orbs) do
			local a = orbitAngle + (idx - 1) * (math.pi * 2 / 3)
			local op = Vector3.new(nextPos.X + math.cos(a) * meme.attackRadius * 0.7, FLOOR_Y + 3, nextPos.Z + math.sin(a) * meme.attackRadius * 0.7)
			orb.Position = op
			if MemeFactory.Active then
				for _, p in ipairs(PlayerService.GetAlivePlayers()) do
					local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if h and (h.Position - op).Magnitude <= 5.0 then
						DamageService.ApplyDamage(p, meme.damage, h.Position - op, meme.knockback, meme.display)
					end
				end
			end
		end
	until stopSignal()
	-- al parar (o congelarlo un objeto) los orbes se van; si no, cada pausa dejaba 3 orbes muertos pegados
	for _, orb in ipairs(orbs) do orb:Destroy() end
end

local function runWaterSplash(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt = 1 / 30
	-- altura del suelo, no la de ahora: si lo congelaron en mitad de un salto, no debe quedarse flotando
	local baseY = FLOOR_Y + model:GetExtentsSize().Y / 2
	local timer = 0
	repeat
		task.wait(dt)
		timer += dt
		local pos = model:GetPivot().Position
		local nearest: BasePart? = nil
		local bestDist = math.huge
		for _, p in ipairs(PlayerService.GetAlivePlayers()) do
			local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if h then
				local d = (h.Position - pos).Magnitude
				if d < bestDist then
					bestDist = d
					nearest = h
				end
			end
		end
		if nearest then
			local dir = Vector3.new(nearest.Position.X - pos.X, 0, nearest.Position.Z - pos.Z)
			if dir.Magnitude > 0.1 then
				dir = safeUnit(dir)
				local hop = math.abs(math.sin(timer * 3.5)) * 7
				local np = Vector3.new(pos.X + dir.X * meme.speed * dt, baseY + hop, pos.Z + dir.Z * meme.speed * dt)
				model:PivotTo(CFrame.lookAt(np, np + dir))
			end
		end
		if MemeFactory.Active and timer >= 2.6 then
			timer = 0
			local center = pos
			spawnRingTelegraph(center, meme.attackRadius, meme.color, 0.6)
			task.delay(0.6, function()
				if stopSignal() then return end
				damageInRadius(center, meme.attackRadius, meme)
			end)
		end
	until stopSignal()
end

local function runCoconutRush(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt = 1 / 30
	local timer = 0
	local dir = Vector3.new(1, 0, 0)
	repeat
		task.wait(dt)
		timer += dt
		local pos = model:GetPivot().Position
		if timer >= 2.2 then
			timer = 0
			local players = PlayerService.GetAlivePlayers()
			if #players > 0 then
				local target = players[math.random(1, #players)]
				local h = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if h then
					local delta = Vector3.new(h.Position.X - pos.X, 0, h.Position.Z - pos.Z)
					if delta.Magnitude > 0.1 then dir = delta.Unit end
				end
			end
			-- Soltar coco explosivo
			if MemeFactory.Active then
				local coco = Instance.new("Part")
				coco.Name = "SYM_CoconutBomb"
				coco.Shape = Enum.PartType.Ball
				coco.Size = Vector3.new(3, 3, 3)
				coco.Color = Color3.fromRGB(130, 80, 40)
				coco.Material = Enum.Material.Wood
				coco.Position = Vector3.new(pos.X, FLOOR_Y + 2, pos.Z)
				coco.Anchored = true
				coco.CanCollide = false
				-- en el mundo, no dentro del meme: si no, viaja con él y explota lejos de su aviso
				coco.Parent = workspace
				spawnRingTelegraph(Vector3.new(coco.Position.X, FLOOR_Y, coco.Position.Z), meme.attackRadius, Color3.fromRGB(255, 120, 40), 1.1)
				task.delay(1.1, function()
					if coco and coco.Parent then
						if MemeFactory.Active then
							for _, p in ipairs(PlayerService.GetAlivePlayers()) do
								local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
								if hrp and (hrp.Position - coco.Position).Magnitude <= meme.attackRadius then
									DamageService.ApplyDamage(p, meme.damage, hrp.Position - coco.Position, meme.knockback, meme.display)
								end
							end
						end
						coco:Destroy()
					end
				end)
			end
		end
		local nextPos = pos + dir * meme.speed * dt
		if Vector3.new(nextPos.X, 0, nextPos.Z).Magnitude > (Config.ArenaRadius - 10) then
			dir = -dir
		else
			model:PivotTo(CFrame.lookAt(nextPos, nextPos + dir))
		end
		if MemeFactory.Active then
			for _, p in ipairs(PlayerService.GetAlivePlayers()) do
				local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if h and (h.Position - nextPos).Magnitude <= 7.5 then
					DamageService.ApplyDamage(p, meme.damage * 0.7, h.Position - nextPos, meme.knockback, meme.display)
				end
			end
		end
	until stopSignal()
end

local function runTrollTrap(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt = 1 / 30
	local timer = 0
	repeat
		task.wait(dt)
		timer += dt
		if MemeFactory.Active and timer >= 3.2 then
			timer = 0
			local players = PlayerService.GetAlivePlayers()
			if #players > 0 then
				local target = players[math.random(1, #players)]
				local h = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if h then
					local trapPos = Vector3.new(h.Position.X, model:GetPivot().Position.Y, h.Position.Z)
					spawnRingTelegraph(trapPos, meme.attackRadius, Color3.fromRGB(255, 70, 70), 0.9)
					task.delay(0.85, function()
						if stopSignal() or not MemeFactory.Active then return end
						model:PivotTo(CFrame.new(trapPos))
						for _, p in ipairs(PlayerService.GetAlivePlayers()) do
							local ph = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
							if ph and (ph.Position - trapPos).Magnitude <= meme.attackRadius then
								DamageService.ApplyDamage(p, meme.damage, ph.Position - trapPos, meme.knockback, meme.display)
							end
						end
					end)
				end
			end
		end
	until stopSignal()
end

local function runChillZen(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt = 1 / 30
	local timer = 0
	local angle = math.random() * math.pi * 2
	repeat
		task.wait(dt)
		timer += dt
		local pos = model:GetPivot().Position
		local nextPos = Vector3.new(pos.X + math.cos(angle) * meme.speed * dt, pos.Y, pos.Z + math.sin(angle) * meme.speed * dt)
		if Vector3.new(nextPos.X, 0, nextPos.Z).Magnitude > (Config.ArenaRadius - 15) then
			angle += math.pi * 0.6
		else
			model:PivotTo(CFrame.lookAt(nextPos, nextPos + Vector3.new(math.cos(angle), 0, math.sin(angle))))
		end
		if MemeFactory.Active and timer >= 2.5 then
			timer = 0
			local center = nextPos
			spawnRingTelegraph(center, meme.attackRadius, meme.color, 0.6)
			task.delay(0.6, function()
				if stopSignal() then return end
				damageInRadius(center, meme.attackRadius, meme)
			end)
		end
	until stopSignal()
end

---------------------------------------------------------------- NEW 13 MEME ATTACKS
local function cleanupTemp(list: { Instance })
	for _, item in ipairs(list) do
		if item and item.Parent then
			item:Destroy()
		end
	end
	table.clear(list)
end



-- 1. SMURF CAT: blue_wave (sweeping blue energy waves across the arena)
local function runBlueWave(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local halfH = model:GetExtentsSize().Y / 2
	local temps: { Instance } = {}
	local waveIdx = 0
	repeat
		waveIdx += 1
		local pos = model:GetPivot().Position
		local dirAngle = (waveIdx * 0.9)
		local dir = Vector3.new(math.cos(dirAngle), 0, math.sin(dirAngle))
		-- Telegraph line
		for step = 1, 4 do
			if stopSignal() then break end
			local target = Vector3.new(math.clamp(pos.X + dir.X * step * 24, -110, 110), FLOOR_Y, math.clamp(pos.Z + dir.Z * step * 24, -110, 110))
			spawnRingTelegraph(target, 14, Color3.fromRGB(70, 175, 255), 0.75)
			task.delay(0.75, function()
				if stopSignal() or not MemeFactory.Active then return end
				local wave = Instance.new("Part")
				wave.Name = "BlueWavePulse"
				wave.Shape = Enum.PartType.Cylinder
				wave.Anchored = true; wave.CanCollide = false
				wave.Material = Enum.Material.SmoothPlastic
				wave.Color = Color3.fromRGB(45, 165, 255)
				wave.Transparency = 0.25
				wave.Size = Vector3.new(2.5, 28, 28)
				wave.CFrame = CFrame.new(target.X, FLOOR_Y + 1.2, target.Z) * CFrame.Angles(0, 0, math.rad(90))
				wave.Parent = workspace
				Debris:AddItem(wave, 0.45)
				damageInRadius(target, 14, meme)
			end)
			task.wait(0.22)
		end
		-- Drift slowly toward nearest player
		local alive = PlayerService.GetAlivePlayers()
		local tHrp = nearestRoot(model:GetPivot().Position) :: BasePart?
		local nextPos = pos
		if tHrp then
			local flat = Vector3.new(tHrp.Position.X - pos.X, 0, tHrp.Position.Z - pos.Z)
			if flat.Magnitude > 1 then
				nextPos = pos + safeUnit(flat) * 14
			end
		end
		model:PivotTo(CFrame.new(math.clamp(nextPos.X, -100, 100), FLOOR_Y + halfH, math.clamp(nextPos.Z, -100, 100)))
		task.wait(1.6)
	until stopSignal()
	cleanupTemp(temps)
end

-- 2. BIG FLOPPA: floppa_pounce (huge telegraphed leaps with shockwave impact)
local function runFloppaPounce(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local halfH = model:GetExtentsSize().Y / 2
	repeat
		local startPos = model:GetPivot().Position
		local alive = PlayerService.GetAlivePlayers()
		local targetXZ = Vector3.new(math.random(-80, 80), FLOOR_Y, math.random(-80, 80))
		if #alive > 0 then
			local pick = alive[math.random(#alive)]
			local hrp = pick.Character and pick.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then targetXZ = Vector3.new(math.clamp(hrp.Position.X, -100, 100), FLOOR_Y, math.clamp(hrp.Position.Z, -100, 100)) end
		end
		spawnRingTelegraph(targetXZ, meme.attackRadius, meme.color, 0.85)
		-- Parabolic leap over 0.85s
		local steps = 25
		for s = 1, steps do
			if stopSignal() then return end
			local alpha = s / steps
			local p = startPos:Lerp(Vector3.new(targetXZ.X, FLOOR_Y + halfH, targetXZ.Z), alpha)
			local arcY = math.sin(alpha * math.pi) * 28
			model:PivotTo(CFrame.lookAt(Vector3.new(p.X, FLOOR_Y + halfH + arcY, p.Z), Vector3.new(targetXZ.X, FLOOR_Y + halfH + arcY, targetXZ.Z)))
			task.wait(0.85 / steps)
		end
		-- Shockwave on landing
		if MemeFactory.Active then
			local ring = Instance.new("Part")
			ring.Shape = Enum.PartType.Cylinder; ring.Anchored = true; ring.CanCollide = false
			ring.Material = Enum.Material.SmoothPlastic; ring.Color = Color3.fromRGB(255, 200, 90); ring.Transparency = 0.2
			ring.Size = Vector3.new(1, meme.attackRadius * 2, meme.attackRadius * 2)
			ring.CFrame = CFrame.new(targetXZ.X, FLOOR_Y + 0.6, targetXZ.Z) * CFrame.Angles(0, 0, math.rad(90))
			ring.Parent = workspace; Debris:AddItem(ring, 0.4)
			damageInRadius(targetXZ, meme.attackRadius, meme)
		end
		task.wait(0.9)
	until stopSignal()
end

-- 3. MR INCREDIBLE UNCANNY: uncanny_shift (3 escalating visual & attack phases)
local function runUncannyShift(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local halfH = model:GetExtentsSize().Y / 2
	local phaseColors = { Color3.fromRGB(240, 200, 160), Color3.fromRGB(115, 115, 120), Color3.fromRGB(185, 25, 25) }
	local phase = 0
	repeat
		phase = (phase % 3) + 1
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and d:GetAttribute("SYM_UncannyHead") then
				d.Color = phaseColors[phase]
			end
		end
		local pos = model:GetPivot().Position
		local radius = 14 + phase * 6
		spawnRingTelegraph(Vector3.new(pos.X, FLOOR_Y, pos.Z), radius, phaseColors[phase], 0.9)
		task.wait(0.9)
		if stopSignal() then break end
		if MemeFactory.Active then
			local blast = Instance.new("Part")
			blast.Shape = Enum.PartType.Cylinder; blast.Anchored = true; blast.CanCollide = false
			blast.Material = Enum.Material.SmoothPlastic; blast.Color = phaseColors[phase]; blast.Transparency = 0.25
			blast.Size = Vector3.new(2 + phase, radius * 2, radius * 2)
			blast.CFrame = CFrame.new(pos.X, FLOOR_Y + 1, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
			blast.Parent = workspace; Debris:AddItem(blast, 0.5)
			damageInRadius(pos, radius, meme)
		end
		-- Chase toward nearest player
		local alive = PlayerService.GetAlivePlayers()
		local hrp = nearestRoot(model:GetPivot().Position) :: BasePart?
		if hrp then
			local flat = Vector3.new(hrp.Position.X - pos.X, 0, hrp.Position.Z - pos.Z)
			if flat.Magnitude > 1 then
				local nextP = pos + safeUnit(flat) * (14 + phase * 4)
				model:PivotTo(CFrame.new(math.clamp(nextP.X, -105, 105), FLOOR_Y + halfH, math.clamp(nextP.Z, -105, 105)))
			end
		end
		task.wait(1.0)
	until stopSignal()
end

-- 4. UGANDAN KNUCKLES: tribal_swarm (4 capped coordinated clones)
local function runTribalSwarm(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local clones: { Model } = {}
	local halfH = model:GetExtentsSize().Y / 2
	for i = 1, 4 do
		local c = model:Clone()
		c.Name = "UgandanClone_" .. i
		-- el clon no es un meme de verdad (ni lo animan ni lo cuentan como tal) y mide el 65 % del original
		CollectionService:RemoveTag(c, "SYM_Hazard")
		c:SetAttribute("SYM_Hazard", nil)
		c:ScaleTo(model:GetScale() * 0.65)
		c.Parent = workspace
		table.insert(clones, c)
	end
	local t = 0
	local dt = 1 / 30
	-- si el bucle falla, los clones (que están en workspace, no dentro del meme) se limpian igual
	local ok, err = pcall(function()
	repeat
		task.wait(dt)
		t += dt
		local center = model:GetPivot().Position
		local alive = PlayerService.GetAlivePlayers()
		local target = Vector3.new(0, FLOOR_Y, 0)
		if #alive > 0 then
			local hrp = nearestRoot(model:GetPivot().Position) :: BasePart?
			if hrp then target = hrp.Position end
		end
		local flat = Vector3.new(target.X - center.X, 0, target.Z - center.Z)
		if flat.Magnitude > 1 then
			center = center + safeUnit(flat) * meme.speed * dt
		end
		center = Vector3.new(math.clamp(center.X, -105, 105), FLOOR_Y + halfH, math.clamp(center.Z, -105, 105))
		model:PivotTo(CFrame.new(center) * CFrame.Angles(0, t * 2, 0))
		for i, c in ipairs(clones) do
			if c and c.Parent then
				local ang = t * 2.4 + (i / 4) * math.pi * 2
				local cPos = Vector3.new(math.clamp(center.X + math.cos(ang) * 20, -110, 110), FLOOR_Y + halfH * 0.65, math.clamp(center.Z + math.sin(ang) * 20, -110, 110))
				c:PivotTo(CFrame.lookAt(cPos, Vector3.new(center.X, cPos.Y, center.Z)))
				if math.floor(t * 2) ~= math.floor((t - dt) * 2) then
					damageInRadius(cPos, 8, meme)
				end
			end
		end
	until stopSignal()
	end)
	cleanupTemp(clones)
	if not ok then error(err) end
end

-- 5. PEDRO RACCOON: spin_party (comedic rapid spin + rhythmic impact zones)
local function runSpinParty(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local halfH = model:GetExtentsSize().Y / 2
	local dt, t, beatTimer = 1 / 30, 0, 0
	local angle = 0
	repeat
		task.wait(dt)
		t += dt; beatTimer += dt
		angle += dt * 1.4
		local pos = Vector3.new(math.cos(angle) * 58, FLOOR_Y + halfH, math.sin(angle) * 58)
		model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, t * 14, 0))
		if beatTimer >= 1.1 then
			beatTimer = 0
			spawnRingTelegraph(Vector3.new(pos.X, FLOOR_Y, pos.Z), meme.attackRadius, Color3.fromRGB(255, 100, 220), 0.55)
			task.delay(0.55, function()
				if not stopSignal() then
					damageInRadius(pos, meme.attackRadius, meme)
				end
			end)
		end
	until stopSignal()
end

-- 6. THE ROCK: eyebrow_shockwave (eyebrow raise telegraph + expanding shockwave)
local function runEyebrowShockwave(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local halfH = model:GetExtentsSize().Y / 2
	local brow = model:FindFirstChild("EyebrowR", true) :: BasePart?
	local baseCF = brow and brow.CFrame or nil
	repeat
		local pos = model:GetPivot().Position
		-- Raise eyebrow telegraph!
		if brow and baseCF then
			brow.CFrame = brow.CFrame * CFrame.new(0, 0.45, 0) * CFrame.Angles(0, 0, math.rad(-18))
		end
		spawnRingTelegraph(Vector3.new(pos.X, FLOOR_Y, pos.Z), meme.attackRadius, meme.color, 0.85)
		task.wait(0.85)
		if brow and brow.Parent then
			brow.CFrame = brow.CFrame * CFrame.Angles(0, 0, math.rad(18)) * CFrame.new(0, -0.45, 0)
		end
		if stopSignal() then break end
		if MemeFactory.Active then
			local wave = Instance.new("Part")
			wave.Shape = Enum.PartType.Cylinder; wave.Anchored = true; wave.CanCollide = false
			wave.Material = Enum.Material.SmoothPlastic; wave.Color = meme.color; wave.Transparency = 0.2
			wave.Size = Vector3.new(1.5, meme.attackRadius * 2, meme.attackRadius * 2)
			wave.CFrame = CFrame.new(pos.X, FLOOR_Y + 0.8, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
			wave.Parent = workspace; Debris:AddItem(wave, 0.45)
			damageInRadius(pos, meme.attackRadius, meme)
		end
		-- Reposition slightly toward random player
		local nextPos = Vector3.new(math.random(-65, 65), FLOOR_Y + halfH, math.random(-65, 65))
		model:PivotTo(CFrame.new(nextPos))
		task.wait(1.0)
	until stopSignal()
end

-- 7. WALTER WHITE: crystal_chaos (fictional glowing fantasy crystal zones)
local function runCrystalChaos(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local temps: { Instance } = {}
	repeat
		local pos = model:GetPivot().Position
		for i = 1, 4 do
			if stopSignal() then break end
			local zone = Vector3.new(math.random(-85, 85), FLOOR_Y, math.random(-85, 85))
			spawnRingTelegraph(zone, 15, Color3.fromRGB(0, 235, 255), 0.9)
			local crys = Instance.new("Part")
			crys.Anchored = true; crys.CanCollide = false; crys.Material = Enum.Material.SmoothPlastic
			crys.Color = if i % 2 == 0 then Color3.fromRGB(0, 235, 255) else Color3.fromRGB(160, 90, 255)
			crys.Size = Vector3.new(3, 9, 3)
			crys.CFrame = CFrame.new(zone.X, FLOOR_Y + 4.5, zone.Z) * CFrame.Angles(0.2, i, 0.2)
			crys.Parent = workspace; table.insert(temps, crys)
			task.delay(0.9, function()
				if not stopSignal() then
					damageInRadius(zone, 15, meme)
				end
				if crys and crys.Parent then crys:Destroy() end
			end)
			task.wait(0.25)
		end
		task.wait(1.3)
	until stopSignal()
	cleanupTemp(temps)
end

-- 8. MEME MAN (STONKS): stonks_market (ascending green arrows & giant gold coins)
local function runStonksMarket(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local temps: { Instance } = {}
	repeat
		for i = 1, 3 do
			if stopSignal() then break end
			local zone = Vector3.new(math.random(-80, 80), FLOOR_Y, math.random(-80, 80))
			spawnRingTelegraph(zone, 16, Color3.fromRGB(46, 235, 120), 0.85)
			local pillar = Instance.new("Part")
			pillar.Anchored = true; pillar.CanCollide = false; pillar.Material = Enum.Material.SmoothPlastic
			pillar.Color = if i % 2 == 0 then Color3.fromRGB(255, 215, 45) else Color3.fromRGB(46, 235, 120)
			pillar.Size = Vector3.new(5, 14, 5)
			pillar.CFrame = CFrame.new(zone.X, FLOOR_Y + 7, zone.Z)
			pillar.Parent = workspace; table.insert(temps, pillar)
			task.delay(0.85, function()
				if not stopSignal() then
					damageInRadius(zone, 16, meme)
				end
				if pillar and pillar.Parent then pillar:Destroy() end
			end)
			task.wait(0.3)
		end
		task.wait(1.3)
	until stopSignal()
	cleanupTemp(temps)
end

-- 9. HASBULLA: mini_boss_rush (fast dash sequence + golden celebration shockwave)
local function runMiniBossRush(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local halfH = model:GetExtentsSize().Y / 2
	repeat
		local pos = model:GetPivot().Position
		for dash = 1, 3 do
			if stopSignal() then break end
			local target = Vector3.new(math.random(-80, 80), FLOOR_Y + halfH, math.random(-80, 80))
			local alive = PlayerService.GetAlivePlayers()
			if #alive > 0 then
				local hrp = nearestRoot(model:GetPivot().Position) :: BasePart?
				if hrp then target = Vector3.new(math.clamp(hrp.Position.X, -100, 100), FLOOR_Y + halfH, math.clamp(hrp.Position.Z, -100, 100)) end
			end
			spawnRingTelegraph(Vector3.new(target.X, FLOOR_Y, target.Z), 12, Color3.fromRGB(255, 210, 50), 0.5)
			task.wait(0.5)
			if stopSignal() then break end
			model:PivotTo(CFrame.lookAt(target, Vector3.new(pos.X, target.Y, pos.Z)))
			damageInRadius(target, 12, meme)
			pos = target
		end
		-- Celebration wave
		spawnRingTelegraph(Vector3.new(pos.X, FLOOR_Y, pos.Z), meme.attackRadius, Color3.fromRGB(255, 225, 60), 0.7)
		task.wait(0.7)
		if not stopSignal() then damageInRadius(pos, meme.attackRadius, meme) end
		task.wait(0.9)
	until stopSignal()
end

-- 10. CHILL GUY: chill_mode (calm stroll + contrasting blue energy pulse)
local function runChillMode(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local halfH = model:GetExtentsSize().Y / 2
	local dt, t, pulseTimer = 1 / 30, 0, 0
	local dir = Vector3.new(1, 0, 0.5).Unit
	repeat
		task.wait(dt); t += dt; pulseTimer += dt
		local pos = model:GetPivot().Position + dir * (meme.speed * 0.65) * dt
		if math.abs(pos.X) > 95 then dir = Vector3.new(-dir.X, 0, dir.Z) end
		if math.abs(pos.Z) > 95 then dir = Vector3.new(dir.X, 0, -dir.Z) end
		pos = Vector3.new(math.clamp(pos.X, -95, 95), FLOOR_Y + halfH, math.clamp(pos.Z, -95, 95))
		model:PivotTo(CFrame.lookAt(pos, pos + dir))
		if pulseTimer >= 2.0 then
			pulseTimer = 0
			spawnRingTelegraph(Vector3.new(pos.X, FLOOR_Y, pos.Z), meme.attackRadius, Color3.fromRGB(110, 175, 235), 0.8)
			task.delay(0.8, function()
				if not stopSignal() then damageInRadius(pos, meme.attackRadius, meme) end
			end)
		end
	until stopSignal()
end

-- 11. THIS IS FINE DOG: this_is_fine (remains calm while sequential flame waves expand)
local function runThisIsFine(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local pos = model:GetPivot().Position
	repeat
		for r = 1, 3 do
			if stopSignal() then break end
			local rad = 16 + r * 14
			spawnRingTelegraph(Vector3.new(pos.X, FLOOR_Y, pos.Z), rad, Color3.fromRGB(255, 130, 30), 0.75)
			task.wait(0.75)
			if stopSignal() then break end
			if MemeFactory.Active then
				local ring = Instance.new("Part")
				ring.Shape = Enum.PartType.Cylinder; ring.Anchored = true; ring.CanCollide = false
				ring.Material = Enum.Material.SmoothPlastic; ring.Color = Color3.fromRGB(255, 110, 20); ring.Transparency = 0.35
				ring.Size = Vector3.new(1.2, rad * 2, rad * 2)
				ring.CFrame = CFrame.new(pos.X, FLOOR_Y + 0.6, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
				ring.Parent = workspace; Debris:AddItem(ring, 0.4)
				damageInRadius(pos, rad, meme)
			end
		end
		task.wait(1.2)
	until stopSignal()
end

-- 12. HANDSOME SQUIDWARD: beauty_flash (dramatic pose + golden flash rings)
local function runBeautyFlash(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local halfH = model:GetExtentsSize().Y / 2
	repeat
		local pos = model:GetPivot().Position
		for flash = 1, 2 do
			if stopSignal() then break end
			spawnRingTelegraph(Vector3.new(pos.X, FLOOR_Y, pos.Z), meme.attackRadius, Color3.fromRGB(255, 240, 120), 0.7)
			task.wait(0.7)
			if stopSignal() then break end
			if MemeFactory.Active then
				local fx = Instance.new("Part")
				fx.Shape = Enum.PartType.Ball; fx.Anchored = true; fx.CanCollide = false
				fx.Material = Enum.Material.SmoothPlastic; fx.Color = Color3.fromRGB(255, 245, 150); fx.Transparency = 0.3
				fx.Size = Vector3.new(meme.attackRadius * 1.4, meme.attackRadius * 1.4, meme.attackRadius * 1.4)
				fx.CFrame = CFrame.new(pos.X, FLOOR_Y + halfH, pos.Z)
				fx.Parent = workspace; Debris:AddItem(fx, 0.35)
				damageInRadius(pos, meme.attackRadius, meme)
			end
		end
		local nextPos = Vector3.new(math.random(-70, 70), FLOOR_Y + halfH, math.random(-70, 70))
		model:PivotTo(CFrame.new(nextPos))
		task.wait(1.1)
	until stopSignal()
end

-- 13. ELMO IN HELL: elmo_rise (decorative fire pillars erupt in telegraphed zones)
local function runElmoRise(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local temps: { Instance } = {}
	repeat
		for i = 1, 4 do
			if stopSignal() then break end
			local zone = Vector3.new(math.random(-85, 85), FLOOR_Y, math.random(-85, 85))
			spawnRingTelegraph(zone, 16, Color3.fromRGB(255, 70, 25), 0.85)
			task.delay(0.85, function()
				if stopSignal() or not MemeFactory.Active then return end
				local pillar = Instance.new("Part")
				pillar.Anchored = true; pillar.CanCollide = false; pillar.Material = Enum.Material.SmoothPlastic
				pillar.Color = Color3.fromRGB(255, 85, 20); pillar.Transparency = 0.2
				pillar.Size = Vector3.new(10, 32, 10)
				pillar.CFrame = CFrame.new(zone.X, FLOOR_Y + 16, zone.Z)
				pillar.Parent = workspace; table.insert(temps, pillar); Debris:AddItem(pillar, 0.6)
				damageInRadius(zone, 16, meme)
			end)
			task.wait(0.25)
		end
		task.wait(1.4)
	until stopSignal()
	cleanupTemp(temps)
end

-- 14. FREDDY FAZBEAR: jumpscare_lunge (telegraphed rapid dash + amber/red shockwave)
local function runJumpscareLunge(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local halfH = model:GetExtentsSize().Y / 2
	repeat
		local pos = model:GetPivot().Position
		local target = Vector3.new(math.random(-75, 75), FLOOR_Y + halfH, math.random(-75, 75))
		local alive = PlayerService.GetAlivePlayers()
		if #alive > 0 then
			local hrp = pickRandomRoot() :: BasePart?
			if hrp then
				target = Vector3.new(math.clamp(hrp.Position.X, -100, 100), FLOOR_Y + halfH, math.clamp(hrp.Position.Z, -100, 100))
			end
		end
		spawnRingTelegraph(Vector3.new(target.X, FLOOR_Y, target.Z), meme.attackRadius, Color3.fromRGB(255, 85, 35), 0.75)
		task.wait(0.75)
		if stopSignal() then break end
		model:PivotTo(CFrame.lookAt(target, Vector3.new(pos.X, target.Y, pos.Z)))
		if MemeFactory.Active then
			local ring = Instance.new("Part")
			ring.Shape = Enum.PartType.Cylinder; ring.Anchored = true; ring.CanCollide = false
			ring.Material = Enum.Material.SmoothPlastic; ring.Color = Color3.fromRGB(255, 110, 30); ring.Transparency = 0.25
			ring.Size = Vector3.new(1.5, meme.attackRadius * 2, meme.attackRadius * 2)
			ring.CFrame = CFrame.new(target.X, FLOOR_Y + 0.8, target.Z) * CFrame.Angles(0, 0, math.rad(90))
			ring.Parent = workspace; Debris:AddItem(ring, 0.4)
			damageInRadius(target, meme.attackRadius, meme)
		end
		task.wait(0.95)
	until stopSignal()
end

-- 15. FAT MAN: belly_bounce (heavy bouncing slam with high knockback)
local function runBellyBounce(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local halfH = model:GetExtentsSize().Y / 2
	repeat
		local startPos = model:GetPivot().Position
		local dest = Vector3.new(math.random(-75, 75), FLOOR_Y, math.random(-75, 75))
		spawnRingTelegraph(dest, meme.attackRadius, Color3.fromRGB(255, 165, 65), 0.9)
		local steps = 24
		for i = 1, steps do
			if stopSignal() then return end
			local a = i / steps
			local p = startPos:Lerp(Vector3.new(dest.X, FLOOR_Y + halfH, dest.Z), a)
			local arc = math.sin(a * math.pi) * 24
			model:PivotTo(CFrame.new(p.X, FLOOR_Y + halfH + arc, p.Z))
			task.wait(0.9 / steps)
		end
		if MemeFactory.Active then
			local ring = Instance.new("Part")
			ring.Shape = Enum.PartType.Cylinder; ring.Anchored = true; ring.CanCollide = false
			ring.Material = Enum.Material.SmoothPlastic; ring.Color = Color3.fromRGB(255, 165, 65); ring.Transparency = 0.2
			ring.Size = Vector3.new(1.2, meme.attackRadius * 2, meme.attackRadius * 2)
			ring.CFrame = CFrame.new(dest.X, FLOOR_Y + 0.6, dest.Z) * CFrame.Angles(0, 0, math.rad(90))
			ring.Parent = workspace; Debris:AddItem(ring, 0.45)
			damageInRadius(dest, meme.attackRadius, meme)
		end
		task.wait(0.85)
	until stopSignal()
end

-- 16. LA RANA GUSTAVO: unicycle_dash (telegraphed unicycle dash + green shockwave trail)
local function runUnicycleDash(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local halfH = model:GetExtentsSize().Y / 2
	repeat
		local startPos = model:GetPivot().Position
		local dest = Vector3.new(math.random(-80, 80), FLOOR_Y + halfH, math.random(-80, 80))
		local targetRoot = pickRandomRoot()
		if targetRoot then
			dest = Vector3.new(math.clamp(targetRoot.Position.X, -95, 95), FLOOR_Y + halfH, math.clamp(targetRoot.Position.Z, -95, 95))
		end
		-- el aviso dura lo que tarda la carga entera (0,5 s de espera + 20 pasos)
		spawnRingTelegraph(Vector3.new(dest.X, FLOOR_Y, dest.Z), meme.attackRadius, Color3.fromRGB(90, 200, 75), 0.5 + 20 / 30 + 0.15)
		-- también los dos golpes a mitad de recorrido (pasos 7 y 14 de 20)
		for _, a in ipairs({ 7 / 20, 14 / 20 }) do
			local mid = startPos:Lerp(dest, a)
			spawnRingTelegraph(Vector3.new(mid.X, FLOOR_Y, mid.Z), meme.attackRadius * 0.65, Color3.fromRGB(90, 200, 75), 0.5 + a * 20 / 30 + 0.15)
		end
		task.wait(0.5)
		if stopSignal() then break end

		local steps = 20
		for i = 1, steps do
			if stopSignal() then return end
			local a = i / steps
			local p = startPos:Lerp(dest, a)
			local tilt = math.sin(a * math.pi * 4) * math.rad(10)
			model:PivotTo(CFrame.lookAt(Vector3.new(p.X, FLOOR_Y + halfH, p.Z), Vector3.new(dest.X, FLOOR_Y + halfH, dest.Z)) * CFrame.Angles(0, 0, tilt))
			if (i == 7 or i == 14) and MemeFactory.Active then
				local trailRing = Instance.new("Part")
				trailRing.Shape = Enum.PartType.Cylinder; trailRing.Anchored = true; trailRing.CanCollide = false
				trailRing.Material = Enum.Material.SmoothPlastic; trailRing.Color = Color3.fromRGB(90, 215, 75); trailRing.Transparency = 0.35
				trailRing.Size = Vector3.new(0.9, meme.attackRadius * 1.3, meme.attackRadius * 1.3)
				trailRing.CFrame = CFrame.new(p.X, FLOOR_Y + 0.5, p.Z) * CFrame.Angles(0, 0, math.rad(90))
				trailRing.Parent = workspace; Debris:AddItem(trailRing, 0.35)
				damageInRadius(p, meme.attackRadius * 0.65, meme)
			end
			task.wait(0.03)
		end
		if MemeFactory.Active then
			local ring = Instance.new("Part")
			ring.Shape = Enum.PartType.Cylinder; ring.Anchored = true; ring.CanCollide = false
			ring.Material = Enum.Material.SmoothPlastic; ring.Color = Color3.fromRGB(90, 220, 75); ring.Transparency = 0.2
			ring.Size = Vector3.new(1.2, meme.attackRadius * 2, meme.attackRadius * 2)
			ring.CFrame = CFrame.new(dest.X, FLOOR_Y + 0.6, dest.Z) * CFrame.Angles(0, 0, math.rad(90))
			ring.Parent = workspace; Debris:AddItem(ring, 0.4)
			damageInRadius(dest, meme.attackRadius, meme)
		end
		task.wait(0.85)
	until stopSignal()
end

---------------------------------------------------------------- HABILIDADES ÚNICAS (una por meme que antes repetía comportamiento)
-- Mueve el meme hacia el jugador más cercano sin pegarse a él
local function stepToward(model: Model, speed: number, dt: number, keep: number)
	local pos = model:GetPivot().Position
	local target = nearestRoot(pos)
	if not target then return end
	local flat = Vector3.new(target.Position.X - pos.X, 0, target.Position.Z - pos.Z)
	if flat.Magnitude > keep then
		local np = pos + safeUnit(flat) * speed * dt
		model:PivotTo(CFrame.lookAt(np, Vector3.new(target.Position.X, np.Y, target.Position.Z)))
	end
end

-- Versión floja del meme para daños repetidos (nubes, remolinos)
local function softMeme(meme: MemeLibrary.Meme, mult: number): MemeLibrary.Meme
	local copy = table.clone(meme :: any)
	copy.damage = math.max(5, math.floor(meme.damage * mult))
	copy.knockback = 15
	return copy :: any
end

-- TUNG TUNG TUNG SAHUR: tres pisotones con el palo, cada uno con un anillo más grande
local function runTungBeat(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, timer = 1 / 30, 0
	repeat
		task.wait(dt)
		timer += dt
		stepToward(model, meme.speed, dt, 6)
		if timer >= 3.2 and MemeFactory.Active then
			timer = 0
			local center = model:GetPivot().Position
			for beat = 1, 3 do
				local r = 6 + beat * 6
				spawnRingTelegraph(center, r, Color3.fromRGB(190, 130, 70), 0.45)
				task.wait(0.45)
				if stopSignal() then return end
				damageInRadius(center, r, meme, "¡TUNG!")
				model:PivotTo(model:GetPivot() + Vector3.new(0, 2, 0))
				task.wait(0.1)
				model:PivotTo(model:GetPivot() - Vector3.new(0, 2, 0))
			end
		end
	until stopSignal()
end

-- SKIBIDI TOILET: remolino que arrastra hacia el váter (se puede escapar corriendo) y luego "¡FLUSH!"
local function runSkibidiFlush(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, timer = 1 / 30, 0
	repeat
		task.wait(dt)
		timer += dt
		stepToward(model, meme.speed * 0.7, dt, 8)
		if timer >= 4 and MemeFactory.Active then
			timer = 0
			local center = model:GetPivot().Position
			local radius = meme.attackRadius * 1.6
			spawnRingTelegraph(center, radius, Color3.fromRGB(80, 170, 255), 1.8)
			local t0 = os.clock()
			while os.clock() - t0 < 1.6 do
				if stopSignal() then return end
				model:PivotTo(model:GetPivot() * CFrame.Angles(0, math.rad(25), 0))
				for _, p in ipairs(PlayerService.GetAlivePlayers()) do
					local r = rootOf(p)
					if r then
						local d = Vector3.new(center.X - r.Position.X, 0, center.Z - r.Position.Z)
						if d.Magnitude < radius and d.Magnitude > 3 then
							-- empujón suave hacia dentro y de lado: corriendo hacia fuera se escapa
							r.CFrame += d.Unit * 0.3 + Vector3.new(-d.Unit.Z, 0, d.Unit.X) * 0.12
						end
					end
				end
				task.wait(dt)
			end
			damageInRadius(center, meme.attackRadius * 0.7, meme, "¡FLUSH!")
		end
	until stopSignal()
end

-- COCOFANTO: marca un carril y carga en estampida rompiendo lo que pilla
local function runStampede(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	repeat
		local pos = model:GetPivot().Position
		local target = pickRandomRoot()
		local aim = if target then target.Position else Vector3.new(0, FLOOR_Y, 0)
		local dir = safeUnit(Vector3.new(aim.X - pos.X, 0, aim.Z - pos.Z))
		if dir.Magnitude < 0.5 then dir = Vector3.xAxis end
		-- el recorrido se calcula ya recortado a la arena: los avisos están justo donde golpea
		local length = 110
		local pts = {}
		for i = 1, 30 do
			local p = pos + dir * (length * i / 30)
			pts[i] = Vector3.new(math.clamp(p.X, -120, 120), pos.Y, math.clamp(p.Z, -120, 120))
		end
		for i = 3, 30, 3 do
			spawnRingTelegraph(pts[i], 7, Color3.fromRGB(150, 110, 80), 2)
		end
		model:PivotTo(CFrame.lookAt(pos, pos + dir))
		task.wait(1)
		if stopSignal() then return end
		for i = 1, 30 do
			if stopSignal() then return end
			model:PivotTo(CFrame.lookAt(pts[i], pts[i] + dir))
			if i % 3 == 0 then damageInRadius(pts[i], 7, meme, "¡Estampida!") end
			task.wait(0.03)
		end
		task.wait(1.4)
	until stopSignal()
end

-- MAXWELL: gira sobre sí mismo y luego da tres botes enormes hacia el más cercano
local function runMaxwellBounce(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local halfH = model:GetExtentsSize().Y / 2
	repeat
		for _ = 1, 20 do
			if stopSignal() then return end
			model:PivotTo(model:GetPivot() * CFrame.Angles(0, math.rad(36), 0))
			task.wait(0.05)
		end
		for _ = 1, 3 do
			local from = model:GetPivot().Position
			local tgt = nearestRoot(from)
			local to = if tgt then Vector3.new(math.clamp(tgt.Position.X, -115, 115), FLOOR_Y + halfH, math.clamp(tgt.Position.Z, -115, 115))
				else Vector3.new(math.random(-80, 80), FLOOR_Y + halfH, math.random(-80, 80))
			local r = meme.attackRadius * 0.6
			spawnRingTelegraph(to, r, Color3.fromRGB(70, 70, 70), 1)
			for i = 1, 18 do
				if stopSignal() then return end
				local a = i / 18
				local p = from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * 14, 0)
				model:PivotTo(CFrame.new(p) * CFrame.Angles(0, a * math.pi * 4, 0))
				task.wait(0.033)
			end
			damageInRadius(to, r, meme, "Maxwell")
		end
		task.wait(1.2)
	until stopSignal()
end

-- BANANA CAT: llora una nube encima de un jugador; mientras sigas debajo te moja
local function runSadRain(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local weak = softMeme(meme, 0.4)
	local dt, timer = 1 / 30, 0
	repeat
		task.wait(dt)
		timer += dt
		stepToward(model, meme.speed * 0.6, dt, 10)
		if timer >= 3.5 and MemeFactory.Active then
			timer = 0
			local tgt = pickRandomRoot()
			if tgt then
				local spot = Vector3.new(tgt.Position.X, FLOOR_Y, tgt.Position.Z)
				local cloud = Instance.new("Part")
				cloud.Name = "SYM_SadCloud"
				cloud.Size = Vector3.new(11, 3, 11)
				cloud.Color = Color3.fromRGB(120, 130, 150)
				cloud.Material = Enum.Material.SmoothPlastic
				cloud.Anchored = true
				cloud.CanCollide = false
				cloud.CanQuery = false
				cloud.CanTouch = false
				cloud.CFrame = CFrame.new(spot + Vector3.new(0, 16, 0))
				cloud.Parent = workspace
				local rain = Instance.new("ParticleEmitter")
				rain.Color = ColorSequence.new(Color3.fromRGB(90, 160, 255))
				rain.Rate = 60
				rain.Speed = NumberRange.new(30, 35)
				rain.Lifetime = NumberRange.new(0.4, 0.5)
				rain.Size = NumberSequence.new(0.25)
				rain.EmissionDirection = Enum.NormalId.Bottom
				rain.SpreadAngle = Vector2.new(8, 8)
				rain.Parent = cloud
				Debris:AddItem(cloud, 2.6)
				spawnRingTelegraph(spot, 6, Color3.fromRGB(90, 140, 220), 2.4)
				task.delay(0.8, function()
					for _ = 1, 3 do
						if stopSignal() then break end
						damageInRadius(spot, 6, weak, "Lluvia triste")
						task.wait(0.5)
					end
				end)
			end
		end
	until stopSignal()
end

-- GLORBO FRUTTODRILLO: camina un poco y suelta tres mordiscos rápidos hacia delante
local function runGlorboBite(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt = 1 / 30
	repeat
		local t0 = os.clock()
		while os.clock() - t0 < 2 do
			if stopSignal() then return end
			stepToward(model, meme.speed, dt, 8)
			task.wait(dt)
		end
		for _ = 1, 3 do
			local from = model:GetPivot().Position
			local tgt = nearestRoot(from)
			if not tgt then break end
			local dir = safeUnit(Vector3.new(tgt.Position.X - from.X, 0, tgt.Position.Z - from.Z))
			if dir.Magnitude < 0.5 then break end
			local to = from + dir * 16
			to = Vector3.new(math.clamp(to.X, -120, 120), to.Y, math.clamp(to.Z, -120, 120))
			spawnRingTelegraph(to, 6, Color3.fromRGB(90, 180, 60), 0.45)
			task.wait(0.45)
			if stopSignal() then return end
			for i = 1, 8 do
				model:PivotTo(CFrame.lookAt(from:Lerp(to, i / 8), to + dir))
				task.wait(0.02)
			end
			damageInRadius(to, 6, meme, "¡Ñam!")
		end
		task.wait(0.8)
	until stopSignal()
end

-- 67: seis pisotones alternos (izquierda/derecha, "six...") y un séptimo gigante ("¡SEVEN!")
local function runSixSeven(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local weak = softMeme(meme, 0.5)
	local dt = 1 / 30
	repeat
		local t0 = os.clock()
		while os.clock() - t0 < 2.2 do
			if stopSignal() then return end
			stepToward(model, meme.speed, dt, 10)
			task.wait(dt)
		end
		if MemeFactory.Active then
			local cf = model:GetPivot()
			for beat = 1, 6 do
				local side = if beat % 2 == 1 then -1 else 1
				local spot = cf.Position + cf.RightVector * side * 9 + cf.LookVector * 4
				spot = Vector3.new(math.clamp(spot.X, -120, 120), FLOOR_Y, math.clamp(spot.Z, -120, 120))
				spawnRingTelegraph(spot, 7, meme.color, 0.5)
				task.wait(0.5)
				if stopSignal() then return end
				damageInRadius(spot, 7, weak, "Six...")
			end
			local center = Vector3.new(cf.Position.X, FLOOR_Y, cf.Position.Z)
			spawnRingTelegraph(center, meme.attackRadius, meme.color, 1)
			task.wait(1)
			if stopSignal() then return end
			damageInRadius(center, meme.attackRadius, meme, "¡SEVEN!")
			model:PivotTo(model:GetPivot() + Vector3.new(0, 3, 0))
			task.wait(0.12)
			model:PivotTo(model:GetPivot() - Vector3.new(0, 3, 0))
		end
	until stopSignal()
end

-- AURA: pulsos dorados en dos anillos (interior y luego exterior), empujan lejos
local function runAuraPulse(hazard: Hazard, stopSignal: () -> boolean)
	local model, meme = hazard.Model, hazard.Meme
	local dt, timer = 1 / 30, 0
	repeat
		task.wait(dt)
		timer += dt
		stepToward(model, meme.speed, dt, 12)
		if timer >= 4.5 and MemeFactory.Active then
			timer = 0
			local c = model:GetPivot().Position
			local center = Vector3.new(c.X, FLOOR_Y, c.Z)
			spawnRingTelegraph(center, meme.attackRadius * 0.55, meme.color, 1)
			task.wait(1)
			if stopSignal() then return end
			damageInRadius(center, meme.attackRadius * 0.55, meme, "+1000 AURA")
			spawnRingTelegraph(center, meme.attackRadius, meme.color, 0.7)
			task.wait(0.7)
			if stopSignal() then return end
			damageInRadius(center, meme.attackRadius, softMeme(meme, 0.6), "-1000 AURA")
		end
	until stopSignal()
end

local RUNNERS: { [string]: (Hazard, () -> boolean) -> () } = {
	six_seven = runSixSeven,
	aura_pulse = runAuraPulse,
	tung_beat = runTungBeat,
	skibidi_flush = runSkibidiFlush,
	stampede = runStampede,
	maxwell_bounce = runMaxwellBounce,
	sad_rain = runSadRain,
	glorbo_bite = runGlorboBite,
	unicycle_dash = runUnicycleDash,
	jumpscare_lunge = runJumpscareLunge,
	belly_bounce = runBellyBounce,
	blue_wave = runBlueWave,
	floppa_pounce = runFloppaPounce,
	uncanny_shift = runUncannyShift,
	tribal_swarm = runTribalSwarm,
	spin_party = runSpinParty,
	eyebrow_shockwave = runEyebrowShockwave,
	crystal_chaos = runCrystalChaos,
	stonks_market = runStonksMarket,
	mini_boss_rush = runMiniBossRush,
	chill_mode = runChillMode,
	this_is_fine = runThisIsFine,
	beauty_flash = runBeautyFlash,
	elmo_rise = runElmoRise,
	siuu = runSiuu,
	dribble = runDribble,
	shapeshifter = runShapeshifter,
	aerial_dive = runAerialDive,
	earthquake_roots = runEarthquakeRoots,
	banana_launcher = runBananaLauncher,
	ninja_dash = runNinjaDash,
	sonic_slow = runSonicSlow,
	coin_storm = runCoinStorm,
	depression_aura = runDepressionAura,
	rainbow_trail = runRainbowTrail,
	toxic_bubbles = runToxicBubbles,
	swamp_slam = runSwampSlam,
	dance_blast = runDanceBlast,
	chaser = runChaser,
	whirlwind = runWhirlwind,
	ricochet = runRicochet,
	bomber = runBomber,
	puddle = runPuddle,
	mewing_aura = runMewingAura,
	freeze_blast = runFreezeBlast,
	cosmic_orbit = runCosmicOrbit,
	water_splash = runWaterSplash,
	coconut_rush = runCoconutRush,
	troll_trap = runTrollTrap,
	chill_zen = runChillZen,
}

-- Los que hacen daño solo por estar cerca dibujan su radio en el suelo
local ZONE_BEHAVIORS: { [string]: Color3 } = {
	puddle = Color3.fromRGB(150, 40, 200),
	depression_aura = Color3.fromRGB(90, 90, 120),
	mewing_aura = Color3.fromRGB(140, 70, 255),
	whirlwind = Color3.fromRGB(255, 120, 210),
	sonic_slow = Color3.fromRGB(60, 180, 130),
}

-- Memes vivos que se pueden congelar: modelo -> función que alarga la pausa
local pausers: { [Model]: (number) -> () } = {}

-- Congela un meme unos segundos (objetos de los jugadores). false si no es un meme activo.
function MemeFactory.Pause(model: Model, seconds: number): boolean
	local pause = pausers[model]
	if not pause then return false end
	pause(seconds)
	return true
end

function MemeFactory.Spawn(meme: MemeLibrary.Meme, position: Vector3): Hazard?
	-- equilibrio: los memes van al 85 % de su velocidad y nunca a más de 30 (el jugador corre a 16)
	local tuned = table.clone(meme :: any)
	tuned.speed = math.min(meme.speed * 0.85, 30)
	meme = tuned :: any
	local folder = ServerStorage:FindFirstChild("SYM") and ServerStorage.SYM:FindFirstChild("MemeModels")
	local template = folder and folder:FindFirstChild(meme.model)
	if not template and meme.generated then
		template = require(script.Parent:WaitForChild("MemeInventor")).BuildCatalogTemplate(meme)
	end
	if not template then
		warn("SYM: Modelo no encontrado para " .. tostring(meme.model))
		return nil
	end

	local model = template:Clone()
	prepareModel(model, meme, position)
	-- su sonido típico (SIUUU, tung tung...) en 3D sobre el meme: suena al aparecer y al atacar (HazardAnimator)
	local voiceId = AudioCatalog.MemeVoices[meme.id]
	local root = model:FindFirstChild("SYM_Root")
	if voiceId and voiceId ~= "" and root then
		local voice = Instance.new("Sound")
		voice.Name = "SYM_Voice"
		voice.SoundId = voiceId
		voice.Volume = 1
		voice.RollOffMode = Enum.RollOffMode.InverseTapered
		voice.RollOffMinDistance = 20
		voice.RollOffMaxDistance = 140 -- se oye sobre todo el que tienes cerca, no los 9 a la vez
		voice.Parent = root
		-- dice su frase al aparecer y la repite cada 5-9 s mientras siga vivo
		task.spawn(function()
			task.wait(0.3)
			while voice.Parent and model.Parent do
				if MemeFactory.Active and not voice.IsPlaying then voice:Play() end
				task.wait(5 + math.random() * 4)
			end
		end)
	end
	model.Parent = workspace

	local stopped = false
	local hazard: Hazard = {
		Model = model,
		Meme = meme,
		Stop = function() stopped = true end,
	}

	local zoneColor = ZONE_BEHAVIORS[meme.behavior]
	if zoneColor then
		local zone = Instance.new("Part")
		zone.Name = "SYM_Zone"
		zone.Shape = Enum.PartType.Cylinder
		zone.Material = Enum.Material.SmoothPlastic
		zone.Color = zoneColor
		zone.Transparency = 0.55
		zone.Anchored = true
		zone.CanCollide = false
		zone.CanQuery = false
		zone.CanTouch = false
		zone.Size = Vector3.new(0.3, meme.attackRadius * 2, meme.attackRadius * 2)
		zone.Parent = workspace
		task.spawn(function()
			while model.Parent and not stopped do
				local p = model:GetPivot().Position
				zone.CFrame = CFrame.new(p.X, FLOOR_Y + 0.2, p.Z) * CFrame.Angles(0, 0, math.rad(90))
				task.wait()
			end
			zone:Destroy()
		end)
	end

	local pausedUntil = 0
	pausers[model] = function(seconds: number)
		pausedUntil = math.max(pausedUntil, os.clock() + seconds)
	end

	task.spawn(function()
		local runner = RUNNERS[meme.behavior] or runChaser
		-- El comportamiento termina al pararse o al congelarse; tras la pausa vuelve a empezar desde donde está
		repeat
			local ok, err = pcall(runner, hazard, function() return stopped or os.clock() < pausedUntil end)
			if not ok then
				warn("SYM hazard error (" .. meme.id .. "): " .. tostring(err))
				break
			end
			while not stopped and model.Parent and os.clock() < pausedUntil do
				task.wait(0.1)
			end
		until stopped or not model.Parent
		pausers[model] = nil
		if model and model.Parent then
			model:Destroy()
		end
	end)

	return hazard
end

return MemeFactory
