--!strict
-- MemeInventor: cuando el jugador escribe algo que no está en el catálogo, se fabrica un meme nuevo
-- a partir del texto. La misma palabra da siempre la misma criatura (semilla = hash del texto), así
-- el jugador siente que la ha inventado él y puede volver a invocarla.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local MemeLibrary = require(ReplicatedStorage:WaitForChild("SYM"):WaitForChild("MemeLibrary"))

local MemeInventor = {}

local MAX_CACHED = 60 -- plantillas inventadas guardadas por servidor
local cache: { [string]: MemeLibrary.Meme } = {}
local cacheOrder: { string } = {}

-- Comportamientos que no dependen de un modelo concreto
local GROUND_BEHAVIORS = {
	"chaser", "ninja_dash", "ricochet", "whirlwind", "toxic_bubbles", "earthquake_roots",
	"banana_launcher", "coin_storm", "dance_blast", "swamp_slam", "sonic_slow", "puddle",
	"tung_beat", "skibidi_flush", "stampede", "maxwell_bounce", "sad_rain", "glorbo_bite",
}
local AIR_BEHAVIORS = { "bomber", "aerial_dive" }

-- Palabras que orientan el resultado. `trait` añade piezas; `behavior` fuerza cómo ataca.
local KEYWORDS: { { words: { string }, trait: string?, behavior: string?, hue: number? } } = {
	{ words = { "gato", "cat", "kitty", "michi", "miau" }, trait = "ears" },
	{ words = { "perro", "dog", "lobo", "wolf", "zorro", "fox" }, trait = "ears" },
	{ words = { "rey", "king", "reina", "queen", "jefe", "boss" }, trait = "crown" },
	{ words = { "demonio", "diablo", "devil", "demon", "toro", "bull" }, trait = "horns", hue = 0 },
	{ words = { "bomba", "bomb", "nuke", "nuclear", "tnt", "dinamita" }, trait = "fuse", behavior = "bomber" },
	{ words = { "fuego", "fire", "lava", "volcan", "llama", "sol" }, trait = "fire", hue = 0.06 },
	{ words = { "hielo", "ice", "nieve", "snow", "frio" }, trait = "ice", hue = 0.55, behavior = "sonic_slow" },
	{ words = { "pajaro", "bird", "avion", "plane", "dragon", "angel", "murcielago", "bat" }, trait = "wings", behavior = "aerial_dive" },
	{ words = { "ninja", "samurai", "asesino", "espada" }, behavior = "ninja_dash", hue = 0.75 },
	{ words = { "baile", "dance", "fiesta", "party", "dj", "musica" }, behavior = "dance_blast", hue = 0.85 },
	{ words = { "caca", "poop", "moco", "slime", "baba", "veneno", "toxic" }, behavior = "toxic_bubbles", hue = 0.3 },
	{ words = { "dinero", "money", "oro", "gold", "rico", "robux" }, behavior = "coin_storm", hue = 0.13 },
	{ words = { "gordo", "fat", "gigante", "giant", "mega", "titan", "colosal" }, trait = "huge", behavior = "swamp_slam" },
	{ words = { "mini", "baby", "bebe", "pequeno", "tiny" }, trait = "tiny" },
	{ words = { "pelota", "ball", "balon", "futbol", "rebote" }, behavior = "ricochet" },
	{ words = { "tornado", "huracan", "viento", "wind", "giro" }, behavior = "whirlwind" },
	{ words = { "ojo", "eye", "ciclope", "cyclops" }, trait = "oneeye" },
	{ words = { "arana", "spider", "pulpo", "octopus", "kraken" }, trait = "manylegs" },
}

local function hash(text: string): number
	local h = 5381
	for i = 1, #text do
		h = (h * 33 + text:byte(i)) % 2147483647
	end
	return h
end

local function newPart(model: Model, shape: string, size: Vector3, pos: Vector3, color: Color3, rot: Vector3?, material: Enum.Material?): BasePart
	local part: BasePart
	if shape == "wedge" then
		part = Instance.new("WedgePart")
	else
		local p = Instance.new("Part")
		if shape == "ball" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
		elseif shape == "cyl" then
			p.Shape = Enum.PartType.Cylinder
		end
		part = p
	end
	part.Anchored = true
	part.CanCollide = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = material or Enum.Material.SmoothPlastic
	part.Size = size
	part.Color = color
	local r = rot or Vector3.zero
	part.CFrame = CFrame.new(pos) * CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
	part.Parent = model
	return part
end

-- Cara en el plano frontal (-Z) centrada en `center`; `scale` según el tamaño de la cabeza
local function addFace(model: Model, rng: Random, center: Vector3, scale: number, traits: { [string]: boolean })
	local white, black = Color3.fromRGB(250, 250, 245), Color3.fromRGB(15, 15, 18)
	local eyeCount = if traits.oneeye then 1 else (if rng:NextNumber() < 0.12 then 3 else 2)
	local eyeSize = scale * rng:NextNumber(0.22, 0.42)
	local spread = scale * rng:NextNumber(0.28, 0.42)
	local crossEyed = rng:NextNumber() < 0.35
	for i = 1, eyeCount do
		local offsetX = if eyeCount == 1 then 0 else (i - (eyeCount + 1) / 2) * spread * 2 / (eyeCount - 1)
		-- ojos desiguales a propósito: queda más meme
		local thisSize = eyeSize * rng:NextNumber(0.8, 1.25)
		local eyePos = center + Vector3.new(offsetX, scale * 0.18, 0)
		newPart(model, "ball", Vector3.new(thisSize, thisSize * rng:NextNumber(0.85, 1.2), thisSize * 0.4), eyePos, white)
		local look = if crossEyed then -math.sign(offsetX) * thisSize * 0.18 else rng:NextNumber(-0.15, 0.15) * thisSize
		newPart(model, "ball", Vector3.new(thisSize * 0.45, thisSize * 0.5, thisSize * 0.3), eyePos + Vector3.new(look, 0, -thisSize * 0.14), black)
	end
	local mouthY = center.Y - scale * 0.28
	local mouth = rng:NextInteger(1, 4)
	if mouth == 1 then -- sonrisa enorme con dientes
		newPart(model, "ball", Vector3.new(scale * 0.7, scale * 0.3, scale * 0.2), Vector3.new(center.X, mouthY, center.Z), Color3.fromRGB(120, 25, 30))
		newPart(model, "block", Vector3.new(scale * 0.45, scale * 0.09, scale * 0.12), Vector3.new(center.X, mouthY + scale * 0.07, center.Z - scale * 0.05), white)
	elseif mouth == 2 then -- boca abierta de susto
		newPart(model, "ball", Vector3.new(scale * 0.3, scale * 0.42, scale * 0.2), Vector3.new(center.X, mouthY, center.Z), black)
	elseif mouth == 3 then -- raya seria
		newPart(model, "block", Vector3.new(scale * 0.55, scale * 0.07, scale * 0.1), Vector3.new(center.X, mouthY, center.Z), black)
	else -- morros
		local lip = Color3.fromRGB(190, 60, 50)
		newPart(model, "ball", Vector3.new(scale * 0.75, scale * 0.16, scale * 0.3), Vector3.new(center.X, mouthY + scale * 0.07, center.Z), lip)
		newPart(model, "ball", Vector3.new(scale * 0.65, scale * 0.14, scale * 0.28), Vector3.new(center.X, mouthY - scale * 0.06, center.Z), lip)
	end
end

local function addNameTag(model: Model, anchorPos: Vector3, display: string, color: Color3)
	local anchor = newPart(model, "block", Vector3.new(0.2, 0.2, 0.2), anchorPos, color)
	anchor.Transparency = 1
	anchor.Name = "NameAnchor"
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromScale(10, 2)
	billboard.LightInfluence = 0
	billboard.MaxDistance = 400
	billboard.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = display
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = Color3.fromRGB(20, 20, 25)
	label.Parent = billboard
end

local function buildModel(name: string, display: string, rng: Random, traits: { [string]: boolean }, hue: number): Model
	local model = Instance.new("Model")
	model.Name = name

	local main = Color3.fromHSV(hue, rng:NextNumber(0.55, 0.9), rng:NextNumber(0.75, 1))
	local second = Color3.fromHSV((hue + rng:NextNumber(0.3, 0.6)) % 1, rng:NextNumber(0.5, 0.9), rng:NextNumber(0.6, 0.95))
	local dark = Color3.fromHSV(hue, 0.6, 0.3)
	local V = Vector3.new

	local archetype = rng:NextInteger(1, 4) -- 1 bípedo, 2 bola con patas, 3 cuadrúpedo, 4 torre
	if traits.wings then archetype = 2 end
	if traits.manylegs then archetype = 2 end

	local headCenter: Vector3
	local headScale: number
	local topY: number
	local root: BasePart

	if archetype == 1 then
		local torsoW, torsoH = rng:NextNumber(3, 4.6), rng:NextNumber(2.6, 4)
		local legH = rng:NextNumber(1.2, 2.6)
		root = newPart(model, "block", V(torsoW, torsoH, 2.2), V(0, legH + torsoH / 2, 0), second)
		for _, side in ipairs({ -1, 1 }) do
			newPart(model, "block", V(torsoW * 0.36, legH, 1.6), V(side * torsoW * 0.26, legH / 2, 0), dark)
			newPart(model, "block", V(1.1, torsoH * 0.9, 1.2), V(side * (torsoW / 2 + 0.65), legH + torsoH * 0.52, 0), main, V(0, 0, side * rng:NextNumber(4, 40)))
		end
		headScale = rng:NextNumber(3.2, 5.6) -- cabezones
		local headY = legH + torsoH + headScale * 0.42
		newPart(model, if rng:NextNumber() < 0.5 then "ball" else "block", V(headScale * 1.1, headScale * 0.9, headScale), V(0, headY, -0.1), main)
		headCenter = V(0, headY, -headScale / 2 - 0.05)
		topY = headY + headScale * 0.45
	elseif archetype == 2 then
		headScale = rng:NextNumber(5, 7.5)
		local legH = rng:NextNumber(0.8, 1.8)
		local centerY = legH + headScale * 0.45
		root = newPart(model, "ball", V(headScale * rng:NextNumber(0.95, 1.25), headScale * 0.95, headScale), V(0, centerY, 0), main)
		local legCount = if traits.manylegs then 4 else 1
		for i = 1, legCount do
			for _, side in ipairs({ -1, 1 }) do
				local z = if legCount == 1 then 0 else (i - 2.5) * headScale * 0.2
				local x = if legCount == 1 then side * headScale * 0.22 else side * headScale * 0.5
				newPart(model, "block", V(1.1, legH + 1, 1.3), V(x, (legH + 1) / 2 - 0.3, z), dark, if legCount > 1 then V(0, 0, side * 25) else nil)
			end
		end
		headCenter = V(0, centerY + headScale * 0.05, -headScale / 2 - 0.05)
		topY = centerY + headScale * 0.47
	elseif archetype == 3 then
		local bodyL = rng:NextNumber(4.5, 7)
		local legH = rng:NextNumber(1.4, 2.4)
		root = newPart(model, "ball", V(3.2, 3, bodyL), V(0, legH + 1.3, 0.8), second)
		for _, side in ipairs({ -1, 1 }) do
			for _, z in ipairs({ -bodyL * 0.28, bodyL * 0.32 }) do
				newPart(model, "block", V(0.9, legH + 0.6, 0.9), V(side * 1, (legH + 0.6) / 2, z + 0.8), dark)
			end
		end
		newPart(model, "ball", V(1, 1, 2.6), V(0, legH + 2.2, bodyL / 2 + 1.4), main, V(-35, 0, 0)) -- cola
		headScale = rng:NextNumber(3.2, 4.8)
		local headY = legH + 2.6 + headScale * 0.2
		newPart(model, "ball", V(headScale * 1.05, headScale * 0.9, headScale), V(0, headY, -bodyL / 2 + 0.2), main)
		headCenter = V(0, headY, -bodyL / 2 + 0.2 - headScale / 2 - 0.05)
		topY = headY + headScale * 0.45
	else
		local w = rng:NextNumber(2.6, 3.8)
		local h = rng:NextNumber(6, 9)
		root = newPart(model, "block", V(w, h, w * 0.8), V(0, h / 2 + 0.8, 0), main)
		for _, side in ipairs({ -1, 1 }) do
			newPart(model, "block", V(w * 0.4, 0.8, w * 1.1), V(side * w * 0.26, 0.4, -0.2), dark)
			newPart(model, "block", V(0.7, h * 0.45, 0.7), V(side * (w / 2 + 0.4), h * 0.5, 0), second, V(0, 0, side * 12))
		end
		headScale = w * 1.15
		headCenter = V(0, h * 0.72 + 0.8, -w * 0.4 - 0.05)
		topY = h + 0.8
	end

	addFace(model, rng, headCenter, headScale, traits)

	-- Rasgos sacados de las palabras clave
	if traits.ears then
		for _, side in ipairs({ -1, 1 }) do
			newPart(model, "wedge", V(0.7, headScale * 0.38, headScale * 0.32), V(side * headScale * 0.32, topY + headScale * 0.12, headCenter.Z + headScale * 0.45), main, V(0, 90 * side, 0))
		end
	end
	if traits.horns then
		for _, side in ipairs({ -1, 1 }) do
			newPart(model, "wedge", V(0.5, headScale * 0.45, headScale * 0.2), V(side * headScale * 0.3, topY + headScale * 0.15, headCenter.Z + headScale * 0.4), Color3.fromRGB(240, 235, 215), V(0, 90 * side, side * -15))
		end
	end
	if traits.crown then
		local gold = Color3.fromRGB(255, 205, 40)
		newPart(model, "cyl", V(0.7, headScale * 0.6, headScale * 0.6), V(0, topY + 0.3, headCenter.Z + headScale * 0.5), gold, V(0, 0, 90), Enum.Material.SmoothPlastic)
		for i = 0, 3 do
			local a = i * math.pi / 2
			newPart(model, "block", V(0.4, 0.8, 0.4), V(math.cos(a) * headScale * 0.24, topY + 0.95, headCenter.Z + headScale * 0.5 + math.sin(a) * headScale * 0.24), gold, nil, Enum.Material.SmoothPlastic)
		end
	end
	if traits.fuse then
		newPart(model, "block", V(0.3, 1.6, 0.3), V(0, topY + 0.7, headCenter.Z + headScale * 0.5), Color3.fromRGB(60, 50, 40), V(0, 0, 15))
		local spark = newPart(model, "ball", V(0.7, 0.7, 0.7), V(-0.2, topY + 1.6, headCenter.Z + headScale * 0.5), Color3.fromRGB(255, 170, 30), nil, Enum.Material.SmoothPlastic)
		local sparkles = Instance.new("Sparkles")
		sparkles.Parent = spark
	end
	if traits.fire then
		local fire = Instance.new("Fire")
		fire.Size = headScale * 2
		fire.Heat = 12
		fire.Parent = root
	end
	if traits.ice then
		for _, part in ipairs(model:GetChildren()) do
			if part:IsA("BasePart") and part.Color == main then
				part.Material = Enum.Material.Ice
			end
		end
	end
	if traits.wings then
		for _, side in ipairs({ -1, 1 }) do
			newPart(model, "wedge", V(0.4, headScale * 0.7, headScale * 1.1), V(side * headScale * 0.85, root.Position.Y + headScale * 0.1, 0.5), second, V(0, 0, side * -70))
		end
	end

	addNameTag(model, Vector3.new(0, topY + headScale * 0.5 + 1.2, 0), display, main:Lerp(Color3.new(1, 1, 1), 0.35))
	model.PrimaryPart = root
	return model
end

-- Plantilla para un meme del catálogo ampliado (sin modelo hecho a mano)
function MemeInventor.BuildCatalogTemplate(meme: MemeLibrary.Meme): Model
	local folder = ServerStorage:WaitForChild("SYM"):WaitForChild("MemeModels")
	local existing = folder:FindFirstChild(meme.model)
	if existing and existing:IsA("Model") then return existing end
	local traits: { [string]: boolean } = {}
	for _, t in ipairs(meme.traits or {}) do
		traits[t] = true
	end
	local template = buildModel(meme.model, meme.display, Random.new(hash(meme.id)), traits, meme.hue or 0.5)
	template.Parent = folder
	return template
end

-- ¿Sirve este texto como nombre de meme inventado?
function MemeInventor.IsValidName(rawText: string): boolean
	local clean = MemeLibrary.Normalize(rawText)
	if #clean < 3 or #clean > 24 or MemeLibrary.IsPhrase(rawText) then return false end
	local letters = select(2, clean:gsub("%a", ""))
	return letters >= 3
end

-- `displayText` debe venir ya filtrado por TextService. Devuelve un meme listo para MemeFactory.Spawn.
function MemeInventor.Invent(rawText: string, displayText: string): MemeLibrary.Meme
	local clean = MemeLibrary.Normalize(rawText)
	local cached = cache[clean]
	if cached then return cached end

	local seed = hash(clean)
	local rng = Random.new(seed)
	local traits: { [string]: boolean } = {}
	local forcedBehavior: string? = nil
	local hue = rng:NextNumber()
	for _, rule in ipairs(KEYWORDS) do
		for _, word in ipairs(rule.words) do
			if clean:find(word, 1, true) then
				if rule.trait then traits[rule.trait] = true end
				forcedBehavior = forcedBehavior or rule.behavior
				if rule.hue then hue = rule.hue end
				break
			end
		end
	end

	local behavior = forcedBehavior
	if not behavior then
		if rng:NextNumber() < 0.15 then
			behavior = AIR_BEHAVIORS[rng:NextInteger(1, #AIR_BEHAVIORS)]
		else
			behavior = GROUND_BEHAVIORS[rng:NextInteger(1, #GROUND_BEHAVIORS)]
		end
	end

	local roll = rng:NextNumber()
	local rarity: MemeLibrary.RarityType = if roll < 0.4 then "Comun"
		elseif roll < 0.68 then "Poco Comun"
		elseif roll < 0.86 then "Raro"
		elseif roll < 0.95 then "Epico"
		elseif roll < 0.99 then "Legendario"
		else "Mitico"
	local power = ({ Comun = 0.85, ["Poco Comun"] = 1, Raro = 1.1, Epico = 1.25, Legendario = 1.4, Mitico = 1.6 })[rarity]

	local targetScale = rng:NextNumber(11, 16)
	if traits.huge then targetScale = 24 end
	if traits.tiny then targetScale = 6 end

	local modelName = "Invented_" .. seed
	local display = displayText:upper()
	local folder = ServerStorage:WaitForChild("SYM"):WaitForChild("MemeModels")
	local template = buildModel(modelName, display, rng, traits, hue)
	template.Parent = folder

	local meme: MemeLibrary.Meme = {
		id = "inv_" .. seed,
		display = display,
		model = modelName,
		behavior = behavior :: string,
		targetScale = targetScale,
		speed = (if traits.tiny then 30 else rng:NextNumber(14, 26)) * (if traits.huge then 0.7 else 1),
		damage = math.floor(rng:NextNumber(16, 28) * power),
		knockback = math.floor(rng:NextNumber(50, 110) * power),
		attackRadius = if traits.huge then 30 else rng:NextNumber(12, 22),
		rarity = rarity,
		color = Color3.fromHSV(hue, 0.8, 1),
		description = "Un meme recién inventado.",
		tip = MemeLibrary.BehaviorTips[behavior :: string],
		aliases = {},
	}

	cache[clean] = meme
	table.insert(cacheOrder, clean)
	if #cacheOrder > MAX_CACHED then
		local oldest = table.remove(cacheOrder, 1) :: string
		local old = cache[oldest]
		cache[oldest] = nil
		local oldTemplate = old and folder:FindFirstChild(old.model)
		if oldTemplate then oldTemplate:Destroy() end
	end
	return meme
end

return MemeInventor
