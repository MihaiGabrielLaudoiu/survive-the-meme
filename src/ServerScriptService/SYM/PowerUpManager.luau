--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local SYM = ReplicatedStorage:WaitForChild("SYM")
local Config = require(SYM:WaitForChild("Config"))
local Events = SYM:WaitForChild("Events")

local DamageService = require(script.Parent:WaitForChild("DamageService"))
local PlayerService = require(script.Parent:WaitForChild("PlayerService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))

local PowerUpCollected = Events:WaitForChild("PowerUpCollected") :: RemoteEvent
local PlaySoundEffect = Events:WaitForChild("PlaySoundEffect") :: RemoteEvent

local PowerUpManager = {}

-- Touched lo puede falsear un exploit desde lejos: el servidor comprueba que el personaje esté de verdad al lado
local function isNear(char: Instance?, hitbox: BasePart): boolean
    local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
    return hrp ~= nil and (hrp.Position - hitbox.Position).Magnitude <= 10
end
local activePowerUps: { Model } = {}
local activeCoins: { Model } = {}

-- Los recogibles llevan esta etiqueta: el cliente los hace girar y flotar (JuiceClient)
local PICKUP_TAG = "SYM_Pickup"
local COIN_VALUE = 3
local MAX_COINS = 25
local COIN_LIFETIME = 20

------------------------------------------------------------------ modelos de bloques
local function block(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
    local p = Instance.new("Part")
    p.Name = name
    p.Size = size
    p.CFrame = cf
    p.Color = color
    p.Material = Enum.Material.SmoothPlastic
    p.Anchored = true
    p.CanCollide = false
    p.CanQuery = false
    p.CanTouch = false
    p.CastShadow = false
    if shape then p.Shape = shape end
    p.Parent = model
    return p
end

-- Muelle clásico de Roblox (speed coil / gravity coil)
local function buildCoil(model: Model, at: CFrame, color: Color3)
    block(model, "Grip", Vector3.new(0.8, 1.2, 0.8), at * CFrame.new(0, -1.6, 0), Color3.fromRGB(60, 60, 70))
    for i = 0, 5 do
        local ring = block(model, "Ring", Vector3.new(0.35, 2.2, 2.2), at * CFrame.new(0, -0.8 + i * 0.5, 0) * CFrame.Angles(0, math.rad(i * 30), math.rad(90)), color, Enum.PartType.Cylinder)
        ring.Transparency = if i % 2 == 0 then 0 else 0.15
    end
    block(model, "Cap", Vector3.new(1, 0.4, 1), at * CFrame.new(0, 2.2, 0), Color3.new(1, 1, 1))
end

local function buildMedkit(model: Model, at: CFrame)
    block(model, "Box", Vector3.new(3, 2.2, 1.6), at, Color3.new(1, 1, 1))
    block(model, "CrossV", Vector3.new(0.6, 1.6, 1.7), at, Color3.fromRGB(220, 40, 40))
    block(model, "CrossH", Vector3.new(1.6, 0.6, 1.7), at, Color3.fromRGB(220, 40, 40))
    block(model, "Handle", Vector3.new(1.2, 0.3, 0.4), at * CFrame.new(0, 1.3, 0), Color3.fromRGB(80, 80, 90))
end

local function buildBubble(model: Model, at: CFrame, color: Color3)
    local b = block(model, "Bubble", Vector3.new(3, 3, 3), at, color, Enum.PartType.Ball)
    b.Transparency = 0.35
    block(model, "Shine", Vector3.new(0.7, 0.7, 0.7), at * CFrame.new(-0.7, 0.7, -1), Color3.new(1, 1, 1), Enum.PartType.Ball)
end

local function buildPortal(model: Model, at: CFrame, color: Color3)
    block(model, "Ring", Vector3.new(0.5, 3.4, 3.4), at, color, Enum.PartType.Cylinder)
    local inner = block(model, "Inner", Vector3.new(0.6, 2.4, 2.4), at, Color3.fromRGB(30, 10, 60), Enum.PartType.Cylinder)
    inner.Transparency = 0.2
end

local function buildStar(model: Model, at: CFrame, color: Color3)
    for i = 0, 4 do
        block(model, "Point", Vector3.new(0.9, 1.8, 0.6), at * CFrame.Angles(0, 0, math.rad(i * 72)) * CFrame.new(0, 1, 0), color)
    end
    block(model, "Core", Vector3.new(1.4, 1.4, 0.8), at, color)
end

------------------------------------------------------------------ potenciadores
local function boostWalk(player: Player, speed: number, seconds: number)
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    hum.WalkSpeed = speed
    task.delay(seconds, function()
        if hum.Parent and hum.WalkSpeed == speed then hum.WalkSpeed = 16 end
    end)
end

local POWERUP_TYPES = {
    {
        Name = "Bobina de velocidad",
        Color = Color3.fromRGB(40, 120, 255),
        Build = function(m: Model, at: CFrame) buildCoil(m, at, Color3.fromRGB(40, 120, 255)) end,
        Apply = function(player: Player) boostWalk(player, 30, 10) end,
    },
    {
        Name = "Bobina de gravedad",
        Color = Color3.fromRGB(160, 70, 255),
        Build = function(m: Model, at: CFrame) buildCoil(m, at, Color3.fromRGB(160, 70, 255)) end,
        Apply = function(player: Player)
            local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            if hum then
                hum.JumpHeight = 24
                task.delay(10, function()
                    if hum.Parent and hum.JumpHeight == 24 then hum.JumpHeight = 7.2 end
                end)
            end
        end,
    },
    {
        Name = "Botiquín",
        Color = Color3.fromRGB(230, 60, 60),
        Build = function(m: Model, at: CFrame) buildMedkit(m, at) end,
        Apply = function(player: Player) DamageService.Heal(player, 50) end,
    },
    {
        Name = "Escudo",
        Color = Color3.fromRGB(80, 210, 255),
        Build = function(m: Model, at: CFrame) buildBubble(m, at, Color3.fromRGB(80, 210, 255)) end,
        Apply = function(player: Player) DamageService.SetShield(player, true) end,
    },
    {
        Name = "Portal",
        Color = Color3.fromRGB(180, 60, 255),
        Build = function(m: Model, at: CFrame) buildPortal(m, at, Color3.fromRGB(180, 60, 255)) end,
        Apply = function(player: Player)
            local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
            if hrp then
                local a = math.random() * math.pi * 2
                local d = math.random(20, 50)
                hrp.CFrame = CFrame.new(math.cos(a) * d, Config.ArenaFloorY + 12, math.sin(a) * d)
                DamageService.SetInvulnerable(player, 2.0)
            end
        end,
    },
    {
        Name = "Estrella",
        Color = Color3.fromRGB(255, 215, 40),
        Build = function(m: Model, at: CFrame) buildStar(m, at, Color3.fromRGB(255, 215, 40)) end,
        Apply = function(player: Player) DamageService.SetInvulnerable(player, 6.0) end,
    },
}

-- Recogible genérico: modelo decorativo + esfera invisible que detecta el toque
local function makePickup(name: string, position: Vector3, build: (Model, CFrame) -> (), label: string?, labelColor: Color3?): (Model, Part)
    local model = Instance.new("Model")
    model.Name = name
    local at = CFrame.new(position)
    build(model, at)
    local hitbox = block(model, "Hitbox", Vector3.new(5, 5, 5), at, Color3.new(1, 1, 1), Enum.PartType.Ball)
    hitbox.Transparency = 1
    hitbox.CanTouch = true
    model.PrimaryPart = hitbox
    model:SetAttribute("BaseY", position.Y)
    if label then
        local bb = Instance.new("BillboardGui")
        bb.Size = UDim2.fromOffset(150, 30)
        bb.StudsOffset = Vector3.new(0, 3.2, 0)
        bb.MaxDistance = 90
        bb.Parent = hitbox
        local t = Instance.new("TextLabel")
        t.Size = UDim2.fromScale(1, 1)
        t.BackgroundTransparency = 1
        t.Text = label
        t.TextColor3 = labelColor or Color3.new(1, 1, 1)
        t.TextStrokeTransparency = 0
        t.TextStrokeColor3 = Color3.fromRGB(30, 20, 10)
        t.TextScaled = true
        t.Font = Enum.Font.FredokaOne
        t.Parent = bb
    end
    CollectionService:AddTag(model, PICKUP_TAG)
    model.Parent = workspace
    return model, hitbox
end

local function prune(list: { Model })
    for i = #list, 1, -1 do
        if not list[i] or not list[i].Parent then table.remove(list, i) end
    end
end

function PowerUpManager.SpawnPowerUp(position: Vector3)
    prune(activePowerUps)
    if #activePowerUps >= 8 then
        local oldest = table.remove(activePowerUps, 1)
        if oldest and oldest.Parent then oldest:Destroy() end
    end

    local pDef = POWERUP_TYPES[math.random(1, #POWERUP_TYPES)]
    local model, hitbox = makePickup("SYM_PowerUp", position + Vector3.new(0, 3, 0), pDef.Build, pDef.Name, pDef.Color)
    table.insert(activePowerUps, model)

    local collected = false
    local touchConn: RBXScriptConnection
    touchConn = hitbox.Touched:Connect(function(hit)
        if collected then return end
        local char = hit.Parent
        local player = char and Players:GetPlayerFromCharacter(char)
        if player and PlayerService.IsAlive(player) and isNear(char, hitbox) then
            collected = true
            touchConn:Disconnect()
            task.spawn(pDef.Apply, player)
            ProgressionService.IncrementMission(player, "collect_powerups", 1)
            PowerUpCollected:FireClient(player, pDef.Name, 8)
            PlaySoundEffect:FireClient(player, "PowerUp")
            model:Destroy()
        end
    end)
end

------------------------------------------------------------------ monedas sueltas por la arena
local function buildCoin(model: Model, at: CFrame)
    -- canto hacia los lados para que se vea la cara al girar
    block(model, "Rim", Vector3.new(0.5, 3, 3), at, Color3.fromRGB(230, 170, 30), Enum.PartType.Cylinder)
    block(model, "Face", Vector3.new(0.6, 2.2, 2.2), at, Color3.fromRGB(255, 215, 60), Enum.PartType.Cylinder)
    block(model, "Mark", Vector3.new(0.7, 1.2, 0.4), at, Color3.fromRGB(230, 170, 30))
end

function PowerUpManager.SpawnCoin(position: Vector3)
    prune(activeCoins)
    if #activeCoins >= MAX_COINS then return end
    local model, hitbox = makePickup("SYM_Coin", position, buildCoin)
    model:SetAttribute("Coin", true)
    table.insert(activeCoins, model)
    local taken = false
    hitbox.Touched:Connect(function(hit)
        if taken then return end
        local player = Players:GetPlayerFromCharacter(hit.Parent)
        if player and PlayerService.IsAlive(player) and isNear(hit.Parent, hitbox) then
            taken = true
            ProgressionService.AwardCoins(player, COIN_VALUE, "Moneda")
            model:Destroy()
        end
    end)
    task.delay(COIN_LIFETIME, function()
        if model.Parent then model:Destroy() end
    end)
end

-- Monedas repartidas al azar por la zona jugable
function PowerUpManager.SpawnCoins(count: number, height: number?)
    for _ = 1, count do
        local a = math.random() * math.pi * 2
        local d = math.random(10, Config.ArenaRadius - 10)
        PowerUpManager.SpawnCoin(Vector3.new(math.cos(a) * d, Config.ArenaFloorY + (height or 3), math.sin(a) * d))
    end
end

function PowerUpManager.ClearAll()
    for _, list in ipairs({ activePowerUps, activeCoins }) do
        for _, m in ipairs(list) do
            if m and m.Parent then m:Destroy() end
        end
        table.clear(list)
    end
end

return PowerUpManager
