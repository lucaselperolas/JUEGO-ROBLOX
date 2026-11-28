--!strict
-- Único punto de arranque del cliente (ADR-0003): Init de todos los controladores y luego Start.
-- El cliente solo presenta e informa de entradas; no toma decisiones de juego.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lifecycle = require(Shared:WaitForChild("Lifecycle") :: ModuleScript)

local Controllers = script:WaitForChild("Controllers")

local modules = {
	require(Controllers:WaitForChild("SessionController") :: ModuleScript),
}

local ok, err = Lifecycle.run(modules, task.spawn)
if not ok then
	error(`[Client] Arranque inválido: {err}`)
end
