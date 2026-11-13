--!strict
local MemeLibrary = {}

export type RarityType = "Comun" | "Poco Comun" | "Raro" | "Epico" | "Legendario" | "Mitico"

export type Meme = {
	id: string,
	display: string,
	model: string,
	behavior: string,
	targetScale: number,
	speed: number,
	damage: number,
	knockback: number,
	attackRadius: number,
	rarity: RarityType,
	color: Color3,
	description: string,
	aliases: { string },
	tip: string?, -- instrucción de supervivencia que se muestra en grande al invocarlo
	generated: boolean?, -- sin modelo propio: lo construye MemeInventor
	traits: { string }?,
	hue: number?,
}

-- CONFIGURACIÓN DE RAREZAS
MemeLibrary.Rarities = {
	Comun = { Color = Color3.fromRGB(220, 220, 220), Weight = 35, Title = "COMÚN" },
	["Poco Comun"] = { Color = Color3.fromRGB(46, 204, 113), Weight = 25, Title = "POCO COMÚN" },
	Raro = { Color = Color3.fromRGB(52, 152, 219), Weight = 20, Title = "RARO" },
	Epico = { Color = Color3.fromRGB(155, 89, 182), Weight = 12, Title = "ÉPICO" },
	Legendario = { Color = Color3.fromRGB(241, 196, 15), Weight = 6, Title = "LEGENDARIO" },
	Mitico = { Color = Color3.fromRGB(231, 76, 60), Weight = 2, Title = "MÍTICO" },
}

-- CATÁLOGO COMPLETO DE 21 MEMES
MemeLibrary.Memes = {
	-- 1. CRISTIANO RONALDO (Legendario)
	{
		id = "cristiano",
		model = "CristianoRonaldo",
		display = "CRISTIANO RONALDO",
		behavior = "siuu",
		targetScale = 15,
		speed = 22,
		damage = 35,
		knockback = 105,
		attackRadius = 32,
		rarity = "Legendario",
		color = Color3.fromRGB(255, 215, 0),
		description = "¡Celebración legendaria SIUUU que desata una colosal onda expansiva!",
		aliases = { "siuu", "siu", "el bicho", "bicho", "cristiano", "ronaldo", "cristiano ronaldo", "cr7", "comandante", "el comandante", "portugal", "penaldo", "cr7 siu" }
	},

	-- 2. MESSI (Legendario)
	{
		id = "messi",
		model = "Messi",
		display = "MESSI (THE GOAT)",
		behavior = "dribble",
		targetScale = 15,
		speed = 42,
		damage = 30,
		knockback = 80,
		attackRadius = 14,
		rarity = "Legendario",
		color = Color3.fromRGB(80, 200, 255),
		description = "¡Carrera de regates fulgurante y disparo de balones teledirigidos!",
		aliases = { "messi", "goat", "cabra", "la pulga", "pulga", "ankara", "ankara messi", "lionel", "lionel messi", "leo messi", "leomessi", "barca", "argentina", "pessi", "d10s" }
	},

	-- 3. TRIPPI TROPPI (Italian Brainrot - Raro)
	{
		id = "trippitroppi",
		model = "TrippiTroppi",
		display = "TRIPPI TROPPI",
		behavior = "shapeshifter",
		targetScale = 15,
		speed = 36,
		damage = 26,
		knockback = 70,
		attackRadius = 13,
		rarity = "Raro",
		color = Color3.fromRGB(255, 60, 180),
		description = "¡Criatura caleidoscópica que muta de tamaño y persigue en curvas caóticas!",
		aliases = { "trippi", "tropi", "trippi troppi", "tripi", "tropis", "trippitropi", "troppitropi", "tripi tropi", "tripitropi" }
	},

	-- 4. BOMBOMBINI GUSINI (Italian Brainrot - Épico)
	{
		id = "bombombini",
		model = "BombombiniGusini",
		display = "BOMBOMBINI GUSINI",
		behavior = "aerial_dive",
		targetScale = 15,
		speed = 40,
		damage = 34,
		knockback = 110,
		attackRadius = 24,
		rarity = "Epico",
		color = Color3.fromRGB(255, 140, 20),
		description = "¡Ganso aviador que realiza picados aéreos devastadores contra los jugadores!",
		aliases = { "bombombini", "gusini", "bombombini gusini", "ganso", "pato avion", "bombombini ganso", "gusano", "bombom", "bombini", "pato volador", "ganso avion" }
	},

	-- 5. BRR BRR PATAPIM (Italian Brainrot - Épico)
	{
		id = "patapim",
		model = "BrrBrrPatapim",
		display = "BRR BRR PATAPIM",
		behavior = "earthquake_roots",
		targetScale = 15,
		speed = 18,
		damage = 32,
		knockback = 85,
		attackRadius = 28,
		rarity = "Epico",
		color = Color3.fromRGB(45, 160, 50),
		description = "¡Pisotones telúricos que hacen brotar raíces y pilares sísmicos!",
		aliases = { "patapim", "brr brr", "brrbrr", "brr brr patapim", "patapum", "brrbrrbrr", "pata pim", "earthquake", "terremoto", "patapin" }
	},

	-- 6. CHIMPANZINI BANANINI (Italian Brainrot - Poco Común)
	{
		id = "chimpanzini",
		model = "ChimpanziniBananini",
		display = "CHIMPANZINI BANANINI",
		behavior = "banana_launcher",
		targetScale = 15,
		speed = 32,
		damage = 22,
		knockback = 60,
		attackRadius = 14,
		rarity = "Poco Comun",
		color = Color3.fromRGB(255, 220, 0),
		description = "¡Mono plátano hiperactivo que lanza cáscaras resbaladizas por todo el mapa!",
		aliases = { "chimpanzini", "bananini", "chimpanzini bananini", "banana", "chimpance", "mono", "platano", "chimpanze", "banana gun", "platanos", "monkey", "simio", "bananero", "chimp" }
	},

	-- 7. CAPPUCCINO ASSASSINO (Italian Brainrot - Raro)
	{
		id = "cappuccino",
		model = "CappuccinoAssassino",
		display = "CAPPUCCINO ASSASSINO",
		behavior = "ninja_dash",
		targetScale = 15,
		speed = 36,
		damage = 30,
		knockback = 75,
		attackRadius = 12,
		rarity = "Raro",
		color = Color3.fromRGB(120, 60, 30),
		description = "¡Ninja taza de café con teletransportes rápidos y cortes de katana!",
		aliases = { "cappuccino", "assassino", "cappuccino assassino", "ninja", "cafe", "coffee", "katana", "cappuccino ninja", "assassin", "cafe ninja", "espresso", "asesino" }
	},

	-- 8. LIRILI LARILA (Italian Brainrot - Poco Común)
	{
		id = "lirili",
		model = "LiriliLarila",
		display = "LIRILI LARILA",
		behavior = "sonic_slow",
		targetScale = 15,
		speed = 18,
		damage = 24,
		knockback = 50,
		attackRadius = 26,
		rarity = "Poco Comun",
		color = Color3.fromRGB(60, 180, 130),
		description = "¡Elefante cactus que emite ondas sónicas ralentizantes!",
		aliases = { "lirili", "larila", "lirili larila", "elefante", "cactus", "lirililara", "lirilarila", "elefante cactus", "cactus elefante" }
	},

	-- 9. DOGE (Viral Clásico - Raro)
	{
		id = "doge",
		model = "Doge",
		display = "DOGE (MUCH WOW)",
		behavior = "coin_storm",
		targetScale = 15,
		speed = 30,
		damage = 25,
		knockback = 65,
		attackRadius = 22,
		rarity = "Raro",
		color = Color3.fromRGB(240, 190, 80),
		description = "¡Salta por la arena desatando tormentas de monedas rebotadoras y explosivas!",
		aliases = { "doge", "shiba", "doge meme", "perro", "doggo", "much wow", "dog", "shiba inu", "perrito", "guau", "cheems", "perro shiba" }
	},

	-- 10. GRUMPY CAT (Viral Clásico - Raro)
	{
		id = "grumpy",
		model = "GrumpyCat",
		display = "GRUMPY CAT",
		behavior = "depression_aura",
		targetScale = 15,
		speed = 16,
		damage = 22,
		knockback = 40,
		attackRadius = 28,
		rarity = "Raro",
		color = Color3.fromRGB(150, 140, 150),
		description = "¡Su lema es NO! Genera una densa zona de depresión que frena en seco a los jugadores.",
		aliases = { "grumpy", "grumpy cat", "gato enojado", "grumpycat", "enojado", "gato grunon", "grunon" }
	},

	-- 11. NYAN CAT (Viral Clásico - Épico)
	{
		id = "nyancat",
		model = "NyanCat",
		display = "NYAN CAT",
		behavior = "rainbow_trail",
		targetScale = 15,
		speed = 38,
		damage = 28,
		knockback = 55,
		attackRadius = 14,
		rarity = "Epico",
		color = Color3.fromRGB(255, 100, 180),
		description = "¡Vuela a toda velocidad dejando una ardiente estela arcoíris en el suelo!",
		aliases = { "nyan", "nyan cat", "nyancat", "rainbow cat", "poptart", "nyan nyan", "arcoiris", "rainbow", "gato arcoiris", "poptart cat", "gato volador" }
	},

	-- 12. PEPE THE FROG (Viral Clásico - Poco Común)
	{
		id = "pepe",
		model = "Pepe",
		display = "PEPE THE FROG",
		behavior = "toxic_bubbles",
		targetScale = 15,
		speed = 24,
		damage = 24,
		knockback = 55,
		attackRadius = 20,
		rarity = "Poco Comun",
		color = Color3.fromRGB(75, 160, 45),
		description = "¡Dispara burbujas tóxicas verdes flotantes que explotan al contacto!",
		aliases = { "pepe", "pepe frog", "pepe la rana", "frog", "rana", "sad frog", "rana triste", "pepe the frog" }
	},

	-- 13. SHREK (Viral Clásico - Mítico)
	{
		id = "shrek",
		model = "Shrek",
		display = "SHREK EL OGRO",
		behavior = "swamp_slam",
		targetScale = 15,
		speed = 26,
		damage = 38,
		knockback = 115,
		attackRadius = 34,
		rarity = "Mitico",
		color = Color3.fromRGB(110, 180, 50),
		description = "¡GET OUT OF MY SWAMP! Pisotón de ogro colosal que levanta géiseres de fango letales.",
		aliases = { "shrek", "ogro", "pantano", "shrek el ogro", "ogro verde", "fiona", "burro", "dragon", "onion", "cebolla", "orco", "sherk", "shrek ogro" }
	},

	-- 14. RICKROLL (Viral Clásico - Mítico)
	{
		id = "rickroll",
		model = "Rickroll",
		display = "RICK ASTLEY (RICKROLL)",
		behavior = "dance_blast",
		targetScale = 15,
		speed = 28,
		damage = 36,
		knockback = 105,
		attackRadius = 30,
		rarity = "Mitico",
		color = Color3.fromRGB(255, 130, 60),
		description = "¡Never Gonna Give You Up! Gira cantando y dispara notas musicales sónicas que aturden y lanzan.",
		aliases = { "rickroll", "rick", "rick astley", "never gonna give you up", "astley", "rick astley roll", "nggyu", "rick roll", "rickrol" }
	},

	-- 15. TUNG TUNG TUNG SAHUR (Fase 1 - Raro)
	{
		id = "tungtung",
		model = "TungTungSahur",
		display = "TUNG TUNG TUNG SAHUR",
		behavior = "tung_beat",
		targetScale = 15,
		speed = 34,
		damage = 25,
		knockback = 65,
		attackRadius = 12,
		rarity = "Raro",
		color = Color3.fromRGB(180, 110, 40),
		description = "¡Palo de madera rítmico que acelera persiguiendo al jugador más cercano!",
		aliases = { "tumtum", "tung tung", "tung", "tungtung", "sahur", "tung tung tung", "tum tum", "tungtungsahur", "tungtung sahur", "tun tun", "tun tun sahur", "tung tung sahur" }
	},

	-- 16. BALLERINA CAPPUCCINA (Fase 1 - Épico)
	{
		id = "ballerina",
		model = "BallerinaCappuccina",
		display = "BALLERINA CAPPUCCINA",
		behavior = "whirlwind",
		targetScale = 15,
		speed = 26,
		damage = 28,
		knockback = 100,
		attackRadius = 26,
		rarity = "Epico",
		color = Color3.fromRGB(255, 120, 210),
		description = "¡Giro de bailarina centrífugo que succiona y dispara por los aires a los jugadores!",
		aliases = { "cappuccina", "ballerina", "ballerina cappuccina", "bailarina", "bailarina cafe", "cafe bailarina" }
	},

	-- 17. TRALALERO TRALALA (Fase 1 - Raro)
	{
		id = "tralalero",
		model = "TralaleroTralala",
		display = "TRALALERO TRALALA",
		behavior = "ricochet",
		targetScale = 15,
		speed = 38,
		damage = 32,
		knockback = 90,
		attackRadius = 13,
		rarity = "Raro",
		color = Color3.fromRGB(50, 160, 255),
		description = "¡Tiburón con zapatillas en carrera descontrolada rebotando por el escenario!",
		aliases = { "tralalero", "tralala", "tralalero tralala", "tiburon", "shark", "zapatillas", "tiburon zapatos", "shark shoes", "tralalelo", "tralalelo tralala" }
	},

	-- 18. BOMBARDIRO CROCODILO (Fase 1 - Épico)
	{
		id = "bombardiro",
		model = "BombardiroCrocodilo",
		display = "BOMBARDIRO CROCODILO",
		behavior = "bomber",
		targetScale = 15,
		speed = 28,
		damage = 35,
		knockback = 95,
		attackRadius = 22,
		rarity = "Epico",
		color = Color3.fromRGB(60, 140, 60),
		description = "¡Ataque aéreo con zonas de impacto telegiadas en rojo antes del bombardeo!",
		aliases = { "bombardiro", "crocodilo", "bombardiro crocodilo", "bomba", "bomber plane", "bombardiro croc", "crocodile", "avion", "avion bomba" }
	},

	-- 19. SKIBIDI TOILET (Común)
	{
		id = "skibidi",
		model = "SkibidiToilet",
		display = "SKIBIDI TOILET",
		behavior = "skibidi_flush",
		targetScale = 15,
		speed = 22,
		damage = 22,
		knockback = 50,
		attackRadius = 10,
		rarity = "Comun",
		color = Color3.fromRGB(240, 210, 40),
		description = "¡Inodoro caótico giratorio!",
		aliases = { "skibidi", "toilet", "inodoro", "skibidi toilet", "bano", "wc", "toilete", "water closet", "inodoro loco", "skibidy", "skibidi dop", "vater" }
	},

	-- 20. GRIMACE SHAKE (Común)
	{
		id = "grimace",
		model = "GrimaceShake",
		display = "GRIMACE SHAKE",
		behavior = "puddle",
		targetScale = 15,
		speed = 0,
		damage = 20,
		knockback = 20,
		attackRadius = 32,
		rarity = "Comun",
		color = Color3.fromRGB(150, 40, 200),
		description = "¡Charco tóxico de batido morado que inunda la arena!",
		aliases = { "grimace", "grimace shake", "batido", "morado", "grimace morado", "batido morado", "shake morado", "mcdonalds", "grimas", "batido grimace" }
	},

	-- 21. SIGMA BOY (Poco Común)
	{
		id = "sigma",
		model = "SigmaBoy",
		display = "SIGMA BOY",
		behavior = "mewing_aura",
		targetScale = 15,
		speed = 18,
		damage = 24,
		knockback = 45,
		attackRadius = 24,
		rarity = "Poco Comun",
		color = Color3.fromRGB(140, 70, 255),
		description = "¡Emana un aura de mewing que inmoviliza y roba vida!",
		aliases = { "sigma", "sigma boy", "mewing", "rizz", "gigachad", "chad", "sigma male", "giga chad", "sigma boi" }
	},
	-- 22. FRIGO CAMELO (Épico - Nuevo 3D)
	{
		id = "frigocamelo",
		model = "FrigoCamelo",
		display = "FRIGO CAMELO",
		behavior = "freeze_blast",
		targetScale = 15,
		speed = 24,
		damage = 30,
		knockback = 85,
		attackRadius = 22,
		rarity = "Epico",
		color = Color3.fromRGB(120, 230, 255),
		description = "¡Camello refrigerador que congela el suelo y detona explosiones árticas!",
		tip = "¡SAL DEL ANILLO DE HIELO!",
		aliases = { "frigo camelo", "frigo", "camelo", "camello nevera", "nevera", "frigocamel", "frigo camel" }
	},

	-- 23. LA VACA SATURNO SATURNITA (Legendario - Nuevo 3D)
	{
		id = "vacasaturno",
		model = "LaVacaSaturnoSaturnita",
		display = "LA VACA SATURNO SATURNITA",
		behavior = "cosmic_orbit",
		targetScale = 15,
		speed = 30,
		damage = 36,
		knockback = 105,
		attackRadius = 24,
		rarity = "Legendario",
		color = Color3.fromRGB(210, 140, 255),
		description = "¡Vaca cósmica con anillos planetarios giratorios que barren a los jugadores!",
		tip = "¡ESQUIVA SUS ANILLOS CÓSMICOS!",
		aliases = { "vaca saturno", "la vaca saturno", "saturno saturnita", "vaca saturno saturnita", "saturnita", "vaca espacial", "saturno" }
	},

	-- 24. TRULIMERO TRULICHINA (Raro - Nuevo 3D)
	{
		id = "trulimero",
		model = "TrulimeroTrulichina",
		display = "TRULIMERO TRULICHINA",
		behavior = "water_splash",
		targetScale = 15,
		speed = 32,
		damage = 28,
		knockback = 90,
		attackRadius = 20,
		rarity = "Raro",
		color = Color3.fromRGB(70, 200, 255),
		description = "¡Salta por los aires y cae provocando enormes olas expansivas!",
		tip = "¡SALTA CUANDO CAIGA AL SUELO!",
		aliases = { "trulimero", "trulichina", "trulimero trulichina", "trulimero trulicina", "trulicina" }
	},

	-- 25. BURBALONI LULILOLI (Poco Común - Nuevo 3D)
	{
		id = "burbaloni",
		model = "BurbaloniLuliloli",
		display = "BURBALONI LULILOLI",
		behavior = "coconut_rush",
		targetScale = 15,
		speed = 34,
		damage = 24,
		knockback = 75,
		attackRadius = 15,
		rarity = "Poco Comun",
		color = Color3.fromRGB(190, 130, 80),
		description = "¡Embiste a toda velocidad dejando cocos explosivos por el camino!",
		tip = "¡CUIDADO CON LOS COCOS!",
		aliases = { "burbaloni", "luliloli", "burbaloni luliloli", "burbaloni loliloli", "capibara coco" }
	},

	-- 26. COCOFANTO ELEFANTO (Épico - Nuevo 3D)
	{
		id = "cocofanto",
		model = "CocofantoElefanto",
		display = "COCOFANTO ELEFANTO",
		behavior = "stampede",
		targetScale = 15,
		speed = 30,
		damage = 34,
		knockback = 100,
		attackRadius = 18,
		rarity = "Epico",
		color = Color3.fromRGB(160, 110, 65),
		description = "¡Elefante de coco que carga con fuerza brutal y lanza proyectiles tropicales!",
		tip = "¡APÁRTATE DE SU EMBESTIDA!",
		aliases = { "cocofanto", "elefanto", "cocofanto elefanto", "elefante coco", "coco elefante" }
	},

	-- 27. GLORBO FRUTTODRILLO (Raro - Nuevo 3D)
	{
		id = "glorbo",
		model = "GlorboFruttodrillo",
		display = "GLORBO FRUTTODRILLO",
		behavior = "glorbo_bite",
		targetScale = 15,
		speed = 35,
		damage = 30,
		knockback = 85,
		attackRadius = 18,
		rarity = "Raro",
		color = Color3.fromRGB(80, 220, 90),
		description = "¡Cocodrilo sandía que da saltos feroces aplastando la arena!",
		tip = "¡ESQUIVA SUS SALTOS DE SANDÍA!",
		aliases = { "glorbo", "fruttodrillo", "glorbo fruttodrillo", "cocodrilo sandia", "sandia cocodrilo" }
	},

	-- 28. MAXWELL THE CAT (Raro - Nuevo 3D)
	{
		id = "maxwell",
		model = "MaxwellCat",
		display = "MAXWELL THE CAT",
		behavior = "maxwell_bounce",
		targetScale = 15,
		speed = 36,
		damage = 25,
		knockback = 80,
		attackRadius = 16,
		rarity = "Raro",
		color = Color3.fromRGB(45, 45, 55),
		description = "¡Gira sin parar al ritmo de su música lanzando ondas rítmicas!",
		tip = "¡NO TE ACERQUES CUANDO GIRE!",
		aliases = { "maxwell", "maxwell cat", "maxwell the cat", "gato maxwell", "dingus", "el gato" }
	},

	-- 29. BANANA CAT (Poco Común - Nuevo 3D)
	{
		id = "bananacat",
		model = "BananaCat",
		display = "BANANA CAT",
		behavior = "sad_rain",
		targetScale = 15,
		speed = 28,
		damage = 22,
		knockback = 70,
		attackRadius = 18,
		rarity = "Poco Comun",
		color = Color3.fromRGB(255, 230, 60),
		description = "¡Llora lágrimas resbaladizas que explotan en un charco de drama!",
		tip = "¡ESQUIVA SUS LÁGRIMAS!",
		aliases = { "banana cat", "bananacat", "gato banana", "gato platano", "crying banana cat" }
	},

	-- 30. TROLLFACE (Épico - Nuevo 3D)
	{
		id = "trollface",
		model = "Trollface",
		display = "TROLLFACE",
		behavior = "troll_trap",
		targetScale = 15,
		speed = 38,
		damage = 32,
		knockback = 115,
		attackRadius = 20,
		rarity = "Epico",
		color = Color3.fromRGB(245, 245, 245),
		description = "¡Problem? Se teletransporta cerca de un jugador y lo trolea por los aires!",
		tip = "¡MUÉVETE SI VES SU TRAMPA!",
		aliases = { "trollface", "troll", "troll face", "problem", "u mad", "trolleo" }
	},

	-- 31. CAPYBARA (Común - Nuevo 3D)
	{
		id = "capybara",
		model = "Capybara",
		display = "CAPYBARA CHILL",
		behavior = "chill_zen",
		targetScale = 15,
		speed = 20,
		damage = 20,
		knockback = 65,
		attackRadius = 20,
		rarity = "Comun",
		color = Color3.fromRGB(185, 135, 85),
		description = "¡Parece tranquilo, pero su aura zen empuja a cualquiera que invada su espacio!",
		tip = "¡RESPETA SU ESPACIO CHILL!",
		aliases = { "capybara", "capibara", "carpincho", "ok i pull up", "capy", "chiguire" }
	},
	{
		id = "smurfcat",
		display = "SMURF CAT",
		model = "SmurfCat",
		behavior = "blue_wave",
		targetScale = 15,
		speed = 21,
		damage = 24,
		knockback = 85,
		attackRadius = 18,
		rarity = "Raro",
		color = Color3.fromRGB(70, 175, 255),
		description = "We live, we love, we lie... ¡y lanza olas de energía azul por toda la arena!",
		tip = "¡ESQUIVA LAS OLAS AZULES!",
		aliases = { "smurf cat", "smurfcat", "gato pitufo", "we live we love we lie", "shailushai" }
	},
	{
		id = "bigfloppa",
		display = "BIG FLOPPA",
		model = "BigFloppa",
		behavior = "floppa_pounce",
		targetScale = 15,
		speed = 22,
		damage = 28,
		knockback = 95,
		attackRadius = 22,
		rarity = "Epico",
		color = Color3.fromRGB(215, 160, 95),
		description = "¡Un caracal gigante que realiza saltos colosales con ondas expansivas al caer!",
		tip = "¡SAL DE LA ZONA DE ATERRIZAJE!",
		aliases = { "big floppa", "floppa", "caracal", "mrs floppa" }
	},
	{
		id = "mrincredible",
		display = "MR. INCREDIBLE UNCANNY",
		model = "MrIncredibleUncanny",
		behavior = "uncanny_shift",
		targetScale = 15,
		speed = 20,
		damage = 30,
		knockback = 100,
		attackRadius = 24,
		rarity = "Legendario",
		color = Color3.fromRGB(160, 40, 40),
		description = "¡Cambia entre 3 fases cada vez más perturbadoras con ataques distintos!",
		tip = "¡CUIDADO CON SUS 3 TRANSFORMACIONES!",
		aliases = { "mr incredible", "mr incredible uncanny", "uncanny", "incredible", "perturbador" }
	},
	{
		id = "ugandan",
		display = "UGANDAN KNUCKLES",
		model = "UgandanKnuckles",
		behavior = "tribal_swarm",
		targetScale = 15,
		speed = 25,
		damage = 20,
		knockback = 75,
		attackRadius = 15,
		rarity = "Epico",
		color = Color3.fromRGB(230, 45, 45),
		description = "¡Do u know da wae? Invoca clones coordinados que rodean la arena!",
		tip = "¡ESQUIVA EL ENJAMBRE DE CLONES!",
		aliases = { "ugandan knuckles", "ugandan", "knuckles", "do u know da wae", "da wae" }
	},
	{
		id = "pedro",
		display = "PEDRO RACCOON",
		model = "PedroRaccoon",
		behavior = "spin_party",
		targetScale = 15,
		speed = 26,
		damage = 22,
		knockback = 80,
		attackRadius = 16,
		rarity = "Raro",
		color = Color3.fromRGB(145, 155, 175),
		description = "¡Pedro, Pedro, Pedro! Gira sin parar dejando zonas de baile explosivas.",
		tip = "¡APÁRTATE DE SU BAILE GIRATORIO!",
		aliases = { "pedro", "pedro raccoon", "pedro mapache", "mapache pedro" }
	},
	{
		id = "therock",
		display = "THE ROCK",
		model = "TheRock",
		behavior = "eyebrow_shockwave",
		targetScale = 15,
		speed = 21,
		damage = 28,
		knockback = 105,
		attackRadius = 24,
		rarity = "Epico",
		color = Color3.fromRGB(255, 200, 60),
		description = "¡Levanta la ceja y desata una onda expansiva imparable por la arena!",
		tip = "¡CUANDO LEVANTE LA CEJA, SALTA!",
		aliases = { "the rock", "therock", "dwayne johnson", "la roca", "eyebrow" }
	},
	{
		id = "walterwhite",
		display = "WALTER WHITE",
		model = "WalterWhite",
		behavior = "crystal_chaos",
		targetScale = 15,
		speed = 20,
		damage = 30,
		knockback = 90,
		attackRadius = 20,
		rarity = "Legendario",
		color = Color3.fromRGB(0, 235, 255),
		description = "¡Invoca cristales de energía fantástica que cargan zonas peligrosas en cadena!",
		tip = "¡ALÉJATE DE LOS CRISTALES BRILLANTES!",
		aliases = { "walter white", "walter", "heisenberg", "breaking bad" }
	},
	{
		id = "mememan",
		display = "MEME MAN (STONKS)",
		model = "MemeMan",
		behavior = "stonks_market",
		targetScale = 15,
		speed = 22,
		damage = 28,
		knockback = 95,
		attackRadius = 22,
		rarity = "Legendario",
		color = Color3.fromRGB(46, 235, 120),
		description = "¡STONKS! Hace brotar gráficos ascendentes y monedas gigantes en la arena.",
		tip = "¡ESQUIVA LAS MONEDAS Y GRÁFICOS STONKS!",
		aliases = { "meme man", "stonks", "mememan", "not stonks" }
	},
	{
		id = "hasbulla",
		display = "HASBULLA",
		model = "Hasbulla",
		behavior = "mini_boss_rush",
		targetScale = 15,
		speed = 28,
		damage = 26,
		knockback = 90,
		attackRadius = 18,
		rarity = "Legendario",
		color = Color3.fromRGB(255, 210, 50),
		description = "¡El campeón entra con rapidez relámpago y celebra con ondas doradas!",
		tip = "¡CUIDADO CON SUS EMBESTIDAS RÁPIDAS!",
		aliases = { "hasbulla", "hasbik", "mini khabib" }
	},
	{
		id = "chillguy",
		display = "CHILL GUY",
		model = "ChillGuy",
		behavior = "chill_mode",
		targetScale = 15,
		speed = 18,
		damage = 24,
		knockback = 85,
		attackRadius = 20,
		rarity = "Raro",
		color = Color3.fromRGB(110, 175, 235),
		description = "Solo un chico tranquilo... ¡que desata ondas de energía azul mientras pasea!",
		tip = "¡NO TE CONFÍES DE SU CALMA!",
		aliases = { "chill guy", "chillguy", "chico tranquilo" }
	},
	{
		id = "thisisfine",
		display = "THIS IS FINE DOG",
		model = "ThisIsFineDog",
		behavior = "this_is_fine",
		targetScale = 15,
		speed = 16,
		damage = 26,
		knockback = 85,
		attackRadius = 20,
		rarity = "Epico",
		color = Color3.fromRGB(255, 130, 30),
		description = "Todo está bien mientras aparecen secuencias de llamas caricaturescas por la arena.",
		tip = "¡SALTA LAS OLAS DE LLAMAS!",
		aliases = { "this is fine", "thisisfine", "fine dog", "perro fuego" }
	},
	{
		id = "handsomesquidward",
		display = "HANDSOME SQUIDWARD",
		model = "HandsomeSquidward",
		behavior = "beauty_flash",
		targetScale = 15,
		speed = 21,
		damage = 28,
		knockback = 100,
		attackRadius = 24,
		rarity = "Legendario",
		color = Color3.fromRGB(115, 225, 215),
		description = "¡Posa con tanta perfección que emite destellos y ondas de belleza letales!",
		tip = "¡ESQUIVA SUS DESTELLOS DE BELLEZA!",
		aliases = { "handsome squidward", "calamardo guapo", "squidward", "guapo" }
	},
	{
		id = "elmohell",
		display = "ELMO IN HELL",
		model = "ElmoInHell",
		behavior = "elmo_rise",
		targetScale = 15,
		speed = 19,
		damage = 32,
		knockback = 105,
		attackRadius = 24,
		rarity = "Legendario",
		color = Color3.fromRGB(255, 70, 25),
		description = "¡Levanta los brazos desatando columnas de fuego y energía por todo el mapa!",
		tip = "¡APÁRTATE DE LAS COLUMNAS DE FUEGO!",
		aliases = { "elmo", "elmo in hell", "elmohell", "elmo fuego", "elmo en llamas" }
	}
,
	{
		id = "freddy",
		display = "FREDDY FAZBEAR",
		model = "FreddyFazbear",
		behavior = "jumpscare_lunge",
		targetScale = 15,
		speed = 24,
		damage = 30,
		knockback = 100,
		attackRadius = 19,
		rarity = "Epico",
		color = Color3.fromRGB(165, 95, 45),
		description = "¡Apagón en la arena! Se lanza hacia ti con un susto mecánico telegrafiado.",
		tip = "¡ESQUIVA SU EMBESTIDA DE JUMPSCARE!",
		aliases = { "freddy", "freddy fazbear", "fazbear", "fnaf", "osito freddy" }
	},
	{
		id = "fatman",
		display = "FAT MAN",
		model = "FatMan",
		behavior = "belly_bounce",
		targetScale = 15,
		speed = 19,
		damage = 28,
		knockback = 115,
		attackRadius = 22,
		rarity = "Raro",
		color = Color3.fromRGB(255, 165, 65),
		description = "¡Salta y rebota por toda la arena generando ondas de choque pesadas!",
		tip = "¡ALÉJATE DEL REBOTE GIGANTE!",
		aliases = { "fat man", "fatman", "gordo", "panza" }
	},
	{
		id = "ranagustavo",
		display = "LA RANA GUSTAVO",
		model = "RanaGustavo",
		behavior = "unicycle_dash",
		targetScale = 15,
		speed = 25,
		damage = 26,
		knockback = 95,
		attackRadius = 18,
		rarity = "Epico",
		color = Color3.fromRGB(90, 200, 75),
		description = "¡Aquí llega Dat Boi! La Rana Gustavo pedalea en su monociclo dejando ondas verdes por la arena.",
		tip = "¡ESQUIVA SU MONOCICLO Y LAS ONDAS VERDES!",
		aliases = { "rana gustavo", "la rana gustavo", "gustavo", "kermit", "dat boi", "datboi", "rana" }
	},

	-- 67 (SIX SEVEN)
	{
		id = "sixseven",
		display = "67 (SIX SEVEN)",
		model = "SixSeven",
		behavior = "six_seven",
		targetScale = 14,
		speed = 24,
		damage = 26,
		knockback = 90,
		attackRadius = 18,
		rarity = "Epico",
		color = Color3.fromRGB(255, 215, 60),
		description = "¡Six... SEVEN! Seis pisotones alternos y un séptimo gigante.",
		tip = "¡CUENTA HASTA 7 Y APARTA DEL GRANDE!",
		aliases = { "67", "6 7", "six seven", "sixseven", "seis siete", "seissiete", "sesenta y siete", "six 7", "6 seven", "sis seven" }
	},

	-- AURA (+1000 AURA)
	{
		id = "aura",
		display = "+1000 AURA",
		model = "AuraFarmer",
		behavior = "aura_pulse",
		targetScale = 14,
		speed = 18,
		damage = 28,
		knockback = 110,
		attackRadius = 26,
		rarity = "Legendario",
		color = Color3.fromRGB(255, 215, 80),
		description = "Farmea aura sin parar: sus pulsos dorados te empujan lejos.",
		tip = "¡SAL DE LOS DOS ANILLOS DE AURA!",
		aliases = { "aura", "aura farming", "aura farm", "aurafarming", "aura farmer", "1000 aura", "mil de aura", "mas aura", "aura infinita", "aura mode" }
	}
}

-- Catálogo ampliado: memes sin modelo hecho a mano, que se construyen con el generador
do
	local extraModule = script.Parent:FindFirstChild("MemeCatalogExtra")
	local extra = if extraModule and extraModule:IsA("ModuleScript") then require(extraModule) :: any else nil
	if extra then
		local RARITY_BY_BEHAVIOR: { [string]: RarityType } = {
			chaser = "Comun", puddle = "Comun", ricochet = "Comun", banana_launcher = "Poco Comun",
			toxic_bubbles = "Poco Comun", sonic_slow = "Poco Comun", coin_storm = "Poco Comun",
			ninja_dash = "Raro", dance_blast = "Raro", whirlwind = "Raro", earthquake_roots = "Raro",
			aerial_dive = "Epico", swamp_slam = "Epico", bomber = "Epico",
		}
		for id, tip in pairs(extra.tips or {}) do
			for _, meme in ipairs(MemeLibrary.Memes) do
				if meme.id == id then meme.tip = tip end
			end
		end
		local REPLACED_EXTRA_IDS = {
			frigo_camel = true, la_vaca_saturno_saturnita = true, trulimero_trulicina = true,
			burbaloni_luliloli = true, cocofanto_elefanto = true, glorbo_fruttodrillo = true,
			maxwell_cat = true, banana_cat = true, trollface = true, capybara = true,
		}
			end
end

-- Consejo por defecto según cómo ataca (memes inventados o sin consejo propio)
MemeLibrary.BehaviorTips = {
	six_seven = "¡CUENTA HASTA 7 Y APARTA DEL GRANDE!",
	aura_pulse = "¡SAL DE LOS DOS ANILLOS DE AURA!",
	tung_beat = "¡SAL DE LOS ANILLOS: TUNG, TUNG, TUNG!",
	skibidi_flush = "¡CORRE HACIA FUERA DEL REMOLINO!",
	stampede = "¡APARTA DEL CARRIL MARCADO!",
	maxwell_bounce = "¡QUE NO TE CAIGA ENCIMA!",
	sad_rain = "¡SAL DE DEBAJO DE LA NUBE!",
	glorbo_bite = "¡ESQUIVA LOS MORDISCOS!",
	freeze_blast = "¡SAL DEL ANILLO CONGELANTE!",
	cosmic_orbit = "¡ESQUIVA LOS ORBES GIRATORIOS!",
	water_splash = "¡SALTA ANTES DEL IMPACTO!",
	coconut_rush = "¡ESQUIVA LA EMBESTIDA Y LOS COCOS!",
	troll_trap = "¡MUÉVETE DE LA ZONA TROLL!",
	chill_zen = "¡NO INVADAS SU AURA ZEN!",
	blue_wave = "¡ESQUIVA LAS OLAS AZULES!",
	floppa_pounce = "¡SAL DE LA ZONA DE ATERRIZAJE!",
	uncanny_shift = "¡CUIDADO CON SUS 3 TRANSFORMACIONES!",
	tribal_swarm = "¡ESQUIVA EL ENJAMBRE DE CLONES!",
	spin_party = "¡APÁRTATE DE SU BAILE GIRATORIO!",
	eyebrow_shockwave = "¡CUANDO LEVANTE LA CEJA, SALTA!",
	crystal_chaos = "¡ALÉJATE DE LOS CRISTALES BRILLANTES!",
	stonks_market = "¡ESQUIVA LAS MONEDAS Y GRÁFICOS STONKS!",
	mini_boss_rush = "¡CUIDADO CON SUS EMBESTIDAS RÁPIDAS!",
	chill_mode = "¡NO TE CONFÍES DE SU CALMA!",
	this_is_fine = "¡SALTA LAS OLAS DE LLAMAS!",
	beauty_flash = "¡ESQUIVA SUS DESTELLOS DE BELLEZA!",
	elmo_rise = "¡APÁRTATE DE LAS COLUMNAS DE FUEGO!",
	jumpscare_lunge = "¡ESQUIVA SU EMBESTIDA DE JUMPSCARE!",
	belly_bounce = "¡ALÉJATE DEL REBOTE GIGANTE!",
	unicycle_dash = "¡ESQUIVA SU MONOCICLO Y LAS ONDAS VERDES!",

	chaser = "¡CORRE Y NO PARES!",
	ninja_dash = "¡ESQUIVA SUS EMBESTIDAS!",
	ricochet = "¡CUIDADO CON LOS REBOTES!",
	whirlwind = "¡ALÉJATE DEL REMOLINO!",
	toxic_bubbles = "¡NO TOQUES LAS BURBUJAS!",
	earthquake_roots = "¡SALTA CUANDO TIEMBLE!",
	banana_launcher = "¡ESQUIVA LOS PROYECTILES!",
	coin_storm = "¡QUE NO TE CAIGAN ENCIMA!",
	dance_blast = "¡ALÉJATE CUANDO BAILE!",
	swamp_slam = "¡APÁRTATE DEL GOLPE!",
	sonic_slow = "¡SAL DE SU ZONA LENTA!",
	puddle = "¡NO PISES EL CHARCO!",
	bomber = "¡MIRA ARRIBA Y MUÉVETE!",
	aerial_dive = "¡ESQUIVA EL PICADO!",
}

function MemeLibrary.GetTip(meme: Meme): string
	return meme.tip or MemeLibrary.BehaviorTips[meme.behavior] or "¡SOBREVIVE!"
end

MemeLibrary.FailMessages = {
	"¡Los dioses del meme no reconocen esa palabra!",
	"¿Seguro que eso es un meme? Prueba con SIUU, MESSI, DOGE, SHREK...",
	"¡Ese meme se quedó en otra galaxia!",
	"¡Error 404: meme no encontrado en el multiverso!",
	"¡El meme no ha nacido todavía! Prueba otro nombre.",
	"¿Meme? ¿O solo un typo épico?",
	"Prueba de nuevo, ¡esta vez con más rizz!",
	"Eso no tiene aura. Escribe un meme de verdad.",
	"Ni el Tung Tung Sahur sabe qué es eso.",
	"Meme no válido. Intenta con algo más sigma.",
	"Tu abuela conoce más memes que eso. ¡Otra vez!",
}

-- lower() y %w solo entienden ASCII: las letras con tilde se sustituyen a mano antes de limpiar
local ACCENTS = {
	["á"] = "a", ["à"] = "a", ["ä"] = "a", ["â"] = "a", ["Á"] = "a",
	["é"] = "e", ["è"] = "e", ["ë"] = "e", ["ê"] = "e", ["É"] = "e",
	["í"] = "i", ["ì"] = "i", ["ï"] = "i", ["î"] = "i", ["Í"] = "i",
	["ó"] = "o", ["ò"] = "o", ["ö"] = "o", ["ô"] = "o", ["Ó"] = "o",
	["ú"] = "u", ["ù"] = "u", ["ü"] = "u", ["û"] = "u", ["Ú"] = "u",
	["ñ"] = "n", ["Ñ"] = "n",
}

function MemeLibrary.Normalize(text: string): string
	if type(text) ~= "string" then return "" end
	local out = text
	for accented, plain in pairs(ACCENTS) do
		out = (out:gsub(accented, plain))
	end
	out = out:lower()
	out = (out:gsub("[^%w%s]", " "))
	-- "siuuuuuu" -> "siuu" (los patrones de Lua no admiten %1+, por eso el bucle)
	local collapsed = 0
	repeat
		out, collapsed = out:gsub("(%a)%1%1", "%1%1")
	until collapsed == 0
	out = (out:gsub("%s+", " "))
	return out:match("^%s*(.-)%s*$") or ""
end

local function levenshtein(a: string, b: string): number
	local la, lb = #a, #b
	if la == 0 then return lb end
	if lb == 0 then return la end
	local prev, curr = table.create(lb + 1, 0), table.create(lb + 1, 0)
	for j = 0, lb do
		prev[j + 1] = j
	end
	for i = 1, la do
		curr[1] = i
		local ca = a:byte(i)
		for j = 1, lb do
			local cost = if ca == b:byte(j) then 0 else 1
			curr[j + 1] = math.min(prev[j + 1] + 1, curr[j] + 1, prev[j] + cost)
		end
		prev, curr = curr, prev
	end
	return prev[lb + 1]
end

local aliasLookup: { [string]: Meme } = {}
local aliasList: { { alias: string, meme: Meme } } = {}
-- Alias en otros idiomas (en, pt, fr, de, id, tr), revisados: solo los que apuntan a un único meme
local INTL_ALIASES: { [string]: { string } } = {
	ballerina = { "balerin", "balerina", "ballerina capuccina", "capuccina", "kapuzina" },
	bananacat = { "banana gat", "bananenkatze", "chat banane", "kucing pisang", "muz kedi" },
	bigfloppa = { "bigfloppa" },
	bombardiro = { "bombardi ro", "bombardiro buaya", "bombardiro krokodilo", "bombardiro timsah", "buaya", "jacare", "krokodil", "timsah" },
	bombombini = { "bombo bini", "bombobini", "bombombini gusinni" },
	burbaloni = { "burba loni" },
	cappuccino = { "cappuccino assasino", "cappucino", "capuccino", "capuccino assassino", "kapucino", "kapuzino" },
	capybara = { "capi", "capivara", "capybara chill", "kapibara", "wasserferkel" },
	chillguy = { "cara de chill", "chico chill", "chill", "entspannter typ", "gars chill", "orang santai", "rahat adam" },
	chimpanzini = { "chimpanzini banana", "schimpanzini", "simpanzini" },
	cocofanto = { "coco fanto", "elefant", "elephant", "fil", "gajah" },
	cristiano = { "cris", "kristiano", "ronaldo cristiano", "ronldo" },
	doge = { "anjing", "chien", "doge much wow", "doggy", "doguinho", "hund", "kopek" },
	elmohell = { "elmo cehennemde", "elmo di neraka", "elmo en enfer", "elmo hell", "elmo no inferno" },
	fatman = { "dicker mann", "gros", "orang gendut", "sisman" },
	freddy = { "freddy fazber" },
	frigocamelo = { "chameau", "deve", "frigocamelo", "kamel", "unta" },
	glorbo = { "glorbo fruto drillo" },
	grimace = { "es krim grimace", "grimace milkshake", "grimace shak", "milk shake grimace", "milkshake grimace", "shake" },
	grumpy = { "chat grumpy", "gato grumpy", "grummelkatze", "kucing grumpy", "somurtkan kedi" },
	handsomesquidward = { "calamar guapo", "calmar beau", "gutaussehender squidward", "handsome", "lula bonita", "squidward beau", "squidward bonito", "squidward ganteng", "squidward schon", "yakisikli squidward" },
	hasbulla = { "habulla", "hasbula", "hasbullah" },
	lirili = { "liri lari", "lirili larilla" },
	maxwell = { "chat maxwell", "katze maxwell", "kedi maxwell", "kucing maxwell", "maxwell chat", "maxwell gato", "maxwell katze", "maxwell kedi", "maxwell kucing" },
	mememan = { "meme man stonks" },
	messi = { "le goat", "leo", "messi goat", "messi10", "the goat" },
	mrincredible = { "bay incredible", "inanilmaz", "increible", "incrivel", "incroyable", "monsieur incroyable", "mr increible", "mr unglaublich", "pak luar biasa", "sr incrivel", "unglaublich" },
	nyancat = { "chat nyan", "gato nyan", "kucing nyan", "nyan katze", "nyan kedi" },
	patapim = { "brr patapim" },
	pedro = { "guaxinim pedro", "pedro guaxinim", "pedro raccon", "pedro rakun", "pedro raton laveur", "pedro waschbar", "rakun", "rakun pedro", "raton laveur", "waschbar" },
	pepe = { "frosch pepe", "grenouille pepe", "katak pepe", "kurba pepe", "pepa", "pepe el sapo", "pepe frosch", "pepe grenouille", "pepe katak", "pepe kurba", "pepe sapo", "sapo pepe" },
	ranagustavo = { "frosch gustavo", "grenouille gustavo", "katak gustavo", "kurba gustavo", "sapo gustavo" },
	shrek = { "dev shrek", "ogre shrek", "ogro shrek", "schreck", "shrek dev", "shrek ogre", "shrekk", "xrek" },
	sigma = { "sigma erkek", "sigmaboy" },
	skibidi = { "skibidi klo", "skibidi tolet", "skibidi tuvalet", "toilet skibidi", "toilettes skibidi", "vaso skibidi" },
	smurfcat = { "blue cat", "chat schtroumpf", "gato smurf", "kucing smurf", "schlumpfkatze", "smurf", "smurf kedi" },
	therock = { "a rocha", "batu", "der fels", "kaya", "le rocher", "rock" },
	thisisfine = { "anjing fine", "cachorro fine", "chien fine", "hund fine", "kopek fine", "perro fine" },
	tralalero = { "tralero", "tralero tralala" },
	trippitroppi = { "tripi troppi", "trippitroppi", "troppi" },
	trollface = { "troll yuz" },
	trulimero = { "truli mero" },
	ugandan = { "uganda", "ugandan knuckels" },
	vacasaturno = { "kuh saturn", "sapi saturnus", "saturn inegi", "vaca", "vacasaturno", "vache saturne" },
	walterwhite = { "walter wite" },
}
local intlMerged = false

local function buildLookup()
	table.clear(aliasLookup)
	table.clear(aliasList)
	if not intlMerged then
		intlMerged = true
		for _, meme in ipairs(MemeLibrary.Memes) do
			for _, alias in ipairs(INTL_ALIASES[meme.id] or {}) do
				table.insert(meme.aliases, alias)
			end
		end
	end
	for _, meme in ipairs(MemeLibrary.Memes) do
		for _, alias in ipairs(meme.aliases) do
			local clean = MemeLibrary.Normalize(alias)
			if #clean >= 2 and not aliasLookup[clean] then
				aliasLookup[clean] = meme
				table.insert(aliasList, { alias = clean, meme = meme })
			end
		end
	end
end

-- Distancia de edición tolerada según lo largo del alias (los cortos no admiten errores)
local function tolerance(aliasLen: number): number
	if aliasLen < 4 then return 0 end
	return if aliasLen <= 6 then 1 else 2
end

-- Solo vale el nombre del meme: nada de frases
MemeLibrary.MaxWords = 3
function MemeLibrary.IsPhrase(rawInput: string): boolean
	local words = 0
	for _ in MemeLibrary.Normalize(rawInput):gmatch("%S+") do
		words += 1
	end
	return words > MemeLibrary.MaxWords
end

function MemeLibrary.Match(rawInput: string): Meme?
	local clean = MemeLibrary.Normalize(rawInput)
	if #clean < 2 or MemeLibrary.IsPhrase(rawInput) then return nil end
	if not next(aliasLookup) then
		buildLookup()
	end

	-- 1) alias exacto
	local exact = aliasLookup[clean]
	if exact then return exact end

	-- 2) el texto es el principio o un trozo de un alias ("bombard", "tralalero tra")
	-- Si el trozo encaja en varios memes distintos ("gato") es ambiguo: mejor que se invente uno nuevo
	local best: Meme? = nil
	local bestLen = 0
	local ambiguous = false
	if #clean >= 4 then
		for _, entry in ipairs(aliasList) do
			if #entry.alias >= 4 and entry.alias:find(clean, 1, true) then
				if best and best ~= entry.meme then
					ambiguous = true
					break
				end
				best = entry.meme
			end
		end
	end
	if ambiguous then return nil end
	if best then return best end
	bestLen = 0

	-- 3) faltas de ortografía sobre el texto entero
	local candidates = { clean }
	local bestDist = math.huge
	for _, entry in ipairs(aliasList) do
		local len = #entry.alias
		local maxDist = tolerance(len)
		if maxDist > 0 then
			for _, candidate in ipairs(candidates) do
				if math.abs(#candidate - len) <= maxDist then
					local dist = levenshtein(candidate, entry.alias)
					if dist <= maxDist and (dist < bestDist or (dist == bestDist and len > bestLen)) then
						best, bestDist, bestLen = entry.meme, dist, len
					end
				end
			end
		end
	end
	return best
end

-- Diccionario cerrado: si no hay coincidencia clara, el meme existente que más se parece a lo escrito.
-- Nunca se inventa nada; solo devuelve nil si el texto está vacío.
function MemeLibrary.Closest(rawInput: string): Meme?
	local clean = MemeLibrary.Normalize(rawInput)
	if #clean < 1 then return nil end
	if not next(aliasLookup) then
		buildLookup()
	end
	-- se compara el texto entero y cada palabra suelta ("un shrek gigante" -> shrek)
	local pieces = { clean }
	for word in clean:gmatch("%S+") do
		if #word >= 3 and word ~= clean then table.insert(pieces, word) end
	end
	local best: Meme? = nil
	local bestScore = math.huge
	for _, entry in ipairs(aliasList) do
		for _, piece in ipairs(pieces) do
			local score: number
			if entry.alias:find(piece, 1, true) or piece:find(entry.alias, 1, true) then
				-- uno contiene al otro: casi seguro, cuanto más parecidos de largo mejor
				score = 0.05 + math.abs(#entry.alias - #piece) / math.max(#entry.alias, #piece) * 0.2
			else
				score = levenshtein(piece, entry.alias) / math.max(#piece, #entry.alias)
			end
			if score < bestScore then
				best, bestScore = entry.meme, score
			end
		end
	end
	return best
end

function MemeLibrary.GetRandomMeme(): Meme
	-- Ponderado por rarezas
	local totalWeight = 0
	for _, m in ipairs(MemeLibrary.Memes) do
		local rInfo = MemeLibrary.Rarities[m.rarity]
		totalWeight += (rInfo and rInfo.Weight or 10)
	end

	local roll = math.random(1, totalWeight)
	local cur = 0
	for _, m in ipairs(MemeLibrary.Memes) do
		local rInfo = MemeLibrary.Rarities[m.rarity]
		cur += (rInfo and rInfo.Weight or 10)
		if roll <= cur then
			return m
		end
	end

	return MemeLibrary.Memes[math.random(1, #MemeLibrary.Memes)]
end

function MemeLibrary.GetById(id: string): Meme?
	for _, m in ipairs(MemeLibrary.Memes) do
		if m.id == id then return m end
	end
	return nil
end

return MemeLibrary
