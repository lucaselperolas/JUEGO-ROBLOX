--!strict
local Config = require("../../src/shared/Config")
local MatchStateMachine = require("../../src/shared/MatchStateMachine")
local Runner = require("../Runner")
local TurnOrder = require("../../src/shared/TurnOrder")

type Match = MatchStateMachine.Match
type StateName = MatchStateMachine.StateName

local STATES: { StateName } = { "Lobby", "Starting", "Round", "FinalResults", "Closing" }

-- Pares (desde -> hasta) válidos según el diseño.
local VALID: { [string]: { [string]: boolean } } = {
	Lobby = { Starting = true, Closing = true },
	Starting = { Lobby = true, Round = true, Closing = true },
	Round = { FinalResults = true, Closing = true },
	FinalResults = { Closing = true },
	Closing = {},
}

local function newMatch(totalRounds: number?): Match
	local match, err = MatchStateMachine.new(totalRounds)
	assert(match, `new falló: {tostring(err)}`)
	return match
end

local function mustOk(result: MatchStateMachine.Result)
	assert(result.ok, `se esperaba ok, error: {tostring(result.error)}`)
end

local function withPlayers(count: number, totalRounds: number?): Match
	local match = newMatch(totalRounds)
	for id = 1, count do
		mustOk(MatchStateMachine.addPlayer(match, id))
	end
	return match
end

-- Lleva una partida de 2 jugadores al estado pedido.
local function matchIn(target: StateName): Match
	local match = withPlayers(2)
	if target == "Lobby" then
		return match
	end
	mustOk(MatchStateMachine.transition(match, "Starting"))
	if target == "Starting" then
		return match
	end
	if target == "Closing" then
		mustOk(MatchStateMachine.transition(match, "Closing"))
		return match
	end
	mustOk(MatchStateMachine.transition(match, "Round"))
	if target == "Round" then
		return match
	end
	mustOk(MatchStateMachine.transition(match, "FinalResults"))
	return match
end

-- Juega la fase de turnos completa (todos tiran el mínimo y cierran turno).
local function playAllTurns(match: Match, startTime: number)
	local order = match.turnOrder
	assert(order, "no hay orden de turnos")
	local event = TurnOrder.begin(order, startTime)
	local now = startTime
	while event and event.kind == "TurnStarted" do
		now += 1
		local current = TurnOrder.current(order)
		assert(current, "no hay jugador en turno")
		assert(TurnOrder.submitRoll(order, current, Config.Turn.DiceMin, now))
		event = TurnOrder.endTurn(order, now)
	end
end

-- Recorre una ronda completa: tablero -> minijuego -> resultados.
local function playRound(match: Match, startTime: number)
	playAllTurns(match, startTime)
	mustOk(MatchStateMachine.advancePhase(match))
	mustOk(MatchStateMachine.advancePhase(match))
	mustOk(MatchStateMachine.advancePhase(match))
end

return function(runner: Runner.Runner)
	local function describe(name: string, define: () -> ())
		Runner.describe(runner, name, define)
	end
	local function test(name: string, fn: () -> ())
		Runner.test(runner, name, fn)
	end

	describe("MatchStateMachine.new", function()
		test("usa el número de rondas de Config por defecto", function()
			local match = newMatch()
			Runner.eq(match.totalRounds, Config.Match.RoundCount)
			Runner.eq(match.state, "Lobby")
			Runner.isNil(match.phase)
		end)

		test("acepta un número de rondas configurable", function()
			Runner.eq(newMatch(3).totalRounds, 3)
		end)

		test("rechaza un número de rondas inválido", function()
			for _, bad in { 0, -1, 1.5, 0 / 0, math.huge } do
				local match, err = MatchStateMachine.new(bad)
				Runner.isNil(match)
				Runner.eq(err, "invalid_round_count")
			end
		end)
	end)

	describe("jugadores en el lobby", function()
		test("admite de 2 a 8 jugadores y rechaza el noveno", function()
			local match = withPlayers(Config.Match.MaxPlayers)
			local result = MatchStateMachine.addPlayer(match, 99)
			Runner.isFalse(result.ok)
			Runner.eq(result.error, "match_full")
		end)

		test("rechaza ids duplicados", function()
			local match = withPlayers(2)
			local result = MatchStateMachine.addPlayer(match, 1)
			Runner.isFalse(result.ok)
			Runner.eq(result.error, "duplicate_player")
		end)

		test("salir del lobby libera el hueco", function()
			local match = withPlayers(Config.Match.MaxPlayers)
			mustOk(MatchStateMachine.removePlayer(match, 3))
			mustOk(MatchStateMachine.addPlayer(match, 99))
			Runner.eq(MatchStateMachine.connectedCount(match), Config.Match.MaxPlayers)
		end)

		test("quitar un jugador desconocido devuelve error", function()
			local match = withPlayers(2)
			local result = MatchStateMachine.removePlayer(match, 42)
			Runner.isFalse(result.ok)
			Runner.eq(result.error, "unknown_player")
		end)

		test("no se puede unir nadie fuera del lobby", function()
			local match = matchIn("Starting")
			local result = MatchStateMachine.addPlayer(match, 50)
			Runner.isFalse(result.ok)
			Runner.eq(result.error, "wrong_state")
		end)
	end)

	describe("transiciones", function()
		test("start exige el mínimo de jugadores", function()
			local match = withPlayers(Config.Match.MinPlayers - 1)
			local result = MatchStateMachine.transition(match, "Starting")
			Runner.isFalse(result.ok)
			Runner.eq(result.error, "not_enough_players")
			Runner.eq(match.state, "Lobby")
		end)

		test("todas las combinaciones desde/hasta coinciden con la tabla de validez", function()
			for _, from in STATES do
				for _, to in STATES do
					local match = matchIn(from)
					local result = MatchStateMachine.transition(match, to)
					local expected = VALID[from][to] == true
					Runner.eq(result.ok, expected, `{from} -> {to}`)
					if expected then
						Runner.eq(match.state, to, `{from} -> {to} estado`)
					else
						Runner.eq(result.error, "invalid_transition", `{from} -> {to} error`)
						Runner.eq(match.state, from, `{from} -> {to} no cambia`)
					end
				end
			end
		end)

		test("un estado desconocido devuelve error sin lanzar", function()
			local match = withPlayers(2)
			local result = MatchStateMachine.transition(match, "Nope" :: any)
			Runner.isFalse(result.ok)
			Runner.eq(result.error, "unknown_state")
		end)

		test("Starting puede volver a Lobby si faltan jugadores", function()
			local match = matchIn("Starting")
			mustOk(MatchStateMachine.removePlayer(match, 2))
			local result = MatchStateMachine.transition(match, "Round")
			Runner.isFalse(result.ok)
			Runner.eq(result.error, "not_enough_players")
			mustOk(MatchStateMachine.transition(match, "Lobby"))
			Runner.eq(match.state, "Lobby")
		end)

		test(
			"entrar en Round empieza la ronda 1 en la fase de tablero con orden de turnos",
			function()
				local match = matchIn("Round")
				Runner.eq(match.round, 1)
				Runner.eq(match.phase, "BoardTurns")
				Runner.isTrue(match.turnOrder ~= nil)
			end
		)

		test("Closing es terminal", function()
			local match = matchIn("Closing")
			for _, to in STATES do
				Runner.isFalse(MatchStateMachine.transition(match, to).ok)
			end
			Runner.isFalse(MatchStateMachine.advancePhase(match).ok)
		end)
	end)

	describe("fases de la ronda", function()
		test("avanzar fuera de Round devuelve wrong_state", function()
			local match = matchIn("Lobby")
			local result = MatchStateMachine.advancePhase(match)
			Runner.isFalse(result.ok)
			Runner.eq(result.error, "wrong_state")
		end)

		test("no se pasa al minijuego con turnos pendientes", function()
			local match = matchIn("Round")
			local result = MatchStateMachine.advancePhase(match)
			Runner.isFalse(result.ok)
			Runner.eq(result.error, "turns_pending")
			Runner.eq(match.phase, "BoardTurns")
		end)

		test("el orden de fases es tablero, minijuego, resultados", function()
			local match = matchIn("Round")
			playAllTurns(match, 0)
			mustOk(MatchStateMachine.advancePhase(match))
			Runner.eq(match.phase, "Minigame")
			mustOk(MatchStateMachine.advancePhase(match))
			Runner.eq(match.phase, "RoundResults")
			mustOk(MatchStateMachine.advancePhase(match))
			Runner.eq(match.round, 2)
			Runner.eq(match.phase, "BoardTurns")
		end)

		test("tras la última ronda se pasa a FinalResults", function()
			local match = withPlayers(2)
			mustOk(MatchStateMachine.transition(match, "Starting"))
			mustOk(MatchStateMachine.transition(match, "Round"))
			for round = 1, Config.Match.RoundCount do
				Runner.eq(match.round, round)
				Runner.eq(match.state, "Round")
				playRound(match, round * 100)
			end
			Runner.eq(match.state, "FinalResults")
			Runner.isNil(match.phase)
			Runner.isNil(match.turnOrder)
			mustOk(MatchStateMachine.transition(match, "Closing"))
		end)

		test("respeta un número de rondas personalizado", function()
			local match = withPlayers(2, 2)
			mustOk(MatchStateMachine.transition(match, "Starting"))
			mustOk(MatchStateMachine.transition(match, "Round"))
			playRound(match, 0)
			Runner.eq(match.state, "Round")
			playRound(match, 100)
			Runner.eq(match.state, "FinalResults")
		end)

		test("cada ronda crea un orden de turnos nuevo", function()
			local match = matchIn("Round")
			local first = match.turnOrder
			playRound(match, 0)
			Runner.isTrue(match.turnOrder ~= first)
			Runner.isFalse(TurnOrder.isComplete(match.turnOrder :: TurnOrder.TurnOrder))
		end)

		test("se puede abortar a FinalResults a mitad de ronda", function()
			local match = matchIn("Round")
			mustOk(MatchStateMachine.transition(match, "FinalResults"))
			Runner.eq(match.state, "FinalResults")
			Runner.isNil(match.turnOrder)
		end)
	end)

	describe("jugador que sale a mitad de partida", function()
		test("queda marcado como desconectado y conserva sus puntos", function()
			local match = withPlayers(3)
			mustOk(MatchStateMachine.transition(match, "Starting"))
			mustOk(MatchStateMachine.transition(match, "Round"))
			mustOk(MatchStateMachine.addStars(match, 2, 3))
			mustOk(MatchStateMachine.removePlayer(match, 2))
			Runner.eq(MatchStateMachine.connectedCount(match), 2)
			local standings = MatchStateMachine.getStandings(match)
			Runner.eq(#standings, 3)
			Runner.eq(standings[1].playerId, 2)
			Runner.eq(standings[1].stars, 3)
			Runner.isFalse(standings[1].connected)
		end)

		test("sus turnos se saltan", function()
			local match = withPlayers(3)
			mustOk(MatchStateMachine.transition(match, "Starting"))
			mustOk(MatchStateMachine.transition(match, "Round"))
			mustOk(MatchStateMachine.removePlayer(match, 2))
			local order = match.turnOrder :: TurnOrder.TurnOrder
			Runner.eq(
				TurnOrder.begin(order, 0),
				{ kind = "TurnStarted", playerId = 1, deadline = Config.Turn.TimeLimitSeconds }
			)
			assert(TurnOrder.submitRoll(order, 1, 1, 1))
			local event = TurnOrder.endTurn(order, 1)
			Runner.eq(
				event,
				{ kind = "TurnStarted", playerId = 3, deadline = 1 + Config.Turn.TimeLimitSeconds }
			)
		end)

		test("si sale el jugador activo, el resultado trae el evento de turno", function()
			local match = withPlayers(3)
			mustOk(MatchStateMachine.transition(match, "Starting"))
			mustOk(MatchStateMachine.transition(match, "Round"))
			TurnOrder.begin(match.turnOrder :: TurnOrder.TurnOrder, 0)
			local result = MatchStateMachine.removePlayer(match, 1, 4)
			mustOk(result)
			Runner.eq(
				result.turnEvent,
				{ kind = "TurnStarted", playerId = 2, deadline = 4 + Config.Turn.TimeLimitSeconds }
			)
		end)

		test("la partida puede seguir hasta el final con salidas en cada ronda", function()
			local match = withPlayers(Config.Match.MaxPlayers)
			mustOk(MatchStateMachine.transition(match, "Starting"))
			mustOk(MatchStateMachine.transition(match, "Round"))
			local leaver = 1
			while match.state == "Round" do
				if leaver <= 6 then
					mustOk(MatchStateMachine.removePlayer(match, leaver))
					leaver += 1
				end
				playRound(match, match.round * 100)
			end
			Runner.eq(match.state, "FinalResults")
			Runner.eq(MatchStateMachine.connectedCount(match), Config.Match.MaxPlayers - 6)
		end)

		test("canContinue es falso al bajar del mínimo de jugadores", function()
			local match = withPlayers(2)
			mustOk(MatchStateMachine.transition(match, "Starting"))
			mustOk(MatchStateMachine.transition(match, "Round"))
			Runner.isTrue(MatchStateMachine.canContinue(match))
			mustOk(MatchStateMachine.removePlayer(match, 1))
			Runner.isFalse(MatchStateMachine.canContinue(match))
		end)

		test("un jugador que ya salió no puede volver a salir", function()
			local match = matchIn("Round")
			mustOk(MatchStateMachine.removePlayer(match, 1))
			local result = MatchStateMachine.removePlayer(match, 1)
			Runner.isFalse(result.ok)
			Runner.eq(result.error, "player_disconnected")
		end)

		test("no se puede quitar jugadores con la partida cerrada", function()
			local match = matchIn("Closing")
			local result = MatchStateMachine.removePlayer(match, 1)
			Runner.isFalse(result.ok)
			Runner.eq(result.error, "wrong_state")
		end)
	end)

	describe("puntuación", function()
		test("solo se puntúa durante la ronda", function()
			local match = matchIn("Lobby")
			local result = MatchStateMachine.addStars(match, 1, 1)
			Runner.isFalse(result.ok)
			Runner.eq(result.error, "wrong_state")
		end)

		test("valida jugador y cantidad", function()
			local match = matchIn("Round")
			Runner.eq(MatchStateMachine.addStars(match, 77, 1).error, "unknown_player")
			Runner.eq(MatchStateMachine.addCoins(match, 77, 1).error, "unknown_player")
			for _, bad in { 1.5, 0 / 0, math.huge, -math.huge } do
				Runner.eq(MatchStateMachine.addStars(match, 1, bad).error, "invalid_amount")
				Runner.eq(MatchStateMachine.addCoins(match, 1, bad).error, "invalid_amount")
			end
		end)

		test("los saldos no bajan de 0", function()
			local match = matchIn("Round")
			mustOk(MatchStateMachine.addCoins(match, 1, 5))
			mustOk(MatchStateMachine.addCoins(match, 1, -20))
			mustOk(MatchStateMachine.addStars(match, 1, -1))
			local standing = MatchStateMachine.getStandings(match)
			for _, entry in standing do
				Runner.eq(entry.coins, 0)
				Runner.eq(entry.stars, 0)
			end
		end)
	end)

	describe("clasificación y desempates", function()
		test("gana quien tenga más estrellas aunque tenga menos monedas", function()
			local match = withPlayers(3)
			mustOk(MatchStateMachine.transition(match, "Starting"))
			mustOk(MatchStateMachine.transition(match, "Round"))
			mustOk(MatchStateMachine.addStars(match, 1, 2))
			mustOk(MatchStateMachine.addCoins(match, 1, 5))
			mustOk(MatchStateMachine.addStars(match, 2, 3))
			mustOk(MatchStateMachine.addCoins(match, 2, 1))
			mustOk(MatchStateMachine.addCoins(match, 3, 99))
			local standings = MatchStateMachine.getStandings(match)
			Runner.eq(
				{ standings[1].playerId, standings[2].playerId, standings[3].playerId },
				{ 2, 1, 3 }
			)
			Runner.eq({ standings[1].rank, standings[2].rank, standings[3].rank }, { 1, 2, 3 })
			Runner.eq(MatchStateMachine.getWinners(match), { 2 })
		end)

		test("las monedas desempatan con las mismas estrellas", function()
			local match = matchIn("Round")
			mustOk(MatchStateMachine.addStars(match, 1, 2))
			mustOk(MatchStateMachine.addStars(match, 2, 2))
			mustOk(MatchStateMachine.addCoins(match, 1, 10))
			mustOk(MatchStateMachine.addCoins(match, 2, 11))
			local standings = MatchStateMachine.getStandings(match)
			Runner.eq(standings[1].playerId, 2)
			Runner.eq(standings[1].rank, 1)
			Runner.eq(standings[2].rank, 2)
			Runner.eq(MatchStateMachine.getWinners(match), { 2 })
		end)

		test("empate total comparte puesto y ambos ganan, ordenados por llegada", function()
			local match = withPlayers(4)
			mustOk(MatchStateMachine.transition(match, "Starting"))
			mustOk(MatchStateMachine.transition(match, "Round"))
			mustOk(MatchStateMachine.addStars(match, 3, 1))
			mustOk(MatchStateMachine.addCoins(match, 3, 4))
			mustOk(MatchStateMachine.addStars(match, 2, 1))
			mustOk(MatchStateMachine.addCoins(match, 2, 4))
			local standings = MatchStateMachine.getStandings(match)
			Runner.eq({ standings[1].playerId, standings[2].playerId }, { 2, 3 })
			Runner.eq(
				{ standings[1].rank, standings[2].rank, standings[3].rank, standings[4].rank },
				{ 1, 1, 3, 3 }
			)
			Runner.eq(MatchStateMachine.getWinners(match), { 2, 3 })
		end)

		test("con 2 jugadores sin puntos ambos empatan en el puesto 1", function()
			local match = matchIn("Round")
			Runner.eq(MatchStateMachine.getWinners(match), { 1, 2 })
		end)

		test("con 8 jugadores ordena todos los puestos", function()
			local match = withPlayers(Config.Match.MaxPlayers)
			mustOk(MatchStateMachine.transition(match, "Starting"))
			mustOk(MatchStateMachine.transition(match, "Round"))
			for id = 1, Config.Match.MaxPlayers do
				mustOk(MatchStateMachine.addStars(match, id, id))
			end
			local standings = MatchStateMachine.getStandings(match)
			Runner.eq(#standings, Config.Match.MaxPlayers)
			for position, entry in standings do
				Runner.eq(entry.playerId, Config.Match.MaxPlayers - position + 1)
				Runner.eq(entry.rank, position)
			end
			Runner.eq(MatchStateMachine.getWinners(match), { Config.Match.MaxPlayers })
		end)
	end)
end
