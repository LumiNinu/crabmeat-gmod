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
local gripX=CreateClientConVar("crabmeat_flashlight_grip_x","3.4",true,false,"Flashlight hand local X",-12,12)
local gripY=CreateClientConVar("crabmeat_flashlight_grip_y","-1.6",true,false,"Flashlight hand local Y",-12,12)
local gripZ=CreateClientConVar("crabmeat_flashlight_grip_z","0.2",true,false,"Flashlight hand local Z",-12,12)
local gripPitch=CreateClientConVar("crabmeat_flashlight_grip_pitch","0",true,false,"Flashlight grip pitch",-180,180)
local gripYaw=CreateClientConVar("crabmeat_flashlight_grip_yaw","0",true,false,"Flashlight grip yaw",-180,180)
local gripRoll=CreateClientConVar("crabmeat_flashlight_grip_roll","90",true,false,"Flashlight grip roll",-180,180)
local beamYaw=CreateClientConVar("crabmeat_flashlight_beam_yaw","0",true,false,"Fallback lens yaw",-180,180)
local beamPitch=CreateClientConVar("crabmeat_flashlight_beam_pitch","0",true,false,"Fallback lens pitch",-180,180)
local brightness=CreateClientConVar("crabmeat_flashlight_brightness","1.5",true,false,"Handheld light brightness",0.1,5)
local function gripAngle() return Angle(gripPitch:GetFloat(),gripYaw:GetFloat(),gripRoll:GetFloat()) end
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
    if IsValid(s.projector) then s.projector:Remove() end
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
            if ply~=LocalPlayer() then
                setAngle(ply,s,"UpperArm",Angle((-40+math.sin(t*0.8)*1.2)*k,0,0))
                setAngle(ply,s,"Forearm",Angle(math.sin(t)*2*k,(-75+math.sin(t*1.3+1.7)*1.6)*k,0))
            end
            for _,f in ipairs(FINGERS) do setAngle(ply,s,f[1],Angle(f[2]*a*0.56,0,0)) end
        elseif next(s.saved) then restore(ply,s) end
    end
end)

local function ensureFlash(s,firstPerson)
    if not IsValid(s.flash) then
        s.flash=ClientsideModel(FL_MODEL,RENDERGROUP_OPAQUE)
        if not IsValid(s.flash) then return end
        s.flash:SetNoDraw(true)
    end
    local scale=firstPerson and 0.39 or 0.41
    if s.scale~=scale then s.flash:SetModelScale(scale,0); s.scale=scale end
    return s.flash
end

local function lensAttachment(mdl)
    for _,name in ipairs({"light","lamp","muzzle","flashlight"}) do
        local id=mdl:LookupAttachment(name)
        local at=id and id>0 and mdl:GetAttachment(id)
        if at and at.Pos and at.Ang then return at end
    end
end

-- Cache the final IK wrist before the body renderer restores head bones.
function C.CaptureFlashlightHand(ply)
    local s=states[ply]
    if not s or s.a<=0.02 then return end
    local id=ply:LookupBone("ValveBiped.Bip01_L_Hand")
    local mat=id~=nil and ply:GetBoneMatrix(id)
    if mat then s.handPos=mat:GetTranslation(); s.handAng=mat:GetAngles(); s.handFrame=FrameNumber() end
end

function C.FlashlightHandGoal(ply)
    local s=states[ply]
    if not s or s.a<=0.001 then return end
    local eye=C.CameraOrigin or ply:EyePos()
    local view=C.GetViewAngle and C.GetViewAngle() or ply:EyeAngles()
    local yaw=Angle(0,view.y,0)
    local height=math.Clamp(ply:GetNWFloat("CrabmeatEyeHeight",64)/64,0.35,1.3)
    local pitch=math.Clamp(view.p,-50,60)
    local direction=Angle(pitch,view.y,0)
    local target=eye+direction:Forward()*19*height-yaw:Right()*12*height-Vector(0,0,8*height)
    -- Inverse of the grip's local rotation: the flashlight points with the
    -- view, and the hand is solved to match the flashlight rather than vice versa.
    local localBeam=Angle(beamPitch:GetFloat(),beamYaw:GetFloat(),0)
    local mdl=ensureFlash(s,false)
    if IsValid(mdl) then
        mdl:SetupBones()
        local at=lensAttachment(mdl)
        if at then
            local _,attachmentAngle=WorldToLocal(at.Pos,at.Ang,mdl:GetPos(),mdl:GetAngles())
            localBeam=attachmentAngle
        end
    end
    local _,relative=LocalToWorld(vector_origin,localBeam,vector_origin,gripAngle())
    local _,inverse=WorldToLocal(vector_origin,angle_zero,vector_origin,relative)
    local _,wrist=LocalToWorld(vector_origin,inverse,vector_origin,direction)
    local weight=s.a*s.a*(3-2*s.a)
    return target,wrist,weight
end

local function poseFlash(ent,ply,s,firstPerson)
    if not IsValid(ent) then return end
    local handPos,handAng
    if not firstPerson and ply==LocalPlayer() and s.handFrame==FrameNumber() then
        handPos,handAng=s.handPos,s.handAng
    else
        local id=ent:LookupBone("ValveBiped.Bip01_L_Hand")
        if id==nil then return end
        ent:SetupBones()
        local mat=ent:GetBoneMatrix(id)
        if not mat then return end
        handPos,handAng=mat:GetTranslation(),mat:GetAngles()
    end
    local mdl=ensureFlash(s,firstPerson)
    if not IsValid(mdl) then return end
    local offset=Vector(gripX:GetFloat(),gripY:GetFloat(),gripZ:GetFloat())
    local pos,ang=LocalToWorld(offset,gripAngle(),handPos,handAng)
    mdl:SetPos(pos)
    mdl:SetAngles(ang)
    mdl:SetupBones()
    local lensPos,lensAng
    local at=lensAttachment(mdl)
    if at then lensPos,lensAng=at.Pos,at.Ang end
    if not lensPos then
        -- Fallback to the front of the model on its calibrated local axis.
        local localAng=Angle(beamPitch:GetFloat(),beamYaw:GetFloat(),0)
        local axis=localAng:Forward()
        local mins,maxs=mdl:GetModelBounds()
        local center=(mins+maxs)*0.5
        local half=(maxs-mins)*0.5
        local length=math.abs(axis.x)*half.x+math.abs(axis.y)*half.y+math.abs(axis.z)*half.z
        lensPos,lensAng=LocalToWorld((center+axis*length)*s.scale,localAng,pos,ang)
    end
    s.lensPos=lensPos+lensAng:Forward()*2
    s.lensAng=lensAng
    s.lensTime=RealTime()
    return mdl
end

local function updateProjector(ply,s)
    if not ply:Alive() or not ply:GetNWBool("CrabmeatLightBeam",false)
        or not s.lensTime or RealTime()-s.lensTime>0.2 then
        if IsValid(s.projector) then s.projector:Remove(); s.projector=nil end
        return
    end
    if not IsValid(s.projector) then
        s.projector=ProjectedTexture()
        if not IsValid(s.projector) then return end
        s.projector:SetTexture("effects/flashlight001")
        s.projector:SetFOV(55)
        s.projector:SetNearZ(3)
        s.projector:SetFarZ(700)
        s.projector:SetEnableShadows(ply==LocalPlayer())
    end
    local light=s.projector
    light:SetPos(s.lensPos)
    light:SetAngles(s.lensAng)
    light:SetBrightness(brightness:GetFloat())
    light:Update()
end

local function drawOnHand(ent,ply,s,firstPerson)
    local mdl=poseFlash(ent,ply,s,firstPerson)
    if not IsValid(mdl) then return false end
    mdl:DrawModel()
    updateProjector(ply,s)
    return true
end
hook.Add("PreRender","Crabmeat.UpdateHandLight",function()
    local ply=LocalPlayer()
    for owner,s in pairs(states) do
        if IsValid(owner) then
            -- When the local body is culled (e.g. looking up), still update the
            -- real hand transform so the projector cannot freeze in space.
            if owner==ply and s.a>0.02 and not C.UseNativeViewModel(ply) and
                (not s.lensTime or RealTime()-s.lensTime>0.05) then
                poseFlash(ply,ply,s,false)
            end
            updateProjector(owner,s)
        end
    end
end)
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
