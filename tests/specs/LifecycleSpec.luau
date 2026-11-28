--!strict
local Lifecycle = require("../../src/shared/Lifecycle")
local Runner = require("../Runner")

local function immediate(fn: () -> ())
	fn()
end

return function(runner: Runner.Runner)
	local function test(name: string, fn: () -> ())
		Runner.test(runner, `Lifecycle > {name}`, fn)
	end

	test("llama a todos los Init antes que a cualquier Start, en orden", function()
		local log: { string } = {}
		local modules: { Lifecycle.Module } = {
			{
				Name = "A",
				Init = function()
					table.insert(log, "init A")
				end,
				Start = function()
					table.insert(log, "start A")
				end,
			},
			{
				Name = "B",
				Init = function()
					table.insert(log, "init B")
				end,
				Start = function()
					table.insert(log, "start B")
				end,
			},
		}
		Lifecycle.run(modules, immediate)
		Runner.eq(log, { "init A", "init B", "start A", "start B" })
	end)

	test("Init y Start son opcionales", function()
		local started = 0
		Lifecycle.run({
			{ Name = "SoloNombre" },
			{
				Name = "SoloStart",
				Start = function()
					started += 1
				end,
			},
		}, immediate)
		Runner.eq(started, 1)
	end)

	test("Start se lanza mediante la función de spawn inyectada", function()
		local queued: { () -> () } = {}
		local ran = false
		Lifecycle.run({
			{
				Name = "A",
				Start = function()
					ran = true
				end,
			},
		}, function(fn)
			table.insert(queued, fn)
		end)
		Runner.isFalse(ran)
		Runner.eq(#queued, 1)
		queued[1]()
		Runner.isTrue(ran)
	end)

	test("rechaza nombres de módulo duplicados", function()
		local ok, err = Lifecycle.run({ { Name = "A" }, { Name = "A" } }, immediate)
		Runner.isFalse(ok)
		Runner.eq(err, "duplicate_module")
	end)

	test("sin módulos no hace nada y devuelve ok", function()
		local ok = Lifecycle.run({}, immediate)
		Runner.isTrue(ok)
	end)
end
