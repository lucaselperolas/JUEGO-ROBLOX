--!strict
local Config = require("../../src/shared/Config")
local Runner = require("../Runner")
local TurnOrder = require("../../src/shared/TurnOrder")

local LIMIT = Config.Turn.TimeLimitSeconds

local function fixedRng(value: number): (number, number) -> number
	return function(_min: number, _max: number): number
		return value
	end
end

local function ids(count: number): { number }
	local list = {}
	for i = 1, count do
		table.insert(list, 100 + i)
	end
	return list
end

local function mustNew(playerIds: { number }): TurnOrder.TurnOrder
	local order, err = TurnOrder.new(playerIds)
	assert(order, `new falló: {tostring(err)}`)
	return order
end

-- Juega un turno completo del jugador actual (tirada manual + fin de turno).
local function playTurn(order: TurnOrder.TurnOrder, now: number): TurnOrder.TurnEvent?
	local current = TurnOrder.current(order)
	assert(current, "no hay jugador actual")
	local _, rollErr = TurnOrder.submitRoll(order, current, Config.Turn.DiceMin, now)
	assert(rollErr == nil, `tirada falló: {tostring(rollErr)}`)
	local event, endErr = TurnOrder.endTurn(order, now)
	assert(endErr == nil, `endTurn falló: {tostring(endErr)}`)
	return event
end

return function(runner: Runner.Runner)
	local function describe(name: string, define: () -> ())
		Runner.describe(runner, name, define)
	end
	local function test(name: string, fn: () -> ())
		Runner.test(runner, name, fn)
	end

	describe("TurnOrder.new", function()
		test("acepta 2 y 8 jugadores", function()
			Runner.isTrue(TurnOrder.new(ids(Config.Match.MinPlayers)) ~= nil)
			Runner.isTrue(TurnOrder.new(ids(Config.Match.MaxPlayers)) ~= nil)
		end)

		test("rechaza 0 y más del máximo de jugadores", function()
			local a, errA = TurnOrder.new({})
			Runner.isNil(a)
			Runner.eq(errA, "invalid_player_count")
			local b, errB = TurnOrder.new(ids(Config.Match.MaxPlayers + 1))
			Runner.isNil(b)
			Runner.eq(errB, "invalid_player_count")
		end)

		test("rechaza ids duplicados", function()
			local order, err = TurnOrder.new({ 1, 2, 1 })
			Runner.isNil(order)
			Runner.eq(err, "duplicate_player")
		end)
	end)

	describe("TurnOrder.begin", function()
		test("empieza por el primer jugador con el plazo inyectado", function()
			local order = mustNew({ 11, 22, 33 })
			local event, err = TurnOrder.begin(order, 5)
			Runner.isNil(err)
			Runner.eq(event, { kind = "TurnStarted", playerId = 11, deadline = 5 + LIMIT })
			Runner.eq(TurnOrder.current(order), 11)
		end)

		test("no se puede empezar dos veces seguidas", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			local event, err = TurnOrder.begin(order, 0)
			Runner.isNil(event)
			Runner.eq(err, "already_active")
		end)

		test("salta al primer jugador desconectado", function()
			local order = mustNew({ 1, 2, 3 })
			TurnOrder.setConnected(order, 1, false, 0)
			local event = TurnOrder.begin(order, 0)
			Runner.eq(event, { kind = "TurnStarted", playerId = 2, deadline = LIMIT })
		end)

		test("sin jugadores conectados la pasada termina al instante", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.setConnected(order, 1, false, 0)
			TurnOrder.setConnected(order, 2, false, 0)
			local event = TurnOrder.begin(order, 0)
			Runner.eq(event, { kind = "RoundComplete" })
			Runner.isTrue(TurnOrder.isComplete(order))
			Runner.isNil(TurnOrder.current(order))
		end)
	end)

	describe("turnos en orden", function()
		test("cada jugador juega una vez y luego termina la pasada", function()
			local order = mustNew({ 7, 8, 9 })
			TurnOrder.begin(order, 0)
			Runner.eq(
				playTurn(order, 1),
				{ kind = "TurnStarted", playerId = 8, deadline = 1 + LIMIT }
			)
			Runner.eq(
				playTurn(order, 2),
				{ kind = "TurnStarted", playerId = 9, deadline = 2 + LIMIT }
			)
			Runner.eq(playTurn(order, 3), { kind = "RoundComplete" })
			Runner.isTrue(TurnOrder.isComplete(order))
			Runner.isNil(TurnOrder.current(order))
		end)

		test("se puede empezar otra pasada tras completar la anterior", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			playTurn(order, 1)
			playTurn(order, 2)
			local event = TurnOrder.begin(order, 10)
			Runner.eq(event, { kind = "TurnStarted", playerId = 1, deadline = 10 + LIMIT })
			Runner.isFalse(TurnOrder.isComplete(order))
		end)

		test("funciona con 2 jugadores", function()
			local order = mustNew(ids(2))
			TurnOrder.begin(order, 0)
			Runner.eq(TurnOrder.current(order), 101)
			playTurn(order, 1)
			Runner.eq(TurnOrder.current(order), 102)
			Runner.eq(playTurn(order, 2), { kind = "RoundComplete" })
		end)

		test("funciona con 8 jugadores y respeta el orden", function()
			local list = ids(Config.Match.MaxPlayers)
			local order = mustNew(list)
			TurnOrder.begin(order, 0)
			local seen = {}
			for step = 1, #list do
				table.insert(seen, TurnOrder.current(order))
				local event = playTurn(order, step)
				if step == #list then
					Runner.eq(event, { kind = "RoundComplete" })
				end
			end
			Runner.eq(seen, list)
		end)
	end)

	describe("tirada manual", function()
		test("solo el jugador actual puede tirar", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			local event, err = TurnOrder.submitRoll(order, 2, 3, 1)
			Runner.isNil(event)
			Runner.eq(err, "not_your_turn")
		end)

		test("devuelve la tirada y no avanza el turno", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			local event, err = TurnOrder.submitRoll(order, 1, 4, 2)
			Runner.isNil(err)
			Runner.eq(event, { kind = "Rolled", playerId = 1, value = 4 })
			Runner.eq(TurnOrder.current(order), 1)
		end)

		test("rechaza valores fuera de rango o no enteros", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			for _, bad in { 0, Config.Turn.DiceMax + 1, 2.5, -1, 0 / 0, math.huge } do
				local event, err = TurnOrder.submitRoll(order, 1, bad, 1)
				Runner.isNil(event)
				Runner.eq(err, "invalid_roll")
			end
		end)

		test("rechaza una segunda tirada en el mismo turno", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			TurnOrder.submitRoll(order, 1, 3, 1)
			local event, err = TurnOrder.submitRoll(order, 1, 3, 2)
			Runner.isNil(event)
			Runner.eq(err, "already_rolled")
		end)

		test("rechaza tirar sin pasada activa", function()
			local order = mustNew({ 1, 2 })
			local event, err = TurnOrder.submitRoll(order, 1, 3, 0)
			Runner.isNil(event)
			Runner.eq(err, "not_active")
		end)

		test("endTurn exige haber tirado antes", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			local event, err = TurnOrder.endTurn(order, 1)
			Runner.isNil(event)
			Runner.eq(err, "not_rolled")
		end)

		test("endTurn sin pasada activa falla", function()
			local order = mustNew({ 1, 2 })
			local event, err = TurnOrder.endTurn(order, 0)
			Runner.isNil(event)
			Runner.eq(err, "not_active")
		end)
	end)

	describe("límite de tiempo", function()
		test("timeLeft decrece con el tiempo inyectado y no baja de 0", function()
			local order = mustNew({ 1, 2 })
			Runner.eq(TurnOrder.timeLeft(order, 0), 0)
			TurnOrder.begin(order, 100)
			Runner.eq(TurnOrder.timeLeft(order, 100), LIMIT)
			Runner.eq(TurnOrder.timeLeft(order, 104), LIMIT - 4)
			Runner.eq(TurnOrder.timeLeft(order, 500), 0)
		end)

		test("tick antes del plazo no hace nada", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			Runner.isNil(TurnOrder.tick(order, LIMIT - 0.001, fixedRng(3)))
		end)

		test("tick en el plazo lanza el dado automático", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			local event = TurnOrder.tick(order, LIMIT, fixedRng(5))
			Runner.eq(event, { kind = "AutoRolled", playerId = 1, value = 5 })
		end)

		test("la tirada automática pide el rango del dado al generador", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			local seenMin, seenMax = 0, 0
			TurnOrder.tick(order, LIMIT, function(min: number, max: number): number
				seenMin, seenMax = min, max
				return min
			end)
			Runner.eq(seenMin, Config.Turn.DiceMin)
			Runner.eq(seenMax, Config.Turn.DiceMax)
		end)

		test("tick no repite el dado automático ni pisa una tirada manual", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			TurnOrder.tick(order, LIMIT, fixedRng(2))
			Runner.isNil(TurnOrder.tick(order, LIMIT + 5, fixedRng(6)))
			local other = mustNew({ 1, 2 })
			TurnOrder.begin(other, 0)
			TurnOrder.submitRoll(other, 1, 4, 3)
			Runner.isNil(TurnOrder.tick(other, LIMIT + 5, fixedRng(6)))
		end)

		test("tras la tirada automática se puede cerrar el turno", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			TurnOrder.tick(order, LIMIT, fixedRng(2))
			local event = TurnOrder.endTurn(order, LIMIT + 1)
			Runner.eq(event, { kind = "TurnStarted", playerId = 2, deadline = LIMIT + 1 + LIMIT })
		end)

		test("una tirada manual fuera de plazo se rechaza", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			local event, err = TurnOrder.submitRoll(order, 1, 3, LIMIT)
			Runner.isNil(event)
			Runner.eq(err, "time_expired")
		end)

		test("un generador fuera de rango se acota al dado", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			local event = TurnOrder.tick(order, LIMIT, fixedRng(99))
			Runner.eq(event, { kind = "AutoRolled", playerId = 1, value = Config.Turn.DiceMax })
		end)

		test("tick sin pasada activa no hace nada", function()
			local order = mustNew({ 1, 2 })
			Runner.isNil(TurnOrder.tick(order, 1000, fixedRng(3)))
		end)
	end)

	describe("desconexiones", function()
		test("se salta a un jugador que se desconecta antes de su turno", function()
			local order = mustNew({ 1, 2, 3 })
			TurnOrder.begin(order, 0)
			Runner.isNil(TurnOrder.setConnected(order, 2, false, 1))
			Runner.eq(
				playTurn(order, 2),
				{ kind = "TurnStarted", playerId = 3, deadline = 2 + LIMIT }
			)
		end)

		test("si se va el jugador activo el turno pasa al siguiente conectado", function()
			local order = mustNew({ 1, 2, 3 })
			TurnOrder.begin(order, 0)
			local event, err = TurnOrder.setConnected(order, 1, false, 4)
			Runner.isNil(err)
			Runner.eq(event, { kind = "TurnStarted", playerId = 2, deadline = 4 + LIMIT })
			Runner.eq(TurnOrder.current(order), 2)
		end)

		test("también avanza si el activo se va después de tirar", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			TurnOrder.submitRoll(order, 1, 3, 1)
			local event = TurnOrder.setConnected(order, 1, false, 2)
			Runner.eq(event, { kind = "TurnStarted", playerId = 2, deadline = 2 + LIMIT })
			-- el nuevo turno parte sin tirada previa
			local _, err = TurnOrder.submitRoll(order, 2, 3, 3)
			Runner.isNil(err)
		end)

		test("si se va el último jugador pendiente termina la pasada", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			playTurn(order, 1)
			local event = TurnOrder.setConnected(order, 2, false, 2)
			Runner.eq(event, { kind = "RoundComplete" })
			Runner.isTrue(TurnOrder.isComplete(order))
		end)

		test("quedan solo los conectados en la siguiente pasada", function()
			local order = mustNew({ 1, 2, 3 })
			TurnOrder.begin(order, 0)
			TurnOrder.setConnected(order, 1, false, 1)
			playTurn(order, 2)
			playTurn(order, 3)
			Runner.isTrue(TurnOrder.isComplete(order))
			local event = TurnOrder.begin(order, 10)
			Runner.eq(event, { kind = "TurnStarted", playerId = 2, deadline = 10 + LIMIT })
		end)

		test("un jugador que vuelve entra en la siguiente pasada", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.setConnected(order, 1, false, 0)
			TurnOrder.setConnected(order, 1, true, 0)
			local event = TurnOrder.begin(order, 0)
			Runner.eq(event, { kind = "TurnStarted", playerId = 1, deadline = LIMIT })
		end)

		test("jugador desconocido devuelve error", function()
			local order = mustNew({ 1, 2 })
			local event, err = TurnOrder.setConnected(order, 99, false, 0)
			Runner.isNil(event)
			Runner.eq(err, "unknown_player")
		end)

		test("marcar conectado a quien ya lo está no cambia nada", function()
			local order = mustNew({ 1, 2 })
			TurnOrder.begin(order, 0)
			local event, err = TurnOrder.setConnected(order, 1, true, 1)
			Runner.isNil(event)
			Runner.isNil(err)
			Runner.eq(TurnOrder.current(order), 1)
		end)
	end)
end
