--!strict
-- Reparto de varios jugadores en una misma casilla. Lógica pura: sin APIs de Roblox.
--
-- Con 1 jugador, el centro de la casilla. Con n ≥ 2, n puntos a igual ángulo sobre un círculo
-- centrado en la casilla; el hueco 1 queda delante de la casilla (-Z local, el LookVector de
-- Roblox) y los demás siguen en sentido horario visto desde arriba. El índice de cada hueco es
-- estable: el mismo (centro, yaw, n) da siempre las mismas posiciones en el mismo orden.
--
-- Radio del círculo: el que separa a los vecinos Config.TileSlots.PreferredSpacing studs, sin
-- pasar de maxRadius() (círculo inscrito en la casilla menos Config.TileSlots.EdgeMargin, válido
-- con cualquier giro). Las posiciones están en el plano de la cara superior (y = center.y); quien
-- coloque al personaje debe sumar su altura sobre el suelo.
local Config = require("./Config")

export type Vector3Like = { x: number, y: number, z: number }

local TileSlots = {}

function TileSlots.maxRadius(): number
	local size = Config.Greybox.TileSize
	return math.min(size.x, size.z) / 2 - Config.TileSlots.EdgeMargin
end

-- center: centro de la casilla; yawDegrees: giro de la casilla sobre Y, con el mismo sentido que
-- CFrame.Angles(0, math.rad(yawDegrees), 0); count: jugadores en la casilla (1..MaxPlayers).
function TileSlots.positions(
	center: Vector3Like,
	yawDegrees: number,
	count: number
): { Vector3Like }
	if count ~= math.floor(count) or count < 1 or count > Config.Match.MaxPlayers then
		error(`nº de jugadores inválido: {count} (1..{Config.Match.MaxPlayers})`, 2)
	end
	if count == 1 then
		return { { x = center.x, y = center.y, z = center.z } }
	end

	-- Radio con el que la cuerda entre vecinos (2·r·sin(π/n)) mide PreferredSpacing.
	local wanted = Config.TileSlots.PreferredSpacing / (2 * math.sin(math.pi / count))
	local radius = math.min(wanted, TileSlots.maxRadius())
	local yaw = math.rad(yawDegrees)
	local cosYaw, sinYaw = math.cos(yaw), math.sin(yaw)

	local positions: { Vector3Like } = {}
	for index = 1, count do
		local angle = 2 * math.pi * (index - 1) / count
		-- Desplazamiento local: el hueco 1 en -Z; el ángulo crece hacia +X (horario desde arriba).
		local localX = radius * math.sin(angle)
		local localZ = -radius * math.cos(angle)
		-- Giro sobre Y como CFrame.Angles(0, yaw, 0): x' = x·cos + z·sin, z' = -x·sin + z·cos.
		table.insert(positions, {
			x = center.x + localX * cosYaw + localZ * sinYaw,
			y = center.y,
			z = center.z - localX * sinYaw + localZ * cosYaw,
		})
	end
	return positions
end

return TileSlots
