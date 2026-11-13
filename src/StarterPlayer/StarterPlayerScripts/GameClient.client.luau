--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local symUi = playerGui:WaitForChild("SYM_UI") :: ScreenGui

local topBar = symUi:WaitForChild("TopBar")
local statusLabel = topBar:WaitForChild("StatusLabel") :: TextLabel

local promptFrame = symUi:WaitForChild("PromptFrame")
-- Escala toda la UI (diseñada a 1280x720) para que quepa en móvil y no quede enana en 4K
local function applyUiScale()
	local camera = workspace.CurrentCamera
	if not camera then return end
	local vp = camera.ViewportSize
	local scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.5, 1.4)
	for _, child in ipairs(symUi:GetChildren()) do
		local uiScale = child:FindFirstChild("AutoScale")
		if uiScale and uiScale:IsA("UIScale") then
			uiScale.Scale = scale
		end
	end
end
applyUiScale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyUiScale)

local inputBox = promptFrame:WaitForChild("InputBox") :: TextBox
local submitBtn = promptFrame:WaitForChild("SubmitBtn") :: TextButton
local chipsContainer = promptFrame:WaitForChild("ChipsContainer")
local errorLabel = promptFrame:WaitForChild("ErrorLabel") :: TextLabel
local timerBarBg = promptFrame:WaitForChild("TimerBarBg")
local timerBarFill = timerBarBg:WaitForChild("Fill") :: Frame

local bannerFrame = symUi:WaitForChild("BannerFrame")
local bannerLabel = bannerFrame:WaitForChild("BannerLabel") :: TextLabel

local healthContainer = symUi:WaitForChild("HealthContainer")
local healthFill = healthContainer:WaitForChild("Fill") :: Frame
local healthLabel = healthContainer:WaitForChild("HealthLabel") :: TextLabel

local winnerFrame = symUi:WaitForChild("WinnerFrame")
local winnerNameLabel = winnerFrame:WaitForChild("WinnerName") :: TextLabel
local winnerTitleLabel = winnerFrame:WaitForChild("Title") :: TextLabel
local winnerSubtitleLabel = winnerFrame:WaitForChild("Subtitle") :: TextLabel
local winnerStroke = winnerFrame:WaitForChild("UIStroke") :: UIStroke

local Config = require(ReplicatedStorage:WaitForChild("SYM"):WaitForChild("Config"))
local RESULT_STYLES = {
    win = { title = "🏆 ¡VICTORIA SUPREMA! 🏆", subtitle = "¡Último superviviente en pie! +" .. Config.CoinsPerWin .. " Monedas", color = Color3.fromRGB(255, 220, 50), status = "🏆 " },
    survived = { title = "💪 ¡SUPERVIVIENTES! 💪", subtitle = "+" .. Config.CoinsPerSurvival .. " Monedas por aguantar la ronda", color = Color3.fromRGB(100, 255, 140), status = "💪 " },
    wipe = { title = "💀 LOS MEMES GANAN 💀", subtitle = "Nadie quedó en pie. ¡Revancha en la próxima ronda!", color = Color3.fromRGB(255, 80, 80), status = "" },
}

local toastFrame = symUi:WaitForChild("ToastFrame")
local toastLabel = toastFrame:WaitForChild("ToastLabel") :: TextLabel

local muteBtn = symUi:WaitForChild("MuteButton") :: TextButton

local bossBarFrame = symUi:WaitForChild("BossBarFrame")
local bossTitle = bossBarFrame:WaitForChild("BossTitle") :: TextLabel
local bossFill = bossBarFrame:WaitForChild("Fill") :: Frame

local duelBannerFrame = symUi:WaitForChild("DuelBannerFrame")
local duelLabel = duelBannerFrame:WaitForChild("DuelLabel") :: TextLabel

local sideNav = symUi:WaitForChild("SideNav") :: Frame
sideNav.Visible = true
muteBtn.Visible = true
local shopBtn = sideNav:WaitForChild("ShopBtn") :: TextButton
local missionsBtn = sideNav:WaitForChild("MissionsBtn") :: TextButton
local rankingsBtn = sideNav:WaitForChild("RankingsBtn") :: TextButton

local shopModal = symUi:WaitForChild("ShopModal")
local shopCloseBtn = shopModal:WaitForChild("CloseBtn") :: TextButton
local shopItemList = shopModal:WaitForChild("ItemList") :: ScrollingFrame

local missionsModal = symUi:WaitForChild("MissionsModal")
local missionsCloseBtn = missionsModal:WaitForChild("CloseBtn") :: TextButton
local missionsList = missionsModal:WaitForChild("MissionList") :: Frame

local SYM = ReplicatedStorage:WaitForChild("SYM")
local AudioCatalog = require(SYM:WaitForChild("AudioCatalog"))
local MapCatalog = require(SYM:WaitForChild("MapCatalog"))
local MemeLibrary = require(SYM:WaitForChild("MemeLibrary"))
local UIFolder = SYM:WaitForChild("UI")
local UITheme = require(UIFolder:WaitForChild("UITheme"))
local UIComponents = require(UIFolder:WaitForChild("UIComponents"))
local UIAnimator = require(UIFolder:WaitForChild("UIAnimator"))
local C = UITheme.Colors
local Events = SYM:WaitForChild("Events")

local RoundStateChanged = Events:WaitForChild("RoundStateChanged") :: RemoteEvent
local InvokerSelected = Events:WaitForChild("InvokerSelected") :: RemoteEvent
local SubmitMeme = Events:WaitForChild("SubmitMeme") :: RemoteEvent
local InvocationFeedback = Events:WaitForChild("InvocationFeedback") :: RemoteEvent
local MemeAnnounced = Events:WaitForChild("MemeAnnounced") :: RemoteEvent
local PlayerDamaged = Events:WaitForChild("PlayerDamaged") :: RemoteEvent
local PowerUpCollected = Events:WaitForChild("PowerUpCollected") :: RemoteEvent
local PlaySoundEffect = Events:WaitForChild("PlaySoundEffect") :: RemoteEvent
local ArenaEventTriggered = Events:WaitForChild("ArenaEventTriggered") :: RemoteEvent
local ShopBuyItem = Events:WaitForChild("ShopBuyItem") :: RemoteEvent
local ShopEquipItem = Events:WaitForChild("ShopEquipItem") :: RemoteEvent
local ShopDataUpdated = Events:WaitForChild("ShopDataUpdated") :: RemoteEvent
local MissionProgressUpdated = Events:WaitForChild("MissionProgressUpdated") :: RemoteEvent
local MissionCompleted = Events:WaitForChild("MissionCompleted") :: RemoteEvent
local BossFightStarted = Events:WaitForChild("BossFightStarted") :: RemoteEvent
local BossHealthUpdated = Events:WaitForChild("BossHealthUpdated") :: RemoteEvent
local BossDefeated = Events:WaitForChild("BossDefeated") :: RemoteEvent
local FinalDuelAnnounced = Events:WaitForChild("FinalDuelAnnounced") :: RemoteEvent

-- SISTEMA DE AUDIO Y MÚSICA
local isMuted = false
local MUSIC_VOLUME = 0.15 -- la música de fondo no tapa los avisos ni los efectos
local currentBgm: Sound? = nil

local lastSoundAt: { [string]: number } = {}
local function playSound(soundId: string, volume: number?, looped: boolean?): Sound?
    if not looped then
        if isMuted or UITheme.Settings.Muted then return nil end
        local now = os.clock()
        if lastSoundAt[soundId] and (now - lastSoundAt[soundId]) < 0.12 then
            return nil
        end
        lastSoundAt[soundId] = now
    end
    local s = Instance.new("Sound")
    s.SoundId = soundId
    local baseVol = volume or 0.7
    if looped then
        s.Volume = if (isMuted or UITheme.Settings.Muted) then 0 else UITheme.Settings.MusicVolume
    else
        s.Volume = baseVol * (UITheme.Settings.SfxVolume / 0.75)
    end
    s.Looped = looped or false
    s.Parent = SoundService
    s:Play()
    if not looped then
        Debris:AddItem(s, 8)
        s.Ended:Connect(function() if s and s.Parent then s:Destroy() end end)
    end
    return s
end

local function musicVolume(): number
    return if (isMuted or UITheme.Settings.Muted) then 0 else UITheme.Settings.MusicVolume
end

local function shuffled(list: { string }): { string }
    local copy = table.clone(list)
    for i = #copy, 2, -1 do
        local j = math.random(i)
        copy[i], copy[j] = copy[j], copy[i]
    end
    return copy
end

-- Reproduce una lista de canciones una tras otra en orden aleatorio (sin repetir la misma dos veces seguidas).
-- Con una sola canción se repite en bucle. Misma lista ya sonando: no se reinicia.
local currentBgmKey = ""
local bgmToken = 0
local function switchBgm(tracks: { string } | string)
    local list: { string } = if type(tracks) == "string" then { tracks } else tracks
    local key = table.concat(list, ",")
    if key == currentBgmKey and currentBgm and currentBgm.Parent then return end
    currentBgmKey = key
    bgmToken += 1
    local token = bgmToken
    if currentBgm then
        local old = currentBgm
        local fadeOut = TweenService:Create(old, TweenInfo.new(1.0), { Volume = 0 })
        fadeOut:Play()
        fadeOut.Completed:Connect(function() if old and old.Parent then old:Destroy() end end)
        currentBgm = nil
    end
    task.spawn(function()
        local order = shuffled(list)
        local index = 0
        local last: string? = nil
        while bgmToken == token do
            index += 1
            if index > #order then
                order = shuffled(list)
                if #order > 1 and order[1] == last then order[1], order[#order] = order[#order], order[1] end
                index = 1
            end
            local id = order[index]
            last = id
            local s = playSound(id, nil, true)
            if not s then return end
            s.Looped = #list == 1
            s.Volume = 0
            currentBgm = s
            TweenService:Create(s, TweenInfo.new(1.5), { Volume = musicVolume() }):Play()
            local startedAt = os.clock()
            while bgmToken == token and s.Parent do
                if s.IsLoaded and not s.Looped and (not s.IsPlaying or s.TimePosition >= s.TimeLength - 0.2) then break end
                if not s.IsLoaded and os.clock() - startedAt > 10 then break end -- no carga: pasar a la siguiente
                task.wait(0.4)
            end
            if bgmToken ~= token then return end -- switchBgm ya lo desvanece
            if s.Looped then return end -- canción única en bucle
            s:Destroy()
        end
    end)
end

-- Modal de Ajustes (Música, SFX, Efectos Visuales)
local settingsBack, settingsBox, settingsBody = UIComponents.CreateModal(symUi, "AJUSTES", C.Blue, 380, 310, function()
    playSound(AudioCatalog.Tick, 0.45)
end)
local function addSettingRow(yOffset: number, labelText: string, getState: () -> boolean, onToggle: (boolean) -> ())
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 54)
    row.Position = UDim2.fromOffset(0, yOffset)
    row.BackgroundColor3 = C.White
    row.ZIndex = 33
    row.Parent = settingsBody
    UIComponents.AddCorner(row, 12)
    UIComponents.AddStroke(row, 2, C.Ink)
    local lbl = UIComponents.AddText(row, labelText, UDim2.new(0.6, -12, 1, -8), UDim2.fromOffset(12, 4), C.Ink, false, UITheme.Fonts.Body)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.ZIndex = 34
    local toggleBtn = UIComponents.CreateArcadeButton({
        parent = row,
        text = if getState() then "ON" else "OFF",
        color = if getState() then C.Green else C.Coral,
        size = UDim2.new(0.34, 0, 0, 38),
        pos = UDim2.new(0.64, 0, 0.5, -19),
        radius = 10,
    })
    toggleBtn.ZIndex = 34
    toggleBtn.Activated:Connect(function()
        local nextVal = not getState()
        onToggle(nextVal)
        local tLbl = toggleBtn:FindFirstChild("Label") :: TextLabel?
        if tLbl then tLbl.Text = if nextVal then "ON" else "OFF" end
        toggleBtn.BackgroundColor3 = if nextVal then C.Green else C.Coral
        local lip = toggleBtn:FindFirstChild("BottomLip") :: Frame?
        if lip then lip.BackgroundColor3 = UITheme.Darken(toggleBtn.BackgroundColor3, 0.68) end
        playSound(AudioCatalog.Tick, 0.5)
    end)
end

local musicOn = true
local sfxOn = true
addSettingRow(4, "Música de fondo", function() return musicOn end, function(v)
    musicOn = v
    UITheme.SetSetting("MusicVolume", if v then MUSIC_VOLUME else 0)
    if currentBgm then currentBgm.Volume = if (v and not isMuted) then MUSIC_VOLUME else 0 end
end)
addSettingRow(66, "Efectos de sonido", function() return sfxOn end, function(v)
    sfxOn = v
    isMuted = not v
    UITheme.SetSetting("SfxVolume", if v then 0.75 else 0)
    UITheme.SetSetting("Muted", not v and not musicOn)
end)
addSettingRow(128, "Efectos visuales altos", function() return UITheme.Settings.HighEffects end, function(v)
    UITheme.SetSetting("HighEffects", v)
end)

UIAnimator.BindButton(muteBtn, function() playSound(AudioCatalog.Tick, 0.5) end)
muteBtn.Activated:Connect(function()
    UIAnimator.OpenModal(settingsBack, settingsBox)
end)

-- Notificaciones Toast
local toastToken = 0
local function showToast(text: string, color: Color3?)
    toastToken += 1
    local myToken = toastToken
    toastLabel.Text = text
    local stroke = toastFrame:FindFirstChildOfClass("UIStroke")
    if stroke and color then stroke.Color = color end
    toastFrame.Visible = true
    toastFrame.Position = UDim2.new(0.5, 0, 0.12, 0)
    TweenService:Create(toastFrame, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Position = UDim2.new(0.5, 0, 0.18, 0)
    }):Play()
    task.delay(3.5, function()
        if myToken == toastToken and toastFrame then toastFrame.Visible = false end
    end)
end

-- TIENDA Y MISIONES
local cachedData: any = nil

local function renderShop()
    for _, child in ipairs(shopItemList:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end

    local catalog = {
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

    local userInv = cachedData and cachedData.Inventory or {}

    for _, item in ipairs(catalog) do
        local card = Instance.new("Frame")
        card.Name = "Card_" .. item.Id
        card.BackgroundColor3 = C.White
        card.BorderSizePixel = 0
        card.Parent = shopItemList

        UIComponents.AddCorner(card, 12)
        UIComponents.AddStroke(card, 2, C.Ink)

        local catBadge = UIComponents.AddText(card, string.upper(item.Category), UDim2.new(1, -12, 0, 18), UDim2.new(0, 6, 0, 6), C.Purple, false, UITheme.Fonts.Body)
        catBadge.TextStrokeTransparency = 1

        local nameL = Instance.new("TextLabel")
        nameL.Size = UDim2.new(1, -12, 0, 38)
        nameL.Position = UDim2.new(0, 6, 0, 26)
        nameL.BackgroundTransparency = 1
        nameL.Text = item.Name
        nameL.TextColor3 = C.Ink
        nameL.Font = UITheme.Fonts.Display
        nameL.TextScaled = true
        nameL.Parent = card

        local isOwned = userInv[item.Id]
        local actionBtn = UIComponents.CreateArcadeButton({
            parent = card,
            text = if isOwned then "EQUIPAR" else ("$" .. item.Price),
            color = if isOwned then C.Blue else C.Yellow,
            textColor = if isOwned then C.White else C.Ink,
            size = UDim2.new(1, -16, 0, 36),
            pos = UDim2.new(0, 8, 1, -44),
            radius = 10,
        })
        if isOwned then
            actionBtn.Activated:Connect(function()
                ShopEquipItem:FireServer(item.Id)
                playSound(AudioCatalog.Tick, 0.5)
            end)
        else
            actionBtn.Activated:Connect(function()
                ShopBuyItem:FireServer(item.Id)
                playSound(AudioCatalog.PowerUp, 0.6)
            end)
        end
    end
end

local function renderMissions()
    for _, child in ipairs(missionsList:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end
    if not cachedData or not cachedData.Missions then return end

    for _, m in pairs(cachedData.Missions) do
        local mRow = Instance.new("Frame")
        mRow.Size = UDim2.new(1, 0, 0, 56)
        mRow.BackgroundColor3 = C.White
        mRow.BorderSizePixel = 0
        mRow.Parent = missionsList

        UIComponents.AddCorner(mRow, 12)
        UIComponents.AddStroke(mRow, 2, C.Ink)

        local desc = Instance.new("TextLabel")
        desc.Size = UDim2.new(0.7, 0, 0.5, 0)
        desc.Position = UDim2.new(0, 12, 0, 6)
        desc.BackgroundTransparency = 1
        desc.Text = m.desc
        desc.TextColor3 = C.Ink
        desc.Font = UITheme.Fonts.Display
        desc.TextSize = 16
        desc.TextXAlignment = Enum.TextXAlignment.Left
        desc.Parent = mRow

        local prog = Instance.new("TextLabel")
        prog.Size = UDim2.new(0.7, 0, 0.4, 0)
        prog.Position = UDim2.new(0, 12, 0.5, 2)
        prog.BackgroundTransparency = 1
        prog.Text = "Progreso: " .. m.progress .. " / " .. m.target
        prog.TextColor3 = C.MutedText
        prog.Font = UITheme.Fonts.Body
        prog.TextSize = 13
        prog.TextXAlignment = Enum.TextXAlignment.Left
        prog.Parent = mRow

        local status = Instance.new("TextLabel")
        status.Size = UDim2.new(0.28, 0, 0.7, 0)
        status.Position = UDim2.new(0.7, 0, 0.15, 0)
        status.BackgroundTransparency = 1
        status.Text = m.completed and "COMPLETADA" or ("+$" .. m.reward)
        status.TextColor3 = m.completed and C.GreenDark or C.YellowDark
        status.Font = UITheme.Fonts.Display
        status.TextSize = 15
        status.Parent = mRow
    end
end

local function decorateSideButton(btn: TextButton, iconKind: string, labelText: string, darkText: boolean?)
    btn.Text = ""
    local badge = Instance.new("Frame")
    badge.Size = UDim2.fromOffset(30, 30)
    badge.Position = UDim2.new(0, 7, 0.5, -15)
    badge.BackgroundColor3 = C.DarkBg
    badge.BackgroundTransparency = 0.15
    badge.ZIndex = btn.ZIndex + 2
    badge.Parent = btn
    UIComponents.AddCorner(badge, 999)

    local icon = UIComponents.CreateBadgeIcon(badge, iconKind, UDim2.fromScale(0.76, 0.76), UDim2.fromScale(0.12, 0.12))
    icon.ZIndex = badge.ZIndex + 1

    local lbl = UIComponents.AddText(btn, labelText, UDim2.new(1, -50, 1, -10), UDim2.new(0, 42, 0, 3), if darkText then C.Ink else C.White, not darkText)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.ZIndex = btn.ZIndex + 2
    local tc = Instance.new("UITextSizeConstraint")
    tc.MaxTextSize = 16
    tc.Parent = lbl
end

decorateSideButton(shopBtn, "gem", "Tienda+")
decorateSideButton(missionsBtn, "book", "Misiones")
decorateSideButton(rankingsBtn, "trophy", "Ranking", true)

-- Botón compacto de Ajustes (solo icono de engranaje)
muteBtn.Text = ""
local gearIcon = UIComponents.CreateBadgeIcon(muteBtn, "gear", UDim2.fromOffset(30, 30), UDim2.new(0.5, -15, 0.5, -15))
gearIcon.ZIndex = muteBtn.ZIndex + 2

UIAnimator.BindButton(shopBtn)
UIAnimator.BindButton(missionsBtn)
UIAnimator.BindButton(rankingsBtn)
UIAnimator.BindButton(shopCloseBtn)
UIAnimator.BindButton(missionsCloseBtn)
UIAnimator.BindButton(submitBtn)

shopBtn.Activated:Connect(function()
    shopModal.Visible = not shopModal.Visible
    missionsModal.Visible = false
    if shopModal.Visible then
        renderShop()
        UIAnimator.Pop(shopModal, 0.88)
    end
    playSound(AudioCatalog.Tick, 0.6)
end)

missionsBtn.Activated:Connect(function()
    missionsModal.Visible = not missionsModal.Visible
    shopModal.Visible = false
    if missionsModal.Visible then
        renderMissions()
        UIAnimator.Pop(missionsModal, 0.88)
    end
    playSound(AudioCatalog.Tick, 0.6)
end)

rankingsBtn.Activated:Connect(function()
    showToast("🏆 ¡Consulta los leaderstats para ver el ranking del servidor!", Color3.fromRGB(241, 196, 15))
    playSound(AudioCatalog.Tick, 0.6)
end)

shopCloseBtn.Activated:Connect(function() shopModal.Visible = false end)
missionsCloseBtn.Activated:Connect(function() missionsModal.Visible = false end)

ShopDataUpdated.OnClientEvent:Connect(function(data: any)
    cachedData = data
    if shopModal.Visible then renderShop() end
    if missionsModal.Visible then renderMissions() end
end)

MissionCompleted.OnClientEvent:Connect(function(desc: string, reward: number)
    showToast("🎉 ¡MISIÓN COMPLETADA! " .. desc .. " (+🪙 " .. reward .. ")", Color3.fromRGB(241, 196, 15))
    playSound(AudioCatalog.PowerUp, 0.8)
end)

-- JEFE Y DUELO FINAL
local currentBossName = "JEFE"
BossFightStarted.OnClientEvent:Connect(function(bossName: string, maxHp: number, phaseName: string?, introAlert: string?)
    currentBossName = bossName
    bossTitle.Text = "🚨 " .. bossName .. (phaseName and (" · " .. phaseName) or "") .. " 🚨"
    bossFill.Size = UDim2.new(1, -6, 1, -6)
    bossBarFrame.Visible = true
    showToast(introAlert or ("⚠️ ¡" .. bossName .. " HA APARECIDO!"), Color3.fromRGB(255, 70, 50))
end)

BossHealthUpdated.OnClientEvent:Connect(function(curHp: number, maxHp: number, phaseNum: number, phaseName: string?, alert: string?)
    local ratio = math.clamp(curHp / math.max(1, maxHp), 0, 1)
    bossFill.Size = UDim2.new(ratio, -6, 1, -6)
    bossTitle.Text = "🚨 " .. currentBossName .. (phaseName and (" · " .. phaseName) or "") .. " 🚨"
    if alert then
        showToast(alert, Color3.fromRGB(255, 165, 30))
    end
end)

BossDefeated.OnClientEvent:Connect(function()
    bossBarFrame.Visible = false
    showToast("👑 ¡EL JEFE HA SIDO DERROTADO! +150 MONEDAS", Color3.fromRGB(255, 215, 0))
    playSound(AudioCatalog.WinMusic, 0.8)
end)

FinalDuelAnnounced.OnClientEvent:Connect(function(p1: string, p2: string)
    duelLabel.Text = "⚔️ ¡DUELO FINAL 1v1: " .. p1 .. " VS " .. p2 .. "! ⚔️"
    duelBannerFrame.Visible = true
    task.delay(6, function()
        if duelBannerFrame then duelBannerFrame.Visible = false end
    end)
end)

-- Conectar Chips
for _, chip in ipairs(chipsContainer:GetChildren()) do
    if chip:IsA("TextButton") then
        chip.Activated:Connect(function()
            local cleanText = chip.Text:gsub("^⭐%s*", "")
            inputBox.Text = cleanText
            errorLabel.Text = ""
            playSound(AudioCatalog.Tick, 0.5)
        end)
    end
end

-- Enviar Meme al Servidor
local function doSubmit()
    local text = inputBox.Text:gsub("^%s+", ""):gsub("%s+$", "")
    if #text > 0 then
        SubmitMeme:FireServer(text)
        submitBtn.Text = "⏳ VALIDANDO..."
        submitBtn.BackgroundColor3 = Color3.fromRGB(200, 160, 40)
    end
end

submitBtn.Activated:Connect(doSubmit)
inputBox.FocusLost:Connect(function(enterPressed)
    if enterPressed then doSubmit() end
end)

-- Feedback de Invocación
InvocationFeedback.OnClientEvent:Connect(function(success: boolean, memeName: string?, failMessage: string?)
    if success then
        submitBtn.Text = "✅ ¡MEME CONFIRMADO! (" .. (memeName or "") .. ")"
        submitBtn.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
        errorLabel.Text = ""
        playSound(AudioCatalog.SummonAnnounce, 0.8)
        task.delay(1.5, function() promptFrame.Visible = false
        if inputBox:IsFocused() then inputBox:ReleaseFocus() end end)
    else
        submitBtn.Text = "🚀 ¡INVOCAR MEME!"
        submitBtn.BackgroundColor3 = Color3.fromRGB(0, 190, 100)
        errorLabel.Text = failMessage or "¡Meme no reconocido! Intenta de nuevo."
        playSound(AudioCatalog.Tick, 0.6)
    end
end)

-- Selector rápido de 4 tarjetas de meme (para móvil y PC) + caja de texto
local function refreshQuickCards()
    for _, ch in ipairs(chipsContainer:GetChildren()) do
        if ch:IsA("TextButton") then ch:Destroy() end
    end
    local pool = {}
    if type(MemeLibrary.Memes) == "table" then
        for _, m in pairs(MemeLibrary.Memes) do
            if type(m) == "table" and m.displayName then
                table.insert(pool, m)
            end
        end
    end
    -- Elegir hasta 4 aleatorios
    for i = 1, math.min(4, #pool) do
        local idx = math.random(i, #pool)
        pool[i], pool[idx] = pool[idx], pool[i]
        local meme = pool[i]
        local rColor = UITheme.RarityColors[meme.rarity or "Comun"] or C.Blue
        local cardBtn = UIComponents.CreateArcadeButton({
            parent = chipsContainer,
            text = meme.displayName,
            color = rColor,
            size = UDim2.fromOffset(126, 40),
            radius = 10,
        })
        cardBtn.Activated:Connect(function()
            inputBox.Text = meme.displayName
            errorLabel.Text = ""
            playSound(AudioCatalog.Tick, 0.5)
            doSubmit()
        end)
    end
end

-- InvokerSelected
InvokerSelected.OnClientEvent:Connect(function(duration: number)
    inputBox.Text = ""
    errorLabel.Text = ""
    submitBtn.Text = "¡INVOCAR MEME!"
    submitBtn.BackgroundColor3 = C.Green
    refreshQuickCards()
    promptFrame.Visible = true
    UIAnimator.Pop(promptFrame, 0.88)
    inputBox:CaptureFocus()

    timerBarFill.Size = UDim2.new(1, 0, 1, 0)
    local tween = TweenService:Create(timerBarFill, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
        Size = UDim2.new(0, 0, 1, 0)
    })
    tween:Play()
    playSound(AudioCatalog.SelectPlayer, 0.8)
end)

-- MemeAnnounced
local tipLabel = symUi:WaitForChild("TipLabel") :: TextLabel
local tipToken = 0
local function showTip(text: string)
    tipToken += 1
    local token = tipToken
    tipLabel.Text = text
    tipLabel.TextTransparency = 0
    tipLabel.TextStrokeTransparency = 0
    tipLabel.Rotation = -4
    tipLabel.Size = UDim2.new(0, 900, 0, 50)
    tipLabel.Visible = true
    TweenService:Create(tipLabel, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Size = UDim2.new(0, 900, 0, 80), Rotation = 0,
    }):Play()
    task.delay(3, function()
        if token ~= tipToken then return end
        local fade = TweenService:Create(tipLabel, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 })
        fade:Play()
        fade.Completed:Wait()
        if token == tipToken then tipLabel.Visible = false end
    end)
end

MemeAnnounced.OnClientEvent:Connect(function(playerName: string, memeDisplay: string, memeId: string, rarity: string, invented: boolean?, tip: string?)
    if tip then showTip(tip) end
    if invented then
        bannerLabel.Text = "✨ ¡" .. playerName .. " HA INVENTADO A " .. memeDisplay .. "! ✨\n[MEME NUEVO · " .. (rarity or "MEME") .. "]"
    else
        bannerLabel.Text = "🔥 ¡" .. playerName .. " INVOCÓ A " .. memeDisplay .. "! 🔥\n[" .. (rarity or "MEME") .. "]"
    end
    bannerFrame.Visible = true
    
    TweenService:Create(bannerFrame, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Size = UDim2.new(0, 680, 0, 95)
    }):Play()

    task.delay(4, function()
        if bannerFrame then
            bannerFrame.Visible = false
            bannerFrame.Size = UDim2.new(0, 650, 0, 85)
        end
    end)
end)

-- Barra de Salud
PlayerDamaged.OnClientEvent:Connect(function(currentHp: number, maxHp: number, damage: number, sourceName: string)
    local ratio = math.clamp(currentHp / maxHp, 0, 1)
    local targetColor = Color3.fromRGB(46, 204, 113)
    if ratio < 0.3 then targetColor = Color3.fromRGB(231, 76, 60)
    elseif ratio < 0.6 then targetColor = Color3.fromRGB(241, 196, 15) end

    TweenService:Create(healthFill, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = UDim2.new(ratio, -8, 1, -8),
        BackgroundColor3 = targetColor
    }):Play()

    healthLabel.Text = math.floor(currentHp) .. " / " .. maxHp .. " HP"
end)

PowerUpCollected.OnClientEvent:Connect(function(powerUpName: string, duration: number)
    showToast("✨ ¡POWER-UP: " .. powerUpName:upper() .. "! (" .. duration .. "s)", Color3.fromRGB(50, 255, 150))
    end)

ArenaEventTriggered.OnClientEvent:Connect(function(eventName: string, description: string, duration: number)
    showToast("⚡ ¡EVENTO: " .. eventName:upper() .. "! " .. description, Color3.fromRGB(255, 100, 220))
end)

PlaySoundEffect.OnClientEvent:Connect(function(soundName: string)
    local sId = AudioCatalog[soundName]
    if sId then playSound(sId, 0.7) end
end)

-- Themed Map Intro Banner & Shared Ambient Animator
local RunService = game:GetService("RunService")
local mapBannerFrame = Instance.new("Frame")
mapBannerFrame.Name = "MapBannerFrame"
mapBannerFrame.Size = UDim2.new(0.42, 0, 0.14, 0)
mapBannerFrame.Position = UDim2.new(0.29, 0, 0.13, 0)
mapBannerFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 28)
mapBannerFrame.BackgroundTransparency = 0.12
mapBannerFrame.Visible = false
mapBannerFrame.ZIndex = 20
mapBannerFrame.Parent = symUi
local mbCorner = Instance.new("UICorner"); mbCorner.CornerRadius = UDim.new(0, 14); mbCorner.Parent = mapBannerFrame
local mbStroke = Instance.new("UIStroke"); mbStroke.Thickness = 3; mbStroke.Color = Color3.fromRGB(255, 200, 60); mbStroke.Parent = mapBannerFrame
local mbTitle = Instance.new("TextLabel")
mbTitle.Size = UDim2.new(0.94, 0, 0.56, 0)
mbTitle.Position = UDim2.new(0.03, 0, 0.08, 0)
mbTitle.BackgroundTransparency = 1
mbTitle.Font = Enum.Font.GothamBlack
mbTitle.TextScaled = true
mbTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
mbTitle.ZIndex = 21
mbTitle.Parent = mapBannerFrame
local mbSub = Instance.new("TextLabel")
mbSub.Size = UDim2.new(0.94, 0, 0.3, 0)
mbSub.Position = UDim2.new(0.03, 0, 0.64, 0)
mbSub.BackgroundTransparency = 1
mbSub.Font = Enum.Font.GothamBold
mbSub.TextScaled = true
mbSub.TextColor3 = Color3.fromRGB(200, 210, 230)
mbSub.ZIndex = 21
mbSub.Parent = mapBannerFrame

local mapBannerToken = 0
local function showMapIntroBanner()
	local mapName = SYM:GetAttribute("CurrentMapName")
	local cfg = if type(mapName) == "string" then MapCatalog.GetByName(mapName) else nil
	if not cfg then return end
	mapBannerToken += 1
	local token = mapBannerToken
	mbTitle.Text = cfg.icon .. " " .. string.upper(cfg.name)
	mbTitle.TextColor3 = cfg.accentColor
	mbSub.Text = cfg.theme
	mbStroke.Color = cfg.accentColor
	mapBannerFrame.Visible = true
	playSound(AudioCatalog.SummonAnnounce, 0.5)
	task.delay(2.8, function()
		if mapBannerToken == token and mapBannerFrame then
			mapBannerFrame.Visible = false
		end
	end)
end

-- Shared 60fps ambient animator for ActiveMapEnvironment tagged parts/models
local ambientBaseY: { [Instance]: number } = {}
-- Solo se recorren las piezas animadas (unas pocas por mapa), no el mapa entero en cada frame
local animated: { Instance } = {}
local cachedEnv: Instance? = nil
local envConn: RBXScriptConnection? = nil
local function isAnimated(d: Instance): boolean
	return (d:IsA("BasePart") or d:IsA("Model"))
		and (d:GetAttribute("SYM_SpinSpeed") ~= nil or d:GetAttribute("SYM_BobAmp") ~= nil)
end
local function watchEnv(env: Instance?)
	cachedEnv = env
	table.clear(animated)
	table.clear(ambientBaseY)
	if envConn then envConn:Disconnect() envConn = nil end
	if not env then return end
	for _, d in ipairs(env:GetDescendants()) do
		if isAnimated(d) then table.insert(animated, d) end
	end
	-- con streaming las piezas llegan poco a poco
	envConn = env.DescendantAdded:Connect(function(d)
		if isAnimated(d) then table.insert(animated, d) end
	end)
end
RunService.Heartbeat:Connect(function(dt)
	local symMap = workspace:FindFirstChild("SYM_Map")
	local env = symMap and symMap:FindFirstChild("ActiveMapEnvironment")
	if env ~= cachedEnv then watchEnv(env) end
	if not env then return end
	local t = os.clock()
	for i = #animated, 1, -1 do
		local d = animated[i]
		if not d:IsDescendantOf(env) then
			table.remove(animated, i)
			ambientBaseY[d] = nil
			continue
		end
		local spin = d:GetAttribute("SYM_SpinSpeed")
		local bob = d:GetAttribute("SYM_BobAmp")
		if d:IsA("BasePart") and (spin or bob) then
			if bob and not ambientBaseY[d] then
				ambientBaseY[d] = d.Position.Y
			end
			local cf = d.CFrame
			if type(spin) == "number" then
				cf = cf * CFrame.Angles(0, spin * dt, 0)
			end
			if type(bob) == "number" and ambientBaseY[d] then
				local newY = ambientBaseY[d] + math.sin(t * 2.0 + d.Position.X * 0.1) * bob
				cf = CFrame.new(cf.Position.X, newY, cf.Position.Z) * cf.Rotation
			end
			d.CFrame = cf
		elseif d:IsA("Model") and (spin or bob) then
			local piv = d:GetPivot()
			if bob and not ambientBaseY[d] then
				ambientBaseY[d] = piv.Position.Y
			end
			local cf = piv
			if type(spin) == "number" then
				cf = cf * CFrame.Angles(0, spin * dt, 0)
			end
			if type(bob) == "number" and ambientBaseY[d] then
				local newY = ambientBaseY[d] + math.sin(t * 1.6 + piv.Position.X * 0.05) * bob
				cf = CFrame.new(cf.Position.X, newY, cf.Position.Z) * cf.Rotation
			end
			d:PivotTo(cf)
		end
	end
end)

RoundStateChanged.OnClientEvent:Connect(function(state: string, timer: number, message: string, outcome: string?)

    if state == "Starting" then
		topBar.Visible = true
		healthContainer.Visible = true
		statusLabel.Text = message
		statusLabel.TextColor3 = Color3.fromRGB(255, 225, 90)
		showMapIntroBanner()

	elseif state == "Waiting" then
        -- de vuelta al hub: ocultar barra de ronda y vida, vuelve la música del lobby
        topBar.Visible = false
        healthContainer.Visible = false
        promptFrame.Visible = false
        if inputBox:IsFocused() then inputBox:ReleaseFocus() end
        winnerFrame.Visible = false
        bossBarFrame.Visible = false
        statusLabel.Text = message
        statusLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
        switchBgm(AudioCatalog.LobbyPlaylist)

    elseif state == "Prompt" then
        topBar.Visible = true
        healthContainer.Visible = true
        statusLabel.Text = message .. " (" .. timer .. "s)"
        statusLabel.TextColor3 = Color3.fromRGB(255, 215, 60)

    elseif state == "Chaos" then
        promptFrame.Visible = false
        if inputBox:IsFocused() then inputBox:ReleaseFocus() end
        winnerFrame.Visible = false
        statusLabel.Text = "⚡ " .. message .. " [" .. timer .. "s]"
        statusLabel.TextColor3 = Color3.fromRGB(255, 80, 80)
        switchBgm(AudioCatalog.ArenaPlaylist)

    elseif state == "Results" then
        promptFrame.Visible = false
        if inputBox:IsFocused() then inputBox:ReleaseFocus() end
        local style = RESULT_STYLES[outcome or "wipe"] or RESULT_STYLES.wipe
        statusLabel.Text = style.status .. message
        statusLabel.TextColor3 = style.color
        winnerTitleLabel.Text = style.title
        winnerTitleLabel.TextColor3 = style.color
        winnerSubtitleLabel.Text = style.subtitle
        winnerStroke.Color = style.color
        winnerNameLabel.Text = message
        winnerFrame.Visible = true
        if outcome ~= "wipe" then
            switchBgm(AudioCatalog.WinMusic)
        end
    else
        statusLabel.Text = message
        statusLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    end
end)

switchBgm(AudioCatalog.LobbyPlaylist)
