local storage=game:GetService("ReplicatedStorage")
local hit=storage:WaitForChild("DashPunchImpact")
local layers={}
for i,id in {"140626490819228","76480907438192"} do
 local sound=Instance.new("Sound")
 sound.Name="DashImpact"..i
 sound.SoundId="rbxassetid://"..id
 sound.Volume=if i==1 then 1.15 else 0.38
 sound.RollOffMinDistance=8
 sound.RollOffMaxDistance=85
 sound.Parent=script
 table.insert(layers,sound)
end
hit.OnClientEvent:Connect(function(target)
 if not target then return end
 local root=target:FindFirstChild("HumanoidRootPart") or target:FindFirstChild("Torso")
 if not root then return end
 local ring=script.ImpactRing:Clone()
 local point=Instance.new("Attachment")
 point.Name="DashPunchRing"
 point.Parent=root
 ring.Parent=point
 ring:Emit(1)
 game:GetService("Debris"):AddItem(point,ring.Lifetime.Max+.1)
 for _,layer in layers do
  local sound=layer:Clone()
  sound.Parent=root
  sound:Play()
  game:GetService("Debris"):AddItem(sound,6)
 end
end)
local players=game:GetService("Players")
local start=layers[1]:Clone()
start.Volume=0.65
start.Name="ForwardDashStart"
start.SoundId="rbxassetid://100028253760589"
start.Parent=script
local function watch(c)
 local active
 local function stop()
  if not active then return end
  for _,v in active:GetChildren() do
   if v:IsA("ParticleEmitter") then v.Enabled=false end
  end
  game:GetService("Debris"):AddItem(active,1.6)
  active=nil
 end
 c.AncestryChanged:Connect(function() if not c:IsDescendantOf(workspace) then stop() end end)
 c:GetAttributeChangedSignal("Dashing"):Connect(function()
  if c:GetAttribute("Dashing")~="Forward" then stop() return end
  local root=c:FindFirstChild("HumanoidRootPart")
  if not root then return end
  local dust=script.ForwardDust:Clone()
  stop()
  active=dust
  dust.CFrame=CFrame.new(0,-2.5,0)*CFrame.Angles(0,0,math.pi/2)
  dust.Parent=root
  for _,emitter in dust:GetChildren() do
   if emitter:IsA("ParticleEmitter") then
    emitter.LockedToPart=false
    emitter.Enabled=true
    emitter:Emit(emitter:GetAttribute("EmitCount") or 10)
   end
  end
  local sound=start:Clone()
  sound.Parent=root
  sound:Play()
  sound.Ended:Once(function() sound:Destroy() end)
  game:GetService("Debris"):AddItem(sound,10)
 end)
end
local function bind(p)
 p.CharacterAdded:Connect(watch)
 if p.Character then watch(p.Character) end
end
players.PlayerAdded:Connect(bind)
for _,p in players:GetPlayers() do bind(p) end
game:GetService("ContentProvider"):PreloadAsync({start,layers[1],layers[2]})
