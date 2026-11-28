--!strict
-- Máquina de estados de la partida. Lógica pura (sin APIs de Roblox, apta para Lune).
-- Lobby -> Starting -> Round (BoardTurns -> Minigame -> RoundResults) -> FinalResults -> Closing
-- Las operaciones inválidas devuelven un Result con `error`; no lanzan excepciones.
local Config = require("./Config")
local TurnOrder = require("./TurnOrder")

export type StateName = "Lobby" | "Starting" | "Round" | "FinalResults" | "Closing"
export type PhaseName = "BoardTurns" | "Minigame" | "RoundResults"

export type ErrorCode =
	"invalid_round_count"
	| "match_full"
	| "duplicate_player"
	| "unknown_player"
	| "player_disconnected"
	| "wrong_state"
	| "unknown_state"
	| "invalid_transition"
	| "not_enough_players"
	| "turns_pending"
	| "invalid_amount"

export type Result = {
	ok: boolean,
	error: ErrorCode?,
	turnEvent: TurnOrder.TurnEvent?,
}

export type PlayerRecord = {
	stars: number,
	coins: number,
	connected: boolean,
}

export type Match = {
	state: StateName,
	phase: PhaseName?,
	round: number,
	totalRounds: number,
	players: { [number]: PlayerRecord },
	joinOrder: { number },
	turnOrder: TurnOrder.TurnOrder?,
}

export type Standing = {
	playerId: number,
	stars: number,
	coins: number,
	rank: number,
	connected: boolean,
}

local MatchStateMachine = {}

-- Transiciones válidas (desde -> hasta).
local VALID_TRANSITIONS: { [StateName]: { [StateName]: boolean } } = {
	Lobby = { Starting = true, Closing = true },
	Starting = { Lobby = true, Round = true, Closing = true },
	Round = { FinalResults = true, Closing = true },
	FinalResults = { Closing = true },
	Closing = {},
}

local function success(turnEvent: TurnOrder.TurnEvent?): Result
	return { ok = true, error = nil, turnEvent = turnEvent }
end

local function failure(code: ErrorCode): Result
	return { ok = false, error = code, turnEvent = nil }
end

local function isInteger(value: number): boolean
	return value == value and math.abs(value) ~= math.huge and value == math.floor(value)
end

function MatchStateMachine.new(totalRounds: number?): (Match?, ErrorCode?)
	local rounds = if totalRounds == nil then Config.Match.RoundCount else totalRounds
	if not isInteger(rounds) or rounds < 1 then
		return nil, "invalid_round_count"
	end
	return {
		state = "Lobby",
		phase = nil,
		round = 0,
		totalRounds = rounds,
		players = {},
		joinOrder = {},
		turnOrder = nil,
	},
		nil
end

function MatchStateMachine.connectedCount(match: Match): number
	local count = 0
	for _, record in match.players do
		if record.connected then
			count += 1
		end
	end
	return count
end

-- Decisión de diseño abierta: qué hacer si bajamos del mínimo. Aquí solo se informa.
function MatchStateMachine.canContinue(match: Match): boolean
	return MatchStateMachine.connectedCount(match) >= Config.Match.MinPlayers
end

function MatchStateMachine.addPlayer(match: Match, playerId: number): Result
	if match.state ~= "Lobby" then
		return failure("wrong_state")
	end
	if match.players[playerId] ~= nil then
		return failure("duplicate_player")
	end
	if #match.joinOrder >= Config.Match.MaxPlayers then
		return failure("match_full")
	end
	match.players[playerId] = { stars = 0, coins = 0, connected = true }
	table.insert(match.joinOrder, playerId)
	return success(nil)
end

-- En el lobby elimina al jugador; con la partida en marcha lo marca desconectado
-- (conserva sus puntos) y le salta los turnos. `now` es el tiempo inyectado.
function MatchStateMachine.removePlayer(match: Match, playerId: number, now: number?): Result
	if match.state == "Closing" then
		return failure("wrong_state")
	end
	local record = match.players[playerId]
	if record == nil then
		return failure("unknown_player")
	end
	if match.state == "Lobby" then
		match.players[playerId] = nil
		local index = table.find(match.joinOrder, playerId)
		if index then
			table.remove(match.joinOrder, index)
		end
		return success(nil)
	end
	if not record.connected then
		return failure("player_disconnected")
	end
	record.connected = false
	local turnEvent: TurnOrder.TurnEvent? = nil
	if match.turnOrder then
		turnEvent = TurnOrder.setConnected(match.turnOrder, playerId, false, now or 0)
	end
	return success(turnEvent)
end

-- Crea el orden de turnos con todos los jugadores; los desconectados se saltan.
local function newTurnOrder(match: Match): TurnOrder.TurnOrder?
	local order = TurnOrder.new(match.joinOrder)
	if order == nil then
		return nil
	end
	for _, id in match.joinOrder do
		if not match.players[id].connected then
			TurnOrder.setConnected(order, id, false, 0)
		end
	end
	return order
end

local function enterRound(match: Match, round: number)
	match.round = round
	match.phase = "BoardTurns"
	match.turnOrder = newTurnOrder(match)
end

local function enterFinalResults(match: Match)
	match.state = "FinalResults"
	match.phase = nil
	match.turnOrder = nil
end

function MatchStateMachine.transition(match: Match, to: StateName): Result
	if VALID_TRANSITIONS[to] == nil then
		return failure("unknown_state")
	end
	if not VALID_TRANSITIONS[match.state][to] then
		return failure("invalid_transition")
	end
	if (to == "Starting" or to == "Round") and not MatchStateMachine.canContinue(match) then
		return failure("not_enough_players")
	end
	match.state = to
	if to == "Round" then
		enterRound(match, 1)
	elseif to == "FinalResults" then
		enterFinalResults(match)
	elseif to == "Closing" then
		match.phase = nil
		match.turnOrder = nil
	end
	return success(nil)
end

-- Avanza la fase dentro de la ronda; tras RoundResults pasa a la ronda siguiente o a FinalResults.
function MatchStateMachine.advancePhase(match: Match): Result
	if match.state ~= "Round" then
		return failure("wrong_state")
	end
	if match.phase == "BoardTurns" then
		local order = match.turnOrder
		if order and not TurnOrder.isComplete(order) then
			return failure("turns_pending")
		end
		match.phase = "Minigame"
	elseif match.phase == "Minigame" then
		match.phase = "RoundResults"
	elseif match.round >= match.totalRounds then
		enterFinalResults(match)
	else
		enterRound(match, match.round + 1)
	end
	return success(nil)
end

local function addScore(
	match: Match,
	playerId: number,
	amount: number,
	field: "stars" | "coins"
): Result
	if match.state ~= "Round" then
		return failure("wrong_state")
	end
	local record = match.players[playerId]
	if record == nil then
		return failure("unknown_player")
	end
	if not isInteger(amount) then
		return failure("invalid_amount")
	end
	record[field] = math.max(0, record[field] + amount)
	return success(nil)
end

function MatchStateMachine.addStars(match: Match, playerId: number, amount: number): Result
	return addScore(match, playerId, amount, "stars")
end

function MatchStateMachine.addCoins(match: Match, playerId: number, amount: number): Result
	return addScore(match, playerId, amount, "coins")
end

-- Más estrellas primero, monedas como desempate; empate total comparte puesto
-- y se ordena por orden de llegada. Incluye a quienes se fueron.
function MatchStateMachine.getStandings(match: Match): { Standing }
	local entries: { Standing } = {}
	local arrival: { [number]: number } = {}
	for index, id in match.joinOrder do
		local record = match.players[id]
		arrival[id] = index
		table.insert(entries, {
			playerId = id,
			stars = record.stars,
			coins = record.coins,
			rank = 0,
			connected = record.connected,
		})
	end
	table.sort(entries, function(a: Standing, b: Standing): boolean
		if a.stars ~= b.stars then
			return a.stars > b.stars
		end
		if a.coins ~= b.coins then
			return a.coins > b.coins
		end
		return arrival[a.playerId] < arrival[b.playerId]
	end)
	for position, entry in entries do
		local previous = entries[position - 1]
		if previous and previous.stars == entry.stars and previous.coins == entry.coins then
			entry.rank = previous.rank
		else
			entry.rank = position
		end
	end
	return entries
end

function MatchStateMachine.getWinners(match: Match): { number }
	local winners: { number } = {}
	for _, entry in MatchStateMachine.getStandings(match) do
		if entry.rank == 1 then
			table.insert(winners, entry.playerId)
		end
	end
	return winners
end

return MatchStateMachine
