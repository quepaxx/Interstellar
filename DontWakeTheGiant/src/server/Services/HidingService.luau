--!nonstrict
-- Hiding spots (under the bed, shoes, basket, wardrobe...). Entering anchors the player at the
-- spot and makes them invisible; it lowers detection but is not invulnerability (the giant
-- can sniff hidden players out, and there's a max duration). Occupancy limits apply.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(script.Parent.Parent.Util.Net)

local HidingService = {}
local S: any

type HideInfo = { Spot: BasePart, Since: number, ReturnCF: CFrame, Transparency: { [BasePart]: number } }

local hidden: { [Player]: HideInfo } = {}
local occupancy: { [BasePart]: number } = {}
local lastHide: { [Player]: number } = {}
local prompts: { ProximityPrompt } = {}

function HidingService.Init(services)
	S = services
end

function HidingService.IsHidden(player: Player): boolean
	return hidden[player] ~= nil
end

local function setVisible(player: Player, info: HideInfo?, visible: boolean)
	local char = player.Character
	if not char then
		return
	end
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			if visible then
				if info and info.Transparency[d] ~= nil then
					d.Transparency = info.Transparency[d]
				end
			elseif info then
				info.Transparency[d] = d.Transparency
				d.Transparency = 1
			end
		elseif d:IsA("BillboardGui") then
			d.Enabled = visible
		end
	end
end

function HidingService.ForceExit(player: Player)
	local info = hidden[player]
	if not info then
		return
	end
	hidden[player] = nil
	occupancy[info.Spot] = math.max(0, (occupancy[info.Spot] or 1) - 1)
	lastHide[player] = os.clock()
	player:SetAttribute(Constants.Attr.Hidden, false)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = false
		if char then
			char:PivotTo(info.ReturnCF)
		end
	end
	setVisible(player, info, true)
	S.MovementService.RefreshStats(player)
end

local function enter(player: Player, spot: BasePart)
	if hidden[player] then
		HidingService.ForceExit(player)
		return
	end
	if not GameConfig.Features.Hiding or not S.RoundService.IsActivePlayer(player) then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not char then
		return
	end
	if (root.Position - spot.Position).Magnitude > GameConfig.Player.InteractDistance + 4 then
		Net.LogSuspicious(player, "hide out of range")
		return
	end
	if os.clock() - (lastHide[player] or 0) < GameConfig.Hiding.Cooldown then
		Net.Notify(player, "Catch your breath first!", "warn")
		return
	end
	local cap = tonumber(spot:GetAttribute("Capacity")) or 1
	if (occupancy[spot] or 0) >= cap then
		Net.Notify(player, "It's full in there!", "warn")
		return
	end
	occupancy[spot] = (occupancy[spot] or 0) + 1
	local info: HideInfo = { Spot = spot, Since = os.clock(), ReturnCF = root.CFrame, Transparency = {} }
	hidden[player] = info
	player:SetAttribute(Constants.Attr.Hidden, true)
	char:PivotTo(spot.CFrame)
	root.Anchored = true
	setVisible(player, info, false)
	S.MovementService.RefreshStats(player)
	Net.Effect(player, "Hidden", { Spot = spot:GetAttribute("DisplayName"), Max = GameConfig.Hiding.MaxDuration })
end

function HidingService.Reset()
	for p in hidden do
		HidingService.ForceExit(p)
	end
	table.clear(occupancy)
	for _, pr in prompts do
		pr:Destroy()
	end
	table.clear(prompts)
end

-- Creates prompts on the active map's hiding spots (called when a map loads).
function HidingService.SetupMap()
	for _, inst in S.MapService.Tagged(Constants.Tags.HidingSpot) do
		local spot = inst :: BasePart
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Hide"
		prompt.ObjectText = tostring(spot:GetAttribute("DisplayName") or "Hiding Spot")
		prompt.HoldDuration = 0.2
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.Parent = spot
		prompt.Triggered:Connect(function(player)
			enter(player, spot)
		end)
		table.insert(prompts, prompt)
	end
end

function HidingService.Start()
	Net.On("ExitHide", function(player)
		HidingService.ForceExit(player)
	end)
	Players.PlayerRemoving:Connect(function(p)
		local info = hidden[p]
		if info then
			occupancy[info.Spot] = math.max(0, (occupancy[info.Spot] or 1) - 1)
		end
		hidden[p] = nil
		lastHide[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			for p, info in hidden do
				local char = p.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if now - info.Since > GameConfig.Hiding.MaxDuration or not hum or hum.Health <= 0 or not S.RoundService.IsActiveState() then
					HidingService.ForceExit(p)
					if p.Parent and hum and hum.Health > 0 then
						Net.Notify(p, "You got a cramp and had to come out!", "warn")
					end
				end
			end
		end
	end)
end

return HidingService
