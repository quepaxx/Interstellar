--!strict
-- Reusable UI components (native Roblox GUI). ForgeGUI-generated images are plugged in via
-- Shared.Config.UIAssets; when an asset id is empty the component draws a styled fallback.

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Theme)
local UIAssets = require(ReplicatedStorage.Shared.Config.UIAssets)

local C = Theme.Colors
local Kit = {}

Kit.OnClick = nil :: ((() -> ())?) -- AudioController hooks a click sound here

function Kit.Corner(parent: Instance, radius: UDim?)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius or Theme.Corner
	c.Parent = parent
	return c
end

function Kit.Stroke(parent: Instance, color: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or C.Dark
	s.Thickness = thickness or Theme.Stroke
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function Kit.TextStroke(parent: Instance, color: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or C.Dark
	s.Thickness = thickness or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = parent
	return s
end

function Kit.Gradient(parent: Instance, top: Color3, bottom: Color3)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = 90
	g.Parent = parent
	return g
end

function Kit.Padding(parent: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, px)
	p.PaddingBottom = UDim.new(0, px)
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.Parent = parent
	return p
end

function Kit.List(parent: Instance, dir: Enum.FillDirection?, padding: number?, hAlign: Enum.HorizontalAlignment?, vAlign: Enum.VerticalAlignment?)
	local l = Instance.new("UIListLayout")
	l.FillDirection = dir or Enum.FillDirection.Vertical
	l.Padding = UDim.new(0, padding or 8)
	l.HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Center
	l.VerticalAlignment = vAlign or Enum.VerticalAlignment.Top
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

function Kit.Frame(parent: Instance?, props: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = C.Panel
	if props then
		for k, v in props do
			(f :: any)[k] = v
		end
	end
	f.Parent = parent
	return f
end

function Kit.Panel(parent: Instance?, size: UDim2, color: Color3?): Frame
	local f = Kit.Frame(parent, { Size = size, BackgroundColor3 = color or C.Panel })
	Kit.Corner(f)
	Kit.Stroke(f, C.Dark, 4)
	return f
end

function Kit.Label(parent: Instance?, text: string, size: UDim2, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Font = Theme.Font
	l.Text = text
	l.TextColor3 = C.Text
	l.TextScaled = true
	l.RichText = true
	local cons = Instance.new("UITextSizeConstraint")
	cons.MaxTextSize = 48
	cons.MinTextSize = 8
	cons.Parent = l
	if props then
		for k, v in props do
			if k ~= "NoStroke" then
				(l :: any)[k] = v
			end
		end
	end
	if not (props and props.NoStroke) then
		Kit.TextStroke(l)
	end
	l.Parent = parent
	return l
end

local function pressFx(btn: GuiButton)
	local scale = Instance.new("UIScale")
	scale.Parent = btn
	local function to(v: number)
		TweenService:Create(scale, TweenInfo.new(0.08, Enum.EasingStyle.Quad), { Scale = v }):Play()
	end
	btn.MouseEnter:Connect(function()
		to(1.05)
	end)
	btn.MouseLeave:Connect(function()
		to(1)
	end)
	btn.SelectionGained:Connect(function()
		to(1.06)
	end)
	btn.SelectionLost:Connect(function()
		to(1)
	end)
	btn.MouseButton1Down:Connect(function()
		to(0.94)
	end)
	btn.MouseButton1Up:Connect(function()
		to(1.04)
	end)
end

-- Chunky cartoon button. `onClick` runs on activation from mouse, touch or gamepad.
function Kit.Button(parent: Instance?, text: string, size: UDim2, color: Color3?, onClick: (() -> ())?): TextButton
	local base = color or C.Teal
	local b = Instance.new("TextButton")
	b.Size = size
	b.BackgroundColor3 = base
	b:SetAttribute("BaseColor", base)
	b.AutoButtonColor = false
	b.Font = Theme.Font
	b.Text = text
	b.TextColor3 = C.Text
	b.TextScaled = true
	b.Selectable = true
	local cons = Instance.new("UITextSizeConstraint")
	cons.MaxTextSize = 34
	cons.Parent = b
	Kit.Corner(b, Theme.CornerSmall)
	Kit.Stroke(b, C.Dark, 3)
	Kit.TextStroke(b)
	Kit.Gradient(b, Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 215))
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = b
	pressFx(b)
	if onClick then
		b.Activated:Connect(function()
			if Kit.OnClick then
				Kit.OnClick()
			end
			onClick()
		end)
	end
	b.Parent = parent
	return b
end

function Kit.SetButtonEnabled(b: TextButton, enabled: boolean, color: Color3?)
	local base = (color or b:GetAttribute("BaseColor") or b.BackgroundColor3) :: Color3
	b.Active = enabled
	b.AutoButtonColor = false
	b:SetAttribute("Enabled", enabled)
	b.BackgroundColor3 = enabled and base or C.Muted
end

-- Icon: ForgeGUI image if configured, otherwise a coloured circle with a short glyph.
function Kit.Icon(parent: Instance?, key: string, size: UDim2, fallbackColor: Color3?, glyph: string?): GuiObject
	local id = (UIAssets.Icons :: any)[key]
	if id and id ~= "" then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = size
		img.Image = id
		img.ScaleType = Enum.ScaleType.Fit
		img.Parent = parent
		return img
	end
	local f = Kit.Frame(parent, { Size = size, BackgroundColor3 = fallbackColor or C.Gold })
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.Parent = f
	Kit.Corner(f, UDim.new(1, 0))
	Kit.Stroke(f, C.Dark, 3)
	Kit.Label(f, glyph or string.sub(key, 1, 1), UDim2.fromScale(1, 1), { Position = UDim2.fromScale(0, 0) })
	return f
end

-- Horizontal progress bar. Returns (frame, setFn(fraction, color?)).
function Kit.Bar(parent: Instance?, size: UDim2, color: Color3, bg: Color3?)
	local frame = Kit.Frame(parent, { Size = size, BackgroundColor3 = bg or C.DarkSoft })
	Kit.Corner(frame, UDim.new(1, 0))
	Kit.Stroke(frame, C.Dark, 3)
	local fill = Kit.Frame(frame, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, Name = "Fill" })
	Kit.Corner(fill, UDim.new(1, 0))
	Kit.Gradient(fill, Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 210))
	local function set(fraction: number, newColor: Color3?)
		fraction = math.clamp(fraction, 0, 1)
		TweenService:Create(fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(fraction, 1) }):Play()
		fill.Visible = fraction > 0.005
		if newColor then
			fill.BackgroundColor3 = newColor
		end
	end
	return frame, set
end

-- Modal window with title + close button + scrolling body. Returns (root, body, close).
function Kit.Window(parent: Instance, title: string, accent: Color3, onClose: () -> ())
	local root = Kit.Frame(parent, {
		Name = "Window_" .. title,
		Size = UDim2.fromScale(0.62, 0.72),
		Position = UDim2.fromScale(0.5, 0.52),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = accent,
		Visible = false,
	})
	local sizeCons = Instance.new("UISizeConstraint")
	sizeCons.MaxSize = Vector2.new(980, 640)
	sizeCons.MinSize = Vector2.new(300, 260)
	sizeCons.Parent = root
	Kit.Corner(root, UDim.new(0, 22))
	Kit.Stroke(root, C.Dark, 5)
	Kit.Label(root, title, UDim2.new(0.7, 0, 0, 54), {
		Position = UDim2.new(0.5, 0, 0, -26),
		AnchorPoint = Vector2.new(0.5, 0),
		TextColor3 = C.Gold,
		ZIndex = 3,
	})
	local close = Kit.Button(root, "X", UDim2.fromOffset(48, 48), C.Red, onClose)
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Position = UDim2.new(1, -6, 0, 6)
	close.ZIndex = 4
	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.BackgroundColor3 = Color3.fromRGB(235, 228, 255)
	body.BorderSizePixel = 0
	body.Size = UDim2.new(1, -28, 1, -50)
	body.Position = UDim2.new(0, 14, 0, 36)
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollBarThickness = 8
	body.ScrollBarImageColor3 = C.Dark
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.Selectable = false
	Kit.Corner(body, UDim.new(0, 14))
	Kit.Padding(body, 12)
	body.Parent = root
	return root, body, close
end

return Kit
