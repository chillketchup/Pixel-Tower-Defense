local ReplicatedStorage = game:GetService("ReplicatedStorage")
local events = ReplicatedStorage:WaitForChild("Events")
local animateEvent = events:WaitForChild("Animate")
local stopAnimEvent = events:WaitForChild("StopAnim")

local function setAnimation(object, animName)
	if not object then
		return
	end
	
	local humanoid = object:WaitForChild("Humanoid")
	local animationsFolder = object:WaitForChild("Animations")
	
	if humanoid and animationsFolder then
		local animationObject = animationsFolder:WaitForChild(animName)
		
		if animationObject then
			local animator = humanoid:FindFirstChild("Animator") or Instance.new("Animation", humanoid)
			local playingTrack = animator:GetPlayingAnimationTracks()
			
			for i, track in ipairs(playingTrack) do
				if track.Name == animName then
					return track
				end
			end
			
			local animationTrack = animator:LoadAnimation(animationObject)
			
			if animName == "Idle" then
				animationTrack.Priority = Enum.AnimationPriority.Idle
			elseif animName == "Walk" then
				animationTrack.Priority = Enum.AnimationPriority.Movement
			else
				animationTrack.Priority = Enum.AnimationPriority.Action
			end
			
			return animationTrack
		end
	end
end

local function playAnimation(object, animName)
	local animationTrack = setAnimation(object, animName)
	if animationTrack then
		animationTrack:Play()
	else
		warn("AnimationTrackError")
		return
	end
end

local function stopAnimation(object, animName)
	local animationTrack = setAnimation(object, animName)
	if animationTrack then
		animationTrack:Stop()
	else
		warn("AnimationTrackError")
		return
	end
end

workspace.Invaders.ChildAdded:Connect(function(object)
	object:WaitForChild("Animations")
	if object.Animations:FindFirstChild("Walk") then
		playAnimation(object, "Walk")
	end
end)

workspace.Units.ChildAdded:Connect(function(object)
	object:WaitForChild("Animations")
	if object.Animations:FindFirstChild("Walk") then
		playAnimation(object, "Walk")
	end
end)

workspace.Towers.ChildAdded:Connect(function(object)
	wait(1)
	if object.Parent and object.Animations:FindFirstChild("Idle") then
		playAnimation(object, "Idle")
	end
end)

animateEvent.OnClientEvent:Connect(function(tower, animName)
	playAnimation(tower, animName)
end)

stopAnimEvent.OnClientEvent:Connect(function(tower, animName)
	stopAnimation(tower, animName)
end)


