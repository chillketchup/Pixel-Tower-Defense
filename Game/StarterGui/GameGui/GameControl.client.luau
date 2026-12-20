local Players = game:GetService("Players")
local player = Players.LocalPlayer
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local modules = ReplicatedStorage:WaitForChild("Modules")
local health = require(modules:WaitForChild("Health"))

local gold = Players.LocalPlayer:WaitForChild("Gold")

local events = ReplicatedStorage:WaitForChild("Events")
local skipPressEvent = events:WaitForChild("SkipPress")
local startGame = events:WaitForChild("StartGame")
local activateAbilityEvent = events:WaitForChild("ActivateAbility")

local functions = ReplicatedStorage:WaitForChild("Functions")
local requestTowerFunction = functions:WaitForChild("RequestTower")
local sellTowerFunction = functions:WaitForChild("SellTower")
local targetTowerFunction = functions:WaitForChild("TargetTower")
local towers = ReplicatedStorage:WaitForChild("Towers")
local spawnTowerFunction = functions:WaitForChild("SpawnTower")
local getDataFunction = functions:WaitForChild("GetData")

local playerData = {}
local restartGameEvent
local camera = workspace.CurrentCamera
local gui = script.Parent
local info = workspace:WaitForChild("Info")

local hoveredInstance = nil
local selectedTower = nil
local towerToSpawn = nil
local canPlace = false
local rotation = 0
local placedTowers = 0
local maxTowers = 100
local playerAmount = 0
local Path1
local Path2
local lastTouch = tick()

local function DisplayEndScreen(status)
	local screen = gui.EndScreen
	local textrandom = math.random(1,2)
	
	if status == "Game over noob" then
		screen.Content.Title.TextColor3 = Color3.new(0.75, 0, 0)
		screen.ImageColor3 = Color3.new(0.3, 0, 0)
		
		if textrandom == 1 then
			screen.Content.Subtitle.Text = "Better luck next time"
		else
			screen.Content.Subtitle.Text = "Try again later"
		end
		
		screen.Content.Title.Text = "Game Over..."
	elseif status == "You won!" then
		screen.Content.Title.TextColor3 = Color3.new(0, 0.75, 0)
		screen.ImageColor3 = Color3.new(0, 0.3, 0)
		
		if textrandom == 1 then
			screen.Content.Subtitle.Text = "You are victorious... for now"
		else
			screen.Content.Subtitle.Text = "We live to fight another day"
		end
		
		screen.Content.Title.Text = "You won!"
	end
	
	local info = workspace.Info
	local gems = workspace.Info.Wave.Value * workspace.Info.Wave.Value - workspace.Info.Wave.Value
	local EXP = math.round(gems/5)
	
	if info.Message.Value == "You won!" then
		gems += 500
	end
	
	screen.Stats.Wave.Text = "Wave: "..workspace.Info.Wave.Value
	screen.Stats.Gems.Text = "Gems Rewarded: ".. gems
	screen.Stats.EXP.Text = "EXP Gained: "..EXP
	screen.Size = UDim2.new(0,0,0,0)
	screen.Visible = true
	
	local tweenStyle = TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0)
	local zoomTween = TweenService:Create(screen, tweenStyle, {Size = UDim2.new(1,0,1,0)})
	zoomTween:Play()
	
	local exitEvent = events:WaitForChild("ExitGame")
	
	screen.Exit.Activated:Connect(function()
		exitEvent:FireServer()
	end)
end

local function SetupGameGui()
	if not info.GameRunning.Value then
		return
	end
	
	gui.Voting.Maps.Visible = false
	gui.Info.Health.Visible = true
	gui.Info.Stats.Visible = true
	gui.Towers.Visible = true
	gui.Voting.Difficulties.Visible = true
	gui.Voting.Title.Text = "Vote For Difficulty"
	
	local vote2Event = events:WaitForChild("VoteForDiff")
	local vote2CountUpdate = events:WaitForChild("UpdateVoteCount2")
	
	for i, button in ipairs(gui.Voting.Difficulties:GetChildren()) do
		if button:IsA("ImageButton") then
			button.Activated:Connect(function()
				vote2Event:FireServer(button.Name)
			end)
		end
	end
	
	vote2CountUpdate.OnClientEvent:Connect(function(diffScores)
		for name, vote2Info in pairs(diffScores) do
			local button = gui.Voting.Difficulties:FindFirstChild(name)
			if button then
				button.Votes.Text = #vote2Info
			end
		end
	end)
	
	local endVote = events:WaitForChild("EndVote")
	
	endVote.OnClientEvent:Connect(function(winVote)
		gui.Voting.Difficulties.Visible = false
		gui.Voting.Title.Visible = false
		startGame:FireServer(winVote)
	end)
	
	local map = workspace.Map:FindFirstChildOfClass("Folder")
	
	if map then
		health.Setup(map:WaitForChild("Base"), gui.Info.Health)
	else
		workspace.Map.ChildAdded:Connect(function(newMap)
			health.Setup(newMap:WaitForChild("Base"), gui.Info.Health)
		end)
	end
	
	workspace.Invaders.ChildAdded:Connect(function(invader)
		health.Setup(invader)
	end)
	
	workspace.Units.ChildAdded:Connect(function(unit)
		if unit:WaitForChild("Humanoid") and unit.Humanoid.WalkSpeed ~= 0 then
			health.Setup(unit)
		end
	end)
	
	events.WaveInfoEvent.OnClientEvent:Connect(function(wave, mode)
		if wave and mode then
			local info = gui.Information
			
			info.Visible = false
			
			if mode == "Easy" then
				if wave == 1 then
					info.Text = "Place a tower near the path to defend against the enemies"
					wait(5)
					info.Text = "Just a few infected crabs incoming, basically any tower can deal with them"
					wait(5)
				end
				if wave == 2 then
					info.Text = "Remember to upgrade your towers when you can"
					wait(5)
					info.Text = "Also remember that not all upgrades are good, and some you should probably not buy"
					wait(5)
				end
				if wave == 3 then
					info.Text = "Some faster enemies coming next wave"
					wait(5)
					info.Text = "Use towers with fast attack speed and good range to counter them"
					wait(5)
				end
				if wave == 5 then
					info.Text = "Large clumps of Turtles are coming soon with high health but slow movement"
					wait(5)
					info.Text = "Explosive or any Area control towers are recommended"
					wait(5)
				end
				if wave == 8 then
					info.Text = "An octopus is coming next wave, there's only one but its quite high health"
					wait(5)
					info.Text = "towers with a lot of range are helpful for these"
					wait(5)
				end
				if wave == 10 then
					info.Text = "I spotted a shark approching us next wave. It moves very fast and has a good amount of health"
					wait(5)
					info.Text = "summoning towers or towers with fast attack speed are good for them"
					wait(5)
				end
				if wave == 13 then
					info.Text = "The clam coming next wave is able to summon pearls to try and redirect fire"
					wait(5)
					info.Text = "Set your towers to target the clam and not the pearls"
					wait(5)
					info.Text = "The summons can't do any damage to your base so just ignore them"
					wait(5)
				end
				if wave == 15 then
					info.Text = "That whale coming next wave could be a problem"
					wait(5)
					info.Text = "Summoning towers like the general or towers with a lot of range like the overcharge are needed"
					wait(5)
				end
				if wave == 17 then
					info.Text = "Some seahorses are approching us next wave"
					wait(5)
					info.Text = "They're not stronger than whales, but they are definatly faster"
					wait(5)
				end
				if wave == 19 then
					info.Text = "Something huge is coming next wave"
					wait(5)
					info.Text = "The next wave is going to be the last. Good Luck!"
					wait(5)
				end
				if wave == 20 then
					info.Text = "The Megalodon boss is here!"
					wait(5)
					info.Text = "It starts moving faster when it gets to a low amount of health"
					wait(5)
					info.Text = "You will need towers with range and good single target dps to deal with it"
					wait(5)
					info.Text = "This is the last wave, so move towers to the back when they get out of range"
					wait(5)
				end
			elseif mode == "Normal" then
				if wave == 1 then
					info.Text = "Place a tower near the path to defend against the enemies"
					wait(5)
					info.Text = "This is going to be harder than easy mode, so I hope you have a few towers by now"
					wait(5)
				elseif wave == 2 then
					info.Text = "Remember to upgrade your towers when you can"
					wait(5)
					info.Text = "Also remember that not all upgrades are good, and some you should probably not buy"
					wait(5)
				elseif wave == 3 then
					info.Text = "Rafts will come at blazing speeds next wave"
					wait(5)
					info.Text = "Use towers with fast attack speed and good range to counter them"
					wait(5)
				elseif wave == 4 then
					info.Text = "This is normal mode, so there will be hidden enemies"
					wait(5)
					info.Text = "I'll tell you when they come, but invest in hidden detection just in case"
					wait(5)
				elseif wave == 5 then
					info.Text = "Large clumps of Divers are coming soon with high health but slow movement"
					wait(5)
					info.Text = "They also have defence, which reduces damage dealt to them by the number shown on the sheild icon"
					wait(5)
					info.Text = "So use attacks which deal high damage or use explosives"
				elseif wave == 8 then
					info.Text = "Thats a pirate coming next wave"
					wait(5)
					info.Text = "towers with a lot of range are helpful for these"
					wait(5)
					info.Text = "Theres also a tower called the pirate you get for beating this"
				elseif wave == 10 then
					info.Text = "Hidden enemies are coming"
					wait(5)
					info.Text = "Be careful because not all towers can target them"
					wait(5)
				elseif wave == 11 then
					info.Text = "Some more of those fast enemies coming next wave"
					wait(5)
					info.Text = "They're not really strong, but they are extremely fast and annoying"
					wait(5)
					info.Text = "Tower that attack fast are reccomended"
					wait(5)
				elseif wave == 13 then
					info.Text = "Remember those clams from easy mode?"
					wait(5)
					info.Text = "They're back again next wave to summon more pearls against us"
					wait(5)
					info.Text = "Remember pearls don't damage the base so just ignore then"
					wait(5)
				elseif wave == 15 then
					info.Text = "There's a huge tank coming next wave"
					wait(5)
					info.Text = "It has good defense and high health, use high damage towers with large range to deal with them"
					wait(5)
				elseif wave == 17 then
					info.Text = "the next two waves will be a bit of a break for you"
					wait(5)
					info.Text = "There are extremely dangerous and fast hidden enemies with multiple abilities on wave 20"
					wait(5)
					info.Text = "prepare your defenses accordingly"
					wait(5)
				elseif wave == 19 then
					info.Text = "The storm reapers are here soon"
					wait(5)
					info.Text = "they have multiple abilities and can quickly speed past your defenses"
					wait(5)
				elseif wave == 20 then
					info.Text = "It seems the invaders have switched up their strategy a bit"
					wait(5)
					info.Text = "They're sending cultists to stun our towers and fishermen to move them around"
					wait(5)
				elseif wave == 21 then
					info.Text = "Even with the cult's magic I never imagined something like this would be possible"
					wait(5)
					info.Text = "When a husk is in range, a tower is unable to target anything else. They dont even give gold on death"
					wait(5)
				elseif wave == 24 then
					info.Text = "Cult healers are coming in the next wave"
					wait(5)
					info.Text = "The cult healer is able to regenerate all nearby enemies by 500 health every 5 seconds"
					wait(5)
				elseif wave == 26 then
					info.Text = "Quick, get some high firerate towers!"
					wait(5)
					info.Text = "Failed Experiments coming. They've mutated to take only 1 damage from any attack and they are immume to units"
					wait(5)
				elseif wave == 27 then
					info.Text = "The leader of the cult is coming next wave"
					wait(5)
					info.Text = "Hopefully you haven't put all your eggs in one basket"
					wait(5)
					info.Text = "The cult leader will assist you in selling your towers"
					wait(5)
				end
			elseif mode == "Hard" then
				if wave == 1 then
					info.Text = "This is going to be extremely difficult"
					wait(5)
					info.Text = "I've recently tested it and it is possible, but extremely difficult and requires almost all towers"
					wait(5)
				elseif wave == 2 then
					info.Text = "I expect you to be experienced enough in the game"	
					wait(5)
					info.Text = "Therefore I will not give you any tips but I will tell you what is coming"
					wait(5)
				elseif wave == 3 then
					info.Text = "Molecules incoming next wave. They're stupidly fast but only have 3 hp"
					wait(5)
				elseif wave == 4 then
					info.Text = "Large groups of Diver MK2's are coming next wave. They are very tanky with a lot of defense but not very fast"
					wait(5)
				elseif wave == 6 then
					info.Text = "The next two waves will be very difficult"
					wait(5)
					info.Text = "The Divers have increased in number and brough moderately fast seahorse riders with them"
					wait(5)
				elseif wave == 8 then
					info.Text = "A tank with high defense and HP is coming next wave. Its on its own but its quite powerful"
					wait(5)
				elseif wave == 10 then
					info.Text = "Hidden enemies are approching us next wave. They have low health and speed but will constantly heal"
					wait(5)
				elseif wave == 11 then
					info.Text = "Flying seagulls are coming next wave. Even less towers are able to target them compared to hiddens"
					wait(5)
					info.Text = "There are also super fast enemies coming. The next two waves are going to be very hard"
					wait(5)
				elseif wave == 13 then
					info.Text = "Summoners are approching next wave. They summon toxic wastes that aren't too strong but heal constantly"
					wait(5)
					info.Text = "The summoned enemies don't damage the base, but the summoners do"
					wait(5)
				elseif wave == 15 then
					info.Text = "Extremely Tanky enemies come next wave, They have a ton of health and defense"
					wait(5)
				elseif wave == 17 then
					info.Text = "More flying enemies are coming next wave. They are fast, strong and have absurd amounts of defense"
					wait(5)
				elseif wave == 19 then
					info.Text = "An enemy with extreme amounts of health and defense is coming next wave. Its classified as a miniboss"
					wait(5)
				elseif wave == 20 then
					info.Text = "This isn't the final enemy, more enemies are coming next wave"
					wait(5)
					info.Text = "One of those enemies is the Charger, which takes one damage from almost all attacks"
					wait(5)
					info.Text = "There is also the null and entity, hidden and flying respectively, with high health and defense"
					wait(5)
				elseif wave == 21 then
					info.Text = "Medics are coming next wave"
					wait(5)
					info.Text = "They don't look impressive but they can heal themselves at an absurd rate"
					wait(5)
				elseif wave == 22 then
					info.Text = "The storm reapers are back for revenge next wave"
					wait(5)
					info.Text = "They're as dangerous as ever, but you should have enough defense at this point"
					wait(5)
				elseif wave == 23 then
					info.Text = "Last wave of hard mode for now"
					wait(5)
					info.Text = "If you've made it this far, thanks for playing and congradulations"
					wait(5)
				end
			end
			
			info.Visible = false
		end
	end)
	
	info.Skip.Changed:Connect(function(change)
		gui.Check.Visible = change
		gui.Cross.Visible = change
		gui.Skip.Visible = change
	end)
	
	gui.Check.Activated:Connect(function()
		skipPressEvent:FireServer(player)
		info.Message.Value = player.Name.." has skipped"
		info.Skips.Value += 1
		info.Skip.Value = false
		
		if info.Skips.Value == info.Players.Value then
			info.Skip.Value = false
			info.Skips.Value = 0
		end
	end)
	
	gui.Cross.Activated:Connect(function()
		info.Skip.Value = false
	end)
	
	info.Wave.Changed:Connect(function(change)
		gui.Info.Stats.Wave.Text = "Wave: "..change
	end)
	
	gold.Changed:Connect(function(change)
		gui.Info.Stats.Gold.Text = "$"..gold.Value
	end)
end

gui.Info.Stats.Gold.Text = "$"..gold.Value

local function MouseRaycast(model)
	local mousePosition = UserInputService:GetMouseLocation()
	local mouseRay = camera:ViewportPointToRay(mousePosition.X, mousePosition.Y)
	local raycastParams = RaycastParams.new()
	local blacklist = camera:GetChildren()
	
	table.insert(blacklist, model)
	raycastParams.FilterType = Enum.RaycastFilterType.Blacklist
	raycastParams.FilterDescendantsInstances = blacklist
	
	local raycastResult = workspace:Raycast(mouseRay.Origin, mouseRay.Direction*1000, raycastParams)
	
	return raycastResult
end

local function CreateRangeCircle(tower, placeholder, second, third)
	if not tower:FindFirstChild("Config") then
		return
	end
	
	local range = tower.Config.Range.Value
	local offset = CFrame.new(0, info.MapHeight.Value-tower.HumanoidRootPart.CFrame.Y-0.2, 0)
	local p = Instance.new("Part")
	
	p.Name = "Range"
	p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.Neon
	p.Transparency = 0.7
	p.Size = Vector3.new(0.1, range * 2, range * 2)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.Color = Color3.new(0, 0.8, 0.8)
	
	if second then
		p.Size = Vector3.new(0.1, tower.Config.SecondRange.Value * 2, tower.Config.SecondRange.Value * 2)
		p.Color = Color3.new(0.8, 0.2, 0.2)
	end
	
	if third then
		p.Size = Vector3.new(0.1, tower.Config.ThirdRange.Value * 2, tower.Config.ThirdRange.Value * 2)
		p.Color = Color3.new(0.4, 0.8, 0.4)
	end
	
	p.CFrame = CFrame.new(tower.PrimaryPart.CFrame.X, tower.PrimaryPart.CFrame.Y, tower.PrimaryPart.CFrame.Z) * offset * CFrame.Angles(0, 0, math.rad(90))
	
	if placeholder then
		local weld = Instance.new("WeldConstraint")
		
		p.Anchored = false
		weld.Part0 = p
		weld.Part1 = tower.PrimaryPart
		weld.Parent = p
		p.Parent = tower
	else
		p.Anchored = true
		p.Parent = workspace.Camera
	end
end

local function RemovePlaceholderTower()
	if towerToSpawn then
		towerToSpawn:Destroy()
		towerToSpawn = nil
		rotation = 0
		gui.Controls.Visible = false
	end
end

local function AddPlaceholderTower(name)
	local towerExists = towers:FindFirstChild(name)
	
	if towerExists then
		RemovePlaceholderTower()
		towerToSpawn = towerExists:Clone()
		towerToSpawn.Parent = workspace
		CreateRangeCircle(towerToSpawn, true)
		
		for i, object in ipairs(towerToSpawn:GetDescendants()) do
			if object:IsA("BasePart") then
				object.CollisionGroup = "Tower"
			end
		end
		
		gui.Controls.Visible = true
	end
end

local function ColorPlaceholderTower(color)
	local object = towerToSpawn:FindFirstChild("Range")
	
	object.Color = color
end

local function SetupTowerButtons()
	gui.Info.Message.Visible = true
	gui.Voting.Visible = true
	gui.Title.Text = "Towers: ".. placedTowers.."/"..maxTowers
	playerData = getDataFunction:InvokeServer()

	for i, towerName in pairs(playerData.SelectedTowers) do
		local tower = towers:FindFirstChild(towerName)

		if tower then
			local button = gui.Towers.Template:Clone()
			local config = tower:WaitForChild("Config")

			button.Name = tower.Name
			button.Image = config.Image.Texture
			button.Visible = true
			button.LayoutOrder = config.Price.Value
			button.Price.Text = "$"..config.Price.Value
			button.Parent = gui.Towers

			button.Activated:Connect(function()
				local allowedToSpawn = requestTowerFunction:InvokeServer(tower.Name)

				if allowedToSpawn then
					AddPlaceholderTower(tower.Name)
				end
			end)
		end
	end
end

local function toggleTowerInfo()
	workspace.Camera:ClearAllChildren()
	gui.Title.Text = "Towers: ".. placedTowers.."/"..maxTowers
	
	local selection = gui.Selection
	local path = gui.Path
	
	if selectedTower and selectedTower:FindFirstChild("Config") then
		local config = selectedTower.Config
		
		CreateRangeCircle(selectedTower)
		
		if config:FindFirstChild("SecondRange") then
			CreateRangeCircle(selectedTower, nil, true)
		end
		
		if config:FindFirstChild("ThirdRange") then
			CreateRangeCircle(selectedTower, nil, false, true)
		end
		
		for i = 1, 2 do
			if selection.Abilities:FindFirstChild("Ability"..i) then
				selection.Abilities["Ability"..i]:Destroy()
			end
			
			if config:FindFirstChild("Ability"..i) then
				local ability = selection.Abilities.Template:Clone()
				ability.Name = "Ability"..i
				ability.Parent = selection.Abilities
				ability.Image = config["Ability"..i.."Image"].Value
				ability.HoverImage = config["Ability"..i.."Image"].Value
				ability.Visible = true
				
				if config["Ability"..i.."Timer"].Value > 0 then
					ability.ImageColor3 = Color3.new(0.5,0.5,0.5)
					ability.Timer.Visible = true
					ability.Timer.Text = config["Ability"..i.."Timer"].Value
				else
					ability.ImageColor3 = Color3.new(1,1,1)
					ability.Timer.Visible = false
				end
				
				local updateFunction
				updateFunction = config["Ability"..i.."Timer"].Changed:Connect(function()
					if not ability or not ability.Parent then updateFunction:Disconnect() return end
					if not ability.Timer then updateFunction:Disconnect() return end
					
					if config["Ability"..i.."Timer"].Value > 0 then
						ability.BackgroundColor3 = Color3.new(0.3,0.3,0.3)
						ability.Timer.Visible = true
						ability.Timer.Text = config["Ability"..i.."Timer"].Value
					else
						ability.BackgroundColor3 = Color3.new(0.7,0.7,0.7)
						ability.Timer.Visible = false
					end
				end)

				ability.Activated:Connect(function()
					if config["Ability"..i.."Timer"].Value <= 0 then
						if config:FindFirstChild("Hero") and config["Ability"..i].Value ~= "Annihilate" then
							for j, tower in pairs(workspace.Towers:GetChildren()) do
								if tower:FindFirstChild("Hero") and tower.Config.Owner.Value == config.Owner.Value and tower ~= selectedTower then
									activateAbilityEvent:FireServer(tower, tower.Config["Ability"..i].Value, i)
								end
							end
						end
						
						activateAbilityEvent:FireServer(selectedTower, config["Ability"..i].Value, i)
					end
				end)
			end
		end
		
		selection.Visible = true
		selection.Lock.Visible = false
		
		local config = config
		
		if config:FindFirstChild("Upgrade2") and config.PathPicked.Value == false then
			selection.Lock.Visible = true
			path.Visible = true
			path.Path1.Text = config.Path1.Value
			path.Path2.Text = config.Path2.Value
			path.CurrentPath.Text = "Current: None"
			
			path.Path1.Activated:Connect(function()
				path.CurrentPath.Text = "Current: "..path.Path1.Text.." (Path 1)"
				config.PathPicked.Value = true
				
				toggleTowerInfo()
				wait(1)
				
				path.Visible = false
			end)
			
			path.Path2.Activated:Connect(function()
				local Upgrade1 = config.Upgrade.Value
				local Upgrade2 = config.Upgrade2.Value
				
				if Upgrade1 == config.UpgradeConstant.Value then
					config.Upgrade.Value = Upgrade2
					config.Upgrade2.Value = Upgrade1
				end
				
				path.CurrentPath.Text = "Current: "..path.Path2.Text.." (Path 2)"
				config.PathPicked.Value = true
				
				toggleTowerInfo()
				wait(1)
				
				path.Visible = false
			end)
		end
		selection.Action.Sell.Title.Text = "Sell $"..config.TotalPrice.Value / 2
		selection.Action.Target.Title.Text = "Target: "..config.Target.Value
		selection.Stats.Damage.Value.Text = config.Damage.Value
		selection.Stats.Range.Value.Text = config.Range.Value
		selection.Stats.Cooldown.Value.Text = config.Cooldown.Value
		selection.Title.TowerName.Text = selectedTower.Name
		selection.Title.TowerImage.Image = config.Image.Texture
		selection.Title.OwnerName.Text = config.Owner.Value.Name.."'s"
		
		if config:FindFirstChild("Upgrade") then
			selection.Upgrade.Visible = true
			
			local range = selection.Upgrade.Scroll.Range
			local damage = selection.Upgrade.Scroll.Damage
			local cooldown = selection.Upgrade.Scroll.Cooldown
			local info = selection.Upgrade.Scroll.Info
			local info2 = selection.Upgrade.Scroll.Info2
			local info3 = selection.Upgrade.Scroll.Info3
			
			if config.Range.Value ~= config.Upgrade.Value.Config.Range.Value then
				range.LayoutOrder = 1
				range.Visible = true
				range.Value.Text = config.Range.Value.." -> "..config.Upgrade.Value.Config.Range.Value
			else
				range.LayoutOrder = 10
				range.Visible = false
			end
			
			if config.Damage.Value ~= config.Upgrade.Value.Config.Damage.Value then
				damage.LayoutOrder = 2
				damage.Visible = true
				damage.Value.Text = config.Damage.Value.." -> "..config.Upgrade.Value.Config.Damage.Value
			else
				damage.LayoutOrder = 10
				damage.Visible = false
			end
			
			if config.Cooldown.Value ~= config.Upgrade.Value.Config.Cooldown.Value then
				cooldown.LayoutOrder = 3
				cooldown.Visible = true
				cooldown.Value.Text = config.Cooldown.Value.." -> "..config.Upgrade.Value.Config.Cooldown.Value
			else
				cooldown.LayoutOrder = 10
				cooldown.Visible = false
			end
			
			if config.Upgrade.Value.Config:FindFirstChild("Info") then
				info.LayoutOrder = 4
				info.Visible = true
				info.Value.Text = config.Upgrade.Value.Config.Info.Value
			else
				info.LayoutOrder = 10
				info.Visible = false
			end
			
			if config.Upgrade.Value.Config:FindFirstChild("Info2") then
				info2.LayoutOrder = 5
				info2.Visible = true
				info2.Value.Text = config.Upgrade.Value.Config.Info2.Value
			else
				info2.LayoutOrder = 10
				info2.Visible = false
			end
			
			if config.Upgrade.Value.Config:FindFirstChild("Info3") then
				info3.LayoutOrder = 6
				info3.Visible = true
				info3.Value.Text = config.Upgrade.Value.Config.Info3.Value
			else
				info3.LayoutOrder = 10
				info3.Visible = false
			end
		else 
			selection.Upgrade.Visible = false
		end
		
		if config.Owner.Value.Name == Players.LocalPlayer.Name then
			selection.Action.Visible = true
			
			local upgradeTower = config:FindFirstChild("Upgrade")
			
			if upgradeTower and config.Upgrade.Value.Config:FindFirstChild("EXP") then
				local exp = math.round(upgradeTower.Value.Config.EXP.Value - (config.TotalDamage.Value)/10)
				
				selection.Action.Upgrade.Visible = true
				
				if exp > 0 then
					selection.Action.Upgrade.Title.Text = "EXP required:".. exp
				elseif exp <= 0 then
					selection.Action.Upgrade.Title.Text = "Upgrade"
				end
			elseif upgradeTower then
				selection.Action.Upgrade.Visible = true
				selection.Action.Upgrade.Title.Text = "Upgrade $".. upgradeTower.Value.Config.Price.Value
			else
				selection.Action.Upgrade.Visible = false
			end
		else
			selection.Action.Visible = false
		end
	else
		selection.Visible = false
	end
end

gui.Controls.Cancel.Activated:Connect(RemovePlaceholderTower)

gui.Selection.Action.Upgrade.Activated:Connect(function()
	if selectedTower then
		if selectedTower:FindFirstChild("Upgrade2") and selectedTower.PathPicked.Value == false then
			return
		end
		
		local primary = selectedTower.PrimaryPart
		local upgradeTower = selectedTower.Config.Upgrade.Value
		
		if selectedTower.Config:FindFirstChild("Hero") then
			for i, tower in pairs(workspace.Towers:GetChildren()) do
				if tower.Config:FindFirstChild("Hero") and tower.Config:FindFirstChild("Upgrade") and tower.Config.Owner.Value == selectedTower.Config.Owner.Value and tower ~= selectedTower then
					local upgradeTower2 = tower.Config.Upgrade.Value
					local allowedToUpgrade = spawnTowerFunction:InvokeServer(upgradeTower2.Name, tower.PrimaryPart.CFrame, tower)
				end
			end
			
			if selectedTower.Config:FindFirstChild("ExtraUpgrade") then
				local randomCFrame = CFrame.new(primary.Position) * CFrame.Angles(0, math.random() * 2 * math.pi, 0) * CFrame.new(0, 0, -5)
				spawnTowerFunction:InvokeServer(selectedTower.Config["ExtraUpgrade"].Value.Name, randomCFrame)
			end
		end
		
		local allowedToUpgrade = spawnTowerFunction:InvokeServer(upgradeTower.Name, primary.CFrame, selectedTower)
		
		if allowedToUpgrade then
			selectedTower = allowedToUpgrade
			toggleTowerInfo()
		end
	end
end)

gui.Selection.Action.Sell.Activated:Connect(function()
	if selectedTower then
		if selectedTower:FindFirstChild("Upgrade2") and selectedTower.PathPicked.Value == false then
			return
		end
		
		local soldTower = sellTowerFunction:InvokeServer(selectedTower)
		
		if soldTower then
			selectedTower = nil
			placedTowers -= 1
			toggleTowerInfo()
		end
	end
end)

local function SpawnNewTower()
	if canPlace then
		local placedTower = spawnTowerFunction:InvokeServer(towerToSpawn.Name, towerToSpawn.PrimaryPart.CFrame)
		
		if placedTower then
			placedTowers += 1
			RemovePlaceholderTower()
			toggleTowerInfo()
		end
	end
end

gui.Selection.Action.Target.Activated:Connect(function()
	if selectedTower then
		if selectedTower:FindFirstChild("Upgrade2") and selectedTower.PathPicked.Value == false then
			return
		end
		
		local targetTower = targetTowerFunction:InvokeServer(selectedTower)
		
		if targetTower then
			toggleTowerInfo()
		end
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	
	if towerToSpawn then
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			SpawnNewTower()
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local timeSinceLastTouch = tick() - lastTouch
			
			if timeSinceLastTouch <= 0.25 then
				SpawnNewTower()
			end
			
			lastTouch = tick()
		elseif input.KeyCode == Enum.KeyCode.R then
			rotation += 45	
		elseif input.KeyCode == Enum.KeyCode.Q then
			RemovePlaceholderTower()
		end
	elseif hoveredInstance and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		local model = hoveredInstance:FindFirstAncestorOfClass("Model")
		
		if model and model.Parent == workspace.Towers then
			selectedTower = model
		else
			selectedTower = nil
		end
		
		toggleTowerInfo()
	end
end)

RunService.RenderStepped:Connect(function()
	local result = MouseRaycast(towerToSpawn)
	
	if result and result.Instance then
		if towerToSpawn then
			local towers = workspace.Towers:GetChildren()
			local shouldPlace = true
			
			hoveredInstance = nil
			
			if towerToSpawn.Config.Cliff.Value == true then
				if (result.Instance.Parent and result.Instance.Parent.Name == "CliffTowerArea") or (result.Instance.Parent.Parent and result.Instance.Parent.Parent.Name == "CliffTowerArea") then
					for i = 1, #towers do
						if towers[i]:FindFirstChild("HumanoidRootPart") and towerToSpawn:FindFirstChild("HumanoidRootPart") and (towers[i].HumanoidRootPart.Position - towerToSpawn.HumanoidRootPart.Position).Magnitude < 10 then
							shouldPlace = false
						end
					end
					
					if shouldPlace == true then
						canPlace = true
						ColorPlaceholderTower(Color3.new(0,1,0))
					else
						canPlace = false
						ColorPlaceholderTower(Color3.new(1,0,0))
					end
				else
					canPlace = false
					ColorPlaceholderTower(Color3.new(1,0,0))
				end
			elseif towerToSpawn.Config.Cliff.Value == false then
				if result.Instance.Parent.Name == "TowerArea" then
					for i = 1, #towers do
						if towerToSpawn:FindFirstChild("HumanoidRootPart")  and  towers[i]:FindFirstChild("HumanoidRootPart") and (towers[i].HumanoidRootPart.Position - towerToSpawn.HumanoidRootPart.Position).Magnitude < 5 then
							shouldPlace = false
						end
					end
					
					if shouldPlace == true then
						canPlace = true
						ColorPlaceholderTower(Color3.new(0,1,0))
					else
						canPlace = false
						ColorPlaceholderTower(Color3.new(1,0,0))
					end
				else
					canPlace = false
					ColorPlaceholderTower(Color3.new(1,0,0))
				end
			end
			local x = result.Position.X
			local y
			
			if towerToSpawn.Name == "Overcharge" then
				y = result.Position.Y + (towerToSpawn.PrimaryPart.Size.Y / 2)
			else
				y = result.Position.Y + towerToSpawn.Humanoid.HipHeight + (towerToSpawn.PrimaryPart.Size.Y / 2)
			end
			
			local z = result.Position.Z
			local cframe = CFrame.new(x,y,z) * CFrame.Angles(0, math.rad(rotation), 0)
			
			towerToSpawn:SetPrimaryPartCFrame(cframe)
		else
			hoveredInstance = result.Instance
		end
	else
		hoveredInstance = nil
	end
end)

local function SetupVoteGui()
	if not info.Voting.Value then
		return
	end
	
	gui.Voting.Visible = true
	
	local maps = gui.Voting.Maps:GetChildren()
	local voteEvent = events:WaitForChild("VoteForMap")
	local voteCountUpdate = events:WaitForChild("UpdateVoteCount")
	
	for i, button in ipairs(maps) do
		if button:IsA("ImageButton") then
			button.Activated:Connect(function()
				voteEvent:FireServer(button.Name)
			end)
		end
	end
	
	voteCountUpdate.OnClientEvent:Connect(function(mapScores)
		for name, voteInfo in pairs(mapScores) do
			local button = gui.Voting.Maps:FindFirstChild(name)
			
			if button then
				button.Vote.Text = #voteInfo
			end
		end
	end)
end

local function LoadGui()
	gui.Info.Message.Text = info.Message.Value
	
	info.Message.Changed:Connect(function(change)
		gui.Info.Message.Text = change
		
		if change == "" then
			gui.Info.Message.Visible = false
		else
			gui.Info.Message.Visible = true
			
			if change == "You won!" or change == "Game over noob" then
				DisplayEndScreen(change)
			end
		end
	end)
	
	SetupVoteGui()
	
	local startVote = events:WaitForChild("StartVote")
	
	startVote:FireServer()
	SetupGameGui()
	info.GameRunning.Changed:Connect(SetupGameGui)
	info.Voting.Changed:Connect(SetupVoteGui)
end

LoadGui()

repeat wait(1) until info.GameRunning.Value == true

SetupTowerButtons()
