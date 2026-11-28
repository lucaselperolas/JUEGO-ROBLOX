--!strict
-- Integración: recorre partidas vacías completas con reloj simulado.
local Config = require("../../src/shared/Config")
local MatchHarness = require("../MatchHarness")
local MatchService = require("../../src/shared/MatchService")
local Runner = require("../Runner")

local MINIGAME = 7
local TIME_CAP = 100000
local TURN = Config.Turn.TimeLimitSeconds
local FULL_SEQUENCE = { "Lobby", "Starting", "Round", "FinalResults", "Closing" }

-- Traza esperada de una ronda con todos conectados y todos los turnos por tiempo agotado.
-- Devuelve las líneas y el instante en que termina la pausa de resultados.
local function roundTrace(round: number, startAt: number, ids: { number }): ({ string }, number)
	local lines: { string } = {
		`{startAt} RoundStarted {round}`,
		`{startAt} PhaseChanged BoardTurns r{round}`,
	}
	local now = startAt
	for _, id in ids do
		table.insert(lines, `{now} TurnStarted {id} dl={now + TURN}`)
		now += TURN
		table.insert(lines, `{now} AutoRolled {id} v={MatchHarness.FIXED_ROLL}`)
	end
	table.insert(lines, `{now} PhaseChanged Minigame r{round}`)
	now += MINIGAME
	table.insert(lines, `{now} PhaseChanged RoundResults r{round}`)
	now += Config.Match.RoundResultsSeconds
	return lines, now
end

-- Traza completa esperada, con todos entrando en t = 0. Devuelve también el instante de cierre.
local function expectedMatchTrace(ids: { number }, rounds: number): ({ string }, number)
	local lines: { string } = {}
	for _, id in ids do
		table.insert(lines, `0 PlayerJoined {id}`)
	end
	table.insert(lines, "0 StateChanged Starting")
	local now = Config.Match.StartingSeconds
	table.insert(lines, `{now} StateChanged Round`)
	for round = 1, rounds do
		local roundLines, nextNow = roundTrace(round, now, ids)
		for _, line in roundLines do
			table.insert(lines, line)
		end
		now = nextNow
	end
	table.insert(lines, `{now} StateChanged FinalResults`)
	table.insert(lines, `{now} MatchEnded {table.concat(ids, ",")}`)
	now += Config.Match.FinalResultsSeconds
	table.insert(lines, `{now} StateChanged Closing`)
	return lines, now
end

local function lastEventOfKind(harness: MatchHarness.Harness, kind: string): MatchService.Event
	for index = #harness.events, 1, -1 do
		if harness.events[index].kind == kind then
			return harness.events[index]
		end
	end
	error(`no hubo eventos {kind}`)
end

return function(runner: Runner.Runner)
	local function describe(name: string, define: () -> ())
		Runner.describe(runner, `Partida completa > {name}`, define)
	end
	local function test(name: string, fn: () -> ())
		Runner.test(runner, name, fn)
	end

	describe("2 jugadores", function()
		test("secuencia exacta de eventos hasta Closing (2 rondas)", function()
			local ids = MatchHarness.ids(2)
			local harness = MatchHarness.new(ids, MINIGAME, 2)
			MatchHarness.joinAll(harness, ids)
			MatchHarness.runUntilFinished(harness, TIME_CAP)
			local expected, closeAt = expectedMatchTrace(ids, 2)
			Runner.eq(MatchHarness.trace(harness), expected)
			Runner.eq(harness.clock.now, closeAt)
			Runner.isTrue(MatchService.isFinished(harness.service))
		end)

		test("con las rondas por defecto recorre todos los estados y cierra a tiempo", function()
			local ids = MatchHarness.ids(2)
			local harness = MatchHarness.new(ids, MINIGAME)
			MatchHarness.joinAll(harness, ids)
			MatchHarness.runUntilFinished(harness, TIME_CAP)
			Runner.eq(MatchHarness.stateSequence(harness), FULL_SEQUENCE)
			local expected, closeAt = expectedMatchTrace(ids, Config.Match.RoundCount)
			Runner.eq(MatchHarness.trace(harness), expected)
			Runner.eq(harness.clock.now, closeAt)
		end)

		test("un empate total comparte la victoria", function()
			local ids = MatchHarness.ids(2)
			local harness = MatchHarness.new(ids, MINIGAME, 1)
			MatchHarness.joinAll(harness, ids)
			MatchHarness.runUntilFinished(harness, TIME_CAP)
			Runner.eq(lastEventOfKind(harness, "MatchEnded").winners, ids)
		end)
	end)

	describe("8 jugadores", function()
		test("secuencia exacta de eventos hasta Closing (rondas por defecto)", function()
			local ids = MatchHarness.ids(Config.Match.MaxPlayers)
			local harness = MatchHarness.new(ids, MINIGAME)
			MatchHarness.joinAll(harness, ids)
			MatchHarness.runUntilFinished(harness, TIME_CAP)
			local expected, closeAt = expectedMatchTrace(ids, Config.Match.RoundCount)
			Runner.eq(MatchHarness.trace(harness), expected)
			Runner.eq(harness.clock.now, closeAt)
			Runner.eq(MatchHarness.stateSequence(harness), FULL_SEQUENCE)
		end)

		test("el orden de turnos es el de llegada y no rota entre rondas", function()
			local ids = MatchHarness.ids(Config.Match.MaxPlayers)
			local harness = MatchHarness.new(ids, MINIGAME, 3)
			local arrival: { number } = {}
			for index = #ids, 1, -1 do
				table.insert(arrival, ids[index])
			end
			MatchHarness.joinAll(harness, arrival)
			MatchHarness.runUntilFinished(harness, TIME_CAP)
			local turns = MatchHarness.turnsByRound(harness)
			for round = 1, 3 do
				Runner.eq(turns[round], arrival, `ronda {round}`)
			end
		end)
	end)

	describe("desconexión a mitad de partida", function()
		test("quien se va se salta en las rondas siguientes y la partida termina", function()
			local ids = MatchHarness.ids(3)
			local harness = MatchHarness.new(ids, MINIGAME, 2)
			MatchHarness.joinAll(harness, ids)
			MatchService.update(harness.service)
			-- Instante en que empieza el turno del segundo jugador en la ronda 1.
			MatchHarness.runUntil(harness, Config.Match.StartingSeconds + TURN)
			Runner.eq(harness.service.match.state, "Round")
			MatchService.playerLeft(harness.service, ids[2])
			MatchHarness.runUntilFinished(harness, TIME_CAP)

			Runner.eq(MatchHarness.stateSequence(harness), FULL_SEQUENCE)
			local turns = MatchHarness.turnsByRound(harness)
			Runner.eq(turns[1], { ids[1], ids[2], ids[3] })
			Runner.eq(turns[2], { ids[1], ids[3] })
			local left: { number } = {}
			for _, event in harness.events do
				if event.kind == "PlayerLeft" and event.playerId then
					table.insert(left, event.playerId)
				end
			end
			Runner.eq(left, { ids[2] })
		end)

		test(
			"si bajan del mínimo durante el minijuego se pasa a FinalResults y se cierra",
			function()
				local ids = MatchHarness.ids(2)
				local harness = MatchHarness.new(ids, MINIGAME, 4)
				MatchHarness.joinAll(harness, ids)
				MatchService.update(harness.service)
				MatchHarness.runUntil(harness, Config.Match.StartingSeconds + 2 * TURN + 1)
				Runner.eq(harness.service.match.phase, "Minigame")
				local leftAt = harness.clock.now
				MatchService.playerLeft(harness.service, ids[1])
				Runner.eq(harness.service.match.state, "FinalResults")
				MatchHarness.runUntilFinished(harness, TIME_CAP)

				Runner.eq(MatchHarness.stateSequence(harness), FULL_SEQUENCE)
				Runner.eq(harness.clock.now, leftAt + Config.Match.FinalResultsSeconds)
				-- Sin rondas posteriores: solo se jugó la ronda 1.
				Runner.eq(#MatchHarness.turnsByRound(harness), 1)
			end
		)
	end)
end
