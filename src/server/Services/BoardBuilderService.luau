--!strict
-- Construye en el servidor el greybox del tablero (modo Match) a partir de GreyboxLayout.
-- Crea workspace.Board con una casilla por tile, conectores, el disco base de la isla y un
-- SpawnLocation sobre la casilla de salida. Todo anclado; las casillas llevan el tag
-- "BoardTile" y los atributos TileId y Kind (para los controladores y servicios posteriores).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Board = require(Shared:WaitForChild("Board") :: ModuleScript)
local BoardData = require(Shared:WaitForChild("BoardData") :: ModuleScript)
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local GreyboxLayout = require(Shared:WaitForChild("GreyboxLayout") :: ModuleScript)

local BOARD_MODEL_NAME = "Board"
local TILE_TAG = "BoardTile"
local SPAWN_NAME = "BoardSpawn"
-- Rotación que tumba el cilindro de Roblox (eje X) para que su eje quede vertical.
local CYLINDER_UPRIGHT_DEGREES = 90

local BoardBuilderService = {
	Name = "BoardBuilderService",
}

local function toVector3(value: GreyboxLayout.Vec3): Vector3
	return Vector3.new(value.x, value.y, value.z)
end

local function createPart(spec: GreyboxLayout.PartSpec): Part
	local part = Instance.new("Part")
	part.Name = spec.name
	part.Anchored = true
	part.CanCollide = true
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.fromRGB(spec.color.r, spec.color.g, spec.color.b)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	local position = toVector3(spec.position)
	if spec.kind == "Base" then
		-- spec.size es (diámetro, grosor, diámetro); el cilindro de Roblox usa X como eje.
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(spec.size.y, spec.size.x, spec.size.z)
		part.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(CYLINDER_UPRIGHT_DEGREES))
	else
		part.Size = toVector3(spec.size)
		part.CFrame = CFrame.new(position) * CFrame.Angles(0, math.rad(spec.yawDegrees), 0)
	end
	if spec.tileId ~= nil and spec.kind ~= "Link" then
		part:SetAttribute("TileId", spec.tileId)
		part:SetAttribute("Kind", spec.tileKind)
		CollectionService:AddTag(part, TILE_TAG)
	end
	return part
end

local function createSpawn(startSpec: GreyboxLayout.PartSpec): SpawnLocation
	local size = Config.Greybox.SpawnSize
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = SPAWN_NAME
	spawn.Anchored = true
	spawn.CanCollide = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Color = Color3.fromRGB(startSpec.color.r, startSpec.color.g, startSpec.color.b)
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.BottomSurface = Enum.SurfaceType.Smooth
	spawn.Size = Vector3.new(size.x, size.y, size.z)
	-- Apoyado sobre la cara superior de la casilla de salida (y = 0).
	local topY = startSpec.position.y + startSpec.size.y / 2
	spawn.CFrame = CFrame.new(startSpec.position.x, topY + size.y / 2, startSpec.position.z)
		* CFrame.Angles(0, math.rad(startSpec.yawDegrees), 0)
	return spawn
end

local function buildBoard()
	local existing = workspace:FindFirstChild(BOARD_MODEL_NAME)
	if existing ~= nil then
		existing:Destroy()
	end

	local model = Instance.new("Model")
	model.Name = BOARD_MODEL_NAME
	-- El tablero es pequeño y los clientes lo necesitan entero: no se hace streaming de sus partes.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local specs = GreyboxLayout.build(BoardData)
	local startSpec: GreyboxLayout.PartSpec? = nil
	for _, spec in specs do
		createPart(spec).Parent = model
		if spec.tileId == Config.Board.StartTileId and spec.kind ~= "Link" then
			startSpec = spec
		end
	end
	if startSpec ~= nil then
		createSpawn(startSpec).Parent = model
	else
		warn("[Board] No se encontró la casilla de salida: no se crea el SpawnLocation.")
	end

	-- Parent al final: el modelo completo entra de una vez en el workspace.
	model.Parent = workspace
	print(`[Board] Greybox creado: {#specs} partes`)
end

function BoardBuilderService.Init()
	-- Sin estado: toda la construcción ocurre en Start.
end

function BoardBuilderService.Start()
	-- No se construye con datos inválidos: el greybox y los servicios posteriores los dan por buenos.
	local result = Board.validate(BoardData)
	if not result.ok then
		warn(`[Board] BoardData inválido ({tostring(result.error)}): no se construye el tablero.`)
		return
	end
	buildBoard()
end

return BoardBuilderService
