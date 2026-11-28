--!strict
local Board = require("../../src/shared/Board")
local BoardData = require("../../src/shared/BoardData")
local Config = require("../../src/shared/Config")
local Runner = require("../Runner")

local BoardConfig = Config.Board

-- Copia profunda del tablero real para poder romperla en cada caso.
local function cloneTiles(): { BoardData.Tile }
	local copy: { BoardData.Tile } = {}
	for _, tile in BoardData do
		local nextIds: { number } = {}
		for _, id in tile.next do
			table.insert(nextIds, id)
		end
		table.insert(copy, {
			id = tile.id,
			kind = tile.kind,
			position = { x = tile.position.x, y = tile.position.y, z = tile.position.z },
			next = nextIds,
		})
	end
	return copy
end

local function findTile(tiles: { BoardData.Tile }, id: number): BoardData.Tile
	for _, tile in tiles do
		if tile.id == id then
			return tile
		end
	end
	error(`casilla {id} no encontrada`)
end

local function firstOption(options: { number }): number
	return options[1]
end

local function lastOption(options: { number }): number
	return options[#options]
end

local function expectError(tiles: { BoardData.Tile }, code: string)
	local result = Board.validate(tiles)
	Runner.isFalse(result.ok, "se esperaba tablero inválido")
	Runner.eq(result.error, code)
end

return function(runner: Runner.Runner)
	local function describe(name: string, define: () -> ())
		Runner.describe(runner, name, define)
	end
	local function test(name: string, fn: () -> ())
		Runner.test(runner, name, fn)
	end

	describe("Board.validate", function()
		test("el tablero real es válido", function()
			local result = Board.validate(BoardData)
			Runner.isTrue(result.ok, tostring(result.error))
			Runner.isNil(result.error)
		end)

		test("rechaza ids duplicados", function()
			local tiles = cloneTiles()
			findTile(tiles, 5).id = 4
			expectError(tiles, "duplicate_id")
		end)

		test("rechaza next que apunta a una casilla inexistente", function()
			local tiles = cloneTiles()
			table.insert(findTile(tiles, 6).next, 999)
			expectError(tiles, "unknown_next")
		end)

		test("rechaza una casilla sin next", function()
			local tiles = cloneTiles()
			findTile(tiles, 6).next = {}
			expectError(tiles, "empty_next")
		end)

		test("rechaza una casilla aislada (inalcanzable desde la salida)", function()
			local tiles = cloneTiles()
			-- Quita la entrada al primer tramo de atajo: sus casillas quedan inalcanzables.
			local fork = findTile(tiles, 3)
			fork.next = { 4 }
			expectError(tiles, "unreachable_tile")
		end)

		test("rechaza un callejón (casilla desde la que no se vuelve a la salida)", function()
			local tiles = cloneTiles()
			-- La casilla 28 vuelve a la 27 en lugar de a la salida: 27 y 28 forman un bucle.
			findTile(tiles, 28).next = { 27 }
			findTile(tiles, 27).next = { 28 }
			expectError(tiles, "dead_end")
		end)

		test("rechaza un nº de casillas distinto del configurado", function()
			local tiles = cloneTiles()
			table.remove(tiles, #tiles)
			-- Evita que el fallo sea otro: la casilla 36 ya no existe, se redirige su entrada.
			findTile(tiles, 35).next = { 24 }
			expectError(tiles, "wrong_tile_count")
		end)

		test("rechaza un reparto por tipo incorrecto", function()
			local tiles = cloneTiles()
			findTile(tiles, 2).kind = "Loss"
			expectError(tiles, "wrong_kind_count")
		end)

		test("rechaza separación demasiado corta entre consecutivas", function()
			local tiles = cloneTiles()
			local moved = findTile(tiles, 10)
			moved.position = { x = moved.position.x * 0.5, y = 0, z = moved.position.z * 0.5 }
			expectError(tiles, "bad_separation")
		end)

		test("rechaza separación demasiado larga entre consecutivas", function()
			local tiles = cloneTiles()
			local moved = findTile(tiles, 10)
			moved.position = { x = moved.position.x * 2, y = 0, z = moved.position.z * 2 }
			expectError(tiles, "bad_separation")
		end)

		test("rechaza casillas no enlazadas demasiado cerca (el antiguo atajo recto)", function()
			local tiles = cloneTiles()
			-- Posiciones del atajo A cuando era una cuerda recta de 3 a 10: sus extremos quedaban a
			-- ≈ 6,17 studs de las casillas 4 y 9 del anillo (las separaciones seguían siendo válidas).
			local straight = {
				[29] = { x = 22.19, z = 18.46 },
				[30] = { x = 12.85, z = 21.73 },
				[31] = { x = 3.5, z = 24.99 },
				[32] = { x = -5.84, z = 28.26 },
			}
			for id, position in straight do
				findTile(tiles, id).position = { x = position.x, y = 0, z = position.z }
			end
			expectError(tiles, "tiles_too_close")
		end)

		test("rechaza posiciones no finitas (NaN e infinito)", function()
			local nan = math.huge - math.huge
			for _, bad in { nan, math.huge, -math.huge } do
				for _, axis in { "x", "y", "z" } do
					local tiles = cloneTiles()
					local position = findTile(tiles, 6).position
					position[axis] = bad
					expectError(tiles, "bad_position")
				end
			end
		end)

		test("rechaza next con ids duplicados", function()
			local tiles = cloneTiles()
			findTile(tiles, 6).next = { 7, 7 }
			expectError(tiles, "duplicate_next")
		end)

		test("rechaza que falte la casilla de salida", function()
			local tiles = cloneTiles()
			findTile(tiles, BoardConfig.StartTileId).id = 1000
			findTile(tiles, 28).next = { 1000 }
			expectError(tiles, "missing_start")
		end)

		test("rechaza que la salida no sea Neutral", function()
			local tiles = cloneTiles()
			findTile(tiles, BoardConfig.StartTileId).kind = "Coins"
			findTile(tiles, 2).kind = "Neutral"
			expectError(tiles, "start_not_neutral")
		end)
	end)

	describe("BoardData", function()
		test("tiene el nº de casillas configurado con ids 1..N únicos", function()
			Runner.eq(#BoardData, BoardConfig.TotalTiles)
			Runner.eq(
				BoardConfig.TotalTiles,
				BoardConfig.RingTileCount
					+ BoardConfig.ShortcutCount * BoardConfig.ShortcutTileCount
			)
			for index, tile in BoardData do
				Runner.eq(tile.id, index)
			end
		end)

		test("el reparto por tipo coincide con la config", function()
			local counts: { [string]: number } = {}
			for _, tile in BoardData do
				counts[tile.kind] = (counts[tile.kind] or 0) + 1
			end
			for kind, expected in BoardConfig.KindCounts do
				Runner.eq(counts[kind], expected, kind)
			end
			Runner.eq(counts.Star, 5)
		end)

		test("cada atajo tiene exactamente 1 Star y 1 Loss (riesgo y recompensa)", function()
			for shortcut = 1, BoardConfig.ShortcutCount do
				local firstId = BoardConfig.RingTileCount
					+ (shortcut - 1) * BoardConfig.ShortcutTileCount
					+ 1
				local counts: { [string]: number } = {}
				for id = firstId, firstId + BoardConfig.ShortcutTileCount - 1 do
					local tile = Board.tile(id)
					assert(tile, `falta la casilla {id}`)
					counts[tile.kind] = (counts[tile.kind] or 0) + 1
				end
				Runner.eq(counts.Star or 0, 1, `Star en el atajo {shortcut}`)
				Runner.eq(counts.Loss or 0, 1, `Loss en el atajo {shortcut}`)
			end
		end)

		test("las Star del anillo distan al menos 4 casillas entre sí (circular)", function()
			local stars: { number } = {}
			for id = 1, BoardConfig.RingTileCount do
				local tile = Board.tile(id)
				assert(tile, `falta la casilla {id}`)
				if tile.kind == "Star" then
					table.insert(stars, id)
				end
			end
			Runner.isTrue(#stars >= 2, `pocas Star en el anillo: {#stars}`)
			for index, id in stars do
				local nextStar = stars[index % #stars + 1]
				local gap = (nextStar - id) % BoardConfig.RingTileCount
				Runner.isTrue(gap >= 4, `Star {id} y {nextStar} a {gap} casillas`)
			end
		end)

		test("la salida es la casilla 1 y es Neutral", function()
			local start = Board.tile(BoardConfig.StartTileId)
			assert(start, "falta la salida")
			Runner.eq(start.id, 1)
			Runner.eq(start.kind, "Neutral")
		end)

		test("el anillo está a la distancia del radio y con y = 0", function()
			for id = 1, BoardConfig.RingTileCount do
				local tile = Board.tile(id)
				assert(tile, "falta casilla")
				local radius = math.sqrt(tile.position.x ^ 2 + tile.position.z ^ 2)
				Runner.isTrue(
					math.abs(radius - BoardConfig.Radius) < 0.1,
					`radio de {id}: {radius}`
				)
				Runner.eq(tile.position.y, 0)
			end
		end)

		test("solo hay 2 bifurcaciones y tienen 2 opciones", function()
			local forks: { number } = {}
			for _, tile in BoardData do
				if #tile.next > 1 then
					Runner.eq(#tile.next, 2)
					table.insert(forks, tile.id)
				end
			end
			Runner.eq(#forks, BoardConfig.ShortcutCount)
		end)

		test("la separación real entre consecutivas está dentro de los límites", function()
			for _, tile in BoardData do
				for _, nextId in tile.next do
					local gap = Board.distance(tile.id, nextId)
					Runner.isTrue(gap >= BoardConfig.MinSeparation, `{tile.id}->{nextId}: {gap}`)
					Runner.isTrue(gap <= BoardConfig.MaxSeparation, `{tile.id}->{nextId}: {gap}`)
				end
			end
		end)

		test(
			"MinTileClearance basta para que dos casillas giradas como sea no se toquen",
			function()
				-- Dos casillas no se tocan con cualquier giro si sus centros distan más que la suma de
				-- sus semidiagonales, es decir, una diagonal completa; se exige además 1 stud de margen.
				local size = Config.Greybox.TileSize
				local diagonal = math.sqrt(size.x ^ 2 + size.z ^ 2)
				Runner.isTrue(
					BoardConfig.MinTileClearance >= diagonal + 1,
					`MinTileClearance {BoardConfig.MinTileClearance} < diagonal {diagonal} + 1`
				)
			end
		)

		test("ninguna pareja de casillas no enlazadas está a menos de MinTileClearance", function()
			local linked: { [string]: boolean } = {}
			for _, tile in BoardData do
				for _, nextId in tile.next do
					linked[`{math.min(tile.id, nextId)}-{math.max(tile.id, nextId)}`] = true
				end
			end
			for _, a in BoardData do
				for _, b in BoardData do
					if a.id < b.id and not linked[`{a.id}-{b.id}`] then
						local distance = Board.distance(a.id, b.id)
						Runner.isTrue(
							distance >= BoardConfig.MinTileClearance,
							`{a.id} y {b.id}: {distance}`
						)
					end
				end
			end
		end)
	end)

	describe("Board.tile y Board.nextOptions", function()
		test("tile devuelve la casilla o nil si no existe", function()
			local tile = Board.tile(5)
			assert(tile, "falta la casilla 5")
			Runner.eq(tile.id, 5)
			Runner.isNil(Board.tile(0))
			Runner.isNil(Board.tile(BoardConfig.TotalTiles + 1))
		end)

		test("nextOptions de una casilla normal tiene una opción", function()
			Runner.eq(Board.nextOptions(5), { 6 })
		end)

		test("nextOptions de una bifurcación tiene dos opciones", function()
			Runner.eq(#Board.nextOptions(3), 2)
			Runner.eq(#Board.nextOptions(17), 2)
		end)

		test("el anillo se cierra: la última casilla vuelve a la salida", function()
			Runner.eq(Board.nextOptions(BoardConfig.RingTileCount), { BoardConfig.StartTileId })
		end)

		test("nextOptions de un id inexistente es una lista vacía", function()
			Runner.eq(Board.nextOptions(999), {})
		end)
	end)

	describe("Board.walk", function()
		test("sin bifurcación avanza paso a paso e incluye la salida", function()
			local chosen = 0
			local path = Board.walk(5, 3, function(options: { number }): number
				chosen += 1
				return options[1]
			end)
			Runner.eq(path, { 5, 6, 7, 8 })
			Runner.eq(chosen, 0, "no debe preguntar fuera de bifurcaciones")
		end)

		test("cierra el anillo al pasar por la última casilla", function()
			local path = Board.walk(27, 3, firstOption)
			Runner.eq(path, { 27, 28, 1, 2 })
		end)

		test("0 pasos devuelve solo la casilla inicial", function()
			Runner.eq(Board.walk(5, 0, firstOption), { 5 })
		end)

		test("en la bifurcación llama a chooseBranch con las opciones", function()
			local seen: { { number } } = {}
			local path = Board.walk(2, 3, function(options: { number }): number
				table.insert(seen, options)
				return options[1]
			end)
			Runner.eq(#seen, 1)
			Runner.eq(seen[1], Board.nextOptions(3))
			Runner.eq(path[1], 2)
			Runner.eq(path[2], 3)
			Runner.eq(#path, 4)
		end)

		test("la elección determina el camino (anillo o atajo)", function()
			local options = Board.nextOptions(3)
			local viaFirst = Board.walk(3, 1, firstOption)
			local viaLast = Board.walk(3, 1, lastOption)
			Runner.eq(viaFirst[2], options[1])
			Runner.eq(viaLast[2], options[2])
			Runner.isTrue(viaFirst[2] ~= viaLast[2])
		end)

		test("con el mismo nº de pasos, atajo y anillo terminan en casillas distintas", function()
			for _, fork in { 3, 17 } do
				for steps = 1, BoardConfig.ShortcutTileCount + 1 do
					local ring = Board.walk(fork, steps, firstOption)
					local shortcut = Board.walk(fork, steps, lastOption)
					Runner.isTrue(
						ring[#ring] ~= shortcut[#shortcut],
						`bifurcación {fork}, {steps} pasos`
					)
				end
			end
		end)

		test("el atajo vuelve a unirse al anillo", function()
			local shortcut = Board.walk(3, BoardConfig.ShortcutTileCount + 1, lastOption)
			Runner.eq(shortcut[#shortcut], 10)
			local ringIds: { [number]: boolean } = {}
			for id = 1, BoardConfig.RingTileCount do
				ringIds[id] = true
			end
			Runner.isTrue(ringIds[shortcut[#shortcut]] == true)
		end)

		test("el atajo es más corto en pasos que el anillo entre los mismos extremos", function()
			-- Cuenta los pasos que hacen falta para llegar a la unión 10 desde la bifurcación 3.
			local function stepsToReach(target: number, choose: ({ number }) -> number): number
				for steps = 1, BoardConfig.MaxWalkSteps do
					local path = Board.walk(3, steps, choose)
					if path[#path] == target then
						return steps
					end
				end
				error(`no se llega a {target} en {BoardConfig.MaxWalkSteps} pasos`)
			end
			local shortcutSteps = stepsToReach(10, lastOption)
			local ringSteps = stepsToReach(10, firstOption)
			Runner.eq(ringSteps, 7)
			Runner.eq(shortcutSteps, BoardConfig.ShortcutTileCount + 1)
			Runner.isTrue(shortcutSteps < ringSteps)
		end)

		test("rechaza un nº de pasos no entero, negativo, no finito o excesivo", function()
			local nan = math.huge - math.huge
			local invalid = {
				2.5,
				-3,
				-1,
				nan,
				math.huge,
				-math.huge,
				1e9,
				BoardConfig.MaxWalkSteps + 1,
			}
			for _, steps in invalid do
				local ok, message = pcall(Board.walk, 5, steps, firstOption)
				Runner.isFalse(ok, `steps {steps} debería dar error`)
				Runner.isTrue(
					string.find(tostring(message), "pasos", 1, true) ~= nil,
					`mensaje poco claro para steps {steps}: {message}`
				)
			end
		end)

		test("acepta hasta MaxWalkSteps pasos y MaxWalkSteps cubre cualquier tirada", function()
			Runner.isTrue(BoardConfig.MaxWalkSteps >= Config.Turn.DiceMax)
			local path = Board.walk(5, BoardConfig.MaxWalkSteps, firstOption)
			Runner.eq(#path, BoardConfig.MaxWalkSteps + 1)
		end)

		test("un id inicial inexistente da error", function()
			local ok = pcall(Board.walk, 999, 1, firstOption)
			Runner.isFalse(ok)
		end)

		test("una elección fuera de las opciones da error", function()
			local ok = pcall(Board.walk, 3, 1, function(_options: { number }): number
				return 999
			end)
			Runner.isFalse(ok)
		end)

		test("recorre 1 vuelta completa del anillo sin salirse de él", function()
			local function ringOnly(options: { number }): number
				-- Siempre por el anillo: la opción de menor id es la del anillo.
				local best = options[1]
				for _, id in options do
					best = math.min(best, id)
				end
				return best
			end
			-- Una vuelta (28) supera MaxWalkSteps: se recorre en tramos encadenados.
			local current = 1
			local walked = 0
			while walked < BoardConfig.RingTileCount do
				local chunk = math.min(BoardConfig.MaxWalkSteps, BoardConfig.RingTileCount - walked)
				local path = Board.walk(current, chunk, ringOnly)
				Runner.eq(#path, chunk + 1)
				current = path[#path]
				walked += chunk
			end
			Runner.eq(walked, BoardConfig.RingTileCount)
			Runner.eq(current, 1)
		end)

		test(
			"todo tiro posible del dado desde cualquier casilla acaba en una casilla válida",
			function()
				for _, tile in BoardData do
					for steps = Config.Turn.DiceMin, Config.Turn.DiceMax do
						for _, pick in { firstOption, lastOption } do
							local path = Board.walk(tile.id, steps, pick)
							Runner.eq(#path, steps + 1)
							Runner.isTrue(Board.tile(path[#path]) ~= nil)
						end
					end
				end
			end
		)
	end)

	describe("Board.distance y Board.pathLength", function()
		test("distancia euclídea entre casillas opuestas del anillo", function()
			-- Las casillas 1 y 15 son diametralmente opuestas en un anillo de 28.
			local distance = Board.distance(1, 15)
			Runner.isTrue(math.abs(distance - 2 * BoardConfig.Radius) < 0.1, tostring(distance))
		end)

		test("distancia a sí misma es 0 y es simétrica", function()
			Runner.eq(Board.distance(4, 4), 0)
			Runner.eq(Board.distance(4, 20), Board.distance(20, 4))
		end)

		test("distancia con id inexistente da error", function()
			local ok = pcall(Board.distance, 1, 999)
			Runner.isFalse(ok)
		end)

		test("pathLength suma los tramos", function()
			local path = Board.walk(5, 3, firstOption)
			local expected = Board.distance(5, 6) + Board.distance(6, 7) + Board.distance(7, 8)
			Runner.isTrue(math.abs(Board.pathLength(path) - expected) < 1e-9)
		end)

		test("pathLength de una ruta vacía o de una casilla es 0", function()
			Runner.eq(Board.pathLength({}), 0)
			Runner.eq(Board.pathLength({ 5 }), 0)
		end)

		test("el atajo mide menos que el tramo equivalente del anillo", function()
			local ring = Board.walk(3, 7, firstOption)
			local shortcut = Board.walk(3, BoardConfig.ShortcutTileCount + 1, lastOption)
			Runner.isTrue(Board.pathLength(shortcut) < Board.pathLength(ring))
		end)
	end)
end
