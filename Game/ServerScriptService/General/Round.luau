local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Players = game:GetService("Players")
local PhysicsService = game:GetService(("PhysicsService"))

local events = ReplicatedStorage:WaitForChild("Events")
local stopAnimEvent = events:WaitForChild("StopAnim")
local animateEvent = events:WaitForChild("Animate")
local voteEvent = events:WaitForChild("VoteForMap")
local vote2Event = events:WaitForChild("VoteForDiff")
local skipPressEvent = events:WaitForChild("SkipPress")
local startGame = events:WaitForChild("StartGame")

local Tower = require(script.Parent.Tower)
local Unit = require(script.Parent.Unit)
local Invader = require(script.Parent.Invader)

local info = workspace:WaitForChild("Info")
local shouldSkip = false
local shouldStart = false
local GameOver = false
local startVote = false
local votes = {}
local currentMap

local round = {}

workspace.Map.ChildAdded:Connect(function(Map)
	currentMap = Map
end)

Players.PlayerAdded:Connect(function(player)
	info.Players.Value += 1
	
	workspace.Units.ChildAdded:Connect(function(unit)
		if unit and unit.Config:FindFirstChild("Damage") then
			task.wait(0.1)
			coroutine.wrap(Unit.Attack)(unit, player)
			
			if unit.Config:FindFirstChild("SecondDamage") then
				coroutine.wrap(Unit.SecondAttack)(unit, player)
			end
		end
	end)
end)

function round.Functions()
	skipPressEvent.OnServerEvent:Connect(function(player)
		info.Message.Value = player.Name.." has skipped"
		info.Skips.Value += 1
		if info.Skips.Value == info.Players.Value then
			shouldSkip = true
			info.Skips.Value = 0
		end
	end)
	
	startGame.OnServerEvent:Connect(function(player, difficulty)
		info.Message.Value = difficulty.." mode has been chosen"
		info.Diffuculty.Value = difficulty
		shouldStart = true
	end)
	
	workspace.Towers.ChildAdded:Connect(function(tower)
		if tower.Config.TowerLine.Value == "Turret" then
			tower.Config.Ammo.Changed:Connect(function()
				if tower.Config.Ammo.Value == 0 then
					task.wait(tower.Config.Reload.Value)
					
					if tower and tower.Parent then	
						if tower.Config:FindFirstChild("CurrentTarget")  then tower.Config.CurrentTarget.Value = tower end
						tower.Config.Ammo.Value = tower.Config.TotalAmmo.Value
					end
				end
			end)
		end
		
		if tower:FindFirstChild("Summons") then
			for i, summon in pairs(tower.Summons:GetChildren()) do
				coroutine.wrap(Unit.Spawning)(tower, summon.Name, summon.SpawnTime.Value)
			end
		end
		
		if tower.Name == "Recruitment" then
			while tower and tower.Parent do
				coroutine.wrap(Tower.SpawnMapUnit)(tower)
				task.wait(10)
			end
		end
		
		if tower.Name == "Carpet Bomb" then
			while tower and tower.Parent do
				coroutine.wrap(Tower.MassBomb)(tower)
				task.wait(10)
			end
		end
	end)
	
	workspace.Invaders.ChildAdded:Connect(function(invader)
		invader.Humanoid.Died:Connect(function()
			for i, player in pairs(Players:GetChildren()) do 
				local cashGain = math.round(invader.Humanoid.MaxHealth / #Players:GetChildren())
				
				if cashGain == 0 then
					cashGain = 1
				end
				
				if invader.Attributes:FindFirstChild("NoCash") and invader.Attributes.NoCash.Value == true then
					player.Gold.Value += 0
				elseif workspace.Info.Wave.Value <= 5 then
					player.Gold.Value += math.round(cashGain * 2)
				elseif workspace.Info.Wave.Value <= 10 then
					player.Gold.Value += math.round(cashGain * 1.5)
				elseif workspace.Info.Wave.Value <= 15 then
					player.Gold.Value += math.round(cashGain * 1.15)
				elseif workspace.Info.Wave.Value <= 20 then
					player.Gold.Value +=  math.round(cashGain * 0.9)
				elseif workspace.Info.Wave.Value <= 25 then
					player.Gold.Value +=  math.round(cashGain * 0.75)
				elseif workspace.Info.Wave.Value <= 30 then
					player.Gold.Value +=  math.round(cashGain * 0.6)
				elseif workspace.Info.Wave.Value <= 35 then
					player.Gold.Value +=  math.round(cashGain * 0.5)
				elseif workspace.Info.Wave.Value <= 40 then
					player.Gold.Value +=  math.round(cashGain * 0.4)
				end
			end
		end)
		
		if invader.Name == "Megalodon" then
			invader.Humanoid.HealthChanged:Connect(function()
				if invader.Humanoid.Health > 6000 then
					invader.Humanoid.WalkSpeed = 2
				elseif invader.Humanoid.Health > 4000 then
					invader.Humanoid.WalkSpeed = 3
				elseif invader.Humanoid.Health > 2000 then
					invader.Humanoid.WalkSpeed = 4
				end
			end)
		end
		
		if invader:FindFirstChild("Summons") then
			while invader and invader.Parent do
				task.wait(invader.Summons.Summon.SpawnTime.Value)

				if invader and invader.Parent then
					Invader.Spawn(invader.Summons.Summon.Value, 1, map, 1, invader)
				end
			end
		end
		
		if invader.Name == "Pollution" or invader.Name == "Toxic Waste" then
			while true do
				if invader.Name == "Pollution" then
					wait(0.2)
				else 
					wait(0.15)
				end
				if invader and invader.Parent then
					if invader.Humanoid.Health ~= invader.Humanoid.MaxHealth then
						invader.Humanoid.Health += 1
					end
				end
			end
		end
		
		if invader.Name == "Storm Reaper" then
			round.Random(invader)
		end
	end)
	
	repeat
		task.wait(1)
	until shouldStart == true
	
	task.wait(2)
	
	for i=10, 0, -1 do
		info.Message.Value = "Game starting in..."..i
		task.wait(1)
	end
end
function round.StartGame()
	map.Sound:Play()
	
	for wave = 1, 28, 1 do
		info.Wave.Value = wave
		info.Message.Value = ""
		
		local waveInfoEvent = events.WaveInfoEvent
		
		waveInfoEvent:FireAllClients(wave, info.Diffuculty.Value)
		round.GetWave(wave, map, info.Diffuculty.Value, info)
		
		repeat
			task.wait(1)
		until #workspace.Invaders:GetChildren() == 0 or base.Humanoid.Health <= 0 or shouldSkip
		
		if base.Humanoid.Health <= 0 then
			info.Message.Value = "Game over noob"
			break
		end
		
		if (wave == 20 and info.Diffuculty.Value == "Easy")
			or (wave == 28 and info.Diffuculty.Value == "Normal")
			or (wave == 23 and info.Diffuculty.Value == "Hard") then
			info.Message.Value = "You won!"
			break
		end
		
		info.Skip.Value = false
		info.Skips.Value = 0
		
		if shouldSkip then
			task.wait(3)
		end
		
		shouldSkip = false
		
		local pirates = {}
		for i, tower in pairs(workspace.Towers:GetChildren()) do
			if tower.Config:FindFirstChild("Money") then
				table.insert(pirates, tower)
			end
		end
		
		if wave <= 30 then
			info.Message.Value = "$"..80*wave / #Players:GetChildren().." was awarded to all players"
			
			for i, player in pairs(Players:GetChildren()) do 
				player.Gold.Value += 80*wave / #Players:GetChildren()
			end
		end
		
		task.wait(3)
		
		
		for i, pirate in pairs(pirates) do
			if pirate and pirate.Parent then
				pirate.Config.Owner.Value.Gold.Value += pirate.Config.Money.Value
			else
				table.remove(pirates, i)
			end
		end
		
		task.wait(3)
		
		for i=3, 0, -1 do
			info.Message.Value = "Next wave starting in..."..i
			task.wait(1)
		end
	end
end

function round.LoadMap()
	local votedMap = ToggleVoting()
	local mapFolder = ServerStorage.Maps:FindFirstChild(votedMap)
	
	if not mapFolder then
		mapFolder = ServerStorage.Maps.Island
	end
	
	local newMap = mapFolder:Clone()
	local base = newMap:FindFirstChild("Base")
	
	newMap.Parent = workspace.Map
	workspace.SpawnBox:Destroy()
	
	base.Humanoid.HealthChanged:Connect(function(health)
		if health <= 0 then
			GameOver = true
		end
	end)
	
	return newMap
end
function ToggleVoting()
	local maps = ServerStorage.Maps:GetChildren()
	
	votes = {}
	
	for i, map in ipairs(maps) do
		votes[map.Name] = {}
	end
	
	info.Voting.Value = true
	
	while not startVote do
		task.wait(1)
	end
	
	for i=15, 0, -1 do
		info.Message.Value = "Map voting (" ..i..")"
		task.wait(1)
	end
	
	local winVote = "Island"
	local winScore = 0
	
	for name, map in pairs(votes) do
		if #map > winScore then
			winScore = #map
			winVote = name
		end
	end
	
	info.Voting.Value = false
	
	return winVote
end
function ToggleVoting2()
	local diffs = {"Easy", "Normal", "Hard"}
	
	votes = {}
	
	for i, diff in ipairs(diffs) do
		votes[diff] = {}
	end
	
	info.Voting.Value = true
	
	while not startVote do
		task.wait(1)
	end
	
	for i=15, 0, -1 do
		info.Message.Value = "Difficulty voting (" ..i..")"
		task.wait(1)
	end
	
	local winVote = "Normal"
	local winScore = 0
	
	for name, diff in pairs(votes) do
		if #diff > winScore then
			winScore = #diff
			winVote = name
		end
	end
	
	info.Voting.Value = false
	
	local endVote = events:WaitForChild("EndVote")
	endVote:FireAllClients(winVote)
end
function round.ProcessVote(player, vote)
	for name, mapVotes in pairs(votes) do
		local oldVote = table.find(mapVotes, player.UserId)
		if oldVote then
			table.remove(mapVotes, oldVote)
			break
		end
	end
	
	table.insert(votes[vote], player.UserId)
	
	events:WaitForChild("UpdateVoteCount"):FireAllClients(votes)
end
function round.ProcessVote2(player, vote)
	for name, diffVotes in pairs(votes) do
		local oldVote = table.find(diffVotes, player.UserId)
		
		if oldVote then
			table.remove(diffVotes, oldVote)
			break
		end
	end
	
	table.insert(votes[vote], player.UserId)
	events:WaitForChild("UpdateVoteCount2"):FireAllClients(votes)
end

voteEvent.OnServerEvent:Connect(function(player, vote)
	round.ProcessVote(player, vote)
	startVote = true
end)

vote2Event.OnServerEvent:Connect(function(player, vote)
	round.ProcessVote2(player, vote)
	startVote = true
end)

function round.Random(invader)
	while true do
		wait(5)
		
		if invader and invader:FindFirstChild("Attributes") then
			if invader.Attributes.Speed.Value < 30 then
				stopAnimEvent:FireAllClients(invader, "Walk")
			elseif invader.Attributes.Speed.Value >= 30 then
				stopAnimEvent:FireAllClients(invader, "Run")
			end
			
			local random = math.random(1,3)
			
			if random == 1 then
				invader.Humanoid.WalkSpeed = 0
				animateEvent:FireAllClients(invader, "Pray")
				
				wait(0.5)
				
				if not invader or not invader.Parent then break end
				
				local healthSave = invader.Humanoid.Health
				invader.ForceField.Transparency = 0
				invader.Humanoid.MaxHealth += 250
				invader.Humanoid.Health += 250
				
				wait(0.5)
				
				if not invader or not invader.Parent then break end
				
				if invader.Parent and invader.Attributes.Speed.Value < 30 then
					animateEvent:FireAllClients(invader, "Walk")
				elseif invader.Parent and invader.Attributes.Speed.Value >= 30 then
					animateEvent:FireAllClients(invader, "Run")
				end
				
				invader.Humanoid.WalkSpeed = invader.Attributes.Speed.Value
			elseif random == 2 then
				invader.OuterCloak.Transparency = 0
				
				if invader.Attributes.Hidden.Value == true then
					invader.OuterCloak.Transparency = 0.5
				end
				
				invader.Humanoid.WalkSpeed += 15
				invader.Attributes.Speed.Value += 15
				animateEvent:FireAllClients(invader, "Run")
			elseif random == 3 then
				invader.Humanoid.WalkSpeed = 0
				animateEvent:FireAllClients(invader, "Stealth")
				wait(0.5)
				
				if not invader or not invader.Parent then break end
				
				for i, child in pairs(invader:GetChildren()) do
					if child:IsA("BasePart") or child:IsA("UnionOperation") then
						if child.Transparency ~= 1 then
							child.Transparency = 0.8
						end
					end
				end
				
				invader.Attributes.Hidden.Value = true
				
				wait(0.5)
				
				if not invader or not invader.Parent then break end
				
				if invader.Attributes.Speed.Value < 40 then
					animateEvent:FireAllClients(invader, "Walk")
				elseif invader.Attributes.Speed.Value >= 40 then
					animateEvent:FireAllClients(invader, "Run")
				end
				
				invader.Humanoid.WalkSpeed = invader.Attributes.Speed.Value
			end
		end
	end
end

function round.GetWave(wave, map, mode, info)
	info.GameOver.Changed:Connect(function()
		return
	end)
	
	if mode == "Easy" then
		if wave < 4 then
			Invader.Spawn("Crab", 3*wave, map, 2)
		elseif wave <= 5 and wave >= 4 then
			Invader.Spawn("Crab", 2*wave, map, 1)
			Invader.Spawn("Dolphin", wave, map, 2)
		elseif wave <= 8 and wave >= 6 then
			Invader.Spawn("Turtle", wave-3, map, 2)
			Invader.Spawn("Dolphin", wave, map, 1)
		elseif wave <= 10 and wave >= 9 then
			Invader.Spawn("Octopus", wave-8, map, 2)
			Invader.Spawn("Turtle", wave-3, map, 1)
		elseif wave == 11 then
			Invader.Spawn("Baby Shark", wave-8, map, 1)
		elseif wave <= 13 and wave >= 12 then
			Invader.Spawn("Octopus", wave-10, map, 1)
			Invader.Spawn("Turtle", wave-7, map, 1)
			Invader.Spawn("Baby Shark", wave-10, map, 5)
		elseif wave <= 15 and wave >= 14 then
			Invader.Spawn("Octopus", wave-10, map, 1)
			Invader.Spawn("Dolphin", wave, map, 1)
			Invader.Spawn("Baby Shark", wave-10, map, 2)
			Invader.Spawn("Clam", wave - 13, map, 5)
		elseif wave <= 17 and wave >=16 then
			Invader.Spawn("Octopus", wave-8, map, 1)
			Invader.Spawn("Clam", wave-13, map, 2)		
			Invader.Spawn("Whale", 1, map, 10)
			Invader.Spawn("Baby Shark", wave-8, map, 1)
		elseif wave == 18 then
			Invader.Spawn("Whale", 1, map, 10)
			Invader.Spawn("Seahorse",1 ,map, 5)
			Invader.Spawn("Clam", 5, map, 2, 10)
			Invader.Spawn("Baby Shark", 20, map, 1)
		elseif wave == 19 then
			Invader.Spawn("Crab", 40, map, 0.5)
			Invader.Spawn("Dolphin", 30, map, 0.5)
			Invader.Spawn("Turtle", 20, map, 1)
			Invader.Spawn("Octopus", 20, map, 1)
			Invader.Spawn("Baby Shark", 20, map, 0.5)
			Invader.Spawn("Clam", 10, map, 1)
			Invader.Spawn("Whale", 2, map, 5)
			Invader.Spawn("Seahorse", 1, map, 5)
		elseif wave == 20 then
			Invader.Spawn("Megalodon", 1, map, 20)
			Invader.Spawn("Whale", 2, map, 5)
			Invader.Spawn("Baby Shark", 20, map, 0.5)
			Invader.Spawn("Clam", 10, map, 1)
		end
	elseif mode == "Normal" then
		if wave < 4 then
			Invader.Spawn("Lost", 5*wave, map, 1)
		elseif wave <= 5 and wave >= 4 then
			Invader.Spawn("Lost", 3*wave, map, 1)
			Invader.Spawn("Ghostly Raft", 2*wave, map, 2)
		elseif wave <= 8 and wave >= 6 then
			Invader.Spawn("Diver", wave, map, 2)
			Invader.Spawn("Ghostly Raft", wave+3, map, 1)
		elseif wave <= 10 and wave >= 9 then
			Invader.Spawn("Pirate", wave-8, map, 2)
			Invader.Spawn("Diver", wave, map, 1)
		elseif wave == 11 then
			Invader.Spawn("Storm Spirit", wave-1, map, 1)
		elseif wave <= 13 and wave >= 12 then
			Invader.Spawn("Pirate", wave-9, map, 1)
			Invader.Spawn("Diver", wave-7, map, 1)
			Invader.Spawn("Storm Spirit", wave, map, 0.5)
			Invader.Spawn("Ghostly Ship", wave-11, map, 5)
		elseif wave <= 15 and wave >= 14 then
			Invader.Spawn("Pirate", wave-8, map, 1)
			Invader.Spawn("Storm Spirit", wave, map, 0.5)
			Invader.Spawn("Ghostly Raft", wave, map, 1)
			Invader.Spawn("Ghostly Ship", wave-10, map, 2)
			Invader.Spawn("Clam", wave-12, map, 5)
		elseif wave <= 17 and wave >=16 then
			Invader.Spawn("Pirate", wave, map, 1)
			Invader.Spawn("Clam", wave-11, map, 2)
			Invader.Spawn("Coral", wave - 15, map, 10)
			Invader.Spawn("Storm Spirit", wave*2-10, map, 0.2)
			Invader.Spawn("Ghostly Ship", wave-6, map, 1)
		elseif wave <=19 and wave >=18 then
			Invader.Spawn("Coral", wave - 15, map, 5)
			Invader.Spawn("Clam", 8, map, 2)
			Invader.Spawn("Ghostly Ship", wave, map, 0.5)
		elseif wave == 20 then
			Invader.Spawn("Storm Spirit", 100, map, 0.001)
			Invader.Spawn("Storm Reaper", 7, map, 1)
		elseif wave == 21 then
			Invader.Spawn("Fisherman", 2, map, 5)
			Invader.Spawn("Cultist", 7, map, 1)
		elseif wave >= 22 and wave <=23 then
			Invader.Spawn("Husk", 1, map, 1)
			task.wait(10)
			Invader.Spawn("Fisherman", wave - 20, map, 5)
			Invader.Spawn("Cultist", wave*3 - 57, map, 1)
		elseif wave == 24 then
			Invader.Spawn("Storm Spirit", 100, map, 0.001)
			Invader.Spawn("Storm Reaper", 14, map, 1)
		elseif wave >= 25 and wave <=26 then
			Invader.Spawn("Husk", 2, map, wave-24)
			Invader.Spawn("Fisherman", wave - 22, map, 5)
			Invader.Spawn("Cult Healer", wave - 22, map, 2)
			Invader.Spawn("Cultist", (wave*3) - 63, map, 1)
		elseif wave == 27 then
			Invader.Spawn("Husk", 2, map, 7)
			Invader.Spawn("Fisherman", 5, map, 2)
			Invader.Spawn("Failed Experiment", 3, map, 1)
			Invader.Spawn("Cult Healer", 5, map, 1)
			Invader.Spawn("Cultist", 5, map, 1)
		elseif wave == 28 then
			Invader.Spawn("Husk", 2, map, 5)
			Invader.Spawn("Cult Leader", 3, map, 1)
			wait(5)
			Invader.Spawn("Failed Experiment", 5, map, 1)
			Invader.Spawn("Cult Healer", 5, map, 1)
			Invader.Spawn("Cultist", 5, map, 1)
		end
	elseif mode == "Hard" then
		if wave < 3 then
			Invader.Spawn("LobsterX", 5*wave, map, 1)
		elseif wave <= 4 and wave >= 3 then
			Invader.Spawn("LobsterX", 3*wave, map, 1)
			Invader.Spawn("Molecule", 2*wave, map, 1)
		elseif wave <= 6 and wave >= 5 then
			Invader.Spawn("Diver MK-2", wave, map, 2)
			Invader.Spawn("Molecule", wave+3, map, 0.5)
		elseif wave <= 8 and wave >= 7 then
			Invader.Spawn("Diver MK-2", wave, map, 1)
			Invader.Spawn("LobsterX", wave, map, 0.8)
			Invader.Spawn("Seahorse Rider", wave, map, 0.5)
			Invader.Spawn("Molecule", wave, map, 0.2)
		elseif wave <= 10 and wave >= 9 then
			Invader.Spawn("Polluter", wave-8, map, 2)
			Invader.Spawn("Diver MK-2", wave, map, 1)
		elseif wave == 11 then
			Invader.Spawn("Pollution", wave-1, map, 1)
		elseif wave <= 13 and wave >= 12 then
			Invader.Spawn("Polluter", wave-9, map, 1)
			Invader.Spawn("Pollution", wave, map, 0.5)
			Invader.Spawn("SeagullZ", wave-7, map, 1)
			Invader.Spawn("H20", wave-11, map, 3)
			Invader.Spawn("Molecule", wave, map, 0.1)
		elseif wave <= 15 and wave >= 14 then
			Invader.Spawn("Polluter", wave-8, map, 1)
			Invader.Spawn("Active Polluter", wave-12, map, 5)	
			Invader.Spawn("SeagullZ", wave-4, map, 1)
			Invader.Spawn("H20", wave-10, map, 1.5)
			Invader.Spawn("Molecule", wave, map, 0.1)
		elseif wave <= 17 and wave >=16 then
			Invader.Spawn("Sea Cleaner", wave - 15, map, 10)
			Invader.Spawn("Polluter", wave, map, 1)
			Invader.Spawn("Active Polluter", wave-11, map, 2)
			Invader.Spawn("H20", wave-6, map, 1)
		elseif wave <=19 and wave >=18 then
			Invader.Spawn("Sea Cleaner", wave - 15, map, 5)
			Invader.Spawn("Active Polluter", 8, map, 2)
			Invader.Spawn("SeagullZ", wave, map, 0.5)
			Invader.Spawn("Sea Drone", wave - 15, map, 1)
			Invader.Spawn("H20", wave, map, 0.5)
		elseif wave == 20 then
			Invader.Spawn("Sea Crawler", 1, map, 1)
			task.wait(5)
			Invader.Spawn("Active Polluter", 5, map, 2)
			Invader.Spawn("Sea Drone", 5, map, 1)
		end
	end
	
	info.Skip.Value = true
end

map = round.LoadMap()

local startVote = events:WaitForChild("StartVote")

startVote.OnServerEvent:Connect(function()
	startVote = false
	votes = {}
	ToggleVoting2()
end)

base = map:WaitForChild("Base")
info.GameRunning.Value = true

return round
