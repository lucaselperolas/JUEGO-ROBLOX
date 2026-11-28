--!strict
-- Único punto de arranque del servidor (ADR-0003). Detecta el modo (ADR-0001) con los datos
-- que fija Roblox y arranca solo los servicios de ese modo: Init de todos y luego Start.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lifecycle = require(Shared:WaitForChild("Lifecycle") :: ModuleScript)
local ModeDetector = require(Shared:WaitForChild("ModeDetector") :: ModuleScript)

local Services = script:WaitForChild("Services")

local mode = ModeDetector.detect(game.PrivateServerId, game.PrivateServerOwnerId)
print(`[Server] JUEGO-ROBLOX arrancado en modo {mode}`)

local modules = {}
if mode == "Lobby" then
	-- El lobby no crea ninguna partida.
	table.insert(modules, require(Services:WaitForChild("LobbyService") :: ModuleScript))
elseif mode == "Match" then
	table.insert(modules, require(Services:WaitForChild("MatchRunnerService") :: ModuleScript))
else
	warn("[Server] Servidor VIP no soportado todavía (ADR-0001): no se arranca ningún servicio.")
end

local ok, err = Lifecycle.run(modules, task.spawn)
if not ok then
	error(`[Server] Arranque inválido: {err}`)
end
