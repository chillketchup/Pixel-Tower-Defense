local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local ServerScriptService = game:GetService("ServerScriptService")
local SafeTeleport = require(ServerScriptService.SafeTeleport)
local events = ReplicatedStorage:WaitForChild("Events")
local exitEvent = events:WaitForChild("ExitGame")
local function Teleport(player)
	local placeId = 10076087668
	local options = Instance.new("TeleportOptions")
	local gems = workspace.Info.Wave.Value * workspace.Info.Wave.Value - workspace.Info.Wave.Value
	if workspace.Info.Message.Value == "You won!" then
		gems += 500
		
	end
	options:SetTeleportData({
		["Wave"] = workspace.Info.Wave.Value, 
		["Gems"] = gems,
		["EXP"] = gems/5
	})
	SafeTeleport(placeId, {player}, options)
end
exitEvent.OnServerEvent:Connect(Teleport)
