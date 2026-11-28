--!strict
-- Validación y consultas del tablero de la isla. Lógica pura: sin APIs de Roblox.
local BoardData = require("./BoardData")
local Config = require("./Config")

export type Tile = BoardData.Tile
export type TileKind = BoardData.TileKind

export type ErrorCode =
	"duplicate_id"
	| "empty_next"
	| "unknown_next"
	| "missing_start"
	| "wrong_tile_count"
	| "start_not_neutral"
	| "wrong_kind_count"
	| "bad_separation"
	| "tiles_too_close"
	| "unreachable_tile"
	| "dead_end"
	| "bad_position"
	| "duplicate_next"

export type Result = {
	ok: boolean,
	error: ErrorCode?,
}

local BoardConfig = Config.Board

local OK: Result = { ok = true, error = nil }

local function fail(code: ErrorCode): Result
	return { ok = false, error = code }
end

-- Luau no trae math.isfinite: NaN es el único valor distinto de sí mismo.
local function isFinite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

local function indexById(tiles: { Tile }): { [number]: Tile }
	local byId: { [number]: Tile } = {}
	for _, tile in tiles do
		byId[tile.id] = tile
	end
	return byId
end

local function distanceBetween(a: Tile, b: Tile): number
	local dx = a.position.x - b.position.x
	local dy = a.position.y - b.position.y
	local dz = a.position.z - b.position.z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Ids alcanzables desde `rootId` siguiendo `neighbors`.
local function reach(rootId: number, neighbors: { [number]: { number } }): { [number]: boolean }
	local seen: { [number]: boolean } = { [rootId] = true }
	local stack = { rootId }
	while #stack > 0 do
		local id = table.remove(stack) :: number
		for _, other in neighbors[id] or {} do
			if not seen[other] then
				seen[other] = true
				table.insert(stack, other)
			end
		end
	end
	return seen
end

local Board = {}

function Board.validate(tiles: { Tile }): Result
	-- Ids únicos.
	local byId: { [number]: Tile } = {}
	for _, tile in tiles do
		if byId[tile.id] ~= nil then
			return fail("duplicate_id")
		end
		byId[tile.id] = tile
	end

	-- Posiciones finitas: con NaN o infinito las comparaciones de distancia nunca fallan.
	for _, tile in tiles do
		local position = tile.position
		if not (isFinite(position.x) and isFinite(position.y) and isFinite(position.z)) then
			return fail("bad_position")
		end
	end

	-- Cada casilla tiene al menos un next, todos existen y ninguno se repite.
	for _, tile in tiles do
		if #tile.next == 0 then
			return fail("empty_next")
		end
		local seenNext: { [number]: boolean } = {}
		for _, nextId in tile.next do
			if byId[nextId] == nil then
				return fail("unknown_next")
			end
			if seenNext[nextId] then
				return fail("duplicate_next")
			end
			seenNext[nextId] = true
		end
	end

	local start = byId[BoardConfig.StartTileId]
	if start == nil then
		return fail("missing_start")
	end
	if #tiles ~= BoardConfig.TotalTiles then
		return fail("wrong_tile_count")
	end
	if start.kind ~= "Neutral" then
		return fail("start_not_neutral")
	end

	-- Reparto exacto por tipo (incluye las casillas Star).
	local counts: { [string]: number } = {}
	for _, tile in tiles do
		counts[tile.kind] = (counts[tile.kind] or 0) + 1
	end
	for kind, expected in BoardConfig.KindCounts do
		if (counts[kind] or 0) ~= expected then
			return fail("wrong_kind_count")
		end
	end
	for kind in counts do
		if (BoardConfig.KindCounts :: { [string]: number })[kind] == nil then
			return fail("wrong_kind_count")
		end
	end

	-- Separación entre casillas consecutivas.
	for _, tile in tiles do
		for _, nextId in tile.next do
			local gap = distanceBetween(tile, byId[nextId])
			if gap < BoardConfig.MinSeparation or gap > BoardConfig.MaxSeparation then
				return fail("bad_separation")
			end
		end
	end

	-- Todo es alcanzable desde la salida.
	local forward: { [number]: { number } } = {}
	local backward: { [number]: { number } } = {}
	for _, tile in tiles do
		forward[tile.id] = tile.next
		for _, nextId in tile.next do
			local incoming = backward[nextId]
			if incoming == nil then
				incoming = {}
				backward[nextId] = incoming
			end
			table.insert(incoming, tile.id)
		end
	end
	local reachable = reach(start.id, forward)
	for _, tile in tiles do
		if not reachable[tile.id] then
			return fail("unreachable_tile")
		end
	end

	-- Desde cualquier casilla se vuelve a la salida (sin callejones).
	local canReturn = reach(start.id, backward)
	for _, tile in tiles do
		if not canReturn[tile.id] then
			return fail("dead_end")
		end
	end

	-- Holgura entre casillas no enlazadas (va tras la topología: qué pares están enlazados
	-- depende de `next`). Con menos de MinTileClearance podrían solaparse.
	local linked: { [number]: { [number]: boolean } } = {}
	for _, tile in tiles do
		linked[tile.id] = linked[tile.id] or {}
		for _, nextId in tile.next do
			linked[nextId] = linked[nextId] or {}
			linked[tile.id][nextId] = true
			linked[nextId][tile.id] = true
		end
	end
	for i = 1, #tiles do
		for j = i + 1, #tiles do
			local a, b = tiles[i], tiles[j]
			if not linked[a.id][b.id] and distanceBetween(a, b) < BoardConfig.MinTileClearance then
				return fail("tiles_too_close")
			end
		end
	end

	return OK
end

-- Consultas sobre el tablero real (BoardData).
local byId = indexById(BoardData)

function Board.tile(id: number): Tile?
	return byId[id]
end

-- Copia: el llamador no puede alterar los datos del tablero.
function Board.nextOptions(id: number): { number }
	local tile = byId[id]
	if tile == nil then
		return {}
	end
	return table.clone(tile.next)
end

local function requireTile(id: number): Tile
	local tile = byId[id]
	if tile == nil then
		error(`casilla desconocida: {id}`, 3)
	end
	return tile
end

-- Avanza `steps` casillas desde `startId`. En las bifurcaciones llama a
-- chooseBranch(opciones) y debe devolver uno de los ids ofrecidos.
-- Devuelve la ruta: [startId, casilla tras el paso 1, ..., casilla final] (steps + 1 ids).
function Board.walk(
	startId: number,
	steps: number,
	chooseBranch: ({ number }) -> number
): { number }
	if
		not isFinite(steps)
		or steps ~= math.floor(steps)
		or steps < 0
		or steps > BoardConfig.MaxWalkSteps
	then
		error(`nº de pasos inválido: {steps} (entero entre 0 y {BoardConfig.MaxWalkSteps})`, 2)
	end
	local current = requireTile(startId)
	local path = { current.id }
	for _ = 1, steps do
		local nextId = current.next[1]
		if #current.next > 1 then
			local options = table.clone(current.next)
			nextId = chooseBranch(options)
			if not table.find(current.next, nextId) then
				error(`elección inválida en la bifurcación {current.id}: {tostring(nextId)}`, 2)
			end
		end
		current = requireTile(nextId)
		table.insert(path, current.id)
	end
	return path
end

function Board.distance(a: number, b: number): number
	return distanceBetween(requireTile(a), requireTile(b))
end

-- Longitud total (studs) de una ruta de ids.
function Board.pathLength(path: { number }): number
	local total = 0
	for index = 2, #path do
		total += Board.distance(path[index - 1], path[index])
	end
	return total
end

return Board
