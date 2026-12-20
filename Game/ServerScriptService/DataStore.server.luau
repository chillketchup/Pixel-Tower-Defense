local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local events = ReplicatedStorage:WaitForChild("Events")
local functions = ReplicatedStorage:WaitForChild("Functions")
local exitEvent = events:WaitForChild("ExitGame")
local database = DataStoreService:GetDataStore("database")

local data = {}
local MAX_SELECTED_TOWERS = 5

local defaultData = {
	["Gems"] = 4000,
	["SelectedTowers"] = {"Turret"},
	["OwnedTowers"] = {"Turret", "Pirate"}
}

local function LoadData(player)
	local attempt = 0
	local success
	local playerData
	
	repeat
		attempt += 1
		success, playerData = pcall(function()
			return database:GetAsync(player.UserId)
		end)
		if not success then
			wait(0.2)
		end
	until success or attempt == 5
	
	if not playerData then
		playerData = defaultData
	end
	
	data[player.UserId] = playerData
end

Players.PlayerAdded:Connect(LoadData)

local function SaveData(player)
	if data[player.UserId] then
		local info = workspace.Info
		local gems = workspace.Info.Wave.Value * workspace.Info.Wave.Value - workspace.Info.Wave.Value
		local EXP = math.round(gems/10)
		
		if info.Message.Value == "You won!" then
			gems += 500
		end
		
		for i, tower in pairs(workspace.Towers:GetChildren()) do
			if tower.Config.Owner.Value == player then
				if not data[player.UserId].TowerEXPs[tower.Config.TowerLine.Value] then
					data[player.UserId].TowerEXPs[tower.Config.TowerLine.Value] = 0
				end
				data[player.UserId].TowerEXPs[tower.Config.TowerLine.Value] += tower.Config.TotalDamage.Value
			end
		end
		
		data[player.UserId].Gems += gems
		data[player.UserId].EXP += EXP
		data[player.UserId].LevelEXP += EXP
		
		local attempt = 0
		
		repeat
			attempt += 1
			local success, msg = pcall(function()
				return database:UpdateAsync(player.UserId, function(currentData)
					return data[player.UserId]
				end)
			end)
		until success or attempt == 5
	end
end

Players.PlayerRemoving:Connect(SaveData)

game:BindToClose(function()
	for index, player in pairs(Players:GetPlayers()) do
		SaveData(player)
	end
end)

functions.GetData.OnServerInvoke = function(player)
	return data[player.UserId]
end

functions.GetDataS.OnInvoke = function(player)
	return data[player.UserId]
end
