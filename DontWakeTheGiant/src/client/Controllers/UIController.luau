--!nonstrict
-- Builds the ScreenGui, wires HUD/menus/overlays to server events, scales the UI for every
-- screen size, and handles lobby menu stands + the VIP gate.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Constants = require(ReplicatedStorage.Shared.Constants)
local ClientState = require(script.Parent.Parent.ClientState)
local Hud = require(script.Parent.Parent.UI.Hud)
local Menus = require(script.Parent.Parent.UI.Menus)
local Overlays = require(script.Parent.Parent.UI.Overlays)

local player = Players.LocalPlayer

local UIController = {}
UIController.Hud = nil :: any
UIController.Menus = nil :: any
UIController.Overlays = nil :: any

local settingsThread: thread? = nil

function UIController.Start(input: any, audio: any, tutorial: any)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)

	local gui = Instance.new("ScreenGui")
	gui.Name = "DWTG_UI"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Responsive scale: 1.0 at 1280x720, clamped for phones and 4K.
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local function rescale()
		local vp = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.55, 1.35)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()

	local overlays = Overlays.Build(gui)
	local menus
	local function notify(text: string, kind: string?)
		overlays.Toast(text, kind)
	end
	local function onSettingsChanged(settings: any)
		if settings.ReplayTutorial then
			tutorial.Replay()
			return
		end
		audio.ApplySettings(settings)
		if settingsThread then
			pcall(task.cancel, settingsThread)
		end
		settingsThread = task.delay(0.6, function()
			settingsThread = nil
			ClientState.Request("UpdateSettings", settings)
		end)
	end
	menus = Menus.Build(gui, notify, onSettingsChanged)
	local hud = Hud.Build(gui, {
		OpenMenu = function(name)
			menus.Open(name)
		end,
		Action = input.Action,
		DeviceHint = input.Hint,
	})
	UIController.Hud, UIController.Menus, UIController.Overlays = hud, menus, overlays
	input.MenuOpen = menus.IsOpen
	input.CloseMenu = menus.Close

	ClientState.Remote("Notify").OnClientEvent:Connect(function(text, kind)
		if typeof(text) == "string" then
			notify(text, kind)
		end
	end)
	ClientState.Remote("NoiseEvent").OnClientEvent:Connect(function(data)
		if type(data) == "table" and data.Text then
			hud.PushNoise(data.Text, data.Amount or 0)
		end
	end)
	ClientState.Remote("RoundResults").OnClientEvent:Connect(function(data)
		if type(data) == "table" then
			menus.Close()
			overlays.ShowResults(data)
		end
	end)

	-- Menus close automatically when a round starts for this player.
	ClientState.GameState:GetAttributeChangedSignal("RoundState"):Connect(function()
		if ClientState.RoundState() == "PreparingRound" and player:GetAttribute("Participant") then
			menus.Close()
		end
	end)

	-- Lobby menu stands (ProximityPrompts on parts tagged MenuStand).
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local part = prompt.Parent
		if part and CollectionService:HasTag(part, Constants.Tags.MenuStand) then
			local menu = part:GetAttribute("Menu")
			if typeof(menu) == "string" then
				menus.Open(menu)
			end
		end
	end)

	-- VIP gate: owners walk through it locally (their character physics is client-owned).
	local function updateGate()
		local vip = player:GetAttribute("VIP") == true
		for _, gate in CollectionService:GetTagged("DWTG_VipGate") do
			if gate:IsA("BasePart") then
				gate.CanCollide = not vip
			end
		end
	end
	player:GetAttributeChangedSignal("VIP"):Connect(updateGate)
	CollectionService:GetInstanceAddedSignal("DWTG_VipGate"):Connect(updateGate)
	updateGate()

	-- Loading screen: hide once the profile arrives (or after a timeout).
	local hidden = false
	local function hideLoading()
		if not hidden then
			hidden = true
			overlays.HideLoading()
		end
	end
	ClientState.ProfileChanged:Connect(function(p)
		if p.Loaded then
			hideLoading()
		end
	end)
	if ClientState.Profile.Loaded then
		hideLoading()
	end
	task.delay(8, hideLoading)
	return overlays
end

return UIController
