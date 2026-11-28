--!strict
-- Orden de turnos individuales del tablero. Lógica pura: el tiempo ("now", en segundos)
-- y el generador de números aleatorios se inyectan; no usa APIs de Roblox.
local Config = require("./Config")

export type ErrorCode =
	"invalid_player_count"
	| "duplicate_player"
	| "unknown_player"
	| "already_active"
	| "not_active"
	| "not_your_turn"
	| "already_rolled"
	| "not_rolled"
	| "invalid_roll"
	| "time_expired"

export type EventKind = "TurnStarted" | "Rolled" | "AutoRolled" | "RoundComplete"

export type TurnEvent = {
	kind: EventKind,
	playerId: number?,
	value: number?,
	deadline: number?,
}

export type Status = "Idle" | "Active" | "Complete"

export type TurnOrder = {
	order: { number },
	connected: { [number]: boolean },
	status: Status,
	index: number,
	rolled: boolean,
	deadline: number,
}

export type Rng = (min: number, max: number) -> number

local TurnOrder = {}

function TurnOrder.new(playerIds: { number }): (TurnOrder?, ErrorCode?)
	if #playerIds < 1 or #playerIds > Config.Match.MaxPlayers then
		return nil, "invalid_player_count"
	end
	local order: { number } = {}
	local connected: { [number]: boolean } = {}
	for _, id in playerIds do
		if connected[id] ~= nil then
			return nil, "duplicate_player"
		end
		connected[id] = true
		table.insert(order, id)
	end
	return {
		order = order,
		connected = connected,
		status = "Idle",
		index = 0,
		rolled = false,
		deadline = 0,
	},
		nil
end

-- Pone en turno al primer jugador conectado desde `from`; si no queda ninguno, cierra la pasada.
local function moveTo(self: TurnOrder, from: number, now: number): TurnEvent
	for index = from, #self.order do
		local id = self.order[index]
		if self.connected[id] then
			self.status = "Active"
			self.index = index
			self.rolled = false
			self.deadline = now + Config.Turn.TimeLimitSeconds
			return { kind = "TurnStarted", playerId = id, deadline = self.deadline }
		end
	end
	self.status = "Complete"
	self.index = 0
	self.rolled = false
	self.deadline = 0
	return { kind = "RoundComplete" }
end

function TurnOrder.begin(self: TurnOrder, now: number): (TurnEvent?, ErrorCode?)
	if self.status == "Active" then
		return nil, "already_active"
	end
	return moveTo(self, 1, now), nil
end

function TurnOrder.current(self: TurnOrder): number?
	if self.status ~= "Active" then
		return nil
	end
	return self.order[self.index]
end

function TurnOrder.isComplete(self: TurnOrder): boolean
	return self.status == "Complete"
end

function TurnOrder.timeLeft(self: TurnOrder, now: number): number
	if self.status ~= "Active" then
		return 0
	end
	return math.max(0, self.deadline - now)
end

local function isValidRoll(value: number): boolean
	return value == value
		and value == math.floor(value)
		and value >= Config.Turn.DiceMin
		and value <= Config.Turn.DiceMax
end

function TurnOrder.submitRoll(
	self: TurnOrder,
	playerId: number,
	value: number,
	now: number
): (TurnEvent?, ErrorCode?)
	if self.status ~= "Active" then
		return nil, "not_active"
	end
	if self.order[self.index] ~= playerId then
		return nil, "not_your_turn"
	end
	if self.rolled then
		return nil, "already_rolled"
	end
	if not isValidRoll(value) then
		return nil, "invalid_roll"
	end
	if now >= self.deadline then
		return nil, "time_expired"
	end
	self.rolled = true
	return { kind = "Rolled", playerId = playerId, value = value }, nil
end

-- Dado automático cuando se agota el tiempo del turno. Devuelve nil si no corresponde.
function TurnOrder.tick(self: TurnOrder, now: number, rng: Rng): TurnEvent?
	if self.status ~= "Active" or self.rolled or now < self.deadline then
		return nil
	end
	local raw = rng(Config.Turn.DiceMin, Config.Turn.DiceMax)
	local value = if raw == raw
		then math.clamp(math.floor(raw), Config.Turn.DiceMin, Config.Turn.DiceMax)
		else Config.Turn.DiceMin
	self.rolled = true
	return { kind = "AutoRolled", playerId = self.order[self.index], value = value }
end

function TurnOrder.endTurn(self: TurnOrder, now: number): (TurnEvent?, ErrorCode?)
	if self.status ~= "Active" then
		return nil, "not_active"
	end
	if not self.rolled then
		return nil, "not_rolled"
	end
	return moveTo(self, self.index + 1, now), nil
end

-- Devuelve un evento solo si la desconexión del jugador activo obliga a avanzar el turno.
function TurnOrder.setConnected(
	self: TurnOrder,
	playerId: number,
	isConnected: boolean,
	now: number
): (TurnEvent?, ErrorCode?)
	if self.connected[playerId] == nil then
		return nil, "unknown_player"
	end
	local wasConnected = self.connected[playerId]
	self.connected[playerId] = isConnected
	if
		wasConnected
		and not isConnected
		and self.status == "Active"
		and self.order[self.index] == playerId
	then
		return moveTo(self, self.index + 1, now), nil
	end
	return nil, nil
end

return TurnOrder
