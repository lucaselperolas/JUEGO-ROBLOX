--!strict
-- Ejecutar desde la raíz del repo: lune run tests/run
local process = require("@lune/process")

local Runner = require("./Runner")

local runner = Runner.new()

require("./specs/TurnOrderSpec")(runner)
require("./specs/MatchStateMachineSpec")(runner)

local _, failed = Runner.run(runner)
if failed > 0 then
	process.exit(1)
end
