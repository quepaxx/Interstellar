--!nonstrict
-- Procedural client-side animation for monsters (no uploaded animation assets needed).
-- Reads model attributes set by the server: AnimState, Eyes, AttackTime, AnimStamp.
-- Writes Motor6D.Transform (local only, zero network cost) every PreSimulation step.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Constants = require(ReplicatedStorage.Shared.Constants)

local MonsterAnimator = {}

type Rig = {
	Model: Model,
	Motors: { [string]: Motor6D },
	Root: BasePart?,
	LidL: BasePart?,
	LidR: BasePart?,
	Zzz: BillboardGui?,
	Phase: number,
	LastStamp: number,
	StampStart: number,
}

local rigs: { [Model]: Rig } = {}

local function ang(x: number, y: number, z: number): CFrame
	return CFrame.Angles(x, y, z)
end

local function setup(model: Model)
	if rigs[model] then
		return
	end
	local motors = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			motors[d.Name] = d
		end
	end
	local head = model:FindFirstChild("Head") :: BasePart?
	local zzz: BillboardGui? = nil
	if head then
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(120, 60)
		bb.StudsOffset = Vector3.new(0, 12, 0)
		bb.AlwaysOnTop = false
		bb.MaxDistance = 250
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(200, 230, 255)
		t.TextStrokeTransparency = 0.2
		t.Text = "Z z z"
		t.Parent = bb
		bb.Adornee = head
		bb.Parent = head
		zzz = bb
	end
	rigs[model] = {
		Model = model,
		Motors = motors,
		Root = model:FindFirstChild("HumanoidRootPart") :: BasePart?,
		LidL = model:FindFirstChild("LidL", true) :: BasePart?,
		LidR = model:FindFirstChild("LidR", true) :: BasePart?,
		Zzz = zzz,
		Phase = 0,
		LastStamp = -1,
		StampStart = 0,
	}
end

local function set(rig: Rig, name: string, cf: CFrame)
	local m = rig.Motors[name]
	if m then
		m.Transform = cf
	end
end

local function animate(rig: Rig, dt: number)
	local model = rig.Model
	local state = model:GetAttribute("AnimState") or "Sleep"
	local eyes = model:GetAttribute("Eyes") or "Closed"
	local stamp = model:GetAttribute("AnimStamp") or 0
	local attackTime = model:GetAttribute("AttackTime") or 0
	local t = os.clock()
	if rig.LastStamp ~= stamp then
		rig.LastStamp = stamp
		rig.StampStart = t
	end
	local since = t - rig.StampStart

	-- Eyes / lids
	if rig.LidL and rig.LidR then
		local openL = eyes == "Open" or eyes == "Angry" or eyes == "One"
		local openR = eyes == "Open" or eyes == "Angry"
		rig.LidL.Transparency = openL and 1 or 0
		rig.LidR.Transparency = openR and 1 or 0
	end
	if rig.Zzz then
		rig.Zzz.Enabled = state == "Sleep" or state == "Twitch"
		local label = rig.Zzz:FindFirstChildOfClass("TextLabel")
		if label then
			label.Position = UDim2.fromOffset(0, -((t * 20) % 30))
		end
	end

	local speed = 0
	if rig.Root then
		local v = rig.Root.AssemblyLinearVelocity
		speed = Vector3.new(v.X, 0, v.Z).Magnitude
	end
	local breathe = math.sin(t * 1.7)

	if state == "Sleep" or state == "LieDown" then
		set(rig, "RootJoint", CFrame.new(0, 0, -0.5 * breathe))
		set(rig, "Neck", ang(0.05 * breathe, 0, 0.08))
		set(rig, "LeftShoulder", ang(0, 0, -0.25 + 0.04 * breathe))
		set(rig, "RightShoulder", ang(0, 0, 0.25 - 0.04 * breathe))
		set(rig, "LeftHip", ang(0, 0, -0.08))
		set(rig, "RightHip", ang(0, 0, 0.08))
	elseif state == "Twitch" then
		local jerk = (math.noise(t * 3, 1.3) > 0.35) and 0.35 or 0
		set(rig, "RootJoint", CFrame.new(0, 0, -0.6 * breathe))
		set(rig, "Neck", ang(0.05 * breathe, jerk * 0.6, 0.1))
		set(rig, "LeftShoulder", ang(jerk, 0, -0.25))
		set(rig, "RightShoulder", ang(0, 0, 0.25 + jerk * 0.5))
		set(rig, "LeftHip", ang(jerk * 0.5, 0, 0))
		set(rig, "RightHip", ang(0, 0, 0))
	elseif state == "Sneeze" then
		local p = math.clamp(since / 1.1, 0, 1)
		local back = p < 0.7 and p / 0.7 or 1 - (p - 0.7) / 0.3 * 2
		set(rig, "Neck", ang(-0.5 * back, 0, 0))
		set(rig, "RootJoint", CFrame.new())
	elseif state == "WakeUp" then
		local p = math.clamp(since / 3, 0, 1)
		local stretch = math.sin(p * math.pi)
		set(rig, "LeftShoulder", ang(-2.6 * stretch, 0, -0.3))
		set(rig, "RightShoulder", ang(-2.6 * stretch, 0, 0.3))
		set(rig, "Neck", ang(-0.4 * stretch, math.sin(t * 6) * 0.2 * stretch, 0))
		set(rig, "RootJoint", CFrame.new())
		set(rig, "LeftHip", CFrame.new())
		set(rig, "RightHip", CFrame.new())
	elseif state == "Stomp" then
		local warn = math.max(0.2, attackTime)
		local p = since / warn
		local lift = p < 1 and math.min(1, p * 1.4) or math.max(0, 1 - (p - 1) * 5)
		set(rig, "RightHip", ang(1.1 * lift, 0, 0.15 * lift))
		set(rig, "LeftHip", ang(-0.2 * lift, 0, 0))
		set(rig, "RootJoint", ang(-0.12 * lift, 0, 0))
		set(rig, "LeftShoulder", ang(0, 0, -0.9 * lift))
		set(rig, "RightShoulder", ang(0, 0, 0.9 * lift))
		set(rig, "Neck", ang(0.2 * lift, 0, 0))
	elseif state == "Swipe" then
		local warn = math.max(0.2, attackTime)
		local p = since / warn
		if p < 1 then
			set(rig, "RightShoulder", ang(-0.6 * p, 0.2, 1.6 * p))
			set(rig, "RootJoint", ang(0, -0.35 * p, 0))
		else
			local q = math.min(1, (p - 1) * 4)
			set(rig, "RightShoulder", ang(1.4 * q - 0.6, 0.2, 1.6 - 1.6 * q))
			set(rig, "RootJoint", ang(0, -0.35 + 0.8 * q, 0))
		end
		set(rig, "Neck", ang(0.1, 0, 0))
	elseif state == "Roar" then
		local p = math.clamp(since / math.max(0.2, attackTime), 0, 1)
		local wob = math.sin(t * 40) * 0.04 * p
		set(rig, "Neck", ang(-0.6 * p + wob, wob, 0))
		set(rig, "LeftShoulder", ang(-0.4 * p, 0, -1.3 * p))
		set(rig, "RightShoulder", ang(-0.4 * p, 0, 1.3 * p))
		set(rig, "RootJoint", ang(0.12 * p, 0, 0))
	elseif state == "LookAround" then
		set(rig, "Neck", ang(0, math.sin(t * 1.6) * 0.8, 0))
		set(rig, "RootJoint", ang(0, math.sin(t * 0.8) * 0.2, 0))
		set(rig, "LeftShoulder", ang(0, 0, -0.2))
		set(rig, "RightShoulder", ang(0, 0, 0.2))
		set(rig, "LeftHip", CFrame.new())
		set(rig, "RightHip", CFrame.new())
	else -- Move / Sleepwalk / Idle
		local running = speed > 15
		local moving = speed > 1
		local freq = running and 7 or 4.5
		rig.Phase += dt * freq * (moving and 1 or 0)
		local amp = moving and (running and 0.75 or 0.5) or 0
		local s = math.sin(rig.Phase)
		local bob = math.abs(math.cos(rig.Phase)) * (moving and 0.8 or 0)
		set(rig, "LeftHip", ang(s * amp, 0, 0))
		set(rig, "RightHip", ang(-s * amp, 0, 0))
		set(rig, "RootJoint", CFrame.new(0, bob, 0) * ang(running and 0.15 or 0, 0, s * 0.06))
		if state == "Sleepwalk" then
			set(rig, "LeftShoulder", ang(1.5, 0, -0.1))
			set(rig, "RightShoulder", ang(1.5, 0, 0.1))
			set(rig, "Neck", ang(0.25, math.sin(t) * 0.15, 0.15))
		else
			set(rig, "LeftShoulder", ang(-s * amp * 0.9, 0, -0.15))
			set(rig, "RightShoulder", ang(s * amp * 0.9, 0, 0.15))
			set(rig, "Neck", ang(running and 0.2 or 0, math.sin(t * 2) * 0.1, 0))
		end
	end
end

function MonsterAnimator.Start()
	CollectionService:GetInstanceAddedSignal(Constants.Tags.Monster):Connect(function(m)
		if m:IsA("Model") then
			task.defer(setup, m)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(Constants.Tags.Monster):Connect(function(m)
		rigs[m :: Model] = nil
	end)
	for _, m in CollectionService:GetTagged(Constants.Tags.Monster) do
		if m:IsA("Model") then
			setup(m)
		end
	end
	RunService.PreSimulation:Connect(function(dt)
		for model, rig in rigs do
			if not model.Parent then
				rigs[model] = nil
			else
				local ok, err = pcall(animate, rig, dt)
				if not ok then
					warn("[DWTG] animator", err)
					rigs[model] = nil
				end
			end
		end
	end)
end

return MonsterAnimator
