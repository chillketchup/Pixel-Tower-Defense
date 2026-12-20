local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TeleportService = game:GetService("TeleportService")

local getServersEvent = ReplicatedStorage:WaitForChild("GetServers")
local updateServerEvent = ReplicatedStorage:WaitForChild("UpdateServer")
local updateClientEvent = ReplicatedStorage:WaitForChild("UpdateClient")

local servers = {}
local placeId = 10077348551
local SafeTeleport = require(ServerScriptService:WaitForChild("SafeTeleport"))

local function UpdateServer(host, players, gamemode, map, remove)
	local serverData = {
		["Host"] = host,
		["Players"] = players,
		["Gamemode"] = gamemode,
		["Map"] = map,
	}
	
	for i, oldServerData in pairs(servers) do
		if oldServerData.Host == host then
			table.remove(servers, i)
		end
	end
	
	table.insert(servers, serverData)
	
	for i, serverPlayer in pairs(players) do
		updateClientEvent:FireClient(serverPlayer, serverData)
	end
	
	if remove then
		updateClientEvent:FireClient(remove, serverData, true)
	end
end

local function CloseServer(host, players, gamemode, map)
	local serverData = {
		["Host"] = host,
		["Players"] = players,
		["Gamemode"] = gamemode,
		["Map"] = map,
	}
	
	for i, oldServerData in pairs(servers) do
		if oldServerData.Host == host then
			table.remove(servers, i)
		end
	end

	for i, serverPlayer in pairs(players) do
		updateClientEvent:FireClient(serverPlayer, serverData, true)
	end
end

local function StartServer(host, players, gamemode, map)
	local server = TeleportService:ReserveServer(placeId)
	local options = Instance.new("TeleportOptions")
	options.ReservedServerAccessCode = server
	options:SetTeleportData({
		["Gamemode"] = gamemode
	})
	SafeTeleport(placeId, players, options)
	CloseServer(host, players, gamemode, map)
end

updateServerEvent.OnServerEvent:Connect(function(player, host, players, gamemode, map, remove, close, start)
	if close then
		CloseServer(host, players, gamemode, map)
	elseif start then
		StartServer(host, players, gamemode, map)
	else
		UpdateServer(host, players, gamemode, map, remove)
	end
end)

getServersEvent.OnServerInvoke = function()
	return servers
end