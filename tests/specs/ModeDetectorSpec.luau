--!strict
local ModeDetector = require("../../src/shared/ModeDetector")
local Runner = require("../Runner")

return function(runner: Runner.Runner)
	local function test(name: string, fn: () -> ())
		Runner.test(runner, `ModeDetector > {name}`, fn)
	end

	test("servidor público (PrivateServerId vacío) es Lobby", function()
		Runner.eq(ModeDetector.detect("", 0), "Lobby")
	end)

	test("servidor reservado (id no vacío, dueño 0) es Match", function()
		Runner.eq(ModeDetector.detect("a1b2c3d4-guid", 0), "Match")
	end)

	test("servidor VIP (id no vacío, dueño distinto de 0) no está soportado", function()
		Runner.eq(ModeDetector.detect("a1b2c3d4-guid", 123456), "VipUnsupported")
	end)

	test("un id vacío siempre es Lobby aunque el dueño sea distinto de 0", function()
		Runner.eq(ModeDetector.detect("", 5), "Lobby")
	end)

	test("falla cerrado ante dueños no válidos (NaN, infinito, negativo)", function()
		for _, owner in { 0 / 0, math.huge, -math.huge, -1 } do
			Runner.eq(ModeDetector.detect("guid", owner), "VipUnsupported")
		end
	end)

	test("falla cerrado ante tipos no válidos", function()
		Runner.eq(ModeDetector.detect(nil :: any, 0), "VipUnsupported")
		Runner.eq(ModeDetector.detect("guid", nil :: any), "VipUnsupported")
		Runner.eq(ModeDetector.detect(42 :: any, 0), "VipUnsupported")
	end)
end
