--!strict
-- Modo Match: los jugadores no colisionan entre sí (varios no caben en una casilla de 6×6 sin
-- chocar), pero sí con el tablero y el resto del mundo.
-- Estado real: esto es lo ÚNICO implementado hoy. El reparto en círculo de TileSlots está
-- calculado y probado, pero ningún código lo aplica todavía (hará falta el movimiento por
-- casillas). Nada de esto está probado con varios clientes en Studio.
--
-- Init registra el grupo Config.PlayerCollision.GroupName en workspace (las APIs de grupos de
-- colisión de PhysicsService están obsoletas; las actuales son de WorldRoot) y lo hace no
-- colisionable consigo mismo. Con el resto de grupos conserva lo que tenga (por defecto, sí colisiona).
-- Start asigna ese grupo a toda BasePart de cada personaje: las que ya tiene, las que se añadan
-- después (accesorios, herramientas) y las de cada respawn. Las conexiones se limpian al salir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)

local GROUP_NAME = Config.PlayerCollision.GroupName

type PlayerConnections = {
	characterAdded: RBXScriptConnection,
	-- DescendantAdded del personaje actual; se sustituye en cada respawn.
	descendantAdded: RBXScriptConnection?,
}

local PlayerCollisionService = {
	Name = "PlayerCollisionService",
}

local connectionsByPlayer: { [Player]: PlayerConnections } = {}

local function assignPart(instance: Instance)
	if instance:IsA("BasePart") then
		instance.CollisionGroup = GROUP_NAME
	end
end

local function onCharacterAdded(player: Player, character: Model)
	local connections = connectionsByPlayer[player]
	if connections == nil then
		return
	end
	local previous = connections.descendantAdded
	if previous ~= nil then
		previous:Disconnect()
	end
	-- Conectar antes de recorrer: una parte que llegue entre medias se asigna igualmente
	-- (asignar dos veces el mismo grupo no tiene efecto).
	connections.descendantAdded = character.DescendantAdded:Connect(assignPart)
	for _, descendant in character:GetDescendants() do
		assignPart(descendant)
	end
end

local function onPlayerAdded(player: Player)
	if connectionsByPlayer[player] ~= nil then
		return
	end
	connectionsByPlayer[player] = {
		characterAdded = player.CharacterAdded:Connect(function(character: Model)
			onCharacterAdded(player, character)
		end),
		descendantAdded = nil,
	}
	local character = player.Character
	if character ~= nil then
		onCharacterAdded(player, character)
	end
end

local function onPlayerRemoving(player: Player)
	local connections = connectionsByPlayer[player]
	if connections == nil then
		return
	end
	connections.characterAdded:Disconnect()
	local descendantAdded = connections.descendantAdded
	if descendantAdded ~= nil then
		descendantAdded:Disconnect()
	end
	connectionsByPlayer[player] = nil
end

function PlayerCollisionService.Init()
	if not workspace:IsCollisionGroupRegistered(GROUP_NAME) then
		workspace:RegisterCollisionGroup(GROUP_NAME)
	end
	workspace:CollisionGroupSetCollidable(GROUP_NAME, GROUP_NAME, false)
end

function PlayerCollisionService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	-- Jugadores que entraron antes de conectar (p. ej. en Studio).
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	print(`[PlayerCollision] Jugadores sin colisión entre sí (grupo "{GROUP_NAME}")`)
end

return PlayerCollisionService
