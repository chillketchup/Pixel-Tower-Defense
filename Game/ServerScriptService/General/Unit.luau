local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local PhysicsService = game:GetService("PhysicsService")
local ServerStorage = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

local events = ReplicatedStorage:WaitForChild("Events")
local animateEvent = events:WaitForChild("Animate")
local stopAnimEvent = events:WaitForChild("StopAnim")

local Unit = {}
local currentMap

workspace.Map.ChildAdded:Connect(function(Map)
	currentMap = Map
end)

function HandleDamage(unit, damage, target, ignoreDefense, reverseDefense, attack)
	if not unit or not unit.Parent then return end
	
	local humanoid = target.Humanoid
	local config = unit.Config
	local attributes = target.Attributes
	local totalDamage = config.TotalDamage
	local damageDealt = 0

	if config:FindFirstChild("ExtraDamage") then
		damage += config.ExtraDamage.Value
	end

	if attributes:FindFirstChild("AbsoluteDefense") and attributes.AbsoluteDefense.Value == true then
		damageDealt = 1
		humanoid:TakeDamage(1)
	elseif ignoreDefense then
		if humanoid.Health < damage then
			damageDealt = humanoid.Health
		else
			damageDealt = damage
		end
		humanoid:TakeDamage(damage)
	elseif reverseDefense then
		if humanoid.Health < damage + math.abs(attributes.Defense.Value) then
			damageDealt = humanoid.Health
		else
			damageDealt = damage + math.abs(attributes.Defense.Value)
		end
		humanoid:TakeDamage(damage + math.abs(attributes.Defense.Value))
	elseif (attack == "First" and config:FindFirstChild("DefensePeircing")) 
		or (attack == "Second" and config:FindFirstChild("SecondDefensePeircing")) 
		or (attack == "Third" and config:FindFirstChild("ThirdDefensePeircing")) then

		local defensePeircing

		if attack == "First" then defensePeircing = config.DefensePeircing
		elseif attack == "Second" then defensePeircing = config.SecondDefensePeircing
		elseif attack == "Third" then defensePeircing = config.ThirdDefenaePeircing end

		if math.round(damage - (attributes.Defense.Value * (1 - defensePeircing.Value))) > 1  then
			if humanoid.Health < math.round(damage - (attributes.Defense.Value * (1 - defensePeircing.Value))) then
				damageDealt = humanoid.Health
			else
				damageDealt = math.round(damage - (attributes.Defense.Value * (1 - defensePeircing.Value)))
			end
			humanoid:TakeDamage(math.round(damage - (attributes.Defense.Value * (1 - defensePeircing.Value))))
		else
			damageDealt = 1
			humanoid:TakeDamage(1)
		end
	elseif damage - attributes.Defense.Value > 1 then
		if humanoid.Health < damage - attributes.Defense.Value then
			damageDealt = humanoid.Health
		else
			damageDealt = damage - attributes.Defense.Value
		end
		humanoid:TakeDamage(damage - attributes.Defense.Value)
	else
		damageDealt = 1
		humanoid:TakeDamage(1)
	end
	
	if unit and config.Owner.Value then
		config.Owner.Value.Config.TotalDamage.Value += damageDealt
	end
end

function Slow(target, slowTime, slow)
	if target.Parent and target:FindFirstChild("Humanoid") then
		target.Attributes.Stun.Value += slowTime * target.Attributes.Resistance.Value
		target.Attributes.SpeedMultiplier.Value *= slow
	end
end

function DamageOverTime(unit, target, damageType)
	if target and target.Parent then
		local effect
		if damageType == "Fire" then
			local sound = Instance.new("Sound")
			effect = Instance.new("Fire")

			sound.SoundId = "rbxassetid://239443642"
			sound.Parent = target.PrimaryPart
			sound:Play()

			effect.Parent = target.PrimaryPart
			effect.Heat = 12
			effect.Size = 8
		end
		
		for i = 1, unit.Config.TickDamage.Value do
			if target:FindFirstChild("Humanoid") then
				HandleDamage(unit, unit.Config.DamageTicks.Value, target, true)
			end
			
			wait(0.3)
		end
		
		effect:Destroy()
	end
end

function Explode(unit, area, target, hits)
	local outerExplosion = ServerStorage.Effects.OuterExplosion:Clone()
	local innerExplosion = ServerStorage.Effects.InnerExplosion:Clone()
	outerExplosion.Parent = currentMap.Effects
	innerExplosion.Parent = currentMap.Effects
	outerExplosion.Size = Vector3.new(area*2, area*2, area*2)
	innerExplosion.Size = Vector3.new(area/3*4, area/3*4, area/3*4)
	outerExplosion.Position = target.PrimaryPart.Position
	innerExplosion.Position = target.PrimaryPart.Position
	outerExplosion.Color = unit.Config.ExplosionColor.Value
	innerExplosion.Color = unit.Config.ExplosionColor.Value
	
	local tweenInfo = TweenInfo.new(1, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
	local tween = TweenService:Create(outerExplosion, tweenInfo, {Size = Vector3.new(area*2, area*2, area*2), Transparency = 1})
	local tween2 = TweenService:Create(innerExplosion, tweenInfo, {Size = Vector3.new(area/3*4, area/3*4, area/3*4), Transparency = 1})
	tween:Play()
	tween2:Play()
	
	Debris:AddItem(outerExplosion, 1)
	Debris:AddItem(innerExplosion, 1)
	
	if unit.Parent and unit.Config:FindFirstChild("Fire") then
		for i = 1, #hits do
			coroutine.wrap(DamageOverTime)(unit, hits[i], "Fire")
		end
	end
end

function AreaOfEffect(target, area)
	local hits1 = {}
	
	for i, hit in ipairs(workspace.Invaders:GetChildren()) do
		local distance = (hit.PrimaryPart.Position - target.PrimaryPart.Position).Magnitude
		
		if distance < area then
			table.insert(hits1, hit)
		end
	end
	
	return hits1
end

function FindNearestTarget(unit, range)
	local nearestTarget = nil
	local originalRange = range
	for i, target in ipairs(workspace.Invaders:GetChildren()) do
		local distance = (target.PrimaryPart.Position - unit.PrimaryPart.Position).Magnitude
		
		if workspace.Units:FindFirstChild("Recon Heli") then
			distance = 0
		end
		
		if target.Attributes.Hidden.Value == true then
			if unit.Config.Hidden.Value == false then
				distance = math.huge
			end
		end
		
		if target.Attributes.Fly.Value == true then
			if unit.Config.Fly.Value == false then
				distance = math.huge
			end
		end
		
		if distance < originalRange and target.Attributes:FindFirstChild("Taunt") and target.Attributes.Taunt.Value == true then
			return target
		end
		
		if distance < range then
			nearestTarget = target
			range = distance
		end
		
	end
	return nearestTarget
end

function Unit.SecondAttack(newUnit, player)
	local hits = {}
	local hits2 = {}
	local config = nil
	local check = newUnit:FindFirstChild("Config")
	
	if check then config = newUnit.Config else return end
	
	local target = FindNearestTarget(newUnit, config.Range.Value)
	
	if newUnit and newUnit.Parent and target and target:FindFirstChild("Humanoid") and target.Humanoid.Health > 0 and newUnit:FindFirstChild("Config") then
		local targetCFrame = CFrame.lookAt(newUnit.PrimaryPart.Position, target.PrimaryPart.Position)
		newUnit.PrimaryPart.BodyGyro.CFrame = targetCFrame
		
		if newUnit.PrimaryPart:FindFirstChild("SecondSound") then
			newUnit.PrimaryPart.Sound:Play()
		end
		
		if newUnit.Animations:FindFirstChild("SecondAttack1") then
			animateEvent:FireAllClients(newUnit, "SecondAttack1")
		end
		
		if newUnit:FindFirstChild("SecondFlare", true) then
			coroutine.wrap(CreateProjectile)(newUnit, target, nil, "Shot2")
		end
		
		if newUnit and newUnit.Parent and newUnit:FindFirstChild("Config") and config:FindFirstChild("SecondArea") then
			hits = AreaOfEffect(target, config.SecondArea.Value)
			
			coroutine.wrap(Explode)(newUnit, config.SecondArea.Value, target, hits)
			
			for i = 1, #hits do
				if hits[i] and hits[i].Parent and hits[i]:FindFirstChild("Humanoid") then
					HandleDamage(newUnit, config.SecondDamage.Value, hits[i], false, false, "Second")
				end
			end
		end
		
		if newUnit:FindFirstChild("Config") then
			task.wait(config.SecondCooldown.Value)
		end
	end
	
	task.wait(0.01)
	
	if newUnit then
		coroutine.wrap(Unit.SecondAttack)(newUnit, player)
	else
		return
	end
end

function CreateProjectile(unit, target, special, optional)
	local children = unit:GetChildren()
	local config = unit.Config
	
	if not special then
		if unit:FindFirstChild("Flare", true) then
			local shot = unit[optional]
			local flare = shot.Attach.Flare
			local smoke = shot.Attach.Smoke
			local bullet = ServerStorage.Effects.Bullet:Clone()

			flare.Enabled = true
			smoke.Enabled = true
			bullet.CFrame = CFrame.lookAt(shot.Position, target.PrimaryPart.Position)
			bullet.Parent = currentMap.Effects
			bullet.Name = unit.Name.."'s Bullet"

			local bulletInfo = TweenInfo.new(0.2)
			local distance = (shot.Position - target.PrimaryPart.Position).Magnitude
			local bulletGoal = {CFrame = bullet.CFrame + (bullet.CFrame.LookVector * distance * 2)}
			local bulletTween = TweenService:Create(bullet, bulletInfo, bulletGoal)
			bulletTween:Play()
			
			Debris:AddItem("Bullet")

			task.wait(0.1)

			flare.Enabled = false
			smoke.Enabled = false
		end
	elseif special == "Other" then
		if unit.Name == "ElectricBomb" then
			local laser = ServerStorage.Effects.Laser:Clone()
			laser.Size = Vector3.new(0.5,0.5,5)
			laser.Position = target.PrimaryPart.Position
			laser.Parent = currentMap.Effects
			laser.CFrame = CFrame.lookAt(laser.Position, optional.PrimaryPart.Position)

			local laserInfo = TweenInfo.new(0.3)
			local laserGoals = {Position = optional.PrimaryPart.Position, Size = Vector3.new(1,1,10)}
			local laserTween = TweenService:Create(laser, laserInfo, laserGoals)
			laserTween:Play()

			Debris:AddItem(laser, 0.3)
		end
	end
end

function Unit.Attack(newUnit, player)
	local hits = {}
	local hits2 = {}
	local config = nil
	local check = newUnit:FindFirstChild("Config")
	
	if check then config = newUnit.Config else return end
	
	local target = FindNearestTarget(newUnit, config.Range.Value)
	if newUnit and newUnit.Parent and target and target:FindFirstChild("Humanoid") and target.Humanoid.Health > 0 and newUnit:FindFirstChild("Config") then
		local targetCFrame = CFrame.lookAt(newUnit.PrimaryPart.Position, target.PrimaryPart.Position)
		newUnit.PrimaryPart.BodyGyro.CFrame = targetCFrame
		
		if newUnit.PrimaryPart:FindFirstChild("Sound") then
			newUnit.PrimaryPart.Sound:Play()
		end
		
		if newUnit.Animations:FindFirstChild("Attack1") then
			animateEvent:FireAllClients(newUnit, "Attack1")
		end
		
		if newUnit:FindFirstChild("Flare", true) then
			coroutine.wrap(CreateProjectile)(newUnit, target, nil, "Shot")
		end
		
		if newUnit and newUnit.Parent and newUnit:FindFirstChild("Config") and config:FindFirstChild("Area") then
			hits = AreaOfEffect(target, config.Area.Value)
			coroutine.wrap(Explode)(newUnit, config.Area.Value, target, hits)
			
			for i = 1, #hits do
				if hits[i] and hits[i].Parent and hits[i]:FindFirstChild("Humanoid") then
					HandleDamage(newUnit, config.Damage.Value, hits[i], false, false, "First")
				end
			end
		elseif newUnit and newUnit.Parent and newUnit:FindFirstChild("Config") then
			HandleDamage(newUnit, config.Damage.Value, target, false, false, "First")
		end
		if newUnit:FindFirstChild("Config") then
			task.wait(config.Cooldown.Value)
		end
	end
	task.wait(0.01)
	
	if newUnit then
		coroutine.wrap(Unit.Attack)(newUnit, player)
	else
		return
	end
end

function Unit.Spawning(tower, unit, spawntime)
	local map = workspace.Map:FindFirstChildOfClass("Folder")
	
	if tower and tower.Parent and Unit and spawntime then
		Unit.Spawn(unit, map, tower)
		animateEvent:FireAllClients(tower, "Attack1")
		wait(spawntime)
		Unit.Spawning(tower, unit, spawntime)
	end
end

workspace.Units.ChildAdded:Connect(function(newUnit)
	local config = newUnit.Config
	
	if newUnit and newUnit.Parent then
		local hitSave
		local event = newUnit.Hitbox.Touched:Connect(function(hit)
			if hit.Parent.Parent == workspace.Invaders and hit.Parent.PrimaryPart == hit and hitSave ~= hit then
				hitSave = hit
				
				local enemyHealth = hit.Parent.Humanoid.Health
				local unitHealth = newUnit.Humanoid.Health
				
				if hit.Parent.Attributes:FindFirstChild("AbsoluteDefense") and hit.Parent.Attributes.AbsoluteDefense.Value == true then
					newUnit.Humanoid:TakeDamage(unitHealth)
					HandleDamage(newUnit, 1, hit.Parent, true)
				else
					newUnit.Humanoid:TakeDamage(enemyHealth)
					HandleDamage(newUnit, unitHealth, hit.Parent, true)
				end
				
				local hitinstance = hit.Parent
				
				if newUnit and hitinstance and hitinstance.Parent and newUnit.Parent and config:FindFirstChild("Slow") then
					coroutine.wrap(Slow)(hitinstance, config.Slow.Value * hitinstance.Attributes.Resistance.Value, config.SlowSpeed.Value)
				end
			end
		end)
		
		newUnit.Humanoid.Died:Connect(function()
			event:Disconnect()
			
			if newUnit.PrimaryPart:FindFirstChild("DeathSound") then
				newUnit.PrimaryPart.DeathSound:Play()
			end
			
			if config:FindFirstChild("DeathArea") then
				local hits
				
				if config:FindFirstChild("ChainArea") then
					hits = AreaOfEffect(newUnit, config.ChainArea.Value)
				else
					hits = AreaOfEffect(newUnit, config.DeathArea.Value)
				end
				
				coroutine.wrap(Explode)(newUnit, config.DeathArea.Value, newUnit, hits)
				
				for i, hit in pairs(hits) do
					if config:FindFirstChild("ChainArea") then
						coroutine.wrap(CreateProjectile)(newUnit, newUnit, "Other" ,hit)
						coroutine.wrap(Slow)(hit, config.Slow.Value * hit.Attributes.Resistance.Value, config.SlowSpeed)
					end
					
					if newUnit.Parent and newUnit.Name == "Blaster" or newUnit.Name == "Radioactive" then
						if newUnit.Name == "Radioactive" then
							hit.Attributes.Defense.Value -= 2
						end
						HandleDamage(newUnit, config.DeathDamage.Value, hit, false, true)
					else
						HandleDamage(newUnit, config.DeathDamage.Value, hit)
					end
				end
			end
		end)
		
		if newUnit.Humanoid.WalkSpeed == 0 then
			wait(20)
			
			if newUnit then
				event:Disconnect()
				newUnit:Destroy()
			end
		end
	end
end)

local function MoveToFinished(humanoid, position)
	local timeout = true
	
	local event = humanoid.MoveToFinished:Connect(function(successful) 
		if not successful then 
			humanoid:MoveTo(position) 
			return 
		end 
		
		if successful then 
			timeout=false 
		end 
	end)
	
	repeat task.wait(0.01) until timeout == false
	
	event:Disconnect()
	task.wait(0.01)
	
	return
end

function Unit.Move(unit, map)
	local humanoid = unit:WaitForChild("Humanoid")
	local waypoints = map.Waypoints
	
	for waypoint = 1, #waypoints:GetChildren()-1, 1 do
		local targetCFrame = CFrame.lookAt(unit.PrimaryPart.Position, waypoints[10-waypoint].Position)
		unit.PrimaryPart.BodyGyro.CFrame = targetCFrame
		
		humanoid:MoveTo(waypoints[10-waypoint].Position)
		MoveToFinished(humanoid, waypoints[tostring(10-waypoint)].Position)
	end
	
	unit:Destroy()
	return
end

function Unit.Spawn(name, map, tower, cframe)
	local UnitExists = ServerStorage.Units:FindFirstChild(name)
	
	if UnitExists then
		local newUnit = UnitExists:Clone()
		local config = newUnit:WaitForChild("Config")

		if not cframe then
			newUnit.PrimaryPart.CFrame = map.End.CFrame
		else
			newUnit.PrimaryPart.CFrame = cframe
		end

		newUnit.Parent = workspace.Units
		newUnit.PrimaryPart:SetNetworkOwner(nil)
		
		local bodyGyro = Instance.new("BodyGyro")
		bodyGyro.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
		bodyGyro.Parent = newUnit.PrimaryPart
		bodyGyro.D = 0
		bodyGyro.CFrame = newUnit.PrimaryPart.CFrame

		local ownerValue = Instance.new("ObjectValue")
		ownerValue.Name = "Owner"
		ownerValue.Value = tower
		ownerValue.Parent = config

		local damageValue = Instance.new("NumberValue")
		damageValue.Name = "TotalDamage"
		damageValue.Value = 0
		damageValue.Parent = config

		for i, object in ipairs(newUnit:GetDescendants()) do
			if object:IsA("BasePart") then
				object.CollisionGroup = "Invader"
			end
		end

		newUnit.Humanoid.Died:Connect(function()
			task.wait(1)
			newUnit:Destroy()
		end)

		if newUnit.Humanoid.WalkSpeed > 0 then
			coroutine.wrap(Unit.Move)(newUnit, map)
		end
	else
		warn("Requested Unit does not exist:", name)
	end
end
return Unit
