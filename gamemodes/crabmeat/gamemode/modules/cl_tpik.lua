-- Crabmeat TPIK: the hidden ViewModel is the single animation source.
-- The local WorldModel is attached to the ViewModel's weapon_bone, while the
-- player's real arms are solved to the same ViewModel wrist bones.
local C=Crabmeat
local enabled=CreateClientConVar("crabmeat_tpik","1",true,false,"Use first person body weapon IK",0,1)

local source,sourcePath,frame,pose,reason
local weaponModel,weaponModelPath,weaponModelWeapon
local hiddenWeapon,hiddenWeaponNoDraw
local cachedWeapon
local vmOrigin,vmAngles,vmTransformFrame
local boneNames={
    R={"ValveBiped.Bip01_R_Hand","ValveBiped.Bip01_R_Wrist"},
    L={"ValveBiped.Bip01_L_Hand","ValveBiped.Bip01_L_Wrist"}
}
local weaponBoneNames={"ValveBiped.weapon_bone","weapon_bone","Weapon"}
local oneHand={weapon_pistol=true,weapon_357=true,weapon_crowbar=true,weapon_stunstick=true,weapon_frag=true}

local weaponOffsetX=CreateClientConVar("crabmeat_tpik_weapon_x","0",true,false,"TPIK weapon local X offset",-32,32)
local weaponOffsetY=CreateClientConVar("crabmeat_tpik_weapon_y","0",true,false,"TPIK weapon local Y offset",-32,32)
local weaponOffsetZ=CreateClientConVar("crabmeat_tpik_weapon_z","0",true,false,"TPIK weapon local Z offset",-32,32)
local weaponPitch=CreateClientConVar("crabmeat_tpik_weapon_pitch","0",true,false,"TPIK weapon local pitch",-180,180)
local weaponYaw=CreateClientConVar("crabmeat_tpik_weapon_yaw","0",true,false,"TPIK weapon local yaw",-180,180)
local weaponRoll=CreateClientConVar("crabmeat_tpik_weapon_roll","0",true,false,"TPIK weapon local roll",-180,180)

local function restoreWorldModel()
    -- Hide only this client's active weapon entity; restore its previous
    -- NoDraw state when TPIK stops or the player switches weapons.
    if IsValid(hiddenWeapon) and hiddenWeapon.SetNoDraw then
        hiddenWeapon:SetNoDraw(hiddenWeaponNoDraw==true)
    end
    hiddenWeapon,hiddenWeaponNoDraw=nil,nil
    if IsValid(weaponModel) then weaponModel:Remove() end
    weaponModel,weaponModelPath,weaponModelWeapon=nil,nil,nil
end

local function removeSource()
    restoreWorldModel()
    if IsValid(source) then source:Remove() end
    source,sourcePath,frame,pose,cachedWeapon=nil,nil,nil,nil,nil
    vmOrigin,vmAngles,vmTransformFrame=nil,nil,nil
end

function C.SetTPIKViewModelTransform(pos,ang)
    if not pos or not ang then return end
    vmOrigin,vmAngles,vmTransformFrame=pos*1,ang*1,FrameNumber()
end
function C.GetTPIKViewModelTransform()
    if vmOrigin and vmAngles and vmTransformFrame==FrameNumber() then return vmOrigin,vmAngles end
end

local function bone(ent,names)
    for _,name in ipairs(names) do
        local id=ent:LookupBone(name)
        if id~=nil then
            local mat=ent:GetBoneMatrix(id)
            if mat then return mat,id,name end
        end
    end
end

local function bodyRig(ply,side)
    local prefix="ValveBiped.Bip01_"..side.."_"
    return ply:LookupBone(prefix.."UpperArm")~=nil and ply:LookupBone(prefix.."Forearm")~=nil
        and ply:LookupBone(prefix.."Hand")~=nil
end

local function copyViewModelState(vm)
    local seq=vm:GetSequence()
    if seq==nil or seq<0 then return false end
    if source:GetSequence()~=seq then source:ResetSequence(seq) end
    source:SetCycle(math.Clamp(vm:GetCycle(),0,1))
    source:SetPlaybackRate(0)
    if vm.GetSkin then source:SetSkin(vm:GetSkin()) end
    if vm.GetModelScale then source:SetModelScale(vm:GetModelScale()) end
    if vm.GetNumBodyGroups and vm.GetBodygroup then
        for i=0,vm:GetNumBodyGroups()-1 do source:SetBodygroup(i,vm:GetBodygroup(i)) end
    end
    if vm.GetNumPoseParameters and vm.GetPoseParameterName and vm.GetPoseParameter then
        for i=0,vm:GetNumPoseParameters()-1 do
            local name=vm:GetPoseParameterName(i)
            if name and name~="" then source:SetPoseParameter(name,vm:GetPoseParameter(name)) end
        end
    end
    source:InvalidateBoneCache()
    source:SetupBones()
    return true
end

local function ensureWeaponModel(wep,ply)
    if hiddenWeapon~=wep then
        -- Restore the previous SWEP before attaching the new local model.
        restoreWorldModel()
    end
    local path=wep.WorldModel
    if not isstring(path) or path=="" or path=="models/error.mdl" then path=wep:GetModel() end
    if not isstring(path) or path=="" or path=="models/error.mdl" or not util.IsValidModel(path) then
        reason="invalid WorldModel: "..tostring(path)
        return false
    end
    if not IsValid(weaponModel) or weaponModelPath~=path or weaponModelWeapon~=wep then
        if IsValid(weaponModel) then weaponModel:Remove() end
        weaponModel=ClientsideModel(path,RENDERGROUP_OPAQUE)
        weaponModelPath=path
        weaponModelWeapon=wep
        if not IsValid(weaponModel) then reason="cannot create WorldModel"; return false end
        weaponModel:SetNoDraw(true)
    end
    if wep.GetSkin then weaponModel:SetSkin(wep:GetSkin()) end
    if wep.GetNumBodyGroups and wep.GetBodygroup then
        for i=0,wep:GetNumBodyGroups()-1 do weaponModel:SetBodygroup(i,wep:GetBodygroup(i)) end
    end
    if wep.GetColor then weaponModel:SetColor(wep:GetColor()) end
    if wep.GetModelScale then
        local scale=wep:GetModelScale()
        if isnumber(scale) and scale>0 then weaponModel:SetModelScale(scale) end
    end
    if hiddenWeapon~=wep then
        hiddenWeapon=wep
        hiddenWeaponNoDraw=wep.GetNoDraw and wep:GetNoDraw() or false
    end
    wep:SetNoDraw(true)
    return true
end

local function unavailable(ply,message)
    reason=message
    if IsValid(hiddenWeapon) then restoreWorldModel() end
    return nil
end

local function prepare(ply)
    if not enabled:GetBool() or not IsValid(ply) or ply~=LocalPlayer() or not ply:Alive()
        or ply:InVehicle() or GetViewEntity()~=ply then return unavailable(ply,"inactive player/view") end
    local body=GetConVar("crabmeat_body")
    if body and not body:GetBool() then return unavailable(ply,"first-person body disabled") end
    local wep=ply:GetActiveWeapon()
    local selected=ply:GetNWString("CrabmeatEquipped","")
    if selected=="" or not IsValid(wep) or wep:GetClass()~=selected then
        return unavailable(ply,"no selected weapon")
    end
    if frame==FrameNumber() and cachedWeapon==wep then return pose end
    frame,cachedWeapon,pose=FrameNumber(),wep,nil
    if not C.WeaponClasses[selected] and wep.CrabmeatTPIKCompatible~=true then
        return unavailable(ply,"weapon base not opted in")
    end
    if ply:LookupBone("ValveBiped.Bip01_Head1")==nil or not bodyRig(ply,"R") then
        return unavailable(ply,"unsupported player skeleton")
    end
    local vm=ply:GetViewModel()
    if not IsValid(vm) then return unavailable(ply,"missing ViewModel") end
    local path=vm:GetModel()
    if not path or path=="" or path=="models/error.mdl" then return unavailable(ply,"invalid ViewModel model") end
    if not IsValid(source) or sourcePath~=path then
        if IsValid(source) then source:Remove() end
        source=ClientsideModel(path,RENDERGROUP_OPAQUE)
        sourcePath=path
        if not IsValid(source) then return unavailable(ply,"cannot create animation source") end
        source:SetNoDraw(true)
        source:SetPos(vector_origin)
        source:SetAngles(angle_zero)
    end
    if not copyViewModelState(vm) then return unavailable(ply,"invalid ViewModel sequence") end

    local rh,rid=bone(source,boneNames.R)
    local lh,lid=bone(source,boneNames.L)
    if not rh then return unavailable(ply,"ViewModel has no right wrist") end
    local rp,ra=WorldToLocal(rh:GetTranslation(),rh:GetAngles(),source:GetPos(),source:GetAngles())
    if rp:LengthSqr()>96^2 or rp:LengthSqr()<0.01 then
        return unavailable(ply,"invalid right wrist transform")
    end
    local lp,la
    if lh and bodyRig(ply,"L") then
        lp,la=WorldToLocal(lh:GetTranslation(),lh:GetAngles(),source:GetPos(),source:GetAngles())
        if lp:LengthSqr()>96^2 or lp:LengthSqr()<0.01 then lp,la=nil,nil end
    end
    if not oneHand[selected] and not lp then
        return unavailable(ply,"two-hand ViewModel has no left wrist")
    end

    local weaponMat,weaponBoneName=bone(source,weaponBoneNames)
    local wp,wa
    if weaponMat then
        wp,wa=WorldToLocal(weaponMat:GetTranslation(),weaponMat:GetAngles(),source:GetPos(),source:GetAngles())
    else
        wp,wa=rp*1,ra*1
        weaponBoneName="right-wrist fallback"
    end
    if not ensureWeaponModel(wep,ply) then return unavailable(ply,reason or "WorldModel unavailable") end

    reason="active"
    pose={weapon=wep,rp=rp,ra=ra,lp=lp,la=la,rid=rid,lid=lid,
        wp=wp,wa=wa,weaponBone=weaponBoneName,viewModel=vm}
    return pose
end

function C.TPIKAvailable(ply)
    return prepare(ply)~=nil
end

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

local function viewModelTransform(ply)
    local origin,angles=C.GetTPIKViewModelTransform()
    if origin and angles then return origin,angles end
    return C.CameraOrigin or ply:EyePos(),C.GetViewAngle and C.GetViewAngle() or ply:EyeAngles()
end

local function weaponTransform(ply,p)
    local origin,angles=viewModelTransform(ply)
    local pos,ang=LocalToWorld(p.wp,p.wa,origin,angles)
    local offset=Vector(weaponOffsetX:GetFloat(),weaponOffsetY:GetFloat(),weaponOffsetZ:GetFloat())
    local rotation=Angle(weaponPitch:GetFloat(),weaponYaw:GetFloat(),weaponRoll:GetFloat())
    return LocalToWorld(offset,rotation,pos,ang)
end

function C.ApplyWeaponTPIK(ply)
    local p=prepare(ply)
    if not p or not C.SolveArm then return end
    local origin,angles=viewModelTransform(ply)
    local scale=math.Clamp(ply:GetNWFloat("CrabmeatEyeHeight",64)/64,0.35,1.3)
    local rp,ra=LocalToWorld(p.rp*scale,p.ra,origin,angles)
    local actual,actualAng=C.SolveArm(ply,1,rp,"R",ra)
    if not actual then return end
    fingers(ply,"R",p.rid,1,actualAng)
    if p.lp and not ply:GetNWBool("CrabmeatLightRaised",false) then
        local relative,rotation=WorldToLocal(p.lp*scale,p.la,p.rp*scale,p.ra)
        local lp,la=LocalToWorld(relative,rotation,actual,actualAng)
        local _,leftAng=C.SolveArm(ply,1,lp,"L",la)
        if leftAng then fingers(ply,"L",p.lid,1,leftAng) end
    end
end

hook.Add("PostPlayerDraw","Crabmeat.TPIKWorldWeapon",function(ply)
    if ply~=LocalPlayer() then return end
    local p=prepare(ply)
    if not p or not IsValid(weaponModel) then return end
    local pos,ang=weaponTransform(ply,p)
    weaponModel:SetPos(pos)
    weaponModel:SetAngles(ang)
    local vm=p.viewModel
    if IsValid(vm) and vm.GetSequenceName then
        local name=vm:GetSequenceName(vm:GetSequence())
        local seq=isstring(name) and weaponModel:LookupSequence(name) or -1
        if seq and seq>=0 then
            if weaponModel:GetSequence()~=seq then weaponModel:ResetSequence(seq) end
            weaponModel:SetCycle(math.Clamp(vm:GetCycle(),0,1))
            weaponModel:SetPlaybackRate(0)
        end
    end
    weaponModel:SetupBones()
    weaponModel:DrawModel()
end)

hook.Add("Think","Crabmeat.TPIKCleanup",function()
    local ply=LocalPlayer()
    local p=IsValid(ply) and prepare(ply)
    if not p and (IsValid(source) or IsValid(hiddenWeapon) or IsValid(weaponModel)) then
        removeSource()
    end
end)
hook.Add("ShutDown","Crabmeat.RemoveTPIKSource",removeSource)
hook.Add("OnReloaded","Crabmeat.ReloadTPIKSource",removeSource)

concommand.Add("crabmeat_tpik_debug",function()
    local ply=LocalPlayer()
    if not IsValid(ply) then return end
    local ok=C.TPIKAvailable(ply)
    local transform=C.GetTPIKViewModelTransform()
    print("[Crabmeat TPIK] "..tostring(ok).." | "..tostring(reason)
        .." | vm="..tostring(sourcePath).." | world="..tostring(weaponModelPath)
        .." | weapon bone="..tostring(pose and pose.weaponBone)
        .." | exact VM transform="..tostring(transform~=nil))
end)
