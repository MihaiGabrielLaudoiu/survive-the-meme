--!strict
-- Objetos de ronda (bate, espada, pistola, varita, mochila, escudo, zapatillas): tienda con monedas,
-- equipamiento de hasta 3, ruleta diaria gratis y las herramientas que se reparten al empezar cada ronda.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local SYM = ReplicatedStorage:WaitForChild("SYM")
local Events = SYM:WaitForChild("Events")
local ItemCatalog = require(SYM:WaitForChild("ItemCatalog"))
local ItemAction = Events:WaitForChild("ItemAction") :: RemoteFunction
local PlaySoundEffect = Events:WaitForChild("PlaySoundEffect") :: RemoteEvent

local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local PlayerService = require(script.Parent:WaitForChild("PlayerService"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local MemeFactory = require(script.Parent:WaitForChild("MemeFactory"))

local TOOL_TAG = "SYM_ItemTool"

------------------------------------------------------------------ estado para el cliente
local function stateFor(player: Player): any
	local data = ProgressionService.GetData(player)
	if not data then return nil end
	local wait = math.max(0, data.LastSpin + ItemCatalog.SpinCooldown - os.time())
	return { owned = data.Items, loadout = data.Loadout, spinIn = wait, coins = data.Coins }
end

------------------------------------------------------------------ efectos sobre los memes
local function hazardModels(): { Model }
	local list = {}
	for _, m in ipairs(workspace:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("SYM_Hazard") then
			table.insert(list, m)
		end
	end
	return list
end

-- Memes delante del jugador dentro del alcance (dot = lo estrecho del cono)
local function targetsInFront(root: BasePart, range: number, minDot: number, single: boolean): { Model }
	local found = {}
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	for _, m in ipairs(hazardModels()) do
		local to = m:GetPivot().Position - root.Position
		local flat = Vector3.new(to.X, 0, to.Z)
		local _, size = m:GetBoundingBox()
		local reach = range + math.max(size.X, size.Z) / 2
		if flat.Magnitude <= reach and (flat.Magnitude < 3 or flat.Unit:Dot(look) >= minDot) then
			table.insert(found, m)
		end
	end
	if single and #found > 1 then
		table.sort(found, function(a, b)
			return (a:GetPivot().Position - root.Position).Magnitude < (b:GetPivot().Position - root.Position).Magnitude
		end)
		return { found[1] }
	end
	return found
end

local function freezeVisual(model: Model, seconds: number)
	local old = model:FindFirstChild("SYM_Frozen")
	if old then old:Destroy() end
	local h = Instance.new("Highlight")
	h.Name = "SYM_Frozen"
	h.FillColor = Color3.fromRGB(150, 220, 255)
	h.FillTransparency = 0.35
	h.OutlineColor = Color3.new(1, 1, 1)
	h.Parent = model
	Debris:AddItem(h, seconds)
end

-- "Phonk hit" (inspirado en Phonk Slap): palmada + 1,2 s de phonk desde un punto al azar de la canción
local PHONK_SONG = "rbxassetid://76554385303148" -- Sunset Cowbell
local SLAP_SOUND = "rbxassetid://9114758204"
local function phonkHit(at: BasePart)
	local slap = Instance.new("Sound")
	slap.SoundId = SLAP_SOUND
	slap.Volume = 1
	slap.RollOffMaxDistance = 120
	slap.Parent = at
	slap:Play()
	Debris:AddItem(slap, 1.5)
	local phonk = Instance.new("Sound")
	phonk.SoundId = PHONK_SONG
	phonk.Volume = 0.8
	phonk.RollOffMaxDistance = 120
	phonk.TimePosition = math.random(10, 120)
	phonk.Parent = at
	phonk:Play()
	Debris:AddItem(phonk, 1.2)
end

local function hit(player: Player, model: Model, item: ItemCatalog.Item, from: Vector3)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then phonkHit(root) end
	local freeze = item.freeze or 0
	if (item.push or 0) > 0 then
		local away = model:GetPivot().Position - from
		local dir = Vector3.new(away.X, 0, away.Z)
		dir = if dir.Magnitude > 0.01 then dir.Unit else Vector3.xAxis
		model:PivotTo(model:GetPivot() + dir * (item.push :: number))
	end
	if freeze > 0 and MemeFactory.Pause(model, freeze) then
		freezeVisual(model, freeze)
	end
	ProgressionService.AwardCoins(player, ItemCatalog.HitReward, "+AURA · ¡Golpe a " .. tostring(model:GetAttribute("SYM_Hazard")) .. "!")
end

local function projectile(from: Vector3, to: Vector3, color: Color3)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(1.2, 1.2, 1.2)
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Position = from
	p.Parent = workspace
	local t = math.clamp((to - from).Magnitude / 120, 0.08, 0.4)
	TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Linear), { Position = to }):Play()
	Debris:AddItem(p, t + 0.05)
	return t
end

------------------------------------------------------------------ herramientas
-- El script de animación de Roblox reproduce el golpe del brazo al recibir un StringValue "toolanim"
local function swing(tool: Tool, anim: string?)
	local v = Instance.new("StringValue")
	v.Name = "toolanim"
	v.Value = anim or "Slash"
	v.Parent = tool
end

local function makeTool(player: Player, item: ItemCatalog.Item): Tool
	local tool = Instance.new("Tool")
	tool.Name = item.name
	tool.ToolTip = item.desc
	tool.CanBeDropped = false
	tool:SetAttribute("SYM_Item", item.id)
	tool:SetAttribute("Uses", item.uses)
	tool:AddTag(TOOL_TAG)
	local model = ItemCatalog.BuildModel(item.id)
	if item.id == "mochila" then
		-- la mochila se lleva en la espalda: lo que se sujeta es solo un asa invisible
		local char = player.Character
		local torso = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"))
		if char and torso and torso:IsA("BasePart") then
			local worn = model
			worn.Name = "SYM_Backpack"
			worn:PivotTo(torso.CFrame * CFrame.new(0, 0.25, 0.95))
			for _, d in ipairs(worn:GetDescendants()) do
				if d:IsA("BasePart") then
					local w = Instance.new("WeldConstraint")
					w.Part0 = torso
					w.Part1 = d
					w.Parent = d
				end
			end
			worn.Parent = char
			tool.Destroying:Connect(function() worn:Destroy() end)
			model = Instance.new("Model")
			local grabber = Instance.new("Part")
			grabber.Name = "Handle"
			grabber.Size = Vector3.new(0.4, 0.4, 0.4)
			grabber.Transparency = 1
			grabber.CanCollide = false
			grabber.Massless = true
			grabber.Parent = model
		end
	end
	for _, p in ipairs(model:GetChildren()) do
		p.Parent = tool
	end
	model:Destroy()
	if item.id == "mochila" or item.id == "zapatillas" or item.id == "escudo" then
		tool.Grip = CFrame.new(0, -0.3, 0)
	end
	local grip = ItemCatalog.Grips[item.id]
	if grip then tool.Grip = grip end

	local lastUse = 0
	local function setUses(n: number)
		tool:SetAttribute("Uses", n)
		tool.Name = item.name .. " (" .. n .. ")"
		if n <= 0 then
			task.delay(0.3, function() tool:Destroy() end)
		end
	end
	setUses(item.uses)

	tool.Activated:Connect(function()
		local now = os.clock()
		if now - lastUse < 0.45 then return end
		lastUse = now
		local uses = tool:GetAttribute("Uses") :: number
		if uses <= 0 or not PlayerService.IsAlive(player) then return end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not root or not hum then return end

		if item.kind == "melee" then
			swing(tool)
			PlaySoundEffect:FireClient(player, "DashWhoosh")
			local targets = targetsInFront(root, item.range or 10, 0.2, false)
			for _, m in ipairs(targets) do hit(player, m, item, root.Position) end
			local slapped = 0
			if item.id == "guante" then
				-- bofetada a otros jugadores delante: salen volando, sin quitarles vida
				for _, other in ipairs(PlayerService.GetAlivePlayers()) do
					local r = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if r then
						local d = r.Position - root.Position
						if d.Magnitude <= (item.range or 10) and d.Magnitude > 0.1 and root.CFrame.LookVector:Dot(d.Unit) > 0.2 then
							local flat = Vector3.new(d.X, 0, d.Z)
							local dir = if flat.Magnitude > 0.01 then flat.Unit else root.CFrame.LookVector
							r.AssemblyLinearVelocity = dir * 70 + Vector3.new(0, 35, 0)
							slapped += 1
						end
					end
				end
				if slapped > 0 and #targets == 0 then phonkHit(root) end
			end
			-- solo gasta uso si da a algo: fallar no castiga
			if #targets > 0 or slapped > 0 then setUses(uses - 1) end
		elseif item.kind == "ranged" then
			swing(tool)
			local targets = targetsInFront(root, item.range or 40, 0.55, true)
			local aim = if targets[1] then targets[1]:GetPivot().Position else root.Position + root.CFrame.LookVector * (item.range or 40)
			local t = projectile(root.Position + Vector3.new(0, 1.5, 0) + root.CFrame.LookVector * 2, aim, item.color)
			PlaySoundEffect:FireClient(player, "DashWhoosh")
			if targets[1] then
				local target = targets[1]
				task.delay(t, function()
					-- al llegar el disparo: el que disparó sigue vivo y la ronda sigue en marcha
					if target.Parent and PlayerService.IsAlive(player) and SYM:GetAttribute("RoundActive") then
						hit(player, target, item, root.Position)
					end
				end)
			end
			setUses(uses - 1)
		else
			if item.id == "mochila" then
				root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, 95, root.AssemblyLinearVelocity.Z) + root.CFrame.LookVector * 30
			elseif item.id == "zapatillas" then
				hum.WalkSpeed = 34
				-- vuelve a la velocidad normal (16): encadenar dos usos ya no deja el turbo para siempre
				task.delay(6, function()
					if hum.Parent and hum.WalkSpeed == 34 then hum.WalkSpeed = 16 end
				end)
			elseif item.id == "escudo" then
				DamageService.SetInvulnerable(player, 4)
				local bubble = Instance.new("Part")
				bubble.Shape = Enum.PartType.Ball
				bubble.Size = Vector3.new(9, 9, 9)
				bubble.Color = item.color
				bubble.Material = Enum.Material.SmoothPlastic
				bubble.Transparency = 0.6
				bubble.CanCollide = false
				bubble.CanQuery = false
				bubble.CanTouch = false
				bubble.Massless = true
				bubble.CFrame = root.CFrame
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = root
				weld.Part1 = bubble
				weld.Parent = bubble
				bubble.Parent = char
				Debris:AddItem(bubble, 4)
			end
			PlaySoundEffect:FireClient(player, "PowerUp")
			setUses(uses - 1)
		end
	end)

	tool.Parent = player:FindFirstChildOfClass("Backpack")
	return tool
end

local function clearTools(player: Player)
	for _, container in ipairs({ player:FindFirstChildOfClass("Backpack"), player.Character }) do
		if container then
			for _, t in ipairs(container:GetChildren()) do
				if t:IsA("Tool") and t:HasTag(TOOL_TAG) then t:Destroy() end
			end
		end
	end
end

-- Herramienta de un objeto que el jugador ya lleva (en la mochila o en la mano)
local function toolFor(player: Player, id: string): Tool?
	for _, container in ipairs({ player:FindFirstChildOfClass("Backpack"), player.Character }) do
		if container then
			for _, t in ipairs(container:GetChildren()) do
				if t:IsA("Tool") and t:HasTag(TOOL_TAG) and t:GetAttribute("SYM_Item") == id then return t end
			end
		end
	end
	return nil
end

local function giveLoadout(player: Player)
	clearTools(player)
	local data = ProgressionService.GetData(player)
	if not data then return end
	local first: Tool? = nil
	for _, id in ipairs(data.Loadout) do
		local item = ItemCatalog.Get(id)
		if item and data.Items[id] then
			local tool = makeTool(player, item)
			-- a la mano va el primer objeto que se sujeta; la mochila va en la espalda
			if id ~= "mochila" then first = first or tool end
		end
	end
	-- el primer objeto va ya en la mano: no hay que buscar la mochila para usarlo
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if first and hum and hum.Health > 0 then hum:EquipTool(first) end
end

-- Al empezar la ronda cada superviviente recibe sus objetos con los usos llenos; al acabar, se quitan
SYM:GetAttributeChangedSignal("RoundActive"):Connect(function()
	if SYM:GetAttribute("RoundActive") then
		for _, p in ipairs(PlayerService.GetAlivePlayers()) do
			giveLoadout(p)
		end
	else
		for _, p in ipairs(Players:GetPlayers()) do
			clearTools(p)
		end
	end
end)

-- Quien reaparece en plena ronda (revivir) recupera sus objetos: antes los perdía con la mochila
local function watchRespawn(player: Player)
	player.CharacterAdded:Connect(function()
		task.wait(0.8)
		if player.Parent and SYM:GetAttribute("RoundActive") and PlayerService.IsAlive(player) then
			giveLoadout(player)
		end
	end)
end
Players.PlayerAdded:Connect(watchRespawn)
for _, p in ipairs(Players:GetPlayers()) do watchRespawn(p) end

------------------------------------------------------------------ tienda, equipamiento y ruleta
-- Saca un premio de una caja; si sale un objeto que ya tienes, se cambia por monedas
local function roll(data: any, case: ItemCatalog.Case): (string, number, string?)
	local total = 0
	for _, p in ipairs(case.prizes) do total += p.weight end
	local r = math.random() * total
	for _, p in ipairs(case.prizes) do
		r -= p.weight
		if r <= 0 then
			if p.item then
				if data.Items[p.item] then
					-- un repetido devuelve al menos la mitad de lo que costó la caja (antes 150 fijos: la épica perdía 650)
					return "duplicate", math.max(ItemCatalog.DuplicateCoins, math.floor((case.price or 0) * 0.5)), p.item
				end
				return "item", 0, p.item
			end
			return "coins", p.coins or 0, nil
		end
	end
	return "coins", 50, nil
end

local function grantRoll(player: Player, data: any, case: ItemCatalog.Case): string
	local kind, coins, id = roll(data, case)
	if kind == "item" and id then
		data.Items[id] = true
		if #data.Loadout < ItemCatalog.MaxLoadout then table.insert(data.Loadout, id) end
	else
		ProgressionService.AwardCoins(player, coins, case.name)
	end
	task.spawn(ProgressionService.SavePlayer, player)
	return kind .. "|" .. tostring(id or "") .. "|" .. coins
end

local lastAction: { [Player]: number } = {}
local lastState: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(p)
	lastAction[p] = nil
	lastState[p] = nil
end)

ItemAction.OnServerInvoke = function(player: Player, action: any, arg: any): (boolean, string, any)
	if type(action) ~= "string" then return false, "Acción no válida", nil end
	local now = os.clock()
	-- "state" lleva su propio límite (0,1 s): abrir la ventana no debe gastar el de comprar/equipar
	if action == "state" then
		if lastState[player] and now - lastState[player] < 0.1 then
			return false, "", nil
		end
		lastState[player] = now
	else
		if lastAction[player] and now - lastAction[player] < 0.3 then
			return false, "Más despacio", stateFor(player)
		end
		lastAction[player] = now
	end
	local data = ProgressionService.GetData(player)
	if not data then return false, "Cargando tus datos…", nil end

	if action == "state" then
		return true, "", stateFor(player)
	end
	-- con los datos sin cargar del DataStore, lo que compre o gane no se guardaría
	if not ProgressionService.IsReady(player) and not game:GetService("RunService"):IsStudio() then
		return false, "Tus datos aún no han cargado", stateFor(player)
	end

	if action == "spin" then
		if os.time() < data.LastSpin + ItemCatalog.SpinCooldown then
			return false, "La ruleta aún no está lista", stateFor(player)
		end
		data.LastSpin = os.time()
		return true, grantRoll(player, data, ItemCatalog.DailyCase), stateFor(player)
	end

	if action == "open" then
		local case = type(arg) == "string" and ItemCatalog.GetCase(arg)
		if not case or case.price <= 0 then return false, "Esa caja no existe", stateFor(player) end
		if data.Coins < case.price then return false, "Te faltan monedas", stateFor(player) end
		ProgressionService.AddCoins(player, -case.price)
		return true, grantRoll(player, data, case), stateFor(player)
	end

	if type(arg) ~= "string" then return false, "Objeto no válido", stateFor(player) end
	local item = ItemCatalog.Get(arg)
	if not item then return false, "Ese objeto no existe", stateFor(player) end

	if action == "buy" then
		if data.Items[item.id] then return false, "Ya lo tienes", stateFor(player) end
		if data.Coins < item.price then return false, "Te faltan monedas", stateFor(player) end
		ProgressionService.AddCoins(player, -item.price)
		data.Items[item.id] = true
		if #data.Loadout < ItemCatalog.MaxLoadout then table.insert(data.Loadout, item.id) end
		PlaySoundEffect:FireClient(player, "PowerUp")
		task.spawn(ProgressionService.SavePlayer, player)
		return true, "¡" .. item.name .. " es tuyo!", stateFor(player)
	elseif action == "equip" then
		if not data.Items[item.id] then return false, "Aún no lo tienes", stateFor(player) end
		if table.find(data.Loadout, item.id) then return true, "", stateFor(player) end
		if #data.Loadout >= ItemCatalog.MaxLoadout then
			return false, "Solo puedes llevar " .. ItemCatalog.MaxLoadout .. " objetos", stateFor(player)
		end
		table.insert(data.Loadout, item.id)
		-- en plena ronda el objeto aparece ya; fuera de ronda se reparte al empezar la siguiente
		if SYM:GetAttribute("RoundActive") and PlayerService.IsAlive(player) and not toolFor(player, item.id) then
			makeTool(player, item)
		end
		return true, "", stateFor(player)
	elseif action == "unequip" then
		local i = table.find(data.Loadout, item.id)
		if i then table.remove(data.Loadout, i) end
		local t = toolFor(player, item.id)
		if t then t:Destroy() end
		return true, "", stateFor(player)
	end
	return false, "Acción no válida", stateFor(player)
end

Players.PlayerRemoving:Connect(function(player)
	lastAction[player] = nil
end)
