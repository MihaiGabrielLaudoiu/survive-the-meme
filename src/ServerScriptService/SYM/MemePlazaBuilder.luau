--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local SYM = ReplicatedStorage:WaitForChild("SYM")
local MemeLibrary = require(SYM:WaitForChild("MemeLibrary"))

local MemePlazaBuilder = {}

local STUDS_ID = "rbxassetid://7447638591"

local RARITY_ORDER = { "Comun", "Poco Comun", "Raro", "Epico", "Legendario", "Mitico" }
local RARITY_META: { [string]: { title: string, color: Color3, wingX: number, dirZ: number } } = {
	["Comun"]      = { title = "COMÚN",      color = Color3.fromRGB(165, 165, 175), wingX = 165, dirZ = -1 },
	["Poco Comun"] = { title = "POCO COMÚN", color = Color3.fromRGB(70, 185, 95),   wingX = 165, dirZ =  1 },
	["Raro"]       = { title = "RARO",       color = Color3.fromRGB(60, 135, 245),  wingX = 255, dirZ = -1 },
	["Epico"]      = { title = "ÉPICO",      color = Color3.fromRGB(165, 85, 245),  wingX = 255, dirZ =  1 },
	["Legendario"] = { title = "LEGENDARIO", color = Color3.fromRGB(245, 185, 45),  wingX = 355, dirZ = -1 },
	["Mitico"]     = { title = "MÍTICO",     color = Color3.fromRGB(235, 70, 145),  wingX = 355, dirZ =  1 },
}

local function applyStuds(part: BasePart)
	local tex = Instance.new("Texture")
	tex.Name = "TopStuds"
	tex.Face = Enum.NormalId.Top
	tex.Texture = STUDS_ID
	tex.StudsPerTileU = 1
	tex.StudsPerTileV = 1
	tex.Color3 = part.Color
	tex.Transparency = 0.35
	tex.Parent = part
end

local function makeBlock(parent: Instance, name: string, size: Vector3, pos: Vector3, color: Color3, studs: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = pos
	p.Anchored = true
	p.Material = Enum.Material.Plastic
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	if studs ~= false then applyStuds(p) end
	return p
end

local function makePlaceholderModel(color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "DisplayModel"
	local box = makeBlock(m, "PlaceholderBox", Vector3.new(4, 5.5, 4), Vector3.new(0, 2.75, 0), color, true)
	box.Transparency = 0.25
	m.PrimaryPart = box
	return m
end

local function prepareDisplayModel(template: Model?): Model
	if not template then
		return makePlaceholderModel(Color3.fromRGB(150, 150, 165))
	end
	local disp = template:Clone()
	disp.Name = "DisplayModel"

	local hasClothing = (disp:FindFirstChildOfClass("Shirt")
		or disp:FindFirstChildOfClass("Pants")
		or disp:FindFirstChildOfClass("ShirtGraphic")
		or disp:FindFirstChildOfClass("BodyColors")) ~= nil

	for _, d in ipairs(disp:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ForceField") or d:IsA("Tool") then
			d:Destroy()
		elseif d:IsA("Humanoid") then
			if hasClothing then
				d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
				d.RequiresNeck = false
				d.BreakJointsOnDeath = false
				d.PlatformStand = true
				pcall(function() (d :: any).EvaluateStateMachine = false end)
			else
				d:Destroy()
			end
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			if d.Material == Enum.Material.Neon then
				d.Material = Enum.Material.SmoothPlastic
			end
		end
	end

	local ext = disp:GetExtentsSize()
	local safeY = math.max(ext.Y, 0.1)
	local safeXZ = math.max(ext.X, ext.Z, 0.1)
	local f = 6.2 / safeY
	if safeXZ * f > 8.0 then
		f = 8.0 / safeXZ
	end
	if f > 0 and math.abs(f - 1) > 0.01 then
		pcall(function() disp:ScaleTo(disp:GetScale() * f) end)
	end

	return disp
end

local function createPedestal(parent: Instance, meme: MemeLibrary.Meme, pos: Vector3, rarityColor: Color3, template: Model?)
	local ped = Instance.new("Model")
	ped.Name = "Pedestal_" .. meme.id

	local base = makeBlock(ped, "Base", Vector3.new(9, 1.4, 9), Vector3.new(pos.X, pos.Y + 0.7, pos.Z), Color3.fromRGB(52, 56, 68))
	makeBlock(ped, "RarityTrim", Vector3.new(9.6, 0.45, 9.6), Vector3.new(pos.X, pos.Y + 1.55, pos.Z), rarityColor)

	local disp = prepareDisplayModel(template)
	local _, boxSz = disp:GetBoundingBox()
	disp:PivotTo(CFrame.new(pos.X, pos.Y + 1.8 + boxSz.Y / 2, pos.Z))
	disp.Parent = ped

	-- Lightweight rarity visual effects (mobile-friendly)
	if meme.rarity == "Raro" or meme.rarity == "Epico" or meme.rarity == "Legendario" or meme.rarity == "Mitico" then
		local light = Instance.new("PointLight")
		light.Color = rarityColor
		light.Range = 14
		light.Brightness = 0.8
		light.Parent = base
	end
	if meme.rarity == "Epico" or meme.rarity == "Legendario" or meme.rarity == "Mitico" then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(rarityColor)
		emitter.Size = NumberSequence.new(0.28, 0)
		emitter.Lifetime = NumberRange.new(1.2, 2.0)
		emitter.Speed = NumberRange.new(1.2, 2.5)
		emitter.Rate = if meme.rarity == "Mitico" then 6 else 3
		emitter.Parent = base
	end

	-- Info Billboard
	local anchor = Instance.new("Part")
	anchor.Name = "LabelAnchor"
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.Anchored = true
	anchor.Position = Vector3.new(pos.X, pos.Y + 2.5 + boxSz.Y + 1.4, pos.Z)
	anchor.Parent = ped

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(210, 74)
	bb.MaxDistance = 70
	bb.AlwaysOnTop = false
	bb.Parent = anchor

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, 0, 0.38, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBlack
	nameLbl.TextScaled = true
	nameLbl.TextColor3 = Color3.new(1, 1, 1)
	nameLbl.TextStrokeTransparency = 0.25
	nameLbl.Text = meme.display
	nameLbl.Parent = bb

	local rareLbl = Instance.new("TextLabel")
	rareLbl.Size = UDim2.new(1, 0, 0.28, 0)
	rareLbl.Position = UDim2.fromScale(0, 0.38)
	rareLbl.BackgroundTransparency = 1
	rareLbl.Font = Enum.Font.GothamBold
	rareLbl.TextScaled = true
	rareLbl.TextColor3 = rarityColor
	rareLbl.TextStrokeTransparency = 0.3
	rareLbl.Text = string.upper(meme.rarity) .. " • " .. meme.behavior
	rareLbl.Parent = bb

	local descLbl = Instance.new("TextLabel")
	descLbl.Size = UDim2.new(1, 0, 0.32, 0)
	descLbl.Position = UDim2.fromScale(0, 0.67)
	descLbl.BackgroundTransparency = 1
	descLbl.Font = Enum.Font.Gotham
	descLbl.TextScaled = true
	descLbl.TextColor3 = Color3.fromRGB(220, 225, 235)
	descLbl.TextStrokeTransparency = 0.35
	descLbl.Text = meme.tip or meme.description or ""
	descLbl.Parent = bb

	ped.PrimaryPart = base
	ped.Parent = parent
end

function MemePlazaBuilder.Build(): number
	local hub = workspace:FindFirstChild("SYM_Map") and workspace.SYM_Map:FindFirstChild("Hub")
	local plaza = hub and hub:FindFirstChild("PlazaExpansion")
	local container = plaza and plaza:FindFirstChild("DynamicExhibits")
	if not container then
		warn("MemePlazaBuilder: PlazaExpansion.DynamicExhibits no encontrado")
		return 0
	end

	container:ClearAllChildren()

	local modelsFolder = ServerStorage:FindFirstChild("SYM") and ServerStorage.SYM:FindFirstChild("MemeModels")
	local byRarity: { [string]: { MemeLibrary.Meme } } = {}
	local seenIds: { [string]: boolean } = {}

	for _, meme in ipairs(MemeLibrary.Memes) do
		if not seenIds[meme.id] then
			seenIds[meme.id] = true
			local r = meme.rarity or "Comun"
			byRarity[r] = byRarity[r] or {}
			table.insert(byRarity[r], meme)
		end
	end

	local floorY = 3.0
	local totalBuilt = 0

	for _, rarity in ipairs(RARITY_ORDER) do
		local list = byRarity[rarity]
		local meta = RARITY_META[rarity]
		if list and #list > 0 and meta then
			local wing = Instance.new("Folder")
			wing.Name = "Wing_" .. rarity:gsub("%s+", "")
			wing.Parent = container

			-- Connecting walkway from CentralAvenue (z=1100) into the wing
			local zSign = meta.dirZ
			local startZ = 1100 + zSign * 14
			local rows = math.ceil(#list / 4)
			local wingDepth = math.max(36, rows * 20 + 24)
			local wingCenterZ = startZ + zSign * (wingDepth / 2)

			makeBlock(wing, "WingFloor", Vector3.new(82, 0.35, wingDepth), Vector3.new(meta.wingX, floorY + 0.05, wingCenterZ), Color3.fromRGB(145, 148, 158))
			makeBlock(wing, "WingTrim", Vector3.new(84, 0.25, wingDepth + 2), Vector3.new(meta.wingX, floorY + 0.01, wingCenterZ), meta.color)

			-- Wing Signpost near CentralAvenue
			local signZ = 1100 + zSign * 18
			local signPart = makeBlock(wing, "WingSign", Vector3.new(28, 5, 1.5), Vector3.new(meta.wingX, floorY + 8, signZ), Color3.fromRGB(30, 35, 48), false)
			makeBlock(wing, "SignPillarL", Vector3.new(2, 8, 2), Vector3.new(meta.wingX - 13, floorY + 4, signZ), meta.color)
			makeBlock(wing, "SignPillarR", Vector3.new(2, 8, 2), Vector3.new(meta.wingX + 13, floorY + 4, signZ), meta.color)
			for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
				local sg = Instance.new("SurfaceGui")
				sg.Face = face
				sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				sg.PixelsPerStud = 26
				sg.Parent = signPart
				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.fromScale(1, 1)
				lbl.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
				lbl.TextColor3 = meta.color
				lbl.Font = Enum.Font.GothamBlack
				lbl.TextScaled = true
				lbl.Text = string.format("%s (%d)", meta.title, #list)
				lbl.Parent = sg
			end

			-- Place pedestals in clean 4-column rows
			for idx, meme in ipairs(list) do
				local col = (idx - 1) % 4
				local row = math.floor((idx - 1) / 4)
				local px = meta.wingX - 27 + col * 18
				local pz = 1100 + zSign * (32 + row * 20)
				local template = modelsFolder and modelsFolder:FindFirstChild(meme.model)
				local modelTemplate = if template and template:IsA("Model") then template else nil
				createPedestal(wing, meme, Vector3.new(px, floorY, pz), meta.color, modelTemplate)
				totalBuilt += 1
			end
		end
	end

	-- Avenue lamps & benches for atmosphere
	for lx = 155, 395, 60 do
		for _, lz in ipairs({ 1086, 1114 }) do
			makeBlock(container, "AvenueLampPost", Vector3.new(1.5, 10, 1.5), Vector3.new(lx, floorY + 5, lz), Color3.fromRGB(55, 60, 72))
			makeBlock(container, "AvenueLampTop", Vector3.new(3, 1.5, 3), Vector3.new(lx, floorY + 10.5, lz), Color3.fromRGB(255, 230, 130))
		end
	end

	return totalBuilt
end

return MemePlazaBuilder
