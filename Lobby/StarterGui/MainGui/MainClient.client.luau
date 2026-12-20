local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local getDataFunction = ReplicatedStorage:WaitForChild("GetData")

local gui = script.Parent
local cardGui = gui.PlayerCard
local player = Players.LocalPlayer
local userId = player.UserId
local playerLevel = 0
local toNextLevel = 0
local nextLevel = 0

local function GetRequiredEXP(x, getTotal)
	if getTotal then
		local total = 0
		
		for i = 1, x do
			total += math.round(10*(1.25^(i-1)))
		end
		
		return total
	else
		return math.round(10*(1.25^(x-1)))
	end
end

local function SetupPlayerCard()
	local playerData = getDataFunction:InvokeServer()
	
	for i = 1, math.huge do
		local tmp = math.round(GetRequiredEXP(i, true))
		if playerData.LevelEXP < tmp then
			playerLevel = i
			toNextLevel = math.round(GetRequiredEXP(playerLevel, true)-playerData.LevelEXP)
			nextLevel = math.round(GetRequiredEXP(playerLevel))
			break
		end
	end
	
	local playerLevelValue = Instance.new("IntValue")
	playerLevelValue.Parent = player
	playerLevelValue.Value = playerLevel
	
	cardGui.Title.Text = player.Name
	cardGui.Level.Text = "Level "..playerLevel
	cardGui.EXP.Title.Text = (nextLevel - toNextLevel).."/"..nextLevel
	cardGui.EXP.Bar.Size = UDim2.new(0.9*(nextLevel-toNextLevel)/nextLevel, 0, 0.8, 0)
	
	local thumbType = Enum.ThumbnailType.HeadShot
	local thumbSize = Enum.ThumbnailSize.Size420x420
	local content, isReady = Players:GetUserThumbnailAsync(userId, thumbType, thumbSize)
	cardGui.Icon.Image = (isReady and content) or "rbxassetid://1369437447"
end

SetupPlayerCard()
