--!strict
local AudioCatalog = {
    -- Música de fondo (APM / Roblox Oficial)
    LobbyMusic = "rbxassetid://1836003543",     -- Summer Home (Ambiente tropical animado)
    ArenaMusic = "rbxassetid://1845607265",     -- Terror Gang 3 (Acción y persecución)
    WinMusic = "rbxassetid://1301186018",       -- Victoria Fanfare / Checkpoint

    -- Listas de canciones (se mezclan y suenan una tras otra; todas verificadas con ContentProvider)
    LobbyPlaylist = {
        "rbxassetid://137296865428573", -- Silly Cat Vibes (120 s)
        "rbxassetid://138915681911522", -- Funny Dance (107 s)
        "rbxassetid://128598190743578", -- Goofy Song (125 s)
        "rbxassetid://133761848795389", -- Cat Dance (90 s)
        "rbxassetid://138595535774575", -- Animal Dance (106 s)
        "rbxassetid://134129382082255", -- Capybara Holiday (75 s)
        "rbxassetid://140158652733698", -- Bouncy Trap House (104 s)
        "rbxassetid://133622392487696", -- Sneaky Kitten (65 s)
        "rbxassetid://1836003543", -- Summer Home (20 s, la de siempre)
    },
    ArenaPlaylist = {
        "rbxassetid://101804251521843", -- goofy phonk (133 s)
        "rbxassetid://79716516393165", -- Goofy Brainrot (73 s)
        "rbxassetid://118070543189702", -- Funny Chase (92 s)
        "rbxassetid://119598380829349", -- Rat Dance Phonk (121 s)
        "rbxassetid://125476440612900", -- 67 KID PHONK (104 s)
        "rbxassetid://85735197482652", -- Drift Night Phonk (130 s)
        "rbxassetid://95131770144654", -- AURA = ∞ (94 s)
        "rbxassetid://129098116998483", -- TOMA FUNK PHONK (150 s)
        "rbxassetid://128510578554487", -- Tiki Tiki Funk (80 s)
    },

    -- Efectos de Sonido
    SelectPlayer = "rbxassetid://138997662885854",   -- Click / Seleccionado
    Tick = "rbxassetid://138997662885854",           -- Click UI
    SummonAnnounce = "rbxassetid://138533090376585", -- Anuncio explosivo
    Explosion = "rbxassetid://138533090376585",      -- Explosión de bombas
    DashWhoosh = "rbxassetid://9116377225",          -- Whoosh / Salto
    PowerUp = "rbxassetid://98668934757781",          -- Moneda / Powerup
    PlayerHit = "rbxassetid://90779381422678",        -- Impacto daño
    PlayerEliminated = "rbxassetid://126189043877520",-- K.O.
    JumpPad = "rbxassetid://9116377225",             -- Impulso jump pad
    ShieldBreak = "rbxassetid://90779381422678",      -- Escudo roto
}

-- Sonido típico de cada meme (id del meme -> audio del Creator Store); suena al aparecer y al atacar
local MemeVoices: { [string]: string } = {
	cristiano = "rbxassetid://104756630595660", -- Siuuu (2s)
	messi = "rbxassetid://121332676169686", -- ankara messi (3s)
	trippitroppi = "rbxassetid://73597660759027", -- Trippi Troppi (1s)
	bombombini = "rbxassetid://112986050756801", -- Bombombini Gusini (1s)
	patapim = "rbxassetid://138952404452431", -- Brr Brr Patapim (2s)
	chimpanzini = "rbxassetid://112519317017452", -- Chimpanzini Bananini (2s)
	cappuccino = "rbxassetid://132507332049936", -- Cappuccino assassino (1s)
	lirili = "rbxassetid://85258052433226", -- lirili larila (2s)
	doge = "rbxassetid://135016436724006", -- ladrido (2s)
	grumpy = "rbxassetid://137140471130105", -- maullido (2s)
	nyancat = "rbxassetid://9067256917", -- nyan cat (5s)
	pepe = "rbxassetid://9113859538", -- croar (1s)
	shrek = "rbxassetid://130767645", -- What are you doing in my swamp (4s)
	rickroll = "rbxassetid://135293008414143", -- rick roll (5s)
	tungtung = "rbxassetid://138857089980331", -- tung tung sahur (3s)
	ballerina = "rbxassetid://75920015995036", -- Ballerina cappuccina (1s)
	tralalero = "rbxassetid://105044304109159", -- tralalero tralala (2s)
	bombardiro = "rbxassetid://132226731059750", -- Bombardiro Crocodilo (3s)
	skibidi = "rbxassetid://17498673644", -- skibidi dop dop (4s)
	grimace = "rbxassetid://118531391229948", -- vine boom (1s)
	sigma = "rbxassetid://134345400624181", -- Sigma Boy (1s)
	frigocamelo = "rbxassetid://116835658278935", -- Frigo Camelo (1s)
	vacasaturno = "rbxassetid://125095228393590", -- boing (1s)
	trulimero = "rbxassetid://104709266816233", -- Trulimero Trulicina (2s)
	burbaloni = "rbxassetid://2772396665", -- boing (1s)
	cocofanto = "rbxassetid://87797644986207", -- Cocofanto Elefanto (2s)
	glorbo = "rbxassetid://94166279309469", -- Glorbo Fruttodrillo (2s)
	maxwell = "rbxassetid://116408902579940", -- meow (1s)
	bananacat = "rbxassetid://136292759984833", -- meow (2s)
	trollface = "rbxassetid://73753120048787", -- risa troll (2s)
	capybara = "rbxassetid://131916027000817", -- boing (1s)
	smurfcat = "rbxassetid://131622338332639", -- mrrpp (2s)
	bigfloppa = "rbxassetid://88060724643515", -- floppa meow (1s)
	mrincredible = "rbxassetid://8424623365", -- uncanny (4s)
	ugandan = "rbxassetid://139529274825879", -- do you know da wae (2s)
	pedro = "rbxassetid://6547434405", -- boing (1s)
	therock = "rbxassetid://139557908315922", -- vine boom (1s)
	walterwhite = "rbxassetid://126803122098810", -- say my name (2s)
	mememan = "rbxassetid://5692229428", -- stonks (3s)
	hasbulla = "rbxassetid://140367458608473", -- vine boom (1s)
	chillguy = "rbxassetid://76707773145268", -- boing (1s)
	thisisfine = "rbxassetid://123647043761836", -- vine boom (3s)
	handsomesquidward = "rbxassetid://124814608612205", -- vine boom (3s)
	elmohell = "rbxassetid://8962939622", -- risa de Elmo (2s)
	freddy = "rbxassetid://71698207170329", -- risa de Freddy (5s)
	fatman = "rbxassetid://112843957672749", -- big fat man (5s)
	ranagustavo = "rbxassetid://73626983091367", -- croar (1s)
	sixseven = "rbxassetid://96108773303678", -- Gazan - 67 Six seven (3s)
	aura = "rbxassetid://72706642917206", -- carga de poder (3s)
}
(AudioCatalog :: any).MemeVoices = MemeVoices

return AudioCatalog
