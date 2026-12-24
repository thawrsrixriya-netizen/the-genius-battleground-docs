--!strict
-- Plays an Animation from ReplicatedStorage.Animations on a character. Server only.

local CombatAnimation = {}

-- Returns nil and plays nothing while the AnimationId is empty. Stop a looped track yourself.
function CombatAnimation.Play(character: Model, animation: Animation, looped: boolean): AnimationTrack?
	local animator = character:FindFirstChild("Animator", true) :: Animator?
	if animation.AnimationId == "" or not animator then
		return nil
	end
	local track = animator:LoadAnimation(animation)
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = looped
	track.Ended:Once(function()
		track:Destroy()
	end)
	track:Play()
	return track
end

return CombatAnimation
