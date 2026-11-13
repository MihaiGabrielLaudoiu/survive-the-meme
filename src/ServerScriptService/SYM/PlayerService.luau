--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SYM = ReplicatedStorage:WaitForChild("SYM")
local Config = require(SYM:WaitForChild("Config"))

local DamageService = require(script.Parent:WaitForChild("DamageService"))

local PlayerService = {}

local alivePlayers: { [Player]: boolean } = {}
local invokerHistory: { [Player]: boolean } = {}

local roundPlayers: { [Player]: boolean } = {}
local revivedThisRound: { [Player]: boolean } = {}
-- Quien compró "¡Escribo yo!": escribe en el próximo turno, en orden de compra
local priorityInvokers: { Player } = {}

local function lobbySpawnCFrame(): CFrame
    local map = workspace:FindFirstChild("SYM_Map")
    -- los eliminados caen encima del pad de matchmaking: quedan en cola para la siguiente ronda
    local hub = map and map:FindFirstChild("Hub")
    local mm = hub and hub:FindFirstChild("MatchmakingZone")
    local pad = mm and mm:FindFirstChild("QueuePad") :: BasePart?
    if pad then
        return CFrame.new(pad.Position + Vector3.new(math.random(-10, 10), 4, math.random(-10, 10)))
    end
    local lobby = map and map:FindFirstChild("Lobby")
    local spawn = lobby and lobby:FindFirstChild("LobbySpawnPoint") :: BasePart?
    return if spawn then CFrame.new(spawn.Position + Vector3.new(0, 3, 0)) else CFrame.new(0, Config.LobbySpawnY + 3, 0)
end

function PlayerService.RegisterRoundPlayers(participants: { Player }?)
    table.clear(revivedThisRound)
    table.clear(alivePlayers)
    table.clear(invokerHistory)
    table.clear(roundPlayers)
    -- SYM_Alive: true = sigue vivo en la ronda, false = eliminado (puede espectar), nil = no juega esta ronda
    for _, p in ipairs(Players:GetPlayers()) do p:SetAttribute("SYM_Alive", nil) end
    local source = participants or Players:GetPlayers()
    for _, p in ipairs(source) do
        if p:IsDescendantOf(Players) then
            local char = p.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if char and hum and hum.Health > 0 and not p:GetAttribute("SYM_DesignMode") then
                alivePlayers[p] = true
                roundPlayers[p] = true
                p:SetAttribute("SYM_Alive", true)
                DamageService.ResetHealth(p)
            end
        end
    end
end

function PlayerService.GetAlivePlayers(): { Player }
    local list = {}
    for p in pairs(alivePlayers) do
        if p:IsDescendantOf(Players) and DamageService.GetHealth(p) > 0 then
            local char = p.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if char and hum and hum.Health > 0 and not p:GetAttribute("SYM_DesignMode") then
                table.insert(list, p)
            else
                alivePlayers[p] = nil
                if roundPlayers[p] then p:SetAttribute("SYM_Alive", false) end
            end
        else
            alivePlayers[p] = nil
            if roundPlayers[p] then p:SetAttribute("SYM_Alive", false) end
        end
    end
    return list
end

function PlayerService.GetAliveCount(): number
    return #PlayerService.GetAlivePlayers()
end

function PlayerService.IsAlive(player: Player): boolean
    local alive = PlayerService.GetAlivePlayers()
    for _, p in ipairs(alive) do
        if p == player then return true end
    end
    return false
end

function PlayerService.EliminatePlayer(player: Player)
    alivePlayers[player] = nil
    invokerHistory[player] = nil
    if roundPlayers[player] then player:SetAttribute("SYM_Alive", false) end

    local char = player.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.WalkSpeed = 16
        hum.JumpHeight = 7.2
    end
    -- De vuelta al hub (el lobby flotante sobre la arena ya no existe)
    if hrp and not player:GetAttribute("SYM_DesignMode") then
        hrp.CFrame = lobbySpawnCFrame()
    end
end

function PlayerService.PlayedRound(player: Player): boolean
    return roundPlayers[player] == true
end

-- Jugó esta ronda y ha caído: puede revivir
-- Revivir justo: una vez por ronda y nunca para colarse en el duelo final
function PlayerService.CanRevive(player: Player): boolean
    return roundPlayers[player] == true and not PlayerService.IsAlive(player)
        and not revivedThisRound[player] and PlayerService.GetAliveCount() > 2
end

-- Vuelve a la ronda con vida llena en un punto al azar de la arena
function PlayerService.Revive(player: Player): boolean
    if not PlayerService.CanRevive(player) then return false end
    revivedThisRound[player] = true
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not char or not hum or hum.Health <= 0 then
        -- GameManager manda al hub a quien reaparece a mitad de ronda; este personaje no
        player:SetAttribute("SYM_Reviving", true)
        task.delay(1.5, function() player:SetAttribute("SYM_Reviving", nil) end)
        player:LoadCharacter()
        if not player:IsDescendantOf(Players) then return false end
        char = player.Character
    end
    local hrp = (char :: Model):WaitForChild("HumanoidRootPart", 5) :: BasePart?
    if not hrp then return false end
    alivePlayers[player] = true
    player:SetAttribute("SYM_Alive", true)
    DamageService.ResetHealth(player)
    DamageService.SetInvulnerable(player, 3)
    local angle = math.random() * math.pi * 2
    local r = math.random(20, Config.ArenaRadius - 30)
    hrp.CFrame = CFrame.new(math.cos(angle) * r, Config.ArenaFloorY + 6, math.sin(angle) * r)
    return true
end

-- cada compra es un turno (comprar dos veces no puede perder la segunda)
function PlayerService.AddPriorityInvoker(player: Player)
    table.insert(priorityInvokers, player)
end

-- Selección de invocador con anti-repetición estricta
function PlayerService.SelectNextInvoker(): Player?
    local alive = PlayerService.GetAlivePlayers()
    if #alive == 0 then return nil end


    -- Primero quien pagó por escribir (si sigue vivo)
    while #priorityInvokers > 0 do
        local p = table.remove(priorityInvokers, 1)
        if p and PlayerService.IsAlive(p) then
            invokerHistory[p] = true
            return p
        end
    end

    -- Filtrar candidatos que aún no hayan invocado en esta ronda
    local candidates = {}
    for _, p in ipairs(alive) do
        if not invokerHistory[p] then
            table.insert(candidates, p)
        end
    end

    -- Si todos ya invocaron, reiniciar el historial de la ronda
    if #candidates == 0 then
        table.clear(invokerHistory)
        candidates = alive
    end

    -- El pase Invocador cuenta doble en el sorteo
    local pool = {}
    for _, p in ipairs(candidates) do
        table.insert(pool, p)
        if p:GetAttribute("SYM_Pass_Invoker") then table.insert(pool, p) end
    end
    local chosen = pool[math.random(1, #pool)]
    invokerHistory[chosen] = true
    return chosen
end

Players.PlayerRemoving:Connect(function(player)
    alivePlayers[player] = nil
    invokerHistory[player] = nil
    roundPlayers[player] = nil
    local i = table.find(priorityInvokers, player)
    if i then table.remove(priorityInvokers, i) end
end)

return PlayerService
