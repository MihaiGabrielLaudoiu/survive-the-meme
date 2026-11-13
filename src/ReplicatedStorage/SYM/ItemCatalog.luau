--!strict
-- Objetos que se llevan a la ronda (máx. MaxLoadout). Se compran con monedas o salen en la ruleta diaria.
-- Los usos se recargan cada ronda. BuildModel sirve para la herramienta y para la vista 3D de la tienda.
export type Item = {
	id: string,
	name: string,
	desc: string,
	kind: "melee" | "ranged" | "self",
	uses: number,
	price: number,
	rarity: string,
	color: Color3,
	range: number?,
	freeze: number?,
	push: number?,
	spinWeight: number,
}

local ItemCatalog = {}

ItemCatalog.MaxLoadout = 3
ItemCatalog.StarterItem = "bate"
ItemCatalog.SpinCooldown = 20 * 3600
ItemCatalog.HitReward = 2

ItemCatalog.Items = {
	{ id = "bate", name = "Bate", desc = "Golpe que congela 2 s y empuja al meme.", kind = "melee", uses = 6, price = 150, rarity = "Común", color = Color3.fromRGB(190, 130, 70), range = 10, freeze = 2, push = 14, spinWeight = 8 },
	{ id = "zapatillas", name = "Zapatillas turbo", desc = "Corres muchísimo durante 6 s.", kind = "self", uses = 3, price = 200, rarity = "Común", color = Color3.fromRGB(240, 70, 60), spinWeight = 8 },
	{ id = "mochila", name = "Mochila propulsora", desc = "Un salto enorme para escapar.", kind = "self", uses = 4, price = 350, rarity = "Raro", color = Color3.fromRGB(230, 60, 60), spinWeight = 5 },
	{ id = "pistola", name = "Pistola de agua", desc = "Disparo a distancia que congela 1,5 s.", kind = "ranged", uses = 8, price = 400, rarity = "Raro", color = Color3.fromRGB(255, 160, 40), range = 45, freeze = 1.5, push = 6, spinWeight = 5 },
	{ id = "espada", name = "Espada de espuma", desc = "Golpe que congela 3 s.", kind = "melee", uses = 6, price = 450, rarity = "Raro", color = Color3.fromRGB(70, 150, 255), range = 11, freeze = 3, push = 10, spinWeight = 3 },
	{ id = "escudo", name = "Escudo burbuja", desc = "Nada te hace daño durante 4 s.", kind = "self", uses = 2, price = 600, rarity = "Épico", color = Color3.fromRGB(120, 220, 255), spinWeight = 2 },
	{ id = "guante", name = "Guante Phonk", desc = "Bofetada con phonk: manda volando al meme (y a tus amigos, sin daño).", kind = "melee", uses = 8, price = 300, rarity = "Raro", color = Color3.fromRGB(170, 80, 255), range = 10, freeze = 0.5, push = 28, spinWeight = 5 },
	{ id = "varita", name = "Varita de hielo", desc = "Congela 5 s al meme que apuntes.", kind = "ranged", uses = 3, price = 700, rarity = "Épico", color = Color3.fromRGB(150, 230, 255), range = 50, freeze = 5, push = 0, spinWeight = 1 },
} :: { Item }

ItemCatalog.RarityColors = {
	["Común"] = Color3.fromRGB(200, 200, 200),
	["Raro"] = Color3.fromRGB(70, 150, 255),
	["Épico"] = Color3.fromRGB(180, 90, 255),
}

-- Premios de la ruleta diaria: monedas o un objeto (si ya lo tienes, se cambia por monedas)
ItemCatalog.SpinCoinPrizes = {
	{ coins = 50, weight = 30 },
	{ coins = 100, weight = 25 },
	{ coins = 250, weight = 12 },
	{ coins = 500, weight = 4 },
}
ItemCatalog.DuplicateCoins = 150


export type Prize = { coins: number?, item: string?, weight: number }
export type Case = { id: string, name: string, price: number, color: Color3, prizes: { Prize } }

-- Cajas que se abren con monedas ganadas jugando (nunca con Robux directamente).
-- Las probabilidades se enseñan siempre en la ventana de la ruleta.
ItemCatalog.Cases = {
	{ id = "comun", name = "Caja Común", price = 250, color = Color3.fromRGB(110, 200, 80), prizes = {
		{ coins = 100, weight = 35 }, { coins = 200, weight = 20 }, { item = "bate", weight = 10 },
		{ item = "zapatillas", weight = 15 }, { item = "mochila", weight = 10 }, { item = "pistola", weight = 7 },
		{ item = "espada", weight = 3 },
	} },
	{ id = "epica", name = "Caja Épica", price = 800, color = Color3.fromRGB(170, 90, 255), prizes = {
		{ coins = 400, weight = 30 }, { coins = 1000, weight = 8 }, { item = "pistola", weight = 15 },
		{ item = "espada", weight = 15 }, { item = "escudo", weight = 17 }, { item = "varita", weight = 15 },
	} },
} :: { Case }

-- La ruleta diaria gratis, con el mismo formato que las cajas
ItemCatalog.DailyCase = { id = "diaria", name = "Ruleta diaria", price = 0, color = Color3.fromRGB(255, 190, 40), prizes = {} } :: Case
for _, p in ipairs(ItemCatalog.SpinCoinPrizes) do
	table.insert(ItemCatalog.DailyCase.prizes, { coins = p.coins, weight = p.weight })
end
for _, item in ipairs(ItemCatalog.Items) do
	table.insert(ItemCatalog.DailyCase.prizes, { item = item.id, weight = item.spinWeight })
end

function ItemCatalog.GetCase(id: string): Case?
	if id == "diaria" then return ItemCatalog.DailyCase end
	for _, c in ipairs(ItemCatalog.Cases) do
		if c.id == id then return c end
	end
	return nil
end

-- Probabilidad de cada premio en %, para enseñarla al jugador
function ItemCatalog.Odds(case: Case): { { label: string, percent: number } }
	local total = 0
	for _, p in ipairs(case.prizes) do total += p.weight end
	local out = {}
	for _, p in ipairs(case.prizes) do
		local item = p.item and ItemCatalog.Get(p.item)
		local label = if item then item.name else (tostring(p.coins) .. " monedas")
		table.insert(out, { label = label, percent = math.floor(p.weight / total * 1000 + 0.5) / 10 })
	end
	return out
end

function ItemCatalog.Get(id: string): Item?
	for _, item in ipairs(ItemCatalog.Items) do
		if item.id == id then return item end
	end
	return nil
end

local function part(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.Massless = true
	if shape then p.Shape = shape end
	p.Parent = model
	return p
end

-- Objetos de la tienda gratuita de Roblox (ReplicatedStorage.SYM.ItemModels, importados sin scripts).
-- Si un objeto no tiene modelo importado se usa el de bloques de abajo. Escala para que se vea bien en la mano.
local IMPORTED_SCALE: { [string]: number } = {
	espada = 1.0, bate = 1.1, pistola = 0.85, varita = 0.45, mochila = 1.0, escudo = 1.7,
}

-- Cómo se agarran en la mano: del mango, con la punta hacia arriba (la pistola apunta al frente).
-- La posición es el punto del Handle que queda en la mano; el giro pone el eje largo hacia arriba.
ItemCatalog.Grips = {
	espada = CFrame.new(0, 0, -1.5) * CFrame.Angles(math.rad(90), 0, 0),
	bate = CFrame.new(0, 0, -1.7) * CFrame.Angles(math.rad(90), 0, 0), -- el pomo (-Z) en la mano, el bate hacia arriba
	pistola = CFrame.new(0, -0.35, 1.3) * CFrame.Angles(0, math.rad(-90), 0), -- por la empuñadura, cañón (-Z) al frente
	varita = CFrame.new(0, -0.9, 0),
	escudo = CFrame.Angles(0, math.rad(90), 0),
	mochila = CFrame.new(0, -0.3, 0),
} :: { [string]: CFrame }

local function importedModel(id: string): Model?
	local sym = game:GetService("ReplicatedStorage"):FindFirstChild("SYM")
	local folder = sym and sym:FindFirstChild("ItemModels")
	local src = folder and folder:FindFirstChild(id)
	if not src or not src:IsA("Model") then return nil end
	local m = src:Clone()
	local handle = m:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		-- sin Handle propio: uno invisible en el centro del conjunto hace de agarre
		local cf = m:GetBoundingBox()
		local h = Instance.new("Part")
		h.Name = "Handle"
		h.Size = Vector3.new(0.4, 0.4, 0.4)
		h.Transparency = 1
		h.CFrame = cf
		h.Parent = m
		handle = h
	end
	local scale = IMPORTED_SCALE[id] or 1
	if scale ~= 1 then pcall(function() m:ScaleTo(m:GetScale() * scale) end) end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
			if d ~= handle then
				local w = Instance.new("WeldConstraint")
				w.Part0 = handle :: BasePart
				w.Part1 = d
				w.Parent = d
			end
		end
	end
	m.Name = id
	m.PrimaryPart = handle :: BasePart
	return m
end

-- Modelo de bloques del objeto. La parte "Handle" va en la mano; el resto se suelda a ella.
function ItemCatalog.BuildModel(id: string): Model
	local imported = importedModel(id)
	if imported then return imported end
	local item = ItemCatalog.Get(id)
	local m = Instance.new("Model")
	m.Name = id
	local c = item and item.color or Color3.new(1, 1, 1)
	local dark = Color3.fromRGB(50, 45, 50)
	local white = Color3.new(1, 1, 1)
	local O = CFrame.new()
	local handle: Part
	if id == "bate" then
		handle = part(m, "Handle", Vector3.new(0.5, 1.6, 0.5), O, dark)
		part(m, "Body", Vector3.new(0.7, 2.6, 0.7), O * CFrame.new(0, 2, 0), c)
		part(m, "Tip", Vector3.new(0.9, 0.9, 0.9), O * CFrame.new(0, 3.6, 0), c)
	elseif id == "espada" then
		handle = part(m, "Handle", Vector3.new(0.4, 1.4, 0.4), O, dark)
		part(m, "Guard", Vector3.new(1.8, 0.35, 0.5), O * CFrame.new(0, 0.85, 0), Color3.fromRGB(255, 200, 40))
		part(m, "Blade", Vector3.new(0.6, 3.6, 0.25), O * CFrame.new(0, 2.85, 0), c)
		part(m, "Point", Vector3.new(0.4, 0.4, 0.25), O * CFrame.new(0, 4.8, 0), white)
	elseif id == "pistola" then
		handle = part(m, "Handle", Vector3.new(0.5, 1.2, 0.6), O, c)
		part(m, "Body", Vector3.new(0.7, 0.8, 2), O * CFrame.new(0, 0.9, -0.6), c)
		part(m, "Tank", Vector3.new(0.9, 0.9, 0.9), O * CFrame.new(0, 1.6, 0), Color3.fromRGB(80, 170, 255), Enum.PartType.Ball)
		part(m, "Barrel", Vector3.new(0.35, 0.35, 1.2), O * CFrame.new(0, 0.9, -2.1), dark)
	elseif id == "varita" then
		handle = part(m, "Handle", Vector3.new(0.35, 2.6, 0.35), O, Color3.fromRGB(240, 240, 255))
		part(m, "Gem", Vector3.new(0.9, 0.9, 0.9), O * CFrame.new(0, 1.7, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0), c)
		part(m, "Spark", Vector3.new(0.4, 0.4, 0.4), O * CFrame.new(0.5, 2.3, 0), white)
	elseif id == "mochila" then
		handle = part(m, "Handle", Vector3.new(1.6, 2, 0.8), O, c)
		part(m, "TankL", Vector3.new(0.7, 1.8, 0.7), O * CFrame.new(-0.5, 0, 0.7), Color3.fromRGB(200, 200, 210))
		part(m, "TankR", Vector3.new(0.7, 1.8, 0.7), O * CFrame.new(0.5, 0, 0.7), Color3.fromRGB(200, 200, 210))
		part(m, "Flame", Vector3.new(0.6, 0.6, 0.6), O * CFrame.new(0, -1.3, 0.7), Color3.fromRGB(255, 170, 40))
	elseif id == "escudo" then
		handle = part(m, "Handle", Vector3.new(0.4, 1.2, 0.4), O, dark)
		local bubble = part(m, "Bubble", Vector3.new(3, 3, 3), O * CFrame.new(0, 2, 0), c, Enum.PartType.Ball)
		bubble.Transparency = 0.35
		part(m, "Shine", Vector3.new(0.6, 0.6, 0.6), O * CFrame.new(-0.7, 2.7, -1.2), white, Enum.PartType.Ball)
	elseif id == "guante" then
		handle = part(m, "Handle", Vector3.new(1.2, 0.8, 0.9), O, Color3.fromRGB(240, 240, 255)) -- puño
		part(m, "Palm", Vector3.new(1.6, 1.6, 0.9), O * CFrame.new(0, 1.2, 0), c)
		for f = 0, 3 do
			part(m, "Finger" .. f, Vector3.new(0.35, 0.9, 0.7), O * CFrame.new(-0.6 + f * 0.4, 2.4, 0), c)
		end
		part(m, "Thumb", Vector3.new(0.4, 0.8, 0.7), O * CFrame.new(1, 1.4, 0) * CFrame.Angles(0, 0, math.rad(-40)), c)
	else -- zapatillas
		handle = part(m, "Handle", Vector3.new(1, 0.8, 2), O, c)
		part(m, "Sole", Vector3.new(1.1, 0.3, 2.1), O * CFrame.new(0, -0.5, 0), white)
		part(m, "Toe", Vector3.new(1, 0.6, 0.6), O * CFrame.new(0, -0.1, -1.2), c)
		part(m, "Stripe", Vector3.new(1.05, 0.25, 1.2), O * CFrame.new(0, 0.1, 0.2), white)
	end
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") and p ~= handle then
			local w = Instance.new("WeldConstraint")
			w.Part0 = handle
			w.Part1 = p
			w.Parent = p
		end
	end
	m.PrimaryPart = handle
	return m
end

return ItemCatalog
