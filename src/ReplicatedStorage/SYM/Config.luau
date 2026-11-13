--!strict
local Config = {
    -- Tiempos de Ronda y Flujo
    MinPlayers = 1,
    IntermissionTime = 10,
    WritingTime = 10, -- con las 4 tarjetas rápidas y el teclado del móvil
    InvocationInterval = 12,
    PowerUpInterval = 10,
    SpawningTime = 3.5,
    ResultsTime = 6,
    MaxRoundTime = 180,
    MaxHazards = 9, -- tope final; empieza en StartHazards y sube 1 cada HazardRampSeconds
    StartHazards = 3,
    HazardRampSeconds = 25,

    -- Dimensiones del Escenario
    ArenaRadius = 100,
    ArenaFloorY = 0,
    LobbySpawnY = 75,

    -- Salud y Combate
    PlayerMaxHealth = 100,
    InvulnerabilityTime = 3.0, -- al aparecer en la arena
    DamageCooldown = 0.5,
    SubmitCooldown = 0.8,
    MaxTextLength = 40,

    -- Economía y Puntos
    CoinsPerWin = 100,
    CoinsPerSurvival = 20,
    CoinsPerSummon = 10,
    SurvivalTickSeconds = 10, -- cada cuánto se cobra por seguir vivo
    CoinsPerTick = 5,
    PointsWin = 1,
    PointsSurvive = 1,

    -- Compatibilidad Fase 1
    WaveInterval = 20,
    VIPWritingTime = 10,
    MaxConcurrentHazards = 6,
    DamagePerHit = 35,
    HitInvincibility = 2.0,
    PointsWaveSurvive = 1,
}

return Config
