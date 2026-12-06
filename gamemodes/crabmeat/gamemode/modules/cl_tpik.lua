-- Crabmeat TPIK.
-- The local ViewModel supplies animated wrist/finger targets. The actual
-- world weapon is placed at the player's anim_attachment_RH, not at a
-- ViewModel weapon_bone (those coordinate systems are not interchangeable).
local C=Crabmeat
local enabled=CreateClientConVar("crabmeat_tpik","1",true,false,"Use first person body weapon IK",0,1)

local source,sourcePath,frame,pose,reason,cachedWeapon
local vmOrigin,vmAngles,vmTransformFrame
local weaponModels=setmetatable({},{__mode="k"})
-- SolveArm controls Bip01_*_Hand, so use that exact target first.
local boneNames={
    R={"ValveBiped.Bip01_R_Hand","ValveBiped.Bip01_R_Wrist"},
    L={"ValveBiped.Bip01_L_Hand","ValveBiped.Bip01_L_Wrist"}
}
local oneHand={weapon_pistol=true,weapon_357=true,weapon_crowbar=true,weapon_stunstick=true,weapon_frag=true}

-- Fine adjustment relative to the model's native right-hand attachment.
-- Defaults intentionally stay at zero: anim_attachment_RH is authored for
-- the weapon hold transform. These are client-side calibration controls.
local weaponOffsetX=CreateClientConVar("crabmeat_tpik_weapon_x","0",true,false,"TPIK weapon local X offset",-32,32)
local weaponOffsetY=CreateClientConVar("crabmeat_tpik_weapon_y","0",true,false,"TPIK weapon local Y offset",-32,32)
local weaponOffsetZ=CreateClientConVar("crabmeat_tpik_weapon_z","0",true,false,"TPIK weapon local Z offset",-32,32)
local weaponPitch=CreateClientConVar("crabmeat_tpik_weapon_pitch","0",true,false,"TPIK weapon local pitch",-180,180)
local weaponYaw=CreateClientConVar("crabmeat_tpik_weapon_yaw","0",true,false,"TPIK weapon local yaw",-180,180)
local weaponRoll=CreateClientConVar("crabmeat_tpik_weapon_roll","0",true,false,"TPIK weapon local roll",-180,180)

local function restoreWorldModel(ply)
    local state=weaponModels[ply]
    if not state then return end
    if IsValid(state.weapon) and state.weapon.SetNoDraw then
        state.weapon:SetNoDraw(state.noDraw==true)
    end
    if IsValid(state.model) then state.model:Remove() end
    weaponModels[ply]=nil
end

local function restoreAllWorldModels()
    for ply in pairs(weaponModels) do restoreWorldModel(ply) end
end

local function removeSource()
    restoreAllWorldModels()
    if IsValid(source) then source:Remove() end
    source,sourcePath,frame,pose,cachedWeapon=nil,nil,nil,nil,nil
    vmOrigin,vmAngles,vmTransformFrame=nil,nil,nil
end

local function removeLocalSource()
    local ply=LocalPlayer()
    if IsValid(ply) then restoreWorldModel(ply) end
    if IsValid(source) then source:Remove() end
    source,sourcePath,frame,pose=nil,nil,nil,nil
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
    local state=weaponModels[ply]
    if state and state.weapon~=wep then
        restoreWorldModel(ply)
        state=nil
    end
    local path=wep.WorldModel
    if not isstring(path) or path=="" or path=="models/error.mdl" then path=wep:GetModel() end
    if not isstring(path) or path=="" or path=="models/error.mdl" or not util.IsValidModel(path) then
        reason="invalid WorldModel: "..tostring(path)
        restoreWorldModel(ply)
        return nil
    end
    if not state or not IsValid(state.model) or state.path~=path then
        local originalNoDraw
        if state and state.weapon==wep then
            originalNoDraw=state.noDraw
        else
            originalNoDraw=wep.GetNoDraw and wep:GetNoDraw() or false
        end
        if state and IsValid(state.model) then state.model:Remove() end
        local model=ClientsideModel(path,RENDERGROUP_OPAQUE)
        if not IsValid(model) then
            restoreWorldModel(ply)
            reason="cannot create WorldModel"
            return nil
        end
        model:SetNoDraw(true)
        state={model=model,path=path,weapon=wep,noDraw=originalNoDraw}
        weaponModels[ply]=state
    end
    if wep.GetSkin then state.model:SetSkin(wep:GetSkin()) end
    if wep.GetNumBodyGroups and wep.GetBodygroup then
        for i=0,wep:GetNumBodyGroups()-1 do state.model:SetBodygroup(i,wep:GetBodygroup(i)) end
    end
    if wep.GetColor then state.model:SetColor(wep:GetColor()) end
    if wep.GetModelScale then
        local scale=wep:GetModelScale()
        if isnumber(scale) and scale>0 then state.model:SetModelScale(scale) end
    end
    wep:SetNoDraw(true)
    return state
end

local function unavailable(ply,message)
    reason=message
    if IsValid(ply) then restoreWorldModel(ply) end
    return nil
end

local function playerWeaponAnchor(ply)
    local id=ply:LookupAttachment("anim_attachment_RH")
    local att=id and id>0 and ply:GetAttachment(id)
    if att and att.Pos and att.Ang then return att.Pos,att.Ang,"anim_attachment_RH" end
    local hand=ply:LookupBone("ValveBiped.Bip01_R_Hand")
    local mat=hand~=nil and ply:GetBoneMatrix(hand)
    if mat then return mat:GetTranslation(),mat:GetAngles(),"right-hand bone fallback" end
end

-- Preserve the weapon model's native transform relative to the player's
-- hand attachment, then move that same pivot onto the animated c_hands wrist.
local function captureWeaponGrip(ply,wep)
    ply:SetupBones()
    local hand=ply:LookupBone("ValveBiped.Bip01_R_Hand")
    local handMat=hand~=nil and ply:GetBoneMatrix(hand)
    if not handMat then return nil end
    local handPos,handAng=handMat:GetTranslation(),handMat:GetAngles()
    local anchorPos,anchorAng,anchorName=playerWeaponAnchor(ply)
    if not anchorPos then anchorPos,anchorAng,anchorName=handPos,handAng,"right-hand bone fallback" end
    local attachPos,attachAng=WorldToLocal(anchorPos,anchorAng,handPos,handAng)
    local weaponPos,weaponAng=WorldToLocal(wep:GetPos(),wep:GetAngles(),anchorPos,anchorAng)
    if not isvector(weaponPos) or weaponPos:LengthSqr()>128^2 then
        weaponPos,weaponAng=vector_origin,angle_zero
        anchorName=anchorName.." (attachment fallback)"
    end
    return {
        attachPos=attachPos,attachAng=attachAng,
        weaponPos=weaponPos,weaponAng=weaponAng,anchor=anchorName
    }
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
    local hold=C.WeaponHoldTypes and C.WeaponHoldTypes[selected]
    if hold and wep.SetHoldType then wep:SetHoldType(hold) end
    wep.UseHands=true

    local vm=ply:GetViewModel()
    if not IsValid(vm) then return unavailable(ply,"missing ViewModel") end
    local handSource,handBasePos,handBaseAng
    local rh,rid,lh,lid
    -- Player:GetHands() is the animated c_hands rig. The weapon ViewModel
    -- itself is not a reliable source of hand/finger bones.
    local hands=ply.GetHands and ply:GetHands()
    if IsValid(hands) then
        hands:InvalidateBoneCache()
        hands:SetupBones()
        rh,rid=bone(hands,boneNames.R)
        lh,lid=bone(hands,boneNames.L)
        if rh then
            handSource=hands
            handBasePos,handBaseAng=hands:GetPos(),hands:GetAngles()
        end
    end

    -- Fallback only for custom c_models that actually contain arm bones.
    if not handSource then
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
        rh,rid=bone(source,boneNames.R)
        lh,lid=bone(source,boneNames.L)
        if rh then
            handSource=source
            handBasePos,handBaseAng=source:GetPos(),source:GetAngles()
        end
    end
    if not rh or not handSource then return unavailable(ply,"no animated right-hand bones in GetHands/ViewModel") end

    local rp,ra=WorldToLocal(rh:GetTranslation(),rh:GetAngles(),handBasePos,handBaseAng)
    if rp:LengthSqr()>96^2 or rp:LengthSqr()<0.01 then
        return unavailable(ply,"invalid right-hand transform")
    end
    local lp,la
    if lh and bodyRig(ply,"L") then
        lp,la=WorldToLocal(lh:GetTranslation(),lh:GetAngles(),handBasePos,handBaseAng)
        if lp:LengthSqr()>96^2 or lp:LengthSqr()<0.01 then lp,la=nil,nil end
    end
    if not oneHand[selected] and not lp then
        return unavailable(ply,"two-hand ViewModel has no left-hand target")
    end

    local grip=captureWeaponGrip(ply,wep)
    if not grip then return unavailable(ply,"cannot capture weapon grip transform") end
    local state=ensureWeaponModel(wep,ply)
    if not state then return unavailable(ply,reason or "WorldModel unavailable") end

    reason="active"
    pose={weapon=wep,rp=rp,ra=ra,lp=lp,la=la,rid=rid,lid=lid,
        handSource=handSource,viewModel=vm,worldModel=state.model,grip=grip}
    return pose
end

function C.TPIKAvailable(ply)
    return prepare(ply)~=nil
end

local function fingers(ply,side,handSource,sourceWrist,handAng)
    if sourceWrist==nil or not IsValid(handSource) then return end
    local prefix="ValveBiped.Bip01_"..side.."_"
    local sm=handSource:GetBoneMatrix(sourceWrist)
    if not sm then return end
    for _,suffix in ipairs({"Finger0","Finger01","Finger02","Finger1","Finger11","Finger12",
        "Finger2","Finger21","Finger22","Finger3","Finger31","Finger32","Finger4","Finger41","Finger42"}) do
        local id=ply:LookupBone(prefix..suffix)
        local src=handSource:LookupBone(prefix..suffix)
        if id~=nil and src~=nil then
            local mat=ply:GetBoneMatrix(id)
            local target=handSource:GetBoneMatrix(src)
            if mat and target then
                local _,localAngle=WorldToLocal(vector_origin,target:GetAngles(),vector_origin,sm:GetAngles())
                local _,desired=LocalToWorld(vector_origin,localAngle,vector_origin,handAng)
                mat:SetAngles(desired)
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

local function offsetWeapon(pos,ang)
    local offset=Vector(weaponOffsetX:GetFloat(),weaponOffsetY:GetFloat(),weaponOffsetZ:GetFloat())
    local rotation=Angle(weaponPitch:GetFloat(),weaponYaw:GetFloat(),weaponRoll:GetFloat())
    return LocalToWorld(offset,rotation,pos,ang)
end

function C.ApplyWeaponTPIK(ply)
    local p=prepare(ply)
    if not p or not C.SolveArm then return end

    local handSource=p.handSource
    if IsValid(handSource) then
        handSource:InvalidateBoneCache()
        handSource:SetupBones()
        local rh,rid=bone(handSource,boneNames.R)
        local lh,lid=bone(handSource,boneNames.L)
        if rh then
            p.rp,p.ra=WorldToLocal(rh:GetTranslation(),rh:GetAngles(),handSource:GetPos(),handSource:GetAngles())
            p.rid=rid
        end
        if lh then
            p.lp,p.la=WorldToLocal(lh:GetTranslation(),lh:GetAngles(),handSource:GetPos(),handSource:GetAngles())
            p.lid=lid
        end
    end

    local origin,angles=viewModelTransform(ply)
    local scale=math.Clamp(ply:GetNWFloat("CrabmeatEyeHeight",64)/64,0.35,1.3)
    local rp,ra=LocalToWorld(p.rp*scale,p.ra,origin,angles)
    local actual,actualAng=C.SolveArm(ply,1,rp,"R",ra)
    if not actual then return end
    fingers(ply,"R",handSource,p.rid,actualAng)

    if p.lp and not ply:GetNWBool("CrabmeatLightRaised",false) then
        local lp,la=LocalToWorld(p.lp*scale,p.la,origin,angles)
        local _,leftAng=C.SolveArm(ply,1,lp,"L",la)
        if leftAng then fingers(ply,"L",handSource,p.lid,leftAng) end
    end

    -- Re-anchor the actual WorldModel's native grip transform to the animated
    -- right hand. This preserves different pivots for pistol and shotgun.
    local targetAttachPos,targetAttachAng=LocalToWorld(
        p.grip.attachPos,p.grip.attachAng,actual,actualAng)
    local weaponPos,weaponAng=LocalToWorld(
        p.grip.weaponPos,p.grip.weaponAng,targetAttachPos,targetAttachAng)
    p.worldPos,p.worldAng=offsetWeapon(weaponPos,weaponAng)
    p.weaponAnchor=p.grip.anchor
end
local function syncLocalWorldSequence(model,vm)
    if not IsValid(model) or not IsValid(vm) or not vm.GetSequenceName then return end
    local name=vm:GetSequenceName(vm:GetSequence())
    local seq=isstring(name) and model:LookupSequence(name) or -1
    if seq and seq>=0 then
        if model:GetSequence()~=seq then model:ResetSequence(seq) end
        model:SetCycle(math.Clamp(vm:GetCycle(),0,1))
        model:SetPlaybackRate(0)
    end
end

local function drawWeaponForPlayer(ply)
    if ply~=LocalPlayer() then
        -- Remote players keep the engine's own SWEP world model and hold pose.
        restoreWorldModel(ply)
        return
    end
    if not IsValid(ply) or not ply:Alive() or ply:InVehicle() then
        restoreWorldModel(ply)
        return
    end
    local selected=ply:GetNWString("CrabmeatEquipped","")
    local wep=ply:GetActiveWeapon()
    if selected=="" or not C.WeaponClasses[selected] or not IsValid(wep) or wep:GetClass()~=selected then
        restoreWorldModel(ply)
        return
    end
    local p=prepare(ply)
    if not p or not IsValid(p.worldModel) then return end
    local pos,ang=p.worldPos,p.worldAng
    if not pos or not ang then pos,ang=wep:GetPos(),wep:GetAngles() end
    syncLocalWorldSequence(p.worldModel,p.viewModel)
    p.worldModel:SetPos(pos)
    p.worldModel:SetAngles(ang)
    p.worldModel:SetRenderOrigin(pos)
    p.worldModel:SetRenderAngles(ang)
    p.worldModel:SetupBones()
    p.worldModel:DrawModel()
end
hook.Add("PostPlayerDraw","Crabmeat.TPIKWorldWeapon",drawWeaponForPlayer)

hook.Add("Think","Crabmeat.TPIKCleanup",function()
    local ply=LocalPlayer()
    if IsValid(ply) then
        local p=prepare(ply)
        if not p and (IsValid(source) or weaponModels[ply]) then
            if IsValid(source) then source:Remove() end
            source,sourcePath,frame,pose,cachedWeapon=nil,nil,nil,nil,nil
            vmOrigin,vmAngles,vmTransformFrame=nil,nil,nil
        end
    end
    -- TPIK is local-player-only. Restore any stale remote state from old builds.
    for owner,state in pairs(weaponModels) do
        if owner~=ply or not IsValid(owner) or not owner:Alive()
            or owner:GetActiveWeapon()~=state.weapon then
            restoreWorldModel(owner)
        end
    end
end)
hook.Add("ShutDown","Crabmeat.RemoveTPIKSource",removeSource)
hook.Add("OnReloaded","Crabmeat.ReloadTPIKSource",removeSource)

concommand.Add("crabmeat_tpik_debug",function()
    local ply=LocalPlayer()
    if not IsValid(ply) then return end
    local ok=C.TPIKAvailable(ply)
    local state=weaponModels[ply]
    local transform=C.GetTPIKViewModelTransform()
    print("[Crabmeat TPIK] "..tostring(ok).." | "..tostring(reason)
        .." | weapon="..tostring(ply:GetNWString("CrabmeatEquipped",""))
        .." | world="..tostring(state and state.path)
        .." | anchor="..tostring(pose and pose.weaponAnchor or "waiting for body pose")
        .." | hands="..tostring(pose and IsValid(pose.handSource) and pose.handSource:GetModel() or "missing")
        .." | gripLocal="..tostring(pose and pose.grip and pose.grip.weaponPos or "none")
        .." | handBone="..tostring(pose and (pose.rid or "none"))
        .." | exact VM transform="..tostring(transform~=nil))
end)
