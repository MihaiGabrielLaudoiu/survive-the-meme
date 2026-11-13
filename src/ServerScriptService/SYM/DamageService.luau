--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SYM = ReplicatedStorage:WaitForChild("SYM")
local Config = require(SYM:WaitForChild("Config"))
local Events = SYM:WaitForChild("Events")

local PlayerDamaged = Events:WaitForChild("PlayerDamaged") :: RemoteEvent
local PlaySoundEffect = Events:WaitForChild("PlaySoundEffect") :: RemoteEvent

local DamageService = {}

type PlayerHealthData = {
    Health: number,
    MaxHealth: number,
    LastDamaged: number,
    InvulnerableUntil: number,
    ShieldActive: boolean,
}

local healthRegistry: { [Player]: PlayerHealthData } = {}

function DamageService.InitPlayer(player: Player)
    healthRegistry[player] = {
        Health = Config.PlayerMaxHealth,
        MaxHealth = Config.PlayerMaxHealth,
        LastDamaged = 0,
        InvulnerableUntil = 0,
        ShieldActive = false,
    }
end

function DamageService.ResetHealth(player: Player)
    local data = healthRegistry[player]
    if data then
        data.Health = data.MaxHealth
        data.InvulnerableUntil = 0
        data.ShieldActive = false
        data.LastDamaged = 0
    else
        DamageService.InitPlayer(player)
    end
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.MaxHealth = Config.PlayerMaxHealth
        hum.Health = Config.PlayerMaxHealth
    end
    PlayerDamaged:FireClient(player, Config.PlayerMaxHealth, Config.PlayerMaxHealth, 0, "Reset")
end

function DamageService.GetHealth(player: Player): number
    local data = healthRegistry[player]
    return data and data.Health or Config.PlayerMaxHealth
end

function DamageService.SetInvulnerable(player: Player, duration: number)
    local data = healthRegistry[player]
    if not data then return end
    local untilTime = os.clock() + math.max(0, duration)
    if untilTime > data.InvulnerableUntil then
        data.InvulnerableUntil = untilTime
    end
end

function DamageService.IsInvulnerable(player: Player): boolean
    local data = healthRegistry[player]
    return data ~= nil and os.clock() < data.InvulnerableUntil
end

function DamageService.SetShield(player: Player, active: boolean)
    local data = healthRegistry[player]
    if data then
        data.ShieldActive = active
    end
end

function DamageService.HasShield(player: Player): boolean
    local data = healthRegistry[player]
    return data and data.ShieldActive or false
end

function DamageService.ApplyDamage(player: Player, amount: number, knockbackDir: Vector3?, knockbackForce: number?, sourceName: string, bypassShield: boolean?): boolean
    -- una dirección nula o NaN (atacante encima del jugador) lanzaría al personaje a ninguna parte
    if knockbackDir and (knockbackDir.X ~= knockbackDir.X or knockbackDir.Y ~= knockbackDir.Y
        or knockbackDir.Z ~= knockbackDir.Z or knockbackDir.Magnitude < 0.01) then
        knockbackDir = Vector3.yAxis
    end
    -- equilibrio: al empezar la ronda los golpes duelen menos y suben con la intensidad (atributo que pone GameManager)
    if amount < 500 then
        -- fuera de ronda nada hace daño: proyectiles, cascaras o rastros que sigan vivos tras el cierre no cuentan
        -- (las caídas/salidas de la arena usan 999 y sí pasan)
        if not game:GetService("ReplicatedStorage").SYM:GetAttribute("RoundActive") then return false end
        local scale = game:GetService("ReplicatedStorage").SYM:GetAttribute("DamageScale")
        if type(scale) == "number" then amount = math.max(1, math.floor(amount * scale + 0.5)) end
    end
    local data = healthRegistry[player]
    if not data then
        DamageService.InitPlayer(player)
        data = healthRegistry[player]
    end
    if not data then return false end
    if data.Health <= 0 then return false end

    local now = os.clock()
    if not bypassShield then
        if now < data.InvulnerableUntil then return false end
        if (now - data.LastDamaged) < Config.DamageCooldown then
            return false
        end
    end
    data.LastDamaged = now

    -- Si tiene escudo, absorbe el golpe (excepto caida al vacio)
    if data.ShieldActive and not bypassShield then
        data.ShieldActive = false
        DamageService.SetInvulnerable(player, 1.0)
        PlaySoundEffect:FireClient(player, "ShieldBreak")
        PlayerDamaged:FireClient(player, data.Health, data.MaxHealth, 0, "¡Escudo bloqueó el daño!")
        return false
    end

    data.Health = math.max(0, data.Health - amount)

    -- Sincronizar Humanoid de Roblox
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
    if hum then
        hum.Health = data.Health
    end

    -- Aplicar Knockback seguro (sin NaN cuando knockbackDir == Vector3.zero)
    if hrp and knockbackDir and knockbackForce and knockbackForce > 0 then
        local mult = workspace:GetAttribute("SYM_DoubleKnockback") and 1.75 or 1.0
        local dir = if knockbackDir.Magnitude > 0.001 then knockbackDir.Unit else Vector3.new(0, 0, 1)
        local impulseVec = dir + Vector3.new(0, 0.45, 0)
        if impulseVec.Magnitude > 0.001 then
            hrp.AssemblyLinearVelocity = impulseVec.Unit * (knockbackForce * mult)
        end
    end

    PlayerDamaged:FireClient(player, data.Health, data.MaxHealth, amount, sourceName)
    PlaySoundEffect:FireClient(player, "PlayerHit")

    return true
end

-- Segundos desde el último golpe recibido (para la regeneración fuera de combate)
function DamageService.SinceDamaged(player: Player): number
    local data = healthRegistry[player]
    return if data then os.clock() - data.LastDamaged else math.huge
end

function DamageService.Heal(player: Player, amount: number)
    local data = healthRegistry[player]
    if not data or data.Health <= 0 then return end
    data.Health = math.min(data.MaxHealth, data.Health + amount)
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.Health = data.Health
    end
    PlayerDamaged:FireClient(player, data.Health, data.MaxHealth, -amount, "Curación")
end

Players.PlayerAdded:Connect(DamageService.InitPlayer)
for _, p in ipairs(Players:GetPlayers()) do
    DamageService.InitPlayer(p)
end

Players.PlayerRemoving:Connect(function(player)
    healthRegistry[player] = nil
end)

return DamageService
