--!strict
local Config = require("../../src/shared/Config")
local MatchHarness = require("../MatchHarness")
local MatchService = require("../../src/shared/MatchService")
local Runner = require("../Runner")

local MINIGAME = 7
local TIME_CAP = 100000

local function baseDeps(expected: { number }): MatchService.Dependencies
	return {
		clock = function()
			return 0
		end,
		rng = function(min: number, _max: number): number
			return min
		end,
		expectedPlayers = expected,
		minigameSeconds = MINIGAME,
		roundCount = nil,
		onEvent = function(_event: MatchService.Event) end,
	}
end

local function newReady(playerCount: number, roundCount: number?): MatchHarness.Harness
	local ids = MatchHarness.ids(playerCount)
	local harness = MatchHarness.new(ids, MINIGAME, roundCount)
	MatchHarness.joinAll(harness, ids)
	return harness
end

-- Lleva la partida hasta el primer turno de la ronda 1.
local function toFirstTurn(harness: MatchHarness.Harness)
	MatchService.update(harness.service)
	MatchHarness.runUntil(harness, Config.Match.StartingSeconds)
end

return function(runner: Runner.Runner)
	local function describe(name: string, define: () -> ())
		Runner.describe(runner, `MatchService > {name}`, define)
	end
	local function test(name: string, fn: () -> ())
		Runner.test(runner, name, fn)
	end

	describe("new", function()
		test("rechaza una lista de jugadores esperados fuera de rango", function()
			for _, count in { 0, Config.Match.MinPlayers - 1, Config.Match.MaxPlayers + 1 } do
				local ids: { number } = {}
				for i = 1, count do
					table.insert(ids, i)
				end
				local service, err = MatchService.new(baseDeps(ids))
				Runner.isNil(service)
				Runner.eq(err, "invalid_expected_players", `count={count}`)
			end
		end)

		test("rechaza ids esperados duplicados o no enteros", function()
			local _, dup = MatchService.new(baseDeps({ 1, 1 }))
			Runner.eq(dup, "invalid_expected_players")
			local _, frac = MatchService.new(baseDeps({ 1, 1.5 }))
			Runner.eq(frac, "invalid_expected_players")
			local _, nan = MatchService.new(baseDeps({ 1, 0 / 0 }))
			Runner.eq(nan, "invalid_expected_players")
		end)

		test("rechaza una duración de minijuego no válida", function()
			for _, bad in { 0, -1, 0 / 0, math.huge } do
				local deps = baseDeps({ 1, 2 })
				deps.minigameSeconds = bad
				local service, err = MatchService.new(deps)
				Runner.isNil(service)
				Runner.eq(err, "invalid_minigame_duration")
			end
		end)

		test("propaga un número de rondas inválido", function()
			local deps = baseDeps({ 1, 2 })
			deps.roundCount = 0
			local service, err = MatchService.new(deps)
			Runner.isNil(service)
			Runner.eq(err, "invalid_round_count")
		end)

		test("empieza en Lobby sin emitir eventos", function()
			local harness = MatchHarness.new({ 1, 2 }, MINIGAME)
			Runner.eq(harness.service.match.state, "Lobby")
			Runner.eq(#harness.events, 0)
			Runner.isFalse(MatchService.isFinished(harness.service))
		end)
	end)

	describe("jugadores", function()
		test("rechaza a quien no está en la lista esperada", function()
			local harness = MatchHarness.new({ 1, 2 }, MINIGAME)
			local result = MatchService.playerJoined(harness.service, 99)
			Runner.isFalse(result.ok)
			Runner.eq(result.error, "unexpected_player")
			Runner.eq(#harness.events, 0)
		end)

		test("rechaza un id duplicado", function()
			local harness = MatchHarness.new({ 1, 2 }, MINIGAME)
			MatchService.playerJoined(harness.service, 1)
			local result = MatchService.playerJoined(harness.service, 1)
			Runner.isFalse(result.ok)
			Runner.eq(result.error, "duplicate_player")
		end)

		test("salir un jugador desconocido devuelve error", function()
			local harness = MatchHarness.new({ 1, 2 }, MINIGAME)
			local result = MatchService.playerLeft(harness.service, 1)
			Runner.isFalse(result.ok)
			Runner.eq(result.error, "unknown_player")
		end)

		test("no se puede unir nadie una vez empezada la partida", function()
			local harness = newReady(2)
			MatchService.update(harness.service)
			local result = MatchService.playerJoined(harness.service, 101)
			Runner.isFalse(result.ok)
		end)
	end)

	describe("lobby", function()
		test("no empieza hasta que llegan todos los esperados", function()
			local harness = MatchHarness.new(MatchHarness.ids(3), MINIGAME)
			MatchService.playerJoined(harness.service, 101)
			MatchService.playerJoined(harness.service, 102)
			MatchService.update(harness.service)
			Runner.eq(harness.service.match.state, "Lobby")
		end)

		test("al agotarse la espera empieza si hay el mínimo de jugadores", function()
			local harness = MatchHarness.new(MatchHarness.ids(3), MINIGAME)
			MatchService.playerJoined(harness.service, 101)
			MatchService.playerJoined(harness.service, 102)
			harness.clock.now = Config.Match.LobbyWaitSeconds
			MatchService.update(harness.service)
			Runner.eq(harness.service.match.state, "Starting")
		end)

		test("al agotarse la espera sin el mínimo de jugadores se cierra", function()
			local harness = MatchHarness.new(MatchHarness.ids(3), MINIGAME)
			MatchService.playerJoined(harness.service, 101)
			harness.clock.now = Config.Match.LobbyWaitSeconds
			MatchService.update(harness.service)
			Runner.eq(harness.service.match.state, "Closing")
			Runner.isTrue(MatchService.isFinished(harness.service))
		end)

		test("salir en el lobby libera el hueco y se puede volver a entrar", function()
			local harness = MatchHarness.new(MatchHarness.ids(2), MINIGAME)
			MatchService.playerJoined(harness.service, 101)
			Runner.isTrue(MatchService.playerLeft(harness.service, 101).ok)
			Runner.isTrue(MatchService.playerJoined(harness.service, 101).ok)
		end)
	end)

	describe("Starting", function()
		test("si bajan del mínimo en la cuenta atrás vuelve al lobby y luego cierra", function()
			local harness = newReady(2)
			MatchService.update(harness.service)
			Runner.eq(harness.service.match.state, "Starting")
			MatchService.playerLeft(harness.service, 101)
			harness.clock.now = Config.Match.StartingSeconds
			MatchService.update(harness.service)
			Runner.eq(harness.service.match.state, "Lobby")
			harness.clock.now = Config.Match.LobbyWaitSeconds
			MatchService.update(harness.service)
			Runner.eq(harness.service.match.state, "Closing")
		end)
	end)

	describe("turnos", function()
		test("el dado automático se lanza al agotarse el tiempo y no antes", function()
			local harness = newReady(2)
			toFirstTurn(harness)
			Runner.eq(harness.service.match.state, "Round")
			local before = #harness.events
			MatchHarness.runUntil(harness, harness.clock.now + Config.Turn.TimeLimitSeconds - 1)
			Runner.eq(#harness.events, before)
			MatchHarness.runUntil(harness, harness.clock.now + 1)
			local rolled = harness.events[before + 1]
			Runner.eq(rolled.kind, "AutoRolled")
			Runner.eq(rolled.playerId, 101)
			Runner.eq(rolled.value, MatchHarness.FIXED_ROLL)
			Runner.eq(harness.events[before + 2].kind, "TurnStarted")
			Runner.eq(harness.events[before + 2].playerId, 102)
		end)

		test("una tirada manual válida termina el turno al instante", function()
			local harness = newReady(2)
			toFirstTurn(harness)
			local result = MatchService.submitRoll(harness.service, 101, Config.Turn.DiceMax)
			Runner.isTrue(result.ok)
			local last = harness.events[#harness.events]
			Runner.eq(last.kind, "TurnStarted")
			Runner.eq(last.playerId, 102)
			local rolled = harness.events[#harness.events - 1]
			Runner.eq(rolled.kind, "Rolled")
			Runner.eq(rolled.value, Config.Turn.DiceMax)
		end)

		test("rechaza tiradas del jugador equivocado, inválidas o fuera de la fase", function()
			local harness = newReady(2)
			Runner.eq(MatchService.submitRoll(harness.service, 101, 3).error, "wrong_state")
			toFirstTurn(harness)
			Runner.eq(MatchService.submitRoll(harness.service, 102, 3).error, "not_your_turn")
			Runner.eq(MatchService.submitRoll(harness.service, 101, 99).error, "invalid_roll")
			Runner.eq(MatchService.submitRoll(harness.service, 101, 0 / 0).error, "invalid_roll")
		end)

		test("tras terminar, update y las demás operaciones no hacen nada", function()
			local harness = newReady(2, 1)
			MatchHarness.runUntilFinished(harness, TIME_CAP)
			local count = #harness.events
			harness.clock.now += 1000
			MatchService.update(harness.service)
			Runner.eq(#harness.events, count)
			Runner.isFalse(MatchService.submitRoll(harness.service, 101, 3).ok)
			Runner.isFalse(MatchService.playerLeft(harness.service, 101).ok)
			Runner.isFalse(MatchService.playerJoined(harness.service, 101).ok)
		end)
	end)

	describe("desconexiones", function()
		test("si sale el jugador activo se pasa al siguiente en el acto", function()
			local harness = newReady(3)
			toFirstTurn(harness)
			MatchService.playerLeft(harness.service, 101)
			local last = harness.events[#harness.events]
			Runner.eq(last.kind, "TurnStarted")
			Runner.eq(last.playerId, 102)
			Runner.eq(harness.events[#harness.events - 1].kind, "PlayerLeft")
		end)

		test("si bajan del mínimo en plena ronda se pasa a FinalResults", function()
			local harness = newReady(2)
			toFirstTurn(harness)
			MatchService.playerLeft(harness.service, 102)
			Runner.eq(harness.service.match.state, "FinalResults")
			Runner.eq(harness.events[#harness.events].kind, "MatchEnded")
		end)

		test("si el último turno termina por desconexión se avanza al minijuego", function()
			local harness = newReady(3)
			toFirstTurn(harness)
			MatchService.submitRoll(harness.service, 101, 2)
			MatchService.submitRoll(harness.service, 102, 2)
			MatchService.playerLeft(harness.service, 103)
			MatchService.update(harness.service)
			Runner.eq(harness.service.match.phase, "Minigame")
		end)
	end)
end
