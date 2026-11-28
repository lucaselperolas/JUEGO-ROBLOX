--!strict
local BoardData = require("../../src/shared/BoardData")
local Config = require("../../src/shared/Config")
local GreyboxLayout = require("../../src/shared/GreyboxLayout")
local Runner = require("../Runner")

local EPSILON = 0.01

type Spec = GreyboxLayout.PartSpec

-- Esquinas en XZ de un rectángulo orientado (mismo convenio de yaw que Roblox).
local function axesOf(spec: Spec): ({ number }, { number })
	local theta = math.rad(spec.yawDegrees)
	return { math.cos(theta), -math.sin(theta) }, { math.sin(theta), math.cos(theta) }
end

local function project(spec: Spec, axis: { number }): (number, number)
	local u, v = axesOf(spec)
	local radius = math.abs(u[1] * axis[1] + u[2] * axis[2]) * spec.size.x / 2
		+ math.abs(v[1] * axis[1] + v[2] * axis[2]) * spec.size.z / 2
	local center = spec.position.x * axis[1] + spec.position.z * axis[2]
	return center - radius, center + radius
end

-- SAT en XZ; `margin` reduce el solape exigido para tolerar contacto por borde.
local function overlaps(a: Spec, b: Spec): boolean
	local axes: { { number } } = {}
	for _, spec in { a, b } do
		local u, v = axesOf(spec)
		table.insert(axes, u)
		table.insert(axes, v)
	end
	for _, axis in axes do
		local minA, maxA = project(a, axis)
		local minB, maxB = project(b, axis)
		if maxA <= minB + EPSILON or maxB <= minA + EPSILON then
			return false
		end
	end
	return true
end

local function byKind(specs: { Spec }, kind: string): { Spec }
	local result: { Spec } = {}
	for _, spec in specs do
		if spec.kind == kind then
			table.insert(result, spec)
		end
	end
	return result
end

local function colorKey(spec: Spec): string
	return `{spec.color.r},{spec.color.g},{spec.color.b}`
end

return function(runner: Runner.Runner)
	local function test(name: string, fn: () -> ())
		Runner.test(runner, `GreyboxLayout > {name}`, fn)
	end

	local specs = GreyboxLayout.build(BoardData)
	local tiles = {}
	for _, spec in specs do
		if spec.tileId ~= nil and spec.kind ~= "Link" then
			table.insert(tiles, spec)
		end
	end

	test("hay una casilla por tile con tamaño 6x1x6 y cara superior en y=0", function()
		Runner.eq(#tiles, #BoardData)
		for _, spec in tiles do
			Runner.eq(spec.size, { x = 6, y = 1, z = 6 })
			Runner.eq(spec.position.y + spec.size.y / 2, 0)
		end
	end)

	test("cada casilla está en la posición x,z de su tile", function()
		for _, tile in BoardData do
			local found: Spec? = nil
			for _, spec in tiles do
				if spec.tileId == tile.id then
					found = spec
				end
			end
			local spec = found :: Spec
			Runner.eq(spec.position.x, tile.position.x)
			Runner.eq(spec.position.z, tile.position.z)
			Runner.eq(spec.tileKind, tile.kind)
		end
	end)

	test("nombres con convención Tile_NN_Tipo, Link_NN_NN e IslandBase", function()
		local names: { [string]: boolean } = {}
		for _, spec in specs do
			names[spec.name] = true
		end
		Runner.isTrue(names["Tile_01_Neutral"])
		Runner.isTrue(names["Tile_02_Coins"])
		Runner.isTrue(names["Link_01_02"])
		Runner.isTrue(names["Link_03_29"])
		Runner.isTrue(names["IslandBase"])
	end)

	test("el número de conectores es el número de enlaces next", function()
		local links = 0
		for _, tile in BoardData do
			links += #tile.next
		end
		Runner.eq(#byKind(specs, "Link"), links)
	end)

	test("los nombres son únicos", function()
		local seen: { [string]: boolean } = {}
		for _, spec in specs do
			Runner.isFalse(seen[spec.name] == true, `nombre repetido: {spec.name}`)
			seen[spec.name] = true
		end
	end)

	test("ningún conector solapa ninguna casilla", function()
		for _, link in byKind(specs, "Link") do
			for _, tile in tiles do
				Runner.isFalse(overlaps(link, tile), `{link.name} solapa {tile.name}`)
			end
		end
	end)

	test("los conectores unen exactamente los bordes de sus dos casillas", function()
		local tileById: { [number]: Spec } = {}
		for _, spec in tiles do
			tileById[spec.tileId :: number] = spec
		end
		local links = byKind(specs, "Link")
		Runner.isTrue(#links > 0)
		for _, link in links do
			local from = tileById[link.fromId :: number]
			local to = tileById[link.toId :: number]
			local dx = to.position.x - from.position.x
			local dz = to.position.z - from.position.z
			local gap = math.sqrt(dx * dx + dz * dz)
			local axis = { dx / gap, dz / gap }
			-- Borde de salida de `from` y de entrada de `to` medidos sobre el eje del enlace.
			local _, fromEdge = project(from, axis)
			local toEdge, _ = project(to, axis)
			local linkStart, linkEnd = project(link, axis)
			Runner.isTrue(link.size.x > 0, `{link.name} con longitud no positiva`)
			Runner.isTrue(math.abs(linkStart - fromEdge) < EPSILON, `{link.name}: inicio`)
			Runner.isTrue(math.abs(linkEnd - toEdge) < EPSILON, `{link.name}: final`)
			Runner.isTrue(
				math.abs(link.size.x - (toEdge - fromEdge)) < EPSILON,
				`{link.name}: longitud {link.size.x} frente a la distancia entre bordes {toEdge - fromEdge}`
			)
			Runner.eq(link.size.z, Config.Greybox.LinkWidth)
		end
	end)

	test("las casillas no se solapan entre sí", function()
		for i = 1, #tiles do
			for j = i + 1, #tiles do
				Runner.isFalse(
					overlaps(tiles[i], tiles[j]),
					`{tiles[i].name} solapa {tiles[j].name}`
				)
			end
		end
	end)

	test("el color es distinto por tipo de casilla", function()
		-- Las 3 Neutral son salida y bifurcaciones (colores propios), así que el color de
		-- Neutral se comprueba en la configuración y el resto, en las casillas generadas.
		local kinds = { "Coins", "Loss", "Star", "Event", "Neutral" }
		local seenColors: { [string]: string } = {}
		for _, kind in kinds do
			local c = (Config.Greybox.Colors :: any)[kind] :: GreyboxLayout.Rgb
			local key = `{c.r},{c.g},{c.b}`
			Runner.isNil(seenColors[key], `{kind} comparte color con {seenColors[key]}`)
			seenColors[key] = kind
		end
		local plain = byKind(tiles, "Tile")
		Runner.isTrue(#plain > 0)
		for _, spec in plain do
			local c = (Config.Greybox.Colors :: any)[spec.tileKind :: string] :: GreyboxLayout.Rgb
			Runner.eq(spec.color, c, spec.name)
		end
	end)

	test("la salida y las bifurcaciones se distinguen de cualquier otra casilla", function()
		local start = byKind(tiles, "Start")
		Runner.eq(#start, 1)
		Runner.eq(start[1].tileId, Config.Board.StartTileId)
		local forks = byKind(tiles, "Fork")
		Runner.eq(#forks, 2)
		local forkIds = { forks[1].tileId, forks[2].tileId }
		table.sort(forkIds :: { number })
		Runner.eq(forkIds, { 3, 17 })
		local plain: { [string]: boolean } = {}
		for _, spec in byKind(tiles, "Tile") do
			plain[colorKey(spec)] = true
		end
		for _, spec in { start[1], forks[1], forks[2] } do
			Runner.isFalse(plain[colorKey(spec)] == true, `{spec.name} no se distingue`)
		end
		Runner.isFalse(colorKey(start[1]) == colorKey(forks[1]))
	end)

	test(
		"el disco base tiene radio Radius + margen, es gris claro y queda bajo las casillas",
		function()
			local base = byKind(specs, "Base")
			Runner.eq(#base, 1)
			Runner.eq(base[1].name, "IslandBase")
			local diameter = (Config.Board.Radius + Config.Greybox.BaseMargin) * 2
			Runner.eq(base[1].size.x, diameter)
			Runner.eq(base[1].size.z, diameter)
			Runner.isTrue(base[1].position.y + base[1].size.y / 2 <= -Config.Greybox.TileSize.y)
		end
	)

	test("es determinista: otra construcción da el mismo resultado", function()
		Runner.eq(GreyboxLayout.build(BoardData), specs)
	end)

	test("cada casilla mira exactamente a su next[1] (sin giros correctores)", function()
		local byId: { [number]: BoardData.Tile } = {}
		for _, tile in BoardData do
			byId[tile.id] = tile
		end
		for _, spec in tiles do
			local tile = byId[spec.tileId :: number]
			local target = byId[tile.next[1]]
			local dx = target.position.x - tile.position.x
			local dz = target.position.z - tile.position.z
			local expected = math.deg(math.atan2(-dz, dx))
			Runner.isTrue(
				math.abs(spec.yawDegrees - expected) < 1e-9,
				`{spec.name}: yaw {spec.yawDegrees}, esperado {expected}`
			)
		end
	end)

	test("build() hace una sola pasada: cada casilla, conector y la base salen una vez", function()
		local links = 0
		for _, tile in BoardData do
			links += #tile.next
		end
		-- Casillas + conectores + 1 disco base; sin partes repetidas ni de más.
		Runner.eq(#specs, #BoardData + links + 1)
		Runner.eq(#GreyboxLayout.build(BoardData), #specs)
	end)
end
