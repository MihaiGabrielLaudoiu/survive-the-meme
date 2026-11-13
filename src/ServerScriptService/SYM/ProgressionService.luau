--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SYM = ReplicatedStorage:WaitForChild("SYM")
local Events = SYM:WaitForChild("Events")

local ShopBuyItem = Events:WaitForChild("ShopBuyItem") :: RemoteEvent
local ShopEquipItem = Events:WaitForChild("ShopEquipItem") :: RemoteEvent
local ShopDataUpdated = Events:WaitForChild("ShopDataUpdated") :: RemoteEvent
local MissionProgressUpdated = Events:WaitForChild("MissionProgressUpdated") :: RemoteEvent
local MissionCompleted = Events:WaitForChild("MissionCompleted") :: RemoteEvent
local PlaySoundEffect = Events:WaitForChild("PlaySoundEffect") :: RemoteEvent

local CoinsAwarded = Events:WaitForChild("CoinsAwarded") :: RemoteEvent
local Monetization = require(SYM:WaitForChild("Monetization"))

local DATA_KEY = "SYM_Progression_v3"
local PROFILE_VERSION = 4
local SESSION_LOCK_TIMEOUT = 180 -- un bloqueo sin renovar durante 3 min se considera de un servidor caído
local JOB_ID = if game.JobId ~= "" then game.JobId else "studio"
local store: any = nil
pcall(function()
    store = DataStoreService:GetDataStore(DATA_KEY)
end)

-- Bloqueo de sesión: el perfil guarda _lock = {jobId, t}. Otro servidor no lo carga ni lo pisa mientras esté vivo.
-- Las pruebas de Studio ni toman ni respetan el bloqueo (si no, una sesión de Studio con tu cuenta te dejaba
-- fuera del juego real: el servidor esperaba 15 s y te expulsaba).
local IS_STUDIO = RunService:IsStudio()
local function lockIsLive(lock: any): boolean
    return not IS_STUDIO and type(lock) == "table" and lock.jobId ~= JOB_ID and lock.jobId ~= "studio"
        and type(lock.t) == "number" and os.time() - lock.t < SESSION_LOCK_TIMEOUT
end

-- Reintenta una operación de DataStore. En Studio sin acceso a APIs avisa una sola vez y sigue en memoria.
local studioWarned = false
local function dsRetry(callback: () -> ()): boolean
    for attempt = 1, 3 do
        local ok, err = pcall(callback)
        if ok then return true end
        if string.find(tostring(err), "Studio access to APIs is not allowed", 1, true) then
            if not studioWarned then
                studioWarned = true
                warn("SYM: DataStore sin acceso en Studio (" .. DATA_KEY .. "); progreso solo en memoria.")
            end
            return false
        end
        warn("SYM: fallo de DataStore " .. DATA_KEY .. " (intento " .. attempt .. "): " .. tostring(err))
        if attempt < 3 then task.wait(attempt) end
    end
    return false
end

-- Solo se guarda a quien se le cargaron bien los datos: nunca pisar un guardado real con valores por defecto
local loadedOk: { [Player]: boolean } = {}
local lockLost: { [Player]: boolean } = {} -- otro servidor tomó el perfil: no volver a escribir
local lastRequest: { [Player]: number } = {}
local function rateLimited(player: Player): boolean
    local now = os.clock()
    if lastRequest[player] and now - lastRequest[player] < 0.3 then return true end
    lastRequest[player] = now
    return false
end

local ProgressionService = {}

export type PlayerData = {
    Coins: number,
    Wins: number,
    Survives: number,
    GamesPlayed: number,
    MemesSummoned: number,
    PowerUpsCollected: number,
    WinStreak: number,
    BestStreak: number,
    RedeemedCodes: { [string]: boolean },
    Items: { [string]: boolean },
    Loadout: { string },
    LastSpin: number,
    Inventory: { [string]: boolean },
    EquippedTitle: string,
    EquippedTrail: string,
    EquippedAura: string,
    Missions: { [string]: { progress: number, target: number, completed: boolean, reward: number, desc: string } },
    Tickets: number,
    FirstJoin: number,
    InvitedBy: number?,
    Receipts: { [string]: boolean },
    SeenMemes: { [string]: boolean },
}

local playerCache: { [Player]: PlayerData } = {}

ProgressionService.ShopCatalog = {
    { Id = "aura_gold", Name = "Aura Dorada", Category = "Aura", Price = 150, Icon = "✨" },
    { Id = "aura_fire", Name = "Fuego Tóxico", Category = "Aura", Price = 200, Icon = "🔥" },
    { Id = "aura_rainbow", Name = "Arcoíris Estelar", Category = "Aura", Price = 300, Icon = "🌈" },
    { Id = "trail_fire", Name = "Estela de Fuego", Category = "Trail", Price = 120, Icon = "⚡" },
    { Id = "trail_rainbow", Name = "Estela Arcoíris", Category = "Trail", Price = 180, Icon = "🌟" },
    { Id = "trail_doge", Name = "Estela Dogecoin", Category = "Trail", Price = 250, Icon = "🪙" },
    { Id = "title_meme", Name = "Maestro del Meme", Category = "Title", Price = 100, Icon = "👑" },
    { Id = "title_siuu", Name = "Rey del SIUU", Category = "Title", Price = 150, Icon = "⚡" },
    { Id = "title_goat", Name = "The GOAT", Category = "Title", Price = 200, Icon = "🐐" },
    { Id = "title_shrek", Name = "Caballero del Pantano", Category = "Title", Price = 250, Icon = "🧅" },
}

local DEFAULT_MISSIONS = {
    survive_rounds = { progress = 0, target = 3, completed = false, reward = 60, desc = "Sobrevive a 3 rondas" },
    summon_memes = { progress = 0, target = 5, completed = false, reward = 50, desc = "Invoca 5 memes" },
    collect_powerups = { progress = 0, target = 3, completed = false, reward = 40, desc = "Recoge 3 power-ups" },
    win_game = { progress = 0, target = 1, completed = false, reward = 120, desc = "Gana 1 partida como superviviente" },
}

local function getDefaultData(): PlayerData
    local missionsCopy = {}
    for k, v in pairs(DEFAULT_MISSIONS) do
        missionsCopy[k] = { progress = 0, target = v.target, completed = false, reward = v.reward, desc = v.desc }
    end
    return {
        Coins = 100,
        Wins = 0,
        Survives = 0,
        GamesPlayed = 0,
        MemesSummoned = 0,
        PowerUpsCollected = 0,
        WinStreak = 0,
        BestStreak = 0,
        RedeemedCodes = {},
        Items = { bate = true },
        Loadout = { "bate" },
        LastSpin = 0,
        Inventory = {},
        EquippedTitle = "",
        EquippedTrail = "",
        EquippedAura = "",
        Missions = missionsCopy,
        Tickets = 0,
        FirstJoin = os.time(),
        Receipts = {},
        SeenMemes = {},
    }
end

-- Toma el bloqueo y devuelve lo guardado: (llamada ok, perfil, bloqueado por otro servidor)
local function acquireProfile(userId: number, force: boolean?): (boolean, any, boolean)
    local saved: any = nil
    local blocked = false
    local ok = dsRetry(function()
        blocked = false
        saved = nil
        store:UpdateAsync("P_" .. userId, function(old: any)
            if not force and type(old) == "table" and lockIsLive(old._lock) then
                blocked = true
                return nil
            end
            local new: any = if type(old) == "table" then table.clone(old) else {}
            if not IS_STUDIO then new._lock = { jobId = JOB_ID, t = os.time() } end
            saved = new
            return new
        end)
    end)
    return ok, saved, blocked
end

-- Una sola carga por jugador: una segunda pisaría la caché con datos viejos (y monedas ya ganadas o compradas)
local loading: { [Player]: boolean } = {}

function ProgressionService.InitPlayer(player: Player)
    if playerCache[player] or loading[player] then return end
    loading[player] = true
    local data = getDefaultData()
    local loaded = false
    if store then
        local saved: any = nil
        local stillBlocked = false
        for _ = 1, 5 do
            local ok, profile, blocked = acquireProfile(player.UserId)
            if not ok then break end
            if not blocked then
                loaded = true
                saved = profile
                stillBlocked = false
                break
            end
            stillBlocked = true
            task.wait(3) -- otro servidor tiene la sesión: esperar a que guarde y suelte
            if not player:IsDescendantOf(Players) then break end
        end
        if stillBlocked and not loaded and player:IsDescendantOf(Players) then
            -- otro servidor no suelta la sesión (cerrado a malas): se toma igualmente antes que dejar fuera al jugador
            warn("SYM: sesión de " .. player.Name .. " bloqueada por otro servidor; se toma el perfil.")
            local ok, profile = acquireProfile(player.UserId, true)
            if ok then
                loaded = true
                saved = profile
            end
        end
        if type(saved) == "table" and type(saved.v) == "number" and saved.v > PROFILE_VERSION then
            loaded = false -- perfil de una versión más nueva: no tocarlo
            saved = nil
        end
        do
            if saved and type(saved) == "table" then
                data.Coins = saved.Coins or data.Coins
                data.Wins = saved.Wins or 0
                data.Survives = saved.Survives or 0
                data.GamesPlayed = saved.GamesPlayed or 0
                data.MemesSummoned = saved.MemesSummoned or 0
                data.PowerUpsCollected = saved.PowerUpsCollected or 0
                data.WinStreak = saved.WinStreak or 0
                data.BestStreak = saved.BestStreak or 0
                data.RedeemedCodes = saved.RedeemedCodes or {}
                data.Items = saved.Items or data.Items
                data.Loadout = saved.Loadout or data.Loadout
                data.LastSpin = saved.LastSpin or 0
                data.Inventory = saved.Inventory or {}
                data.EquippedTitle = saved.EquippedTitle or ""
                data.EquippedTrail = saved.EquippedTrail or ""
                data.EquippedAura = saved.EquippedAura or ""
                data.Tickets = saved.Tickets or 0
                data.FirstJoin = saved.FirstJoin or data.FirstJoin
                data.InvitedBy = saved.InvitedBy
                data.Receipts = saved.Receipts or {}
                data.SeenMemes = saved.SeenMemes or {}
                if saved.Missions then
                    for mk, mv in pairs(saved.Missions) do
                        if data.Missions[mk] then
                            data.Missions[mk].progress = mv.progress or 0
                            data.Missions[mk].completed = mv.completed or false
                        end
                    end
                end
            end
        end
    end
    loading[player] = nil
    if not player:IsDescendantOf(Players) then return end
    -- si el DataStore falla de verdad (no en Studio), jugar sin guardar haría perder todo lo ganado al salir
    if store and not loaded and not RunService:IsStudio() then
        player:Kick("No pudimos cargar tus datos. Vuelve a entrar en un momento.")
        return
    end
    playerCache[player] = data
    loadedOk[player] = loaded

    player:SetAttribute("SYM_Streak", data.WinStreak)

    local ls = player:FindFirstChild("leaderstats")
    if ls then
        local c = ls:FindFirstChild("Coins") :: IntValue?
        local w = ls:FindFirstChild("Wins") :: IntValue?
        local s = ls:FindFirstChild("Survives") :: IntValue?
        if c then c.Value = data.Coins end
        if w then w.Value = data.Wins end
        if s then s.Value = data.Survives end
    end

    if RunService:IsServer() and RunService:IsRunning() then
        ShopDataUpdated:FireClient(player, data)
    end
    ProgressionService.ApplyCosmetics(player)
end

-- Devuelve true solo si el guardado llegó al DataStore (lo necesita ProcessReceipt)
-- release=true al salir: guarda y suelta el bloqueo de sesión en la misma operación
function ProgressionService.SavePlayer(player: Player, release: boolean?): boolean
    local data = playerCache[player]
    if not data or not store or not loadedOk[player] or lockLost[player] then return false end
    local ls = player:FindFirstChild("leaderstats")
    if ls then
        local c = ls:FindFirstChild("Coins") :: IntValue?
        local w = ls:FindFirstChild("Wins") :: IntValue?
        local s = ls:FindFirstChild("Survives") :: IntValue?
        if c then data.Coins = c.Value end
        if w then data.Wins = w.Value end
        if s then data.Survives = s.Value end
    end
    local lost = false
    local ok = dsRetry(function()
        lost = false
        store:UpdateAsync("P_" .. player.UserId, function(old: any)
            if type(old) == "table" and lockIsLive(old._lock) then
                lost = true -- otro servidor tomó el perfil: no pisarlo
                return nil
            end
            local out: any = table.clone(data)
            out.v = PROFILE_VERSION
            if IS_STUDIO then
                out._lock = if type(old) == "table" then old._lock else nil -- Studio no toca el bloqueo de un servidor real
            else
                out._lock = if release then nil else { jobId = JOB_ID, t = os.time() }
            end
            return out
        end)
    end)
    if lost then
        lockLost[player] = true
        warn("SYM: perdido el bloqueo de sesión de " .. player.Name .. "; no se guarda más en este servidor.")
        return false
    end
    return ok
end

-- Recibos de compra dentro del perfil (respaldo del DataStore de recibos)
function ProgressionService.HasReceipt(player: Player, purchaseId: number | string): boolean
    local data = playerCache[player]
    return data ~= nil and data.Receipts[tostring(purchaseId)] == true
end

function ProgressionService.MarkReceipt(player: Player, purchaseId: number | string)
    local data = playerCache[player]
    if data then data.Receipts[tostring(purchaseId)] = true end
end

function ProgressionService.GetData(player: Player): PlayerData?
    return playerCache[player]
end

-- Datos cargados del DataStore: solo entonces se puede entregar algo comprado y que se guarde
function ProgressionService.IsReady(player: Player): boolean
    return playerCache[player] ~= nil and loadedOk[player] == true
end

function ProgressionService.CoinMultiplier(player: Player): number
    local mult = 1
    for key, m in pairs(Monetization.CoinMultipliers) do
        if player:GetAttribute("SYM_Pass_" .. key) then mult *= m end
    end
    return mult
end

-- Recompensa de juego: aplica los pases y avisa al cliente para el "+X" en pantalla
function ProgressionService.AwardCoins(player: Player, amount: number, reason: string)
    local total = math.floor(amount * ProgressionService.CoinMultiplier(player) + 0.5)
    ProgressionService.AddCoins(player, total)
    if RunService:IsServer() and RunService:IsRunning() then
        CoinsAwarded:FireClient(player, total, reason)
    end
end

-- Racha de rondas sobrevividas seguidas; devuelve la racha actual
function ProgressionService.RecordRound(player: Player, survived: boolean): number
    local data = playerCache[player]
    if not data then return 0 end
    if survived then
        data.WinStreak += 1
        data.BestStreak = math.max(data.BestStreak, data.WinStreak)
    else
        data.WinStreak = 0
    end
    player:SetAttribute("SYM_Streak", data.WinStreak)
    return data.WinStreak
end

function ProgressionService.AddCoins(player: Player, amount: number)
    local data = playerCache[player]
    if not data then return end
    data.Coins += amount
    local ls = player:FindFirstChild("leaderstats")
    local c = ls and ls:FindFirstChild("Coins") :: IntValue?
    if c then c.Value = data.Coins end
    if RunService:IsServer() and RunService:IsRunning() then
        ShopDataUpdated:FireClient(player, data)
    end
end

function ProgressionService.IncrementMission(player: Player, missionKey: string, amount: number)
    local data = playerCache[player]
    if not data then return end
    local m = data.Missions[missionKey]
    if m and not m.completed then
        m.progress += (amount or 1)
        if m.progress >= m.target then
            m.completed = true
            ProgressionService.AddCoins(player, m.reward)
            if RunService:IsServer() and RunService:IsRunning() then
                MissionCompleted:FireClient(player, m.desc, m.reward)
                PlaySoundEffect:FireClient(player, "PowerUp")
            end
        else
            if RunService:IsServer() and RunService:IsRunning() then
                MissionProgressUpdated:FireClient(player, missionKey, m.progress, m.target)
            end
        end
        if RunService:IsServer() and RunService:IsRunning() then
            ShopDataUpdated:FireClient(player, data)
        end
    end
end

local RAINBOW = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)),
    ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 200, 50)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 220, 100)),
    ColorSequenceKeypoint.new(0.75, Color3.fromRGB(70, 150, 255)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 90, 255)),
})

function ProgressionService.ApplyCosmetics(player: Player)
    local data = playerCache[player]
    local char = player.Character
    if not data or not char then return end

    local hrp = char:FindFirstChild("HumanoidRootPart")
    local head = char:FindFirstChild("Head")

    if head and data.EquippedTitle ~= "" then
        local oldBb = head:FindFirstChild("SYM_Title")
        if oldBb then oldBb:Destroy() end
        local bb = Instance.new("BillboardGui")
        bb.Name = "SYM_Title"
        bb.Size = UDim2.new(0, 180, 0, 35)
        bb.StudsOffset = Vector3.new(0, 2.2, 0)
        bb.AlwaysOnTop = true
        bb.Parent = head
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, 0, 1, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = "★ " .. data.EquippedTitle .. " ★"
        lbl.TextColor3 = Color3.fromRGB(255, 215, 0)
        lbl.Font = Enum.Font.FredokaOne
        lbl.TextScaled = true
        lbl.Parent = bb
    end

    if hrp and data.EquippedAura ~= "" then
        local oldAura = hrp:FindFirstChild("SYM_Aura")
        if oldAura then oldAura:Destroy() end
        local pe = Instance.new("ParticleEmitter")
        pe.Name = "SYM_Aura"
        if data.EquippedAura == "aura_gold" then
            pe.Color = ColorSequence.new(Color3.fromRGB(255, 215, 0))
        elseif data.EquippedAura == "aura_fire" then
            pe.Color = ColorSequence.new(Color3.fromRGB(255, 80, 20))
        elseif data.EquippedAura == "aura_rainbow" then
            pe.Color = RAINBOW
        else
            pe.Color = ColorSequence.new(Color3.fromRGB(0, 200, 255))
        end
        pe.Rate = 18
        pe.Speed = NumberRange.new(1, 3)
        pe.Lifetime = NumberRange.new(0.6, 1.2)
        pe.Parent = hrp
    end

    if hrp and data.EquippedTrail ~= "" then
        for _, name in ipairs({ "SYM_Trail", "SYM_TrailA0", "SYM_TrailA1" }) do
            local old = hrp:FindFirstChild(name)
            if old then old:Destroy() end
        end
        local a0 = Instance.new("Attachment")
        a0.Name = "SYM_TrailA0"
        a0.Position = Vector3.new(0, 0.8, 0)
        a0.Parent = hrp
        local a1 = Instance.new("Attachment")
        a1.Name = "SYM_TrailA1"
        a1.Position = Vector3.new(0, -0.8, 0)
        a1.Parent = hrp
        local trail = Instance.new("Trail")
        trail.Name = "SYM_Trail"
        trail.Attachment0 = a0
        trail.Attachment1 = a1
        trail.Lifetime = 0.5
        trail.Transparency = NumberSequence.new(0.2, 1)
        trail.Color = if data.EquippedTrail == "trail_fire" then ColorSequence.new(Color3.fromRGB(255, 200, 40), Color3.fromRGB(255, 60, 20))
            elseif data.EquippedTrail == "trail_doge" then ColorSequence.new(Color3.fromRGB(240, 190, 60), Color3.fromRGB(200, 140, 40))
            else RAINBOW
        trail.Parent = hrp
    end
end

-- Eventos de red protegidos por contexto de servidor en ejecución
if RunService:IsServer() and RunService:IsRunning() then
    ShopBuyItem.OnServerEvent:Connect(function(player: Player, itemId: any)
        if type(itemId) ~= "string" or rateLimited(player) then return end
        local data = playerCache[player]
        if not data or data.Inventory[itemId] then return end

        local itemDef
        for _, item in ipairs(ProgressionService.ShopCatalog) do
            if item.Id == itemId then itemDef = item; break end
        end
        if not itemDef then return end

        if data.Coins >= itemDef.Price then
            ProgressionService.AddCoins(player, -itemDef.Price)
            data.Inventory[itemId] = true
            ShopDataUpdated:FireClient(player, data)
            PlaySoundEffect:FireClient(player, "PowerUp")
        end
    end)

    ShopEquipItem.OnServerEvent:Connect(function(player: Player, itemId: any)
        if type(itemId) ~= "string" or rateLimited(player) then return end
        local data = playerCache[player]
        if not data or not data.Inventory[itemId] then return end

        local itemDef
        for _, item in ipairs(ProgressionService.ShopCatalog) do
            if item.Id == itemId then itemDef = item; break end
        end
        if not itemDef then return end

        if itemDef.Category == "Title" then
            data.EquippedTitle = itemDef.Name
        elseif itemDef.Category == "Aura" then
            data.EquippedAura = itemDef.Id
        elseif itemDef.Category == "Trail" then
            data.EquippedTrail = itemDef.Id
        end

        ProgressionService.ApplyCosmetics(player)
        ShopDataUpdated:FireClient(player, data)
    end)

    local function onPlayerAdded(p: Player)
        p.CharacterAdded:Connect(function()
            task.wait(0.5)
            ProgressionService.ApplyCosmetics(p)
        end)
        ProgressionService.InitPlayer(p)
    end
    Players.PlayerAdded:Connect(onPlayerAdded)
    for _, p in ipairs(Players:GetPlayers()) do
        task.spawn(onPlayerAdded, p)
    end

    -- Guardado periódico: que una caída del servidor no se lleve la sesión
    task.spawn(function()
        while true do
            task.wait(90)
            for _, p in ipairs(Players:GetPlayers()) do
                task.spawn(ProgressionService.SavePlayer, p)
            end
        end
    end)

    Players.PlayerRemoving:Connect(function(p)
        ProgressionService.SavePlayer(p, true)
        playerCache[p] = nil
        loadedOk[p] = nil
        lockLost[p] = nil
        lastRequest[p] = nil
    end)

    game:BindToClose(function()
        local pending = 0
        for _, p in ipairs(Players:GetPlayers()) do
            pending += 1
            task.spawn(function()
                -- si un guardado revienta, el contador baja igual y no se cuelga el cierre
                pcall(ProgressionService.SavePlayer, p, true)
                pending -= 1
            end)
        end
        while pending > 0 do task.wait() end
    end)
end

return ProgressionService
