--!nonstrict
-- Lobby status board text + "Best Heists" board (best secured value this server session).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local Format = require(ReplicatedStorage.Shared.Utilities.Format)

local RS = Constants.RoundStates
local GameState = ReplicatedStorage:WaitForChild("GameState")

local LobbyService = {}
local S: any

local best: { { Name: string, Secured: number } } = {}

function LobbyService.Init(services)
	S = services
end

local function statusText(): string
	local st = GameState:GetAttribute("RoundState")
	local t = GameState:GetAttribute("TimeLeft") or 0
	if st == RS.WaitingForPlayers then
		return "Waiting for thieves..."
	elseif st == RS.Intermission then
		return "Next heist in " .. Format.Time(t)
	elseif st == RS.MapVoting then
		return "Vote for a map! " .. Format.Time(t)
	elseif st == RS.LoadingMap or st == RS.PreparingRound then
		return "Heist starting!"
	elseif st == RS.RoundResults or st == RS.Cleanup then
		return "Heist over!"
	end
	return string.format("Heist in progress - %s left (%d alive)", Format.Time(t), GameState:GetAttribute("PlayersAlive") or 0)
end

local function renderBoard()
	local lobby = S.MapService.GetLobby()
	local board = lobby and lobby:FindFirstChild("Leaderboard")
	local gui = board and board:FindFirstChild("Rows")
	if not gui then
		return
	end
	gui:ClearAllChildren()
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = gui
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 60)
	title.BackgroundColor3 = Color3.fromRGB(118, 85, 232)
	title.TextColor3 = Color3.fromRGB(255, 200, 61)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.Text = "BEST HEISTS (this server)"
	title.Parent = gui
	for i = 1, math.min(8, #best) do
		local row = Instance.new("TextLabel")
		row.Size = UDim2.new(1, 0, 0, 34)
		row.BackgroundTransparency = 1
		row.TextColor3 = Color3.new(1, 1, 1)
		row.Font = Enum.Font.FredokaOne
		row.TextScaled = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.Text = string.format("  %d. %s - %s", i, best[i].Name, Format.Number(best[i].Secured))
		row.Parent = gui
	end
end

function LobbyService.RecordRound(rows: { any })
	for _, r in rows do
		if r.Secured > 0 then
			table.insert(best, { Name = r.Name, Secured = r.Secured })
		end
	end
	table.sort(best, function(a, b)
		return a.Secured > b.Secured
	end)
	while #best > 8 do
		table.remove(best)
	end
	renderBoard()
end

function LobbyService.Start()
	task.spawn(function()
		while true do
			local lobby = S.MapService.GetLobby()
			local board = lobby and lobby:FindFirstChild("StatusBoard")
			local gui = board and board:FindFirstChildOfClass("SurfaceGui")
			local label = gui and gui:FindFirstChild("StatusText") :: TextLabel?
			if label then
				label.Text = statusText()
			end
			task.wait(0.5)
		end
	end)
	renderBoard()
end

return LobbyService
