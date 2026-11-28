--!strict
-- Controlador de sesión del cliente. De momento solo confirma el arranque; la UI de lobby y
-- partida llegará con los remotes validados por el servidor (fases posteriores).
local SessionController = {
	Name = "SessionController",
}

function SessionController.Init()
	-- Sin estado todavía.
end

function SessionController.Start()
	print("[Client] JUEGO-ROBLOX arrancado")
end

return SessionController
