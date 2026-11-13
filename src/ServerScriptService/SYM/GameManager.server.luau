--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local SYM = ReplicatedStorage:WaitForChild("SYM")
local Config = require(SYM:WaitForChild("Config"))
local MemeLibrary = require(SYM:WaitForChild("MemeLibrary"))
local Events = SYM:WaitForChild("Events")

local RoundStateChanged = Events:WaitForChild("RoundStateChanged") :: RemoteEvent
local InvokerSelected = Events:WaitForChild("InvokerSelected") :: RemoteEvent
local SubmitMeme = Events:WaitForChild("SubmitMeme") :: RemoteEvent
local InvocationFeedback = Events:WaitForChild("InvocationFeedback") :: RemoteEvent
local MemeAnnounced = Events:WaitForChild("MemeAnnounced") :: RemoteEvent
local FinalDuelAnnounced = Events:WaitForChild("FinalDuelAnnounced") :: RemoteEvent
local PlaySoundEffect = Events:WaitForChild("PlaySoundEffect") :: RemoteEvent

local PlayerService = require(script.Parent:WaitForChild("PlayerService"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local MemeFactory = require(script.Parent:WaitForChild("MemeFactory"))
local BossManager = require(script.Parent:WaitForChild("BossManager"))
local ArenaEventManager = require(script.Parent:WaitForChild("ArenaEventManager"))
local PowerUpManager = require(script.Parent:WaitForChild("PowerUpManager"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local MapManager = require(script.Parent:WaitForChild("MapManager"))
local MemeInventor = require(script.Parent:WaitForChild("MemeInventor"))
local MatchmakingService = require(script.Parent:WaitForChild("MatchmakingService"))
local MemePlazaBuilder = require(script.Parent:WaitForChild("MemePlazaBuilder"))
local AuraBattle = require(script.Parent:WaitForChild("AuraBattle"))

local function filterMemeName(player: Player, text: string): string?
    local ok, result = pcall(function()
        return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
    end)
    if not ok or type(result) ~= "string" or result:find("#", 1, true) then
        return nil
    end
    return result
end

local activeHazards: { any } = {}
local currentInvoker: Player? = nil
local invokerAnswered = false
local currentTurnDeadline = 0
local roundCounter = 0
local lastMapName: string? = nil
local lastSubmitTime: { [Player]: number } = {}
-- Memes vivos a la vez: sube durante la ronda para que la presión crezca
local hazardCap = Config.StartHazards

local function pruneAndEnforceMaxHazards()
    for i = #activeHazards, 1, -1 do
        local h = activeHazards[i]
        if not h or not h.Model or not h.Model.Parent then
            table.remove(activeHazards, i)
        end
    end
    while #activeHazards >= hazardCap do
        local oldest = table.remove(activeHazards, 1)
        if oldest and oldest.Stop then
            pcall(oldest.Stop)
        end
    end
end

local function spawnRandomSurpriseMeme(summonerLabel: string)
    pruneAndEnforceMaxHazards()
    local surpriseMeme = MemeLibrary.GetRandomMeme()
    local angle = math.random() * math.pi * 2
    local dist = math.random(30, Config.ArenaRadius - 15)
    local spawnPos = Vector3.new(math.cos(angle) * dist, Config.ArenaFloorY, math.sin(angle) * dist)

    local hazard = MemeFactory.Spawn(surpriseMeme, spawnPos)
    if hazard then
        table.insert(activeHazards, hazard)
    end
    MemeAnnounced:FireAllClients(summonerLabel, surpriseMeme.display, surpriseMeme.id, surpriseMeme.rarity, false, MemeLibrary.GetTip(surpriseMeme))
    PlaySoundEffect:FireAllClients("SummonAnnounce")
end

ArenaEventManager.OnSurpriseInvasion = function()
    if MemeFactory.Active then
        spawnRandomSurpriseMeme("Tormenta de Memes")
    end
end

local function clearHazards()
    MemeFactory.Active = false
    for _, h in ipairs(activeHazards) do
        if h and h.Stop then pcall(h.Stop) end
    end
    table.clear(activeHazards)
    -- primero los eventos (restauran su luz) y luego el jefe (pone la del mapa): si no, resultados de noche
    ArenaEventManager.Reset()
    BossManager.ClearBoss()
    PowerUpManager.ClearAll()
end

local function teleportPlayersToLobby()
    local map = workspace:FindFirstChild("SYM_Map")
    local lobby = map and map:FindFirstChild("Lobby")
    local spawn = lobby and lobby:FindFirstChild("LobbySpawnPoint") :: BasePart?
    local targetPos = if spawn then spawn.Position + Vector3.new(0, 3, 0) else Vector3.new(0, Config.LobbySpawnY + 3, 0)
    -- quien vuelve de la arena aparece encima del pad de matchmaking: ya queda en cola para la siguiente
    local hub = map and map:FindFirstChild("Hub")
    local mm = hub and hub:FindFirstChild("MatchmakingZone")
    local pad = mm and mm:FindFirstChild("QueuePad") :: BasePart?
    if pad then targetPos = pad.Position + Vector3.new(0, 4, 0) end

    for _, player in ipairs(Players:GetPlayers()) do
        if player:GetAttribute("SYM_DesignMode") then continue end
        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
        -- Solo devolvemos al spawn si estaba en la arena (fuera del Hub/Plaza)
        if hrp and hrp.Position.Z >= 950 then continue end
        if not char then player:LoadCharacter() end
        char = player.Character
        hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        DamageService.ResetHealth(player)
        if hum then
            hum.WalkSpeed = 16
            hum.JumpHeight = 7.2
        end
        if hrp then
            hrp.CFrame = CFrame.new(targetPos + Vector3.new(math.random(-8, 8), 0, math.random(-8, 8)))
            hrp.AssemblyLinearVelocity = Vector3.zero
        end
    end
end

local function teleportPlayersToArena()
    -- la arena está lejos del hub (streaming): se pide cargarla antes de mover a nadie, en paralelo
    local pending = 0
    for _, player in ipairs(PlayerService.GetAlivePlayers()) do
        pending += 1
        task.spawn(function()
            pcall(player.RequestStreamAroundAsync, player, Vector3.new(0, Config.ArenaFloorY, 0), 4)
            pending -= 1
        end)
    end
    local t0 = os.clock()
    while pending > 0 and os.clock() - t0 < 4 do task.wait(0.1) end
    for _, player in ipairs(PlayerService.GetAlivePlayers()) do
        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
        if hrp then
            local angle = math.random() * math.pi * 2
            local r = math.random(20, Config.ArenaRadius - 30)
            hrp.CFrame = CFrame.new(math.cos(angle) * r, Config.ArenaFloorY + 6, math.sin(angle) * r)
            hrp.AssemblyLinearVelocity = Vector3.zero
        end
        DamageService.ResetHealth(player)
        DamageService.SetInvulnerable(player, Config.InvulnerabilityTime)
        ProgressionService.ApplyCosmetics(player)
    end
end

-- Manejo seguro de envíos de memes desde el cliente
SubmitMeme.OnServerEvent:Connect(function(player: Player, rawText: any)
    if typeof(rawText) ~= "string" then return end
    local now = os.clock()
    if lastSubmitTime[player] and (now - lastSubmitTime[player]) < Config.SubmitCooldown then
        return
    end
    lastSubmitTime[player] = now

    if player ~= currentInvoker or invokerAnswered then return end
    if not PlayerService.IsAlive(player) then return end
    if now > currentTurnDeadline then return end

    local text = string.sub(rawText, 1, Config.MaxTextLength)
    -- Diccionario cerrado: alias exacto o con faltas; si no, el meme existente más parecido. Nunca se inventa.
    local matchedMeme = MemeLibrary.Match(text) or MemeLibrary.Closest(text)
    local invented = false

    if matchedMeme then
        invokerAnswered = true
        currentInvoker = nil
        InvocationFeedback:FireClient(player, true, matchedMeme.display, nil)

        ProgressionService.AddCoins(player, Config.CoinsPerSummon)
        ProgressionService.IncrementMission(player, "summon_memes", 1)

        pruneAndEnforceMaxHazards()
        local angle = math.random() * math.pi * 2
        local dist = math.random(30, Config.ArenaRadius - 15)
        local spawnPos = Vector3.new(math.cos(angle) * dist, Config.ArenaFloorY, math.sin(angle) * dist)

        local hazard = MemeFactory.Spawn(matchedMeme, spawnPos)
        if hazard then
            table.insert(activeHazards, hazard)
        end

        MemeAnnounced:FireAllClients(player.DisplayName, matchedMeme.display, matchedMeme.id, matchedMeme.rarity, invented, MemeLibrary.GetTip(matchedMeme))
        PlaySoundEffect:FireAllClients("SummonAnnounce")
    else
        local randomFail = if MemeLibrary.IsPhrase(text)
            then "¡Sin frases! Escribe solo el nombre del meme."
            else MemeLibrary.FailMessages[math.random(1, #MemeLibrary.FailMessages)]
        InvocationFeedback:FireClient(player, false, nil, randomFail)
    end
end)

-- Lo que escribe el invocador lo ven todos en tiempo real (filtrado por Roblox) junto al meme que saldría
local InvokerTyping = Events:WaitForChild("InvokerTyping") :: RemoteEvent
local lastTyping: { [Player]: number } = {}
InvokerTyping.OnServerEvent:Connect(function(player: Player, raw: any)
    if player ~= currentInvoker or invokerAnswered or typeof(raw) ~= "string" then return end
    local now = os.clock()
    if lastTyping[player] and now - lastTyping[player] < 0.25 then return end
    lastTyping[player] = now
    local text = string.sub(raw, 1, Config.MaxTextLength)
    local shown, guess = "", ""
    if #text > 0 then
        local ok, filtered = pcall(function()
            return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
        end)
        shown = if ok and type(filtered) == "string" then filtered else ""
        local m = MemeLibrary.Match(text) or MemeLibrary.Closest(text)
        guess = if m then m.display else ""
    end
    -- el filtro tarda: si mientras tanto ya invocó o dejó de ser su turno, no se manda nada
    if player ~= currentInvoker or invokerAnswered then return end
    InvokerTyping:FireAllClients(player, shown, guess)
end)

-- Botón ▶ JUGAR: lleva al jugador encima del pad de matchmaking (queda en cola). No vale en plena ronda.
local GoToQueue = Events:WaitForChild("GoToQueue") :: RemoteEvent
local lastGoToQueue: { [Player]: number } = {}
GoToQueue.OnServerEvent:Connect(function(player: Player)
    local now = os.clock()
    if lastGoToQueue[player] and now - lastGoToQueue[player] < 1 then return end
    lastGoToQueue[player] = now
    if player:GetAttribute("SYM_DesignMode") then return end
    if SYM:GetAttribute("RoundActive") and PlayerService.IsAlive(player) then return end
    local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
    local hub = workspace:FindFirstChild("SYM_Map") and workspace.SYM_Map:FindFirstChild("Hub")
    local mm = hub and hub:FindFirstChild("MatchmakingZone")
    local pad = mm and mm:FindFirstChild("QueuePad") :: BasePart?
    if hrp and pad then
        hrp.CFrame = CFrame.new(pad.Position + Vector3.new(math.random(-10, 10), 4, math.random(-10, 10)))
        hrp.AssemblyLinearVelocity = Vector3.zero
    end
end)

-- Los datos los carga y guarda ProgressionService (una sola vez por jugador)
local function ensureLobbySpawn(player: Player, char: Model)
    local symMap = workspace:FindFirstChild("SYM_Map")
    local lobby = symMap and symMap:FindFirstChild("Lobby")
    local spawn = lobby and lobby:FindFirstChild("LobbySpawnPoint") :: SpawnLocation?
    if not spawn then return end
    player.RespawnLocation = spawn
    local hrp = char:WaitForChild("HumanoidRootPart", 5) :: BasePart?
    if not hrp then return end
    -- Con StreamingEnabled, asegurar que el Hub esté cargado y el jugador no caiga al agua
    if not SYM:GetAttribute("RoundActive") or hrp.Position.Z < 900 or hrp.Position.Y < 4 then
        pcall(function() player:RequestStreamAroundAsync(spawn.Position) end)
        if hrp.Parent then
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.CFrame = CFrame.new(spawn.Position + Vector3.new(0, 3.5, 0))
        end
    end
end

Players.PlayerAdded:Connect(function(player)
    local symMap = workspace:FindFirstChild("SYM_Map")
    local lobby = symMap and symMap:FindFirstChild("Lobby")
    local spawn = lobby and lobby:FindFirstChild("LobbySpawnPoint") :: SpawnLocation?
    if spawn and spawn:IsA("SpawnLocation") then
        player.RespawnLocation = spawn
    end
    player.CharacterAdded:Connect(function(char)
        ensureLobbySpawn(player, char)
        task.wait(0.2)
        ProgressionService.ApplyCosmetics(player)
        -- un personaje nuevo a mitad de ronda vuelve al hub, salvo si acaba de revivir pagando
        if PlayerService.IsAlive(player) and not player:GetAttribute("SYM_Reviving") then
            PlayerService.EliminatePlayer(player)
        end
    end)
end)

Players.PlayerRemoving:Connect(function(player)
    -- salirse a mitad de ronda cuenta como derrota: no se conserva la racha huyendo
    if SYM:GetAttribute("RoundActive") and PlayerService.PlayedRound(player) then
        ProgressionService.RecordRound(player, false)
        ProgressionService.SavePlayer(player)
    end
    lastSubmitTime[player] = nil
    lastTyping[player] = nil
    lastGoToQueue[player] = nil
    if player == currentInvoker then
        currentInvoker = nil
    end
    PlayerService.EliminatePlayer(player)
end)

-- Construir exposición dinámica de Meme Plaza al arrancar
MemePlazaBuilder.Build()

-- Bucle Principal de Partidas
task.spawn(function()
    while true do
        ------------------------------------------------------- 1. ESPERA Y MATCHMAKING EN LOBBY
        roundCounter += 1
        clearHazards()
        teleportPlayersToLobby()

        -- mapa al azar en cada ronda, sin repetir el anterior
        local maps = MapManager.AvailableMaps
        local currentMap = maps[math.random(#maps)]
        if #maps > 1 then
            while currentMap == lastMapName do currentMap = maps[math.random(#maps)] end
        end
        lastMapName = currentMap
        MapManager.LoadMap(currentMap)
        MapManager.ApplyLighting("lobby")
        RoundStateChanged:FireAllClients("Waiting", 0, "Entra en la zona de Matchmaking para jugar (" .. currentMap .. ")")

        local participants = MatchmakingService.AwaitNextMatch(currentMap)

        ------------------------------------------------------- 2. INICIO DE RONDA (SOLO PARTICIPANTES APUNTADOS)
        PlayerService.RegisterRoundPlayers(participants)
        local totalParticipants = PlayerService.GetAliveCount()

        if totalParticipants < 1 then
            continue
        end
        MapManager.ApplyLighting(currentMap)

        -- cada ronda empieza tranquila (si no, el jefe pegaría con el daño del final de la anterior)
        SYM:SetAttribute("DamageScale", 0.9)
        SYM:SetAttribute("Intensity", 0)
        teleportPlayersToArena()
        MemeFactory.Active = true

        local isBossRound = (roundCounter % 3 == 0)
        if isBossRound then
            local bossId = BossManager.PickBossForMap(currentMap)
            local bossInfo = BossManager.GetBossInfo(bossId)
            BossManager.SpawnBoss(bossId)
            RoundStateChanged:FireAllClients("Starting", 4, bossInfo and bossInfo.introAlert or "🚨 ¡RONDA DE JEFE ESPECIAL! 🚨")
        else
            RoundStateChanged:FireAllClients("Starting", 3, "¡Bienvenidos a " .. currentMap .. "! Sobrevive al Caos...")
        end
        task.wait(3.5)

        local roundStartTime = os.clock()
        local nextInvocationTime = roundStartTime + 4
        local nextPowerUpTime = roundStartTime + 8
        local nextSurvivalTick = roundStartTime + Config.SurvivalTickSeconds
        local nextCoinTime = roundStartTime + 3
        SYM:SetAttribute("RoundActive", true)
        local nextEventTime = roundStartTime + 15
        local nextRegenTime = roundStartTime + 2
        local turnPlayer: Player? = nil
        local roundOver = false
        local winnerPlayer: Player? = nil
        local duelTriggered = false

        local function checkRoundEnd(): boolean
            local alive = PlayerService.GetAlivePlayers()
            local aliveCount = #alive
            if totalParticipants > 1 then
                if aliveCount == 1 then
                    winnerPlayer = alive[1]
                    roundOver = true
                    return true
                elseif aliveCount == 0 then
                    winnerPlayer = nil
                    roundOver = true
                    return true
                end
            elseif totalParticipants == 1 then
                if aliveCount == 0 then
                    roundOver = true
                    return true
                end
            end
            if (os.clock() - roundStartTime) >= Config.MaxRoundTime then
                roundOver = true
                return true
            end
            return false
        end

        ------------------------------------------------------- 4. BUCLE ACTIVO DE SUPERVIVENCIA
        while not roundOver do
            local now = os.clock()
            local alive = PlayerService.GetAlivePlayers()
            local aliveCount = #alive

            -- Curva de intensidad: empieza tranquila y sube con el tiempo de partida (a tope a los 150 s);
            -- pesa un poco más cuantos más jugadores siguen vivos. Con pocos vivos hay menos memes a la vez.
            local timeK = math.clamp((now - roundStartTime) / 150, 0, 1)
            local crowd = math.clamp(aliveCount / math.max(totalParticipants, 1), 0, 1)
            local intensity = timeK * (0.7 + 0.3 * crowd)
            SYM:SetAttribute("Intensity", math.floor(intensity * 100))
            -- los golpes empiezan al 90 % y llegan al 130 % con la intensidad (medido: los memes de ataque avisado daban ~1 golpe cada 9 s al 60 %)
            SYM:SetAttribute("DamageScale", 0.9 + 0.4 * intensity)
            -- regeneración fuera de combate: +3 cada 3 s tras 8 s sin recibir golpes
            if now >= nextRegenTime then
                nextRegenTime = now + 3
                for _, p in ipairs(alive) do
                    local hp = DamageService.GetHealth(p)
                    if hp > 0 and hp < Config.PlayerMaxHealth and DamageService.SinceDamaged(p) > 8 then
                        DamageService.Heal(p, 3)
                    end
                end
            end
            local dynamicInterval = 14 - 5 * intensity
            hazardCap = math.clamp(
                Config.StartHazards + math.floor(timeK * (Config.MaxHazards - Config.StartHazards)),
                1, math.min(Config.MaxHazards, 1 + aliveCount * 2))

            -- BATALLA DE AURA entre los dos últimos: con 3+ jugadores cuando quedan dos; si solo jugaban dos,
            -- a los 120 s si siguen vivos los dos. Mientras dura se para el caos.
            if not duelTriggered and aliveCount == 2
                and (totalParticipants >= 3 or (totalParticipants == 2 and now - roundStartTime >= 120)) then
                duelTriggered = true
                FinalDuelAnnounced:FireAllClients(alive[1].DisplayName, alive[2].DisplayName)
                MemeFactory.Active = false
                ArenaEventManager.Reset()
                AuraBattle.Run(alive[1], alive[2])
                MemeFactory.Active = true
                nextEventTime = os.clock() + 20
                if not turnPlayer then nextInvocationTime = os.clock() + 6 end
            end

            if checkRoundEnd() then break end


            if now >= nextCoinTime then
                nextCoinTime = now + 4
                PowerUpManager.SpawnCoins(2)
            end

            if now >= nextSurvivalTick then
                nextSurvivalTick = now + Config.SurvivalTickSeconds
                for _, p in ipairs(alive) do
                    ProgressionService.AwardCoins(p, Config.CoinsPerTick, "¡Sigues vivo!")
                end
            end

            if now >= nextPowerUpTime then
                nextPowerUpTime = now + Config.PowerUpInterval
                local pa = math.random() * math.pi * 2
                local pd = math.random(15, Config.ArenaRadius - 20)
                PowerUpManager.SpawnPowerUp(Vector3.new(math.cos(pa) * pd, Config.ArenaFloorY, math.sin(pa) * pd))
            end

            -- en rondas de jefe, los desastres vuelven en cuanto cae el jefe
            if now >= nextEventTime and (not isBossRound or BossManager.ActiveBoss == nil) then
                -- algo pasa cada 20 s; lo que sube con la intensidad es lo fuerte que es (flojo -> fuerte)
                nextEventTime = now + 20
                ArenaEventManager.TriggerRandomEvent(intensity)
            end

            -- TURNO DE INVOCACIÓN: no bloquea la ronda; se revisa en cada tick (regeneración, monedas y
            -- desastres siguen mientras alguien escribe)
            if turnPlayer then
                if invokerAnswered or not PlayerService.IsAlive(turnPlayer) or now >= currentTurnDeadline then
                    if not invokerAnswered then
                        currentInvoker = nil
                        spawnRandomSurpriseMeme("El Destino (Tiempo Agotado)")
                    end
                    turnPlayer = nil
                    -- el intervalo cuenta desde que aparece el meme, no desde que empieza el turno
                    nextInvocationTime = now + dynamicInterval
                end
            elseif now >= nextInvocationTime and aliveCount > 0 then
                nextInvocationTime = now + dynamicInterval
                local chosen = PlayerService.SelectNextInvoker()
                if chosen and PlayerService.IsAlive(chosen) then
                    currentInvoker = chosen
                    turnPlayer = chosen
                    invokerAnswered = false
                    currentTurnDeadline = now + Config.WritingTime
                    -- mientras escribe no le pueden pillar: invocar es un poder, no un castigo
                    DamageService.SetInvulnerable(chosen, Config.WritingTime)

                    InvokerSelected:FireClient(chosen, Config.WritingTime)
                    PlaySoundEffect:FireClient(chosen, "SelectPlayer")
                    RoundStateChanged:FireAllClients("Prompt", Config.WritingTime, "👑 ¡" .. chosen.DisplayName .. " está invocando un meme!")
                end
            end

            if checkRoundEnd() then break end

            -- durante el turno se deja el aviso "está invocando" en pantalla
            if not turnPlayer then
                RoundStateChanged:FireAllClients("Chaos", math.max(0, math.floor(Config.MaxRoundTime - (now - roundStartTime))), "¡SOBREVIVE! (" .. aliveCount .. " vivos)")
            end
            task.wait(1)
        end

        ------------------------------------------------------- 5. RESULTADOS Y VICTORIA
        MemeFactory.Active = false
        SYM:SetAttribute("RoundActive", false)
        -- fuera peligros ya: durante los resultados nadie debe seguir recibiendo golpes ni tirones
        clearHazards()
        currentInvoker = nil
        local resultsMessage = ""
        local outcome = "wipe"

        if winnerPlayer and PlayerService.IsAlive(winnerPlayer) then
            resultsMessage = "👑 ¡" .. winnerPlayer.DisplayName .. " ES EL GANADOR SUPREMO!"
            outcome = "win"
            ProgressionService.AwardCoins(winnerPlayer, Config.CoinsPerWin, "¡VICTORIA!")
            ProgressionService.IncrementMission(winnerPlayer, "win_game", 1)

            local ls = winnerPlayer:FindFirstChild("leaderstats")
            local wins = ls and ls:FindFirstChild("Wins") :: IntValue?
            if wins then wins.Value += 1 end

        elseif PlayerService.GetAliveCount() > 0 then
            resultsMessage = "¡Aguantaron hasta el final en " .. currentMap .. "!"
            outcome = "survived"
        else
            resultsMessage = "💀 ¡Nadie sobrevivió al caos! Los memes dominan " .. currentMap
            PlaySoundEffect:FireAllClients("PlayerEliminated")
        end

        local survivors = PlayerService.GetAlivePlayers()
        for _, p in ipairs(Players:GetPlayers()) do
            if PlayerService.PlayedRound(p) and not table.find(survivors, p) then
                ProgressionService.RecordRound(p, false)
            end
        end
        for _, p in ipairs(survivors) do
            local streak = ProgressionService.RecordRound(p, true)
            ProgressionService.AwardCoins(p, Config.CoinsPerSurvival, if streak > 1 then "¡Racha x" .. streak .. "!" else "¡Sobreviviste!")
            if streak > 1 then
                ProgressionService.AwardCoins(p, math.min(streak, 10) * 5, "Bonus de racha")
            end
            ProgressionService.IncrementMission(p, "survive_rounds", 1)
            local ls = p:FindFirstChild("leaderstats")
            local survives = ls and ls:FindFirstChild("Survives") :: IntValue?
            if survives then survives.Value += 1 end
        end

        RoundStateChanged:FireAllClients("Results", Config.ResultsTime, resultsMessage, outcome)
        task.wait(Config.ResultsTime)
        clearHazards()
    end
end)

-- Eliminación de personajes cuando caen al vacío o su vida llega a 0 (10Hz en vez de 60Hz)
task.spawn(function()
    while true do
        task.wait(0.1)
        for _, p in ipairs(PlayerService.GetAlivePlayers()) do
            local c = p.Character
            local hrp = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
            local hum = c and c:FindFirstChildOfClass("Humanoid")
            if hrp and hum then
                local pos = hrp.Position
                -- fuera de la arena (cayendo, o teletransportado/volando con exploits) = eliminado:
                -- si no, seguiría "vivo" lejos de los memes cobrando monedas y la victoria
                local outside = pos.Y > Config.ArenaFloorY + 150 or math.abs(pos.X) > 150 or math.abs(pos.Z) > 150
                if pos.Y < -15 or (outside and SYM:GetAttribute("RoundActive")) then
                    DamageService.ApplyDamage(p, 999, Vector3.zero, 0, "Fuera de la arena", true)
                    PlayerService.EliminatePlayer(p)
                elseif hum.Health <= 0 or DamageService.GetHealth(p) <= 0 then
                    PlayerService.EliminatePlayer(p)
                end
            end
        end
    end
end)
