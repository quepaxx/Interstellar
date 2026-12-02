--!nonstrict
-- Random events with warnings + cooldowns: Giant Sneeze, Alarm Clock Malfunction, Sleepwalking.
-- Events only fire while the giant is asleep, and every event has counterplay.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(script.Parent.Parent.Util.Net)

local RE = GameConfig.RandomEvents

local RandomEventService = {}
local S: any

local thread: thread? = nil
local alarmPrompt: ProximityPrompt? = nil
local alarmActive = false
local currentEvent: string? = nil

function RandomEventService.Init(services)
	S = services
end

local function monsterAsleep(): boolean
	local st = S.MonsterService.GetState()
	return st == Constants.MonsterStates.Sleeping or st == Constants.MonsterStates.Suspicious or st == Constants.MonsterStates.Disturbed
end

local function stopAlarm(byPlayer: Player?)
	if not alarmActive then
		return
	end
	alarmActive = false
	if alarmPrompt then
		alarmPrompt:Destroy()
		alarmPrompt = nil
	end
	Net.Effect(nil, "AlarmStop", {})
	if byPlayer then
		Net.NotifyAll(byPlayer.DisplayName .. " silenced the alarm clock!", "reward")
		S.RoundService.MarkAction(byPlayer)
	end
end

local function runAlarm()
	local clocks = S.MapService.Tagged(Constants.Tags.AlarmClock)
	local clock = clocks[1] :: BasePart?
	if not clock then
		return
	end
	alarmActive = true
	Net.Effect(nil, "AlarmStart", { Position = clock.Position })
	Net.NotifyAll("The ALARM CLOCK is ringing! Someone shut it off!", "danger")
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Shut off"
	prompt.ObjectText = "Alarm Clock"
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.Parent = clock
	alarmPrompt = prompt
	prompt.Triggered:Connect(function(player)
		if not S.RoundService.IsActivePlayer(player) then
			return
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - clock.Position).Magnitude <= GameConfig.Player.InteractDistance + 4 then
			stopAlarm(player)
		end
	end)
	local endAt = os.clock() + RE.AlarmClock.MaxDuration
	while alarmActive and os.clock() < endAt do
		task.wait(0.5)
		if monsterAsleep() then
			S.AlertnessService.AddRaw(RE.AlarmClock.AlertnessPerSecond * 0.5, "")
		end
	end
	stopAlarm(nil)
end

local function pickEvent(allowed: { string }): string?
	local total = 0
	for _, name in allowed do
		local def = (RE :: any)[name]
		if def then
			total += def.Weight
		end
	end
	if total <= 0 then
		return nil
	end
	local roll = math.random() * total
	for _, name in allowed do
		local def = (RE :: any)[name]
		if def then
			roll -= def.Weight
			if roll <= 0 then
				return name
			end
		end
	end
	return allowed[1]
end

local function runEvent(name: string)
	currentEvent = name
	if name == "Sneeze" then
		Net.Effect(nil, "Warning", { Text = "Grumble's nose is twitching..." })
		task.wait(RE.WarningTime)
		if monsterAsleep() then
			S.MonsterService.Sneeze()
			S.AlertnessService.AddRaw(RE.Sneeze.Alertness, "")
		end
	elseif name == "AlarmClock" then
		Net.Effect(nil, "Warning", { Text = "Tick... tick... the alarm clock is twitching!" })
		task.wait(RE.WarningTime)
		if monsterAsleep() then
			runAlarm()
		end
	elseif name == "Sleepwalk" then
		Net.Effect(nil, "Warning", { Text = "Grumble is sleepwalking! Stay out of his way!" })
		task.wait(RE.WarningTime)
		S.MonsterService.Sleepwalk(RE.Sleepwalk.Duration, RE.Sleepwalk.Speed)
	end
	currentEvent = nil
end

function RandomEventService.Trigger(name: string)
	task.spawn(runEvent, name)
end

function RandomEventService.Start() end

-- Called by RoundService when gameplay begins.
function RandomEventService.Begin(mapCfg: any)
	RandomEventService.Stop()
	if not GameConfig.Features.RandomEvents then
		return
	end
	local allowed = mapCfg.RandomEvents or {}
	thread = task.spawn(function()
		task.wait(RE.FirstEventDelay)
		while true do
			if S.RoundService.IsActiveState() and monsterAsleep() and not currentEvent then
				local name = pickEvent(allowed)
				if name then
					runEvent(name)
				end
			end
			task.wait(math.random(RE.MinInterval, RE.MaxInterval))
		end
	end)
end

function RandomEventService.Stop()
	if thread then
		pcall(task.cancel, thread)
		thread = nil
	end
	stopAlarm(nil)
	currentEvent = nil
end

return RandomEventService
