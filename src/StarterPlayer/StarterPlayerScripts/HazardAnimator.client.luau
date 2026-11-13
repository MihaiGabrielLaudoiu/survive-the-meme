--!strict
-- Da vida a los memes: el servidor solo mueve su raíz; aquí se anima el cuerpo (Motor6D.Transform)
-- según lo rápido que se desplaza. Es puramente visual y local, no viaja por red.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "SYM_Hazard"

-- Una extremidad animable: Motor6D o Bone. `rest` baja los brazos de los modelos en T,
-- `axis` es el eje (en el espacio de la articulación) sobre el que balancea adelante/atrás.
type Limb = {
	joint: any,
	rest: CFrame,
	axis: Vector3,
	sign: number,
}

type Rig = {
	limbs: { Limb },
	root: BasePart,
	motor: Motor6D,
	height: number,
	flying: boolean,
	lastPos: Vector3,
	lastYaw: number,
	speed: number,
	turn: number,
	phase: number,
	seed: number,
	windUntil: number, -- se agacha para coger impulso antes de atacar
	strikeUntil: number, -- salto hacia delante al soltar el golpe
	lastVoice: number?,
	spawnAt: number, -- para la caída del cielo al aparecer
	landed: boolean,
}


local WIND_UP = 0.6
local STRIKE = 0.25

local rigs: { [Instance]: Rig } = {}

-- nube de bloques de polvo y golpe seco al aterrizar un meme (solo visual, local)
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local AudioCatalog = require(game:GetService("ReplicatedStorage"):WaitForChild("SYM"):WaitForChild("AudioCatalog"))
local function landingDust(pos: Vector3, h: number)
	local ground = Vector3.new(pos.X, 0.6, pos.Z)
	for i = 1, 10 do
		local a = (i / 10) * math.pi * 2
		local cube = Instance.new("Part")
		cube.Size = Vector3.new(1.4, 1.4, 1.4)
		cube.Color = Color3.fromRGB(225, 215, 195)
		cube.Material = Enum.Material.SmoothPlastic
		cube.Anchored = true
		cube.CanCollide = false
		cube.CanQuery = false
		cube.CanTouch = false
		cube.CastShadow = false
		cube.CFrame = CFrame.new(ground)
		cube.Parent = workspace
		local out = ground + Vector3.new(math.cos(a), 0, math.sin(a)) * (h * 0.6 + 4) + Vector3.new(0, math.random() * 2, 0)
		TweenService:Create(cube, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(out) * CFrame.Angles(math.random() * 3, math.random() * 3, 0), Transparency = 1, Size = Vector3.new(0.4, 0.4, 0.4) }):Play()
		Debris:AddItem(cube, 0.6)
	end
	local s = Instance.new("Sound")
	s.SoundId = AudioCatalog.Explosion
	s.Volume = 0.35
	s.PlaybackSpeed = 1.4
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 2)
end

local function has(name: string, words: { string }): boolean
	for _, word in ipairs(words) do
		if name:find(word, 1, true) then return true end
	end
	return false
end

local LOWER = { "lower", "fore", "elbow", "hand", "wrist", "knee", "foot", "ankle", "shin", "calf", "finger", "thumb", "toe" }

local function limbKind(name: string): string?
	name = name:lower()
	if has(name, { "shoulder" }) or (has(name, { "arm" }) and not has(name, LOWER)) then return "arm" end
	if has(name, { "hip", "thigh" }) or (has(name, { "leg" }) and not has(name, LOWER)) then return "leg" end
	return nil
end

local function collectLimbs(model: Instance, root: BasePart): { Limb }
	local limbs: { Limb } = {}
	local counts = { arm = 0, leg = 0 }
	for _, desc in ipairs(model:GetDescendants()) do
		local jointCFrame: CFrame? = nil
		local tip: Vector3? = nil
		if desc:IsA("Motor6D") and desc.Name ~= "SYM_Wobble" and desc.Part0 and desc.Part1 then
			jointCFrame = desc.Part0.CFrame * desc.C0
			tip = desc.Part1.Position
		elseif desc:IsA("Bone") then
			local child = desc:FindFirstChildWhichIsA("Bone")
			if child then
				jointCFrame = desc.WorldCFrame
				tip = child.WorldPosition
			end
		end
		local kind = limbKind(desc.Name)
		if jointCFrame and tip and kind then
			local name = desc.Name:lower()
			counts[kind] += 1
			-- izquierda y derecha van a contrapié; brazos al revés que las piernas
			local side = if has(name, { "left" }) or name:match("[%._ ]l$") then 1
				elseif has(name, { "right" }) or name:match("[%._ ]r$") then -1
				else (if counts[kind] % 2 == 1 then 1 else -1)
			local rest = CFrame.identity
			if kind == "arm" then
				local dir = tip - jointCFrame.Position
				if dir.Magnitude > 0.05 then
					local localDir = jointCFrame:VectorToObjectSpace(dir.Unit)
					local localDown = jointCFrame:VectorToObjectSpace(-root.CFrame.UpVector)
					local angle = math.acos(math.clamp(localDir:Dot(localDown), -1, 1))
					local axis = localDir:Cross(localDown)
					-- brazo casi horizontal = pose en T: se baja un 80 % hacia el suelo
					if angle > math.rad(50) and axis.Magnitude > 0.01 then
						rest = CFrame.fromAxisAngle(axis.Unit, angle * 0.8)
					end
				end
			end
			table.insert(limbs, {
				joint = desc,
				rest = rest,
				axis = jointCFrame:VectorToObjectSpace(root.CFrame.RightVector),
				sign = side * (if kind == "arm" then -1 else 1),
			})
		end
	end
	return limbs
end

local function track(model: Instance)
	task.spawn(function()
		local root = model:WaitForChild("SYM_Root", 5)
		local motor = root and root:WaitForChild("SYM_Wobble", 5)
		if not root or not motor or not root:IsA("BasePart") or not motor:IsA("Motor6D") then return end
		task.wait(0.2) -- margen para que llegue el resto del esqueleto
		if not model.Parent then return end
		local _, yaw = root.CFrame:ToOrientation()
		rigs[model] = {
			limbs = collectLimbs(model, root),
			root = root,
			motor = motor,
			height = (model:GetAttribute("SYM_Height") :: number?) or 8,
			flying = model:GetAttribute("SYM_Fly") == true,
			lastPos = root.Position,
			lastYaw = yaw,
			speed = 0,
			turn = 0,
			phase = math.random() * 6,
			seed = math.random() * 10,
			windUntil = 0,
			strikeUntil = 0,
			spawnAt = os.clock(),
			landed = false,
		}
	end)
end

for _, model in ipairs(CollectionService:GetTagged(TAG)) do
	track(model)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(track)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(model)
	rigs[model] = nil
end)

-- Cada aviso en el suelo hace que el meme más cercano coja impulso y luego golpee
workspace.ChildAdded:Connect(function(child)
	if child.Name ~= "SYM_Telegraph" or not child:IsA("BasePart") then return end
	local best: Rig? = nil
	-- solo el meme que está encima del aviso (lluvias, meteoritos o bombas lejanas no son suyos)
	local bestDist = 30
	for _, rig in pairs(rigs) do
		local d = (rig.root.Position - child.Position).Magnitude
		if d < bestDist then best, bestDist = rig, d end
	end
	if best then
		-- el salto coincide con el final del aviso, que es cuando llega el golpe
		local now = os.clock()
		-- su frase típica al cargar el ataque (como mucho cada 3,5 s para no saturar)
		local voice = best.root:FindFirstChild("SYM_Voice")
		if voice and voice:IsA("Sound") and now - (best.lastVoice or 0) > 3.5 then
			best.lastVoice = now
			voice:Play()
		end
		local dur = (child:GetAttribute("SYM_Duration") :: number?) or (WIND_UP + STRIKE)
		best.strikeUntil = now + math.max(dur, STRIKE)
		best.windUntil = best.strikeUntil - STRIKE
	end
end)

RunService.PreSimulation:Connect(function(dt: number)
	if dt <= 0 then return end
	local now = os.clock()
	for model, rig in pairs(rigs) do
		if not rig.root.Parent then
			rigs[model] = nil
			continue
		end
		local pos = rig.root.Position
		local _, yaw = rig.root.CFrame:ToOrientation()
		local flat = Vector3.new(pos.X - rig.lastPos.X, 0, pos.Z - rig.lastPos.Z)
		local yawDelta = (yaw - rig.lastYaw + math.pi) % (2 * math.pi) - math.pi
		local blend = math.min(1, dt * 8)
		rig.speed += (math.min(flat.Magnitude / dt, 120) - rig.speed) * blend
		rig.turn += (math.clamp(yawDelta / dt, -6, 6) - rig.turn) * blend
		rig.lastPos, rig.lastYaw = pos, yaw

		local h = rig.height
		local moving = math.clamp(rig.speed / 14, 0, 1) -- 0 parado, 1 a toda pastilla
		local t = now + rig.seed
		local offsetY, pitch, roll, yawWobble = 0, 0, 0, 0

		if rig.flying then
			offsetY = math.sin(t * 2.2) * h * 0.05
			roll = math.clamp(-rig.turn * 0.25, -0.6, 0.6) + math.sin(t * 1.7) * 0.06
			pitch = -moving * 0.12 + math.sin(t * 1.3) * 0.04
		else
			-- pasos: cuanto más rápido, más zancada; el cuerpo bota y se balancea de lado a lado
			rig.phase += dt * (5 + rig.speed * 0.35) * moving
			local step = math.sin(rig.phase)
			-- sin extremidades que mover, el cuerpo entero hace de zancada: bota más y se contonea de lado a lado
			local waddle = if #rig.limbs == 0 then 1 else 0
			offsetY = math.abs(step) * h * (0.07 + 0.06 * waddle) * moving
			roll = step * (0.16 + 0.16 * waddle) * moving - math.clamp(rig.turn * 0.05, -0.2, 0.2)
			pitch = (-0.14 - 0.05 * waddle) * moving
			yawWobble = math.cos(rig.phase) * (0.1 + 0.14 * waddle) * moving
			-- en reposo: respira y se mece un poco para que no parezca una estatua
			local idle = 1 - moving
			offsetY += (math.sin(t * 2.4) * 0.5 + 0.5) * h * 0.02 * idle
			roll += math.sin(t * 1.6) * 0.045 * idle
			pitch += math.sin(t * 1.1) * 0.03 * idle
		end

		-- APARICIÓN: cae del cielo (0,55 s), aterriza aplastándose y levanta polvo
		local sinceSpawn = now - rig.spawnAt
		if sinceSpawn < 0.55 then
			local k = sinceSpawn / 0.55
			offsetY += h * 4 * (1 - k) * (1 - k)
			pitch -= 0.25 * (1 - k)
		elseif sinceSpawn < 0.85 then
			if not rig.landed then
				rig.landed = true
				landingDust(rig.root.Position, h)
			end
			local j = math.sin((sinceSpawn - 0.55) / 0.3 * math.pi)
			offsetY -= h * 0.15 * j
			pitch += 0.2 * j
		end

		-- congelado por un objeto: quieto y tiritando
		if model:FindFirstChild("SYM_Frozen") then
			rig.motor.Transform = CFrame.Angles(0, 0, math.sin(now * 40) * 0.03)
			continue
		end

		-- anticipación: se agacha, tiembla y se echa atrás; luego da un salto hacia delante
		if now < rig.windUntil then
			local k = math.clamp(1 - (rig.windUntil - now) / WIND_UP, 0, 1)
			local crouch = math.sin(k * math.pi * 0.5)
			offsetY -= h * 0.12 * crouch
			pitch += 0.3 * crouch
			roll += math.sin(now * 55) * 0.05 * crouch
		elseif now < rig.strikeUntil then
			local k = 1 - (rig.strikeUntil - now) / STRIKE
			local pop = math.sin(k * math.pi)
			offsetY += h * 0.15 * pop
			pitch -= 0.35 * pop
		end

		rig.motor.Transform = CFrame.new(0, offsetY, 0) * CFrame.Angles(pitch, yawWobble, roll)

		if #rig.limbs > 0 then
			local swing = if rig.flying then math.sin(t * 3) * 0.15 else math.sin(rig.phase) * 0.85 * moving + math.sin(t * 1.5) * 0.05
			for _, limb in ipairs(rig.limbs) do
				limb.joint.Transform = CFrame.fromAxisAngle(limb.axis, swing * limb.sign) * limb.rest
			end
		end
	end
end)
