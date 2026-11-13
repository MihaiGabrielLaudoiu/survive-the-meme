--!strict
-- El decorado se despieza con los golpes: las piezas con la etiqueta SYM_Breakable cercanas al impacto
-- se sueltan y salen volando. El mapa se vuelve a clonar entero en cada ronda (MapManager.LoadMap).
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")

local TAG = "SYM_Breakable"
-- menos escombros y que duren menos: cada uno es física del servidor replicada a todos
local MAX_PER_BLAST = 25
local DEBRIS_SECONDS = 5
local COIN_CHANCE = 0.12 -- algunas piezas rotas sueltan una moneda
local MAX_COINS_PER_BLAST = 3

local Breakables = {}

local params = OverlapParams.new()
params.FilterType = Enum.RaycastFilterType.Include

function Breakables.Blast(center: Vector3, radius: number, power: number?)
	local env = workspace:FindFirstChild("SYM_Map") and workspace.SYM_Map:FindFirstChild("ActiveMapEnvironment")
	if not env then return end
	params.FilterDescendantsInstances = { env }
	local force = power or 60
	local hit = 0
	local coins = 0
	local okPU, PowerUpManager = pcall(require, script.Parent:FindFirstChild("PowerUpManager") :: any)
	for _, part in ipairs(workspace:GetPartBoundsInRadius(center, radius, params)) do
		if part.Anchored and CollectionService:HasTag(part, TAG) then
			hit += 1
			if hit > MAX_PER_BLAST then break end
			CollectionService:RemoveTag(part, TAG)
			part.Anchored = false
			part.CanCollide = true
			local away = part.Position - center
			local dir = if away.Magnitude > 0.01 then away.Unit else Vector3.yAxis
			local mass = math.max(part.AssemblyMass, 0.1)
			part:ApplyImpulse((dir * force + Vector3.new(0, force * 0.8, 0)) * mass)
			part:ApplyAngularImpulse(Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * force * mass)
			Debris:AddItem(part, DEBRIS_SECONDS)
			-- cada pieza puede llevar su propia probabilidad (el banco y su caja fuerte sueltan más)
			local chance = (part:GetAttribute("SYM_CoinChance") :: number?) or COIN_CHANCE
			local cap = if part:GetAttribute("SYM_CoinChance") then MAX_COINS_PER_BLAST * 2 else MAX_COINS_PER_BLAST
			if okPU and coins < cap and math.random() < chance then
				coins += 1
				PowerUpManager.SpawnCoin(Vector3.new(part.Position.X, 0, part.Position.Z))
			end
		end
	end
end

return Breakables
