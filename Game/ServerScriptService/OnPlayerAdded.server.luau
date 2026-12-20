local Players = game:GetService("Players")
local PhysicsService = game:GetService(("PhysicsService"))

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(character)
		local workspacePlayer = workspace:WaitForChild(player.Name)
		
		workspacePlayer.Humanoid.WalkSpeed = 30
		
		player.ChildAdded:Connect(function(object)
			if object:IsA("BasePart") or object:IsA("Part") or object:IsA("WedgePart") or object:IsA("MeshPart") then
				object.CollisionGroup = "Player"
			end
		end)
		
		for i, object in ipairs(character:GetDescendants())do
			if object:IsA("BasePart") or object:IsA("Part") or object:IsA("WedgePart") or object:IsA("MeshPart") then
				object.CollisionGroup = "Player"
			end
		end
	end)
	
	local gold = Instance.new("IntValue")
	gold.Name = "Gold"
	gold.Value = 1500
	gold.Parent = player
	
	local kills = Instance.new("IntValue")
	kills.Name = "Kills"
	kills.Value = 0
	kills.Parent = player
	
	local placedTowers = Instance.new("IntValue")
	placedTowers.Name = "placedTowers"
	placedTowers.Value = 0
	placedTowers.Parent = player
end)

workspace.Map.ChildAdded:Connect(function()
	local map = workspace.Map:FindFirstChildOfClass("Folder")
	local ocean = map.Pixels:FindFirstChild("Ocean")
	
	for i, path in pairs(map.Path:GetChildren()) do
		path.CollisionGroup = "Path"
	end
	
	if ocean then ocean.CollisionGroup = "Ocean" end
end)