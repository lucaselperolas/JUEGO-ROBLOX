--!strict
-- Único punto de arranque del servidor (ADR-0003). Detecta el modo (ADR-0001) con los datos
-- que fija Roblox y arranca solo los servicios de ese modo: Init de todos y luego Start.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local Lifecycle = require(Shared:WaitForChild("Lifecycle") :: ModuleScript)
local ModeDetector = require(Shared:WaitForChild("ModeDetector") :: ModuleScript)

local Services = script:WaitForChild("Services")

local mode: ModeDetector.Mode = ModeDetector.detect(game.PrivateServerId, game.PrivateServerOwnerId)
-- Solo en Studio (Config.Dev, para probar sin teletransporte); en el juego publicado se ignora.
if RunService:IsStudio() and Config.Dev.ForceMode ~= nil then
	mode = Config.Dev.ForceMode
	print(`[Server] Modo forzado por Config.Dev.ForceMode: {mode}`)
end
print(`[Server] JUEGO-ROBLOX arrancado en modo {mode}`)

local modules = {}
if mode == "Lobby" then
	-- El lobby no crea ninguna partida.
	table.insert(modules, require(Services:WaitForChild("LobbyService") :: ModuleScript))
elseif mode == "Match" then
	table.insert(modules, require(Services:WaitForChild("BoardBuilderService") :: ModuleScript))
	-- Varios jugadores comparten casilla: no chocan entre sí durante la partida.
	table.insert(modules, require(Services:WaitForChild("PlayerCollisionService") :: ModuleScript))
	table.insert(modules, require(Services:WaitForChild("MatchRunnerService") :: ModuleScript))
else
	warn("[Server] Servidor VIP no soportado todavía (ADR-0001): no se arranca ningún servicio.")
end

local ok, err = Lifecycle.run(modules, task.spawn)
if not ok then
	error(`[Server] Arranque inválido: {err}`)
end
