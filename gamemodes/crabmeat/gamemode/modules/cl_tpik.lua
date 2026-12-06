-- Crabmeat local TPIK adapter, independent implementation.
-- Reference: Z-City separates an animated weapon rig, hand target transfer
-- and arm IK. Here a hidden copy of the active viewmodel supplies the pose;
-- the normal weapon world mesh is rendered by the engine on the real player.
local C=Crabmeat
local enabled=CreateClientConVar("crabmeat_tpik","1",true,false,"Use first-person body weapon IK",0,1)
local source,sourcePath,frame,pose,reason
local blend=0
local cachedWeapon
local boneNames={
    R={"ValveBiped.Bip01_R_Hand","ValveBiped.Bip01_R_Wrist"},
    L={"ValveBiped.Bip01_L_Hand","ValveBiped.Bip01_L_Wrist"}
}
local oneHand={weapon_pistol=true,weapon_357=true,weapon_crowbar=true,weapon_stunstick=true,weapon_frag=true}

local function removeSource()
    if IsValid(source) then source:Remove() end
    source,sourcePath,frame,pose,cachedWeapon=nil,nil,nil,nil,nil
    blend=0
end
local function bone(ent,names)
    for _,name in ipairs(names) do
        local id=ent:LookupBone(name)
        if id~=nil then
            local mat=ent:GetBoneMatrix(id)
            if mat then return mat,id end
        end
    end
end
local function bodyRig(ply,side)
    local prefix="ValveBiped.Bip01_"..side.."_"
    return ply:LookupBone(prefix.."UpperArm")~=nil and ply:LookupBone(prefix.."Forearm")~=nil
        and ply:LookupBone(prefix.."Hand")~=nil
end

local function prepare(ply)
    if not enabled:GetBool() or not IsValid(ply) or ply~=LocalPlayer() or not ply:Alive()
        or ply:InVehicle() or GetViewEntity()~=ply then return end
    local body=GetConVar("crabmeat_body")
    if body and not body:GetBool() then return end
    local wep=ply:GetActiveWeapon()
    local selected=ply:GetNWString("CrabmeatEquipped","")
    if selected=="" or not IsValid(wep) or wep:GetClass()~=selected then return end
    if frame==FrameNumber() and cachedWeapon==wep then return pose end
    frame,cachedWeapon,pose=FrameNumber(),wep,nil
    -- Explicit adapter boundary: stock HL2 weapons first. Other bases can opt
    -- in with a documented Lua flag after verifying their world mesh and bones.
    if not C.WeaponClasses[selected] and wep.CrabmeatTPIKCompatible~=true then
        reason="weapon base not opted in"; return
    end
    if ply:LookupBone("ValveBiped.Bip01_Head1")==nil or not bodyRig(ply,"R") then
        reason="unsupported player skeleton"; return
    end
    local vm=ply:GetViewModel()
    if not IsValid(vm) then reason="missing viewmodel"; return end
    local path=vm:GetModel()
    if not path or path=="" or path=="models/error.mdl" then reason="missing viewmodel model"; return end
    if not IsValid(source) or sourcePath~=path then
        if IsValid(source) then source:Remove() end
        source=ClientsideModel(path,RENDERGROUP_OPAQUE)
        sourcePath=path
        if not IsValid(source) then reason="cannot create animation source"; return end
        source:SetNoDraw(true)
        source:SetPos(vector_origin)
        source:SetAngles(angle_zero)
    end
    local seq=vm:GetSequence()
    if seq==nil or seq<0 then reason="invalid animation sequence"; return end
    if source:GetSequence()~=seq then source:ResetSequence(seq) end
    source:SetCycle(math.Clamp(vm:GetCycle(),0,1))
    source:SetPlaybackRate(0)
    source:InvalidateBoneCache()
    source:SetupBones()
    local rh,rid=bone(source,boneNames.R)
    local lh,lid=bone(source,boneNames.L)
    if not rh then reason="animation model has no right wrist"; return end
    local rp,ra=WorldToLocal(rh:GetTranslation(),rh:GetAngles(),source:GetPos(),source:GetAngles())
    if rp:LengthSqr()>96^2 or rp:LengthSqr()<0.01 then reason="invalid wrist coordinates"; return end
    local lp,la
    if lh and bodyRig(ply,"L") then
        lp,la=WorldToLocal(lh:GetTranslation(),lh:GetAngles(),source:GetPos(),source:GetAngles())
        if lp:LengthSqr()>96^2 or lp:LengthSqr()<0.01 then lp,la=nil,nil end
    end
    if not oneHand[selected] and not lp then reason="two-hand rig missing left wrist"; return end
    reason="active"
    pose={weapon=wep,rp=rp,ra=ra,lp=lp,la=la,rid=rid,lid=lid}
    return pose
end
function C.TPIKAvailable(ply)
    return prepare(ply)~=nil
end

-- Copy finger rotation relative to each wrist, keeping target player's
-- finger lengths. No first-person sleeve meshes are rendered.
local function fingers(ply,side,sourceWrist,weight,handAng)
    if sourceWrist==nil then return end
    local prefix="ValveBiped.Bip01_"..side.."_"
    local sm=source:GetBoneMatrix(sourceWrist)
    if not sm then return end
    for _,suffix in ipairs({"Finger0","Finger01","Finger02","Finger1","Finger11","Finger12",
        "Finger2","Finger21","Finger22","Finger3","Finger31","Finger32","Finger4","Finger41","Finger42"}) do
        local id=ply:LookupBone(prefix..suffix)
        local src=source:LookupBone(prefix..suffix)
        if id~=nil and src~=nil then
            local mat=ply:GetBoneMatrix(id)
            local target=source:GetBoneMatrix(src)
            if mat and target then
                local _,localAngle=WorldToLocal(vector_origin,target:GetAngles(),vector_origin,sm:GetAngles())
                local _,desired=LocalToWorld(vector_origin,localAngle,vector_origin,handAng)
                mat:SetAngles(LerpAngle(weight,mat:GetAngles(),desired))
                ply:SetBoneMatrix(id,mat)
            end
        end
    end
end
function C.ApplyWeaponTPIK(ply)
    local p=prepare(ply)
    if not p or not C.SolveArm then blend=0; return end
    local eye=C.CameraOrigin or ply:EyePos()
    local view=C.GetViewAngle and C.GetViewAngle() or ply:EyeAngles()
    local direction=C.GetAimDirection and C.GetAimDirection()
    blend=math.Approach(blend,C.Aiming and 1 or 0,math.min(FrameTime(),0.05)*7)
    local lowered=Angle(math.Clamp(view.p+18,-65,86),view.y,0)
    local aimed=direction and direction:Angle() or view
    local ang=LerpAngle(blend,lowered,aimed)
    ang.r=0
    local scale=math.Clamp(ply:GetNWFloat("CrabmeatEyeHeight",64)/64,0.35,1.3)
    -- Viewmodel coordinates are local to the camera. Use a lowered pose
    -- while walking, and smooth transition to the active aim direction.
    local origin=eye-Vector(0,0,(3+3*(1-blend))*scale)
    local rp,ra=LocalToWorld(p.rp*scale,p.ra,origin,ang)
    local actual,actualAng=C.SolveArm(ply,1,rp,"R",ra)
    if not actual then return end
    fingers(ply,"R",p.rid,1,actualAng)
    if p.lp and not ply:GetNWBool("CrabmeatLightRaised",false) then
        -- Keep the support hand attached to the same animated grip even
        -- if the right arm had to clamp a target outside its reach.
        local relative,rotation=WorldToLocal(p.lp*scale,p.la,p.rp*scale,p.ra)
        local lp,la=LocalToWorld(relative,rotation,actual,actualAng)
        local _,leftAng=C.SolveArm(ply,1,lp,"L",la)
        if leftAng then fingers(ply,"L",p.lid,1,leftAng) end
    end
end

hook.Add("Think","Crabmeat.TPIKCleanup",function()
    local ply=LocalPlayer()
    if not IsValid(ply) or not ply:Alive() or ply:GetNWString("CrabmeatEquipped","")=="" or not enabled:GetBool() then
        if IsValid(source) then removeSource() end
    end
end)
hook.Add("ShutDown","Crabmeat.RemoveTPIKSource",removeSource)
hook.Add("OnReloaded","Crabmeat.ReloadTPIKSource",removeSource)
concommand.Add("crabmeat_tpik_debug",function()
    local ply=LocalPlayer()
    if not IsValid(ply) then return end
    local ok=C.TPIKAvailable(ply)
    print("[Crabmeat TPIK] "..tostring(ok).." | "..tostring(reason).." | "..tostring(sourcePath))
end)
