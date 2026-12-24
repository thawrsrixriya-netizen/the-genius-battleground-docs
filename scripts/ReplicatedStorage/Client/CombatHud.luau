--!strict
-- Draws the combat HUD (StarterGui.CombatHud) on this player's screen. Client only. Display only: it decides no gameplay.
-- Every readyAt is a Workspace:GetServerTimeNow() time.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ICON_SPACING = 36 -- pixels between the centres of two cooldown icons
local ICON_FIRST_X = 16 -- pixels from the left edge of the area to the centre of the first icon
local SLIDE = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SHRINK = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local FLASH = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FILL = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local DESIGN_HEIGHT = 620 -- screen height at which the HUD has its design size
local MIN_SCALE, MAX_SCALE = 0.6, 1.6
local BOTTOM_MARGIN = 14
local ACTIVE_COLOR = Color3.fromRGB(90, 200, 255) -- outline and seconds of a slot whose skill is on
local ACTIVE_THICKNESS = 3
local TOUCH_TOP_MARGIN = 6

export type SlotName = "1" | "2" | "3" | "4" | "R"
-- Rotation: degrees clockwise, 0 = up. Ground: draws a line under the arrow (used for getting up from the ground)
export type Arrow = { Rotation: number, Ground: boolean? }

type Icon = { frame: Frame, readyAt: number, duration: number }
type SlotCooldown = { readyAt: number, duration: number }
type SlotActive = { activeUntil: number, color: Color3, thickness: number, textColor: Color3 } -- the looks to put back

local gui = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui"):WaitForChild("CombatHud") :: any
local root = gui:WaitForChild("Root")
local area = root:WaitForChild("Cooldowns")
local template = area:WaitForChild("IconTemplate")
local fill = root:WaitForChild("Ultimate"):WaitForChild("FillArea"):WaitForChild("Fill")
local slots = root:WaitForChild("Slots")

local icons: { [string]: Icon } = {}
local order: { string } = {} -- ids from left to right
local slotCooldowns: { [SlotName]: SlotCooldown } = {}
local slotActives: { [SlotName]: SlotActive } = {}

local CombatHud = {}

local function getX(index: number): number
	return ICON_FIRST_X + (index - 1) * ICON_SPACING
end

-- Red is the time left. The dark part grows clockwise from the top.
local function drawIcon(icon: Icon, now: number)
	local elapsed = 1 - math.clamp((icon.readyAt - now) / icon.duration, 0, 1)
	local angle = elapsed * 360
	local frame = icon.frame :: any
	frame.Right.Disc.Wedge.Rotation = math.min(angle, 180)
	frame.Left.Disc.Wedge.Rotation = math.max(angle, 180)
end

local function removeIcon(id: string)
	local icon = icons[id]
	icons[id] = nil
	table.remove(order, table.find(order, id) :: number)
	for index, other in order do
		TweenService:Create(icons[other].frame, SLIDE, { Position = UDim2.fromOffset(getX(index), 16) }):Play()
	end
	local shrink = TweenService:Create((icon.frame :: any).Scale, SHRINK, { Scale = 0.1 })
	shrink.Completed:Once(function()
		icon.frame:Destroy()
	end)
	shrink:Play()
end

-- Shows a round cooldown icon above the ultimate bar until readyAt. Calling it again with the same id updates that icon.
function CombatHud.ShowCooldown(id: string, arrow: Arrow, readyAt: number, duration: number)
	if duration <= 0 or readyAt <= Workspace:GetServerTimeNow() then
		return
	end
	local icon = icons[id]
	if icon then
		-- Used again: flash. A cooldown that only got shorter does not flash
		if readyAt > icon.readyAt then
			local flash = (icon.frame :: any).Flash
			flash.BackgroundTransparency = 0.35
			TweenService:Create(flash, FLASH, { BackgroundTransparency = 1 }):Play()
		end
		icon.readyAt, icon.duration = readyAt, duration
	else
		icon = { frame = template:Clone(), readyAt = readyAt, duration = duration }
		icons[id] = icon
		table.insert(order, id)
		icon.frame.Name = id
		icon.frame.Position = UDim2.fromOffset(getX(#order), 16)
	end
	local frame = icon.frame :: any
	frame.Arrow.Rotation = arrow.Rotation
	frame.Arrow.Position = UDim2.fromScale(0.5, if arrow.Ground then 0.44 else 0.5)
	frame.Arrow.Scale.Scale = if arrow.Ground then 0.8 else 1
	frame.Ground.Visible = arrow.Ground == true
	drawIcon(icon, Workspace:GetServerTimeNow())
	frame.Visible = true
	frame.Parent = area
end

-- Puts a skill in a slot. No arguments after the slot: empties it.
function CombatHud.SetSlot(slot: SlotName, skillName: string?, image: string?)
	local frame = slots["Slot" .. slot]
	frame.SkillName.Text = skillName or ""
	frame.Icon.Image = image or ""
	frame.Icon.Visible = image ~= nil
end

-- Darkens a slot until readyAt and shows the seconds left.
function CombatHud.ShowSlotCooldown(slot: SlotName, readyAt: number, duration: number)
	if duration > 0 then
		slotCooldowns[slot] = { readyAt = readyAt, duration = duration }
	end
end

-- Lights up a slot while its skill stays on, and shows the seconds left. nil turns it off early.
function CombatHud.ShowSlotActive(slot: SlotName, activeUntil: number?)
	local frame = slots["Slot" .. slot]
	local active = slotActives[slot]
	if activeUntil then
		if active then
			active.activeUntil = activeUntil
			return
		end
		slotActives[slot] = {
			activeUntil = activeUntil,
			color = frame.UIStroke.Color,
			thickness = frame.UIStroke.Thickness,
			textColor = frame.TimeLeft.TextColor3,
		}
		frame.UIStroke.Color = ACTIVE_COLOR
		frame.UIStroke.Thickness = ACTIVE_THICKNESS
		frame.TimeLeft.TextColor3 = ACTIVE_COLOR
	elseif active then
		slotActives[slot] = nil
		frame.UIStroke.Color = active.color
		frame.UIStroke.Thickness = active.thickness
		frame.TimeLeft.TextColor3 = active.textColor
		frame.TimeLeft.Visible = false
	end
end

local function formatSeconds(left: number): string
	return if left >= 10 then tostring(math.ceil(left)) else string.format("%.1f", left)
end

-- Fills the ultimate bar. share: 0 (empty) to 1 (ready).
function CombatHud.SetUltimate(share: number)
	share = math.clamp(share, 0, 1)
	fill.Visible = share > 0
	TweenService:Create(fill, FILL, { Size = UDim2.fromScale(share, 1) }):Play()
end

local function updateLayout()
	local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	root.Scale.Scale = math.clamp(gui.AbsoluteSize.Y / DESIGN_HEIGHT, MIN_SCALE, MAX_SCALE)
	-- On touch the bottom of the screen belongs to the thumbstick and the attack buttons
	root.AnchorPoint = Vector2.new(0.5, if isTouch then 0 else 1)
	root.Position = if isTouch then UDim2.new(0.5, 0, 0, TOUCH_TOP_MARGIN) else UDim2.new(0.5, 0, 1, -BOTTOM_MARGIN)
end

gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateLayout)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateLayout)
updateLayout()

RunService.PreRender:Connect(function()
	local now = Workspace:GetServerTimeNow()
	for index = #order, 1, -1 do
		local id = order[index]
		drawIcon(icons[id], now)
		if now >= icons[id].readyAt then
			removeIcon(id)
		end
	end
	for slot, cooldown in slotCooldowns do
		local frame = slots["Slot" .. slot]
		local left = cooldown.readyAt - now
		frame.Shade.Visible = left > 0
		frame.TimeLeft.Visible = left > 0
		if left > 0 then
			frame.Shade.Size = UDim2.fromScale(1, math.min(left / cooldown.duration, 1))
			frame.TimeLeft.Text = formatSeconds(left)
		else
			slotCooldowns[slot] = nil
		end
	end
	for slot, active in slotActives do
		local left = active.activeUntil - now
		if left > 0 then
			local label = slots["Slot" .. slot].TimeLeft
			label.Visible = true
			label.Text = formatSeconds(left)
		else
			CombatHud.ShowSlotActive(slot, nil)
		end
	end
	-- This slot is too small for a name and a number
	slots.SlotR.SkillName.Visible = not slots.SlotR.TimeLeft.Visible
end)

return CombatHud
