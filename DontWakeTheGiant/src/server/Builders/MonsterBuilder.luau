--!strict
-- Builds Grumble (original design): round teal body, cream horns, giant hands/feet, big nose,
-- small expressive eyes with eyelids. Rig = HumanoidRootPart + Motor6D joints so the client
-- MonsterAnimator can animate it procedurally (no uploaded animation assets required).
--
-- Joints (all Motor6D, Part0 -> Part1):
--   Root(HumanoidRootPart) -> Body ("RootJoint")
--   Body -> Head ("Neck"), Body -> LeftArm/RightArm ("LeftShoulder"/"RightShoulder"),
--   Body -> LeftLeg/RightLeg ("LeftHip"/"RightHip")
-- Eyelids are named "LidL"/"LidR"; the animator toggles their transparency.
-- Forward direction is -Z (Roblox convention). Coordinates below are for the standing pose
-- with the feet on y = 0.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local BuildKit = require(script.Parent.BuildKit)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)

local Ell = BuildKit.Ellipsoid

local MonsterBuilder = {}

local HIP_HEIGHT = 8
local ROOT_SIZE = Vector3.new(8, 4, 4)

local function motor(name: string, p0: BasePart, p1: BasePart, jointWorld: CFrame): Motor6D
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = p0
	m.Part1 = p1
	m.C0 = p0.CFrame:Inverse() * jointWorld
	m.C1 = p1.CFrame:Inverse() * jointWorld
	m.Parent = p0
	return m
end

local function weld(p0: BasePart, p1: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = p0
	w.Part1 = p1
	w.Parent = p1
end

function MonsterBuilder.Grumble(): Model
	local cfg = MonsterConfig.Get("Grumble")
	local col = cfg.Colors
	local model = Instance.new("Model")
	model.Name = "Grumble"
	model:SetAttribute("MonsterId", "Grumble")
	model:SetAttribute("AnimState", "Sleep")
	model:SetAttribute("Eyes", "Closed")
	CollectionService:AddTag(model, Constants.Tags.Monster)

	local base = CFrame.new(0, 0, 0)
	local function at(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	local extra = { Anchored = false, CanCollide = false, CanQuery = false, CanTouch = false, Group = "Monster" }

	local root = BuildKit.Part(model, {
		Name = "HumanoidRootPart",
		Size = ROOT_SIZE,
		CFrame = at(0, HIP_HEIGHT + ROOT_SIZE.Y / 2, 0),
		Transparency = 1,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		Group = "Monster",
	})

	-- Body
	local body = Ell(model, "Body", Vector3.new(22, 22, 17), at(0, 19, 0), col.Body, extra)
	body.Material = Enum.Material.SmoothPlastic
	local belly = Ell(model, "Belly", Vector3.new(15, 16, 5), at(0, 17.5, -6.5), col.Belly, extra)
	weld(body, belly)
	for _, s in { { -6, 25, 6.5, 5 }, { 5, 21, 7.5, 4 }, { 8, 14, 5.5, 3.5 }, { -9, 15, 4, 3 } } do
		local spot = Ell(model, "Spot", Vector3.new(s[4], s[4], 2), at(s[1], s[2], s[3]), col.Spots, extra)
		weld(body, spot)
	end
	local tail = Ell(model, "Tail", Vector3.new(4, 4, 7), at(0, 11, 9), col.Body, extra)
	weld(body, tail)
	local tailTip = Ell(model, "TailTip", Vector3.new(3, 3, 3), at(0, 11.5, 12.5), col.Accent, extra)
	weld(body, tailTip)

	-- Head
	local head = Ell(model, "Head", Vector3.new(16, 13, 14), at(0, 34, -1), col.Body, extra)
	for _, side in { -1, 1 } do
		local horn = Ell(model, "Horn", Vector3.new(3, 7, 3), at(side * 5.5, 41.5, -1) * CFrame.Angles(0, 0, math.rad(-side * 18)), col.Horns, extra)
		weld(head, horn)
		local hornTip = Ell(model, "HornTip", Vector3.new(2, 2.5, 2), at(side * 6.6, 44.6, -1), col.Accent, extra)
		weld(head, hornTip)
		local ear = Ell(model, "Ear", Vector3.new(2, 5, 4), at(side * 8.2, 35, 0) * CFrame.Angles(0, 0, math.rad(side * 30)), col.Spots, extra)
		weld(head, ear)
		-- Eyes: white ball + pupil + eyelid (closed when sleeping).
		local eye = BuildKit.Part(model, { Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.new(3.4, 3.4, 3.4), CFrame = at(side * 3.6, 36.5, -7.2), Color = Color3.new(1, 1, 1), Anchored = false, CanCollide = false, CanQuery = false, CanTouch = false, Group = "Monster" })
		weld(head, eye)
		local pupil = BuildKit.Part(model, { Name = "Pupil", Shape = Enum.PartType.Ball, Size = Vector3.new(1.7, 1.7, 1.7), CFrame = at(side * 3.6, 36.4, -8.6), Color = col.Eye, Anchored = false, CanCollide = false, CanQuery = false, CanTouch = false, Group = "Monster" })
		weld(head, pupil)
		local lid = Ell(model, side < 0 and "LidL" or "LidR", Vector3.new(3.9, 3.9, 3.9), at(side * 3.6, 36.6, -7.3), col.Spots, extra)
		weld(head, lid)
		local brow = BuildKit.Part(model, { Name = "Brow", Size = Vector3.new(3.6, 0.7, 0.8), CFrame = at(side * 3.6, 39, -7.2) * CFrame.Angles(0, 0, math.rad(side * 12)), Color = col.Spots, Anchored = false, CanCollide = false, CanQuery = false, CanTouch = false, Group = "Monster" })
		weld(head, brow)
	end
	local nose = Ell(model, "Nose", Vector3.new(5, 4, 4), at(0, 33, -8.4), col.Nose, extra)
	weld(head, nose)
	local mouth = BuildKit.Part(model, { Name = "Mouth", Size = Vector3.new(7, 0.8, 1), CFrame = at(0, 29.6, -7), Color = Color3.fromRGB(60, 20, 40), Anchored = false, CanCollide = false, CanQuery = false, CanTouch = false, Group = "Monster" })
	weld(head, mouth)
	local tooth = BuildKit.Part(model, { Name = "GoldTooth", Size = Vector3.new(1.2, 1.4, 0.6), CFrame = at(1.8, 29, -7.3), Color = BuildKit.Palette.Gold, Material = Enum.Material.Foil, Anchored = false, CanCollide = false, CanQuery = false, CanTouch = false, Group = "Monster" })
	weld(head, tooth)

	-- Arms
	local arms = {}
	for _, side in { -1, 1 } do
		local arm = Ell(model, side < 0 and "LeftArm" or "RightArm", Vector3.new(5.5, 13, 5.5), at(side * 13, 19.5, 0) * CFrame.Angles(0, 0, math.rad(side * 8)), col.Body, extra)
		local hand = Ell(model, "Hand", Vector3.new(7.5, 7, 7.5), at(side * 14, 11.5, -0.5), col.Belly, extra)
		weld(arm, hand)
		for f = -1, 1 do
			local claw = Ell(model, "Claw", Vector3.new(1.3, 2, 1.3), at(side * 14 + f * 2, 8.4, -3.2), col.Horns, extra)
			weld(arm, claw)
		end
		arms[side] = arm
	end

	-- Legs + feet
	local legs = {}
	for _, side in { -1, 1 } do
		local leg = BuildKit.Part(model, { Name = side < 0 and "LeftLeg" or "RightLeg", Size = Vector3.new(6, 7, 6), CFrame = at(side * 5.5, 5.5, 0), Color = col.Body, Anchored = false, CanCollide = false, CanQuery = false, CanTouch = false, Group = "Monster", Mesh = { Type = Enum.MeshType.Sphere } })
		local foot = Ell(model, "Foot", Vector3.new(8, 3.4, 11), at(side * 5.6, 1.7, -1.5), col.Belly, extra)
		weld(leg, foot)
		for t = -1, 1 do
			local toe = Ell(model, "Toe", Vector3.new(2, 1.6, 2), at(side * 5.6 + t * 2.4, 1, -7), col.Horns, extra)
			weld(leg, toe)
		end
		legs[side] = leg
	end

	-- Joints
	motor("RootJoint", root, body, at(0, HIP_HEIGHT + ROOT_SIZE.Y / 2, 0))
	motor("Neck", body, head, at(0, 28.5, -1))
	motor("LeftShoulder", body, arms[-1], at(-11.5, 25, 0))
	motor("RightShoulder", body, arms[1], at(11.5, 25, 0))
	motor("LeftHip", body, legs[-1], at(-5.5, 9.5, 0))
	motor("RightHip", body, legs[1], at(5.5, 9.5, 0))

	-- Humanoid (movement only; the giant never dies).
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15
	hum.HipHeight = HIP_HEIGHT
	hum.MaxHealth = math.huge
	hum.Health = math.huge
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false
	hum.WalkSpeed = cfg.WalkSpeed
	hum.AutoRotate = true
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	for _, st in { Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Climbing, Enum.HumanoidStateType.Swimming, Enum.HumanoidStateType.Seated, Enum.HumanoidStateType.Dead, Enum.HumanoidStateType.Jumping } do
		hum:SetStateEnabled(st, false)
	end
	hum.Parent = model

	-- Snore/breath sound anchor (AudioController attaches sounds client-side to this part).
	local mouthAttach = Instance.new("Attachment")
	mouthAttach.Name = "VoiceAttachment"
	mouthAttach.Parent = head

	model.PrimaryPart = root
	return model
end

return MonsterBuilder
