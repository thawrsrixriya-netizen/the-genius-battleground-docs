local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local SwipePose=require(game:GetService("ReplicatedStorage"):WaitForChild("Client"):WaitForChild("SwipePose"))
local function decode(name)
local frames=game:GetService("HttpService"):JSONDecode(script:WaitForChild(name).Value)
for _,row in frames do
 for i=1,6 do
  row[i]=CFrame.new(table.unpack(row,i*7-6,i*7))
 end
 for i=42,7,-1 do row[i]=nil end
end
return frames
end
local standing=decode("R6_Dummy_Rig")
local running=decode("Run3")
local names={"Torso","Head","Left Arm","Right Arm","Left Leg","Right Leg"}
local cache={}
local flags={"Grabbed","Stunned","Blocking","Punching","Dashing","KnockedDown","GettingUp","UsingSkill","Vanished","Uppercut"}
local function bind(c)
 local h=c:FindFirstChildOfClass("Humanoid")
 local root=c:FindFirstChild("HumanoidRootPart")
 local torso=c:FindFirstChild("Torso")
 if not (h and root and torso) or h.RigType~=Enum.HumanoidRigType.R6 then return end
 local joints={}
 for i,n in names do
  local motor=(if i==1 then root else torso):FindFirstChild(({"RootJoint","Neck","Left Shoulder","Right Shoulder","Left Hip","Right Hip"})[i])
  if not motor or not motor:IsA("Motor6D") or not motor.Part1 or motor.Part1.Name~=n then return end
  joints[i]=motor
 end
 return {c=c,h=h,root=root,joints=joints,t=0}
end
local function locomotion(s)
 local h=s.h
 local state=h:GetState()
 if h.Health<=0 or h.FloorMaterial==Enum.Material.Air or h.Sit or h.Jump then return false end
 if state~=Enum.HumanoidStateType.Running and state~=Enum.HumanoidStateType.RunningNoPhysics then return false end
 local v=s.root.AssemblyLinearVelocity
 local speed=math.sqrt(v.X*v.X+v.Z*v.Z)
 -- The swipe of a punch lies on top of this pose, so it stays
 local swiping=SwipePose.IsActive(s.c)
 for _,key in flags do
  if (s.c:GetAttribute(key) or h:GetAttribute(key)) and not (swiping and key=="Punching") then return false end
 end
 local animator=h:FindFirstChildOfClass("Animator")
 if animator then
  for _,track in animator:GetPlayingAnimationTracks() do
   local p=track.Priority
   if p~=Enum.AnimationPriority.Core and p~=Enum.AnimationPriority.Idle and p~=Enum.AnimationPriority.Movement and track.WeightCurrent>.01 then return false end
  end
 end
 if speed>(s.clip==running and .25 or .6) then
  -- Client.MovementAnimation moves the character. Attribute OldRun on this script: use the old run here instead
  if not script:GetAttribute("OldRun") then return false end
  return running,math.clamp(speed/16,.55,1.55) * 0.75
 end
 return standing,1
end
Players.PlayerRemoving:Connect(function(p) cache[p]=nil end)
-- Restore before Animator evaluates, so we never accumulate offsets.
Run.PreAnimation:Connect(function()
 SwipePose.Restore()
 for _,s in cache do
  if s.base then
   for i,m in s.joints do
    if m.Parent and m.Transform:FuzzyEq(s.last[i],.0001) then m.Transform=s.base[i] end
   end
   s.base=nil
  end
 end
end)
Run.PreSimulation:Connect(function(dt)
 SwipePose.Restore()
 for _,p in Players:GetPlayers() do
  local c=p.Character
  local s=cache[p]
  if not c or not c.Parent then cache[p]=nil continue end
  if not s or s.c~=c or not s.root.Parent or not s.h.Parent then s=bind(c) cache[p]=s end
  if not s then continue end
  local frames,rate=locomotion(s)
  if not frames then s.clip=nil s.last=nil continue end
  if s.clip~=frames then
   s.from=s.last
   s.clip=frames
   s.age=0
   s.t=0
  end
  s.age+=dt
  local alpha=math.min(s.age/.1,1)
  if alpha==1 then s.from=nil end
  local pos=s.t*(if frames==running then 60 else 24)%(#frames-1)
  local i=math.floor(pos)+1
  s.t+=dt*rate
  s.base={}
  s.last={}
  for j,m in s.joints do
   if not m.Parent or not m.Enabled then cache[p]=nil break end
   local r=m.C0.Rotation
   local pose=frames[i][j]:Lerp(frames[i+1][j],pos%1)
   s.base[j]=m.Transform
   local start=(s.from and s.from[j]) or m.Transform
   m.Transform=start:Lerp(r:Inverse()*pose*r,alpha)
   s.last[j]=m.Transform
  end
 end
 SwipePose.Update()
end)
