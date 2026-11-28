--!strict
-- Servicio del modo Match: conecta Roblox (jugadores, reloj, Heartbeat) con MatchService, que
-- es lógica pura. Esta fase no recibe la lista de jugadores desde el lobby (no hay teletransporte
-- ni remotes): espera a que lleguen hasta MaxPlayers o a que pase LobbyWaitSeconds con el mínimo,
-- y toma como esperados a los jugadores presentes en ese momento.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local MatchService = require(Shared:WaitForChild("MatchService") :: ModuleScript)

local MatchRunnerService = {
	Name = "MatchRunnerService",
}

local random: Random? = nil
local matchService: any = nil
local connections: { RBXScriptConnection } = {}

local function describe(event: any): string
	return `{event.kind} state={event.state} phase={event.phase} round={event.round} player={event.playerId} value={event.value}`
end

local function disconnectAll()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

local function createMatch(players: { Player })
	if matchService ~= nil then
		return
	end
	local rng = random
	if rng == nil then
		return
	end
	local ids: { number } = {}
	for _, player in players do
		if #ids < Config.Match.MaxPlayers then
			table.insert(ids, player.UserId)
		end
	end
	local service, err = MatchService.new({
		clock = os.clock,
		rng = function(min: number, max: number): number
			return rng:NextInteger(min, max)
		end,
		expectedPlayers = ids,
		minigameSeconds = Config.Match.SimulatedMinigameSeconds,
		roundCount = nil,
		onEvent = function(event)
			print(`[Match] {describe(event)}`)
		end,
	})
	if service == nil then
		warn(`[Match] No se pudo crear la partida: {err}`)
		return
	end
	matchService = service
	for _, id in ids do
		MatchService.playerJoined(service, id)
	end
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player)
			MatchService.playerLeft(service, player.UserId)
		end)
	)
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function()
			MatchService.update(service)
			if MatchService.isFinished(service) then
				disconnectAll()
				print("[Match] Partida cerrada (sin teletransporte de vuelta en esta fase).")
			end
		end)
	)
end

function MatchRunnerService.Init()
	random = Random.new()
end

function MatchRunnerService.Start()
	local function tryCreateFull()
		local players = Players:GetPlayers()
		if #players >= Config.Match.MaxPlayers then
			createMatch(players)
		end
	end
	-- Se guarda con las demás conexiones: disconnectAll la libera al cerrar la partida.
	table.insert(connections, Players.PlayerAdded:Connect(tryCreateFull))
	tryCreateFull()
	task.delay(Config.Match.LobbyWaitSeconds, function()
		local players = Players:GetPlayers()
		if matchService == nil and #players >= Config.Match.MinPlayers then
			createMatch(players)
		elseif matchService == nil then
			warn("[Match] No llegaron jugadores suficientes: no se crea la partida.")
		end
	end)
end

return MatchRunnerService
