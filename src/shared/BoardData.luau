--!strict
-- Datos del tablero de la isla (greybox). Sin APIs de Roblox, para poder probarlo con Lune.
-- El anillo es una lista literal; las casillas de atajo se calculan aquí a partir de Config.Board. Los límites y el reparto viven en Config.Board; Board.validate los exige.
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
-- Los atajos son libres (sin peaje) y cruzan el interior como arcos curvados hacia el centro
-- (Config.Board.ShortcutBulge): como cuerdas rectas sus extremos quedaban a ≈ 6,17 studs del
-- anillo (4-29, 9-32, 18-33, 23-36) y las casillas de 6×6 se solapaban.
local Config = require("./Config")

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
	{ id = 12, kind = "Event", position = { x = -27.36, y = 0, z = 21.82 }, next = { 13 } },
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
	{ id = 28, kind = "Event", position = { x = 34.12, y = 0, z = -7.79 }, next = { 1 } },
}

-- Posiciones de `count` casillas repartidas a igual paso sobre un arco de circunferencia que va
-- de la casilla `fromId` a la `toId` (sin incluirlas), con su punto medio desplazado `bulge` studs
-- desde el punto medio de la cuerda hacia el origen. Igual paso de ángulo = tramos iguales.
local function arcPositions(
	fromId: number,
	toId: number,
	count: number,
	bulge: number
): { Vector3Like }
	local from = BoardData[fromId].position
	local to = BoardData[toId].position
	local midX, midZ = (from.x + to.x) / 2, (from.z + to.z) / 2
	local halfChord = math.sqrt((to.x - from.x) ^ 2 + (to.z - from.z) ^ 2) / 2
	-- Dirección del punto medio hacia fuera (lejos del origen).
	local midRadius = math.sqrt(midX * midX + midZ * midZ)
	local outX, outZ = midX / midRadius, midZ / midRadius
	-- Radio del arco con flecha `bulge`; su centro queda hacia fuera para que el arco se curve
	-- hacia el origen.
	local arcRadius = (halfChord * halfChord + bulge * bulge) / (2 * bulge)
	local centerX = midX + outX * (arcRadius - bulge)
	local centerZ = midZ + outZ * (arcRadius - bulge)
	local startAngle = math.atan2(from.z - centerZ, from.x - centerX)
	local endAngle = math.atan2(to.z - centerZ, to.x - centerX)
	-- Recorrido angular más corto (el arco menor, el que pasa junto al punto medio).
	local sweep = (endAngle - startAngle + math.pi) % (2 * math.pi) - math.pi
	local positions: { Vector3Like } = {}
	for step = 1, count do
		local angle = startAngle + sweep * step / (count + 1)
		table.insert(positions, {
			x = centerX + arcRadius * math.cos(angle),
			y = from.y,
			z = centerZ + arcRadius * math.sin(angle),
		})
	end
	return positions
end

-- Atajos: bifurcación, unión y tipos de sus casillas en orden (ids consecutivos tras el anillo).
-- Riesgo y recompensa: cada atajo lleva exactamente una Star y una Loss (BoardSpec lo exige).
-- Para mantener Config.Board.KindCounts, la Loss del atajo A salió de la casilla 12 del anillo
-- (ahora Event) y la Star del atajo B, de la 28 (ahora Event).
local SHORTCUTS: { { from: number, to: number, kinds: { TileKind } } } = {
	{ from = 3, to = 10, kinds = { "Coins", "Loss", "Star", "Coins" } },
	{ from = 17, to = 24, kinds = { "Coins", "Loss", "Star", "Coins" } },
}

for _, shortcut in SHORTCUTS do
	local positions =
		arcPositions(shortcut.from, shortcut.to, #shortcut.kinds, Config.Board.ShortcutBulge)
	for index, kind in shortcut.kinds do
		local id = #BoardData + 1
		local nextId = if index == #shortcut.kinds then shortcut.to else id + 1
		table.insert(
			BoardData,
			{ id = id, kind = kind, position = positions[index], next = { nextId } }
		)
	end
end

return BoardData
