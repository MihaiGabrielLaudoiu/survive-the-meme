--!strict
local RunService = game:GetService("RunService")

local mapFolder = workspace:WaitForChild("SYM_Map")
local arena = mapFolder:WaitForChild("Arena")

-- 1. Parkour Towers (bouncers hacia las esquinas)
local towerTargets: { [string]: Vector3 } = {
	ParkourTower_1 = Vector3.new(90, 70, 90),
	ParkourTower_2 = Vector3.new(-90, 70, 90),
	ParkourTower_3 = Vector3.new(90, 70, -90),
	ParkourTower_4 = Vector3.new(-90, 70, -90),
}

-- claves débiles: los personajes destruidos no se quedan retenidos en memoria
local towerDebounce: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
for towerName, target in pairs(towerTargets) do
	local tower = arena:FindFirstChild(towerName)
	local bouncer = tower and tower:FindFirstChild("Part")
	if bouncer and bouncer:IsA("BasePart") then
		bouncer.Touched:Connect(function(hit)
			local char = hit.Parent
			if not char or not char:IsA("Model") then return end
			local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not hrp then return end
			local now = os.clock()
			if towerDebounce[char] and (now - towerDebounce[char]) < 1.0 then return end
			towerDebounce[char] = now
			hrp.AssemblyLinearVelocity = Vector3.new((target.X - hrp.Position.X) * 1.2, 75, (target.Z - hrp.Position.Z) * 1.2)
		end)
	end
end

-- 2. Speed Strips
local stripDirs: { [string]: Vector3 } = {
	SpeedStrip_1 = Vector3.new(0, 0, -1),
	SpeedStrip_2 = Vector3.new(0, 0, 1),
	SpeedStrip_3 = Vector3.new(-1, 0, 0),
	SpeedStrip_4 = Vector3.new(1, 0, 0),
}
local stripDebounce: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
for stripName, dir in pairs(stripDirs) do
	local strip = arena:FindFirstChild(stripName)
	if strip and strip:IsA("BasePart") then
		strip.Touched:Connect(function(hit)
			local char = hit.Parent
			if not char or not char:IsA("Model") then return end
			local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not hrp then return end
			local now = os.clock()
			if stripDebounce[char] and (now - stripDebounce[char]) < 0.25 then return end
			stripDebounce[char] = now
			hrp.AssemblyLinearVelocity = dir * 80 + Vector3.new(0, 15, 0)
		end)
	end
end

-- 3. Sweeper Arm
local arm = arena:FindFirstChild("SweeperArm")
if arm and arm:IsA("BasePart") then
	local angle = 0
	local armDebounce: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
	RunService.Heartbeat:Connect(function(dt)
		angle += dt * 1.8
		arm.CFrame = CFrame.new(0, 2, 0) * CFrame.Angles(0, angle, 0)
	end)
	arm.Touched:Connect(function(hit)
		local char = hit.Parent
		if not char or not char:IsA("Model") then return end
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then return end
		local now = os.clock()
		if armDebounce[char] and (now - armDebounce[char]) < 0.4 then return end
		armDebounce[char] = now
		local delta = hrp.Position - Vector3.new(0, 2, 0)
		local flat = if delta.Magnitude > 0.001 then delta.Unit else Vector3.new(1, 0, 0)
		local dir = (flat + Vector3.new(0, 0.6, 0)).Unit
		hrp.AssemblyLinearVelocity = dir * 75
	end)
end
