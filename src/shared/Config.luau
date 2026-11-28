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
		-- Separación permitida entre casillas consecutivas (studs).
		MinSeparation = 6,
		MaxSeparation = 10,
		-- Reparto exacto por tipo (suma = TotalTiles); 5 casillas Star.
		KindCounts = {
			Coins = 16,
			Loss = 5,
			Event = 7,
			Star = 5,
			Neutral = 3,
		},
	},
}

return Config
