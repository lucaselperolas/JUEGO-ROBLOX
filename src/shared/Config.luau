--!strict
-- Configuración de balance compartida. Sin números mágicos en el resto del código.
local Config = {
	GameName = "JUEGO-ROBLOX",

	Match = {
		MinPlayers = 2,
		MaxPlayers = 8,
		RoundCount = 6,
	},

	Turn = {
		TimeLimitSeconds = 10,
		DiceMin = 1,
		DiceMax = 6,
	},
}

return Config
