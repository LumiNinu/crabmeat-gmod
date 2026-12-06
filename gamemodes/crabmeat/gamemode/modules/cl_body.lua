-- Standalone first-person rendering and geometric two-link arm IK.
local C=Crabmeat
local enabled=CreateClientConVar("crabmeat_body","1",true,false,"Show first person body",0,1)
local hidden=Vector(0.001,0.001,0.001)
local restoreScales, hiddenPlayer, hiddenModel
local reach, bodyYaw
local eyeFrame,eyeModel,eyeOffset
local cachedRigModel,cachedHeadBones,rigSupported
local viewModelFallback=false
local eyeClearance=CreateClientConVar("crabmeat_eye_clearance","2",true,false,"Small forward clearance from eye attachment",0,6)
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

-- Client EyeAngles().p can wrap into 0..360 when looking above the horizon.
-- Normalize it before it reaches the model's aim_pitch pose parameter, otherwise
-- values such as 359 are interpreted as a downward look by some player models.
hook.Add("UpdateAnimation","Crabmeat.NormalizeAimPitch",function(ply)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    local pitchID=ply:LookupPoseParameter("aim_pitch")
    local pitchName="aim_pitch"
    if pitchID==nil or pitchID<0 then
        pitchName="body_pitch"
        pitchID=ply:LookupPoseParameter(pitchName)
    end
    if pitchID==nil or pitchID<0 then return end
    local minimum,maximum=ply:GetPoseParameterRange(pitchID)
    if not isnumber(minimum) or not isnumber(maximum) or maximum<=minimum then return end
    local pitch=math.Clamp(math.NormalizeAngle(ply:EyeAngles().p),minimum,maximum)
    local target=math.Clamp((pitch-minimum)/(maximum-minimum),0,1)
    local current=ply:GetPoseParameter(pitchName)
    if not isnumber(current) or math.abs(current-target)>0.001 then
        ply:SetPoseParameter(pitchName,pitch)
        ply:InvalidateBoneCache()
    end
end)

local function updateRig(ply)
    local model=ply:GetModel()
    if model==cachedRigModel then return end
    ply:SetupBones()
    if ply:GetBoneCount()<=0 then return end
    cachedRigModel=model
    cachedHeadBones={}
    eyeFrame,eyeModel,eyeOffset=nil,nil,nil
    viewModelFallback=false
    local head=ply:LookupBone("ValveBiped.Bip01_Head1")
    local neck=ply:LookupBone("ValveBiped.Bip01_Neck1")
    rigSupported=head~=nil
    local seen={}
    local function add(id)
        if id==nil or seen[id] then return end
        seen[id]=true
        cachedHeadBones[#cachedHeadBones+1]=id
        for _,child in ipairs(ply:GetChildBones(id) or {}) do add(child) end
    end
    add(head)
    if neck~=nil and not seen[neck] then cachedHeadBones[#cachedHeadBones+1]=neck; seen[neck]=true end
    -- Many workshop models use extra hair/ear bones outside the ValveBiped head tree.
    for id=0,ply:GetBoneCount()-1 do
        local name=string.lower(ply:GetBoneName(id) or "")
        local ear=name:match("^ear") or name:match("[_. %-]ear") or name:match("ear[_. %-]") or name:match("ear%d")
        if ear or name:find("hair",1,true) or name:find("horn",1,true)
            or name:find("antenna",1,true) then
            add(id)
        end
    end
end

local function readEyes(ply)
    updateRig(ply)
    local model=ply:GetModel()
    if eyeFrame==FrameNumber() and eyeModel==model and eyeOffset then
        return ply:GetPos()+eyeOffset
    end
    eyeFrame,eyeModel=FrameNumber(),model
    ply:SetupBones()
    local pos=ply:GetPos()
    local height=ply:GetNWFloat("CrabmeatEyeHeight",0)
    if height<=0 then height=C.ModelEyeHeight(ply) end
    local eye=pos+Vector(0,0,height)
    local id=ply:LookupAttachment("eyes")
    local att=id and id>0 and ply:GetAttachment(id)
    local function plausible(point)
        if not point then return false end
        local d=point-pos
        return d.z>=6 and d.z<=height+24 and d.x*d.x+d.y*d.y<=32^2
    end
    if att and plausible(att.Pos) then eye=att.Pos
    else
        local head=ply:LookupBone("ValveBiped.Bip01_Head1")
        local mat=head~=nil and ply:GetBoneMatrix(head)
        local p=mat and mat:GetTranslation()
        if plausible(p) then eye=p+Vector(0,0,math.max(1,height*0.04)) end
    end
    eyeOffset=eye-pos
    return eye
end

function C.BodyCameraOrigin(ply,base,angles)
    if not active(ply) then return base end
    -- Sample even when the player is outside the render frustum (looking up).
    -- Never keep a previous model's cached attachment or clamp to human height.
    local eye=readEyes(ply)
    local yaw=Angle(0,angles.y,0)
    local desired=eye+yaw:Forward()*eyeClearance:GetFloat()
    local start=ply:GetPos()+Vector(0,0,ply:GetNWFloat("CrabmeatEyeHeight",ply:GetViewOffset().z))
    local tr=util.TraceHull({start=start,endpos=desired,mins=Vector(-1,-1,-1),maxs=Vector(1,1,1),filter=ply,mask=MASK_SOLID})
    if tr.StartSolid then return base end
    return tr.HitPos
end

function C.UseNativeViewModel(ply,angles)
    local selected=ply:GetNWString("CrabmeatEquipped","")
    local wep=ply:GetActiveWeapon()
    if not C.Aiming or selected=="" or not IsValid(wep) or wep:GetClass()~=selected then return false end
    return not (C.TPIKAvailable and C.TPIKAvailable(ply))
end

function C.ShouldRenderBody(ply,angles)
    if not active(ply) or C.UseNativeViewModel(ply,angles) then return false end
    updateRig(ply)
    return rigSupported==true
end

hook.Add("ShouldDrawLocalPlayer","Crabmeat.NativeBody",function(ply)
    if ply==LocalPlayer() then
        return C.ShouldRenderBody(ply,C.GetViewAngle and C.GetViewAngle() or ply:EyeAngles())
    end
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

local function solveArm(ply,weight,goal,side,desiredHandAng)
    local prefix="ValveBiped.Bip01_"..(side or "R").."_"
    local a=ply:LookupBone(prefix.."UpperArm")
    local b=ply:LookupBone(prefix.."Forearm")
    local c=ply:LookupBone(prefix.."Hand")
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
        local elbowPole=Angle(0,bodyYaw or ply:EyeAngles().y,0):Right()*(side=="L" and -1 or 1)+Vector(0,0,-0.5)
        pole=elbowPole-axis*elbowPole:Dot(axis)
    end
    if pole:LengthSqr()<0.01 then return end
    pole:Normalize()
    local elbow=p+axis*along+pole*height
    local oldHandAng=mc:GetAngles()
    setSegment(ply,a,ma,p,elbow,q-p,elbow-p)
    setSegment(ply,b,mb,elbow,target,r-q,target-elbow)
    local _,relative=WorldToLocal(vector_origin,oldHandAng,vector_origin,(r-q):Angle())
    local _,newAng=LocalToWorld(vector_origin,relative,vector_origin,(target-elbow):Angle())
    if desiredHandAng then newAng=LerpAngle(weight,newAng,desiredHandAng) end
    handChildren(ply,c,r,oldHandAng,target,newAng)
    mc:SetTranslation(target)
    mc:SetAngles(newAng)
    ply:SetBoneMatrix(c,mc)
    return target,newAng
end
C.SolveArm=solveArm

hook.Add("PrePlayerDraw","Crabmeat.BodyPose",function(ply)
    if not C.ShouldRenderBody(ply,C.GetViewAngle and C.GetViewAngle() or ply:EyeAngles()) then return end
    updateRig(ply)
    local vel=ply:GetVelocity()
    vel.z=0
    local wanted=C.GetFacingYaw() or ply:EyeAngles().y
    if vel:LengthSqr()>100 and not C.Aiming then wanted=vel:Angle().y end
    bodyYaw=math.ApproachAngle(bodyYaw or wanted,wanted,math.min(FrameTime(),0.05)*540)
    -- Native first-person: keep chest facing the camera heading while looking down.
    ply:SetRenderAngles(Angle(0,bodyYaw,0))
    ply:InvalidateBoneCache()
    ply:SetupBones()
    if hiddenPlayer~=ply or hiddenModel~=ply:GetModel() then
        restore()
        hiddenPlayer,hiddenModel,restoreScales=ply,ply:GetModel(),{}
    end
    -- Hide neck as well as head. The real model is restored immediately after rendering.
    for _,id in ipairs(cachedHeadBones or {}) do
        if not restoreScales[id] then restoreScales[id]=ply:GetManipulateBoneScale(id) end
        ply:ManipulateBoneScale(id,hidden)
    end
    ply:InvalidateBoneCache()
    ply:SetupBones()
    local carried=ply:GetNWEntity("CrabmeatCarried")
    if IsValid(carried) then
        local center=carried:WorldSpaceCenter()
        local right=Angle(0,bodyYaw,0):Right()
        local two=ply:GetNWBool("CrabmeatCarryTwo",false)
        local width=math.Clamp((carried:OBBMaxs()-carried:OBBMins()):Length()*0.22,3,14)
        solveArm(ply,1,center+right*(two and width or 0),"R")
        if two then solveArm(ply,1,center-right*width,"L") end
    elseif reach and IsValid(reach.entity) then
        local t=RealTime()-reach.time
        if t<0.65 then
            local weight=math.Clamp(math.min(t/0.18,(0.65-t)/0.23),0,1)
            weight=weight*weight*(3-2*weight)
            solveArm(ply,weight,reach.entity:LocalToWorld(reach.point))
        else reach=nil end
    end
    if not IsValid(carried) and C.ApplyWeaponTPIK then C.ApplyWeaponTPIK(ply) end
    if C.FlashlightHandGoal and not ply:GetNWBool("CrabmeatCarryTwo",false) then
        local goal,ang,weight=C.FlashlightHandGoal(ply)
        if goal and weight and weight>0 then solveArm(ply,weight,goal,"L",ang) end
    end
    if C.CaptureFlashlightHand then C.CaptureFlashlightHand(ply) end
end)

hook.Add("PostPlayerDraw","Crabmeat.RestoreHead",function(ply)
    if ply==hiddenPlayer then restore() end
end)
hook.Add("Think","Crabmeat.BodyCleanup",function()
    if hiddenPlayer and not active(hiddenPlayer) then restore() end
end)
hook.Add("ShutDown","Crabmeat.BodyShutdown",restore)
hook.Add("OnReloaded","Crabmeat.BodyReload",restore)

hook.Add("PreDrawPlayerHands","Crabmeat.HideDuplicateHands",function(hands,vm,ply)
    if ply~=LocalPlayer() then return end
    if not C.UseNativeViewModel(ply,C.GetViewAngle and C.GetViewAngle() or ply:EyeAngles()) then return true end
end)
