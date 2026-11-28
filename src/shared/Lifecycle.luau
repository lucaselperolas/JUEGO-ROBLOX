--!strict
-- Ciclo de vida de servicios (servidor) y controladores (cliente), ADR-0003:
-- primero Init en todos los módulos, en orden, y después Start de cada uno.
-- Lógica pura: la función que lanza cada Start (task.spawn en Roblox) se inyecta.
export type Module = {
	Name: string,
	Init: (() -> ())?,
	Start: (() -> ())?,
}

export type ErrorCode = "duplicate_module"

local Lifecycle = {}

function Lifecycle.run(modules: { Module }, spawn: (() -> ()) -> ()): (boolean, ErrorCode?)
	local seen: { [string]: boolean } = {}
	for _, module in modules do
		if seen[module.Name] then
			return false, "duplicate_module"
		end
		seen[module.Name] = true
	end
	for _, module in modules do
		local init = module.Init
		if init then
			init()
		end
	end
	for _, module in modules do
		local start = module.Start
		if start then
			spawn(start)
		end
	end
	return true, nil
end

return Lifecycle
