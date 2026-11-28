--!strict
-- Servicio del modo Lobby. En esta fase solo existe como punto de enganche: no crea partidas,
-- no abre remotes y no teletransporta (llegarán en fases posteriores, ver ADR-0002).
local LobbyService = {
	Name = "LobbyService",
}

function LobbyService.Init()
	-- Sin estado todavía.
end

function LobbyService.Start()
	print("[Lobby] Servidor de lobby listo; no se crea ninguna partida.")
end

return LobbyService
