--!strict
-- Robux (pases y productos) y códigos de regalo. Único dueño de MarketplaceService.ProcessReceipt.
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SYM = ReplicatedStorage:WaitForChild("SYM")
local Events = SYM:WaitForChild("Events")
local Monetization = require(SYM:WaitForChild("Monetization"))
local RedeemCode = Events:WaitForChild("RedeemCode") :: RemoteFunction
local PlaySoundEffect = Events:WaitForChild("PlaySoundEffect") :: RemoteEvent

local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local PlayerService = require(script.Parent:WaitForChild("PlayerService"))

-- Códigos de regalo: en el servidor para que no se puedan leer desde el cliente
local CODES: { [string]: number } = {
	BIENVENIDO = 250,
	SIUU = 150,
	MEMES = 150,
}

------------------------------------------------------------------ pases
local function applyPass(player: Player, item: Monetization.Item)
	player:SetAttribute("SYM_Pass_" .. item.key, true)
	if item.key == "VIP" then
		local function tag(char: Model)
			local head = char:WaitForChild("Head", 5)
			if not head or head:FindFirstChild("SYM_VIP") then return end
			local bb = Instance.new("BillboardGui")
			bb.Name = "SYM_VIP"
			bb.Size = UDim2.fromOffset(70, 26)
			bb.StudsOffset = Vector3.new(0, 3.4, 0)
			bb.AlwaysOnTop = true
			bb.Parent = head
			local t = Instance.new("TextLabel")
			t.Size = UDim2.fromScale(1, 1)
			t.BackgroundColor3 = Color3.fromRGB(255, 200, 40)
			t.Text = "👑 VIP"
			t.Font = Enum.Font.FredokaOne
			t.TextScaled = true
			t.TextColor3 = Color3.fromRGB(60, 35, 10)
			t.Parent = bb
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.4, 0)
			c.Parent = t
		end
		if player.Character then task.spawn(tag, player.Character) end
		player.CharacterAdded:Connect(tag)
	end
end

local function checkPasses(player: Player)
	for _, item in ipairs(Monetization.Passes) do
		if item.id ~= 0 then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, item.id)
			if ok and owns then
				applyPass(player, item)
			end
		end
	end
end

Players.PlayerAdded:Connect(checkPasses)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(checkPasses, p)
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
	if not purchased then return end
	local item = Monetization.Find(Monetization.Passes, "id", passId)
	if item then
		applyPass(player, item)
		PlaySoundEffect:FireClient(player, "PowerUp")
	end
end)

------------------------------------------------------------------ productos
local receipts: any = nil
pcall(function()
	receipts = DataStoreService:GetDataStore("SYM_Receipts_v1")
end)

-- Entrega el producto; devuelve false si no se pudo (Roblox reintentará)
local function grant(player: Player, item: Monetization.Item): boolean
	-- Las compras hechas fuera del juego llegan al entrar, antes de cargar los datos: esperar
	if not ProgressionService.IsReady(player) and not RunService:IsStudio() then
		return false
	end
	if item.coins then
		ProgressionService.AddCoins(player, item.coins)
	elseif item.key == "Revive" then
		-- Si la ronda ya acabó no hay a qué volver: se compensa con monedas
		if not (SYM:GetAttribute("RoundActive") and PlayerService.Revive(player)) then
			ProgressionService.AddCoins(player, 300)
		end
	elseif item.key == "NextInvoker" then
		PlayerService.AddPriorityInvoker(player)
	else
		return false
	end
	PlaySoundEffect:FireClient(player, "PowerUp")
	return true
end

-- Compras ya entregadas en este servidor: si falla el registro y Roblox repite la llamada, no se entrega dos veces
local grantedHere: { [string]: boolean } = {}

MarketplaceService.ProcessReceipt = function(info): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local item = Monetization.Find(Monetization.Products, "id", info.ProductId)
	if not player or not item then
		if player then warn("SYM: compra de un producto desconocido o sin id: " .. tostring(info.ProductId)) end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Las compras de prueba de Studio no tienen DataStore: allí se entrega sin registro
	local studio = RunService:IsStudio()
	if not receipts and not studio then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Una compra se entrega una sola vez aunque Roblox repita la llamada
	local key = "R_" .. info.PurchaseId
	if receipts then
		local ok, value = pcall(receipts.GetAsync, receipts, key)
		if not ok and not studio then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if ok and value == true then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end

	-- sin el perfil cargado no se puede entregar ni guardar nada (en Studio se deja probar sin DataStore)
	if not studio and not ProgressionService.IsReady(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	-- el recibo también vive dentro del perfil: si el DataStore de recibos falló, esto evita entregar dos veces
	if ProgressionService.HasReceipt(player, info.PurchaseId) then
		grantedHere[key] = true
	end

	if not grantedHere[key] then
		if not grant(player, item) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		grantedHere[key] = true
		ProgressionService.MarkReceipt(player, info.PurchaseId)
	end
	-- el perfil (con lo entregado) se guarda ANTES de dar la compra por buena; si falla, Roblox reintenta
	-- y grantedHere evita entregarla dos veces en este servidor
	if not studio and not ProgressionService.SavePlayer(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Marcar la compra como entregada (con reintentos)
	local marked = false
	if receipts then
		for attempt = 1, 3 do
			marked = pcall(receipts.SetAsync, receipts, key, true)
			if marked then break end
			task.wait(attempt)
		end
	end
	if marked or studio then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

------------------------------------------------------------------ códigos
local lastRedeem: { [Player]: number } = {}

RedeemCode.OnServerInvoke = function(player: Player, raw: any): (boolean, string)
	if type(raw) ~= "string" or #raw > 24 then
		return false, "Código no válido"
	end
	local now = os.clock()
	if lastRedeem[player] and now - lastRedeem[player] < 1 then
		return false, "Espera un segundo"
	end
	lastRedeem[player] = now
	local code = string.upper((raw:gsub("%s", "")))
	local reward = CODES[code]
	if not reward then
		return false, "Ese código no existe"
	end
	local data = ProgressionService.GetData(player)
	if not data then
		return false, "Tus datos aún se están cargando"
	end
	if data.RedeemedCodes[code] then
		return false, "Ya canjeaste este código"
	end
	data.RedeemedCodes[code] = true
	ProgressionService.AwardCoins(player, reward, "Código " .. code)
	task.spawn(ProgressionService.SavePlayer, player)
	return true, "¡+" .. reward .. " monedas!"
end

Players.PlayerRemoving:Connect(function(player)
	lastRedeem[player] = nil
end)
