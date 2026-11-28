--!strict
-- Utilidades de test para MatchService: reloj simulado y registro de eventos.
local MatchService = require("../src/shared/MatchService")

export type Harness = {
	service: MatchService.Service,
	clock: { now: number },
	events: { MatchService.Event },
}

local MatchHarness = {}

MatchHarness.FIXED_ROLL = 3

function MatchHarness.ids(count: number): { number }
	local list: { number } = {}
	for id = 1, count do
		table.insert(list, 100 + id)
	end
	return list
end

-- Crea el servicio con reloj simulado en t = 0 y dado fijo.
function MatchHarness.new(
	expected: { number },
	minigameSeconds: number,
	roundCount: number?
): Harness
	local clock = { now = 0 }
	local events: { MatchService.Event } = {}
	local service, err = MatchService.new({
		clock = function()
			return clock.now
		end,
		rng = function(_min: number, _max: number): number
			return MatchHarness.FIXED_ROLL
		end,
		expectedPlayers = expected,
		minigameSeconds = minigameSeconds,
		roundCount = roundCount,
		onEvent = function(event: MatchService.Event)
			table.insert(events, event)
		end,
	})
	assert(service, `MatchService.new falló: {tostring(err)}`)
	return { service = service, clock = clock, events = events }
end

function MatchHarness.joinAll(harness: Harness, ids: { number })
	for _, id in ids do
		local result = MatchService.playerJoined(harness.service, id)
		assert(result.ok, `playerJoined({id}) falló: {tostring(result.error)}`)
	end
end

-- Avanza el reloj de 1 s en 1 s, llamando a update, hasta cerrar o agotar el límite.
function MatchHarness.runUntilFinished(harness: Harness, maxSeconds: number)
	MatchService.update(harness.service)
	while not MatchService.isFinished(harness.service) and harness.clock.now < maxSeconds do
		harness.clock.now += 1
		MatchService.update(harness.service)
	end
end

-- Avanza el reloj hasta `target` (inclusive), llamando a update cada segundo.
function MatchHarness.runUntil(harness: Harness, target: number)
	while harness.clock.now < target do
		harness.clock.now += 1
		MatchService.update(harness.service)
	end
end

-- Un evento como texto estable: "<t> <Kind> <detalle>".
function MatchHarness.format(event: MatchService.Event): string
	local detail = ""
	if event.kind == "StateChanged" then
		detail = tostring(event.state)
	elseif event.kind == "PlayerJoined" or event.kind == "PlayerLeft" then
		detail = tostring(event.playerId)
	elseif event.kind == "RoundStarted" then
		detail = tostring(event.round)
	elseif event.kind == "PhaseChanged" then
		detail = `{event.phase} r{event.round}`
	elseif event.kind == "TurnStarted" then
		detail = `{event.playerId} dl={event.deadline}`
	elseif event.kind == "Rolled" or event.kind == "AutoRolled" then
		detail = `{event.playerId} v={event.value}`
	elseif event.kind == "MatchEnded" then
		detail = table.concat(event.winners or {}, ",")
	end
	return `{event.time} {event.kind} {detail}`
end

function MatchHarness.trace(harness: Harness): { string }
	local lines: { string } = {}
	for _, event in harness.events do
		table.insert(lines, MatchHarness.format(event))
	end
	return lines
end

-- Secuencia de estados a partir de los StateChanged (empieza en Lobby).
function MatchHarness.stateSequence(harness: Harness): { string }
	local sequence: { string } = { "Lobby" }
	for _, event in harness.events do
		if event.kind == "StateChanged" and event.state then
			table.insert(sequence, event.state)
		end
	end
	return sequence
end

-- Jugadores en turno por ronda, en el orden en que empezó cada turno.
function MatchHarness.turnsByRound(harness: Harness): { [number]: { number } }
	local result: { [number]: { number } } = {}
	local round = 0
	for _, event in harness.events do
		if event.kind == "RoundStarted" and event.round then
			round = event.round
			result[round] = {}
		elseif event.kind == "TurnStarted" and event.playerId then
			table.insert(result[round], event.playerId)
		end
	end
	return result
end

return MatchHarness
