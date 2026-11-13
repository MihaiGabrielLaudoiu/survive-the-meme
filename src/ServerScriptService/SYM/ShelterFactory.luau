--!strict
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ShelterFactory = {}

function ShelterFactory.SpawnCasita(position: Vector3): Model
    local model = Instance.new("Model")
    model.Name = "SYM_CasitaDefensa"

    local size = Vector3.new(18, 14, 18)
    local pos = Vector3.new(position.X, 7, position.Z)

    -- Techo llamativo
    local roof = Instance.new("Part")
    roof.Name = "Roof"
    roof.Size = Vector3.new(20, 2, 20)
    roof.Position = pos + Vector3.new(0, 7, 0)
    roof.Anchored = true
    roof.Material = Enum.Material.SmoothPlastic
    roof.Color = Color3.fromRGB(255, 180, 0) -- Amarillo neón
    roof.Parent = model

    -- Paredes con puerta
    local function makeWall(wName, wSize, wPos, col)
        local w = Instance.new("Part")
        w.Name = wName
        w.Size = wSize
        w.Position = wPos
        w.Anchored = true
        w.Material = Enum.Material.SmoothPlastic
        w.Color = col or Color3.fromRGB(30, 35, 50)
        w.Parent = model
    end
    makeWall("WallBack", Vector3.new(18, 14, 1.5), pos + Vector3.new(0, 0, 8.5))
    makeWall("WallLeft", Vector3.new(1.5, 14, 18), pos + Vector3.new(-8.5, 0, 0))
    makeWall("WallRight", Vector3.new(1.5, 14, 18), pos + Vector3.new(8.5, 0, 0))
    makeWall("WallFrontL", Vector3.new(5.5, 14, 1.5), pos + Vector3.new(-6.25, 0, -8.5))
    makeWall("WallFrontR", Vector3.new(5.5, 14, 1.5), pos + Vector3.new(6.25, 0, -8.5))

    -- Zona Segura Interior (ForceField con curación)
    local safeZone = Instance.new("Part")
    safeZone.Name = "SafeZone"
    safeZone.Size = Vector3.new(15, 12, 15)
    safeZone.Position = pos
    safeZone.Anchored = true
    safeZone.CanCollide = false
    safeZone.Transparency = 0.82
    safeZone.Material = Enum.Material.ForceField
    safeZone.Color = Color3.fromRGB(0, 255, 180)
    safeZone.Parent = model

    -- Marcador Holográfico 3D en el techo
    local bb = Instance.new("BillboardGui")
    bb.Name = "HoloSign"
    bb.Size = UDim2.new(0, 220, 0, 60)
    bb.StudsOffset = Vector3.new(0, 4, 0)
    bb.AlwaysOnTop = true
    bb.Adornee = roof
    bb.Parent = roof

    local signLabel = Instance.new("TextLabel")
    signLabel.Size = UDim2.new(1, 0, 1, 0)
    signLabel.BackgroundTransparency = 1
    signLabel.Font = Enum.Font.FredokaOne
    signLabel.Text = "🏠 ¡REFUGIO SEGURO!"
    signLabel.TextColor3 = Color3.fromRGB(0, 255, 180)
    signLabel.TextScaled = true
    signLabel.Parent = bb

    -- Detección de entrada/salida y curación
    local insideChars: { [Model]: boolean } = {}
    safeZone.Touched:Connect(function(hit)
        local char = hit.Parent
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and not insideChars[char] then
            insideChars[char] = true
            char:SetAttribute("InSafeZone", true)
        end
    end)

    safeZone.TouchEnded:Connect(function(hit)
        local char = hit.Parent
        if insideChars[char] then
            insideChars[char] = nil
            char:SetAttribute("InSafeZone", false)
        end
    end)

    -- Ciclo de curación mientras estén dentro
    task.spawn(function()
        while model.Parent do
            task.wait(1)
            for char in pairs(insideChars) do
                local hum = char:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 and hum.Health < hum.MaxHealth then
                    hum.Health = math.min(hum.Health + 6, hum.MaxHealth)
                end
            end
        end
    end)

    model.Parent = workspace
    Debris:AddItem(model, 55) -- Se autodestruye en 55 segundos
    return model
end

return ShelterFactory
