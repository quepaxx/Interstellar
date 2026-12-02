--!nonstrict
-- Spectate living participants while eliminated or waiting for the next round.

local Players = game:GetService("Players")

local ClientState = require(script.Parent.Parent.ClientState)

local player = Players.LocalPlayer

local SpectatorController = {}

local ui: any = nil
local index = 1
local spectating = false

local function targets(): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p ~= player and p:GetAttribute("Participant") and not p:GetAttribute("Eliminated") and p.Character then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	return list
end

local function restore()
	spectating = false
	if ui then
		ui.Root.Visible = false
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		workspace.CurrentCamera.CameraSubject = hum
	end
end

local function apply()
	local list = targets()
	if not ClientState.IsActiveRound() or ClientState.IsPlaying() or #list == 0 then
		if spectating then
			restore()
		end
		return
	end
	spectating = true
	index = ((index - 1) % #list) + 1
	local target = list[index]
	local hum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		workspace.CurrentCamera.CameraSubject = hum
	end
	ui.Root.Visible = true
	ui.Name.Text = "Spectating " .. target.DisplayName
end

function SpectatorController.Start(overlays: any)
	ui = overlays.Spectator
	ui.Prev.Activated:Connect(function()
		index -= 1
		apply()
	end)
	ui.Next.Activated:Connect(function()
		index += 1
		apply()
	end)
	task.spawn(function()
		while true do
			local ok = pcall(apply)
			if not ok then
				restore()
			end
			task.wait(1)
		end
	end)
	player.CharacterAdded:Connect(function()
		if not spectating then
			task.defer(restore)
		end
	end)
end

return SpectatorController
