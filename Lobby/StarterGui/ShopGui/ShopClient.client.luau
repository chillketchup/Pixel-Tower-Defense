local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local towers = require(ReplicatedStorage:WaitForChild("TowerShop"))

local getDataFunction = ReplicatedStorage:WaitForChild("GetData")
local interactItemFunction = ReplicatedStorage:WaitForChild("InteractItem")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local gui = script.Parent
local container = gui.Container
local itemsFrame = container.ItemsFrame
local playerData = {}

local function getItemStatus(itemName)
	if table.find(playerData.SelectedTowers, itemName) then
		return "Equipped"
	elseif table.find(playerData.OwnedTowers, itemName) then
		return "Owned"
	else
		return "For Sale"
	end
end

local function interactItem(itemName)
	local data = interactItemFunction:InvokeServer(itemName)
	
	if data then
		playerData = data
		updateItems(false)
		updateStats(nil, itemName)
	end
end

function setupExpand()
	local statScreen = gui.Stats
	
	statScreen.Exit.Activated:Connect(function()
		statScreen.Visible = false
		container.Visible = true
		camera.CameraType = Enum.CameraType.Follow
	end)
	
	statScreen.Path1.Expand.Exit.Activated:Connect(function()
		statScreen.Path1.Expand.Visible = false
		for i, frame in pairs(statScreen.Path1.Levels:GetChildren()) do
			frame.Visible = true
		end
	end)
	
	statScreen.Path2.Expand.Exit.Activated:Connect(function()
		statScreen.Path2.Expand.Visible = false
		for i, frame in pairs(statScreen.Path2.Levels:GetChildren()) do
			frame.Visible = true
		end
	end)
	
	for i = 1, 2 do
		for _, frame in pairs(statScreen["Path"..i].Levels:GetChildren()) do
			frame.Prompt.Activated:Connect(function()
				local expand = statScreen["Path"..i].Expand
				local stats = expand.Stats
				local model = frame.CurrentModel.Value
				local config = model.Config
				local folder = workspace.Towers:FindFirstChild(statScreen.Title.Text)
				local towerCamera = folder.Cameras:FindFirstChild(model.Name.."Camera")

				expand.Visible = true

				for i, frame in pairs(statScreen["Path"..i].Levels:GetChildren()) do
					frame.Visible = false
				end

				local cameraInfo = TweenInfo.new(1)
				local cameraGoal = {CFrame = towerCamera.CFrame}
				local cameraTween = TweenService:Create(camera, cameraInfo, cameraGoal)
				cameraTween:Play()

				expand.Title.Text = frame.Title.Text
				expand.Icon.Image = config.Image.Texture

				if config.Level.Value == 0 then
					statScreen.Description.Text = towers[statScreen.Title.Text]["Description"]
				else
					statScreen.Description.Text = towers[statScreen.Title.Text]["Path"..i.."Level"..config.Level.Value.."Description"]
				end

				for i, object in pairs(stats:GetChildren()) do
					if object:IsA("TextLabel") and object.Name ~= "Template" then
						object:Destroy()
					end
				end

				for i, stat in ipairs(config:GetChildren()) do
					if stat:FindFirstChild("Show") and stat.Show.Value == true then
						local newStat = stats.Template:Clone()

						if stat.Name == "Hidden" or stat.Name == "Fly" then
							if stat.Value == true then
								newStat.Text = stat.Name.." Detection: Yes"
							else
								newStat.Text = stat.Name.." Detection: No"
							end
						elseif stat:IsA("BoolValue") then
							if stat.Value == true then
								newStat.Text = stat.Name..": Yes"
							else
								newStat.Text = stat.Name..": No"
							end
						else
							newStat.Text = stat.Name..": "..stat.Value
						end

						newStat.Name = stat.Name
						newStat.Parent = stats
						newStat.Visible = true
					end
				end
			end)
		end
	end
end

function updateStats(tower, towerName)
	local statScreen = gui.Stats
	
	statScreen.Visible = true
	container.Visible = false
	
	if tower then
		local folder = workspace.Towers:FindFirstChild(towerName)
		local baseTowerCamera = folder.Cameras:FindFirstChild(towerName.."Camera")
		
		camera.CameraType = Enum.CameraType.Scriptable
		
		local cameraInfo = TweenInfo.new(0.5)
		local cameraGoal = {CFrame = baseTowerCamera.CFrame}
		local cameraTween = TweenService:Create(camera, cameraInfo, cameraGoal)
		cameraTween:Play()
		
		statScreen.Title.Text = tower.Name
		statScreen.Description.Text = tower.Description
		
		local baseLevelFrame = statScreen.Path1.Levels:FindFirstChild("Level0")
		baseLevelFrame.Title.Text = "Base Level: "..towerName
		baseLevelFrame.Icon.Image = folder:FindFirstChild(towerName).Config.Image.Texture
		baseLevelFrame.CurrentModel.Value = folder:FindFirstChild(towerName)
		
		if folder:FindFirstChild("Upgrades") then
			for i, model in pairs(folder.Upgrades:GetChildren()) do
				local config = model.Config

				if config.Level.Value < 5 then
					local path1UI = statScreen["Path1"]
					local path1Levels = path1UI.Levels
					local levelFrame = path1Levels:FindFirstChild("Level"..config.Level.Value)

					levelFrame.Title.Text = "Level "..config.Level.Value..": "..model.Name

					levelFrame.Icon.Image = config.Image.Texture
					levelFrame.CurrentModel.Value = model
				else
					local path2UI = statScreen["Path2"]
					local path2Levels = path2UI.Levels
					local levelFrame = path2Levels:FindFirstChild("Level"..config.Level.Value - 5)

					levelFrame.Title.Text = "Level "..config.Level.Value..": "..model.Name

					if config.Level.Value == 9 then
						levelFrame.Title.Text = "Max Level: "..model.Name
					end

					levelFrame.Icon.Image = config.Image.Texture
					levelFrame.CurrentModel.Value = model
				end
			end
		else
			for i = 1, 2 do
				if folder:FindFirstChild("Path"..i) then
					for _, model in pairs(folder["Path"..i]:GetChildren()) do
						local pathUI = statScreen["Path"..i]
						local pathLevels = pathUI.Levels
						local config = model.Config
						local levelFrame = pathLevels:FindFirstChild("Level"..config.Level.Value)

						levelFrame.Title.Text = "Level "..config.Level.Value..": "..model.Name

						if config.Level.Value == 4 then
							levelFrame.Title.Text = "Max Level: "..model.Name
						end

						levelFrame.Icon.Image = config.Image.Texture
						levelFrame.CurrentModel.Value = model
					end
				else
					for i, frame in pairs(statScreen["Path"..i].Levels:GetChildren()) do
						frame.Visible = false
					end
				end
			end
		end
	end
	local status = getItemStatus(towerName)
	
	if status == "Owned" then
		status = "Click to Equip"
	elseif status == "Equipped" then
		status = "✅ Equipped"
	elseif status == "For Sale" then
		status = "💎 "..tower.Price
	end
	
	statScreen.Status.Text = status
end

function updateItems(setupFunctions)
	container.Gems.Text = "💎"..playerData.Gems
	
	for i, tower in pairs(towers) do
		local statScreen = gui.Stats
		local oldButton = itemsFrame:FindFirstChild(tower.Name)
		
		if oldButton then oldButton:Destroy() end
		
		local newButton = itemsFrame.TemplateButton:Clone()
		newButton.Name = tower.Name
		newButton.TowerName.Text = tower.Name
		newButton.Image = tower.ImageAsset
		newButton.Visible = true
		newButton.LayoutOrder = tower.Price
		newButton.Parent = itemsFrame
		
		if itemsFrame.CurrentType.Value ~= tower.Type then
			newButton.Visible = false
		end
		
		local status = getItemStatus(tower.Name)
		
		if status == "For Sale" then
			newButton.Status.Text = "💎 "..tower.Price
		elseif status == "Equipped" then
			newButton.Status.Text = "✅ Equipped"
			newButton.Status.TextColor3 = Color3.new(0,0,0)
			newButton.BackgroundColor3 = Color3.new(0,0,0)
		else
			newButton.Status.Text = "Click to Equip"
		end
		
		newButton.Activated:Connect(function()
			updateStats(tower, tower.Name)
			statScreen.Status.Activated:Connect(function()
				if statScreen.Title.Text == tower.Name then
					interactItem(tower.Name)
				end
			end)
		end)
	end
end

local function toggleShop()
	container.Visible = not container.Visible
	
	if container.Visible then
		playerData = getDataFunction:InvokeServer()
		updateItems(false)
	end
end

local function setUpShop()
	local prompt = Instance.new("ProximityPrompt")
	prompt.RequiresLineOfSight = false
	prompt.ActionText = "Shop"
	prompt.Parent = workspace:WaitForChild("Dealer").PrimaryPart
	
	playerData = getDataFunction:InvokeServer()
	
	setupExpand()
	
	prompt.Triggered:Connect(toggleShop)
	container.Exit.Activated:Connect(toggleShop)
	
	for i, types in pairs(container.Types:GetChildren()) do
		types.Activated:Connect(function()
			itemsFrame.CurrentType.Value = types.Name
			updateItems()
		end)
	end
end

setUpShop()
