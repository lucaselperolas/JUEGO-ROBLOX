--!strict
-- Servicio de partida desacoplado de Roblox: orquesta MatchStateMachine y TurnOrder con
-- dependencias inyectadas (reloj, rng, jugadores esperados, callback de eventos).
-- Lobby -> Starting -> Round (BoardTurns -> Minigame -> RoundResults) x N -> FinalResults -> Closing
-- Decisiones por defecto de la Fase 2:
--  * Si los conectados bajan del mínimo en plena ronda se pasa a FinalResults.
--  * Un empate total comparte la victoria (ver MatchStateMachine.getWinners).
--  * El orden de turnos es el de llegada y no rota entre rondas.
--  * No hay plazo propio para el movimiento tras la tirada: el turno termina al tirar.
--  * El minijuego es simulado: dura `minigameSeconds` y no puntúa a nadie.
-- Quien maneja el servicio llama a `update` periódicamente (Heartbeat) y notifica
-- entradas/salidas de jugadores; este módulo no lee reloj ni crea aleatoriedad por su cuenta.
local Config = require("./Config")
local MatchStateMachine = require("./MatchStateMachine")
local TurnOrder = require("./TurnOrder")

export type StateName = MatchStateMachine.StateName
export type PhaseName = MatchStateMachine.PhaseName

export type ErrorCode =
	MatchStateMachine.ErrorCode
	| TurnOrder.ErrorCode
	| "invalid_expected_players"
	| "invalid_minigame_duration"
	| "unexpected_player"
	| "finished"

export type Result = {
	ok: boolean,
	error: ErrorCode?,
}

export type EventKind =
	"PlayerJoined"
	| "PlayerLeft"
	| "StateChanged"
	| "RoundStarted"
	| "PhaseChanged"
	| "TurnStarted"
	| "Rolled"
	| "AutoRolled"
	| "MatchEnded"

export type Event = {
	kind: EventKind,
	time: number,
	state: StateName?,
	phase: PhaseName?,
	round: number?,
	playerId: number?,
	value: number?,
	deadline: number?,
	winners: { number }?,
}

export type Dependencies = {
	clock: () -> number,
	rng: TurnOrder.Rng,
	expectedPlayers: { number },
	minigameSeconds: number,
	roundCount: number?,
	onEvent: (Event) -> (),
}

export type Service = {
	match: MatchStateMachine.Match,
	deps: Dependencies,
	expected: { [number]: boolean },
	expectedCount: number,
	-- Fin del temporizador del estado/fase actual (espera del lobby, cuenta atrás, minijuego...).
	deadline: number,
	finished: boolean,
}

local MatchService = {}

local function failure(code: ErrorCode): Result
	return { ok = false, error = code }
end

local OK: Result = { ok = true, error = nil }

local function isInteger(value: number): boolean
	return value == value and math.abs(value) ~= math.huge and value == math.floor(value)
end

function MatchService.new(deps: Dependencies): (Service?, ErrorCode?)
	local count = #deps.expectedPlayers
	if count < Config.Match.MinPlayers or count > Config.Match.MaxPlayers then
		return nil, "invalid_expected_players"
	end
	local expected: { [number]: boolean } = {}
	for _, id in deps.expectedPlayers do
		if type(id) ~= "number" or not isInteger(id) or expected[id] then
			return nil, "invalid_expected_players"
		end
		expected[id] = true
	end
	local duration = deps.minigameSeconds
	if duration ~= duration or duration <= 0 or duration == math.huge then
		return nil, "invalid_minigame_duration"
	end
	local match, err = MatchStateMachine.new(deps.roundCount)
	if match == nil then
		return nil, err
	end
	return {
		match = match,
		deps = deps,
		expected = expected,
		expectedCount = count,
		deadline = deps.clock() + Config.Match.LobbyWaitSeconds,
		finished = false,
	},
		nil
end

local function emit(service: Service, event: Event)
	event.time = service.deps.clock()
	service.deps.onEvent(event)
end

local function simple(kind: EventKind): Event
	return { kind = kind, time = 0 }
end

local function emitState(service: Service)
	local event = simple("StateChanged")
	event.state = service.match.state
	emit(service, event)
end

local function emitPhase(service: Service)
	local event = simple("PhaseChanged")
	event.phase = service.match.phase
	event.round = service.match.round
	emit(service, event)
end

-- Traduce un evento de TurnOrder al del servicio; RoundComplete no se emite (lo cubre PhaseChanged).
local function emitTurnEvent(service: Service, turnEvent: TurnOrder.TurnEvent?)
	if turnEvent == nil or turnEvent.kind == "RoundComplete" then
		return
	end
	local event = simple(turnEvent.kind)
	event.playerId = turnEvent.playerId
	event.value = turnEvent.value
	event.deadline = turnEvent.deadline
	emit(service, event)
end

local function endTurn(service: Service, now: number)
	local order = service.match.turnOrder
	if order == nil then
		return
	end
	local turnEvent = TurnOrder.endTurn(order, now)
	emitTurnEvent(service, turnEvent)
end

local function beginRound(service: Service, now: number)
	local match = service.match
	local round = simple("RoundStarted")
	round.round = match.round
	emit(service, round)
	emitPhase(service)
	local order = match.turnOrder
	if order then
		emitTurnEvent(service, TurnOrder.begin(order, now))
	end
end

local function enterFinalResults(service: Service, now: number)
	emitState(service)
	local ended = simple("MatchEnded")
	ended.winners = MatchStateMachine.getWinners(service.match)
	emit(service, ended)
	service.deadline = now + Config.Match.FinalResultsSeconds
end

local function enterClosing(service: Service)
	MatchStateMachine.transition(service.match, "Closing")
	service.finished = true
	emitState(service)
end

local function enterStarting(service: Service, now: number)
	local result = MatchStateMachine.transition(service.match, "Starting")
	if not result.ok then
		return
	end
	service.deadline = now + Config.Match.StartingSeconds
	emitState(service)
end

local function updateLobby(service: Service, now: number)
	local match = service.match
	if MatchStateMachine.connectedCount(match) >= service.expectedCount then
		enterStarting(service, now)
	elseif now >= service.deadline then
		if MatchStateMachine.canContinue(match) then
			enterStarting(service, now)
		else
			enterClosing(service)
		end
	end
end

local function updateStarting(service: Service, now: number)
	if now < service.deadline then
		return
	end
	local result = MatchStateMachine.transition(service.match, "Round")
	if result.ok then
		emitState(service)
		beginRound(service, now)
		return
	end
	-- Faltan jugadores: vuelve al lobby (la espera original sigue corriendo y acabará cerrando).
	if MatchStateMachine.transition(service.match, "Lobby").ok then
		emitState(service)
	end
end

local function updateBoard(service: Service, now: number)
	local match = service.match
	local order = match.turnOrder
	if order == nil then
		return
	end
	local autoRoll = TurnOrder.tick(order, now, service.deps.rng)
	if autoRoll then
		emitTurnEvent(service, autoRoll)
		endTurn(service, now)
	end
	if TurnOrder.isComplete(order) and MatchStateMachine.advancePhase(match).ok then
		service.deadline = now + service.deps.minigameSeconds
		emitPhase(service)
	end
end

local function updateRoundTimers(service: Service, now: number)
	local match = service.match
	if match.phase == "BoardTurns" then
		updateBoard(service, now)
		return
	end
	if now < service.deadline then
		return
	end
	if match.phase == "Minigame" then
		MatchStateMachine.advancePhase(match)
		service.deadline = now + Config.Match.RoundResultsSeconds
		emitPhase(service)
	elseif match.phase == "RoundResults" then
		MatchStateMachine.advancePhase(match)
		if match.state == "FinalResults" then
			enterFinalResults(service, now)
		else
			beginRound(service, now)
		end
	end
end

-- Avanza lo que corresponda según el reloj inyectado. Llamar con frecuencia (p. ej. Heartbeat).
function MatchService.update(service: Service)
	if service.finished then
		return
	end
	local now = service.deps.clock()
	local state = service.match.state
	if state == "Lobby" then
		updateLobby(service, now)
	elseif state == "Starting" then
		updateStarting(service, now)
	elseif state == "Round" then
		updateRoundTimers(service, now)
	elseif state == "FinalResults" and now >= service.deadline then
		enterClosing(service)
	end
end

function MatchService.playerJoined(service: Service, playerId: number): Result
	if service.finished then
		return failure("finished")
	end
	if not service.expected[playerId] then
		return failure("unexpected_player")
	end
	local result = MatchStateMachine.addPlayer(service.match, playerId)
	if not result.ok then
		return failure(result.error or "wrong_state")
	end
	local event = simple("PlayerJoined")
	event.playerId = playerId
	emit(service, event)
	return OK
end

function MatchService.playerLeft(service: Service, playerId: number): Result
	if service.finished then
		return failure("finished")
	end
	local now = service.deps.clock()
	local match = service.match
	local result = MatchStateMachine.removePlayer(match, playerId, now)
	if not result.ok then
		return failure(result.error or "unknown_player")
	end
	local event = simple("PlayerLeft")
	event.playerId = playerId
	emit(service, event)
	emitTurnEvent(service, result.turnEvent)
	if match.state == "Round" and not MatchStateMachine.canContinue(match) then
		if MatchStateMachine.transition(match, "FinalResults").ok then
			enterFinalResults(service, now)
		end
	end
	return OK
end

-- Tirada manual del jugador en turno; el servidor valida jugador, rango y plazo.
function MatchService.submitRoll(service: Service, playerId: number, value: number): Result
	if service.finished then
		return failure("finished")
	end
	local match = service.match
	local order = match.turnOrder
	if match.state ~= "Round" or match.phase ~= "BoardTurns" or order == nil then
		return failure("wrong_state")
	end
	local now = service.deps.clock()
	local turnEvent, err = TurnOrder.submitRoll(order, playerId, value, now)
	if turnEvent == nil then
		return failure(err or "not_active")
	end
	emitTurnEvent(service, turnEvent)
	endTurn(service, now)
	return OK
end

function MatchService.isFinished(service: Service): boolean
	return service.finished
end

return MatchService
