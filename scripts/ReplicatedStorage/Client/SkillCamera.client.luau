--!strict
-- Turns this player's camera when a skill turns their character around, so that it looks at the target again.
-- Without this, shift lock would turn the body back to the old direction, and walking forward would lead away from the target.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local cameraRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TurnCamera") :: RemoteEvent

local STEP_NAME = "SkillCamera"
local TURN_TIME = 0.12 -- seconds

-- direction is where the camera should look, seen from above. Its height and zoom stay as they are.
cameraRemote.OnClientEvent:Connect(function(direction: Vector3)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local _, yaw = camera.CFrame:ToOrientation()
	local wanted = math.atan2(-direction.X, -direction.Z)
	local total = (wanted - yaw + math.pi) % (2 * math.pi) - math.pi
	local done = 0

	RunService:UnbindFromRenderStep(STEP_NAME)
	-- Before ShiftLock and the default camera script, which both start from where the camera looks.
	-- Only the difference is added, so the player can still move the mouse meanwhile
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value - 2, function(dt: number)
		local step = math.clamp(total * dt / TURN_TIME, -math.abs(total - done), math.abs(total - done))
		done += step
		local focus = camera.Focus.Position
		camera.CFrame = CFrame.new(focus) * CFrame.Angles(0, step, 0) * CFrame.new(-focus) * camera.CFrame
		if math.abs(total - done) < 0.001 then
			RunService:UnbindFromRenderStep(STEP_NAME)
		end
	end)
end)
