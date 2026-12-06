-- Crabmeat TPIK.
-- The local ViewModel supplies animated hand/finger targets for the body IK.
-- By default Source draws the real SWEP WorldModel, preserving its authored
-- model/attachment transform. A manually placed clientside clone remains as
-- an opt-in fallback for models that need per-weapon calibration.
local C=Crabmeat
local enabled=CreateClientConVar("crabmeat_tpik","1",true,false,"Use first person body weapon IK",0,1)
local nativeWorldModel=CreateClientConVar("crabmeat_tpik_native_worldmodel","1",true,false,"Use the engine SWEP WorldModel attachment instead of a manually placed clone",0,1)

local source,sourcePath,frame,pose,reason,cachedWeapon
local vmOrigin,vmAngles,vmTransformFrame
local weaponModels=setmetatable({},{__mode="k"})
-- Match the hand first, as Z-City does. Wrist/Ulna are twist helpers, not the
-- primary grip target; preferring Wrist makes the weapon roll sideways on rigs
-- where the wrist bone has a different local axis from the actual hand.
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

-- Let Source render the actual SWEP entity for the local first-person body.
-- The old path cloned WorldModel and guessed its origin/angles from the player
-- hand attachment. That bypassed the weapon entity's own model/attachment
-- transform and was the source of the sideways shotgun/rifle orientation.
local function ensureNativeWorldModel(wep,ply)
    local state=weaponModels[ply]
    if state and state.weapon~=wep then
        restoreWorldModel(ply)
        state=nil
    end
    if state and state.native then
        if wep.SetNoDraw then wep:SetNoDraw(false) end
        return state
    end
    if state then restoreWorldModel(ply) end
    local originalNoDraw=wep.GetNoDraw and wep:GetNoDraw() or false
    state={weapon=wep,noDraw=originalNoDraw,native=true}
    weaponModels[ply]=state
    if wep.SetNoDraw then wep:SetNoDraw(false) end
    return state
end

local function unavailable(ply,message)
    reason=message
    if IsValid(ply) then restoreWorldModel(ply) end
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
    local hold=C.WeaponHoldTypes and C.WeaponHoldTypes[selected]
    if hold and wep.SetHoldType and wep.HoldType~=hold then wep:SetHoldType(hold) end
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
    if not rh then return unavailable(ply,"ViewModel has no right wrist/hand") end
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

    local state
    if nativeWorldModel:GetBool() then
        state=ensureNativeWorldModel(wep,ply)
    else
        state=ensureWeaponModel(wep,ply)
    end
    if not state then return unavailable(ply,reason or "WorldModel unavailable") end

    reason="active"
    pose={weapon=wep,rp=rp,ra=ra,lp=lp,la=la,rid=rid,lid=lid,
        viewModel=vm,worldModel=state.model,nativeWorldModel=state.native==true}
    return pose
end

function C.TPIKAvailable(ply)
    return prepare(ply)~=nil
end

local function fingers(ply,side,sourceWrist,handAng)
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

local function playerWeaponAnchor(ply)
    local id=ply:LookupAttachment("anim_attachment_RH")
    local att=id and id>0 and ply:GetAttachment(id)
    if att and att.Pos and att.Ang then return att.Pos,att.Ang,"anim_attachment_RH" end
    local hand=ply:LookupBone("ValveBiped.Bip01_R_Hand")
    local mat=hand~=nil and ply:GetBoneMatrix(hand)
    if mat then return mat:GetTranslation(),mat:GetAngles(),"right-hand bone fallback" end
end

local function offsetWeapon(pos,ang)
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
    fingers(ply,"R",p.rid,actualAng)

    -- The support hand must keep the same relative grip offset from the
    -- solved right wrist. Transforming both c_hands targets independently
    -- sends the left arm to a different world-space pose on many rigs.
    if p.lp and not oneHand[p.weapon:GetClass()] and not ply:GetNWBool("CrabmeatLightRaised",false) then
        local relative,rotation=WorldToLocal(p.lp*scale,p.la,p.rp*scale,p.ra)
        local lp,la=LocalToWorld(relative,rotation,actual,actualAng)
        local _,leftAng=C.SolveArm(ply,1,lp,"L",la)
        if leftAng then fingers(ply,"L",p.lid,leftAng) end
    end

    -- The default path leaves weapon placement to Source. This preserves the
    -- SWEP model's authored grip/attachment transform instead of guessing it
    -- from the player's wrist. The manual clone remains available for A/B tests.
    if nativeWorldModel:GetBool() then
        p.weaponAnchor="native SWEP attachment"
        p.worldPos,p.worldAng=nil,nil
        return
    end

    -- Legacy fallback for models that explicitly need manual calibration.
    local pos,ang,anchor=playerWeaponAnchor(ply)
    if not pos then pos,ang,anchor=actual,actualAng,"solved wrist fallback" end
    p.worldPos,p.worldAng=offsetWeapon(pos,ang)
    p.weaponAnchor=anchor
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
        -- Remote players always use the engine's native SWEP rendering.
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
    if not p then return end
    if p.nativeWorldModel then
        -- The engine draws the real SWEP WorldModel with its own attachment
        -- transform. Keep it visible and do not draw a second clientside copy.
        if IsValid(p.weapon) and p.weapon.SetNoDraw then p.weapon:SetNoDraw(false) end
        return
    end
    if not IsValid(p.worldModel) then return end
    local pos,ang=p.worldPos,p.worldAng
    if not pos or not ang then
        pos,ang=playerWeaponAnchor(ply)
        if pos then pos,ang=offsetWeapon(pos,ang) end
    end
    if not pos or not ang then return end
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
    for owner,state in pairs(weaponModels) do
        if not IsValid(owner) or not owner:Alive() or owner:GetActiveWeapon()~=state.weapon
            or owner:GetNWString("CrabmeatEquipped","")~=(IsValid(state.weapon) and state.weapon:GetClass() or "") then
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
        .." | world="..tostring(state and (state.native and "native SWEP model" or state.path))
        .." | nativeWM="..tostring(nativeWorldModel:GetBool())
        .." | anchor="..tostring(pose and pose.weaponAnchor or "waiting for body pose")
        .." | source="..tostring(sourcePath)
        .." | wrist="..tostring(pose and (pose.rid or "none"))
        .." | rightTarget="..tostring(pose and pose.rp or "none")
        .." | weaponPos="..tostring(pose and pose.worldPos or "not solved")
        .." | exact VM transform="..tostring(transform~=nil))
end)
