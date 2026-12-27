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
local leftDash=decode("R6__Dashleft")
-- Reflect in torso-local X before converting to Motor6D axes.
local rightDash={}
for i,row in leftDash do
 local mirrored={}
 for j,src in {1,2,4,3,6,5} do
  local x,y,z,a,b,c,d,e,f,g,h,k=row[src]:GetComponents()
  mirrored[j]=CFrame.new(-x,y,z,a,-b,-c,-d,e,f,-g,h,k)
 end
 rightDash[i]=mirrored
end
local forwardDash=decode("R6__Dash")
local dashClips={Forward=forwardDash,Left=leftDash,Right=rightDash}
local dashConfig=require(game.ReplicatedStorage.Shared.CombatConfig).Dash
local durations={[forwardDash]=(#forwardDash-1)/24,[leftDash]=dashConfig.Left.Duration,[rightDash]=dashConfig.Right.Duration}
local shock=decode("PairAttacker")
local victim=decode("PairVictim")
local standing=decode("R6_Dummy_Rig")
local running=decode("Run3") -- the name in the game is longer; shortened here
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
local pairsHeld={}
local cfg=require(game.ReplicatedStorage.Shared.CombatConfig).Skills.ShockGrab
game.ReplicatedStorage.Remotes.SkillEffect.OnClientEvent:Connect(function(user,target,duration)
 if not user or not target or not duration or math.abs(duration-cfg.PullTime-cfg.HoldTime)>.01 then return end
 local v=bind(target)
 if v then v.user=user v.started=os.clock() pairsHeld[target]=v end
end)
local function victimPose()
 for c,v in pairsHeld do
  local elapsed=os.clock()-v.started
  if not c.Parent or v.h.Health<=0 or elapsed>2.55 or (elapsed>.12 and not c:GetAttribute("Grabbed")) then pairsHeld[c]=nil continue end
  local p=Players:GetPlayerFromCharacter(v.user)
  local clock=p and cache[p] and cache[p].grabTime or elapsed+cfg.WindUp
  local pos=math.clamp(clock*24,0,62)
  local i=math.floor(pos)+1
  v.saved={}
  for j,m in v.joints do
   if not m.Enabled or not m.Parent then continue end
   local r=m.C0.Rotation
   local pose=victim[i][j]:Lerp(victim[i+1][j],pos%1)
   local goal=m.Transform:Lerp(r:Inverse()*pose*r,math.min(1,elapsed/.09))
   v.saved[m]={m.Transform,goal}
   m.Transform=goal
  end
 end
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
local reactions={}
local function restoreReaction(q)
 if not q.saved then return end
 for motor,pair in q.saved do
  if motor.Parent and motor.Transform:FuzzyEq(pair[2],.0001) then motor.Transform=pair[1] end
 end
 q.saved=nil
end
game.ReplicatedStorage:WaitForChild("TGBPunchRecoil").OnClientEvent:Connect(function(target,attacker)
 if not target or not attacker then return end
 local root=target:FindFirstChild("HumanoidRootPart")
 local other=attacker:FindFirstChild("HumanoidRootPart")
 if not root or not other then return end
 local d=(root.Position-other.Position)*Vector3.new(1,0,1)
 local q=reactions[target] or {}
 q.dir=if d.Magnitude>.05 then d.Unit else other.CFrame.LookVector
 q.start=os.clock()
 reactions[target]=q
end)
local function applyReaction()
 for c,q in reactions do
  local u=(os.clock()-q.start)/.32
  local root=c:FindFirstChild("HumanoidRootPart")
  local torso=c:FindFirstChild("Torso")
  local joint=root and root:FindFirstChild("RootJoint")
  local l=torso and torso:FindFirstChild("Left Hip")
  local r=torso and torso:FindFirstChild("Right Hip")
  local h=c:FindFirstChildOfClass("Humanoid")
  if u>=1 or not c.Parent or not h or h.Health<=0 or c:GetAttribute("KnockedDown") or not (joint and l and r and joint.Enabled and l.Enabled and r.Enabled) then reactions[c]=nil continue end
  local k=if u<.22 then math.sin(u/.22*math.pi/2) else .5+.5*math.cos((u-.22)/.78*math.pi)
  local body=root.CFrame*joint.C0*joint.Transform*joint.C1:Inverse()
  local axis=body:VectorToObjectSpace(Vector3.yAxis:Cross(q.dir))
  local delta=CFrame.new(0,-1,0)*CFrame.fromAxisAngle(axis,math.rad(19)*k)*CFrame.new(0,1,0)
  q.saved={}
  local function put(m,v)
   q.saved[m]={m.Transform,v}
   m.Transform=v
  end
  put(joint,joint.Transform*joint.C1:Inverse()*delta*joint.C1)
  for _,hip in {l,r} do
   put(hip,hip.C0:Inverse()*delta:Inverse()*hip.C0*hip.Transform)
  end
 end
end
Run.PreAnimation:Connect(function()
 for _,v in pairsHeld do restoreReaction(v) end
 for _,q in reactions do restoreReaction(q) end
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
  local direction=c:GetAttribute("Dashing")
  if dashClips[direction] and s.h.Health>0 and not c:GetAttribute("Stunned") and not c:GetAttribute("KnockedDown") then
   frames,rate=dashClips[direction],1
  end
  local stamp=c:GetAttribute("ForwardImpactAt")
  if stamp and stamp~=s.impactStamp then
   s.impactStamp=stamp
   if workspace:GetServerTimeNow()-stamp<.5 then s.hold=.20 end
  end
  if s.hold and ((direction and direction~="Forward") or s.h.Health<=0 or c:GetAttribute("KnockedDown") or c:GetAttribute("Stunned") or c:GetAttribute("Punching") or c:GetAttribute("UsingSkill")) then s.hold=nil end
  local impact=s.hold~=nil
  if impact then
   frames,rate=forwardDash,1
   s.hold-=dt
   if s.hold<=0 then s.hold=nil end
  end
  -- Keep the visual recovery independent of the forward travel and miss cooldown.
  if direction~="Forward" then s.finishedForward=nil end
  if impact then s.finishedForward=nil end
  if not impact and s.clip==forwardDash and s.age>=durations[forwardDash] then
   s.finishedForward=true
  end
  if not impact and ((s.finishedForward and direction=="Forward") or
     (not frames and not direction and (s.clip==forwardDash or (s.fade==.55 and s.from)))) and
     s.h.Health>0 and not c:GetAttribute("KnockedDown") and not c:GetAttribute("Grabbed") and
     not c:GetAttribute("Punching") and not c:GetAttribute("UsingSkill") and not c:GetAttribute("Blocking") and
     s.h.FloorMaterial~=Enum.Material.Air then
   frames,rate=standing,1
  end
  local skill=c:GetAttribute("UsingSkill")
  local grabbing=skill=="ShockGrab"
  if grabbing and not s.grabbing then s.grabTime=0 end
  if s.grabbing and not grabbing then
   if s.grabTime and s.grabTime>2.4 then s.grabTime=2.6 else s.grabTime=nil end
  end
  s.grabbing=grabbing
  if direction or impact or (skill and not grabbing) or c:GetAttribute("KnockedDown") or c:GetAttribute("Stunned") or c:GetAttribute("Grabbed") or c:GetAttribute("Punching") or s.h.Health<=0 then s.grabTime=nil end
  if s.grabTime then
   s.grabTime+=dt
   if grabbing then s.grabTime=math.min(s.grabTime,2.6) end
   if s.grabTime<=(#shock-1)/24 then frames,rate=shock,1 else s.grabTime=nil end
  end
  s.lockImpact=impact
  if not frames then s.clip=nil s.last=nil continue end
  if s.clip~=frames then
   s.fade=if s.clip==forwardDash and not durations[frames] then .55 elseif durations[s.clip] then .32 elseif durations[frames] then .045 else .1
   s.from=s.last
   s.clip=frames
   s.age=0
   s.t=0
  end
  s.age+=dt
  if impact then s.age=durations[forwardDash] end
  local alpha=math.min(s.age/s.fade,1)
  if s.fade==.32 or s.fade==.55 then alpha=alpha*alpha*(3-2*alpha) end
  if alpha==1 then s.from=nil end
  local pos=s.t*(if frames==running then 60 else 24)%(#frames-1)
  if durations[frames] then pos=math.min(s.age/durations[frames],1)*(#frames-1) end
  if frames==shock then pos=s.grabTime*24 end
  local i=math.min(math.floor(pos)+1,#frames-1)
  s.t+=dt*rate
  s.base={}
  s.last={}
  for j,m in s.joints do
   if not m.Parent or not m.Enabled then cache[p]=nil break end
   local r=m.C0.Rotation
   local pose=frames[i][j]:Lerp(frames[i+1][j],pos-i+1)
   s.base[j]=m.Transform
   local start=(s.from and s.from[j]) or m.Transform
   m.Transform=start:Lerp(r:Inverse()*pose*r,alpha)
   s.last[j]=m.Transform
  end
 end
 SwipePose.Update()
 for _,state in cache do
  if state.lockImpact and state.last then
   for j,motor in state.joints do
    if motor.Parent and motor.Enabled and state.last[j] then motor.Transform=state.last[j] end
   end
  end
 end
 applyReaction()
 victimPose()
end)
