--!strict
-- Configuración de balance compartida. Sin números mágicos en el resto del código.
local Config = {
	GameName = "JUEGO-ROBLOX",

	Match = {
		MinPlayers = 2,
		MaxPlayers = 8,
		RoundCount = 6,
		-- Espera máxima en el lobby a que lleguen los jugadores esperados.
		LobbyWaitSeconds = 60,
		-- Cuenta atrás entre el lobby y la primera ronda.
		StartingSeconds = 5,
		-- Pausa mostrando los resultados de cada ronda.
		RoundResultsSeconds = 5,
		-- Pausa mostrando el resultado final antes de cerrar la partida.
		FinalResultsSeconds = 10,
		-- Duración del minijuego simulado de la Fase 2 (los reales traen su propia duración).
		SimulatedMinigameSeconds = 5,
	},

	Turn = {
		TimeLimitSeconds = 10,
		DiceMin = 1,
		DiceMax = 6,
	},

	-- Tablero de la isla (greybox). Los datos viven en BoardData; aquí solo los límites.
	Board = {
		-- Radio del anillo (studs), centrado en el origen con y = 0.
		Radius = 35,
		-- 28 del anillo + 2 atajos de 4 casillas.
		RingTileCount = 28,
		ShortcutCount = 2,
		ShortcutTileCount = 4,
		TotalTiles = 36,
		StartTileId = 1,
		-- Máximo de pasos que acepta Board.walk de una vez (mayor que cualquier tirada del dado).
		MaxWalkSteps = 12,
		-- Separación permitida entre casillas consecutivas (studs). MaxSeparation era 10: los atajos
		-- rectos ya daban 9,90 por tramo y la cuerda es el camino más corto entre sus extremos fijos
		-- (3 → 10 y 17 → 24), así que curvarlos para separarlos del anillo alarga cada tramo
		-- (10,40 con ShortcutBulge = 7). Se sube a 10,5, lo mínimo que lo admite con algo de margen.
		MinSeparation = 6,
		MaxSeparation = 10.5,
		-- Distancia mínima (studs, centro a centro) entre dos casillas NO enlazadas por `next`.
		-- Dos casillas de 6×6 (Config.Greybox.TileSize) giradas como sea caben cada una en un
		-- círculo de radio media diagonal (3·√2 ≈ 4,24): si sus centros distan más de una diagonal
		-- (≈ 8,49) no pueden tocarse. Se añade 1 stud de margen visual: 8,49 + 1 ≈ 9,49 → 9,5.
		-- Las casillas enlazadas (consecutivas) se rigen por MinSeparation: el anillo, que no se toca,
		-- tiene tramos de 7,84 < 8,49 y no se solapan porque cada casilla mira a su next[1].
		MinTileClearance = 9.5,
		-- Los atajos son arcos de circunferencia entre su bifurcación y su unión, curvados hacia el
		-- centro de la isla. ShortcutBulge es la flecha del arco (studs que se separa del punto medio
		-- de la cuerda hacia el origen). Con 7 la casilla de atajo más cercana a una del anillo queda
		-- a 9,88 (≥ MinTileClearance) y todos los tramos miden 10,40 (≤ MaxSeparation).
		ShortcutBulge = 7,
		-- Reparto exacto por tipo (suma = TotalTiles); 5 casillas Star.
		KindCounts = {
			Coins = 16,
			Loss = 5,
			Event = 7,
			Star = 5,
			Neutral = 3,
		},
	},

	-- Greybox del tablero (studs y colores RGB 0-255). Lo consume GreyboxLayout.
	Greybox = {
		-- Casilla: la cara superior queda en y = 0.
		TileSize = { x = 6, y = 1, z = 6 },
		-- Conector fino entre casillas: ancho, alto y altura de su cara superior.
		LinkWidth = 1.5,
		LinkHeight = 0.4,
		LinkTopY = -0.1,
		-- El disco base sobresale del anillo este margen (studs) y su cara superior queda en BaseTopY.
		BaseMargin = 15,
		BaseThickness = 2,
		BaseTopY = -1,
		-- Tamaño del SpawnLocation sobre la casilla de salida.
		SpawnSize = { x = 4, y = 0.4, z = 4 },
		Colors = {
			Coins = { r = 196, g = 170, b = 96 },
			Loss = { r = 150, g = 92, b = 98 },
			Star = { r = 224, g = 208, b = 120 },
			Event = { r = 110, g = 142, b = 190 },
			Neutral = { r = 120, g = 132, b = 148 },
			-- Salida y bifurcaciones destacan sobre el color de su tipo.
			Start = { r = 90, g = 200, b = 120 },
			Fork = { r = 232, g = 140, b = 60 },
			Link = { r = 84, g = 92, b = 104 },
			Base = { r = 200, g = 204, b = 210 },
		},
	},

	-- Reparto de varios jugadores en una misma casilla (lo calcula TileSlots). Un personaje mide
	-- ≈ 4,75 × 2,91 studs (docs/MAPA.md, sección 5) y la casilla 6×6: no caben sin solaparse.
	-- Estado real: HOY solo está implementado que los jugadores no colisionan entre sí
	-- (PlayerCollision). El reparto en círculo está calculado y probado en TileSlots, pero NINGÚN
	-- código lo aplica todavía (se usará cuando exista el movimiento por casillas). Ni lo uno ni lo
	-- otro está probado con varios clientes en Studio.
	TileSlots = {
		-- Studs entre el borde de la casilla y el centro del jugador más alejado del centro. El radio
		-- permitido es min(TileSize.x, TileSize.z) / 2 - EdgeMargin (círculo inscrito: vale con
		-- cualquier giro de la casilla).
		EdgeMargin = 0.5,
		-- Distancia deseada entre jugadores vecinos (studs). Si con muchos jugadores no cabe dentro
		-- del radio permitido, se usa el radio máximo y la separación es la que permita el círculo.
		PreferredSpacing = 2.5,
	},

	-- Jugadores sin colisión entre sí durante la partida (PlayerCollisionService, modo Match).
	-- Implementado, pero sin probar con varios clientes en Studio.
	PlayerCollision = {
		-- Grupo de colisión de todas las partes de los personajes: no choca consigo mismo, sí con
		-- el resto del mundo (Default y cualquier otro grupo).
		GroupName = "MatchPlayers",
	},

	-- Solo para desarrollo en Studio. El servidor lo usa únicamente si RunService:IsStudio();
	-- en el juego publicado se ignora siempre.
	Dev = {
		-- nil = detección normal por PrivateServerId; "Match" fuerza el modo Match en Studio.
		ForceMode = "Match" :: "Match"?,
	},
}

return Config
