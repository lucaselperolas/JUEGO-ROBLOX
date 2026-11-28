--!strict
-- Datos del tablero de la isla (greybox). Solo datos: sin APIs de Roblox, para poder
-- probarlo con Lune. Los límites y el reparto viven en Config.Board; Board.validate los exige.
--
-- Formato (lista ordenada; el índice coincide con `id`, empezando en 1):
--   id       número único de la casilla (1 = salida).
--   kind     "Coins" | "Loss" | "Star" | "Event" | "Neutral".
--   position coordenadas en studs, centro del anillo en el origen, y = 0 (suelo).
--            Casillas del anillo en sentido horario visto desde arriba: x = R·cos(a),
--            z = R·sin(a) con a creciente (con +Z hacia el jugador, avanza en horario).
--   next     ids a los que se puede avanzar; 2 elementos = bifurcación (el jugador elige).
--
-- Topología: anillo 1..28 (28 → 1). Atajo A: 3 → 29..32 → 10. Atajo B: 17 → 33..36 → 24.
-- En las bifurcaciones (3 y 17) next[1] sigue por el anillo y next[2] entra al atajo.
-- Los atajos son libres (sin peaje) y cruzan el interior como cuerdas del anillo.
export type TileKind = "Coins" | "Loss" | "Star" | "Event" | "Neutral"

export type Vector3Like = { x: number, y: number, z: number }

export type Tile = {
	id: number,
	kind: TileKind,
	position: Vector3Like,
	next: { number },
}

local BoardData: { Tile } = {
	{ id = 1, kind = "Neutral", position = { x = 35, y = 0, z = 0 }, next = { 2 } },
	{ id = 2, kind = "Coins", position = { x = 34.12, y = 0, z = 7.79 }, next = { 3 } },
	{ id = 3, kind = "Neutral", position = { x = 31.53, y = 0, z = 15.19 }, next = { 4, 29 } },
	{ id = 4, kind = "Coins", position = { x = 27.36, y = 0, z = 21.82 }, next = { 5 } },
	{ id = 5, kind = "Loss", position = { x = 21.82, y = 0, z = 27.36 }, next = { 6 } },
	{ id = 6, kind = "Coins", position = { x = 15.19, y = 0, z = 31.53 }, next = { 7 } },
	{ id = 7, kind = "Event", position = { x = 7.79, y = 0, z = 34.12 }, next = { 8 } },
	{ id = 8, kind = "Star", position = { x = 0, y = 0, z = 35 }, next = { 9 } },
	{ id = 9, kind = "Coins", position = { x = -7.79, y = 0, z = 34.12 }, next = { 10 } },
	{ id = 10, kind = "Event", position = { x = -15.19, y = 0, z = 31.53 }, next = { 11 } },
	{ id = 11, kind = "Coins", position = { x = -21.82, y = 0, z = 27.36 }, next = { 12 } },
	{ id = 12, kind = "Loss", position = { x = -27.36, y = 0, z = 21.82 }, next = { 13 } },
	{ id = 13, kind = "Coins", position = { x = -31.53, y = 0, z = 15.19 }, next = { 14 } },
	{ id = 14, kind = "Star", position = { x = -34.12, y = 0, z = 7.79 }, next = { 15 } },
	{ id = 15, kind = "Event", position = { x = -35, y = 0, z = 0 }, next = { 16 } },
	{ id = 16, kind = "Coins", position = { x = -34.12, y = 0, z = -7.79 }, next = { 17 } },
	{ id = 17, kind = "Neutral", position = { x = -31.53, y = 0, z = -15.19 }, next = { 18, 33 } },
	{ id = 18, kind = "Coins", position = { x = -27.36, y = 0, z = -21.82 }, next = { 19 } },
	{ id = 19, kind = "Loss", position = { x = -21.82, y = 0, z = -27.36 }, next = { 20 } },
	{ id = 20, kind = "Coins", position = { x = -15.19, y = 0, z = -31.53 }, next = { 21 } },
	{ id = 21, kind = "Event", position = { x = -7.79, y = 0, z = -34.12 }, next = { 22 } },
	{ id = 22, kind = "Star", position = { x = 0, y = 0, z = -35 }, next = { 23 } },
	{ id = 23, kind = "Coins", position = { x = 7.79, y = 0, z = -34.12 }, next = { 24 } },
	{ id = 24, kind = "Event", position = { x = 15.19, y = 0, z = -31.53 }, next = { 25 } },
	{ id = 25, kind = "Coins", position = { x = 21.82, y = 0, z = -27.36 }, next = { 26 } },
	{ id = 26, kind = "Loss", position = { x = 27.36, y = 0, z = -21.82 }, next = { 27 } },
	{ id = 27, kind = "Coins", position = { x = 31.53, y = 0, z = -15.19 }, next = { 28 } },
	{ id = 28, kind = "Star", position = { x = 34.12, y = 0, z = -7.79 }, next = { 1 } },
	{ id = 29, kind = "Coins", position = { x = 22.19, y = 0, z = 18.46 }, next = { 30 } },
	{ id = 30, kind = "Event", position = { x = 12.85, y = 0, z = 21.73 }, next = { 31 } },
	{ id = 31, kind = "Star", position = { x = 3.5, y = 0, z = 24.99 }, next = { 32 } },
	{ id = 32, kind = "Coins", position = { x = -5.84, y = 0, z = 28.26 }, next = { 10 } },
	{ id = 33, kind = "Coins", position = { x = -22.19, y = 0, z = -18.46 }, next = { 34 } },
	{ id = 34, kind = "Loss", position = { x = -12.85, y = 0, z = -21.73 }, next = { 35 } },
	{ id = 35, kind = "Event", position = { x = -3.5, y = 0, z = -24.99 }, next = { 36 } },
	{ id = 36, kind = "Coins", position = { x = 5.84, y = 0, z = -28.26 }, next = { 24 } },
}

return BoardData
