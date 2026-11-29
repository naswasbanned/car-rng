--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local Signal = require(Shared.Signal)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("Signal", function()
	it("fires connected listeners with typed arguments and supports Disconnect", function()
		local sig = Signal.new() :: Signal.Signal<string, number>
		local received: { string } = {}

		local conn = sig:Connect(function(tag: string, value: number)
			table.insert(received, string.format("%s:%d", tag, value))
		end)

		sig:Fire("a", 1)
		conn:Disconnect()
		sig:Fire("b", 2)

		expect(#received).toBe(1)
		expect(received[1]).toBe("a:1")
		expect(conn.Connected).toBe(false)
	end)

	it("fires Once listeners exactly one time", function()
		local sig = Signal.new() :: Signal.Signal<number>
		local sum = 0

		sig:Once(function(n: number)
			sum += n
		end)

		sig:Fire(10)
		sig:Fire(20)

		expect(sum).toBe(10)
	end)

	it("supports disconnecting inside a callback and DisconnectAll", function()
		local sig = Signal.new() :: Signal.Signal<number>
		local hits = 0
		local c1: Signal.Connection

		c1 = sig:Connect(function()
			hits += 1
			c1:Disconnect()
		end)
		sig:Connect(function()
			hits += 10
		end)

		sig:Fire(1)
		sig:Fire(2)
		expect(hits).toBe(21)

		sig:DisconnectAll()
		sig:Fire(3)
		expect(hits).toBe(21)
	end)
end)
