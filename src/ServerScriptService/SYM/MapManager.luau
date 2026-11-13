--!strict
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local SYM = ReplicatedStorage:WaitForChild("SYM")
local MapCatalog = require(SYM:WaitForChild("MapCatalog"))

local MapManager = {}
-- Solo rotan los mapas ya rehechos con el estilo de ART.md; el resto vuelve al añadir su id aquí
local READY_MAPS = { tropical = true, memecity = true, volcanic = true }
MapManager.AvailableMaps = {}
for _, info in ipairs(MapCatalog.Maps) do
	if READY_MAPS[info.id] then
		table.insert(MapManager.AvailableMaps, info.name)
	end
end
MapManager.CurrentMapName = "Isla Tropical"

local activeEnvironment: Instance? = nil

function MapManager.GetRandomMap(): string
	return MapManager.AvailableMaps[math.random(1, #MapManager.AvailableMaps)]
end

-- Luz por mapa (ART.md). Con un Atmosphere en Lighting, FogEnd/FogColor no hacen nada: la niebla va en el Atmosphere
type LightPreset = {
	clock: number, brightness: number, ambient: Color3, outdoor: Color3,
	density: number, haze: number, atmoColor: Color3, decay: Color3,
	saturation: number, contrast: number, tint: Color3, bloom: number,
}

local NOON: LightPreset = {
	clock = 13.5, brightness = 3, ambient = Color3.fromRGB(110, 110, 120), outdoor = Color3.fromRGB(150, 150, 160),
	density = 0.25, haze = 0, atmoColor = Color3.fromRGB(200, 225, 255), decay = Color3.fromRGB(110, 150, 210),
	saturation = 0.15, contrast = 0.08, tint = Color3.new(1, 1, 1), bloom = 0.4,
}

local LIGHT_PRESETS: { [string]: LightPreset } = {
	lobby = NOON,
	tropical = NOON,
	volcanic = {
		clock = 16.8, brightness = 2.4, ambient = Color3.fromRGB(120, 60, 40), outdoor = Color3.fromRGB(170, 90, 60),
		density = 0.22, haze = 0, atmoColor = Color3.fromRGB(255, 180, 140), decay = Color3.fromRGB(120, 50, 30),
		saturation = 0.2, contrast = 0.1, tint = Color3.fromRGB(255, 240, 228), bloom = 0.5,
	},
	memecity = {
		clock = 16.5, brightness = 2.8, ambient = Color3.fromRGB(100, 100, 130), outdoor = Color3.fromRGB(140, 140, 170),
		density = 0.25, haze = 0, atmoColor = Color3.fromRGB(210, 215, 255), decay = Color3.fromRGB(90, 110, 180),
		saturation = 0.18, contrast = 0.1, tint = Color3.new(1, 1, 1), bloom = 0.45,
	},
	space = {
		clock = 0, brightness = 1.5, ambient = Color3.fromRGB(90, 80, 140), outdoor = Color3.fromRGB(120, 110, 170),
		density = 0.2, haze = 0, atmoColor = Color3.fromRGB(120, 100, 200), decay = Color3.fromRGB(40, 20, 90),
		saturation = 0.25, contrast = 0.15, tint = Color3.fromRGB(235, 225, 255), bloom = 0.8,
	},
	candy = {
		clock = 13.5, brightness = 3, ambient = Color3.fromRGB(130, 110, 125), outdoor = Color3.fromRGB(170, 150, 165),
		density = 0.25, haze = 0, atmoColor = Color3.fromRGB(255, 215, 240), decay = Color3.fromRGB(200, 130, 190),
		saturation = 0.25, contrast = 0.08, tint = Color3.fromRGB(255, 242, 250), bloom = 0.5,
	},
}

-- mapName = nombre del catálogo o "lobby"
function MapManager.ApplyLighting(mapName: string)
	local preset = LIGHT_PRESETS.lobby
	if mapName ~= "lobby" then
		local cfg = MapCatalog.GetByName(mapName) or MapCatalog.Maps[1]
		preset = LIGHT_PRESETS[cfg.id] or NOON
	end
	Lighting.ClockTime = preset.clock
	Lighting.Brightness = preset.brightness
	Lighting.Ambient = preset.ambient
	Lighting.OutdoorAmbient = preset.outdoor
	Lighting.GlobalShadows = true
	Lighting.FogEnd = 100000
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		atmo.Density = preset.density
		atmo.Haze = preset.haze
		atmo.Color = preset.atmoColor
		atmo.Decay = preset.decay
		atmo.Offset = 0.1
		atmo.Glare = 0
	end
	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if cc then
		cc.Saturation = preset.saturation
		cc.Contrast = preset.contrast
		cc.Brightness = 0
		cc.TintColor = preset.tint
	end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Intensity = preset.bloom
		bloom.Threshold = 1.2
		bloom.Size = 24
	end
end

-- Aspecto de las piezas comunes de la arena según el mapa (la lógica está en ArenaInteractables)
type ArenaTheme = { trunk: Color3, top: Color3, rail: Color3, pad: Color3, strip: Color3, arm: Color3, border: Color3 }
local ARENA_THEMES: { [string]: ArenaTheme } = {
	tropical = { trunk = Color3.fromRGB(130, 85, 50), top = Color3.fromRGB(85, 205, 70), rail = Color3.fromRGB(165, 110, 65),
		pad = Color3.fromRGB(255, 120, 60), strip = Color3.fromRGB(240, 205, 110), arm = Color3.fromRGB(120, 80, 45), border = Color3.fromRGB(240, 205, 110) },
	memecity = { trunk = Color3.fromRGB(175, 80, 60), top = Color3.fromRGB(90, 90, 100), rail = Color3.fromRGB(230, 230, 235),
		pad = Color3.fromRGB(255, 210, 40), strip = Color3.fromRGB(60, 65, 75), arm = Color3.fromRGB(255, 200, 40), border = Color3.fromRGB(190, 190, 195) },
	volcanic = { trunk = Color3.fromRGB(65, 58, 62), top = Color3.fromRGB(95, 85, 88), rail = Color3.fromRGB(255, 120, 30),
		pad = Color3.fromRGB(255, 110, 20), strip = Color3.fromRGB(45, 40, 45), arm = Color3.fromRGB(85, 75, 80), border = Color3.fromRGB(255, 110, 20) },
}
local STUDS = "rbxassetid://7447638591"

local function paint(p: Instance?, color: Color3, studs: boolean?)
	if not p or not p:IsA("BasePart") then return end
	p.Color = color
	p.Material = Enum.Material.Plastic
	p.Transparency = 0
	local tex = p:FindFirstChild("SYM_Studs") :: Texture?
	if studs then
		if not tex then
			tex = Instance.new("Texture")
			tex.Name = "SYM_Studs"
			tex.Face = Enum.NormalId.Top
			tex.Texture = STUDS
			tex.StudsPerTileU = 1
			tex.StudsPerTileV = 1
			tex.Parent = p
		end
		(tex :: Texture).Color3 = color
	elseif tex then
		tex:Destroy()
	end
end

local function themeArenaVisuals(mapFolder: Instance, accent: Color3, mapId: string?)
	local arena = mapFolder:FindFirstChild("Arena")
	if not arena then return end
	local theme = ARENA_THEMES[mapId or ""] or ARENA_THEMES.tropical

	local floor = arena:FindFirstChild("ArenaFloor")
	if floor and floor:IsA("BasePart") then
		floor.Transparency = 1
		floor.CanCollide = true
	end

	for _, name in ipairs({"BorderN", "BorderS", "BorderE", "BorderW"}) do
		paint(arena:FindFirstChild(name), theme.border, true)
	end

	for i = 1, 4 do
		paint(arena:FindFirstChild("SpeedStrip_" .. i), theme.strip, true)
		local tower = arena:FindFirstChild("ParkourTower_" .. i)
		if tower then
			for _, part in ipairs(tower:GetChildren()) do
				if part:IsA("BasePart") then
					if part.Name == "HighHaven" then
						paint(part, theme.top, true)
					elseif part.Name:match("^TR%d$") then
						paint(part, theme.rail, false)
					elseif part.Size.Y > 15 then
						paint(part, theme.trunk, false)
					else
						paint(part, theme.pad, true) -- plataforma que lanza a la torre
					end
				end
			end
		end
	end
	paint(arena:FindFirstChild("SweeperArm"), theme.arm, true)
	paint(arena:FindFirstChild("SweeperBase"), theme.trunk, true)
	local arrows = arena:FindFirstChild("SYM_StripArrows")
	if arrows then
		for _, a in ipairs(arrows:GetDescendants()) do
			if a:IsA("BasePart") then a.Color = Color3.new(1, 1, 1) end
		end
	end
end

function MapManager.LoadMap(mapName: string)
	local cfg = MapCatalog.GetByName(mapName) or MapCatalog.Maps[1]
	MapManager.CurrentMapName = cfg.name
	SYM:SetAttribute("CurrentMapName", cfg.name)

	local mapFolder = workspace:WaitForChild("SYM_Map")
	local storageMaps = ServerStorage:WaitForChild("SYM"):WaitForChild("Maps")

	local prev = mapFolder:FindFirstChild("ActiveMapEnvironment")
	if prev then prev:Destroy() end
	if activeEnvironment and activeEnvironment.Parent then
		activeEnvironment:Destroy()
	end

	local srcModel = storageMaps:FindFirstChild(cfg.modelName)
	if srcModel then
		local clone = srcModel:Clone()
		clone.Name = "ActiveMapEnvironment"
		clone.Parent = mapFolder
		activeEnvironment = clone
	end

	themeArenaVisuals(mapFolder, cfg.accentColor, cfg.id)
	print("[MapManager] Loaded map: " .. cfg.name)
end

return MapManager
