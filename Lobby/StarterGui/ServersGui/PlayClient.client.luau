local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local getServersFunction = ReplicatedStorage:WaitForChild("GetServers")
local updateServerEvent = ReplicatedStorage:WaitForChild("UpdateServer")
local updateClientEvent = ReplicatedStorage:WaitForChild("UpdateClient")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local gui = script.Parent
local main = gui.Main
local server = gui.Server

local function JoinServer(serverData)
	local playersTable = serverData.Players
	local players = server.Players
	local gamemode = serverData.Gamemode
	local map = serverData.Map
	local host = serverData.Host
	
	main.Visible = false
	server.Visible = true
	
	table.insert(playersTable, player)
	updateServerEvent:FireServer(host, playersTable, gamemode, map)
	
	for i, child in pairs(players:GetChildren()) do
		if child:IsA("Frame") and child.Name ~= "Template" then
			child:Destroy()
		end
	end
	
	for i, serverPlayer in pairs(playersTable) do
		local temp = players.Template:Clone()
		
		local PLACEHOLDER = "rbxassetid://0"
		local thumbType = Enum.ThumbnailType.HeadShot
		local thumbSize = Enum.ThumbnailSize.Size420x420
		local content, isReady = Players:GetUserThumbnailAsync(serverPlayer.UserId, thumbType, thumbSize)
		temp.Parent = players
		temp.Name = serverPlayer.Name
		temp.Icon.Image = (isReady and content) or PLACEHOLDER
		temp.Kick.Visible = false
		temp.Title.Text = serverPlayer.Name
		temp.Visible = true
	end
	
	server.Title.Text = gamemode
	server.Host.Value = host
	server.Start.Visible = false
end

local function SetupServer()
	local players = server.Players
	local hostTemp = players.Template:Clone()

	local PLACEHOLDER = "rbxassetid://0"
	local thumbType = Enum.ThumbnailType.HeadShot
	local thumbSize = Enum.ThumbnailSize.Size420x420
	local content, isReady = Players:GetUserThumbnailAsync(player.UserId, thumbType, thumbSize)
	hostTemp.Parent = players
	hostTemp.Name = player.Name
	hostTemp.Kick.Visible = false
	hostTemp.Icon.Image = (isReady and content) or PLACEHOLDER
	hostTemp.Visible = true
	
	server.Host.Value = player
	server.Start.Visible = true
	
	updateServerEvent:FireServer(player, {player},"Survival", "Island")
end

local function TogglePlay()
	local servers = main.Servers
	local serversData = getServersFunction:InvokeServer()

	main.Visible = true

	for i, child in pairs(servers:GetChildren()) do
		if child:IsA("Frame") and child.Name ~= "Template" then
			child:Destroy()
		end
	end

	for i, serverData in ipairs(serversData) do
		local temp = servers.Template:Clone()
		local host = serverData.Host

		local PLACEHOLDER = "rbxassetid://0"
		local thumbType = Enum.ThumbnailType.HeadShot
		local thumbSize = Enum.ThumbnailSize.Size420x420
		local content, isReady = Players:GetUserThumbnailAsync(host.UserId, thumbType, thumbSize)
		temp.Parent = servers
		temp.Name = host.Name
		temp.Icon.Image = (isReady and content) or PLACEHOLDER
		temp.Title.Text = serverData.Gamemode
		temp.Players.Text = #serverData.Players.." / 4"
		temp.Visible = true
		temp.Join.Activated:Connect(function()
			if #serverData.Players < 4 then
				JoinServer(serverData)
			end
		end)
	end
end

local function UpdateClient(serverData, remove)
	local playersTable = serverData.Players
	local players = server.Players
	local gamemode = serverData.Gamemode
	local map = serverData.Map
	local host = serverData.Host
	
	if remove then
		server.Visible = false
		TogglePlay()
		return
	end
	
	for i, child in pairs(players:GetChildren()) do
		if child:IsA("Frame") and child.Name ~= "Template" then
			child:Destroy()
		end
	end

	for i, serverPlayer in pairs(playersTable) do
		local temp = players.Template:Clone()

		local PLACEHOLDER = "rbxassetid://0"
		local thumbType = Enum.ThumbnailType.HeadShot
		local thumbSize = Enum.ThumbnailSize.Size420x420
		local content, isReady = Players:GetUserThumbnailAsync(serverPlayer.UserId, thumbType, thumbSize)
		temp.Parent = players
		temp.Name = serverPlayer.Name
		temp.Icon.Image = (isReady and content) or PLACEHOLDER
		temp.Kick.Visible = false
		temp.Title.Text = serverPlayer.Name
		temp.Visible = true
		
		if player == host and serverPlayer ~= host then
			temp.Kick.Visible = true
		end
		
		temp.Kick.Activated:Connect(function()
			local serverPlayerIndex = table.find(playersTable, serverPlayer)
			table.remove(playersTable, serverPlayerIndex)
			updateServerEvent:FireServer(host, playersTable, gamemode, map, serverPlayer)
		end)
	end

	server.Title.Text = gamemode
	server.Host.Value = host
end

updateClientEvent.OnClientEvent:Connect(UpdateClient)

server.Start.Activated:Connect(function()
	local servers = main.Servers
	local serversData = getServersFunction:InvokeServer()
	local serverData = nil
	
	for i, possibleServer in pairs(serversData) do
		if server.Host.Value == possibleServer.Host then
			serverData = possibleServer
		end
	end
	
	local playersTable = serverData.Players
	local gamemode = serverData.Gamemode
	local map = serverData.Map
	local host = serverData.Host
	
	if serverData.Host == player then
		updateServerEvent:FireServer(host, playersTable, gamemode, map, false, false, true)
	end
end)

server.Exit.Activated:Connect(function()
	local servers = main.Servers
	local serversData = getServersFunction:InvokeServer()
	local serverData = nil
	
	for i, possibleServer in pairs(serversData) do
		if server.Host.Value == possibleServer.Host then
			serverData = possibleServer
		end
	end
	
	local host = serverData.Host
	local playersTable = serverData.Players
	local gamemode = serverData.Gamemode
	local map = serverData.Map
	
	if host == player then
		updateServerEvent:FireServer(host, playersTable, gamemode, map, false, true)
	else
		local serverPlayerIndex = table.find(playersTable, player)
		table.remove(playersTable, serverPlayerIndex)
		updateServerEvent:FireServer(host, playersTable, gamemode, map, player)
	end
	
	server.Visible = false
	TogglePlay()
end)

main.Create.Activated:Connect(function()
	main.Visible = false
	server.Visible = true
	SetupServer()
end)

main.Exit.Activated:Connect(function()
	main.Visible = false
end)

local function SetUpServerPrompt()
	local prompt = Instance.new("ProximityPrompt")
	prompt.RequiresLineOfSight = false
	prompt.ActionText = "Servers"
	prompt.Parent = workspace:WaitForChild("Mr. E").PrimaryPart
	prompt.Triggered:Connect(TogglePlay)
end

SetUpServerPrompt()
