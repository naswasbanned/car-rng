--!strict

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")

-- Deterministic Roblox-compatible Random implementation using Xoshiro128++ (pure 32-bit bit32 ops)
local function createRandomClass()
	local RandomClass = {}
	RandomClass.__index = RandomClass

	local function add32(a: number, b: number): number
		return (a + b) % 4294967296
	end

	-- Exact 32-bit multiplication without float precision loss (16-bit split)
	local function mul32(a: number, b: number): number
		local aLo = bit32.band(a, 0xFFFF)
		local aHi = bit32.rshift(a, 16)
		local bLo = bit32.band(b, 0xFFFF)
		local bHi = bit32.rshift(b, 16)
		local lo = aLo * bLo
		local mid = ((aHi * bLo) + (aLo * bHi)) % 65536
		return (lo + mid * 65536) % 4294967296
	end

	local function splitMix32(state: { Seed: number }): number
		state.Seed = add32(state.Seed, 0x9E3779B9)
		local z = state.Seed
		z = mul32(bit32.bxor(z, bit32.rshift(z, 16)), 0x85EBCA6B)
		z = mul32(bit32.bxor(z, bit32.rshift(z, 13)), 0xC2B2AE35)
		return bit32.bxor(z, bit32.rshift(z, 16))
	end

	type RngState = {
		S0: number,
		S1: number,
		S2: number,
		S3: number,
	}

	local function nextU32(self: RngState): number
		local result = add32(bit32.lrotate(add32(self.S0, self.S3), 7), self.S0)
		local t = bit32.lshift(self.S1, 9)

		self.S2 = bit32.bxor(self.S2, self.S0)
		self.S3 = bit32.bxor(self.S3, self.S1)
		self.S1 = bit32.bxor(self.S1, self.S2)
		self.S0 = bit32.bxor(self.S0, self.S3)

		self.S2 = bit32.bxor(self.S2, t)
		self.S3 = bit32.lrotate(self.S3, 11)

		return result
	end

	function RandomClass.new(seed: number?): Random
		local s = if seed ~= nil then math.floor(seed) else math.floor(os.clock() * 1000000)
		local seeder = { Seed = bit32.band(s, 0xFFFFFFFF) }
		local self = setmetatable({
			S0 = splitMix32(seeder),
			S1 = splitMix32(seeder),
			S2 = splitMix32(seeder),
			S3 = splitMix32(seeder),
		}, RandomClass)
		-- SAFETY: Emulates Roblox Random userdata type for pure unit tests under Lune
		return (self :: any) :: Random
	end

	function RandomClass:NextNumber(minValue: number?, maxValue: number?): number
		local u = nextU32(self) / 4294967296
		if minValue == nil then
			return u
		end
		local minN = minValue :: number
		local maxN = if maxValue ~= nil then maxValue else 1
		return minN + u * (maxN - minN)
	end

	function RandomClass:NextInteger(minValue: number, maxValue: number): number
		local span = maxValue - minValue + 1
		local u = nextU32(self) / 4294967296
		return minValue + math.floor(u * span)
	end

	return RandomClass
end

local RandomShim = createRandomClass()

-- Implement WaitForChild on Lune's Roblox Instance class for Wally/Jest packages
roblox.implementMethod(
	"Instance",
	"WaitForChild",
	function(self: roblox.Instance, name: string, _timeout: number?)
		return self:FindFirstChild(name)
	end
)

local noopSignal = {
	Connect = function(_self: any, _fn: (...any) -> ())
		return {
			Connected = false,
			Disconnect = function() end,
		}
	end,
	Once = function(_self: any, _fn: (...any) -> ())
		return {
			Connected = false,
			Disconnect = function() end,
		}
	end,
}

roblox.implementProperty("RunService", "Heartbeat", function()
	return noopSignal
end)
roblox.implementProperty("RunService", "RenderStepped", function()
	return noopSignal
end)
roblox.implementMethod("RunService", "IsStudio", function()
	return true
end)
roblox.implementMethod("RunService", "IsRunning", function()
	return false
end)

local dataModel = roblox.Instance.new("DataModel")
local replicatedStorage = dataModel:GetService("ReplicatedStorage")

local function stripExtension(name: string): string
	local stripped = string.gsub(name, "%.luau$", "")
	stripped = string.gsub(stripped, "%.lua$", "")
	return stripped
end

local function isScriptFile(name: string): boolean
	return string.sub(name, -5) == ".luau" or string.sub(name, -4) == ".lua"
end

local function setModuleSource(mod: roblox.Instance, code: string)
	-- SAFETY: Assigning Source property on Lune ModuleScript
	local m = mod :: any
	m.Source = code
end

local function mountDirectory(
	dirPath: string,
	name: string,
	parent: roblox.Instance
): roblox.Instance
	-- Respect Rojo default.project.json "$path": "src" in Wally packages
	local projectPath = dirPath .. "/default.project.json"
	if fs.isFile(projectPath) then
		-- SAFETY: serde.decode returns untyped JSON table
		local parsed = serde.decode("json", fs.readFile(projectPath)) :: { [string]: any }
		local tree = parsed.tree
		if type(tree) == "table" and type(tree["$path"]) == "string" then
			local targetDir = dirPath .. "/" .. (tree["$path"] :: string)
			if fs.isDir(targetDir) then
				return mountDirectory(targetDir, name, parent)
			end
		end
	end

	local initLuau = dirPath .. "/init.luau"
	local initLua = dirPath .. "/init.lua"
	local container: roblox.Instance

	if fs.isFile(initLuau) or fs.isFile(initLua) then
		local mod = roblox.Instance.new("ModuleScript")
		mod.Name = name
		local sourceFile = if fs.isFile(initLuau) then initLuau else initLua
		setModuleSource(mod, fs.readFile(sourceFile))
		container = mod
	else
		local folder = roblox.Instance.new("Folder")
		folder.Name = name
		container = folder
	end

	container.Parent = parent

	for _, entry in ipairs(fs.readDir(dirPath)) do
		local fullPath = dirPath .. "/" .. entry
		if fs.isDir(fullPath) then
			mountDirectory(fullPath, entry, container)
		elseif fs.isFile(fullPath) and isScriptFile(entry) then
			if entry ~= "init.luau" and entry ~= "init.lua" then
				local mod = roblox.Instance.new("ModuleScript")
				mod.Name = stripExtension(entry)
				setModuleSource(mod, fs.readFile(fullPath))
				mod.Parent = container
			end
		end
	end

	return container
end

mountDirectory("src/shared", "Shared", replicatedStorage)
mountDirectory("DevPackages", "DevPackages", replicatedStorage)
mountDirectory("tests/specs", "Tests", replicatedStorage)

-- SAFETY: Untyped module cache keyed by GetFullName() string (avoids Lune userdata identity misses)
local moduleCache: { [string]: any } = {}
local hasCached: { [string]: boolean } = {}
local loading: { [string]: boolean } = {}
local jestGlobalsOverride: any = nil

-- SAFETY: Custom require implementation bridges Roblox ModuleScript hierarchy in Lune
local function robloxRequire(target: roblox.Instance): any
	assert(target ~= nil, "Attempted to require nil instance")

	if
		target.Name == "JestGlobals"
		and target.Parent ~= nil
		and target.Parent.Name == "DevPackages"
		and jestGlobalsOverride ~= nil
	then
		return jestGlobalsOverride
	end

	local cacheKey = target:GetFullName()
	if hasCached[cacheKey] then
		return moduleCache[cacheKey]
	end
	if loading[cacheKey] then
		error("Circular require detected: " .. cacheKey)
	end
	loading[cacheKey] = true

	-- SAFETY: Reading Source property on Lune ModuleScript
	local source = (target :: any).Source :: string
	local env: { [string]: any } = {
		script = target,
		game = dataModel,
		require = robloxRequire,
		Instance = roblox.Instance,
		Color3 = roblox.Color3,
		Vector3 = roblox.Vector3,
		CFrame = roblox.CFrame,
		Enum = roblox.Enum,
		Random = RandomShim,
		task = task,
		tick = os.clock,
		time = os.clock,
		os = os,
		table = table,
		math = math,
		string = string,
		bit32 = bit32,
		coroutine = coroutine,
		pcall = pcall,
		xpcall = xpcall,
		error = error,
		assert = assert,
		type = type,
		typeof = roblox.typeof,
		pairs = pairs,
		ipairs = ipairs,
		next = next,
		select = select,
		unpack = table.unpack,
		tonumber = tonumber,
		tostring = tostring,
		print = print,
		warn = warn,
		setmetatable = setmetatable,
		getmetatable = getmetatable,
		rawget = rawget,
		rawset = rawset,
		rawequal = rawequal,
		newproxy = newproxy,
		debug = debug,
		_G = _G,
	}
	setmetatable(env, { __index = _G })

	local chunkName = "@" .. cacheKey
	local fn = luau.load(source, {
		debugName = chunkName,
		environment = env,
	})
	local result = fn()
	loading[cacheKey] = nil
	hasCached[cacheKey] = true
	moduleCache[cacheKey] = result
	return result
end

-- Load real jsdotlua/expect from DevPackages
local devPackages = replicatedStorage:FindFirstChild("DevPackages") :: roblox.Instance
local indexFolder = devPackages:FindFirstChild("_Index") :: roblox.Instance
local expectPkg = indexFolder:FindFirstChild("jsdotlua_expect@3.10.0") :: roblox.Instance
local expectModule = expectPkg:FindFirstChild("expect") :: roblox.Instance
local expectLib = robloxRequire(expectModule)

-- Lightweight describe/it test harness wired to real jsdotlua/expect
type TestCase = {
	Name: string,
	Fn: () -> (),
}
type SuiteNode = {
	Name: string,
	Tests: { TestCase },
	BeforeEach: { () -> () },
	AfterEach: { () -> () },
	Children: { SuiteNode },
}

local rootSuite: SuiteNode = {
	Name = "Root",
	Tests = {},
	BeforeEach = {},
	AfterEach = {},
	Children = {},
}
local currentSuite = rootSuite

local function describeFn(name: string, body: () -> ())
	local child: SuiteNode = {
		Name = name,
		Tests = {},
		BeforeEach = {},
		AfterEach = {},
		Children = {},
	}
	table.insert(currentSuite.Children, child)
	local prev = currentSuite
	currentSuite = child
	body()
	currentSuite = prev
end

local function itFn(name: string, fn: () -> ())
	table.insert(currentSuite.Tests, {
		Name = name,
		Fn = fn,
	})
end

local function beforeEachFn(fn: () -> ())
	table.insert(currentSuite.BeforeEach, fn)
end

local function afterEachFn(fn: () -> ())
	table.insert(currentSuite.AfterEach, fn)
end

jestGlobalsOverride = {
	describe = describeFn,
	it = itFn,
	test = itFn,
	beforeEach = beforeEachFn,
	afterEach = afterEachFn,
	expect = expectLib,
}

local testsFolder = replicatedStorage:FindFirstChild("Tests") :: roblox.Instance
for _, child in ipairs(testsFolder:GetChildren()) do
	if child:IsA("ModuleScript") then
		describeFn(child.Name, function()
			robloxRequire(child)
		end)
	end
end

local totalPassed = 0
local totalFailed = 0
local failures: { string } = {}

local function runSuite(
	suite: SuiteNode,
	prefix: string,
	inheritedBefore: { () -> () },
	inheritedAfter: { () -> () }
)
	local beforeHooks = table.clone(inheritedBefore)
	for _, h in ipairs(suite.BeforeEach) do
		table.insert(beforeHooks, h)
	end

	local afterHooks = table.clone(inheritedAfter)
	for _, h in ipairs(suite.AfterEach) do
		table.insert(afterHooks, h)
	end

	local fullName = if prefix == "" then suite.Name else prefix .. " > " .. suite.Name

	for _, testCase in ipairs(suite.Tests) do
		local ok, err = pcall(function()
			for _, hook in ipairs(beforeHooks) do
				hook()
			end
			testCase.Fn()
			for _, hook in ipairs(afterHooks) do
				hook()
			end
		end)

		if ok then
			totalPassed += 1
			print(string.format("  PASS  %s :: %s", fullName, testCase.Name))
		else
			totalFailed += 1
			local errText = if type(err) == "table" and (err :: any).message ~= nil
				then tostring((err :: any).message)
				else tostring(err)
			local msg =
				string.format("  FAIL  %s :: %s\n        %s", fullName, testCase.Name, errText)
			print(msg)
			table.insert(failures, msg)
		end
	end

	for _, child in ipairs(suite.Children) do
		runSuite(child, if suite == rootSuite then "" else fullName, beforeHooks, afterHooks)
	end
end

local startClock = os.clock()
print("=== Build a Car — Jest-Lua Unit Tests (Lune CLI) ===")
runSuite(rootSuite, "", {}, {})
local elapsed = os.clock() - startClock

print(string.format("\nSummary: %d passed, %d failed (%.3fs)", totalPassed, totalFailed, elapsed))

if totalFailed > 0 then
	process.exit(1)
end
process.exit(0)
