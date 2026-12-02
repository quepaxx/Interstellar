--!nonstrict
-- Cosmetic ownership, purchasing (coins), equipping, loadouts and character visuals.
-- Visual parts are Massless and never collide/touch/query: no gameplay advantage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CosmeticConfig = require(ReplicatedStorage.Shared.Config.CosmeticConfig)
local ProductConfig = require(ReplicatedStorage.Shared.Config.ProductConfig)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(script.Parent.Parent.Util.Net)

local CosmeticService = {}
local S: any

function CosmeticService.Init(services)
	S = services
end

function CosmeticService.Owns(player: Player, id: string): boolean
	local item = CosmeticConfig.Get(id)
	if not item then
		return false
	end
	if item.Source == "Default" then
		return true
	end
	if item.Source == "VIP" and S.PurchaseService.HasPass(player, "VIP") then
		return true
	end
	if item.Source == "Bundle" and S.PurchaseService.HasPass(player, "PremiumBundle") then
		return true
	end
	local data = S.PlayerDataService.Get(player)
	return data ~= nil and data.OwnedCosmetics[id] == true
end

function CosmeticService.Grant(player: Player, id: string): boolean
	if not CosmeticConfig.Get(id) then
		return false
	end
	return S.PlayerDataService.Update(player, function(data)
		data.OwnedCosmetics[id] = true
	end)
end

function CosmeticService.GrantLevelUnlocks(player: Player)
	local data = S.PlayerDataService.Get(player)
	if not data then
		return
	end
	local newly = {}
	for _, item in CosmeticConfig.Items do
		if item.Source == "Level" and item.Level and data.Level >= item.Level and not data.OwnedCosmetics[item.Id] then
			table.insert(newly, item)
		end
	end
	if #newly > 0 then
		S.PlayerDataService.Update(player, function(d)
			for _, item in newly do
				d.OwnedCosmetics[item.Id] = true
			end
		end)
		for _, item in newly do
			Net.Notify(player, "Unlocked " .. item.DisplayName .. "!", "reward")
		end
		S.ProgressionService.Sync(player)
	end
end

function CosmeticService.MaxLoadouts(player: Player): number
	if S.PurchaseService.HasPass(player, "ExtraLoadouts") then
		return ProductConfig.MaxLoadoutsPass
	end
	return ProductConfig.MaxLoadoutsFree
end

---------------------------------------------------------------------------------------
-- Visuals

local function noPhysics(part: BasePart)
	part.Massless = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Anchored = false
	part.CastShadow = false
end

local function weldTo(part: BasePart, to: BasePart, offset: CFrame)
	part.CFrame = to.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = to
	w.Part1 = part
	w.Parent = part
end

local function buildBackpack(item: any, torso: BasePart): Model
	local model = Instance.new("Model")
	model.Name = "DWTG_Backpack"
	local c1: Color3 = item.Color or Color3.new(0.6, 0.45, 0.3)
	local c2: Color3 = item.Color2 or c1
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(1.7, 1.9, 1)
	body.Color = c1
	body.Material = Enum.Material.SmoothPlastic
	if item.Id == "Backpack_Cardboard" then
		body.Material = Enum.Material.Cardboard
		body.Size = Vector3.new(1.9, 1.9, 1.2)
	elseif item.Id == "Backpack_Golden" or item.Id == "Backpack_Royal" then
		body.Material = Enum.Material.Foil
	end
	noPhysics(body)
	body.Parent = model
	weldTo(body, torso, CFrame.new(0, 0, 0.5 + body.Size.Z / 2))

	local flap = Instance.new("Part")
	flap.Name = "Flap"
	flap.Size = Vector3.new(body.Size.X + 0.1, 0.6, body.Size.Z + 0.1)
	flap.Color = c2
	flap.Material = Enum.Material.SmoothPlastic
	noPhysics(flap)
	flap.Parent = model
	weldTo(flap, body, CFrame.new(0, body.Size.Y / 2 - 0.25, 0))

	if item.Id == "Backpack_Monster" then
		for _, side in { -1, 1 } do
			local horn = Instance.new("Part")
			horn.Shape = Enum.PartType.Ball
			horn.Size = Vector3.new(0.5, 0.5, 0.5)
			horn.Color = c2
			noPhysics(horn)
			horn.Parent = model
			weldTo(horn, body, CFrame.new(side * 0.6, body.Size.Y / 2 + 0.15, 0))
		end
	elseif item.Id == "Backpack_Rainbow" then
		local stripe = Instance.new("Part")
		stripe.Size = Vector3.new(body.Size.X + 0.05, 0.35, body.Size.Z + 0.05)
		stripe.Color = Color3.fromRGB(255, 200, 61)
		stripe.Material = Enum.Material.Neon
		noPhysics(stripe)
		stripe.Parent = model
		weldTo(stripe, body, CFrame.new(0, -0.3, 0))
	end
	model.PrimaryPart = body
	return model
end

local function applyTrail(item: any, root: BasePart)
	local old = root:FindFirstChild("DWTG_Trail")
	if old then
		old:Destroy()
	end
	for _, n in { "DWTG_TrailA0", "DWTG_TrailA1" } do
		local a = root:FindFirstChild(n)
		if a then
			a:Destroy()
		end
	end
	if not item or not item.Color then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "DWTG_TrailA0"
	a0.Position = Vector3.new(0, 0.6, 0.4)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Name = "DWTG_TrailA1"
	a1.Position = Vector3.new(0, -0.9, 0.4)
	a1.Parent = root
	local trail = Instance.new("Trail")
	trail.Name = "DWTG_Trail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.55
	trail.LightEmission = 0.3
	trail.Color = ColorSequence.new(item.Color, item.Color2 or item.Color)
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Parent = root
end

local function applyNameTag(player: Player, character: Model, titleItem: any)
	local head = character:FindFirstChild("Head") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not head or not humanoid then
		return
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local old = head:FindFirstChild("DWTG_NameTag")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "DWTG_NameTag"
	gui.Size = UDim2.fromOffset(200, 50)
	gui.StudsOffset = Vector3.new(0, 2.4, 0)
	gui.MaxDistance = 70
	gui.AlwaysOnTop = false
	gui.ResetOnSpawn = false

	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0.55, 0)
	name.Position = UDim2.fromScale(0, 0.45)
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.3
	name.Text = player.DisplayName
	name.Parent = gui

	local titleText = titleItem and titleItem.Text or ""
	if S.PurchaseService.HasPass(player, "VIP") and titleText == "" then
		titleText = "VIP"
	end
	if titleText ~= "" then
		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Size = UDim2.new(1, 0, 0.45, 0)
		title.Font = Enum.Font.FredokaOne
		title.TextScaled = true
		title.TextColor3 = (titleItem and titleItem.Color) or Color3.fromRGB(255, 200, 61)
		title.TextStrokeTransparency = 0.3
		title.Text = titleText
		title.Parent = gui
	end
	gui.Parent = head
	player:SetAttribute(Constants.Attr.Title, titleText)
end

function CosmeticService.Apply(player: Player)
	local character = player.Character
	local data = S.PlayerDataService.Get(player)
	if not character then
		return
	end
	local equipped = data and data.Equipped or CosmeticConfig.Defaults
	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?

	local oldPack = character:FindFirstChild("DWTG_Backpack")
	if oldPack then
		oldPack:Destroy()
	end
	if torso then
		local packItem = CosmeticConfig.Get(equipped.Backpack) or CosmeticConfig.Get(CosmeticConfig.Defaults.Backpack)
		local pack = buildBackpack(packItem, torso)
		pack.Parent = character
	end
	if root then
		applyTrail(CosmeticConfig.Get(equipped.Trail), root)
	end
	applyNameTag(player, character, CosmeticConfig.Get(equipped.Title))
	player:SetAttribute(Constants.Attr.VIP, S.PurchaseService.HasPass(player, "VIP"))
end

-- Visible to everyone: plays the equipped victory effect on the winner's character.
function CosmeticService.PlayVictory(player: Player)
	local data = S.PlayerDataService.Get(player)
	local id = data and data.Equipped.Victory or "Victory_None"
	Net.Effect(nil, "Victory", { UserId = player.UserId, Effect = id })
end

---------------------------------------------------------------------------------------
-- Requests

local function equip(player: Player, id: any): any
	if typeof(id) ~= "string" then
		return { ok = false, err = "Bad cosmetic" }
	end
	local item = CosmeticConfig.Get(id)
	if not item then
		Net.LogSuspicious(player, "unknown cosmetic " .. tostring(id))
		return { ok = false, err = "Unknown cosmetic" }
	end
	if not CosmeticService.Owns(player, id) then
		return { ok = false, err = "You don't own that yet" }
	end
	local ok = S.PlayerDataService.Update(player, function(data)
		data.Equipped[item.Category] = id
	end)
	if ok then
		CosmeticService.Apply(player)
		S.ProgressionService.Sync(player)
	end
	return { ok = ok }
end

local function buy(player: Player, id: any): any
	if not GameConfig.Features.Cosmetics then
		return { ok = false, err = "Shop closed" }
	end
	if typeof(id) ~= "string" then
		return { ok = false, err = "Bad cosmetic" }
	end
	local item = CosmeticConfig.Get(id)
	if not item or item.Source ~= "Coins" or not item.Price then
		Net.LogSuspicious(player, "invalid cosmetic purchase " .. tostring(id))
		return { ok = false, err = "Not for sale" }
	end
	if CosmeticService.Owns(player, id) then
		return { ok = false, err = "Already owned" }
	end
	if not S.ProgressionService.SpendCoins(player, item.Price, "Cosmetic_" .. id) then
		return { ok = false, err = "Not enough coins" }
	end
	CosmeticService.Grant(player, id)
	S.AnalyticsService.Custom(player, "CosmeticPurchased", item.Price)
	equip(player, id)
	return { ok = true }
end

local function saveLoadout(player: Player, slot: any): any
	if not (typeof(slot) == "number" and slot % 1 == 0 and slot >= 1 and slot <= CosmeticService.MaxLoadouts(player)) then
		return { ok = false, err = "Locked slot" }
	end
	local ok = S.PlayerDataService.Update(player, function(data)
		data.Loadouts[slot] = table.clone(data.Equipped)
	end)
	S.ProgressionService.Sync(player)
	return { ok = ok }
end

local function loadLoadout(player: Player, slot: any): any
	local data = S.PlayerDataService.Get(player)
	if not data or typeof(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > CosmeticService.MaxLoadouts(player) then
		return { ok = false, err = "Locked slot" }
	end
	local loadout = data.Loadouts[slot]
	if type(loadout) ~= "table" then
		return { ok = false, err = "Empty slot" }
	end
	for _, id in loadout do
		if typeof(id) == "string" and CosmeticService.Owns(player, id) then
			local item = CosmeticConfig.Get(id)
			if item then
				S.PlayerDataService.Update(player, function(d)
					d.Equipped[item.Category] = id
				end)
			end
		end
	end
	CosmeticService.Apply(player)
	S.ProgressionService.Sync(player)
	return { ok = true }
end

function CosmeticService.Start()
	Net.Handle("EquipCosmetic", function(player, args)
		return equip(player, type(args) == "table" and args.Id or nil)
	end)
	Net.Handle("BuyCosmetic", function(player, args)
		return buy(player, type(args) == "table" and args.Id or nil)
	end)
	Net.Handle("SaveLoadout", function(player, args)
		return saveLoadout(player, type(args) == "table" and args.Slot or nil)
	end)
	Net.Handle("LoadLoadout", function(player, args)
		return loadLoadout(player, type(args) == "table" and args.Slot or nil)
	end)

	local function hookCharacter(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart", 10)
			character:WaitForChild("Head", 10)
			task.wait(0.2)
			if character.Parent then
				CosmeticService.Apply(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(hookCharacter)
	for _, p in Players:GetPlayers() do
		hookCharacter(p)
	end
	S.PlayerDataService.ProfileLoaded:Connect(function(player)
		CosmeticService.Apply(player)
	end)
end

return CosmeticService
