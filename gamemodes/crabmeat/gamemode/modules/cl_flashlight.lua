-- Integrated Better Flashlight arm pose, finger grip and stock flashlight prop.
-- The original uploaded script used these same left-arm/finger pose values and model.
local C=Crabmeat
local FL_MODEL="models/maxofs2d/lamp_flashlight.mdl"
local RAISE=0.3
local FINGERS={
    {"Finger0",8},{"Finger01",15},{"Finger02",15},
    {"Finger1",30},{"Finger11",45},{"Finger12",35},
    {"Finger2",30},{"Finger21",45},{"Finger22",35},
    {"Finger3",30},{"Finger31",45},{"Finger32",35},
    {"Finger4",30},{"Finger41",45},{"Finger42",35}
}
local states={}
local function state(ply)
    local s=states[ply]
    if not s then s={a=0,modelName=ply:GetModel(),saved={}}; states[ply]=s end
    return s
end
local function restore(ply,s)
    if IsValid(ply) and s.modelName==ply:GetModel() then
        for id,ang in pairs(s.saved) do ply:ManipulateBoneAngles(id,ang) end
    end
    s.saved={}
end
local function setAngle(ply,s,name,ang)
    local id=ply:LookupBone("ValveBiped.Bip01_L_"..name)
    if id==nil then return end
    if not s.saved[id] then s.saved[id]=ply:GetManipulateBoneAngles(id) end
    local base=s.saved[id]
    ply:ManipulateBoneAngles(id,Angle(base.p+ang.p,base.y+ang.y,base.r+ang.r))
end
local function remove(ply,s)
    restore(ply,s)
    if IsValid(s.flash) then s.flash:Remove() end
    states[ply]=nil
end

hook.Add("Think","Crabmeat.FlashlightPose",function()
    for _,ply in ipairs(player.GetAll()) do
        local s=state(ply)
        if s.modelName~=ply:GetModel() then
            restore(ply,s)
            s.modelName=ply:GetModel()
        end
        local up=ply:Alive() and ply:GetNWBool("CrabmeatLightRaised") and not ply:GetNWBool("CrabmeatCarryTwo")
        s.a=math.Approach(s.a,up and 1 or 0,FrameTime()/RAISE)
        local localVM=ply==LocalPlayer() and C.UseNativeViewModel(ply,C.GetViewAngle and C.GetViewAngle() or ply:EyeAngles())
        if s.a>0 and not localVM then
            local a=s.a*s.a*(3-2*s.a)
            local relax=1-math.Clamp((ply:GetVelocity():Length2D()-120)/180,0,1)
            local k=a*relax
            local t=RealTime()*1.8+ply:EntIndex()*1.7
            setAngle(ply,s,"UpperArm",Angle((-40+math.sin(t*0.8)*1.2)*k,0,0))
            setAngle(ply,s,"Forearm",Angle(math.sin(t)*2*k,(-75+math.sin(t*1.3+1.7)*1.6)*k,0))
            for _,f in ipairs(FINGERS) do setAngle(ply,s,f[1],Angle(f[2]*a*0.37,0,0)) end
        elseif next(s.saved) then restore(ply,s) end
    end
end)

local function drawOnHand(ent,ply,s,firstPerson)
    if not IsValid(ent) then return false end
    local id=ent:LookupBone("ValveBiped.Bip01_L_Hand")
    if id==nil then return false end
    ent:SetupBones()
    local mat=ent:GetBoneMatrix(id)
    if not mat then return false end
    if not IsValid(s.flash) then
        s.flash=ClientsideModel(FL_MODEL,RENDERGROUP_OPAQUE)
        if not IsValid(s.flash) then return false end
        s.flash:SetNoDraw(true)
    end
    local offset=firstPerson and Vector(5.15,-1.86,-0.62) or Vector(4.12,-2.06,0.62)
    local rotation=firstPerson and Angle(-11,0,90) or Angle(0,0,90)
    local scale=firstPerson and 0.39 or 0.41
    if s.scale~=scale then s.flash:SetModelScale(scale,0); s.scale=scale end
    local pos,ang=LocalToWorld(offset,rotation,mat:GetTranslation(),mat:GetAngles())
    s.flash:SetPos(pos)
    s.flash:SetAngles(ang)
    s.flash:SetupBones()
    s.flash:DrawModel()
    return true
end
hook.Add("PostPlayerDraw","Crabmeat.FlashlightWorldHand",function(ply)
    local s=states[ply]
    if not s or s.a<=0.02 or not ply:Alive() then return end
    if ply==LocalPlayer() and not C.ShouldRenderBody(ply,C.GetViewAngle and C.GetViewAngle() or ply:EyeAngles()) then return end
    drawOnHand(ply,ply,s,false)
end)

-- When aiming, the weapon's actual animated c_hands remain visible.
-- Attach the flashlight to that left hand if the viewmodel exposes a compatible bone.
-- Never create a second pair of arms or hide the real viewmodel hands.
hook.Add("PostDrawViewModel","Crabmeat.FlashlightAimHand",function(vm,ply,wep)
    if ply~=LocalPlayer() or not C.UseNativeViewModel(ply,C.GetViewAngle and C.GetViewAngle() or ply:EyeAngles()) then return end
    local s=states[ply]
    if not s or s.a<=0.02 or not ply:Alive() then return end
    if drawOnHand(vm,ply,s,true) then return end
    local hands=ply:GetHands()
    if IsValid(hands) then drawOnHand(hands,ply,s,true) end
end)
hook.Add("EntityRemoved","Crabmeat.FlashlightCleanup",function(ent)
    local s=states[ent]
    if s then remove(ent,s) end
end)
hook.Add("ShutDown","Crabmeat.FlashlightCleanupAll",function()
    for ply,s in pairs(states) do remove(ply,s) end
end)
