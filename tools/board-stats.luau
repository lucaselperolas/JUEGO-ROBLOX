--!strict
-- Mide el tablero (longitudes, atajos, tiempos de desplazamiento y duración estimada de partida).
-- Ejecutar desde la raíz del repo: lune run tools/board-stats
-- Solo lectura: no modifica ningún dato. Los números de docs/MAPA.md salen de aquí.
local Board = require("../src/shared/Board")
local BoardData = require("../src/shared/BoardData")
local Config = require("../src/shared/Config")

-- Parámetros de medición. Todo lo marcado [SUPOSICIÓN] no sale del código del juego.
local WALK_SPEED = 16 -- studs/s [medido en Studio el 2026-11-28: Humanoid.WalkSpeed = 16, JumpPower 50]
local HOP_PAUSE = 0.35 -- s de pausa/salto por casilla [SUPOSICIÓN de diseño]
local AVG_DECISION_SECONDS = 4 -- s que tarda de media un jugador en tirar el dado [SUPOSICIÓN]
local TURN_OVERHEAD_SECONDS = 2 -- s de cámara + resolver la casilla por turno [SUPOSICIÓN]
local REALISTIC_MINIGAME_SECONDS = 45 -- s [GDD: duraciones de 30 a 60 s]
local PLAYERS = Config.Match.MaxPlayers
local ROUNDS = Config.Match.RoundCount
local TARGET_MIN_MINUTES = 15 -- GDD sección 1
local TARGET_MAX_MINUTES = 20

local RING_COUNT = Config.Board.RingTileCount
local DICE_MIN = Config.Turn.DiceMin
local DICE_MAX = Config.Turn.DiceMax

-- Decimales con coma, como en la documentación.
local function fmt(value: number, decimals: number): string
	local text = string.format(`%.{decimals}f`, value)
	return (string.gsub(text, "%.", ","))
end

local function section(title: string)
	print("")
	print(`== {title} ==`)
end

local function pad(text: string, width: number): string
	return text .. string.rep(" ", math.max(0, width - #text))
end

-- 1. Casillas ---------------------------------------------------------------------------------
section("Casillas (id, tipo, x, y, z, next)")
for _, tile in BoardData do
	local nextText = table.concat(tile.next, ",")
	print(
		`{pad(tostring(tile.id), 3)} {pad(tile.kind, 8)} x={fmt(tile.position.x, 2)} y={fmt(
			tile.position.y,
			2
		)} z={fmt(tile.position.z, 2)} next={nextText}`
	)
end

-- 2. Tramos del anillo --------------------------------------------------------------------------
section("Tramos del anillo (casilla -> siguiente)")
local ringTotal = 0
local ringMin, ringMax = math.huge, 0
local segmentLength: { [number]: number } = {} -- por casilla de origen
for id = 1, RING_COUNT do
	local nextId = if id == RING_COUNT then 1 else id + 1
	local length = Board.distance(id, nextId)
	segmentLength[id] = length
	ringTotal += length
	ringMin = math.min(ringMin, length)
	ringMax = math.max(ringMax, length)
	print(`{pad(`{id}->{nextId}`, 7)} {fmt(length, 3)} studs`)
end
print(`Longitud del anillo completo: {fmt(ringTotal, 2)} studs ({RING_COUNT} tramos)`)
print(
	`Tramo mínimo / máximo / medio: {fmt(ringMin, 3)} / {fmt(ringMax, 3)} / {fmt(
		ringTotal / RING_COUNT,
		3
	)} studs`
)
print(
	`Tiempo de una vuelta caminando a {WALK_SPEED} studs/s (sin pausas): {fmt(
		ringTotal / WALK_SPEED,
		2
	)} s`
)

-- 3. Atajos ---------------------------------------------------------------------------------------
type Shortcut = { name: string, entry: number, exit: number, path: { number } }
-- Se deducen de BoardData: cada bifurcación entra al atajo por su último `next` y se sigue hasta
-- volver a una casilla del anillo (id <= RingTileCount).
local shortcuts: { Shortcut } = {}
for _, tile in BoardData do
	if #tile.next > 1 then
		local path = { tile.id }
		local id = tile.next[#tile.next]
		while id > RING_COUNT do
			table.insert(path, id)
			local current = Board.tile(id)
			assert(current, `falta la casilla {id}`)
			id = current.next[1]
		end
		table.insert(path, id)
		table.insert(shortcuts, {
			name = string.char(string.byte("A") + #shortcuts),
			entry = tile.id,
			exit = id,
			path = path,
		})
	end
end

section("Atajos frente al tramo del anillo que saltan")
for _, shortcut in shortcuts do
	local shortcutLength = Board.pathLength(shortcut.path)
	local ringPath: { number } = {}
	local id = shortcut.entry
	while id ~= shortcut.exit do
		table.insert(ringPath, id)
		id = if id == RING_COUNT then 1 else id + 1
	end
	table.insert(ringPath, shortcut.exit)
	local ringLength = Board.pathLength(ringPath)
	local shortcutSteps = #shortcut.path - 1
	local ringSteps = #ringPath - 1
	print(
		`Atajo {shortcut.name} ({shortcut.entry} -> {shortcut.exit}): {shortcutSteps} pasos, {fmt(
			shortcutLength,
			2
		)} studs`
	)
	print(
		`  Anillo {shortcut.entry} -> {shortcut.exit}: {ringSteps} pasos, {fmt(ringLength, 2)} studs`
	)
	print(
		`  Ahorro: {ringSteps - shortcutSteps} casillas, {fmt(ringLength - shortcutLength, 2)} studs ({fmt(
			(1 - shortcutLength / ringLength) * 100,
			1
		)} %), {fmt(
			(ringLength - shortcutLength) / WALK_SPEED + (ringSteps - shortcutSteps) * HOP_PAUSE,
			2
		)} s con pausas`
	)
	local hopMin, hopMax = math.huge, 0
	for index = 2, #shortcut.path do
		local hop = Board.distance(shortcut.path[index - 1], shortcut.path[index])
		hopMin = math.min(hopMin, hop)
		hopMax = math.max(hopMax, hop)
	end
	print(
		`  Separación entre casillas del atajo (mín / máx): {fmt(hopMin, 2)} / {fmt(hopMax, 2)} studs`
	)
end

-- 4. Distancias -----------------------------------------------------------------------------------
section("Distancias entre casillas")
local maxPair, maxA, maxB = 0, 0, 0
local minPair = math.huge
local minA, minB = 0, 0
for _, a in BoardData do
	for _, b in BoardData do
		if a.id < b.id then
			local distance = Board.distance(a.id, b.id)
			if distance > maxPair then
				maxPair, maxA, maxB = distance, a.id, b.id
			end
			if distance < minPair then
				minPair, minA, minB = distance, a.id, b.id
			end
		end
	end
end
print(`Máxima en línea recta: {fmt(maxPair, 2)} studs (casillas {maxA} y {maxB})`)
print(`Mínima en línea recta: {fmt(minPair, 2)} studs (casillas {minA} y {minB})`)
local hopMinAll, hopMaxAll = math.huge, 0
for _, tile in BoardData do
	for _, nextId in tile.next do
		local hop = Board.distance(tile.id, nextId)
		hopMinAll = math.min(hopMinAll, hop)
		hopMaxAll = math.max(hopMaxAll, hop)
	end
end
print(
	`Separación entre casillas consecutivas (mín / máx): {fmt(hopMinAll, 2)} / {fmt(hopMaxAll, 2)} studs`
)
print(`Límites de Config.Board: {Config.Board.MinSeparation} a {Config.Board.MaxSeparation} studs`)

-- Radio de cada casilla respecto al origen (centro del anillo).
local ringRadiusMin, ringRadiusMax = math.huge, 0
local shortcutRadiusMin = math.huge
for _, tile in BoardData do
	local radius = math.sqrt(tile.position.x ^ 2 + tile.position.z ^ 2)
	if tile.id <= RING_COUNT then
		ringRadiusMin = math.min(ringRadiusMin, radius)
		ringRadiusMax = math.max(ringRadiusMax, radius)
	else
		shortcutRadiusMin = math.min(shortcutRadiusMin, radius)
	end
end
print(
	`Radio de las casillas del anillo (mín / máx): {fmt(ringRadiusMin, 2)} / {fmt(
		ringRadiusMax,
		2
	)} studs`
)
print(
	`Radio mínimo de las casillas de atajo (lo más cerca del centro): {fmt(shortcutRadiusMin, 2)} studs`
)

-- Casillas NO consecutivas que quedan cerca (riesgo de solapar las losetas de 6x6).
local TILE_SIZE = Config.Greybox.TileSize.x -- studs, lado de la casilla (cuadrada: x = z)
local NEAR_LIMIT = 12
local adjacent: { [string]: boolean } = {}
for _, tile in BoardData do
	for _, nextId in tile.next do
		adjacent[`{math.min(tile.id, nextId)}-{math.max(tile.id, nextId)}`] = true
	end
end
print(
	`Pares no consecutivos a menos de {NEAR_LIMIT} studs (centro a centro; hueco = distancia - {TILE_SIZE}):`
)
for _, a in BoardData do
	for _, b in BoardData do
		if a.id < b.id and not adjacent[`{a.id}-{b.id}`] then
			local distance = Board.distance(a.id, b.id)
			if distance < NEAR_LIMIT then
				print(
					`  {a.id} y {b.id}: {fmt(distance, 2)} studs, hueco {fmt(
						distance - TILE_SIZE,
						2
					)} studs`
				)
			end
		end
	end
end

-- 5. Tiempos de desplazamiento -----------------------------------------------------------------
-- Para cada tirada se camina desde las 36 casillas con dos políticas de bifurcación:
--   anillo: siempre next[1] (no entra a los atajos); atajo: siempre next[2] en las bifurcaciones.
-- Las tiradas que parten de una casilla de atajo no tienen bifurcación hasta volver al anillo.
type Policy = ({ number }) -> number
local policies: { { name: string, choose: Policy } } = {
	{
		name = "anillo",
		choose = function(options: { number }): number
			return options[1]
		end,
	},
	{
		name = "atajo",
		choose = function(options: { number }): number
			return options[#options]
		end,
	},
}

local function timeFor(length: number, steps: number): number
	return length / WALK_SPEED + steps * HOP_PAUSE
end

section(
	`Tiempos de desplazamiento (WalkSpeed {WALK_SPEED} studs/s, pausa {fmt(HOP_PAUSE, 2)} s por casilla)`
)
local meanTimeByPolicy: { [string]: { [number]: number } } = {}
for _, policy in policies do
	print(`-- Política: {policy.name} (media sobre las {#BoardData} casillas de salida)`)
	print(
		"tirada | studs medios | caminar s | + pausas s | total medio s | total mín s | total máx s"
	)
	local byRoll: { [number]: number } = {}
	meanTimeByPolicy[policy.name] = byRoll
	for roll = DICE_MIN, DICE_MAX do
		local sumLength, sumTime = 0, 0
		local minTime, maxTime = math.huge, 0
		for _, tile in BoardData do
			local path = Board.walk(tile.id, roll, policy.choose)
			local length = Board.pathLength(path)
			local total = timeFor(length, roll)
			sumLength += length
			sumTime += total
			minTime = math.min(minTime, total)
			maxTime = math.max(maxTime, total)
		end
		local meanLength = sumLength / #BoardData
		local meanTime = sumTime / #BoardData
		byRoll[roll] = meanTime
		local cells = {
			pad(tostring(roll), 6),
			pad(fmt(meanLength, 2), 12),
			pad(fmt(meanLength / WALK_SPEED, 2), 9),
			pad(fmt(roll * HOP_PAUSE, 2), 10),
			pad(fmt(meanTime, 2), 12),
			pad(fmt(minTime, 2), 11),
			fmt(maxTime, 2),
		}
		print(table.concat(cells, " | "))
	end
end

-- Media con dado uniforme 1..6 (sin sesgo). La política anillo es la ligeramente más rápida
-- (tomar atajos tarda un poco más en tiradas largas): sus números son un caso casi igual al real.
local function meanOverDice(byRoll: { [number]: number }): number
	local sum = 0
	for roll = DICE_MIN, DICE_MAX do
		sum += byRoll[roll]
	end
	return sum / (DICE_MAX - DICE_MIN + 1)
end
local meanMoveRing = meanOverDice(meanTimeByPolicy["anillo"])
local meanMoveShortcut = meanOverDice(meanTimeByPolicy["atajo"])
print(
	`Tiempo medio de movimiento por turno (dado uniforme 1-6): anillo {fmt(meanMoveRing, 2)} s, atajo {fmt(
		meanMoveShortcut,
		2
	)} s`
)

-- 6. Duración estimada de la partida -----------------------------------------------------------
section("Duración estimada de la partida")
print(`Jugadores: {PLAYERS}, rondas: {ROUNDS} (Config.Match)`)
print(`Límite de turno (Config.Turn.TimeLimitSeconds): {Config.Turn.TimeLimitSeconds} s`)
print(
	`Fijo de Config.Match: cuenta atrás {Config.Match.StartingSeconds} s, resultados por ronda {Config.Match.RoundResultsSeconds} s x {ROUNDS}, resultado final {Config.Match.FinalResultsSeconds} s (sin la espera de lobby de {Config.Match.LobbyWaitSeconds} s)`
)
print(
	`[SUPOSICIÓN] decisión media {AVG_DECISION_SECONDS} s, sobrecarga por turno {TURN_OVERHEAD_SECONDS} s (cámara + casilla), movimiento medio caso anillo {fmt(
		meanMoveRing,
		2
	)} s`
)
print("")

local fixedSeconds = Config.Match.StartingSeconds
	+ Config.Match.RoundResultsSeconds * ROUNDS
	+ Config.Match.FinalResultsSeconds

local function matchMinutes(decisionSeconds: number, minigameSeconds: number): (number, number)
	local turnSeconds = decisionSeconds + meanMoveRing + TURN_OVERHEAD_SECONDS
	local boardSeconds = turnSeconds * PLAYERS * ROUNDS
	local total = fixedSeconds + boardSeconds + minigameSeconds * ROUNDS
	return total / 60, turnSeconds
end

local function verdict(minutes: number): string
	if minutes < TARGET_MIN_MINUTES then
		return "POR DEBAJO del objetivo"
	elseif minutes > TARGET_MAX_MINUTES then
		return "POR ENCIMA del objetivo"
	end
	return "dentro del objetivo"
end

local scenarios = {
	{
		label = `Peor caso de turno ({Config.Turn.TimeLimitSeconds} s de límite) + minijuego simulado ({Config.Match.SimulatedMinigameSeconds} s)`,
		decision = Config.Turn.TimeLimitSeconds,
		minigame = Config.Match.SimulatedMinigameSeconds,
	},
	{
		label = `Peor caso de turno ({Config.Turn.TimeLimitSeconds} s de límite) + minijuego realista ({REALISTIC_MINIGAME_SECONDS} s)`,
		decision = Config.Turn.TimeLimitSeconds,
		minigame = REALISTIC_MINIGAME_SECONDS,
	},
	{
		label = `Decisión media ({AVG_DECISION_SECONDS} s) + minijuego simulado ({Config.Match.SimulatedMinigameSeconds} s)`,
		decision = AVG_DECISION_SECONDS,
		minigame = Config.Match.SimulatedMinigameSeconds,
	},
	{
		label = `Decisión media ({AVG_DECISION_SECONDS} s) + minijuego realista ({REALISTIC_MINIGAME_SECONDS} s)`,
		decision = AVG_DECISION_SECONDS,
		minigame = REALISTIC_MINIGAME_SECONDS,
	},
}
for _, scenario in scenarios do
	local minutes, turnSeconds = matchMinutes(scenario.decision, scenario.minigame)
	local boardPerRound = turnSeconds * PLAYERS
	print(scenario.label)
	print(
		`  turno {fmt(turnSeconds, 2)} s, tablero por ronda {fmt(boardPerRound / 60, 2)} min, partida {fmt(
			minutes,
			2
		)} min -> {verdict(minutes)} ({TARGET_MIN_MINUTES}-{TARGET_MAX_MINUTES} min)`
	)
end

print("")
print(
	"Nota: el GDD (sección 4) estima 8 turnos x 10-15 s por ronda; aquí se mide el turno completo."
)
print(
	`Tiempo de turno máximo para no pasar de {TARGET_MAX_MINUTES} min con minijuego de {REALISTIC_MINIGAME_SECONDS} s:`
)
local budgetSeconds = TARGET_MAX_MINUTES * 60 - fixedSeconds - REALISTIC_MINIGAME_SECONDS * ROUNDS
print(
	`  {fmt(budgetSeconds / (PLAYERS * ROUNDS), 2)} s por turno completo (decisión + movimiento + sobrecarga)`
)
