--!strict
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local SYM = ReplicatedStorage:WaitForChild("SYM")
local Events = SYM:WaitForChild("Events")
local ArenaEventTriggered = Events:WaitForChild("ArenaEventTriggered") :: RemoteEvent
local PlaySoundEffect = Events:WaitForChild("PlaySoundEffect") :: RemoteEvent

local DamageService = require(script.Parent:WaitForChild("DamageService"))
local PlayerService = require(script.Parent:WaitForChild("PlayerService"))

local ArenaEventManager = {}
ArenaEventManager.OnSurpriseInvasion = nil :: (() -> ())?

local activeCleanup: { () -> () } = {}
local eventToken = 0
local savedClockTime: number? = nil

local function captureBaseLighting()
    if savedClockTime == nil then
        savedClockTime = Lighting.ClockTime
    end
end

------------------------------------------------------------------ ayudas para los eventos de cada mapa
local FLOOR_Y = 0

-- Aviso en el suelo (mismo aspecto que los de los memes)
local function warnRing(at: Vector3, radius: number, color: Color3, seconds: number)
    local ring = Instance.new("Part")
    ring.Name = "SYM_Telegraph"
    ring.Shape = Enum.PartType.Cylinder
    ring.Size = Vector3.new(0.4, radius * 2, radius * 2)
    ring.CFrame = CFrame.new(at.X, FLOOR_Y + 0.3, at.Z) * CFrame.Angles(0, 0, math.rad(90))
    -- igual que los avisos de los memes: disco rojo y borde del color del evento
    ring.Material = Enum.Material.SmoothPlastic
    ring.Color = Color3.fromRGB(255, 60, 60)
    ring.Transparency = 0.4
    ring.Anchored = true
    ring.CanCollide = false
    ring.CanQuery = false
    ring.CanTouch = false
    ring:SetAttribute("SYM_Duration", seconds)
    local rim = ring:Clone()
    rim.Name = "Rim"
    rim.Size = Vector3.new(0.3, radius * 2 + 1.6, radius * 2 + 1.6)
    rim.CFrame = ring.CFrame - Vector3.new(0, 0.05, 0)
    rim.Color = color
    rim.Transparency = 0.15
    rim.Parent = ring
    ring.Parent = workspace
    Debris:AddItem(ring, seconds)
end

local function hurtAround(at: Vector3, radius: number, damage: number, label: string)
    -- impactos que caen después de acabar la ronda no hacen nada
    if not SYM:GetAttribute("RoundActive") then return end
    for _, p in ipairs(PlayerService.GetAlivePlayers()) do
        local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
        if hrp then
            local d = Vector3.new(hrp.Position.X - at.X, 0, hrp.Position.Z - at.Z)
            if d.Magnitude <= radius then
                DamageService.ApplyDamage(p, damage, if d.Magnitude > 0.1 then d.Unit else Vector3.xAxis, 60, label)
            end
        end
    end
    local ok, Breakables = pcall(require, script.Parent:WaitForChild("Breakables"))
    if ok then Breakables.Blast(at, radius, 60) end
end

-- Un punto cerca de un jugador vivo al azar (para que los eventos te busquen)
local function nearSomeone(spread: number): Vector3
    local alive = PlayerService.GetAlivePlayers()
    local p = alive[math.random(math.max(1, #alive))]
    local hrp = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
    local base = if hrp then hrp.Position else Vector3.zero
    return Vector3.new(math.clamp(base.X + math.random(-spread, spread), -120, 120), FLOOR_Y, math.clamp(base.Z + math.random(-spread, spread), -120, 120))
end

local function ball(color: Color3, size: number, from: Vector3): Part
    local b = Instance.new("Part")
    b.Shape = Enum.PartType.Ball
    b.Size = Vector3.new(size, size, size)
    b.Color = color
    b.Material = Enum.Material.SmoothPlastic
    b.Anchored = true
    b.CanCollide = false
    b.CanQuery = false
    b.CanTouch = false
    b.Position = from
    b.Parent = workspace
    return b
end

local EVENTS = {
    -- 1. GRAVEDAD REDUCIDA
    {
        Name = "Gravedad Lunar",
        Description = "¡La gravedad se reduce a la mitad! Salta alto para esquivar.",
        Duration = 12,
        Start = function()
            workspace.Gravity = 45
            table.insert(activeCleanup, function() workspace.Gravity = 196.2 end)
        end,
    },
    -- 2. LLUVIA DE MEMES / METEORITOS (con daño real + explosión)
    {
        Name = "Lluvia de Memes",
        Description = "¡Cuidado con el cielo! Mini meteoritos caen por la isla.",
        Duration = 10,
        Start = function()
            local running = true
            table.insert(activeCleanup, function() running = false end)
            task.spawn(function()
                for _ = 1, 10 do
                    if not running then break end
                    task.wait(0.9)
                    if not running then break end
                    local met = Instance.new("Part")
                    met.Name = "SYM_Meteor"
                    met.Shape = Enum.PartType.Ball
                    met.Size = Vector3.new(4, 4, 4)
                    met.Color = Color3.fromRGB(255, 120, 20)
                    met.Material = Enum.Material.SmoothPlastic
                    met.Position = Vector3.new(math.random(-65, 65), 48, math.random(-65, 65))
                    -- aviso en el suelo y un instante antes de soltarlo
                    warnRing(met.Position, 5, Color3.fromRGB(255, 120, 20), 1.6)
                    met.Anchored = true
                    task.delay(0.8, function()
                        if met.Parent then
                            met.Anchored = false
                            met:SetNetworkOwner(nil) -- física del servidor: nadie lo desvía desde su cliente
                        end
                    end)
                    met.CanCollide = true
                    met.Parent = workspace

                    local hitOnce = false
                    met.Touched:Connect(function(hit)
                        if hitOnce then return end
                        local char = hit.Parent
                        local player = char and Players:GetPlayerFromCharacter(char)
                        if player and PlayerService.IsAlive(player) then
                            hitOnce = true
                            local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
                            local dir = if hrp then (hrp.Position - met.Position) else Vector3.new(0, 1, 0)
                            DamageService.ApplyDamage(player, 22, dir, 50, "Meteorito Meme")
                        elseif hit.Anchored and hit.CanCollide then
                            hitOnce = true
                            local exp = Instance.new("Explosion")
                            -- sin esto la explosión rompe las articulaciones y mata al instante (se salta escudos y DamageService)
                            exp.DestroyJointRadiusPercent = 0
                            exp.BlastPressure = 0
                            exp.BlastRadius = 6
                            exp.Position = met.Position
                            exp.Parent = workspace
                        end
                    end)
                    Debris:AddItem(met, 4)
                end
            end)
        end,
    },
    -- 3. TERREMOTO
    {
        Name = "Terremoto Sísmico",
        Description = "¡La isla tiembla violentamente! Pilares emergen del suelo.",
        Duration = 10,
        Start = function()
            for _ = 1, 6 do
                local sp = Instance.new("Part")
                sp.Name = "SYM_QuakePillar"
                sp.Size = Vector3.new(6, 12, 6)
                sp.Material = Enum.Material.Slate
                sp.Color = Color3.fromRGB(100, 80, 60)
                sp.Position = Vector3.new(math.random(-50, 50), 5, math.random(-50, 50))
                sp.Anchored = true
                sp.Parent = workspace
                Debris:AddItem(sp, 9)
            end
        end,
    },
    -- 4. SUELO RESBALADIZO
    {
        Name = "Suelo Resbaladizo",
        Description = "¡La arena se vuelve de hielo resbaloso! Mantén el control.",
        Duration = 12,
        Start = function()
            -- solo a los de la arena; al acabar, nadie se queda a 28 (tampoco si un meme le ralentizó en medio)
            local affected = PlayerService.GetAlivePlayers()
            for _, p in ipairs(affected) do
                local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
                if hum then hum.WalkSpeed = 28 end
            end
            table.insert(activeCleanup, function()
                for _, p in ipairs(affected) do
                    local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
                    if hum then
                        if hum.WalkSpeed == 28 then hum.WalkSpeed = 16 end
                        if hum:GetAttribute("SYM_SpeedBeforeSlow") == 28 then hum:SetAttribute("SYM_SpeedBeforeSlow", 16) end
                    end
                end
            end)
        end,
    },
    -- 5. VELOCIDAD EXTREMA
    {
        Name = "Velocidad Extrema",
        Description = "¡Todos los supervivientes reciben turbo supersónico!",
        Duration = 10,
        Start = function()
            -- solo a los que están en la arena (no a los del hub)
            local boosted = PlayerService.GetAlivePlayers()
            for _, p in ipairs(boosted) do
                local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
                if hum then hum.WalkSpeed = 34 end
            end
            table.insert(activeCleanup, function()
                for _, p in ipairs(boosted) do
                    local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
                    if hum then
                        if hum.WalkSpeed == 34 then hum.WalkSpeed = 16 end
                        -- si estaba ralentizado por un meme, que al soltarle vuelva a 16 y no al turbo
                        if hum:GetAttribute("SYM_SpeedBeforeSlow") == 34 then hum:SetAttribute("SYM_SpeedBeforeSlow", 16) end
                    end
                end
            end)
        end,
    },
    -- 6. INVASIÓN DE MEMES
    {
        Name = "Invasión Sorpresa",
        Description = "¡Meme extra invocado automáticamente por la tormenta!",
        Duration = 8,
        Start = function()
            if ArenaEventManager.OnSurpriseInvasion then
                task.spawn(ArenaEventManager.OnSurpriseInvasion)
            end
        end,
    },
    -- 7. OSCURIDAD DE MEDIANOCHE
    {
        Name = "Noche de Terror",
        Description = "¡Las luces caen! La visibilidad se reduce al mínimo.",
        Duration = 12,
        Start = function()
            captureBaseLighting()
            Lighting.ClockTime = 0
        end,
    },
    -- 8. PLATAFORMAS DESAPARECIDAS
    {
        Name = "Plataformas Inestables",
        Description = "¡Las torres parpadean y pierden colisión temporalmente!",
        Duration = 10,
        Start = function()
            local running = true
            local affected: { { part: BasePart, trans: number, collide: boolean } } = {}
            local arena = workspace:FindFirstChild("SYM_Map") and workspace.SYM_Map:FindFirstChild("Arena")
            if arena then
                for i = 1, 4 do
                    local tower = arena:FindFirstChild("ParkourTower_" .. i)
                    if tower then
                        for _, desc in ipairs(tower:GetDescendants()) do
                            if desc:IsA("BasePart") then
                                table.insert(affected, { part = desc, trans = desc.Transparency, collide = desc.CanCollide })
                            end
                        end
                    end
                end
            end
            table.insert(activeCleanup, function()
                running = false
                for _, item in ipairs(affected) do
                    if item.part and item.part.Parent then
                        item.part.Transparency = item.trans
                        item.part.CanCollide = item.collide
                    end
                end
            end)
            task.spawn(function()
                while running do
                    for _, item in ipairs(affected) do
                        if item.part and item.part.Parent then
                            item.part.Transparency = 0.65
                            item.part.CanCollide = false
                        end
                    end
                    task.wait(1.5)
                    if not running then break end
                    for _, item in ipairs(affected) do
                        if item.part and item.part.Parent then
                            item.part.Transparency = item.trans
                            item.part.CanCollide = item.collide
                        end
                    end
                    task.wait(2.0)
                end
            end)
        end,
    },
    -- 9. DOBLE CAOS
    {
        Name = "Doble Caos",
        Description = "¡Los memes están enfurecidos y sus ataques tienen empuje potenciado!",
        Duration = 12,
        Start = function()
            workspace:SetAttribute("SYM_DoubleKnockback", true)
            table.insert(activeCleanup, function()
                workspace:SetAttribute("SYM_DoubleKnockback", nil)
            end)
        end,
    },
    -- 10. DUELO FINAL
    {
        Name = "Duelo Final",
        Description = "¡Solo quedan 2 jugadores! ¡Lucha épica por la corona!",
        Duration = 60,
        Start = function()
            captureBaseLighting()
            Lighting.ClockTime = 18.5
        end,
    },
    -- 15. DERRUMBE: el mapa se cae a trozos por oleadas (tiembla en rojo, se despedaza y llueven cascotes)
    {
        Name = "¡Derrumbe!",
        Description = "¡El mapa se cae a trozos! Si algo tiembla en rojo, ¡corre!",
        Duration = 10,
        Start = function()
            local running = true
            table.insert(activeCleanup, function() running = false end)
            local CollectionService = game:GetService("CollectionService")
            local okB, Breakables = pcall(require, script.Parent:WaitForChild("Breakables"))
            task.spawn(function()
                while running do
                    local env = workspace:FindFirstChild("SYM_Map") and workspace.SYM_Map:FindFirstChild("ActiveMapEnvironment")
                    local center = nearSomeone(30)
                    -- el grupo de piezas rompibles de esa zona tiembla en rojo 1,2 s antes de caer
                    local shaking: { { part: BasePart, cf: CFrame, color: Color3 } } = {}
                    if env then
                        local params = OverlapParams.new()
                        params.FilterType = Enum.RaycastFilterType.Include
                        params.FilterDescendantsInstances = { env }
                        for _, part in ipairs(workspace:GetPartBoundsInRadius(center, 12, params)) do
                            if part.Anchored and CollectionService:HasTag(part, "SYM_Breakable") and #shaking < 40 then
                                table.insert(shaking, { part = part, cf = part.CFrame, color = part.Color })
                                part.Color = part.Color:Lerp(Color3.fromRGB(255, 60, 60), 0.6)
                            end
                        end
                    end
                    warnRing(center, 12, Color3.fromRGB(150, 110, 80), 1.3)
                    local t0 = os.clock()
                    while os.clock() - t0 < 1.2 and running do
                        for _, s in ipairs(shaking) do
                            if s.part.Parent and s.part.Anchored then
                                s.part.CFrame = s.cf * CFrame.new((math.random() - 0.5) * 0.5, 0, (math.random() - 0.5) * 0.5)
                            end
                        end
                        task.wait(0.06)
                    end
                    for _, s in ipairs(shaking) do
                        if s.part.Parent and s.part.Anchored then s.part.CFrame = s.cf end
                    end
                    if not running then
                        for _, s in ipairs(shaking) do if s.part.Parent then s.part.Color = s.color end end
                        break
                    end
                    if okB then Breakables.Blast(center, 12, 85) end
                    hurtAround(center, 10, 25, "¡Derrumbe!")
                    -- y llueven cascotes alrededor, cada uno con su aviso
                    for _ = 1, 3 do
                        local spot = Vector3.new(math.clamp(center.X + math.random(-18, 18), -120, 120), FLOOR_Y, math.clamp(center.Z + math.random(-18, 18), -120, 120))
                        warnRing(spot, 4, Color3.fromRGB(120, 110, 100), 1)
                        local rock = Instance.new("Part")
                        rock.Size = Vector3.new(3.5, 3.5, 3.5)
                        rock.Color = Color3.fromRGB(130, 120, 110)
                        rock.Material = Enum.Material.SmoothPlastic
                        rock.Anchored = true
                        rock.CanCollide = false
                        rock.CanQuery = false
                        rock.CanTouch = false
                        rock.CFrame = CFrame.new(spot + Vector3.new(0, 45, 0))
                        rock.Parent = workspace
                        TweenService:Create(rock, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(spot + Vector3.new(0, 1.7, 0)) * CFrame.Angles(math.random() * 3, math.random() * 3, 0) }):Play()
                        task.delay(1, function()
                            hurtAround(spot, 4, 15, "¡Cascote!")
                            Debris:AddItem(rock, 1.5)
                        end)
                    end
                    task.wait(1.2)
                end
            end)
        end,
    },
    -- 12. ISLA TROPICAL: caen cocos de las palmeras con su sombra de aviso
    {
        Name = "Lluvia de Cocos",
        Map = "Isla Tropical",
        Description = "¡Las palmeras sueltan cocos! Mira las sombras y apártate.",
        Duration = 9,
        Start = function()
            local running = true
            table.insert(activeCleanup, function() running = false end)
            task.spawn(function()
                while running do
                    local spot = nearSomeone(14)
                    warnRing(spot, 4, Color3.fromRGB(110, 70, 40), 0.9)
                    local coco = ball(Color3.fromRGB(115, 70, 40), 2.4, spot + Vector3.new(0, 40, 0))
                    TweenService:Create(coco, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = spot + Vector3.new(0, 1.2, 0) }):Play()
                    task.delay(0.9, function()
                        hurtAround(spot, 4, 20, "¡Coco!")
                        Debris:AddItem(coco, 1.5)
                    end)
                    task.wait(0.45)
                end
            end)
        end,
    },
    -- 13. CIUDAD: hora punta, cruzan coches por las calles
    {
        Name = "Hora Punta",
        Map = "Ciudad de Memes",
        Description = "¡Atasco de memes! Los coches cruzan por las calles: sal del carril marcado.",
        Duration = 10,
        Start = function()
            local running = true
            table.insert(activeCleanup, function() running = false end)
            local CAR_COLORS = { Color3.fromRGB(230, 60, 50), Color3.fromRGB(60, 120, 230), Color3.fromRGB(250, 200, 40), Color3.fromRGB(60, 180, 90) }
            task.spawn(function()
                while running do
                    local alongX = math.random() < 0.5
                    local lane = (math.random() < 0.5 and -1 or 1) * 6
                    local dir = if alongX then Vector3.xAxis else Vector3.zAxis
                    local side = if alongX then Vector3.new(0, 0, lane) else Vector3.new(lane, 0, 0)
                    if math.random() < 0.5 then dir = -dir end
                    -- el carril queda marcado mientras pasa el coche (de -125 a 125)
                    for k = -5, 5 do warnRing(side + dir * (k * 25), 5, Color3.fromRGB(255, 210, 40), 3) end
                    task.wait(1)
                    if not running then break end
                    local car = Instance.new("Part")
                    car.Name = "SYM_TrafficCar"
                    car.Size = Vector3.new(6, 4, 11)
                    car.Color = CAR_COLORS[math.random(#CAR_COLORS)]
                    car.Material = Enum.Material.Plastic
                    car.Anchored = true
                    car.CanCollide = false
                    car.CanQuery = false
                    car.CanTouch = false
                    car.Parent = workspace
                    local cabin = car:Clone()
                    cabin.Size = Vector3.new(5.4, 2, 6)
                    cabin.Color = Color3.fromRGB(150, 210, 240)
                    cabin.Parent = car
                    local from, to = side - dir * 125, side + dir * 125
                    task.spawn(function()
                        for i = 0, 40 do
                            if not car.Parent then break end
                            local p = from:Lerp(to, i / 40) + Vector3.new(0, 2.6, 0)
                            car.CFrame = CFrame.lookAt(p, p + dir)
                            cabin.CFrame = car.CFrame * CFrame.new(0, 3, -0.5)
                            hurtAround(p, 5, 25, "¡Atropello meme!")
                            task.wait(0.045)
                        end
                        car:Destroy()
                    end)
                    task.wait(0.6)
                end
            end)
        end,
    },
    -- 14. VOLCÁN: erupción con bombas de lava que caen avisadas
    {
        Name = "¡Erupción!",
        Map = "Isla Volcanica",
        Description = "¡El volcán explota! Esquiva las bombas de lava.",
        Duration = 10,
        Start = function()
            local running = true
            table.insert(activeCleanup, function() running = false end)
            local crater = Vector3.new(0, 90, -270)
            task.spawn(function()
                while running do
                    local spot = nearSomeone(20)
                    warnRing(spot, 6, Color3.fromRGB(255, 110, 20), 1.9)
                    local bomb = ball(Color3.fromRGB(255, 110, 20), 3.5, crater)
                    local fire = Instance.new("Fire")
                    fire.Size = 5
                    fire.Parent = bomb
                    task.spawn(function()
                        for i = 1, 24 do
                            local a = i / 24
                            bomb.Position = crater:Lerp(spot, a) + Vector3.new(0, math.sin(a * math.pi) * 60, 0)
                            task.wait(0.05)
                        end
                        hurtAround(spot, 6, 25, "¡Bomba de lava!")
                        bomb.Size = Vector3.new(8, 8, 8)
                        bomb.Transparency = 0.4
                        Debris:AddItem(bomb, 0.4)
                    end)
                    task.wait(0.55)
                end
            end)
        end,
    },
    -- 11. LLUVIA DE MONEDAS
    {
        Name = "Lluvia de Monedas",
        Description = "¡Llueven monedas por toda la arena! Corre a por ellas.",
        Duration = 8,
        Start = function()
            local PowerUpManager = require(script.Parent:WaitForChild("PowerUpManager"))
            local running = true
            table.insert(activeCleanup, function() running = false end)
            task.spawn(function()
                for _ = 1, 16 do
                    if not running then break end
                    PowerUpManager.SpawnCoins(2)
                    task.wait(0.4)
                end
            end)
        end,
    },
}

function ArenaEventManager.TriggerEventByIndex(index: number)
    ArenaEventManager.Reset()
    eventToken += 1
    local myToken = eventToken
    local ev = EVENTS[index] or EVENTS[1]
    ArenaEventTriggered:FireAllClients(ev.Name, ev.Description, ev.Duration)
    PlaySoundEffect:FireAllClients("SummonAnnounce")
    ev.Start()
    task.delay(ev.Duration, function()
        if eventToken == myToken then
            ArenaEventManager.Reset()
        end
    end)
end

-- Nivel de cada desastre: al principio de la ronda salen flojos y al final fuertes (como Natural Disaster Survival)
local TIER: { [string]: number } = {
    ["Gravedad Lunar"] = 1, ["Suelo Resbaladizo"] = 1, ["Velocidad Extrema"] = 1, ["Lluvia de Monedas"] = 1,
    ["Lluvia de Memes"] = 2, ["Noche de Terror"] = 2, ["Plataformas Inestables"] = 2, ["Invasión Sorpresa"] = 2,
    ["Lluvia de Cocos"] = 2, ["Hora Punta"] = 2,
    ["Terremoto Sísmico"] = 3, ["Doble Caos"] = 3, ["¡Erupción!"] = 3, ["¡Derrumbe!"] = 3,
}
local lastEventIndex = 0

-- intensity 0..1 (curva de GameManager): pesos flojo = 1-I, medio = 0,6, fuerte = 1,5·I²; los del mapa cuentan doble
function ArenaEventManager.TriggerRandomEvent(intensity: number?)
    local I = math.clamp(intensity or 0.5, 0, 1)
    local mapName = SYM:GetAttribute("CurrentMapName")
    local weights = { math.max(0.15, 1 - I), 0.6, 1.5 * I * I }
    local candidates, total = {}, 0
    for i, ev in ipairs(EVENTS) do
        local evMap = (ev :: any).Map
        if ev.Name ~= "Duelo Final" and i ~= lastEventIndex and (evMap == nil or evMap == mapName) then
            local w = weights[TIER[ev.Name] or 2] * (if evMap then 2 else 1)
            total += w
            table.insert(candidates, { i = i, w = w })
        end
    end
    if #candidates == 0 then return end
    local r = math.random() * total
    local pick = candidates[#candidates].i
    for _, c in ipairs(candidates) do
        r -= c.w
        if r <= 0 then pick = c.i break end
    end
    lastEventIndex = pick
    ArenaEventManager.TriggerEventByIndex(pick)
end

function ArenaEventManager.TriggerFinalDuel()
    ArenaEventManager.TriggerEventByIndex(10)
end

function ArenaEventManager.Reset()
    eventToken += 1
    for _, cleanup in ipairs(activeCleanup) do
        pcall(cleanup)
    end
    table.clear(activeCleanup)
    workspace.Gravity = 196.2
    workspace:SetAttribute("SYM_DoubleKnockback", nil)
    if savedClockTime ~= nil then
        Lighting.ClockTime = savedClockTime
        savedClockTime = nil
    end
end

return ArenaEventManager
