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
}

return Config
