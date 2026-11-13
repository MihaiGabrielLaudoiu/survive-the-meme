--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local SYM = ReplicatedStorage:WaitForChild("SYM")
local Config = require(SYM:WaitForChild("Config"))
local MapCatalog = require(SYM:WaitForChild("MapCatalog"))
local Events = SYM:WaitForChild("Events")

local DesignModeAction = Events:WaitForChild("DesignModeAction") :: RemoteEvent
local DesignModeState = Events:WaitForChild("DesignModeState") :: RemoteEvent

local PlayerService = require(script.Parent:WaitForChild("PlayerService"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))

local PREVIEW_ORIGIN = Vector3.new(0, 0, 2200)
local lastActionTime: { [Player]: number } = {}
local activePreviewMap: string? = nil

local function isAuthorized(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then
		return true
	end
	return false
end

local function clearPreviewFolder()
	local old = Workspace:FindFirstChild("SYM_DesignMapPreview")
	if old then old:Destroy() end
	activePreviewMap = nil
end

local function loadPreviewMap(mapName: string): any
	local cfg = MapCatalog.GetByName(mapName) or MapCatalog.Maps[1]
	clearPreviewFolder()

	local previewFolder = Instance.new("Folder")
	previewFolder.Name = "SYM_DesignMapPreview"
	previewFolder.Parent = Workspace

	-- Plataforma base jugable bajo la vista previa
	local baseFloor = Instance.new("Part")
	baseFloor.Name = "PreviewArenaBase"
	baseFloor.Shape = Enum.PartType.Cylinder
	baseFloor.Size = Vector3.new(2, 200, 200)
	baseFloor.CFrame = CFrame.new(PREVIEW_ORIGIN + Vector3.new(0, -1, 0)) * CFrame.Angles(0, 0, math.rad(90))
	baseFloor.Color = Color3.fromRGB(45, 48, 60)
	baseFloor.Material = Enum.Material.SmoothPlastic
	baseFloor.Anchored = true
	baseFloor.Parent = previewFolder

	local storageMaps = ServerStorage:WaitForChild("SYM"):WaitForChild("Maps")
	local src = storageMaps:FindFirstChild(cfg.modelName)
	if src then
		local clone = src:Clone()
		clone.Name = "MapContent"
		-- Desplazar todas las BaseParts al PREVIEW_ORIGIN conservando su offset relativo
		for _, desc in ipairs(clone:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.CFrame = desc.CFrame + PREVIEW_ORIGIN
				desc.Anchored = true
			elseif desc:IsA("LuaSourceContainer") then
				desc:Destroy()
			end
		end
		clone.Parent = previewFolder
	end

	activePreviewMap = cfg.name
	return cfg
end

local function teleportPlayer(player: Player, targetCFrame: CFrame)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		hrp.CFrame = targetCFrame
		hrp.AssemblyLinearVelocity = Vector3.zero
	end
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 24
		hum.JumpHeight = 9
	end
end

local function findPlazaPedestal(memeId: string): Model?
	local hub = Workspace:FindFirstChild("SYM_Map") and Workspace.SYM_Map:FindFirstChild("Hub")
	local plaza = hub and hub:FindFirstChild("PlazaExpansion")
	local exhibits = plaza and plaza:FindFirstChild("DynamicExhibits")
	if not exhibits then return nil end
	local targetName = "Pedestal_" .. memeId
	for _, desc in ipairs(exhibits:GetDescendants()) do
		if desc:IsA("Model") and desc.Name == targetName then
			return desc
		end
	end
	return nil
end

local function anyPlayerInPreview(): boolean
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("SYM_DesignMode") and p:GetAttribute("SYM_DesignZone") == "MapPreview" then
			return true
		end
	end
	return false
end

DesignModeAction.OnServerEvent:Connect(function(player: Player, action: any, payload: any)
	if not isAuthorized(player) then return end
	if typeof(action) ~= "string" then return end

	local now = os.clock()
	if lastActionTime[player] and (now - lastActionTime[player]) < 0.25 then return end
	lastActionTime[player] = now

	if action == "RequestAuth" then
		if isAuthorized(player) then
			DesignModeState:FireClient(player, "Authorized", true)
		end
		return
	end

	if action == "EnterDesignMode" or action == "GoToPlaza" then
		player:SetAttribute("SYM_DesignMode", true)
		player:SetAttribute("SYM_DesignZone", "Plaza")
		PlayerService.EliminatePlayer(player)
		DamageService.SetInvulnerable(player, 99999)

		local cf = CFrame.new(265, 7, 1100)
		teleportPlayer(player, cf)
		DesignModeState:FireClient(player, "EnteredPlaza", { active = true })

		elseif action == "TeleportToGalleryMap" then
		if typeof(payload) ~= "string" then return end
		player:SetAttribute("SYM_DesignMode", true)
		player:SetAttribute("SYM_DesignZone", "GalleryMap")
		PlayerService.EliminatePlayer(player)
		DamageService.SetInvulnerable(player, 99999)

		local cfg = MapCatalog.GetByName(payload) or MapCatalog.Maps[1]
		local gal = Workspace:FindFirstChild("SYM_MapGallery")
		local targetModel: Instance? = nil
		if gal then
			for _, ch in ipairs(gal:GetChildren()) do
				if string.find(ch.Name, cfg.modelName, 1, true) then
					targetModel = ch
					break
				end
			end
		end

		local center = PREVIEW_ORIGIN
		if targetModel then
			local lbl = targetModel:FindFirstChild("GalleryLabel")
			if lbl and lbl:IsA("BasePart") then
				center = Vector3.new(lbl.Position.X, 0, lbl.Position.Z)
			elseif targetModel:IsA("Model") then
				local cf = targetModel:GetBoundingBox()
				center = Vector3.new(cf.Position.X, 0, cf.Position.Z)
			end
		end

		teleportPlayer(player, CFrame.lookAt(center + Vector3.new(0, 8, 55), center + Vector3.new(0, 8, 0)))
		DesignModeState:FireClient(player, "MapLoaded", {
			name = cfg.name,
			theme = cfg.theme,
			description = cfg.description,
			clockTime = cfg.clockTime,
			fogEnd = cfg.fogEnd,
			fogColor = cfg.fogColor,
			ambient = cfg.ambient,
			outdoorAmbient = cfg.outdoorAmbient,
		})

	elseif action == "SetDesignSpeed" then
		if not player:GetAttribute("SYM_DesignMode") then return end
		if typeof(payload) ~= "number" then return end
		local speed = math.clamp(payload, 16, 100)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.WalkSpeed = speed
		end

	elseif action == "PreviewMap" then
		if typeof(payload) ~= "string" then return end
		player:SetAttribute("SYM_DesignMode", true)
		player:SetAttribute("SYM_DesignZone", "MapPreview")
		PlayerService.EliminatePlayer(player)
		DamageService.SetInvulnerable(player, 99999)

		local cfg = loadPreviewMap(payload)
		teleportPlayer(player, CFrame.new(PREVIEW_ORIGIN + Vector3.new(0, 6, 35), PREVIEW_ORIGIN + Vector3.new(0, 6, 0)))
		DesignModeState:FireClient(player, "MapLoaded", {
			name = cfg.name,
			theme = cfg.theme,
			description = cfg.description,
			clockTime = cfg.clockTime,
			fogEnd = cfg.fogEnd,
			fogColor = cfg.fogColor,
			ambient = cfg.ambient,
			outdoorAmbient = cfg.outdoorAmbient,
		})

	elseif action == "TeleportToPedestal" then
		if typeof(payload) ~= "string" then return end
		if not player:GetAttribute("SYM_DesignMode") then return end
		player:SetAttribute("SYM_DesignZone", "Plaza")
		local ped = findPlazaPedestal(payload)
		if ped and ped.PrimaryPart then
			local pPos = ped.PrimaryPart.Position
			local standPos = pPos + Vector3.new(0, 4, 11)
			teleportPlayer(player, CFrame.lookAt(standPos, pPos + Vector3.new(0, 4, 0)))
		end

	elseif action == "ExitDesignMode" then
		player:SetAttribute("SYM_DesignMode", nil)
		player:SetAttribute("SYM_DesignZone", nil)
		DamageService.ResetHealth(player)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.WalkSpeed = 16
			hum.JumpHeight = 7.2
		end
		local map = Workspace:FindFirstChild("SYM_Map")
		local lobby = map and map:FindFirstChild("Lobby")
		local sp = lobby and lobby:FindFirstChild("LobbySpawnPoint") :: BasePart?
		local cf = if sp then CFrame.new(sp.Position + Vector3.new(0, 4, 0)) else CFrame.new(0, Config.LobbySpawnY + 4, 0)
		teleportPlayer(player, cf)
		if not anyPlayerInPreview() then
			clearPreviewFolder()
		end
		DesignModeState:FireClient(player, "Exited", { active = false })
	end
end)

Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("SYM_DesignMode", nil)
	player:SetAttribute("SYM_DesignZone", nil)
	if isAuthorized(player) then
		task.defer(function()
			DesignModeState:FireClient(player, "Authorized", true)
		end)
	end
end)

for _, p in ipairs(Players:GetPlayers()) do
	if isAuthorized(p) then
		DesignModeState:FireClient(p, "Authorized", true)
	end
end

Players.PlayerRemoving:Connect(function(player)
	lastActionTime[player] = nil
	task.defer(function()
		if not anyPlayerInPreview() then
			clearPreviewFolder()
		end
	end)
end)
