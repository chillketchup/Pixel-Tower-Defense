local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local PhysicsService = game:GetService("PhysicsService")
local ServerStorage = game:GetService("ServerStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local modules = ReplicatedStorage:WaitForChild("Modules")
local health = require(modules:WaitForChild("Health"))

local events = ReplicatedStorage:WaitForChild("Events")
local animateEvent = events:WaitForChild("Animate")
local stopAnimEvent = events:WaitForChild("StopAnim")

local Invader = {}
local invaders = workspace.Invaders:GetChildren()

local function MoveToFinished(humanoid, position)
	local Timeout = true
	
	local event = humanoid.MoveToFinished:Connect(function(successful) 
		if not successful then 
			humanoid:MoveTo(position) 
			return 
		end 
		if successful then 
			Timeout=false 
		end 
	end)
	
	repeat task.wait(.01) until Timeout==false
	
	event:Disconnect()
	task.wait(.01)
	
	return
end

function GetClosestTarget(invader, range)
	local bestTarget = nil
	local bestDistance = math.huge
	
	for i, tower in pairs(workspace.Towers:GetChildren()) do
		local distance = (tower.PrimaryPart.Position - invader.PrimaryPart.Position).Magnitude
		
		if distance < range and distance < bestDistance and tower.Config.Stun.Value == false then
			bestDistance = distance
			bestTarget = tower
		end
	end
	
	return bestTarget
end
function Invader.Kill(target)
	if target and target.Parent then
		local player = target.Config.Owner.Value
		
		if player then
			player.placedTowers.Value -= 1
			player.Gold.Value += target.Config.TotalPrice.Value/2
			target:Destroy()
		end
	end
end
function Invader.Stun(target, stunTime, invader)
	if target and target.Parent and target:FindFirstChild("Humanoid") then
		
		if target.Config:FindFirstChild("StunReflect") and target.Config.StunReflect.Value == true then
			invader.Attributes.Stun.Value += stunTime * invader.Attributes.Freeze.Value
		elseif target.Config:FindFirstChild("StunImmume") and target.Config.StunImmume.Value == true then
			return
		end
		
		target.Config.Stun.Value += stunTime
	end
end

function Invader.Ability(invader, map)
	local attributes = invader.Attributes
	
	task.wait(attributes.Cooldown.Value)
	
	while invader and invader.Parent do
		animateEvent:FireAllClients(invader, attributes.Ability.Value)
		if attributes.Ability.Value == "Shockwave" then	
			task.wait(1)
			
			if not invader or not invader.Parent then break end
			
			local shockwave = ServerStorage.Effects.Shockwave:Clone()
			
			shockwave.Position = invader.PrimaryPart.Position
			shockwave.Parent = map.Effects
			
			local shockwaveInfo = TweenInfo.new(2)
			local shockwaveGoals = {Size = attributes.StunArea.Value}
			local shockwaveTween = TweenService:Create(shockwave, shockwaveInfo, shockwaveGoals)
			shockwaveTween:Play()
			
			task.wait(2)
			
			shockwave:Destroy()
			
			for i, tower in pairs(workspace.Towers:GetChildren()) do
				if (tower.PrimaryPart.Position - invader.PrimaryPart.Position).Magnitude < attributes.StunArea.Value.X/3*2 then
					coroutine.wrap(Invader.Stun)(tower, attributes.StunTime.Value, invader)
				end
			end
		elseif attributes.Ability.Value == "Stun" then		
			local target = GetClosestTarget(invader, attributes.Range.Value)
			
			if target then
				invader.Humanoid.WalkSpeed = 0
				invader.PrimaryPart.CFrame = CFrame.lookAt(invader.PrimaryPart.Position, target.PrimaryPart.Position)
				stopAnimEvent:FireAllClients(invader, "Walk")
				
				task.wait(1)
				
				if not invader or not invader.Parent then break end
				
				local projectile = attributes.Projectile.Value:Clone()
				projectile.Parent = map.Effects
				projectile:PivotTo(invader.Shot.CFrame)
				
				local projectileInfo = TweenInfo.new(0.5)
				local projectileGoals = {Position = target.PrimaryPart.Position}
				local projectileTween = TweenService:Create(projectile.PrimaryPart, projectileInfo, projectileGoals)
				projectileTween:Play()
				
				task.wait(0.5)
				
				if target and target.Parent and invader and invader.Parent then
					invader.Humanoid.WalkSpeed = invader.Attributes.Speed.Value
					animateEvent:FireAllClients(invader, "Walk")
					coroutine.wrap(Invader.Stun)(target, attributes.StunTime.Value, invader)
				end
				
				projectile:Destroy()
			end
		elseif attributes.Ability.Value == "Attract" then
			local target = GetClosestTarget(invader, attributes.Range.Value)
			
			if target then
				invader.Humanoid.WalkSpeed = 0
				invader.PrimaryPart.CFrame = CFrame.lookAt(invader.PrimaryPart.Position, target.PrimaryPart.Position)
				stopAnimEvent:FireAllClients(invader, "Walk")
				
				task.wait(1)
				
				if not invader or not invader.Parent then break end
				
				target.PrimaryPart.CFrame = CFrame.lookAt(target.PrimaryPart.Position, invader.PrimaryPart.Position)
				
				local targetInfo = TweenInfo.new(1)
				local targetGoal = {CFrame = target.PrimaryPart.CFrame + (target.PrimaryPart.CFrame.LookVector * attributes.AttractStuds.Value)}
				local targetTween = TweenService:Create(target.PrimaryPart, targetInfo, targetGoal)
				targetTween:Play()
				
				invader.Humanoid.WalkSpeed = attributes.Speed.Value
				animateEvent:FireAllClients(invader, "Walk")
			end
		elseif attributes.Ability.Value == "AreaHeal" then
			task.wait(1)
			
			for i, targetInvader in pairs(workspace.Invaders:GetChildren()) do
				if (invader.PrimaryPart.Position - targetInvader.PrimaryPart.Position).Magnitude < attributes.HealArea.Value.X then
					targetInvader.Humanoid:TakeDamage(-attributes.Heal.Value)
					if targetInvader.Humanoid.Health > targetInvader.Humanoid.MaxHealth * 2 then
						targetInvader.Humanoid.Health = targetInvader.Humanoid.MaxHealth * 2
					end
				end
			end
			
			invader.PrimaryPart.Beam0.Transparency = NumberSequence.new(0.5)
			invader.PrimaryPart.Beam1.Transparency = NumberSequence.new(0.5)
			
			task.wait(0.3)
			
			if not invader or not invader.Parent then break end
			
			invader.PrimaryPart.Beam0.Transparency = NumberSequence.new(1)
			invader.PrimaryPart.Beam1.Transparency = NumberSequence.new(1)
		elseif attributes.Ability.Value == "Kill" then
			local target = GetClosestTarget(invader, attributes.Range.Value)

			if target then
				invader.Humanoid.WalkSpeed = 0
				invader.PrimaryPart.CFrame = CFrame.lookAt(invader.PrimaryPart.Position, target.PrimaryPart.Position)
				stopAnimEvent:FireAllClients(invader, "Walk")
				
				for i = 0, 10 do
					task.wait(0.1)
					invader.PrimaryPart.Beam0.Transparency = NumberSequence.new(1-(i/10))
					invader.PrimaryPart.Beam1.Transparency = NumberSequence.new(1-(i/10))
				end

				if not invader or not invader.Parent then break end
				if target and target.Parent then
					local projectile = attributes.Projectile.Value:Clone()
					projectile.Parent = map.Effects
					projectile:PivotTo(invader.Shot.CFrame)

					local projectileInfo = TweenInfo.new(0.5)
					local projectileGoals = {Position = target.PrimaryPart.Position}
					local projectileTween = TweenService:Create(projectile.PrimaryPart, projectileInfo, projectileGoals)
					projectileTween:Play()

					for i = 0, 10 do
						task.wait(0.05)
						invader.PrimaryPart.Beam0.Transparency = NumberSequence.new(i/10)
						invader.PrimaryPart.Beam1.Transparency = NumberSequence.new(i/10)
					end

					if target and target.Parent and invader and invader.Parent then
						invader.Humanoid.WalkSpeed = invader.Attributes.Speed.Value
						animateEvent:FireAllClients(invader, "Walk")
						coroutine.wrap(Invader.Kill)(target)
					end

					projectile:Destroy()
				end
			end
		end
		
		if not invader or not invader.Parent then break end
		
		task.wait(attributes.Cooldown.Value)
	end
end
function Invader.Move(invader, map)
	local humanoid = invader.Humanoid
	local attributes = invader.Attributes
	local waypoints = map.Waypoints
	
	for waypoint = attributes.MovingTo.Value, #waypoints:GetChildren()-1 do
		if not invader or not invader.Parent then return end
		attributes.MovingTo.Value = waypoint

		if invader.Attributes.Hit.Value == false and waypoint >= 2 then
			if invader.Attributes:FindFirstChild("NewHipHeight") then
				invader.Humanoid.HipHeight = invader.Attributes.NewHipHeight.Value
			end

			invader.Attributes.Hit.Value = true
		end

		humanoid:MoveTo(waypoints[waypoint].Position)
		MoveToFinished(humanoid, waypoints[tostring(waypoint)].Position)
	end
	
	map.Base.Humanoid:TakeDamage(humanoid.Health)
	
	invader:Destroy()
end

function Invader.Spawn(name, quantity, map, spawnTime, summoner)
	local InvaderExists = ServerStorage.Invaders:FindFirstChild(name)
	
	if InvaderExists then
		for i=1, quantity do
			task.wait(spawnTime)
			
			local newInvader = InvaderExists:Clone()
			local attributes = newInvader:WaitForChild("Attributes")
			
			local movingTo = Instance.new("IntValue")
			movingTo.Name = "MovingTo"
			movingTo.Parent = attributes
			movingTo.Value = 1
			
			local slowFunction
			local isPlaying = true
			local nextStep = tick() + 0.01
			
			slowFunction = RunService.Heartbeat:Connect(function()
				if not newInvader or not newInvader.Parent then slowFunction:Disconnect() return end
				
				if tick() >= nextStep then
					nextStep += 0.01
					
					local bestSlow = 1
					for i, slow in pairs(attributes:GetChildren()) do
						if slow.Name == "SlowDuration" then
							if slow.SlowSpeed.Value < bestSlow then
								bestSlow = slow.SlowSpeed.Value
							end
						end
					end
					
					newInvader.Humanoid.WalkSpeed = bestSlow * attributes.Speed.Value
					
					if bestSlow <= 0.1 then
						stopAnimEvent:FireAllClients(newInvader, "Walk")
						isPlaying = false
					elseif isPlaying == false then
						animateEvent:FireAllClients(newInvader, "Walk")
					end
				end
			end)
			
			if summoner then
				newInvader:PivotTo(summoner.PrimaryPart.CFrame)
				attributes.MovingTo.Value = summoner.Attributes.MovingTo.Value
				attributes.Hit.Value = true
			else
				newInvader:PivotTo(map.Start.CFrame)
			end
			
			for i, object in ipairs(newInvader:GetDescendants()) do
				if object:IsA("BasePart") then
					object.CollisionGroup = "Invader"
				end
			end
			
			newInvader.Parent = workspace.Invaders
			newInvader.PrimaryPart:SetNetworkOwner(nil)
			
			--local hitbox = Instance.new("Part")
			--hitbox.Transparency = 1
			--hitbox.CanCollide = false
			--hitbox.Parent = newInvader
			--hitbox.Name = "Hitbox"
			--hitbox.Size = newInvader:GetExtentsSize()
			--hitbox.Position = newInvader.PrimaryPart.Position
			
			--local weld = Instance.new("WeldConstraint")
			--weld.Part0 = newInvader.Primarypart
			--weld.Part1 = hitbox
			
			newInvader.Humanoid.Died:Connect(function()
				task.wait(1)
				newInvader:Destroy()
			end)
			
			if newInvader.Attributes:FindFirstChild("Ability") then
				coroutine.wrap(Invader.Ability)(newInvader, map)
			end
			
			if newInvader.Parent then
				coroutine.wrap(Invader.Move)(newInvader, map)
			end
		end
	else
		warn("Requested invader does not exist:", name)
	end
end

return Invader