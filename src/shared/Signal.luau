--!strict

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal<T...> = {
	Connect: (self: Signal<T...>, callback: (T...) -> ()) -> Connection,
	Once: (self: Signal<T...>, callback: (T...) -> ()) -> Connection,
	Fire: (self: Signal<T...>, T...) -> (),
	Wait: (self: Signal<T...>) -> T...,
	DisconnectAll: (self: Signal<T...>) -> (),
}

type Listener<T...> = {
	Callback: (T...) -> (),
	Connection: Connection,
}

local SignalModule = {}

function SignalModule.new<T...>(): Signal<T...>
	local listeners: { Listener<T...> } = {}
	local waitingThreads: { thread } = {}

	local signal = {} :: Signal<T...>

	function signal:Connect(callback: (T...) -> ()): Connection
		local connection: Connection
		local listener: Listener<T...>

		connection = {
			Connected = true,
			Disconnect = function(connSelf: Connection)
				if not connSelf.Connected then
					return
				end
				connSelf.Connected = false
				local idx = table.find(listeners, listener)
				if idx ~= nil then
					table.remove(listeners, idx)
				end
			end,
		}

		listener = {
			Callback = callback,
			Connection = connection,
		}

		table.insert(listeners, listener)
		return connection
	end

	function signal:Once(callback: (T...) -> ()): Connection
		local connection: Connection
		connection = self:Connect(function(...: T...)
			connection:Disconnect()
			callback(...)
		end)
		return connection
	end

	function signal:Fire(...: T...)
		local snapshot = table.clone(listeners)
		for _, listener in ipairs(snapshot) do
			if listener.Connection.Connected then
				listener.Callback(...)
			end
		end

		if #waitingThreads > 0 then
			local threads = table.clone(waitingThreads)
			table.clear(waitingThreads)
			for _, thread in ipairs(threads) do
				task.spawn(thread, ...)
			end
		end
	end

	function signal:Wait(): T...
		local currentThread = coroutine.running()
		table.insert(waitingThreads, currentThread)
		return coroutine.yield()
	end

	function signal:DisconnectAll()
		for _, listener in ipairs(listeners) do
			listener.Connection.Connected = false
		end
		table.clear(listeners)
		table.clear(waitingThreads)
	end

	return signal
end

return table.freeze(SignalModule)
