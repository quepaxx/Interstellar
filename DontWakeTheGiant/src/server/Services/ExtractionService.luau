--!nonstrict
-- Extraction zones: a participant standing inside a zone footprint secures everything they
-- carry. Uses a server polling loop (not Touched) so it can't be spoofed by client events.
-- TakeAll() empties the inventory atomically, so repeated triggers can't duplicate value.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(script.Parent.Parent.Util.Net)

local ExtractionService = {}
local S: any
local firstExtract: { [Player]: boolean } = {}

function ExtractionService.Init(services)
	S = services
end

local function inZone(zone: BasePart, pos: Vector3): boolean
	local rel = zone.CFrame:PointToObjectSpace(pos)
	local half = zone.Size / 2
	return math.abs(rel.X) <= half.X + 1 and math.abs(rel.Z) <= half.Z + 1 and rel.Y > -2 and rel.Y < 10
end

function ExtractionService.IsInZone(pos: Vector3): boolean
	for _, z in S.MapService.Tagged(Constants.Tags.Extraction) do
		if inZone(z :: BasePart, pos) then
			return true
		end
	end
	return false
end

local function tryExtract(player: Player)
	if S.InventoryService.GetWeight(player) <= 0 then
		return
	end
	local items = S.InventoryService.TakeAll(player)
	local total, count = 0, 0
	for _, it in items do
		total += it.Value
		count += 1
	end
	if total <= 0 then
		return
	end
	S.RoundService.AddSecured(player, total, count)
	Net.Effect(player, "Extract", { Value = total, Count = count })
	Net.Notify(player, string.format("Secured %d loot!", total), "reward")
	if not firstExtract[player] then
		firstExtract[player] = true
		S.AnalyticsService.Funnel(player, 3, "FirstExtraction")
	end
end

function ExtractionService.Start()
	task.spawn(function()
		while true do
			task.wait(0.25)
			if S.RoundService.IsActiveState() then
				for _, player in S.RoundService.GetActivePlayers() do
					local char = player.Character
					local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
					if root and not S.HidingService.IsHidden(player) and ExtractionService.IsInZone(root.Position) then
						tryExtract(player)
					end
				end
			end
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		firstExtract[p] = nil
	end)
end

return ExtractionService
