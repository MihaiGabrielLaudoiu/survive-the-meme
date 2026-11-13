--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local SYM = ReplicatedStorage:WaitForChild("SYM")
local MapCatalog = require(SYM:WaitForChild("MapCatalog"))
local MemeLibrary = require(SYM:WaitForChild("MemeLibrary"))
local Events = SYM:WaitForChild("Events")

local DesignModeAction = Events:WaitForChild("DesignModeAction") :: RemoteEvent
local DesignModeState = Events:WaitForChild("DesignModeState") :: RemoteEvent

local isAuthorized = false
local inDesignMode = false
local currentMapIndex = 1
local freeCamActive = false
local freeCamCFrame = CFrame.new()
local freeCamYaw, freeCamPitch = 0, 0
local inspectorConn: RBXScriptConnection? = nil

-- Guardar iluminación original para restaurar al salir
local savedLighting = {
	ClockTime = Lighting.ClockTime,
	FogEnd = Lighting.FogEnd,
	FogColor = Lighting.FogColor,
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
}

local function captureLighting()
	savedLighting.ClockTime = Lighting.ClockTime
	savedLighting.FogEnd = Lighting.FogEnd
	savedLighting.FogColor = Lighting.FogColor
	savedLighting.Ambient = Lighting.Ambient
	savedLighting.OutdoorAmbient = Lighting.OutdoorAmbient
end

local function restoreLighting()
	Lighting.ClockTime = savedLighting.ClockTime
	Lighting.FogEnd = savedLighting.FogEnd
	Lighting.FogColor = savedLighting.FogColor
	Lighting.Ambient = savedLighting.Ambient
	Lighting.OutdoorAmbient = savedLighting.OutdoorAmbient
end

-- Clasificación de categorías (sincronizada con la Plaza)
local ITALIAN_IDS = {
	tungtung = true, ballerina = true, tralalero = true, bombardiro = true,
	bombombini = true, trippitroppi = true, patapim = true, chimpanzini = true,
	cappuccino = true, lirili = true, frigocamelo = true, vacasaturno = true,
	trulimero = true, burbaloni = true, cocofanto = true, glorbo = true,
}
local CLASSIC_IDS = {
	cristiano = true, messi = true, shrek = true, rickroll = true,
	trollface = true, pepe = true, doge = true,
}
local ANIMAL_IDS = {
	nyancat = true, grumpycat = true, maxwell = true, bananacat = true, capybara = true,
}
local function getCategory(meme: any): string
	if meme.generated then return "Provisionales" end
	if ITALIAN_IDS[meme.id] then return "Italianos" end
	if CLASSIC_IDS[meme.id] then return "Clásicos" end
	if ANIMAL_IDS[meme.id] then return "Animales" end
	return "Virales"
end

-- ==========================================
-- CONSTRUCCIÓN DE UI DE MODO DISEÑO
-- ==========================================
local gui = Instance.new("ScreenGui")
gui.Name = "SYM_DesignModeUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local function addCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

-- Botón discreto de entrada abajo a la derecha (empieza cerrado para no interferir con la UI ni el Matchmaking)
local entryBtn = Instance.new("TextButton")
entryBtn.Name = "EntryDesignBtn"
entryBtn.Size = UDim2.new(0, 126, 0, 36)
entryBtn.Position = UDim2.new(1, -140, 1, -50)
entryBtn.BackgroundColor3 = Color3.fromRGB(27, 30, 54)
entryBtn.Text = "Diseño [F2]"
entryBtn.TextColor3 = Color3.fromRGB(255, 210, 63)
entryBtn.Font = Enum.Font.FredokaOne
entryBtn.TextSize = 15
entryBtn.Visible = false
entryBtn.Parent = gui
addCorner(entryBtn, 12)
addStroke(entryBtn, Color3.fromRGB(30, 20, 40), 3)

-- Barra superior en Modo Diseño
local topBar = Instance.new("Frame")
topBar.Name = "DesignTopBar"
topBar.Size = UDim2.new(0, 790, 0, 46)
topBar.Position = UDim2.new(0.5, -395, 0, 12)
topBar.BackgroundColor3 = Color3.fromRGB(20, 24, 36)
topBar.BackgroundTransparency = 0.1
topBar.Visible = false
topBar.Parent = gui
addCorner(topBar, 12)
addStroke(topBar, Color3.fromRGB(0, 220, 255), 2)

local topLayout = Instance.new("UIListLayout")
topLayout.FillDirection = Enum.FillDirection.Horizontal
topLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
topLayout.Padding = UDim.new(0, 8)
topLayout.Parent = topBar

local function makeTopBtn(text: string, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, 146, 0, 34)
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Font = Enum.Font.FredokaOne
	b.TextSize = 15
	b.Parent = topBar
	addCorner(b, 8)
	return b
end

local btnGallery = makeTopBtn("🗺️ Galería Mapas", Color3.fromRGB(41, 128, 185))
local btnPlaza = makeTopBtn("🏛️ MEME PLAZA", Color3.fromRGB(142, 68, 173))
local btnSpeed = makeTopBtn("⚡ Vel: x1 (24)", Color3.fromRGB(230, 126, 34))
local btnFreeCam = makeTopBtn("🎥 Cámara Libre", Color3.fromRGB(39, 174, 96))
local btnExit = makeTopBtn("🚪 Salir al Juego", Color3.fromRGB(192, 57, 43))

-- Barra flotante inferior cuando se está visitando un mapa
local mapNavBar = Instance.new("Frame")
mapNavBar.Name = "MapNavBar"
mapNavBar.Size = UDim2.new(0, 560, 0, 54)
mapNavBar.Position = UDim2.new(0.5, -280, 1, -72)
mapNavBar.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
mapNavBar.BackgroundTransparency = 0.12
mapNavBar.Visible = false
mapNavBar.Parent = gui
addCorner(mapNavBar, 12)
addStroke(mapNavBar, Color3.fromRGB(255, 215, 70), 2)

local mapNavTitle = Instance.new("TextLabel")
mapNavTitle.Size = UDim2.new(0, 250, 1, -8)
mapNavTitle.Position = UDim2.new(0.5, -125, 0, 4)
mapNavTitle.BackgroundTransparency = 1
mapNavTitle.Text = "Isla Tropical"
mapNavTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
mapNavTitle.Font = Enum.Font.FredokaOne
mapNavTitle.TextScaled = true
mapNavTitle.Parent = mapNavBar

local btnPrevMap = Instance.new("TextButton")
btnPrevMap.Size = UDim2.new(0, 95, 0, 36)
btnPrevMap.Position = UDim2.new(0, 10, 0.5, -18)
btnPrevMap.BackgroundColor3 = Color3.fromRGB(52, 73, 94)
btnPrevMap.Text = "◀ Anterior"
btnPrevMap.TextColor3 = Color3.fromRGB(255, 255, 255)
btnPrevMap.Font = Enum.Font.GothamBold
btnPrevMap.TextSize = 13
btnPrevMap.Parent = mapNavBar
addCorner(btnPrevMap, 8)

local btnNextMap = Instance.new("TextButton")
btnNextMap.Size = UDim2.new(0, 95, 0, 36)
btnNextMap.Position = UDim2.new(1, -150, 0.5, -18)
btnNextMap.BackgroundColor3 = Color3.fromRGB(52, 73, 94)
btnNextMap.Text = "Siguiente ▶"
btnNextMap.TextColor3 = Color3.fromRGB(255, 255, 255)
btnNextMap.Font = Enum.Font.GothamBold
btnNextMap.TextSize = 13
btnNextMap.Parent = mapNavBar
addCorner(btnNextMap, 8)

local btnBackGallery = Instance.new("TextButton")
btnBackGallery.Size = UDim2.new(0, 42, 0, 36)
btnBackGallery.Position = UDim2.new(1, -48, 0.5, -18)
btnBackGallery.BackgroundColor3 = Color3.fromRGB(41, 128, 185)
btnBackGallery.Text = "↩"
btnBackGallery.TextColor3 = Color3.fromRGB(255, 255, 255)
btnBackGallery.Font = Enum.Font.FredokaOne
btnBackGallery.TextSize = 20
btnBackGallery.Parent = mapNavBar
addCorner(btnBackGallery, 8)

-- ==========================================
-- PANEL GALERÍA DE MAPAS (10 MAPAS)
-- ==========================================
local galleryPanel = Instance.new("Frame")
galleryPanel.Name = "GalleryPanel"
galleryPanel.Size = UDim2.new(0.82, 0, 0.76, 0)
galleryPanel.Position = UDim2.new(0.09, 0, 0.14, 0)
galleryPanel.BackgroundColor3 = Color3.fromRGB(16, 18, 28)
galleryPanel.BackgroundTransparency = 0.05
galleryPanel.Visible = false
galleryPanel.Parent = gui
addCorner(galleryPanel, 16)
addStroke(galleryPanel, Color3.fromRGB(0, 220, 255), 2)

local galleryHeader = Instance.new("TextLabel")
galleryHeader.Size = UDim2.new(1, -60, 0, 44)
galleryHeader.Position = UDim2.new(0, 20, 0, 8)
galleryHeader.BackgroundTransparency = 1
galleryHeader.Text = "🗺️ GALERÍA DE MAPAS — 10 ESCENARIOS DE SOBREVIVE AL MEME"
galleryHeader.TextColor3 = Color3.fromRGB(255, 255, 255)
galleryHeader.Font = Enum.Font.FredokaOne
galleryHeader.TextXAlignment = Enum.TextXAlignment.Left
galleryHeader.TextScaled = true
galleryHeader.Parent = galleryPanel

local galleryClose = Instance.new("TextButton")
galleryClose.Size = UDim2.new(0, 36, 0, 36)
galleryClose.Position = UDim2.new(1, -46, 0, 10)
galleryClose.BackgroundColor3 = Color3.fromRGB(192, 57, 43)
galleryClose.Text = "✕"
galleryClose.TextColor3 = Color3.fromRGB(255, 255, 255)
galleryClose.Font = Enum.Font.FredokaOne
galleryClose.TextSize = 18
galleryClose.Parent = galleryPanel
addCorner(galleryClose, 8)

local galleryScroll = Instance.new("ScrollingFrame")
galleryScroll.Size = UDim2.new(1, -30, 1, -66)
galleryScroll.Position = UDim2.new(0, 15, 0, 56)
galleryScroll.BackgroundTransparency = 1
galleryScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
galleryScroll.ScrollBarThickness = 6
galleryScroll.Parent = galleryPanel

local galleryGrid = Instance.new("UIGridLayout")
galleryGrid.CellSize = UDim2.new(0, 240, 0, 175)
galleryGrid.CellPadding = UDim2.new(0, 14, 0, 14)
galleryGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
galleryGrid.Parent = galleryScroll

for idx, mapInfo in ipairs(MapCatalog.Maps) do
	local card = Instance.new("Frame")
	card.Name = "MapCard_" .. mapInfo.id
	card.BackgroundColor3 = Color3.fromRGB(28, 32, 48)
	card.Parent = galleryScroll
	addCorner(card, 12)
	addStroke(card, mapInfo.accentColor, 2)

	local banner = Instance.new("Frame")
	banner.Size = UDim2.new(1, 0, 0, 48)
	banner.BackgroundColor3 = mapInfo.accentColor
	banner.BackgroundTransparency = 0.25
	banner.Parent = card
	addCorner(banner, 10)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -12, 1, -6)
	title.Position = UDim2.new(0, 6, 0, 3)
	title.BackgroundTransparency = 1
	title.Text = mapInfo.icon .. " " .. mapInfo.name
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.Parent = banner

	local themeLbl = Instance.new("TextLabel")
	themeLbl.Size = UDim2.new(1, -16, 0, 22)
	themeLbl.Position = UDim2.new(0, 8, 0, 52)
	themeLbl.BackgroundTransparency = 1
	themeLbl.Text = "Temática: " .. mapInfo.theme
	themeLbl.TextColor3 = mapInfo.accentColor
	themeLbl.Font = Enum.Font.GothamBold
	themeLbl.TextXAlignment = Enum.TextXAlignment.Left
	themeLbl.TextScaled = true
	themeLbl.Parent = card

	local descLbl = Instance.new("TextLabel")
	descLbl.Size = UDim2.new(1, -16, 0, 50)
	descLbl.Position = UDim2.new(0, 8, 0, 76)
	descLbl.BackgroundTransparency = 1
	descLbl.Text = mapInfo.description
	descLbl.TextColor3 = Color3.fromRGB(210, 215, 230)
	descLbl.Font = Enum.Font.Gotham
	descLbl.TextWrapped = true
	descLbl.TextXAlignment = Enum.TextXAlignment.Left
	descLbl.TextYAlignment = Enum.TextYAlignment.Top
	descLbl.TextSize = 12
	descLbl.Parent = card

	local visitBtn = Instance.new("TextButton")
	visitBtn.Size = UDim2.new(1, -20, 0, 34)
	visitBtn.Position = UDim2.new(0, 10, 1, -42)
	visitBtn.BackgroundColor3 = mapInfo.accentColor
	visitBtn.Text = "🚀 Teletransportar"
	visitBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	visitBtn.Font = Enum.Font.FredokaOne
	visitBtn.TextSize = 14
	visitBtn.Parent = card
	addCorner(visitBtn, 8)

	visitBtn.MouseButton1Click:Connect(function()
		currentMapIndex = idx
		galleryPanel.Visible = false
		DesignModeAction:FireServer("TeleportToGalleryMap", mapInfo.name)
	end)
end

-- ==========================================
-- PANEL EXPLORADOR DE MEME PLAZA (82 PERSONAJES)
-- ==========================================
local plazaPanel = Instance.new("Frame")
plazaPanel.Name = "PlazaExplorerPanel"
plazaPanel.Size = UDim2.new(0, 310, 0.72, 0)
plazaPanel.Position = UDim2.new(0, 14, 0.14, 0)
plazaPanel.BackgroundColor3 = Color3.fromRGB(18, 20, 32)
plazaPanel.BackgroundTransparency = 0.08
plazaPanel.Visible = false
plazaPanel.Parent = gui
addCorner(plazaPanel, 14)
addStroke(plazaPanel, Color3.fromRGB(155, 89, 182), 2)

local plazaTitle = Instance.new("TextLabel")
plazaTitle.Size = UDim2.new(1, -20, 0, 34)
plazaTitle.Position = UDim2.new(0, 10, 0, 8)
plazaTitle.BackgroundTransparency = 1
plazaTitle.Text = "🏛️ MEME PLAZA (" .. #MemeLibrary.Memes .. ")"
plazaTitle.TextColor3 = Color3.fromRGB(255, 215, 70)
plazaTitle.Font = Enum.Font.FredokaOne
plazaTitle.TextScaled = true
plazaTitle.Parent = plazaPanel

local searchBox = Instance.new("TextBox")
searchBox.Size = UDim2.new(1, -20, 0, 30)
searchBox.Position = UDim2.new(0, 10, 0, 46)
searchBox.BackgroundColor3 = Color3.fromRGB(32, 36, 54)
searchBox.PlaceholderText = "🔍 Buscar meme o alias..."
searchBox.Text = ""
searchBox.TextColor3 = Color3.fromRGB(255, 255, 255)
searchBox.Font = Enum.Font.Gotham
searchBox.TextSize = 13
searchBox.ClearTextOnFocus = false
searchBox.Parent = plazaPanel
addCorner(searchBox, 8)

-- Filtros de categoría
local catFrame = Instance.new("Frame")
catFrame.Size = UDim2.new(1, -20, 0, 56)
catFrame.Position = UDim2.new(0, 10, 0, 82)
catFrame.BackgroundTransparency = 1
catFrame.Parent = plazaPanel

local catGrid = Instance.new("UIGridLayout")
catGrid.CellSize = UDim2.new(0, 92, 0, 24)
catGrid.CellPadding = UDim2.new(0, 4, 0, 4)
catGrid.Parent = catFrame

local selectedCat = "Todos"
local charScroll = Instance.new("ScrollingFrame")
charScroll.Size = UDim2.new(1, -20, 1, -150)
charScroll.Position = UDim2.new(0, 10, 0, 142)
charScroll.BackgroundTransparency = 1
charScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
charScroll.ScrollBarThickness = 5
charScroll.Parent = plazaPanel

local charListLayout = Instance.new("UIListLayout")
charListLayout.Padding = UDim.new(0, 6)
charListLayout.Parent = charScroll

-- Ficha Inspector 3D del personaje seleccionado (derecha)
local inspectorCard = Instance.new("Frame")
inspectorCard.Name = "InspectorCard"
inspectorCard.Size = UDim2.new(0, 290, 0, 250)
inspectorCard.Position = UDim2.new(1, -306, 1, -266)
inspectorCard.BackgroundColor3 = Color3.fromRGB(18, 20, 32)
inspectorCard.BackgroundTransparency = 0.08
inspectorCard.Visible = false
inspectorCard.Parent = gui
addCorner(inspectorCard, 14)
addStroke(inspectorCard, Color3.fromRGB(255, 215, 70), 2)

local inspName = Instance.new("TextLabel")
inspName.Size = UDim2.new(1, -44, 0, 32)
inspName.Position = UDim2.new(0, 12, 0, 8)
inspName.BackgroundTransparency = 1
inspName.TextColor3 = Color3.fromRGB(255, 255, 255)
inspName.Font = Enum.Font.FredokaOne
inspName.TextXAlignment = Enum.TextXAlignment.Left
inspName.TextScaled = true
inspName.Parent = inspectorCard

local inspClose = Instance.new("TextButton")
inspClose.Size = UDim2.new(0, 28, 0, 28)
inspClose.Position = UDim2.new(1, -36, 0, 8)
inspClose.BackgroundColor3 = Color3.fromRGB(192, 57, 43)
inspClose.Text = "✕"
inspClose.TextColor3 = Color3.fromRGB(255, 255, 255)
inspClose.Font = Enum.Font.FredokaOne
inspClose.TextSize = 14
inspClose.Parent = inspectorCard
addCorner(inspClose, 6)

local inspInfo = Instance.new("TextLabel")
inspInfo.Size = UDim2.new(1, -24, 0, 150)
inspInfo.Position = UDim2.new(0, 12, 0, 44)
inspInfo.BackgroundTransparency = 1
inspInfo.TextColor3 = Color3.fromRGB(225, 230, 240)
inspInfo.Font = Enum.Font.Gotham
inspInfo.TextSize = 13
inspInfo.TextWrapped = true
inspInfo.TextXAlignment = Enum.TextXAlignment.Left
inspInfo.TextYAlignment = Enum.TextYAlignment.Top
inspInfo.Parent = inspectorCard

local inspOrbitBtn = Instance.new("TextButton")
inspOrbitBtn.Size = UDim2.new(1, -24, 0, 34)
inspOrbitBtn.Position = UDim2.new(0, 12, 1, -44)
inspOrbitBtn.BackgroundColor3 = Color3.fromRGB(41, 128, 185)
inspOrbitBtn.Text = "👁️ Vista Orbital 3D"
inspOrbitBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
inspOrbitBtn.Font = Enum.Font.FredokaOne
inspOrbitBtn.TextSize = 14
inspOrbitBtn.Parent = inspectorCard
addCorner(inspOrbitBtn, 8)

local orbitingMemeId: string? = nil
local function stopOrbit()
	if inspectorConn then
		inspectorConn:Disconnect()
		inspectorConn = nil
	end
	orbitingMemeId = nil
	local cam = Workspace.CurrentCamera
	if cam and not freeCamActive then
		cam.CameraType = Enum.CameraType.Custom
	end
	inspOrbitBtn.Text = "👁️ Vista Orbital 3D"
end

inspClose.MouseButton1Click:Connect(function()
	stopOrbit()
	inspectorCard.Visible = false
end)

local function findPedestalModel(memeId: string): Model?
	local plaza = Workspace:FindFirstChild("SYM_MemePlaza")
	if not plaza then return nil end
	for _, d in ipairs(plaza:GetDescendants()) do
		if d:IsA("Model") and d:GetAttribute("SYM_PlazaId") == memeId then
			return d
		end
	end
	return nil
end

inspOrbitBtn.MouseButton1Click:Connect(function()
	if inspectorConn then
		stopOrbit()
		return
	end
	if not orbitingMemeId then return end
	local ped = findPedestalModel(orbitingMemeId)
	if not ped or not ped.PrimaryPart then return end
	local center = ped.PrimaryPart.Position + Vector3.new(0, 4.5, 0)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	cam.CameraType = Enum.CameraType.Scriptable
	local angle = 0
	inspOrbitBtn.Text = "⏹️ Detener Órbita"
	inspectorConn = RunService.RenderStepped:Connect(function(dt)
		angle += dt * 0.9
		local pos = center + Vector3.new(math.cos(angle) * 14, 4.5, math.sin(angle) * 14)
		cam.CFrame = CFrame.lookAt(pos, center)
	end)
end)

local function openInspector(meme: any)
	stopOrbit()
	orbitingMemeId = meme.id
	inspName.Text = meme.display
	local status = if meme.generated then "PROVISIONAL (Generado)" else "DEFINITIVO (Modelo 3D)"
	local aliases = table.concat(meme.aliases, ", ")
	inspInfo.Text = string.format(
		"Estado: %s\nCategoría: %s | Rareza: %s\nComportamiento: %s\n\n%s\n\nAlias: %s",
		status, getCategory(meme), meme.rarity, meme.behavior, meme.description or "", aliases
	)
	inspectorCard.Visible = true
end

local function rebuildCharList()
	for _, ch in ipairs(charScroll:GetChildren()) do
		if ch:IsA("TextButton") then ch:Destroy() end
	end
	local query = string.lower(searchBox.Text or "")
	for _, meme in ipairs(MemeLibrary.Memes) do
		local cat = getCategory(meme)
		if selectedCat ~= "Todos" and cat ~= selectedCat then continue end
		if query ~= "" then
			local hay = string.lower(meme.display .. " " .. table.concat(meme.aliases, " "))
			if not string.find(hay, query, 1, true) then continue end
		end

		local row = Instance.new("TextButton")
		row.Size = UDim2.new(1, -6, 0, 34)
		row.BackgroundColor3 = if meme.generated then Color3.fromRGB(48, 42, 26) else Color3.fromRGB(32, 38, 56)
		row.Text = (if meme.generated then "🧪 " else "⭐ ") .. meme.display
		row.TextColor3 = if meme.generated then Color3.fromRGB(255, 220, 90) else Color3.fromRGB(255, 255, 255)
		row.Font = Enum.Font.GothamBold
		row.TextSize = 12
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.Parent = charScroll
		addCorner(row, 6)

		row.MouseButton1Click:Connect(function()
			DesignModeAction:FireServer("TeleportToPedestal", meme.id)
			openInspector(meme)
		end)
	end
end

for _, catName in ipairs({ "Todos", "Italianos", "Clásicos", "Animales", "Virales" }) do
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = Color3.fromRGB(45, 52, 75)
	b.Text = catName
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.Parent = catFrame
	addCorner(b, 6)
	b.MouseButton1Click:Connect(function()
		selectedCat = catName
		rebuildCharList()
	end)
end
searchBox:GetPropertyChangedSignal("Text"):Connect(rebuildCharList)

-- ==========================================
-- CÁMARA LIBRE (WASD + Q/E + CLICK DERECHO)
-- ==========================================
local function setFreeCam(enabled: boolean)
	stopOrbit()
	freeCamActive = enabled
	local cam = Workspace.CurrentCamera
	if not cam then return end
	if enabled then
		freeCamCFrame = cam.CFrame
		local _, y, _ = freeCamCFrame:ToOrientation()
		freeCamYaw = y
		freeCamPitch = -0.2
		cam.CameraType = Enum.CameraType.Scriptable
		btnFreeCam.Text = "🎥 Cámara: ON"
		btnFreeCam.BackgroundColor3 = Color3.fromRGB(230, 126, 34)
	else
		cam.CameraType = Enum.CameraType.Custom
		btnFreeCam.Text = "🎥 Cámara Libre"
		btnFreeCam.BackgroundColor3 = Color3.fromRGB(39, 174, 96)
	end
end

RunService.RenderStepped:Connect(function(dt)
	-- 1. Cámara libre
	if freeCamActive then
		local cam = Workspace.CurrentCamera
		if cam then
			local delta = UserInputService:GetMouseDelta()
			if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
				freeCamYaw -= delta.X * 0.005
				freeCamPitch = math.clamp(freeCamPitch - delta.Y * 0.005, -1.4, 1.4)
			end
			local rot = CFrame.fromOrientation(freeCamPitch, freeCamYaw, 0)
			local move = Vector3.zero
			if UserInputService:IsKeyDown(Enum.KeyCode.W) then move += Vector3.new(0, 0, -1) end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) then move += Vector3.new(0, 0, 1) end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then move += Vector3.new(-1, 0, 0) end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then move += Vector3.new(1, 0, 0) end
			if UserInputService:IsKeyDown(Enum.KeyCode.E) then move += Vector3.new(0, 1, 0) end
			if UserInputService:IsKeyDown(Enum.KeyCode.Q) then move += Vector3.new(0, -1, 0) end
			local speed = if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then 120 else 55
			if move.Magnitude > 0 then
				freeCamCFrame = CFrame.new(freeCamCFrame.Position + (rot * move.Unit) * speed * dt) * rot
			else
				freeCamCFrame = CFrame.new(freeCamCFrame.Position) * rot
			end
			cam.CFrame = freeCamCFrame
		end
	end

	-- 2. Animación suave de exposición en MEME PLAZA (solo pedestales cercanos < 85 studs)
	if inDesignMode then
		local char = localPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local plaza = Workspace:FindFirstChild("SYM_MemePlaza")
		if hrp and plaza and (hrp.Position - Vector3.new(380, 0, 0)).Magnitude < 280 then
			for _, ped in ipairs(plaza:GetDescendants()) do
				if ped:IsA("Model") and ped.Name == "DisplayModel" and ped.PrimaryPart then
					if (ped.PrimaryPart.Position - hrp.Position).Magnitude < 75 then
						ped:PivotTo(ped:GetPivot() * CFrame.Angles(0, dt * 0.65, 0))
					end
				end
			end
		end
	end
end)

-- ==========================================
-- BOTONES Y EVENTOS DEL SERVIDOR
-- ==========================================
local function setGameUIVisible(visible: boolean)
	local gameUi = playerGui:FindFirstChild("SYM_UI")
	if gameUi and gameUi:IsA("ScreenGui") then
		gameUi.Enabled = visible
	end
end

entryBtn.MouseButton1Click:Connect(function()
	captureLighting()
	DesignModeAction:FireServer("EnterDesignMode")
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or not isAuthorized then return end
	if input.KeyCode == Enum.KeyCode.F2 then
		if inDesignMode then
			stopOrbit()
			setFreeCam(false)
			galleryPanel.Visible = false
			plazaPanel.Visible = false
			inspectorCard.Visible = false
			mapNavBar.Visible = false
			restoreLighting()
			DesignModeAction:FireServer("ExitDesignMode")
		else
			captureLighting()
			DesignModeAction:FireServer("EnterDesignMode")
		end
	end
end)

btnGallery.MouseButton1Click:Connect(function()
	stopOrbit()
	setFreeCam(false)
	plazaPanel.Visible = false
	inspectorCard.Visible = false
	galleryPanel.Visible = not galleryPanel.Visible
end)

galleryClose.MouseButton1Click:Connect(function()
	galleryPanel.Visible = false
end)

btnPlaza.MouseButton1Click:Connect(function()
	stopOrbit()
	setFreeCam(false)
	galleryPanel.Visible = false
	mapNavBar.Visible = false
	restoreLighting()
	DesignModeAction:FireServer("GoToPlaza")
end)

local speedSteps = {
	{ speed = 24, label = "⚡ Vel: x1 (24)" },
	{ speed = 60, label = "⚡ Vel: x2.5 (60)" },
	{ speed = 100, label = "⚡ Vel: x4 (100)" },
}
local speedIdx = 1
btnSpeed.MouseButton1Click:Connect(function()
	speedIdx = (speedIdx % #speedSteps) + 1
	local step = speedSteps[speedIdx]
	btnSpeed.Text = step.label
	DesignModeAction:FireServer("SetDesignSpeed", step.speed)
end)

btnFreeCam.MouseButton1Click:Connect(function()
	setFreeCam(not freeCamActive)
end)

btnPrevMap.MouseButton1Click:Connect(function()
	currentMapIndex = ((currentMapIndex - 2) % #MapCatalog.Maps) + 1
	DesignModeAction:FireServer("TeleportToGalleryMap", MapCatalog.Maps[currentMapIndex].name)
end)

btnNextMap.MouseButton1Click:Connect(function()
	currentMapIndex = (currentMapIndex % #MapCatalog.Maps) + 1
	DesignModeAction:FireServer("TeleportToGalleryMap", MapCatalog.Maps[currentMapIndex].name)
end)

btnBackGallery.MouseButton1Click:Connect(function()
	stopOrbit()
	setFreeCam(false)
	mapNavBar.Visible = false
	galleryPanel.Visible = true
end)

btnExit.MouseButton1Click:Connect(function()
	stopOrbit()
	setFreeCam(false)
	galleryPanel.Visible = false
	plazaPanel.Visible = false
	inspectorCard.Visible = false
	mapNavBar.Visible = false
	restoreLighting()
	DesignModeAction:FireServer("ExitDesignMode")
end)

DesignModeState.OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "Authorized" then
		isAuthorized = true
		entryBtn.Visible = true
		rebuildCharList()
	elseif kind == "EnteredPlaza" then
		inDesignMode = true
		setGameUIVisible(false)
		entryBtn.Visible = false
		topBar.Visible = true
		mapNavBar.Visible = false
		plazaPanel.Visible = true
		restoreLighting()
	elseif kind == "MapLoaded" then
		inDesignMode = true
		setGameUIVisible(false)
		entryBtn.Visible = false
		topBar.Visible = true
		plazaPanel.Visible = false
		inspectorCard.Visible = false
		mapNavBar.Visible = true
		if type(data) == "table" then
			mapNavTitle.Text = tostring(data.name) .. " — " .. tostring(data.theme)
			Lighting.ClockTime = data.clockTime
			Lighting.FogEnd = data.fogEnd
			Lighting.FogColor = data.fogColor
			Lighting.Ambient = data.ambient
			Lighting.OutdoorAmbient = data.outdoorAmbient
		end
	elseif kind == "Exited" then
		inDesignMode = false
		setGameUIVisible(true)
		topBar.Visible = false
		galleryPanel.Visible = false
		plazaPanel.Visible = false
		inspectorCard.Visible = false
		mapNavBar.Visible = false
		if isAuthorized then entryBtn.Visible = true end
		restoreLighting()
	end
end)

DesignModeAction:FireServer("RequestAuth")
