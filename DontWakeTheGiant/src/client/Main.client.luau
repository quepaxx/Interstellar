--!nonstrict
-- Client entry point.

local ClientState = require(script.Parent.ClientState)
local Controllers = script.Parent.Controllers

local InputController = require(Controllers.InputController)
local AudioController = require(Controllers.AudioController)
local EffectsController = require(Controllers.EffectsController)
local MonsterAnimator = require(Controllers.MonsterAnimator)
local SpectatorController = require(Controllers.SpectatorController)
local TutorialController = require(Controllers.TutorialController)
local UIController = require(Controllers.UIController)
local Kit = require(script.Parent.UI.Kit)

ClientState.Start()
InputController.Start()
AudioController.Start()
local overlays = UIController.Start(InputController, AudioController, TutorialController)
Kit.OnClick = function()
	AudioController.Play("Click")
end
EffectsController.Overlays = overlays
EffectsController.Audio = AudioController
EffectsController.Hud = UIController.Hud
EffectsController.Start()
MonsterAnimator.Start()
SpectatorController.Start(overlays)
TutorialController.Start(overlays)
