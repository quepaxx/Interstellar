--!nonstrict
-- Cross-platform input via ContextActionService.
--   PC:      Shift sprint (hold), C crouch (toggle), G drop, 1/2/3 sabotage, Space leaves hiding
--   Console: L3 sprint (toggle), B crouch (toggle), Y drop, D-pad sabotage, A leaves hiding
--   Mobile:  on-screen HUD buttons call Action(); interaction uses built-in ProximityPrompts
-- The client only REQUESTS modes; the server decides speed/stamina.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local ClientState = require(script.Parent.Parent.ClientState)

local player = Players.LocalPlayer

local InputController = {}
InputController.MenuOpen = nil :: (() -> boolean)?
InputController.CloseMenu = nil :: (() -> ())?

local desiredMode = "Walk"

local function sendMode(mode: string)
	desiredMode = mode
	ClientState.Fire("MoveMode", mode)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.CameraOffset = mode == "Crouch" and Vector3.new(0, -1.4, 0) or Vector3.zero
	end
end

function InputController.Action(name: string, down: boolean?)
	if name == "ToggleSprint" then
		sendMode(desiredMode == "Sprint" and "Walk" or "Sprint")
	elseif name == "SprintDown" then
		sendMode("Sprint")
	elseif name == "SprintUp" then
		if desiredMode == "Sprint" then
			sendMode("Walk")
		end
	elseif name == "ToggleCrouch" then
		sendMode(desiredMode == "Crouch" and "Walk" or "Crouch")
	elseif name == "Drop" then
		ClientState.Fire("DropLoot")
	elseif name == "ExitHide" then
		ClientState.Fire("ExitHide")
	elseif string.sub(name, 1, 5) == "Trap_" then
		ClientState.Fire("PlaceTrap", string.sub(name, 6))
	end
end

-- Short key label for HUD hints based on the last input device.
function InputController.Hint(action: string): string
	local last = UserInputService:GetLastInputType()
	local gamepad = last.Name:sub(1, 7) == "Gamepad"
	if UserInputService.TouchEnabled and not gamepad and not UserInputService.KeyboardEnabled then
		return ""
	end
	local map = gamepad and {
		Trap_SqueakyToy = "[DL]",
		Trap_BananaPeel = "[DU]",
		Trap_FakeTreasure = "[DR]",
	} or {
		Trap_SqueakyToy = "[1]",
		Trap_BananaPeel = "[2]",
		Trap_FakeTreasure = "[3]",
	}
	return map[action] or ""
end

local function bind(name: string, fn: (Enum.UserInputState, InputObject) -> (), ...: any)
	ContextActionService:BindAction(name, function(_, state, input)
		if InputController.MenuOpen and InputController.MenuOpen() and name ~= "DWTG_CloseMenu" then
			return Enum.ContextActionResult.Pass
		end
		fn(state, input)
		return Enum.ContextActionResult.Pass
	end, false, ...)
end

function InputController.Start()
	bind("DWTG_Sprint", function(state, input)
		if input.KeyCode == Enum.KeyCode.ButtonL3 then
			if state == Enum.UserInputState.Begin then
				InputController.Action("ToggleSprint")
			end
		elseif state == Enum.UserInputState.Begin then
			InputController.Action("SprintDown")
		elseif state == Enum.UserInputState.End then
			InputController.Action("SprintUp")
		end
	end, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
	bind("DWTG_Crouch", function(state)
		if state == Enum.UserInputState.Begin then
			InputController.Action("ToggleCrouch")
		end
	end, Enum.KeyCode.C, Enum.KeyCode.ButtonB)
	bind("DWTG_Drop", function(state)
		if state == Enum.UserInputState.Begin then
			InputController.Action("Drop")
		end
	end, Enum.KeyCode.G, Enum.KeyCode.ButtonY)
	bind("DWTG_Trap1", function(state)
		if state == Enum.UserInputState.Begin then
			InputController.Action("Trap_SqueakyToy")
		end
	end, Enum.KeyCode.One, Enum.KeyCode.DPadLeft)
	bind("DWTG_Trap2", function(state)
		if state == Enum.UserInputState.Begin then
			InputController.Action("Trap_BananaPeel")
		end
	end, Enum.KeyCode.Two, Enum.KeyCode.DPadUp)
	bind("DWTG_Trap3", function(state)
		if state == Enum.UserInputState.Begin then
			InputController.Action("Trap_FakeTreasure")
		end
	end, Enum.KeyCode.Three, Enum.KeyCode.DPadRight)
	bind("DWTG_Unhide", function(state)
		if state == Enum.UserInputState.Begin and player:GetAttribute("Hidden") then
			InputController.Action("ExitHide")
		end
	end, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)

	-- Menus close with B / Escape-like keys (only while a menu is open).
	ContextActionService:BindActionAtPriority("DWTG_CloseMenu", function(_, state)
		if InputController.MenuOpen and InputController.MenuOpen() then
			if state == Enum.UserInputState.Begin and InputController.CloseMenu then
				InputController.CloseMenu()
			end
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB, Enum.KeyCode.Backspace)

	-- Re-apply crouch camera after respawn; server resets mode to Walk.
	player.CharacterAdded:Connect(function()
		desiredMode = "Walk"
	end)
	player:GetAttributeChangedSignal("MoveMode"):Connect(function()
		local mode = player:GetAttribute("MoveMode")
		if mode and mode ~= desiredMode and mode == "Walk" then
			-- Server forced walk (e.g. stamina ran out).
			desiredMode = "Walk"
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.CameraOffset = Vector3.zero
			end
		end
	end)
end

return InputController
