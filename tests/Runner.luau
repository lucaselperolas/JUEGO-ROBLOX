--!strict
-- Mini-runner de tests para Lune: sin dependencias externas.

export type TestCase = { name: string, fn: () -> () }
export type Runner = {
	tests: { TestCase },
	prefix: string,
}

local Runner = {}

function Runner.new(): Runner
	return { tests = {}, prefix = "" }
end

function Runner.describe(runner: Runner, name: string, define: () -> ())
	local previous = runner.prefix
	runner.prefix = if previous == "" then name else `{previous} > {name}`
	define()
	runner.prefix = previous
end

function Runner.test(runner: Runner, name: string, fn: () -> ())
	local fullName = if runner.prefix == "" then name else `{runner.prefix} > {name}`
	table.insert(runner.tests, { name = fullName, fn = fn })
end

local function show(value: any): string
	if type(value) == "table" then
		local keys = {}
		for key in value do
			table.insert(keys, key)
		end
		table.sort(keys, function(a: any, b: any): boolean
			return tostring(a) < tostring(b)
		end)
		local parts = {}
		for _, key in keys do
			table.insert(parts, tostring(key) .. "=" .. show(value[key]))
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	elseif type(value) == "string" then
		return '"' .. value .. '"'
	end
	return tostring(value)
end

local function deepEqual(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

function Runner.eq(actual: any, expected: any, message: string?)
	if not deepEqual(actual, expected) then
		local prefix = if message then `{message}: ` else ""
		error(`{prefix}esperado {show(expected)}, obtenido {show(actual)}`, 2)
	end
end

function Runner.isTrue(value: any, message: string?)
	if value ~= true then
		error(`{message or "se esperaba true"}, obtenido {show(value)}`, 2)
	end
end

function Runner.isFalse(value: any, message: string?)
	if value ~= false then
		error(`{message or "se esperaba false"}, obtenido {show(value)}`, 2)
	end
end

function Runner.isNil(value: any, message: string?)
	if value ~= nil then
		error(`{message or "se esperaba nil"}, obtenido {show(value)}`, 2)
	end
end

-- Devuelve (aprobados, fallidos) e imprime el resumen.
function Runner.run(runner: Runner): (number, number)
	local passed, failed = 0, 0
	for _, case in runner.tests do
		local ok, err = pcall(case.fn)
		if ok then
			passed += 1
			print(`  ok   {case.name}`)
		else
			failed += 1
			print(`  FAIL {case.name}\n       {tostring(err)}`)
		end
	end
	print(`\n{passed} aprobados, {failed} fallidos, {#runner.tests} en total`)
	return passed, failed
end

return Runner
