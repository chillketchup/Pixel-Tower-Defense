--services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local PhysicsService = game:GetService("PhysicsService")
local ServerStorage = game:GetService("ServerStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

--events and functions
local events = ReplicatedStorage:WaitForChild("Events")
local stopAnimEvent = events:WaitForChild("StopAnim")
local animateEvent = events:WaitForChild("Animate")
local activateAbilityEvent = events:WaitForChild("ActivateAbility")

local functions = ReplicatedStorage:WaitForChild("Functions")
local getDataFunction = functions:WaitForChild("GetDataS")
local spawnTowerFunction = functions:WaitForChild("SpawnTower")
local sellTowerFunction = functions:WaitForChild("SellTower")
local targetTowerFunction = functions:WaitForChild("TargetTower")
local requestTowerFunction = functions:WaitForChild("RequestTower")

local database = DataStoreService:GetDataStore("database")

--globals
local unit = require(script.Parent.Unit)
local info = workspace.Info
local maxTowers = 100
local Tower = {}
local currentMap

workspace.Map.ChildAdded:Connect(function(Map)
	currentMap = Map
end)

--calculate and apply damage to enemies
local function HandleDamage(tower, damage, target, multiplier, attack, ignoreDefense, reverseDefense)
	if not tower or not tower.Parent then return end
	
	local config = tower.Config
	local humanoid = target.Humanoid
	local attributes = target.Attributes
	local totalDamage = config.TotalDamage
	local damageDealt = 0
	
	damage += config.ExtraDamage.Value * multiplier
	
	if config:FindFirstChild("DamageScale") then
		local newDamage = damage + (humanoid.MaxHealth * config.DamageScale.Value)
		if newDamage > damage * 5 then
			newDamage = damage * 5
		end
		damage = newDamage
	end
	
	if config:FindFirstChild("DefenseDecrease") then
		attributes.Defense.Value -= config.DefenseDecrease.Value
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
	elseif ((attack == "First" and config:FindFirstChild("DefensePeircing")) 
		or (attack == "Second" and config:FindFirstChild("SecondDefensePeircing")) 
		or (attack == "Third" and config:FindFirstChild("ThirdDefensePeircing")))
		and attributes.Defense.Value > 0 then
		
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
	
	config.TotalDamage.Value += damageDealt
end

--apply slow on enemies
local function ApplySlow(tower, hit, loop)
	local config = tower.Config
	local attributes = hit.Attributes
	
	local slow = Instance.new("NumberValue")
	slow.Name = "SlowDuration"
	slow.Value = config.Slow.Value * attributes.Resistance.Value
	slow.Parent = attributes
	
	local slowSpeed = Instance.new("NumberValue")
	slowSpeed.Name = "SlowSpeed"
	slowSpeed.Value = config.SlowSpeed.Value
	slowSpeed.Parent = slow
	
	if slow.Value >= 1000 then
		slow.Value /= attributes.Resistance.Value
		slowSpeed *= attributes.Resistance
	end
	
	if loop == "Looped" then
		slow.Value = config.ReSlow.Value
		slowSpeed.Value = config.ReSlowSpeed.Value
	end
	
	if config:FindFirstChild("SlowDefenseDecrease") then
		attributes.Defense.Value -= config.SlowDefenseDecrease.Value
	end
	
	local timerFunction
	local nextStep = tick() + 0.1
	
	timerFunction = RunService.Heartbeat:Connect(function()
		if tick() >= nextStep then
			nextStep += 0.1
			slow.Value -= 0.1
			
			if slow.Value <= 0 then
				slow:Destroy()
				
				if loop == "True" then ApplySlow(tower, hit, "Looped") end
				
				if hit and hit.Parent and config:FindFirstChild("SlowDefenseDecrease") then
					attributes.Defense.Value += config.SlowDefenseDecrease.Value
				end
				
				timerFunction:Disconnect()
			end
		end
	end)
end

--spawn non-tower units on the path
function Tower.SpawnMapUnit(tower)
	local towerX = tower.PrimaryPart.Position.X
	local towerZ = tower.PrimaryPart.Position.Z
	local towerRange = tower.Config.Range.Value/2
	local randomX = math.random((towerX - towerRange) , (towerX + towerRange))
	local randomZ = math.random((towerZ - towerRange) , (towerZ + towerRange))
	local mapUnit = Tower.Spawn(tower.Config.Owner.Value, "Soldier", CFrame.new(randomX, tower.PrimaryPart.Position.Y + 1, randomZ), nil, true)
		
	task.wait(30)
	
	if mapUnit and mapUnit.Parent then
		mapUnit:Destroy()
	end
end

local function DamageOverTime(tower, target, damageType, damage, damageTicks)
	local config = tower.Config
	
	if target.Parent then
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
		elseif damageType == "Bleed" then
			effect = ServerStorage.Effects.BloodyPart.Attach:Clone()
			effect.Parent = target.PrimaryPart
		end
		
		for i = 1, damageTicks do
			if target:FindFirstChild("Humanoid") and target.Parent and tower.Parent then
				HandleDamage(tower, damage, target, 1, true)
				
				if damageType == "Bleed" then
					config.Owner.Value.Gold.Value += config.TickDamage.Value
				end
			else
				break
			end
			task.wait(0.3)
		end
		
		effect:Destroy()
	end
end

--create explosion effect
local function CreateExplosion(tower, area, targetPos, hits, powerful)
	local outerExplosion = ServerStorage.Effects.OuterExplosion:Clone()
	local innerExplosion = ServerStorage.Effects.InnerExplosion:Clone()
	outerExplosion.Parent = currentMap.Effects
	innerExplosion.Parent = currentMap.Effects
	outerExplosion.Size = Vector3.new(area, area, area)
	innerExplosion.Size = Vector3.new(area/3*2, area/3*2, area/3*2)
	outerExplosion.Position = targetPos
	innerExplosion.Position = targetPos
	
	if tower.Config:FindFirstChild("ExplosionColor") then
		outerExplosion.Color = tower.Config.ExplosionColor.Value
		innerExplosion.Color = tower.Config.ExplosionColor.Value
	end
	
	local tweenInfo = TweenInfo.new(1, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
	local tween = TweenService:Create(outerExplosion, tweenInfo, {Size = Vector3.new(area*2, area*2, area*2), Transparency = 1})
	local tween2 = TweenService:Create(innerExplosion, tweenInfo, {Size = Vector3.new(area/3*4, area/3*4, area/3*4), Transparency = 1})
	tween:Play()
	tween2:Play()
	
	if powerful then
		local shockwave = ServerStorage.Effects.Shockwave:Clone()

		shockwave.Parent = currentMap.Effects
		shockwave.Position = Vector3.new(targetPos.X, info.MapHeight.Value + 0.5, targetPos.Z)

		local shockTweenInfo = TweenInfo.new(1)
		local shockGoal = {Size = Vector3.new(area * 1.5, 7, area * 1.5), Transparency = 1}
		local shockTween = TweenService:Create(shockwave, shockTweenInfo, shockGoal)
		shockTween:Play()
	end
	
	Debris:AddItem(outerExplosion, 1)
	Debris:AddItem(innerExplosion, 1)
	
	--apply a burn damage over time to enemies
	if hits and tower.Parent and tower.Config:FindFirstChild("Fire") then
		for i, hit in pairs(hits) do
			coroutine.wrap(DamageOverTime)(tower, hit, "Fire", tower.Config.TickDamage.Value, tower.Config.DamageTicks.Value)
		end
	end
end

--deal damage in an area
local function AreaOfEffect(targetCF, area, angleRestriction)
	local hits1 = {}
	local targetPos = targetCF.Position
	
	for i, hit in ipairs(workspace.Invaders:GetChildren()) do
		local distance = (hit.PrimaryPart.Position - targetPos).Magnitude
		
		if distance < area then
			if angleRestriction then
				local lookDirection = targetCF.lookVector
				local direction = (hit.PrimaryPart.Position - targetPos).Unit
				local angle = math.deg(math.acos(lookDirection:Dot(direction)))
				
				if angle < angleRestriction then
					table.insert(hits1, hit)
				end
			else
				table.insert(hits1, hit)
			end
		end
	end
	
	return hits1
end

--special function for the turret tower to bomb the whole map
function Tower.MassBomb(tower)
	local bombTargets = {}

	for i, target in ipairs(currentMap.Placements:GetChildren()) do
		local distance = (target.Position - tower.PrimaryPart.Position).Magnitude

		if distance < tower.Config.Range.Value then
			table.insert(bombTargets, target)
		end
	end

	for i = 1, #bombTargets/5 do
		task.wait(0.01)

		local bombRandom = math.random(1, #bombTargets)
		local target = bombTargets[bombRandom]
		local hits = AreaOfEffect(target.CFrame, 9)

		CreateExplosion(tower, 10, target.Position, hits)
		tower.PrimaryPart.Sound:Play()

		for j = 1, #hits do
			if hits[j] and hits[j].Parent and hits[j]:FindFirstChild("Humanoid") then
				HandleDamage(tower, 100, hits[j], 1)
			end
		end
	end
end

--locate target based on targeting setting for the tower
function Tower.FindTarget(tower, range, mode, ignore)
	local map = workspace.Map:FindFirstChildOfClass("Folder")
	local config = tower.Config
	local bestTarget = nil
	local bestWaypoint = nil
	local bestDistance = nil
	local bestHealth = nil
	
	for i, target in ipairs(workspace.Invaders:GetChildren()) do
		local attributes = target.Attributes
		local distanceToTarget = (target.PrimaryPart.Position - tower.PrimaryPart.Position).Magnitude
		local distanceToWaypoint = (target.PrimaryPart.Position - map.Waypoints[attributes.MovingTo.Value].Position).Magnitude
		
		if target.Attributes.Hidden.Value == true and not ignore then
			if config.Hidden.Value == false then
				distanceToTarget = math.huge
			end
		end
		
		if target.Attributes.Fly.Value == true and not ignore then
			if config.Fly.Value == false then
				distanceToTarget = math.huge
			end
		end
		
		if target.Attributes.Hit.Value == false then
			distanceToTarget = math.huge
		end
		
		if distanceToTarget <= range and target.Humanoid.Health > 0 then
			if target.Attributes:FindFirstChild("Taunt") and target.Attributes.Taunt.Value == true then
				return target
			end
			
			if mode == "Close" then
				range = distanceToTarget
				bestTarget = target
			elseif mode == "First" then
				if not bestWaypoint or attributes.MovingTo.Value >= bestWaypoint then
					if bestWaypoint and attributes.MovingTo.Value > bestWaypoint then
						bestDistance = nil
					end
					
					bestWaypoint = attributes.MovingTo.Value
					
					if not bestDistance or distanceToWaypoint < bestDistance then
						bestDistance = distanceToWaypoint
						bestTarget = target
					end
				end
			elseif mode == "Last" then
				if not bestWaypoint or attributes.MovingTo.Value <= bestWaypoint then
					if bestWaypoint and attributes.MovingTo.Value < bestWaypoint then
						bestDistance = nil
					end
					
					bestWaypoint = attributes.MovingTo.Value
					
					if not bestDistance or distanceToWaypoint > bestDistance then
						bestDistance = distanceToWaypoint
						bestTarget = target
					end
				end
			elseif mode == "Strong" then
				if not bestHealth or target.Humanoid.MaxHealth > bestHealth then
					bestHealth = target.Humanoid.MaxHealth
					bestTarget = target
				end
			elseif mode == "Weak" then
				if not bestHealth or target.Humanoid.MaxHealth < bestHealth then
					bestHealth = target.Humanoid.MaxHealth
					bestTarget = target
				end
			end
		end
	end
	return bestTarget
end

--find nearest target
local function FindNearest(origin, possible, range)
	local bestTarget = nil
	
	for i, target in ipairs(possible) do
		local distanceToTarget = (target.PrimaryPart.Position - origin.PrimaryPart.Position).Magnitude
		
		if distanceToTarget <= range and target ~= origin then
			range = distanceToTarget
			bestTarget = target
		end
	end
	return bestTarget
end

--apply a cooldown buff to other towers
local function Buff(target, buffamount, buffTime)
	target.Config.CooldownMultiplier.Value *= buffamount
	
	task.wait(buffTime)
	
	if target and target.Parent then
		target.Config.CooldownMultiplier.Value /= buffamount
	end
end

--coroutine that controls tertiary attacks from a tower
function ThirdAttack(newTower, player)
	local config = newTower.Config
	local target = Tower.FindTarget(newTower, config.ThirdRange.Value + config.ExtraRange.Value, config.Target.Value)
	
	if target and target:FindFirstChild("Humanoid") and (target.Humanoid.Health > 0 or target:FindFirstChild("Config")) and config.Stun.Value < 0.1 then
		local targetCFrame = CFrame.lookAt(newTower.PrimaryPart.Position, target.PrimaryPart.Position)
		
		newTower.PrimaryPart.BodyGyro.CFrame = targetCFrame
		
		if newTower.Animations:FindFirstChild("ThirdAttack1") then
			animateEvent:FireAllClients(newTower, "ThirdAttack1")
		end
		
		coroutine.wrap(CreateProjectile)(newTower, target, nil, "Third")
		
		if config:FindFirstChild("ThirdDamage") and not config:FindFirstChild("ThirdArea") then
			HandleDamage(newTower, config.ThirdDamage.Value, target, 1, "Third")
		elseif config:FindFirstChild("ThirdArea") then
			
		end
		
		if newTower.PrimaryPart:FindFirstChild("ThirdSound") then
			newTower.PrimaryPart.ThirdSound:Play()
		end
		
		if config:WaitForChild("ThirdCooldown") then
			for i = 0, 3 do
				task.wait(config.ThirdCooldown.Value * config.CooldownMultiplier.Value / 3)
			end
		end
	end
	
	task.wait(0.001)
	
	if newTower and newTower.Parent then
		coroutine.wrap(ThirdAttack)(newTower, player)
	end
end

--coroutine that controls secondary attacks from a tower
function SecondAttack(newTower, player)
	if not newTower or not newTower.Parent then return end
	
	local config = newTower.Config
	local target = Tower.FindTarget(newTower, config.SecondRange.Value + config.ExtraRange.Value, config.Target.Value)
	
	if newTower.Name == "Electric Boost" then
		target = FindNearest(newTower, workspace.Towers:GetChildren(), config.SecondRange.Value + config.ExtraRange.Value)
	end
	
	if target and target:FindFirstChild("Humanoid") and (target.Humanoid.Health > 0 or target:FindFirstChild("Config")) and config.Stun.Value < 0.1 then
		if config.SecondAttack.Value == "Low Priority Bullet" then
			local firsttarget = Tower.FindTarget(newTower, config.Range.Value + config.ExtraRange.Value, config.Target.Value)
			if firsttarget then
				task.wait(0.01)
				coroutine.wrap(Tower.SecondAttack)(newTower, player)
				return
			end
		end
		
		local targetCFrame = CFrame.lookAt(newTower.PrimaryPart.Position, target.PrimaryPart.Position)
		
		newTower.PrimaryPart.BodyGyro.CFrame = targetCFrame
		
		if newTower.Animations:FindFirstChild("SecondAttack1") then
			animateEvent:FireAllClients(newTower, "SecondAttack1")
		end
		
		coroutine.wrap(CreateProjectile)(newTower, target, nil, "Second")
		
		if config:FindFirstChild("SecondDamage") and not config:FindFirstChild("SecondArea") then
			HandleDamage(newTower, config.SecondDamage.Value, target, 1, "Second")
		end
		
		if newTower.PrimaryPart:FindFirstChild("SecondSound") then
			newTower.PrimaryPart.SecondSound:Play()
		end
		
		if config:WaitForChild("SecondCooldown") then
			for i = 0, 3 do
				task.wait(config.SecondCooldown.Value * config.CooldownMultiplier.Value)
			end
		end
	end
	
	task.wait(0.001)
	
	if newTower and newTower.Parent then
		coroutine.wrap(SecondAttack)(newTower, player)
	end
end

--create a projectile effect for difference attacks
function CreateProjectile(tower, target, animNumber, special, optional, optional2)
	local config = tower.Config
	
	if not special then
		if config.Projectile.Value == "Firewave" then
			task.wait(0.2)
			
			local wave = ServerStorage.Effects.Firewave:Clone()
			
			for i, effect in pairs(wave:GetChildren()) do
				effect.Enabled = true
			end
			
			wave.Size = Vector3.new(config.Width.Value, config.Width.Value / 10, config.Width.Value / 3)
			wave.CFrame = CFrame.lookAt(tower.PrimaryPart.Position + Vector3.new(5,0,0), target.PrimaryPart.Position)
			wave.Parent = currentMap.Effects
			
			local hitEvent
			local hitList = {}
			hitEvent = wave.Touched:Connect(function(object)
				local hit = object.Parent
				
				if hit.Parent == workspace.Invaders and not table.find(hitList, hit) then
					table.insert(hitList, hit)
					HandleDamage(tower, config.Damage.Value, hit, 1, "First")
					DamageOverTime(tower, hit, "Fire", tower.Config.TickDamage.Value, tower.Config.DamageTicks.Value)
				end
			end)

			local bulletInfo = TweenInfo.new(0.5)
			local distance = (wave.Position - target.PrimaryPart.Position).Magnitude
			local bulletGoal = {CFrame = wave.CFrame + (wave.CFrame.LookVector * distance * 2)}
			local bulletTween = TweenService:Create(wave, bulletInfo, bulletGoal)
			bulletTween:Play()

			Debris:AddItem(wave, 0.5)

			task.wait(0.5)

			if hitEvent then hitEvent:Disconnect() end
		elseif config.Projectile.Value == "Fire" then
			local attach = tower.Gun.Attach
			
			if attach.Fire.Enabled == false then
				attach.Fire.Enabled = true
				attach.Smoke.Enabled = true
			end
		elseif config.Projectile.Value == "Molotov" or config.Projectile.Value == "Brew" or config.Projectile.Value == "Explosive" then
			task.wait(0.2)
			
			local bomb
			local cframe = target.PrimaryPart.CFrame
			
			if config.Projectile.Value ~= "Explosive" then
				if config.Projectile.Value == "Molotov" then
					bomb = ServerStorage.Effects.Molotov:Clone()
					tower.Molotov.Transparency = 1
					bomb.Position = tower.Molotov.Position
				elseif config.Projectile.Value == "Brew" then
					bomb = ServerStorage.Effects.Brew:Clone()
					tower.Bottle.Transparency = 1
					tower.Fluid.Transparency = 1
					bomb.Position = tower.Bottle.Position
				end

				bomb.Parent = currentMap.Effects

				local bombInfo = TweenInfo.new(0.5)
				local bombGoals = {Position = target.PrimaryPart.Position}
				local bombTween = TweenService:Create(bomb, bombInfo, bombGoals)
				bombTween:Play()
				
				Debris:AddItem(bomb, 0.6)
				task.wait(0.5)
				
				cframe = bomb.CFrame
				
				if not tower or not tower.Parent then return end
				
				if config.Projectile.Value == "Molotov" then
					tower.Molotov.Transparency = 0
				elseif config.Projectile.Value == "Brew" then
					tower.Bottle.Transparency = 0.3
					tower.Fluid.Transparency = 0
				end
			end
			
			local fire = ServerStorage.Effects.Fire:Clone()
			fire.Parent = currentMap.Effects
			fire.Position = cframe.Position or target.PrimaryPart.Position
			fire.Size = Vector3.new(config.Area.Value, config.Area.Value, config.Area.Value)
			
			for i = 0, config.DamageTicks.Value do
				if not tower or not tower.Parent then break end

				for i, hit in pairs(AreaOfEffect(cframe, config.Area.Value)) do
					HandleDamage(tower, config.TickDamage.Value, hit, 1, "First", true)
				end
				
				task.wait(0.3)
			end
			
			fire:Destroy()
		elseif config.Projectile.Value == "Punch" then
			for i, child in pairs(tower:GetChildren()) do
				if animNumber == 1 then
					if child and child.Name == "Left Wave" then
						local leftWave = child

						task.wait(0.5)

						for i = 1, 0, -0.2 do
							task.wait(0.01)
							if leftWave then
								leftWave.Transparency = i
							end
						end
						
						for i = 0, 1, 0.2 do
							task.wait(0.01)
							if leftWave then
								leftWave.Transparency = i
							end
						end
					end
				elseif animNumber == 2 then
					if child and child.Name == "Right Wave" then
						task.wait(0.5)

						local rightWave = child

						for i = 1, 0, -0.2 do
							task.wait(0.01)
							if rightWave then
								rightWave.Transparency = i
							end
						end
						
						for i = 0, 1, 0.2 do
							task.wait(0.01)
							if rightWave then
								rightWave.Transparency = i
							end
						end
					end
				end
			end
		elseif config.Projectile.Value == "Bullet" then
			for i, child in pairs(tower:GetDescendants()) do
				if child.Name == "Shot" and child:IsA("BasePart") then
					local flare = child.Attach.Flare
					local smoke = child.Attach.Smoke
					local bullet = ServerStorage.Effects.Bullet:Clone()
					
					flare.Enabled = true
					smoke.Enabled = true
					bullet.CFrame = CFrame.lookAt(child.Position, target.PrimaryPart.Position)
					bullet.Parent = currentMap.Effects
					bullet.Name = tower.Name.."'s Bullet"
					
					local hitEvent
					local hitList = {}
					if config:FindFirstChild("Peirce") then
						local peirceLeft = config.Peirce.Value - 1
						hitEvent = bullet.Touched:Connect(function(object)
							local hit = object.Parent

							if hit.Parent == workspace.Invaders and hit ~= target and not table.find(hitList, hit) then
								if peirceLeft > 0 then
									table.insert(hitList, hit)
									HandleDamage(tower, config.Damage.Value, hit, 1, "First")
									peirceLeft -= 1
								end
							end
						end)
					end

					local bulletInfo = TweenInfo.new(0.2)
					local distance = (child.Position - target.PrimaryPart.Position).Magnitude
					local bulletGoal = {CFrame = bullet.CFrame + (bullet.CFrame.LookVector * distance * 2)}
					local bulletTween = TweenService:Create(bullet, bulletInfo, bulletGoal)
					bulletTween:Play()
					
					Debris:AddItem(bullet, 0.2)
					
					task.wait(0.1)
					
					flare.Enabled = false
					smoke.Enabled = false
					
					task.wait(0.1)
					
					if hitEvent then hitEvent:Disconnect() end
				end
			end
		elseif target and target.Parent and config.Projectile.Value == "Laser" then
			local laser = ServerStorage.Effects.Laser:Clone()
			local damage = config.Damage.Value + config.ExtraDamage.Value
			local targetpos = target.PrimaryPart.Position
			local shotpos
			
			if not optional then
				shotpos = tower.Shot.Position
			else
				shotpos = optional.PrimaryPart.Position
			end

			laser.Anchored = true
			laser.CanCollide = false
			laser.Parent = currentMap.Effects
			laser.Name = tower.Name.."'s Laser"
			laser.CFrame = CFrame.new(shotpos, targetpos) * CFrame.Angles(0, math.rad(180), math.rad(90))
			laser.Size = Vector3.new(damage/50+1, damage/50+1, damage/5+10)
			laser.Color = config.AttackColor.Value

			local tweenInfo = TweenInfo.new(0.1)
			local laserTween = TweenService:Create(laser, tweenInfo, {Position = targetpos})
			laserTween:Play()
			
			Debris:AddItem(laser, 0.1)
			
			task.wait(1.1)
			
			if target and target.Parent and config:FindFirstChild("PulseDelay") then
				local hits = AreaOfEffect(target.PrimaryPart.CFrame, config.PulseArea.Value)
				local attach = ServerStorage.Effects.Pulse.Attach:Clone()
				attach.Parent = target.PrimaryPart
				attach.Electricity.Enabled = true
				attach.Electricity.Rate = config.Cooldown.Value * 100 + 50
				attach.Electricity.Color = ColorSequence.new(config.AttackColor.Value)
				
				for i, hit in pairs(hits) do
					if not optional2 and target and target.Parent then
						HandleDamage(tower, config.Damage.Value * config.PulseMultiplier.Value, hit, config.PulseMultiplier.Value, "First")
					elseif target and target.Parent then
						HandleDamage(tower, config.Damage.Value * (config.RicochetMultiplier.Value ^ optional2) * config.PulseMultiplier.Value, target, (config.RicochetMultiplier.Value ^ optional2) * config.PulseMultiplier.Value, "First")
					end
				end
				
				task.wait(0.1)
				
				if not target or not target.Parent then return end
				
				attach.Electricity.Enabled = false
				
				if config:FindFirstChild("RicochetRange") then
					local newTarget = FindNearest(target, workspace.Invaders:GetChildren(), config.RicochetRange.Value)
					
					if not optional2 then
						HandleDamage(tower, config.Damage.Value * config.RicochetMultiplier.Value, newTarget, config.RicochetMultiplier.Value, "First")
						coroutine.wrap(CreateProjectile)(tower, newTarget, animNumber, nil, target, 1)
					else
						HandleDamage(tower, config.Damage.Value * (config.RicochetMultiplier.Value ^ optional2), newTarget, config.RicochetMultiplier.Value ^ optional2, "First")
						coroutine.wrap(CreateProjectile)(tower, newTarget, animNumber, nil, target, optional2 + 1)			
					end
				end
			end
		end
	elseif special == "Second" then
		if config.SecondAttack.Value == "Electric Boost" then
			coroutine.wrap(Buff)(target, config.CooldownBuff.Value, config.BuffTime.Value)
		elseif config.SecondAttack.Value == "Stomp" then
			local shockwave = ServerStorage.Effects.Shockwave:Clone()

			shockwave.Parent = currentMap.Effects
			shockwave.Anchored = true
			shockwave.Position = tower.Origin.Position
			shockwave.Color = config.AttackColor.Value

			local shockTweenInfo = TweenInfo.new(1)
			local shockGoal = {Size = Vector3.new(30,7,30), Transparency = 1}
			local shockTween = TweenService:Create(shockwave, shockTweenInfo, shockGoal)
			shockTween:Play()

			if not tower or not tower.Parent then return end

			local hits = AreaOfEffect(tower.PrimaryPart.CFrame, config.SecondArea.Value)
			
			for i, hit in pairs(hits) do
				if (hit.PrimaryPart.Position - tower.PrimaryPart.Position).Magnitude < config.SecondRange.Value + config.ExtraRange.Value then
					if hit and hit.Parent and hit:FindFirstChild("Humanoid") then
						if config:FindFirstChild("Slow") then
							ApplySlow(tower, hit)
						end
						
						HandleDamage(tower, config.SecondDamage.Value, hit, 1, "Second")
					end

				end
			end
			
			Debris:AddItem(shockwave, 1)
		elseif config.SecondAttack.Value == "Laser" then
			local laser = Instance.new("Part")
			local shotpos = tower.Shot3.Position
			local targetpos = target.PrimaryPart.Position
			
			laser.Shape = Enum.PartType.Cylinder
			laser.Anchored = true
			laser.CanCollide = false
			laser.Parent = currentMap.Effects
			laser.Name = tower.Name.."'s Laser"
			laser.Material = Enum.Material.Neon
			laser.Color = Color3.new(0, 0.6, 1)
			laser.Size = Vector3.new((shotpos - targetpos).Magnitude, 1, 1)
			laser.CFrame = CFrame.new(shotpos, targetpos) * CFrame.new(0, 0, -(shotpos - targetpos).Magnitude/2) * CFrame.Angles(0, math.rad(90), 0)
			
			Debris:AddItem(laser, 0.5)
		elseif config.SecondAttack.Value == "Low Priority Bullet" then
			local shot = tower.Shot
			local flare = shot.Attach.Flare
			local smoke = shot.Attach.Smoke
			local bullet = ServerStorage.Effects.Bullet:Clone()
			
			flare.Enabled = true
			smoke.Enabled = true
			bullet.CFrame = CFrame.lookAt(shot.Position, target.PrimaryPart.Position)
			bullet.Parent = currentMap.Effects
			bullet.Name = tower.Name.."'s Bullet"

			local bulletInfo = TweenInfo.new(0.2)
			local distance = (shot.Position - target.PrimaryPart.Position).Magnitude
			local bulletGoal = {CFrame = bullet.CFrame + (bullet.CFrame.LookVector * distance)}
			local bulletTween = TweenService:Create(bullet, bulletInfo, bulletGoal)
			bulletTween:Play()
			
			Debris:AddItem(bullet, 0.2)
			
			task.wait(0.1)

			flare.Enabled = false
			smoke.Enabled = false
		elseif config.SecondAttack.Value == "Chest" then
			task.wait(1)
			
			local chest = tower.Chest:Clone()
			
			tower.Chest.Transparency = 1
			chest.Position = tower.Chest.Position
			chest.Parent = currentMap.Effects
			chest.Anchored = true
			chest.CanCollide = false
			chest.CanTouch = false
			chest.CanQuery = false
			
			local chestPosition = chest.Position
			local chestTweenInfo = TweenInfo.new(1)
			local chestGoal = {CFrame = target.PrimaryPart.CFrame * CFrame.Angles(math.rad(180), math.rad(180), math.rad(180))}
			local chestTween = TweenService:Create(chest, chestTweenInfo, chestGoal)
			chestTween:Play()
			
			Debris:AddItem(chest, 1)
			
			task.wait(1)
			
			tower.Chest.Transparency = 0
			config.Owner.Value.Gold.Value += config.SecondMoney.Value
		elseif config.SecondAttack.Value == "Vault" then
			task.wait(0.8)
			
			local vault = tower.Vault:Clone()
			tower.Vault.Transparency = 1
			vault.Position = tower.Vault.Position
			vault.Parent = currentMap.Effects
			vault.Anchored = true
			vault.CanCollide = false
			vault.CanTouch = false
			vault.CanQuery = false
			
			local vaultPosition = vault.Position
			local vaultTweenInfo = TweenInfo.new(0.7)
			local vaultGoal = {CFrame = target.PrimaryPart.CFrame * CFrame.Angles(math.rad(180), math.rad(180), math.rad(180))}
			local chestTween = TweenService:Create(vault, vaultTweenInfo, vaultGoal)
			chestTween:Play()
			
			Debris:AddItem(vault, 0.7)
			
			task.wait(0.7)
			
			tower.Vault.Transparency = 0
			config.Owner.Value.Gold.Value += config.SecondMoney.Value
		end
	elseif special == "Third" then
		if tower.Config.ThirdAttack.Value == "Ball" then
			task.wait(0.5)

			if not tower or not tower.Parent then return end

			local ball = ServerStorage.Effects.Ball:Clone()
			ball.Parent = currentMap.Effects
			ball.Anchored = true
			ball.Position = tower.Origin2.Position
			ball.Color = Color3.new(config.AttackColor.Value.R * 0.8, config.AttackColor.Value.G * 0.8, config.AttackColor.Value.B * 0.8)
			
			local clouds = ServerStorage.Effects.Clouds:Clone()
			clouds.Parent = currentMap.Effects
			clouds.Anchored = true
			clouds.Position = tower.Origin2.Position
			clouds.Color = config.AttackColor.Value
			
			Debris:AddItem(ball, 1)
			Debris:AddItem(clouds, 1)
			
			local ballTweenInfo = TweenInfo.new(0.5)
			local ballGoal = {Position = target.PrimaryPart.Position}
			local ballTween = TweenService:Create(ball, ballTweenInfo, ballGoal)
			local cloudTween = TweenService:Create(clouds, ballTweenInfo, ballGoal)
			ballTween:Play()
			cloudTween:Play()
			
			task.wait(0.5)
					
			if not tower or not tower.Parent then return end

			local hits = AreaOfEffect(target.PrimaryPart.CFrame, tower.Config.ThirdArea.Value)

			if hits then
				for i, hit in pairs(hits) do
					if hit and hit.Parent and hit:FindFirstChild("Humanoid") then
						HandleDamage(tower, tower.Config.ThirdDamage.Value, hit, 1, "Third")
						
						if config:FindFirstChild("Slow") then
							ApplySlow(tower, hit)
						end
					end
				end
			end
			
			local ballGoal2 = {Transparency = 1, Size = Vector3.new(20,20,20)}
			local ballTween2 = TweenService:Create(ball, ballTweenInfo, ballGoal2)
			local cloudTween2 = TweenService:Create(clouds, ballTweenInfo, ballGoal2)
			ballTween2:Play()
			cloudTween2:Play()
		end
	elseif special == "Other" then
		if config:FindFirstChild("SpecialEffect") then
			if config.SpecialEffect.Value == "Cryo Release" then
				local iceSpikes = ServerStorage.Effects.IceSpikes:Clone()
				local wave = nil
				
				if animNumber == 1 then
					wave = tower["Left Wave"]
				elseif animNumber == 2 then
					wave = tower["Right Wave"]
				end
				
				iceSpikes.Parent = currentMap.Effects
				iceSpikes:PivotTo(wave.CFrame)
				Debris:AddItem(iceSpikes, 0.5)
				
				local touchingParts = workspace:GetPartsInPart(iceSpikes.PrimaryPart)
				for i, part in pairs(touchingParts) do
					local hit = part.Parent
					
					if hit.Parent == workspace.Invaders and hit:FindFirstChild("Humanoid") then
						HandleDamage(tower, config.Damage.Value, hit, 1, "First")
						ApplySlow(tower, hit)
					end
				end
				
				for i = 1, 4 do
					local j = tostring(i)
					
					task.wait(0.1)
					iceSpikes[j].Transparency = 0
					iceSpikes[j].Debris.Enabled = true
					
					if i > 1 then iceSpikes[i-1].Debris.Enabled = false end
				end
				
				iceSpikes["4"].Debris.Enabled = false
				iceSpikes:BreakJoints()
			end
		else
			if config:FindFirstChild("Projectile") and config.Projectile.Value == "ElectricBomb" then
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
			elseif config.TowerLine.Value == "Thrower" then
				for i, child in pairs(tower:GetChildren()) do
					if child.Name == "Spike" or child.Name == "RedSpike" then
						child.Transparency = 0
					end
				end

				tower.Projectile.Transparency = 0

				if tower:FindFirstChild("ProjectileGlow") then
					tower.ProjectileGlow.Transparency = 0
				end

				task.wait(0.5)

				if tower and tower.Parent then
					tower.Projectile.Transparency = 1

					if tower:FindFirstChild("ProjectileGlow") then
						tower.ProjectileGlow.Transparency = 1
					end

					for i, child in pairs(tower:GetChildren()) do
						if child.Name == "Spike" or child.Name == "RedSpike" then
							child.Transparency = 1
						end
					end
				end
			elseif config.TowerLine.Value == "Guardian" then
				task.wait(0.2)

				if tower.Parent then
					local knockback = tower.Knockback:Clone()
					knockback.Parent = currentMap.Effects
					knockback.Transparency = 0
					knockback.Position = tower.Knockback.Position

					local tweenInfo = TweenInfo.new(0.2)
					local knockTween = TweenService:Create(knockback, tweenInfo, {Position = target.PrimaryPart.Position})
					knockTween:Play()
					
					Debris:AddItem(knockback, 0.2)

					task.wait(0.2)
					
					if config:FindFirstChild("Debris") then
						CreateExplosion(tower, config.Area.Value, target.PrimaryPart.Position, optional, true)
						
						local debrisOrigin = target.PrimaryPart

						for i = 0, 10 do
							local angle = 360/config.Debris.Value*i
							local debris = ServerStorage.Effects.Debris:Clone()
							debris.Position = debrisOrigin.Position
							debris.Parent = currentMap.Effects

							local debrisInfo = TweenInfo.new(1)
							local debrisGoal = {Position = debrisOrigin.Position + CFrame.Angles(0, math.rad(angle), 0).LookVector * config.DebrisRange.Value}
							local debrisTween = TweenService:Create(debris, debrisInfo, debrisGoal)
							debrisTween:Play()

							Debris:AddItem(debris, 1)

							local hitEvent 
							local hitList = {}
							hitEvent = debris.Touched:Connect(function(object)
								local hit = object.Parent
								
								if object.Parent.Parent == workspace.Invaders and hit ~= target and not table.find(hitList, hit) then
									table.insert(hitList, hit)
									HandleDamage(tower, config.DebrisDamage.Value, hit, 0.2)
								end
							end)
							
							task.wait(1)
							
							hitEvent:Disconnect()
						end
					else
						CreateExplosion(tower, config.Area.Value, target.PrimaryPart.Position, optional)
					end
					
					if config:FindFirstChild("Clusters") then
						task.wait(0.1)
						
						local clusterOrigin = target.PrimaryPart

						for i = 0, config.Clusters.Value - 1 do
							local angle = 360/config.Clusters.Value*i
							local position = clusterOrigin.Position + CFrame.Angles(0, math.rad(angle), 0).LookVector * config.ClusterRange.Value
							CreateExplosion(tower, config.ClusterArea.Value, position)
						end
					end
				end
			elseif config.TowerLine.Value == "Wastelander" then
				task.wait(0.7)

				if tower.Parent then
					local areaFreeze = ServerStorage.Effects.AreaStun:Clone()
					areaFreeze.Color = Color3.new(0.54, 0.72, 1)
					areaFreeze.Size = Vector3.new(0.1, config.Area.Value * 2, config.Area.Value * 2)
					areaFreeze.Parent = currentMap.Effects

					if tower.PrimaryPart then
						areaFreeze.Position = Vector3.new(tower.PrimaryPart.Position.X, 1.5, tower.PrimaryPart.Position.Z)
					end
					
					Debris:AddItem(areaFreeze, 0.1)
				end
			end
		end
	end
end

--main function that control the attacking of a tower
function Tower.Attack(newTower, player, animNumber)
	if not newTower or not newTower.Parent then return end
	
	local hits = {}
	local hits2 = {}
	local config = newTower.Config
	local target = Tower.FindTarget(newTower, config.Range.Value + config.ExtraRange.Value, config.Target.Value)
	
	if config:FindFirstChild("CurrentTarget") then
		if config.CurrentTarget.Value and target ~= config.CurrentTarget.Value then
			config.CurrentTarget.Value = nil
			target = nil
			
			if config:FindFirstChild("DamageIncrease") then config.ExtraDamage.Value -= config.Windup.Value end
			if config:FindFirstChild("SpeedIncrease") then config.CooldownMultiplier.Value /= config.SpeedIncrease.Value ^ config.Windup.Value end
			
			config.Windup.Value = 0
			
			if config:FindFirstChild("Retarget") then task.wait(config.Retarget.Value) end
		elseif not config.CurrentTarget.Value then
			config.CurrentTarget.Value = target
		end
	end
	
	if target and target:FindFirstChild("Humanoid") and target.Humanoid.Health > 0 and config.Stun.Value < 0.1 then
		if newTower:FindFirstChild("Rotate2") then
			if newTower.Rotate2:FindFirstChild("Main2") then
				newTower.Rotate2.Main2.CFrame = CFrame.lookAt(newTower.Rotate2.Main2.Position, target.PrimaryPart.Position)
			end
		end
		
		if newTower:FindFirstChild("Rotate") then
			if newTower.Rotate:FindFirstChild("Main") then
				newTower.Rotate.Main.CFrame = CFrame.lookAt(newTower.Rotate.Main.Position, target.PrimaryPart.Position)
			end
		else
			local targetCFrame = CFrame.lookAt(newTower.PrimaryPart.Position, target.PrimaryPart.Position)
			newTower.PrimaryPart.BodyGyro.CFrame = targetCFrame
		end
		
		if newTower.Animations:FindFirstChild("Attack1") then
			if animNumber then
				animateEvent:FireAllClients(newTower, "Attack"..animNumber)
			else
				animateEvent:FireAllClients(newTower, "Attack1")
			end
		end
		
		if config.TowerLine.Value == "Pirate" and config:FindFirstChild("HitMoney") then
			config.Owner.Value.Gold.Value += config.HitMoney.Value
		end
		
		if config:FindFirstChild("Projectile") then
			coroutine.wrap(CreateProjectile)(newTower, target, animNumber)
		end
		
		if config:FindFirstChild("SpecialEffect") then
			coroutine.wrap(CreateProjectile)(newTower, target, animNumber, "Other")
		end
		
		if config:FindFirstChild("Ammo") then
			config.Ammo.Value -= 1
			newTower.AmmoGui.AmmoDisplay.AmmoLeft.Text = "Ammo: "..config.Ammo.Value.."/"..config.TotalAmmo.Value
			
			if config.Ammo.Value == 0 then
				newTower.AmmoGui.AmmoDisplay.AmmoLeft.Text = "Reloading..."
				
				repeat task.wait(0.1) until config.Ammo.Value ~= 0
				
				coroutine.wrap(Tower.Attack)(newTower, player)
				return
			end
		end
		
		if newTower.Parent and config:FindFirstChild("Area") then
			if config.TowerLine.Value == "Thrower" then
				if config:FindFirstChild("ChainArea") then
					hits = AreaOfEffect(target.PrimaryPart.CFrame, config.ChainArea.Value)
				else
					hits = AreaOfEffect(target.PrimaryPart.CFrame, config.Area.Value)
				end
				
				if newTower:FindFirstChild("Projectile") then					
					(CreateProjectile)(newTower, target, animNumber, "Other")
				end
				
				CreateExplosion(newTower, config.Area.Value, target.PrimaryPart.Position, hits)
				
				if config:FindFirstChild("ChainArea") then
					for i, hit in pairs(hits) do
						ApplySlow(newTower, hit)
						coroutine.wrap(CreateProjectile)(newTower, target, animNumber, "Other", hit)
					end
				end
			elseif config.TowerLine.Value == "Guardian" then
				if config:FindFirstChild("DirectDamage") then
					HandleDamage(newTower, config.DirectDamage.Value, target, 1, "First")
				end
				
				hits = AreaOfEffect(target.PrimaryPart.CFrame, config.Area.Value)
				
				if config:FindFirstChild("Clusters") then
					local clusterOrigin = target.PrimaryPart
					
					for i = 0, config.Clusters.Value - 1 do
						local angle = 360/config.Clusters.Value*i
						local cframe = CFrame.new(clusterOrigin.Position + CFrame.Angles(0, math.rad(angle), 0).LookVector * config.ClusterRange.Value)
						
						for i, hit2 in pairs(AreaOfEffect(cframe, config.ClusterArea.Value)) do
							table.insert(hits2, hit2)
						end
					end
				end
				
				coroutine.wrap(CreateProjectile)(newTower, target, animNumber, "Other", hits)
			elseif newTower.Name == "Rockets" or newTower.Name == "Carpet Bomb" or config.TowerLine.Value == "Earthen" 
				or newTower.Name == "Chemical Blast" or newTower.Name == "Quantum Cannon" then
				hits = AreaOfEffect(target.PrimaryPart.CFrame, config.Area.Value)
				CreateExplosion(newTower, config.Area.Value, target.PrimaryPart.Position, hits)
			elseif newTower.Parent and config.TowerLine.Value == "Pirate" then
				hits = AreaOfEffect(newTower.PrimaryPart.CFrame, config.Area.Value, config.SwingDegree.Value)
			elseif config.TowerLine.Value == "Wastelander" then
				hits = AreaOfEffect(newTower.PrimaryPart.CFrame, config.Area.Value)
				coroutine.wrap(CreateProjectile)(newTower, target, animNumber, "Other")
				
				if config:FindFirstChild("ShouldGust")  then
					if config.ShouldGust.Value == false then
						config.ShouldGust.Value = true
						
						local cooldown = config.Cooldown.Value
						config.Cooldown.Value = config.GustTime.Value
						config.GustTime.Value = cooldown
					else
						config.ShouldGust.Value = false
						
						local cooldown = config.Cooldown.Value
						config.Cooldown.Value = config.GustTime.Value
						config.GustTime.Value = cooldown
					end
				end
			elseif config.TowerLine.Value == "FlameGunner" then
				hits = AreaOfEffect(newTower.PrimaryPart.CFrame, config.Range.Value + config.ExtraRange.Value, config.Area.Value)
			end
			
			for i, hit in pairs(hits) do
				if hit.Parent and hit:FindFirstChild("Humanoid") then
					if newTower.Config.TowerLine.Value == "FlameGunner" then
						local distance = (newTower.PrimaryPart.Position - hit.PrimaryPart.Position).Magnitude
						local range = config.Range.Value + config.ExtraRange.Value
						HandleDamage(newTower, config.Damage.Value + (range / (distance + range) * config.Damage.Value), hit, 1, "First", true)
					elseif newTower.Name == "Steel Blaster" or newTower.Name == "Radiation" then
						HandleDamage(newTower, config.Damage.Value, hit, 1, "First", false, true)
					elseif newTower.Name == "Elemental Blast" or newTower.Name == "Extreme Force" then
						hit.PrimaryPart.CFrame = hit.PrimaryPart.CFrame - (hit.PrimaryPart.CFrame.LookVector * Vector3.new(config.BlastForce.Value*hit.Attributes.Resistance.Value,0,0))
						HandleDamage(newTower, config.Damage.Value, hit, 1, "First")
					else
						HandleDamage(newTower, config.Damage.Value, hit, 1, "First")
					end
				end
				
				if newTower.PrimaryPart:FindFirstChild("Sound") then
					newTower.PrimaryPart.Sound:Play()
				end
				
				if config.TowerLine.Value == "Wastelander" or config.TowerLine.Value == "Pirate" then
					if config:FindFirstChild("Slow") then
						if config:FindFirstChild("ReSlowSpeed") then
							ApplySlow(newTower, hit, true)
						else
							ApplySlow(newTower, hit)
						end
					end
					
					if config:FindFirstChild("TickDamage") then
						coroutine.wrap(DamageOverTime)(newTower, hit, "Bleed", newTower.Config.TickDamage.Value, newTower.Config.DamageTicks.Value)
					end
				elseif config.TowerLine.Value == "Guardian" then
					if config:FindFirstChild("Slow") then
						ApplySlow(newTower, hit)
					end
				end
			end
			
			for i, hit2 in pairs(hits2) do
				HandleDamage(newTower, config.ClusterDamage.Value, hit2, 1 / config.Clusters.Value, "First")
				
				if config:FindFirstChild("PermaSlow") then
					ApplySlow(newTower, target)
				end
			end
		else
			if config.TowerLine.Value == "Thrower" then
				if newTower:FindFirstChild("Projectile") then
					(CreateProjectile)(newTower, target, animNumber, "Other")
				end
				
				if config:FindFirstChild("Slow") then
					ApplySlow(newTower, target)
				end
			end
			
			if config.TowerLine.Value ~= "PyroMage" then
				HandleDamage(newTower, config.Damage.Value, target, 1, "First")
			end
			
			if newTower.PrimaryPart:FindFirstChild("Sound") then
				newTower.PrimaryPart.Sound:Play()
			end
		end
		
		if config:FindFirstChild("Cooldown") then
			if config:FindFirstChild("SpeedIncrease") then
				config.CooldownMultiplier.Value *= config.SpeedIncrease.Value
				config.Windup.Value += 1
			end
			
			if config:FindFirstChild("DamageIncrease") then
				if config.ExtraDamage.Value + config.Damage.Value < config.DamageCap.Value then
					config.ExtraDamage.Value += config.DamageIncrease.Value
				end
			end
			
			if config:FindFirstChild("PermaDamageIncrease") then
				config.ExtraDamage.Value += config.PermaDamageIncrease.Value + config.Cooldown.Value * config.PermaDamageMultiplier.Value
			end
			
			if config:FindFirstChild("CritCounter") then
				config.CritCounter.Value -= 1
				
				if config.CritCounter.Value == 1 then
					if config:FindFirstChild("DefenseDecrease") then config.DefenseDecrease.Value = config.Damage.Value end
					
					config.ExtraDamage.Value += config.Damage.Value * (config.CritMultiplier.Value - 1)
					config.CritCounter.Value = config.CritRate.Value + 1
				end
				
				if config.CritCounter.Value == config.CritRate.Value then
					if config:FindFirstChild("DefenseDecrease") then config.DefenseDecrease.Value = 0 end
					
					config.ExtraDamage.Value -= config.Damage.Value * (config.CritMultiplier.Value - 1)
				end
			end
			
			for i = 0, 3 do
				if config:FindFirstChild("Cooldown") then
					task.wait(config.Cooldown.Value * config.CooldownMultiplier.Value / 3)
				end
			end
		end
	else
		if config.TowerLine.Value == "Thrower" then
			local throwTargets = {}
			
			for i, target in ipairs(currentMap.Placements:GetChildren()) do
				local distance = (target.Position - newTower.PrimaryPart.Position).Magnitude
				
				if distance < config.Range.Value + config.ExtraRange.Value then
					table.insert(throwTargets, target)
				end
			end
			
			if throwTargets and throwTargets ~= {} then
				local children1 = newTower:GetChildren()
				local throwRandom = math.random(1, #throwTargets)
				local targetCFrame = CFrame.lookAt(newTower.PrimaryPart.Position, throwTargets[throwRandom].Position)
				
				newTower.PrimaryPart.BodyGyro.CFrame = targetCFrame
				animateEvent:FireAllClients(newTower, "Attack1")
				
				if newTower:FindFirstChild("Projectile") then
					(CreateProjectile)(newTower, target, animNumber, "Other")
				end
				
				task.wait(0.5)
				
				if newTower and newTower.Parent then
					if newTower.PrimaryPart:FindFirstChild("PlaceSound") then
						newTower.PrimaryPart.PlaceSound:Play()
					end
					
					coroutine.wrap(unit.Spawn)(config.Projectile.Value, currentMap, newTower, throwTargets[throwRandom].CFrame)
					task.wait(config.Cooldown.Value * config.CooldownMultiplier.Value - 0.5)
				end
			end
		elseif config.TowerLine.Value == "FlameGunner" then
			local attach = newTower.Gun.Attach
			
			if attach.Fire.Enabled == true then
				attach.Fire.Enabled = false
				attach.Smoke.Enabled = false
			end
		end
	end
	
	if newTower.Name == "General" then return end
	
	task.wait()
	
	if newTower and newTower.Parent and (config.TowerLine.Value == "Pirate" or config.TowerLine.Value == "Earthen") then
		if animNumber == 1 then
			coroutine.wrap(Tower.Attack)(newTower, player, 2)
		elseif animNumber == 2 then
			coroutine.wrap(Tower.Attack)(newTower, player, 1)
		end
	elseif newTower and newTower.Parent then
		coroutine.wrap(Tower.Attack)(newTower, player)
	end
end



function Tower.Sell(player, model)
	if model and model:FindFirstChild("Config") then
		if model.Config.Owner.Value == player then
			player.placedTowers.Value -= 1
			player.Gold.Value += model.Config.TotalPrice.Value/2
			model:Destroy()
			return true
		end
	end
	warn("Unable to sell this tower")
	return false
end
sellTowerFunction.OnServerInvoke = Tower.Sell

function Tower.Target(player, model)
	if model and model:FindFirstChild("Config") and model.Config.Owner.Value == player then
		local targetMode = model.Config.Target
		local targetModes = {"First", "Last", "Close", "Strong", "Weak", "None"}
		local targetModeIndex = table.find(targetModes, targetMode.Value)
		
		if targetModeIndex < #targetModes then
			targetMode.Value = targetModes[targetModeIndex + 1]
		else
			targetMode.Value = targetModes[1]
		end
		return true
	end
	warn("Unable to target this tower")
	return false
end
targetTowerFunction.OnServerInvoke = Tower.Target

function ApplySkills(player, tower)
	local config = tower.Config
	local playerData = getDataFunction:Invoke(player)
	local ownedSkills = playerData.OwnedSkills
	
	if config.TowerLine.Value == "Earthen" then
		if table.find(ownedSkills, "Harder Punches") then
			config.ExtraDamage.Value += 5
		end
		
		if table.find(ownedSkills, "Lead Breaker") then
			local defensePeircing = Instance.new("NumberValue")
			defensePeircing.Name = "DefensePeircing"
			defensePeircing.Value = 0.8
			defensePeircing.Parent = config
		end
		
		if table.find(ownedSkills, "Energy Release") then
			local area = Instance.new("NumberValue")
			area.Name = "Area"
			area.Value = 3
			area.Parent = config
			
			local explosionColor = Instance.new("Color3Value")
			explosionColor.Name = "ExplosionColor"
			explosionColor.Value = Color3.new(1, 0.5, 0.5)
			explosionColor.Parent = config
		end
		
		if table.find(ownedSkills, "Rock Solid") then
			local stunImmume = Instance.new("BoolValue")
			stunImmume.Name = "StunImmume"
			stunImmume.Value = true
			stunImmume.Parent = config
		end
		
		if table.find(ownedSkills, "Reflective Surface") then
			local stunReflect = Instance.new("BoolValue")
			stunReflect.Name = "StunReflect"
			stunReflect.Value = true
			stunReflect.Parent = config
		end
		
		if table.find(ownedSkills, "Cryo Energy") then
			local slow = Instance.new("NumberValue")
			slow.Name = "ThirdSlow"
			slow.Value = 4
			slow.Parent = config
			
			local slowSpeed = Instance.new("NumberValue")
			slowSpeed.Name = "ThirdSlowSpeed"
			slowSpeed.Value = 0
			slowSpeed.Parent = config
			
			for i, child in pairs(tower:GetChildren()) do
				if child:IsA("BasePart") and child.Material == Enum.Material.Neon then
					child.Color = config.AttackColor.Value
					child.BrickColor = BrickColor.new("Steel blue")
				end
			end
			
			config:WaitForChild("ExplosionColor").Value = Color3.new(0.35, 1, 1)
			
			if tower.Name == "Annihilation" then
				config.AttackColor.Value = Color3.new(0.35, 1, 1)
			end
		end
		
		if table.find(ownedSkills, "Cryo Release") then
			config.AttackColor.Value = Color3.new(0.35, 1, 1)
			tower["Left Wave"].Color = config.AttackColor.Value
			tower["Right Wave"].Color = config.AttackColor.Value
			
			local slow = Instance.new("NumberValue")
			slow.Name = "Slow"
			slow.Value = 1
			slow.Parent = config

			local slowSpeed = Instance.new("NumberValue")
			slowSpeed.Name = "slowSpeed"
			slowSpeed.Value = 0
			slowSpeed.Parent = config
			
			local specialEffect = Instance.new("StringValue")
			specialEffect.Name = "SpecialEffect"
			specialEffect.Value = "Cryo Release"
			specialEffect.Parent = config
		end
	elseif config.TowerLine.Value == "Pirate" then
		if table.find(ownedSkills, "Longer Reach") then
			config.Area.Value += 4
		end
		
		if table.find(ownedSkills, "Ripping Sword") then
			local defensePeircing = Instance.new("NumberValue")
			defensePeircing.Name = "DefensePeircing"
			defensePeircing.Value = 0.5
			defensePeircing.Parent = config
		end
		
		local swingDegree = Instance.new("NumberValue")
		swingDegree.Name = "SwingDegree"
		swingDegree.Value = 180
		swingDegree.Parent = config
		
		if table.find(ownedSkills, "Full Swing") then
			swingDegree.Value = 360
		end
		
		if table.find(ownedSkills, "Experience") then
			local expFunction
			expFunction = info.Wave.Changed:Connect(function()
				if tower then
					if config:FindFirstChild("Money") then config.Money.Value += 1.05 end
					if config:FindFirstChild("HitMoney") then config.HitMoney.Value += 1.05 end
					if config:FindFirstChild("SecondMoney") then config.SecondMoney.Value += 1.05 end
				else
					expFunction:Disonnect()
				end
			end)
		end
		
		if table.find(ownedSkills, "Determination") then
			local damageScale = Instance.new("NumberValue")
			damageScale.Name = "DamageScale"
			damageScale.Value = 0.05
			damageScale.Parent = config
		end
		
		if table.find(ownedSkills, "Bruising") then
			local slow = Instance.new("NumberValue")
			slow.Name = "Slow"
			slow.Value = 1
			slow.Parent = config

			local slowSpeed = Instance.new("NumberValue")
			slowSpeed.Name = "SlowSpeed"
			slowSpeed.Value = 0.5
			slowSpeed.Parent = config
		end
		
		if table.find(ownedSkills, "Bleeding") then
			local tickDamage = Instance.new("NumberValue")
			tickDamage.Name = "TickDamage"
			tickDamage.Value = config.Damage.Value / 10
			tickDamage.Parent = config
			
			local damageTicks = Instance.new("IntValue")
			damageTicks.Name = "DamageTicks"
			damageTicks.Value = 5
			damageTicks.Parent = config
		end
	elseif config.TowerLine.Value == "Turret" then
		if table.find(ownedSkills, "Armor Peircing") then
			local defensePeircing = Instance.new("NumberValue")
			defensePeircing.Name = "DefensePeircing"
			defensePeircing.Value = 0.5
			defensePeircing.Parent = config
		end
		
		local reload = Instance.new("NumberValue")
		reload.Name = "Reload"
		reload.Value = 2
		reload.Parent = config
		
		if table.find(ownedSkills, "Extra Ammo") then
			config.Reload.Value *= 1.25
			config.TotalAmmo.Value = math.round(config.TotalAmmo.Value * 1.5)
			config.Ammo.Value = math.round(config.Ammo.Value * 1.5)
		end
		
		if table.find(ownedSkills, "Sniper") then
			config.ExtraRange.Value += 10
		end
		
		if table.find(ownedSkills, "Peircing Rounds") then
			local peirce = Instance.new("NumberValue")
			peirce.Name = "Peirce"
			peirce.Value = 2
			peirce.Parent = config
		end
		
		if table.find(ownedSkills, "Wind Up") then
			local windup = Instance.new("IntValue")
			windup.Name = "Windup"
			windup.Value = 0
			windup.Parent = config
			
			local currentTarget = Instance.new("ObjectValue")
			currentTarget.Name = "CurrentTarget"
			currentTarget.Value = nil
			currentTarget.Parent = config
			
			local speedIncrease = Instance.new("NumberValue")
			speedIncrease.Name = "SpeedIncrease"
			speedIncrease.Value = 0.98
			speedIncrease.Parent = config
		end
		
		if table.find(ownedSkills, "Deadly Accuracy") then
			local critRate = Instance.new("IntValue")
			critRate.Name = "CritRate"
			critRate.Value = 10
			critRate.Parent = config
			
			local critCounter = Instance.new("IntValue")
			critCounter.Name = "CritCounter"
			critCounter.Value = critRate.Value
			critCounter.Parent = config
			
			local critMultiplier = Instance.new("NumberValue")
			critMultiplier.Name = "CritMultiplier"
			critMultiplier.Value = 5
			critMultiplier.Parent = config
		end
		
		if table.find(ownedSkills, "Armor Obliteration") then
			local defenseDecrease = Instance.new("NumberValue")
			defenseDecrease.Name = "DefenseDecrease"
			defenseDecrease.Value = 0
			defenseDecrease.Parent = config
		end
	elseif config.TowerLine.Value == "Guardian" then
		if table.find(ownedSkills, "Larger Explosives") then
			config.Area.Value += 5
		end
		
		if table.find(ownedSkills, "High Blast Pressure") then
			config.ExtraDamage.Value += 6
		end
		
		if table.find(ownedSkills, "Focused Blast") then
			local directDamage = Instance.new("NumberValue")
			directDamage.Name = "DirectDamage"
			directDamage.Value = config.Damage.Value
			directDamage.Parent = config
		end
		
		if table.find(ownedSkills, "Cluster Spell") then
			local clusterDamage = Instance.new("NumberValue")
			clusterDamage.Name = "ClusterDamage"
			clusterDamage.Value = config.Damage.Value/4
			clusterDamage.Parent = config
			
			local clusters = Instance.new("IntValue")
			clusters.Name = "Clusters"
			clusters.Value = 4
			clusters.Parent = config
			
			local clusterRange = Instance.new("NumberValue")
			clusterRange.Name = "ClusterRange"
			clusterRange.Value = 20
			clusterRange.Parent = config
			
			local clusterArea = Instance.new("NumberValue")
			clusterArea.Name = "ClusterArea"
			clusterArea.Value = config.Area.Value/2
			clusterArea.Parent = config
		end
		
		if table.find(ownedSkills, "Crippling Clusters") then
			local permaSlow = Instance.new("NumberValue")
			permaSlow.Name = "Slow"
			permaSlow.Value = 1000
			permaSlow.Parent = config
			
			local slowSpeed = Instance.new("NumberValue")
			slowSpeed.Name = "SlowSpeed"
			slowSpeed.Value = 0.9
			slowSpeed.Parent = config
		end
		
		if table.find(ownedSkills, "Ring of Debris") then
			local debrisDamage = Instance.new("NumberValue")
			debrisDamage.Name = "DebrisDamage"
			debrisDamage.Value = config.Damage.Value/5
			debrisDamage.Parent = config

			local debris = Instance.new("IntValue")
			debris.Name = "Debris"
			debris.Value = 10
			debris.Parent = config

			local debrisRange = Instance.new("NumberValue")
			debrisRange.Name = "DebrisRange"
			debrisRange.Value = 30
			debrisRange.Parent = config
		end
		
		if table.find(ownedSkills, "Shockwave") then
			local slow = Instance.new("NumberValue")
			slow.Name = "Slow"
			slow.Value = 2
			slow.Parent = config
			
			local slowSpeed = Instance.new("NumberValue")
			slowSpeed.Name = "SlowSpeed"
			slowSpeed.Value = 0
			slowSpeed.Parent = config
		end
	elseif config.TowerLine.Value == "Overcharge" then
		if table.find(ownedSkills, "Concentrated Energy") then
			if config:FindFirstChild("DamageCap") then
				config.DamageCap.Value = math.round(config.DamageCap.Value * 1.25)
			end
			
			config.ExtraDamage.Value += config.Damage.Value * 0.25
		end
		
		if table.find(ownedSkills, "Cheaper Materials") then
			config.Owner.Value.Gold.Value += config.Price.Value * 0.2
		end
		
		if table.find(ownedSkills, "Advanced Sight") then
			config.Hidden.Value = true
			config.ExtraRange.Value += 5
		end
		
		if table.find(ownedSkills, "Electric Energy") then
			local pulseDelay = Instance.new("NumberValue")
			pulseDelay.Name = "PulseDelay"
			pulseDelay.Value = 1
			pulseDelay.Parent = config
			
			local pulseMultiplier = Instance.new("NumberValue")
			pulseMultiplier.Name = "PulseMultiplier"
			pulseMultiplier.Value = 0.5
			pulseMultiplier.Parent = config
			
			local pulseArea = Instance.new("NumberValue")
			pulseArea.Name = "PulseArea"
			pulseArea.Value = 5
			pulseArea.Parent = config
		end
		
		if table.find(ownedSkills, "Ricochet") then
			local ricochetRange = Instance.new("NumberValue")
			ricochetRange.Name = "RicochetRange"
			ricochetRange.Value = 10
			ricochetRange.Parent = config
			
			local ricochetMultiplier = Instance.new("NumberValue")
			ricochetMultiplier.Name = "RicochetMultiplier"
			ricochetMultiplier.Value = 0.75
			ricochetMultiplier.Parent = config
		end
		
		if table.find(ownedSkills, "Percision Fire") then
			local multiplier = 1
			if config.Cooldown.Value < 2 then
				multiplier = 10
			elseif config.Cooldown.Value < 1 then
				multiplier = 200
			end
			
			local critRate = Instance.new("IntValue")
			critRate.Name = "CritRate"
			critRate.Value = 3 * multiplier
			critRate.Parent = config

			local critCounter = Instance.new("IntValue")
			critCounter.Name = "CritCounter"
			critCounter.Value = critRate.Value
			critCounter.Parent = config
			
			local critMultiplier = Instance.new("NumberValue")
			critMultiplier.Name = "CritMultiplier"
			critMultiplier.Value = 2 * multiplier
			critMultiplier.Parent = config
		end
		
		if table.find(ownedSkills, "Shredder") then
			local permaDamageIncrease = Instance.new("NumberValue")
			permaDamageIncrease.Name = "PermaDamageIncrease"
			permaDamageIncrease.Value = 0.0001
			permaDamageIncrease.Parent = config
			
			local permaDamageMultiplier = Instance.new("NumberValue")
			permaDamageMultiplier.Name = "PermaDamageMultiplier"
			permaDamageMultiplier.Value = 0.1
			permaDamageMultiplier.Parent = config
		end
	elseif config.TowerLine.Value == "Wastelander" then
		if table.find(ownedSkills, "Strong Winds") then
			config.Area.Value *= 1.25
		end
		
		if table.find(ownedSkills, "Frozen Spikes") then
			config.ExtraDamage.Value += config.Damage.Value
		end
		
		if table.find(ownedSkills, "Freezing Cold") then
			config.CooldownMultiplier.Value *= 0.8
		end
		
		if table.find(ownedSkills, "Crippling Cold") then
			local slowSpeed = Instance.new("NumberValue")
			slowSpeed.Name = "ReSlowSpeed"
			slowSpeed.Value = 0.95
			slowSpeed.Parent = config
			
			local slow = Instance.new("NumberValue")
			slow.Name = "ReSlow"
			slow.Value = 1000
			slow.Parent = config
		end
		
		if table.find(ownedSkills, "Zero Kelvin") then
			config.ReSlowSpeed.Value = 0.9
			config.Slow.Value *= 1.25
		end
		
		if table.find(ownedSkills, "Double Gust") then
			local gustTime = Instance.new("NumberValue")
			gustTime.Name = "GustTime"
			gustTime.Value = 0.2
			gustTime.Parent = config
			
			local shouldGust = Instance.new("BoolValue")
			shouldGust.Name = "ShouldGust"
			shouldGust.Value = false
			shouldGust.Parent = config
		end
		
		if table.find(ownedSkills, "Brittle Ice") then
			local defenseDecrease = Instance.new("IntValue")
			defenseDecrease.Name = "SlowDefenseDecrease"
			defenseDecrease.Value = 5
			defenseDecrease.Parent = config
		end
	elseif config.TowerLine.Value == "Bomber" or config.TowerLine.Value == "FlameGunner" or config.TowerLine.Value == "PyroMage" then
		local towerType = Instance.new("BoolValue")
		towerType.Name = "Hero"
		towerType.Value = true
		towerType.Parent = config
		
		for i = 1, 3 do
			if config:FindFirstChild("Ability"..i) then
				local timer = Instance.new("IntValue")
				timer.Name = "Ability"..i.."Timer"
				timer.Value = 0
				timer.Parent = config

				local tickFunction
				local nextStep = tick() + 1

				tickFunction = RunService.Heartbeat:Connect(function()
					if not tower or not tower.Parent then tickFunction:Disconnect() end

					if tick() >= nextStep then
						nextStep += 1

						if timer.Value > 0 then
							timer.Value -= 1
						end
					end
				end)
			end
		end
	end
end

--place towers on the map (called from client)
function Tower.Spawn(player, name, cframe, previous)
	local allowedToSpawn = Tower.CheckSpawn(player, name, previous)
	
	if allowedToSpawn then
		local newTower = ReplicatedStorage.Towers:FindFirstChild(name, true):Clone()
		local oldMode = nil
		
		if previous then
			oldMode = previous.Config.Target.Value
			
			if previous.Config.TowerLine.Value == "General" or previous.Config.TowerLine.Value == "Thrower" then
				for i, unit in pairs(workspace.Units:GetChildren()) do
					if unit.Config.Owner.Value == previous then
						unit.Config.Owner.Value = newTower
					end
				end
			end
			
			previous:Destroy()
		else
			player.placedTowers.Value += 1
		end
		
		local config = newTower:WaitForChild("Config")
		
		if config:FindFirstChild("Upgrade") then
			local upgradeConstant = Instance.new("ObjectValue")
			upgradeConstant.Name = "UpgradeConstant"
			upgradeConstant.Value = config.Upgrade.Value
			upgradeConstant.Parent = config
		end
		
		local stunValue = Instance.new("NumberValue")
		stunValue.Name = "Stun"
		stunValue.Value = 0
		stunValue.Parent = config
		
		local nextStep = tick() + 0.1
		local unstunFunction
		
		unstunFunction = RunService.Heartbeat:Connect(function()
			if not newTower then unstunFunction:Disconnect() end
			
			if tick() >= nextStep then
				nextStep = nextStep + 0.1
				
				if stunValue.Value >= 0.1 then
					stunValue.Value -= 0.1
					
					if stunValue.Value < 0 then
						stunValue.Value = 0
					end
				end
			end
		end)
		
		local extraDamage = Instance.new("NumberValue")
		extraDamage.Name = "ExtraDamage"
		extraDamage.Value = 0
		extraDamage.Parent = config
		
		local extraRange = Instance.new("NumberValue")
		extraRange.Name = "ExtraRange"
		extraRange.Value = 0
		extraRange.Parent = config
		
		local cooldownMultiplier = Instance.new("NumberValue")
		cooldownMultiplier.Name = "CooldownMultiplier"
		cooldownMultiplier.Value = 1
		cooldownMultiplier.Parent = config
		
		local ownerValue = Instance.new("ObjectValue")
		ownerValue.Name = "Owner"
		ownerValue.Value = player
		ownerValue.Parent = config
		
		local damageValue = Instance.new("IntValue")
		damageValue.Name = "TotalDamage"
		damageValue.Parent = config
		
		if oldMode and config:FindFirstChild("Target") then
			config.Target.Value = oldMode
		end
		
		newTower.Humanoid.HipHeight -= 2
		newTower.PrimaryPart.CFrame = cframe
		newTower.Parent = workspace.Towers
		newTower.PrimaryPart:SetNetworkOwner(nil)
		
		local bodyGyro = Instance.new("BodyGyro")
		bodyGyro.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
		bodyGyro.D = 0
		bodyGyro.CFrame = newTower.PrimaryPart.CFrame
		bodyGyro.Parent = newTower.PrimaryPart
		
		if config.TowerLine.Value == "Attack Base" then
			local cframe
			
			if config:FindFirstChild("Dual") then
				cframe = newTower.Rotate2.Main2.CFrame
				newTower.Rotate2.Main2.Anchored = true
				newTower.Stand2.WeldConstraint:Destroy()
				newTower.Rotate2.Main2.CFrame = cframe
			end
			
			if newTower.Name == "Attack Base" then
				cframe = newTower.Origin.CFrame
			else
				cframe = newTower.Rotate.Main.CFrame
			end
			
			newTower.Rotate.Main.Anchored = true
			newTower.Stand.WeldConstraint:Destroy()
			newTower.Rotate.Main.CFrame = cframe
		end
		
		for i, object in ipairs(newTower:GetDescendants()) do
			if object:IsA("BasePart") then
				object.CollisionGroup = "Tower"
			end
		end
		
		if config:FindFirstChild("Price") then player.Gold.Value -= config.Price.Value end
		
		ApplySkills(player, newTower)
		
		if config.TowerLine.Value == "Pirate" or config.TowerLine.Value == "Earthen" then
			coroutine.wrap(Tower.Attack)(newTower, player, 1)
		else
			coroutine.wrap(Tower.Attack)(newTower, player)
		end
		if config:FindFirstChild("SecondAttack") then
			coroutine.wrap(SecondAttack)(newTower, player)
		end
		if config:FindFirstChild("ThirdAttack") then
			coroutine.wrap(ThirdAttack)(newTower, player)
		end
		
		return newTower
	else
		warn("Cannot spawn tower")
		
		return false
	end
end

spawnTowerFunction.OnServerInvoke = Tower.Spawn

--check if you are able to place/upgrade a tower (called from client)
function Tower.CheckSpawn(player, name, previous)
	local tower = ReplicatedStorage.Towers:FindFirstChild(name, true)
	local config = tower.Config
	
	if tower then
		if not previous and config:FindFirstChild("EXP") then
			return true
		elseif tower.Config:FindFirstChild("EXP") then
			local totalDamage = 0
			for i, tower2 in pairs(workspace.Towers:GetChildren()) do
				if tower2.Config:FindFirstChild("Hero") and tower2.Config.Owner.Value == previous.Config.Owner.Value then
					totalDamage += tower2.Config.TotalDamage.Value
				end
			end
			
			--if config.EXP.Value <= totalDamage / 10 then
			if true then
				return true
			else
				info.Message.Value = player.Name.." has not gained enough EXP"
				task.wait(2)
				info.Message.Value = ""
			end
		elseif config.Price.Value <= player.Gold.Value then
			if previous or player.placedTowers.Value < maxTowers then
				return true
			else
				info.Message.Value = player.Name.." has reached the tower limit"
				task.wait(2)
				info.Message.Value = ""
			end
		else
			info.Message.Value = player.Name.." does not have enough cash"
			task.wait(2)
			info.Message.Value = ""
		end
	else
		warn("That tower does not exist")
	end
	return false
end

requestTowerFunction.OnServerInvoke = Tower.CheckSpawn

--activates abilities for a tower (called from client)
function Tower.Ability(player, tower, ability, number)
	local config = tower.Config
	
	config["Ability"..number.."Timer"].Value = config["Ability"..number.."Cooldown"].Value
	
	if ability == "Frenzy" then
		config.CooldownMultiplier.Value *= 0.1
		
		task.wait(10)
		
		if not tower or not tower.Parent then return end
		
		config.CooldownMultiplier.Value /= 0.1
	elseif ability == "Max Power" then
		config.ExtraRange.Value += config.Range.Value
		tower.Gun.Attach.Fire.Speed = NumberRange.new(tower.Gun.Attach.Fire.Speed.Max * 3)
		config.ExtraDamage.Value += config.Damage.Value * 2
		
		task.wait(10)
		
		if not tower or not tower.Parent then return end
		
		config.ExtraRange.Value -= config.Range.Value
		tower.Gun.Attach.Fire.Speed = NumberRange.new(tower.Gun.Attach.Fire.Speed.Max / 3)
		config.ExtraDamage.Value -= config.Damage.Value * 2
	elseif ability == "Power Shots" then
		config.Width.Value *= 2
		config.ExtraDamage.Value += config.Damage.Value * 3
		config.CooldownMultiplier.Value *= 1.5
		config.TickDamage.Value *= 4
		
		task.wait(10)
		
		if not tower or not tower.Parent then return end
		
		config.Width.Value /= 2
		config.ExtraDamage.Value -= config.Damage.Value * 3
		config.CooldownMultiplier.Value /= 1.5
		config.TickDamage.Value /= 4
	elseif ability == "Annihilate" then
		local jet = ServerStorage.Effects.Jet:Clone()
		local target = Tower.FindTarget(tower, math.huge, "First", true)
		local randomCFrame = (CFrame.new(target.PrimaryPart.Position) + Vector3.new(0,50,0)) * CFrame.Angles(0, math.random() * 2 * math.pi, 0) * CFrame.new(0, 0, -100)
		
		jet.Parent = currentMap.Effects
		jet.CFrame = randomCFrame
		
		local distance = (jet.Position - target.PrimaryPart.Position).Magnitude
			
		local jetInfo = TweenInfo.new(3)
		local jetGoals = {CFrame = jet.CFrame + (jet.CFrame.LookVector * distance * 2)}
		local jetTween = TweenService:Create(jet, jetInfo, jetGoals)
		jetTween:Play()
		
		Debris:AddItem(jet, 3)
		
		task.wait(1.5)
		
		local hits = AreaOfEffect(target.PrimaryPart.CFrame, 50)
		
		CreateExplosion(tower, 50, target.PrimaryPart.Position)
		
		for i, hit in pairs(hits) do
			HandleDamage(tower, 2500, hit, 1, nil, true)
			DamageOverTime(tower, hit, "Fire", 250, 20)
		end
	end
end

activateAbilityEvent.OnServerEvent:Connect(Tower.Ability)

return Tower
