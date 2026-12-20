local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local database = DataStoreService:GetDataStore("database")
local towers = require(ReplicatedStorage:WaitForChild("TowerShop"))
local skillTree = require(ReplicatedStorage:WaitForChild("SkillTreeInfo"))
local data = {}
local MAX_SELECTED_TOWERS = 5
local defaultData = {
	["Gems"] = 7000,
	["TowerTokens"] = {},
	["TowerEXP"] = {},
	["EXP"] = 0,
	["LevelEXP"] = 0,
	["SelectedTowers"] = {"Turret"},
	["OwnedTowers"] = {"Turret", "Pirate"},
	["OwnedSkills"] = {},
	["VIP"] = false,
}

local function GetKeyFromValue(t, value)
	for i,v in pairs(t) do
		if v == value then return i end
	end
	return nil
end

local function LoadData(player)
	local attempt = 0
	local success = nil
	local playerData = nil
	
	print(player.UserId)
	
	repeat
		attempt += 1
		success, playerData = pcall(function()
			return database:GetAsync(player.UserId)
		end)
		if not success then
			wait(0.2)
		end
	until success or attempt == 5
	
	if success then
		if not playerData then
			playerData = defaultData
		end
	else
		player:Kick("Unable to load data, please try again later")
	end
	
	data[player.UserId] = playerData
	
	if not playerData["TowerEXPs"] then AddData(player, "TowerEXPs", {}) end
	if not playerData["TowerTokens"] then AddData(player, "TowerTokens", {}) end
	if not playerData["EXP"] then AddData(player, "EXP", 0) end
	if not playerData["LevelEXP"] then AddData(player, "LevelEXP", 0) end
	if not playerData["VIP"] then AddData(player, "VIP", false) end
	
	--data[player.UserId].OwnedSkills = {}
	--data[player.UserId].EXP += 5000
	--data[player.UserId].LevelEXP += 5000
	--data[player.UserId].TowerTokens.Wastelander += 10
	
	for i, towerEXP in pairs(data[player.UserId].TowerEXPs) do
		local towerName = GetKeyFromValue(data[player.UserId].TowerEXPs, towerEXP)
		if skillTree[towerName] then
			while towerEXP > skillTree[towerName].EXPPerToken do
				towerEXP -= skillTree[towerName].EXPPerToken
				data[player.UserId].TowerTokens[towerName] += 1
			end
		end
	end
end

Players.PlayerAdded:Connect(LoadData)

local function SaveData(player)
	if data[player.UserId] then
		local attempt = 0
		repeat
			attempt += 1
			local success, msg = pcall(function()
				return database:UpdateAsync(player.UserId, function(currentData)
					return data[player.UserId]
				end)
			end)
			if not success then
				task.wait(1)
			end
		until success or attempt == 5
	end
end

Players.PlayerRemoving:Connect(function(player)
	SaveData(player)
	data[player.UserId] = nil
end)

game:BindToClose(function()
	for index, player in pairs(Players:GetPlayers()) do
		SaveData(player)
	end
end)

local function getItemStatus(player, itemName)
	local playerData = data[player.UserId]
	if table.find(playerData.SelectedTowers, itemName) then
		return "Equipped"
	elseif table.find(playerData.OwnedTowers, itemName) then
		return "Owned"
	else
		return "For Sale"
	end
end
ReplicatedStorage.InteractItem.OnServerInvoke = function(player, itemName)
	local shopItem = towers[itemName]
	local playerData = data[player.UserId]
	if shopItem and playerData then
		local status = getItemStatus(player, itemName)
		if status == "For Sale" and shopItem.Price <= playerData.Gems then
			playerData.Gems -= shopItem.Price
			table.insert(playerData.OwnedTowers, shopItem.Name)
		elseif status == "Owned" then
			if #playerData.SelectedTowers < MAX_SELECTED_TOWERS then
				table.insert(playerData.SelectedTowers, shopItem.Name)
			end
		elseif status == "Equipped" then
			if #playerData.SelectedTowers > 1 then
				local towerToRemove = table.find(playerData.SelectedTowers, itemName)
				table.remove(playerData.SelectedTowers, towerToRemove)
			end
		end
		return playerData
	else
		warn("Tower/playerData does not exist")
	end
	return false
end
ReplicatedStorage.InteractSkill.OnServerEvent:Connect(function(player, skill, towerName, reset)
	local playerData = data[player.UserId]
	
	if reset then
		local toRemove = table.find(playerData.OwnedSkills, skill.Name)
		table.remove(playerData.OwnedSkills, toRemove)	
		playerData.TowerTokens[towerName] += skill.TokenCost
		playerData.EXP += skill.EXPCost
	elseif skill.TokenCost <= playerData.TowerTokens[towerName] and skill.EXPCost <= playerData.EXP then
		table.insert(playerData.OwnedSkills, skill.Name)
		playerData.TowerTokens[towerName] -= skill.TokenCost
		playerData.EXP -= skill.EXPCost
	end
	
	data[player.UserId] = playerData
end)

function AddData(player, name, value, special, remove)
	local playerData = data[player.UserId]
	
	if remove then
		if special then
			local toRemove = table.find(playerData[special], value)
			table.remove(playerData[special], toRemove)
		end
	else
		if special then
			playerData[special][name] = value
		else
			playerData[name] = value
		end
	end
	
	data[player.UserId] = playerData

	return playerData
end

ReplicatedStorage.AddData.OnServerInvoke = AddData

ReplicatedStorage.GetData.OnServerInvoke = function(player)
	return data[player.UserId]
end
