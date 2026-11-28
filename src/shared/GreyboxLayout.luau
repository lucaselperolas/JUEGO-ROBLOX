--!strict
-- Diseño puro del greybox del tablero: convierte BoardData en especificaciones de partes.
-- Sin APIs de Roblox (se prueba con Lune); BoardBuilderService las materializa.
--
-- Convenio de yaw: rotación en grados alrededor de Y, igual que CFrame.Angles(0, rad(yaw), 0).
-- Con ese yaw el eje local X de la parte apunta a (cos yaw, 0, -sin yaw) en el mundo; por eso
-- yaw = atan2(-dz, dx). Las casillas miran por defecto a su next[1] y los conectores van a lo
-- largo de X, de borde a borde de sus dos casillas.
local BoardData = require("./BoardData")
local Config = require("./Config")

export type Vec3 = { x: number, y: number, z: number }
export type Rgb = { r: number, g: number, b: number }
export type PartKind = "Tile" | "Start" | "Fork" | "Link" | "Base"

export type PartSpec = {
	name: string,
	size: Vec3,
	position: Vec3,
	yawDegrees: number,
	color: Rgb,
	kind: PartKind,
	-- Solo casillas (Tile/Start/Fork): id y tipo de juego del tile.
	tileId: number?,
	tileKind: BoardData.TileKind?,
	-- Solo conectores: ids de las casillas que une.
	fromId: number?,
	toId: number?,
}

local Greybox = Config.Greybox

local GreyboxLayout = {}

local function yawFor(dx: number, dz: number): number
	return math.deg(math.atan2(-dz, dx))
end

-- Semiextensión de un rectángulo orientado a lo largo del eje unitario (ax, az).
local function extentAlong(spec: PartSpec, ax: number, az: number): number
	local theta = math.rad(spec.yawDegrees)
	local localX = math.abs(ax * math.cos(theta) - az * math.sin(theta))
	local localZ = math.abs(ax * math.sin(theta) + az * math.cos(theta))
	return localX * spec.size.x / 2 + localZ * spec.size.z / 2
end

local function tileSpec(tile: BoardData.Tile, yaw: number): PartSpec
	local kind: PartKind = "Tile"
	local color = Greybox.Colors[tile.kind]
	if tile.id == Config.Board.StartTileId then
		kind = "Start"
		color = Greybox.Colors.Start
	elseif #tile.next > 1 then
		kind = "Fork"
		color = Greybox.Colors.Fork
	end
	return {
		name = string.format("Tile_%02d_%s", tile.id, tile.kind),
		size = { x = Greybox.TileSize.x, y = Greybox.TileSize.y, z = Greybox.TileSize.z },
		position = {
			x = tile.position.x,
			y = tile.position.y - Greybox.TileSize.y / 2,
			z = tile.position.z,
		},
		yawDegrees = yaw,
		color = color,
		kind = kind,
		tileId = tile.id,
		tileKind = tile.kind,
	}
end

local function linkSpec(from: PartSpec, fromId: number, to: PartSpec, toId: number): PartSpec
	local dx = to.position.x - from.position.x
	local dz = to.position.z - from.position.z
	local gap = math.sqrt(dx * dx + dz * dz)
	dx /= gap
	dz /= gap
	-- Se usa la semiextensión de cada casilla en la dirección del enlace: conservadora, así el
	-- conector no entra en ellas aunque llegue en diagonal.
	local startAt = extentAlong(from, dx, dz)
	local endAt = gap - extentAlong(to, dx, dz)
	local middle = (startAt + endAt) / 2
	return {
		name = string.format("Link_%02d_%02d", fromId, toId),
		size = { x = endAt - startAt, y = Greybox.LinkHeight, z = Greybox.LinkWidth },
		position = {
			x = from.position.x + dx * middle,
			y = Greybox.LinkTopY - Greybox.LinkHeight / 2,
			z = from.position.z + dz * middle,
		},
		yawDegrees = yawFor(dx, dz),
		color = Greybox.Colors.Link,
		kind = "Link",
		fromId = fromId,
		toId = toId,
	}
end

-- Una pasada: cada casilla mira a su next[1] y cada enlace next da un conector. Sin búsqueda de
-- giros: que no haya solapes lo garantizan los datos (Board.validate exige MinSeparation entre
-- consecutivas y MinTileClearance entre no enlazadas).
function GreyboxLayout.build(tiles: { BoardData.Tile }): { PartSpec }
	local byId: { [number]: BoardData.Tile } = {}
	for _, tile in tiles do
		byId[tile.id] = tile
	end

	local specs: { PartSpec } = {}
	local tileSpecs: { [number]: PartSpec } = {}
	for _, tile in tiles do
		local target = byId[tile.next[1]]
		local yaw = yawFor(target.position.x - tile.position.x, target.position.z - tile.position.z)
		local spec = tileSpec(tile, yaw)
		tileSpecs[tile.id] = spec
		table.insert(specs, spec)
	end

	for _, tile in tiles do
		for _, nextId in tile.next do
			table.insert(specs, linkSpec(tileSpecs[tile.id], tile.id, tileSpecs[nextId], nextId))
		end
	end

	local diameter = (Config.Board.Radius + Greybox.BaseMargin) * 2
	table.insert(specs, 1, {
		name = "IslandBase",
		size = { x = diameter, y = Greybox.BaseThickness, z = diameter },
		position = { x = 0, y = Greybox.BaseTopY - Greybox.BaseThickness / 2, z = 0 },
		yawDegrees = 0,
		color = Greybox.Colors.Base,
		kind = "Base",
	})
	return specs
end

return GreyboxLayout
