-- Standalone first-person rendering and geometric two-link arm IK.
local C=Crabmeat
local enabled=CreateClientConVar("crabmeat_body","1",true,false,"Show first person body",0,1)
local hidden=Vector(0.001,0.001,0.001)
local restoreScales, hiddenPlayer, hiddenModel
local reach, bodyYaw
local cachedEye,cachedModel
local headForward=CreateClientConVar("crabmeat_head_offset","12",true,false,"Camera forward clearance",4,22)
local function restore()
    if IsValid(hiddenPlayer) and restoreScales and hiddenPlayer:GetModel()==hiddenModel then
        for id,scale in pairs(restoreScales) do hiddenPlayer:ManipulateBoneScale(id,scale) end
    end
    hiddenPlayer,hiddenModel,restoreScales=nil,nil,nil
end
local function active(ply)
    return enabled:GetBool() and IsValid(ply) and ply==LocalPlayer() and ply:Alive()
        and not ply:InVehicle() and GetViewEntity()==ply
end
function C.BodyCameraOrigin(ply,base,angles)
    if not active(ply) then return base end
    local eye=Vector(base.x,base.y,base.z)
    if cachedEye and cachedModel==ply:GetModel() and cachedEye:DistToSqr(base)<18^2 then
        -- Keep head bob, but never let the animated eyes sink into the collar.
        eye.z=math.Clamp(cachedEye.z,base.z-1,base.z+4)
    end
    local yaw=Angle(0,angles.y,0)
    local down=math.Clamp((angles.p-25)/60,0,1)
    local forward=math.Clamp(headForward:GetFloat()+down*9,8,22)
    local desired=eye+yaw:Forward()*forward+Vector(0,0,2+down*2)
    local delta=desired-base
    if delta:LengthSqr()>23^2 then desired=base+delta:GetNormalized()*23 end
    local tr=util.TraceHull({start=base,endpos=desired,mins=Vector(-2,-2,-2),maxs=Vector(2,2,2),filter=ply,mask=MASK_SOLID})
    if tr.StartSolid then return base end
    return tr.HitPos
end

hook.Add("ShouldDrawLocalPlayer","Crabmeat.NativeBody",function(ply)
    if active(ply) then return true end
end)

net.Receive("CrabmeatReach",function()
    local ent=net.ReadEntity()
    local localHit=net.ReadVector()
    if not IsValid(ent) then return end
    reach={entity=ent,point=localHit,time=RealTime()}
end)

-- Rotate a bone around its original longitudinal direction, preserving its roll.
local function setSegment(ply,id,mat,from,to,oldDirection,newDirection)
    local _,relative=WorldToLocal(vector_origin,mat:GetAngles(),vector_origin,oldDirection:Angle())
    local _,angle=LocalToWorld(vector_origin,relative,vector_origin,newDirection:Angle())
    mat:SetTranslation(from)
    mat:SetAngles(angle)
    ply:SetBoneMatrix(id,mat)
    return angle
end

local function handChildren(ply,root,oldPos,oldAng,newPos,newAng)
    local children=ply:GetChildBones(root)
    if not children then return end
    for _,id in ipairs(children) do
        local mat=ply:GetBoneMatrix(id)
        if mat then
            local lp,la=WorldToLocal(mat:GetTranslation(),mat:GetAngles(),oldPos,oldAng)
            local p,a=LocalToWorld(lp,la,newPos,newAng)
            mat:SetTranslation(p)
            mat:SetAngles(a)
            ply:SetBoneMatrix(id,mat)
        end
        handChildren(ply,id,oldPos,oldAng,newPos,newAng)
    end
end

local function solveArm(ply,weight,goal)
    local a=ply:LookupBone("ValveBiped.Bip01_R_UpperArm")
    local b=ply:LookupBone("ValveBiped.Bip01_R_Forearm")
    local c=ply:LookupBone("ValveBiped.Bip01_R_Hand")
    if a==nil or b==nil or c==nil then return end
    local ma,mb,mc=ply:GetBoneMatrix(a),ply:GetBoneMatrix(b),ply:GetBoneMatrix(c)
    if not ma or not mb or not mc then return end
    local p,q,r=ma:GetTranslation(),mb:GetTranslation(),mc:GetTranslation()
    local l1,l2=p:Distance(q),q:Distance(r)
    if l1<1 or l2<1 then return end
    local target=LerpVector(weight,r,goal)
    local d=target-p
    local len=d:Length()
    if len<0.01 then return end
    local axis=d/len
    len=math.Clamp(len,math.abs(l1-l2)+0.01,l1+l2-0.01)
    target=p+axis*len
    local along=(l1*l1-l2*l2+len*len)/(2*len)
    local height=math.sqrt(math.max(0,l1*l1-along*along))
    local pole=(q-p)-axis*(q-p):Dot(axis)
    if pole:LengthSqr()<0.01 then
        local side=Angle(0,bodyYaw or ply:EyeAngles().y,0):Right()+Vector(0,0,-0.5)
        pole=side-axis*side:Dot(axis)
    end
    if pole:LengthSqr()<0.01 then return end
    pole:Normalize()
    local elbow=p+axis*along+pole*height
    local oldHandAng=mc:GetAngles()
    setSegment(ply,a,ma,p,elbow,q-p,elbow-p)
    setSegment(ply,b,mb,elbow,target,r-q,target-elbow)
    local _,relative=WorldToLocal(vector_origin,oldHandAng,vector_origin,(r-q):Angle())
    local _,newAng=LocalToWorld(vector_origin,relative,vector_origin,(target-elbow):Angle())
    handChildren(ply,c,r,oldHandAng,target,newAng)
    mc:SetTranslation(target)
    mc:SetAngles(newAng)
    ply:SetBoneMatrix(c,mc)
end

hook.Add("PrePlayerDraw","Crabmeat.BodyPose",function(ply)
    if not active(ply) then return end
    local head=ply:LookupBone("ValveBiped.Bip01_Head1")
    -- Read the real head/eyes before hiding it; cache for the next CalcView.
    ply:SetupBones()
    local eyes=ply:LookupAttachment("eyes")
    local attachment=eyes and eyes>0 and ply:GetAttachment(eyes)
    if attachment and attachment.Pos then cachedEye=attachment.Pos; cachedModel=ply:GetModel() else cachedEye=nil end
    if hiddenPlayer~=ply or hiddenModel~=ply:GetModel() then
        restore()
        hiddenPlayer,hiddenModel,restoreScales=ply,ply:GetModel(),{}
    end
    -- Hide neck as well as head. The real model is restored immediately after rendering.
    for _,name in ipairs({"ValveBiped.Bip01_Head1","ValveBiped.Bip01_Neck1"}) do
        local id=ply:LookupBone(name)
        if id~=nil then
            if not restoreScales[id] then restoreScales[id]=ply:GetManipulateBoneScale(id) end
            ply:ManipulateBoneScale(id,hidden)
        end
    end
    local vel=ply:GetVelocity()
    vel.z=0
    local wanted=C.GetFacingYaw() or ply:EyeAngles().y
    if C.Aiming or ply:EyeAngles().p>50 then wanted=ply:EyeAngles().y
    elseif vel:LengthSqr()>100 then wanted=vel:Angle().y end
    bodyYaw=math.ApproachAngle(bodyYaw or wanted,wanted,math.min(FrameTime(),0.05)*540)
    -- Native first-person: keep chest facing the camera heading while looking down.
    ply:SetRenderAngles(Angle(0,bodyYaw,0))
    ply:InvalidateBoneCache()
    ply:SetupBones()
    if reach and IsValid(reach.entity) then
        local t=RealTime()-reach.time
        if t<0.65 then
            local weight=math.Clamp(math.min(t/0.18,(0.65-t)/0.23),0,1)
            weight=weight*weight*(3-2*weight)
            solveArm(ply,weight,reach.entity:LocalToWorld(reach.point))
        else reach=nil end
    end
end)

hook.Add("PostPlayerDraw","Crabmeat.RestoreHead",function(ply)
    if ply==hiddenPlayer then restore() end
end)
hook.Add("Think","Crabmeat.BodyCleanup",function()
    if hiddenPlayer and not active(hiddenPlayer) then restore() end
end)
hook.Add("ShutDown","Crabmeat.BodyShutdown",restore)
hook.Add("OnReloaded","Crabmeat.BodyReload",restore)
