--!strict
local Config = require("../../src/shared/Config")
local Runner = require("../Runner")
local TileSlots = require("../../src/shared/TileSlots")

type Vec = { x: number, y: number, z: number }

local CENTER: Vec = { x = 12.5, y = 0, z = -7.25 }
local EPSILON = 1e-6

local function horizontalDistance(a: Vec, b: Vec): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

local function minPairDistance(points: { Vec }): number
	local best = math.huge
	for i = 1, #points do
		for j = i + 1, #points do
			best = math.min(best, horizontalDistance(points[i], points[j]))
		end
	end
	return best
end

return function(runner: Runner.Runner)
	local function describe(name: string, define: () -> ())
		Runner.describe(runner, name, define)
	end
	local function test(name: string, fn: () -> ())
		Runner.test(runner, name, fn)
	end

	local maxPlayers = Config.Match.MaxPlayers
	local yaws = { 0, 37.5, 90, -135, 180 }

	describe("TileSlots.positions", function()
		test("devuelve una posición por jugador (1 a MaxPlayers)", function()
			for count = 1, maxPlayers do
				Runner.eq(#TileSlots.positions(CENTER, 0, count), count, `count {count}`)
			end
		end)

		test("con 1 jugador devuelve el centro de la casilla", function()
			for _, yaw in yaws do
				Runner.eq(TileSlots.positions(CENTER, yaw, 1), { CENTER })
			end
		end)

		test("todas quedan dentro del radio permitido y a la altura del centro", function()
			local limit = TileSlots.maxRadius()
			local size = Config.Greybox.TileSize
			-- El radio permitido deja EdgeMargin hasta el borde más cercano de la casilla.
			Runner.isTrue(
				math.abs(limit - (math.min(size.x, size.z) / 2 - Config.TileSlots.EdgeMargin))
					< EPSILON,
				`maxRadius {limit}`
			)
			Runner.isTrue(limit > 0, "el radio permitido debe ser positivo")
			for count = 1, maxPlayers do
				for _, yaw in yaws do
					for index, point in TileSlots.positions(CENTER, yaw, count) do
						local distance = horizontalDistance(point, CENTER)
						Runner.isTrue(
							distance <= limit + EPSILON,
							`count {count}, yaw {yaw}, slot {index}: {distance} > {limit}`
						)
						Runner.eq(point.y, CENTER.y)
					end
				end
			end
		end)

		test("los jugadores quedan separados (distancia mínima entre posiciones)", function()
			local spacing = Config.TileSlots.PreferredSpacing
			for count = 2, maxPlayers do
				-- Lo mejor posible en un círculo de radio maxRadius: la cuerda entre vecinos.
				local bestOnCircle = 2 * TileSlots.maxRadius() * math.sin(math.pi / count)
				local expected = math.min(spacing, bestOnCircle)
				for _, yaw in yaws do
					local points = TileSlots.positions(CENTER, yaw, count)
					Runner.eq(#points, count, `count {count}`)
					local distance = minPairDistance(points)
					Runner.isTrue(
						distance >= expected - EPSILON,
						`count {count}, yaw {yaw}: {distance} < {expected}`
					)
				end
			end
		end)

		test("el reparto queda centrado en la casilla", function()
			for count = 2, maxPlayers do
				local sumX, sumZ = 0, 0
				local points = TileSlots.positions(CENTER, 15, count)
				for _, point in points do
					sumX += point.x
					sumZ += point.z
				end
				Runner.isTrue(math.abs(sumX / count - CENTER.x) < EPSILON, `x con {count}`)
				Runner.isTrue(math.abs(sumZ / count - CENTER.z) < EPSILON, `z con {count}`)
			end
		end)

		test("es determinista: mismas entradas, mismas posiciones en el mismo orden", function()
			for count = 1, maxPlayers do
				for _, yaw in yaws do
					Runner.eq(#TileSlots.positions(CENTER, yaw, count), count)
					Runner.eq(
						TileSlots.positions(CENTER, yaw, count),
						TileSlots.positions(CENTER, yaw, count),
						`count {count}, yaw {yaw}`
					)
				end
			end
		end)

		test("el yaw gira el reparto: el hueco 1 queda delante (-Z local) de la casilla", function()
			local ahead = TileSlots.positions({ x = 0, y = 0, z = 0 }, 0, 4)[1]
			Runner.isTrue(math.abs(ahead.x) < EPSILON and ahead.z < 0, "yaw 0 mira a -Z")
			-- Con yaw 90 (CFrame.Angles(0, rad(90), 0)) el frente -Z pasa a -X.
			local turned = TileSlots.positions({ x = 0, y = 0, z = 0 }, 90, 4)[1]
			Runner.isTrue(math.abs(turned.z) < EPSILON and turned.x < 0, "yaw 90 mira a -X")
		end)

		test("no modifica el centro recibido", function()
			local center: Vec = { x = 1, y = 2, z = 3 }
			Runner.eq(#TileSlots.positions(center, 45, maxPlayers), maxPlayers)
			Runner.eq(center, { x = 1, y = 2, z = 3 })
		end)

		test("rechaza un nº de jugadores fuera de 1..MaxPlayers o no entero", function()
			for _, count in { 0, -1, maxPlayers + 1, 2.5 } do
				local ok = pcall(TileSlots.positions, CENTER, 0, count)
				Runner.isFalse(ok, `count {count}`)
			end
		end)
	end)
end
