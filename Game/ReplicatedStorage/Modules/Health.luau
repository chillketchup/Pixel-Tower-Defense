local Players = game:GetService("Players")
local health = {}
function health.Setup(model, screenGui)
	wait(0.1)
	local defense
	local newHealthBar = script.HealthGui:Clone()
	newHealthBar.Adornee = model:WaitForChild("Head")
	newHealthBar.Parent = Players.LocalPlayer.PlayerGui:WaitForChild("Billboards")
	if model.Name == "Base" then
		newHealthBar.MaxDistance = 1
		newHealthBar.Size = UDim2.new(0,200,0,20)
	else
		newHealthBar.MaxDistance = 30
		newHealthBar.Size = UDim2.new(0,100,0,20)
		local attributes
		local DEFENSE
		if not model:FindFirstChild("Config") then
			attributes = model:WaitForChild("Attributes")
			DEFENSE = attributes:WaitForChild("Defense")
		end
		if attributes then
			defense = script.Defense:Clone()
			defense.Adornee = model:WaitForChild("Head")
			defense.Parent = Players.LocalPlayer.PlayerGui:WaitForChild("Billboards")
			defense.StudsOffsetWorldSpace = Vector3.new(0,2,0)
			defense.Defense.Text = DEFENSE.value
			defense.MaxDistance = 30
			if model:FindFirstChild("Humanoid") then
				model.Humanoid.Died:Connect(function()
					if defense then
						defense:Destroy()
					end
				end)
			end
		end
	end
	health.UpdateHealth(newHealthBar, model)
	if screenGui then
		health.UpdateHealth(screenGui, model)
	end
	model.Humanoid.HealthChanged:Connect(function()
		health.UpdateHealth(newHealthBar, model)
		if screenGui then
			health.UpdateHealth(screenGui, model)
		end
	end)
	if model:FindFirstChild("Attributes") then
		model.Attributes.Defense.Changed:Connect(function()
			defense.Defense.Text = model.Attributes.Defense.Value
		end)
	end
end
function health.UpdateHealth(gui, model)
	local humanoid = model:WaitForChild("Humanoid")
	if humanoid and gui then
		local percent = humanoid.Health / humanoid.MaxHealth
		if gui:FindFirstChild("CurrentHealth") then
			gui.CurrentHealth.Size = UDim2.new(math.max(percent, 0), 0, 1, 0)
		end
		if humanoid.Health <= 0 then
			if model.Name == "Base" then
				gui.Title.Text = model.Name.." Destroyed"
			else
				if gui:FindFirstChild("Title") then
					gui.Title.Text = model.Name.." Dead"
					task.wait(0.5)
					gui:Destroy()
					
				end
			end
			
		else
			gui.Title.Text = model.Name..": "..math.floor(humanoid.Health).."/"..humanoid.MaxHealth
		end
	end
end
return health
