local Players = game:GetService("Players")
Players.PlayerAdded:Connect(function(player)

	local joinData = player:GetJoinData()
	local teleportData = joinData.TeleportData
	if teleportData and teleportData.Gems then
		print("you got "..teleportData.Gems.." Gems")
	end
end)
