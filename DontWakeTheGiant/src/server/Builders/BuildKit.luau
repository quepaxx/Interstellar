--!strict
-- Helpers shared by all procedural builders (maps, monster, loot, lobby).

local CollectionService = game:GetService("CollectionService")

local BuildKit = {}

export type PartProps = {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame?,
	Position: Vector3?,
	Color: Color3?,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	Transparency: number?,
	CanCollide: boolean?,
	CanTouch: boolean?,
	CanQuery: boolean?,
	Anchored: boolean?,
	CastShadow: boolean?,
	Reflectance: number?,
	Group: string?, -- collision group
	Tags: { string }?,
	Attributes: { [string]: any }?,
	PassThrough: boolean?, -- pathfinding treats this part as passable
	Mesh: { Type: Enum.MeshType, Scale: Vector3? }?,
}

BuildKit.Palette = {
	Purple = Color3.fromRGB(118, 85, 232),
	Teal = Color3.fromRGB(39, 199, 184),
	Gold = Color3.fromRGB(255, 200, 61),
	Red = Color3.fromRGB(255, 82, 82),
	Green = Color3.fromRGB(83, 215, 105),
	Dark = Color3.fromRGB(36, 36, 58),
	White = Color3.fromRGB(250, 248, 255),
	Wood = Color3.fromRGB(181, 120, 78),
	DarkWood = Color3.fromRGB(126, 80, 52),
	Cream = Color3.fromRGB(255, 239, 205),
	Pink = Color3.fromRGB(255, 140, 180),
	Sky = Color3.fromRGB(120, 190, 255),
	Orange = Color3.fromRGB(255, 150, 60),
	Wall = Color3.fromRGB(150, 130, 220),
	Floor = Color3.fromRGB(214, 160, 110),
}

function BuildKit.Part(parent: Instance?, props: PartProps): Part
	local p = Instance.new("Part")
	p.Name = props.Name or "Part"
	if props.Shape then
		p.Shape = props.Shape
	end
	p.Size = props.Size
	if props.CFrame then
		p.CFrame = props.CFrame
	elseif props.Position then
		p.Position = props.Position
	end
	p.Color = props.Color or Color3.new(1, 1, 1)
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Transparency = props.Transparency or 0
	p.Reflectance = props.Reflectance or 0
	p.Anchored = if props.Anchored == nil then true else props.Anchored
	p.CanCollide = if props.CanCollide == nil then true else props.CanCollide
	p.CanTouch = if props.CanTouch == nil then false else props.CanTouch
	p.CanQuery = if props.CanQuery == nil then true else props.CanQuery
	p.CastShadow = if props.CastShadow == nil then true else props.CastShadow
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.Group then
		p.CollisionGroup = props.Group
	end
	if props.Mesh then
		local m = Instance.new("SpecialMesh")
		m.MeshType = props.Mesh.Type
		m.Scale = props.Mesh.Scale or Vector3.one
		m.Parent = p
	end
	if props.PassThrough then
		local mod = Instance.new("PathfindingModifier")
		mod.PassThrough = true
		mod.Parent = p
	end
	if props.Attributes then
		for k, v in props.Attributes do
			p:SetAttribute(k, v)
		end
	end
	if props.Tags then
		for _, t in props.Tags do
			CollectionService:AddTag(p, t)
		end
	end
	p.Parent = parent
	return p
end

-- Ellipsoid: a Part with a sphere SpecialMesh scaled to `size` (cheap rounded shapes).
function BuildKit.Ellipsoid(parent: Instance?, name: string, size: Vector3, cf: CFrame, color: Color3, extra: { [string]: any }?): Part
	local props: any = {
		Name = name,
		Size = size,
		CFrame = cf,
		Color = color,
		Mesh = { Type = Enum.MeshType.Sphere },
	}
	if extra then
		for k, v in extra do
			props[k] = v
		end
	end
	return BuildKit.Part(parent, props)
end

function BuildKit.Folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Invisible, non-colliding marker part used by gameplay services.
function BuildKit.Marker(parent: Instance, name: string, cf: CFrame, size: Vector3?, tags: { string }?, attrs: { [string]: any }?): Part
	return BuildKit.Part(parent, {
		Name = name,
		Size = size or Vector3.new(2, 2, 2),
		CFrame = cf,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Tags = tags,
		Attributes = attrs,
	})
end

-- Billboard/surface text helper.
function BuildKit.Sign(part: BasePart, text: string, face: Enum.NormalId, color: Color3?, textColor: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0.2
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = color or BuildKit.Palette.Dark
	label.BackgroundTransparency = color and 0 or 1
	label.TextColor3 = textColor or Color3.new(1, 1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = BuildKit.Palette.Dark
	stroke.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.Parent = label
	label.Parent = gui
	gui.Parent = part
	return label
end

-- Weld every BasePart in `model` to `root` (WeldConstraints keep current offsets).
function BuildKit.WeldAll(model: Instance, root: BasePart)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= root then
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = d
			w.Parent = d
		end
	end
end

return BuildKit
