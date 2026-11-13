--!strict
-- Tema visual unificado: "Arcade Cartoon Meme"
local UITheme = {}

UITheme.Colors = {
	Ink        = Color3.fromRGB(30, 20, 40),
	DarkBg     = Color3.fromRGB(27, 30, 54),
	DarkBg2    = Color3.fromRGB(41, 46, 82),
	LightPanel = Color3.fromRGB(255, 246, 229),
	CardBg     = Color3.fromRGB(255, 255, 255),
	Yellow     = Color3.fromRGB(255, 210, 63),
	YellowDark = Color3.fromRGB(205, 150, 20),
	Green      = Color3.fromRGB(56, 217, 107),
	GreenDark  = Color3.fromRGB(28, 155, 70),
	Blue       = Color3.fromRGB(56, 163, 255),
	BlueDark   = Color3.fromRGB(28, 110, 200),
	Coral      = Color3.fromRGB(255, 79, 121),
	CoralDark  = Color3.fromRGB(190, 35, 75),
	Purple     = Color3.fromRGB(155, 93, 229),
	PurpleDark = Color3.fromRGB(105, 50, 175),
	Orange     = Color3.fromRGB(255, 145, 45),
	White      = Color3.fromRGB(255, 255, 255),
	MutedText  = Color3.fromRGB(120, 105, 95),
	Disabled   = Color3.fromRGB(150, 150, 165),
}

UITheme.RarityColors = {
	["Comun"]      = Color3.fromRGB(165, 165, 175),
	["Poco Comun"] = Color3.fromRGB(70, 185, 95),
	["Raro"]       = Color3.fromRGB(60, 135, 245),
	["Epico"]      = Color3.fromRGB(165, 85, 245),
	["Legendario"] = Color3.fromRGB(245, 185, 45),
	["Mitico"]     = Color3.fromRGB(235, 70, 145),
	-- Variantes con tilde por compatibilidad
	["Común"]      = Color3.fromRGB(165, 165, 175),
	["Poco Común"] = Color3.fromRGB(70, 185, 95),
	["Épico"]      = Color3.fromRGB(165, 85, 245),
	["Mítico"]     = Color3.fromRGB(235, 70, 145),
}

UITheme.Fonts = {
	Display     = Enum.Font.FredokaOne,
	Body        = Enum.Font.GothamBold,
	BodyRegular = Enum.Font.GothamMedium,
}

UITheme.Radii = {
	Small  = 10,
	Medium = 14,
	Large  = 20,
	Pill   = 999,
}

UITheme.Strokes = {
	Thin   = 2,
	Normal = 3,
	Thick  = 4,
}

-- Preferencias de audio/efectos compartidas en cliente
local settingsChanged = Instance.new("BindableEvent")
UITheme.Settings = {
	MusicVolume = 0.15,
	SfxVolume   = 0.75,
	HighEffects = true,
	Muted       = false,
}

function UITheme.SetSetting(key: string, value: any)
	(UITheme.Settings :: any)[key] = value
	settingsChanged:Fire(key, value)
end

function UITheme.OnSettingChanged(fn: (key: string, value: any) -> ()): RBXScriptConnection
	return settingsChanged.Event:Connect(fn)
end

function UITheme.Darken(color: Color3, factor: number?): Color3
	local f = factor or 0.7
	return Color3.new(color.R * f, color.G * f, color.B * f)
end

return UITheme
