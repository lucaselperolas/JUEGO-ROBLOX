--!strict
-- Detección pura del modo del servidor (ADR-0001). Sin APIs de Roblox: recibe
-- game.PrivateServerId y game.PrivateServerOwnerId, que fija Roblox y el cliente no controla.
--   Público (lobby):    PrivateServerId == ""
--   Reservado (partida): PrivateServerId ~= "" y PrivateServerOwnerId == 0
--   VIP (de pago):       PrivateServerId ~= "" y PrivateServerOwnerId ~= 0
-- Ante entradas inesperadas falla cerrado: nunca arranca una partida por error.
export type Mode = "Lobby" | "Match" | "VipUnsupported"

local NO_OWNER_ID = 0

local ModeDetector = {}

function ModeDetector.detect(privateServerId: string, privateServerOwnerId: number): Mode
	if type(privateServerId) ~= "string" or type(privateServerOwnerId) ~= "number" then
		return "VipUnsupported"
	end
	if privateServerId == "" then
		return "Lobby"
	end
	if privateServerOwnerId == NO_OWNER_ID then
		return "Match"
	end
	return "VipUnsupported"
end

return ModeDetector
