--!nonstrict
-- Short, skippable in-round tutorial (30-60s) for first-time players.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local ClientState = require(script.Parent.Parent.ClientState)

local player = Players.LocalPlayer

local TutorialController = {}

local overlays: any = nil
local active = false
local step = 0
local forced = false

local function finish()
	if not active then
		return
	end
	active = false
	overlays.Hint(nil)
	ClientState.Request("UpdateSettings", { TutorialDone = true })
end

local function show(text: string?)
	if active then
		overlays.Hint(text)
	end
end

local function evaluate()
	local prof = ClientState.Profile
	local done = prof.Settings and prof.Settings.TutorialDone
	if not GameConfig.Features.Tutorial or (done and not forced) or not prof.Loaded then
		return
	end
	if not (ClientState.IsPlaying() and ClientState.IsActiveRound()) then
		overlays.Hint(nil)
		return
	end
	active = true
	local ms = ClientState.GameState:GetAttribute("MonsterState")
	if ms == "Awake" or ms == "WakingUp" then
		show("RUN! HE'S AWAKE! Reach the green SAFE ZONE or hide!")
		return
	end
	local carrying = (player:GetAttribute("CarriedWeight") or 0) > 0
	local secured = (player:GetAttribute("Secured") or 0) > 0
	if secured then
		step = 3
		show("Nice heist! Keep stealing or play it safe.")
		task.delay(5, finish)
	elseif carrying then
		if step < 2 then
			step = 2
			show("Too much noise wakes the giant! Crouch (C) to sneak, don't sprint near him.")
			task.delay(6, function()
				if step == 2 and active then
					show("Bring your loot back to the green SAFE ZONE!")
				end
			end)
		end
	else
		step = 1
		show("Grab treasure! Walk up to loot and press E (or tap it).")
	end
end

function TutorialController.Replay()
	forced = true
	step = 0
end

function TutorialController.Start(o: any)
	overlays = o
	overlays.TutorialSkip.Activated:Connect(finish)
	for _, attr in { "CarriedWeight", "Secured", "Participant", "Eliminated" } do
		player:GetAttributeChangedSignal(attr):Connect(evaluate)
	end
	ClientState.GameState:GetAttributeChangedSignal("RoundState"):Connect(evaluate)
	ClientState.GameState:GetAttributeChangedSignal("MonsterState"):Connect(evaluate)
	ClientState.ProfileChanged:Connect(evaluate)
end

return TutorialController
