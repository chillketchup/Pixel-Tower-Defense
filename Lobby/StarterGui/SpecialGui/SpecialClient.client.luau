local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local skillTrees = require(ReplicatedStorage:WaitForChild("SkillTreeInfo"))

local getDataFunction = ReplicatedStorage.GetData
local addDataFunction = ReplicatedStorage.AddData
local interactSkillEvent = ReplicatedStorage.InteractSkill

local towerAreas = workspace.Map.TowerAreas
local gui = script.Parent
local skillTreeGui = gui.SkillTree
local player = Players.LocalPlayer

local function IsValidButton(playerData, skillGui, skill, towerTree)
	if not table.find(playerData.OwnedSkills, skill.Name) then
		if skillGui.Name == "U1"
			or skillGui.Name == "U2" and table.find(playerData.OwnedSkills, towerTree["U1"].Name)
			or skillGui.Name == "U3" and table.find(playerData.OwnedSkills, towerTree["U2"].Name)
			or (skillGui.Name == "P1U4" and table.find(playerData.OwnedSkills, towerTree["U3"].Name) and not table.find(playerData.OwnedSkills, towerTree["P2U4"].Name))
			or skillGui.Name == "P1U5" and table.find(playerData.OwnedSkills, towerTree["P1U4"].Name)
			or (skillGui.Name == "P2U4" and table.find(playerData.OwnedSkills, towerTree["U3"].Name) and not table.find(playerData.OwnedSkills, towerTree["P1U4"].Name))
			or skillGui.Name == "P2U5" and table.find(playerData.OwnedSkills, towerTree["P2U4"].Name)
		then
			return true
		end
	end
	return false
end

local function OpenSkillTree(towerName)
	local playerData = getDataFunction:InvokeServer(player)
	local towerTree = skillTrees[towerName]
	
	if not playerData["OwnedSkills"] then playerData = addDataFunction:InvokeServer("OwnedSkills", {}) end
	if not playerData.TowerTokens[towerName] then playerData = addDataFunction:InvokeServer(towerName, 0, "TowerTokens") end
	
	skillTreeGui.Visible = true
	skillTreeGui.CurrentTower.Value = towerName
	skillTreeGui.Tokens.Text = "🟡 "..playerData.TowerTokens[towerName].." EXP "..playerData.EXP
	skillTreeGui.Title.Text = towerName.." Skill Tree"

	local ownedSkills = playerData.OwnedSkills

	for i, skillGui in pairs(skillTreeGui.Skills:GetChildren()) do
		local skill = towerTree[skillGui.Name]
		
		skillGui.Image = skill.ImageAsset
		skillGui.HoverImage = skill.ImageAsset
		skillGui.Title.Text = skill.Name
		skillGui.Description.Text = skill.Description
		skillGui.Cost.Text = "🟡 "..skill.TokenCost.." EXP "..skill.EXPCost
		
		if table.find(ownedSkills, skill.Name) then
			skillGui.Darken.Visible = true
			skillGui.Icon.Visible = true
			skillGui.Icon.Image = "rbxassetid://4485364377"
			skillGui.Cost.Visible = false
		elseif not IsValidButton(playerData, skillGui, skill, towerTree) then
			skillGui.Darken.Visible = true
			skillGui.Icon.Visible = true
			skillGui.Icon.Image = "rbxassetid://10972846193"
			skillGui.Cost.Visible = false
		else
			skillGui.Darken.Visible = false
			skillGui.Icon.Visible = false
			skillGui.Cost.Visible = true
		end
	end
end

local function SetupSkillShop()
	for i, skillGui in pairs(skillTreeGui.Skills:GetChildren()) do
		skillGui.Activated:Connect(function()
			local playerData = getDataFunction:InvokeServer(player)
			local towerName = skillTreeGui.CurrentTower.Value
			local towerTree = skillTrees[towerName]
			local skill = towerTree[skillGui.Name]
			
			if IsValidButton(playerData, skillGui, skill, towerTree) then
				interactSkillEvent:FireServer(skill, towerName)
				OpenSkillTree(towerName)
			end
		end)
	end
end

local function SetupSkillTreePrompts()
	for i, towerTree in pairs(skillTrees) do
		local tower = towerAreas:FindFirstChild(towerTree.Name, true)
		local prompt = Instance.new("ProximityPrompt")
		
		prompt.RequiresLineOfSight = false
		prompt.ActionText = "Open Skill Tree"
		prompt.Parent = tower
		
		prompt.Triggered:Connect(function()
			OpenSkillTree(tower.Name)
		end)
	end
end

skillTreeGui.Exit.Activated:Connect(function()
	skillTreeGui.Visible = false
end)

skillTreeGui.Reset.Activated:Connect(function()
	local playerData = getDataFunction:InvokeServer(player)
	local ownedSkills = playerData.OwnedSkills
	local towerName = skillTreeGui.CurrentTower.Value
	local skillTree = skillTrees[towerName]
	
	for i, skill in pairs(skillTree) do
		if type(skill) == "table" then
			local toRemove = table.find(ownedSkills, skill.Name)
			if toRemove then
				interactSkillEvent:FireServer(skill, towerName, true)
			end
		end
	end
	
	OpenSkillTree(towerName)
end)

SetupSkillTreePrompts()
SetupSkillShop()
