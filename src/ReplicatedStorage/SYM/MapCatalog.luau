--!strict
export type MapInfo = {
	id: string,
	name: string,
	modelName: string,
	theme: string,
	description: string,
	icon: string,
	accentColor: Color3,
	clockTime: number,
	fogEnd: number,
	fogColor: Color3,
	ambient: Color3,
	outdoorAmbient: Color3,
}

local MapCatalog = {}

MapCatalog.Maps = {
	{
		id = "tropical",
		name = "Isla Tropical",
		modelName = "TropicalIsland",
		theme = "Playa y Palmeras",
		description = "Arena dorada rodeada de océano cristalino, palmeras y antorchas tiki.",
		icon = "🏝️",
		accentColor = Color3.fromRGB(46, 204, 113),
		clockTime = 14,
		fogEnd = 1200,
		fogColor = Color3.fromRGB(180, 220, 255),
		ambient = Color3.fromRGB(120, 120, 120),
		outdoorAmbient = Color3.fromRGB(140, 140, 140),
	},
	{
		id = "volcanic",
		name = "Isla Volcanica",
		modelName = "VolcanicIsland",
		theme = "Volcán y Lava",
		description = "Suelo de basalto oscuro, pilares de obsidiana y ríos de magma incandescente.",
		icon = "🌋",
		accentColor = Color3.fromRGB(231, 76, 60),
		clockTime = 18.5,
		fogEnd = 380,
		fogColor = Color3.fromRGB(70, 20, 10),
		ambient = Color3.fromRGB(160, 60, 30),
		outdoorAmbient = Color3.fromRGB(180, 50, 20),
	},
	{
		id = "memecity",
		name = "Ciudad de Memes",
		modelName = "MemeCity",
		theme = "Metrópolis Nocturna",
		description = "Calles de asfalto con rascacielos iluminados y ambiente urbano nocturno.",
		icon = "🏙️",
		accentColor = Color3.fromRGB(52, 152, 219),
		clockTime = 22,
		fogEnd = 650,
		fogColor = Color3.fromRGB(20, 20, 50),
		ambient = Color3.fromRGB(90, 90, 150),
		outdoorAmbient = Color3.fromRGB(80, 80, 130),
	},
	{
		id = "secretlab",
		name = "Laboratorio Secreto",
		modelName = "SecretLab",
		theme = "Ciencia y Contención",
		description = "Complejo subterráneo con cápsulas criogénicas, pasarelas metálicas y reactor central.",
		icon = "🧪",
		accentColor = Color3.fromRGB(0, 255, 200),
		clockTime = 2,
		fogEnd = 500,
		fogColor = Color3.fromRGB(10, 35, 40),
		ambient = Color3.fromRGB(70, 130, 130),
		outdoorAmbient = Color3.fromRGB(60, 110, 120),
	},
	{
		id = "desert",
		name = "Desierto",
		modelName = "Desert",
		theme = "Dunas y Pirámides",
		description = "Dunas doradas bajo un sol abrasador con pirámide escalonada, obeliscos y oasis.",
		icon = "🏜️",
		accentColor = Color3.fromRGB(241, 196, 15),
		clockTime = 13,
		fogEnd = 900,
		fogColor = Color3.fromRGB(255, 220, 155),
		ambient = Color3.fromRGB(165, 135, 90),
		outdoorAmbient = Color3.fromRGB(190, 155, 100),
	},
	{
		id = "space",
		name = "Espacio Exterior",
		modelName = "OuterSpace",
		theme = "Estación Cósmica",
		description = "Plataforma orbital entre asteroides flotantes, cristales cósmicos y anillos estelares.",
		icon = "🚀",
		accentColor = Color3.fromRGB(155, 89, 182),
		clockTime = 0,
		fogEnd = 1000,
		fogColor = Color3.fromRGB(8, 8, 25),
		ambient = Color3.fromRGB(85, 75, 140),
		outdoorAmbient = Color3.fromRGB(70, 65, 125),
	},
	{
		id = "candy",
		name = "Mundo de Dulces",
		modelName = "CandyWorld",
		theme = "Caramelos y Pastel",
		description = "Reino azucarado con bastones de caramelo gigantes, piruletas, galletas y glaseado.",
		icon = "🍭",
		accentColor = Color3.fromRGB(255, 120, 200),
		clockTime = 11,
		fogEnd = 1100,
		fogColor = Color3.fromRGB(255, 210, 235),
		ambient = Color3.fromRGB(170, 130, 155),
		outdoorAmbient = Color3.fromRGB(185, 145, 170),
	},
	{
		id = "medieval",
		name = "Reino Medieval",
		modelName = "MedievalKingdom",
		theme = "Fantasía y Castillo",
		description = "Fortaleza de piedra con torreones, estandartes reales, puente y cristales arcanos.",
		icon = "🏰",
		accentColor = Color3.fromRGB(230, 126, 34),
		clockTime = 17.2,
		fogEnd = 850,
		fogColor = Color3.fromRGB(220, 165, 120),
		ambient = Color3.fromRGB(130, 110, 95),
		outdoorAmbient = Color3.fromRGB(150, 125, 105),
	},
	{
		id = "futuristic",
		name = "Ciudad Futurista",
		modelName = "FuturisticCity",
		theme = "Cyberpunk Neón",
		description = "Metrópolis futurista con torres holográficas, autopistas de neón y puentes de energía.",
		icon = "🌆",
		accentColor = Color3.fromRGB(255, 40, 180),
		clockTime = 23,
		fogEnd = 550,
		fogColor = Color3.fromRGB(25, 10, 45),
		ambient = Color3.fromRGB(100, 65, 145),
		outdoorAmbient = Color3.fromRGB(90, 60, 140),
	},
	{
		id = "amusement",
		name = "Parque de Atracciones",
		modelName = "AmusementPark",
		theme = "Feria y Noria",
		description = "Feria festiva con noria gigante iluminada, carpa de circo, arcos de luz y atracciones.",
		icon = "🎡",
		accentColor = Color3.fromRGB(255, 200, 40),
		clockTime = 19.5,
		fogEnd = 750,
		fogColor = Color3.fromRGB(65, 50, 105),
		ambient = Color3.fromRGB(125, 110, 150),
		outdoorAmbient = Color3.fromRGB(135, 115, 155),
	},
} :: { MapInfo }

function MapCatalog.GetByName(name: string): MapInfo?
	for _, m in ipairs(MapCatalog.Maps) do
		if m.name == name or m.id == name or m.modelName == name then
			return m
		end
	end
	return nil
end

function MapCatalog.GetNames(): { string }
	local names = {}
	for _, m in ipairs(MapCatalog.Maps) do
		table.insert(names, m.name)
	end
	return names
end

return MapCatalog
