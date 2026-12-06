local C=Crabmeat
util.AddNetworkString("CrabmeatSpawn")
net.Receive("CrabmeatSpawn",function(_,ply)
    if not ply:Alive() or not ply:IsAdmin() then return end
    if (ply.CrabmeatNextSpawn or 0)>CurTime() then return end
    ply.CrabmeatNextSpawn=CurTime()+0.5
    local kind=net.ReadUInt(2)
    local value=net.ReadString()
    if #value>160 then return end
    local class,model
    if kind==0 then
        local swep=weapons.GetStored(value)
        if not C.WeaponClasses[value] and not (swep and swep.Spawnable) then return end
        class=value
    elseif kind==1 then
        if not C.Items[value] then return end
        class=value
    elseif kind==2 then
        if not string.StartWith(value,"models/") or not util.IsValidModel(value) or not util.IsValidProp(value) then return end
        class="prop_physics"
        model=value
    elseif kind==3 then
        if not C.AmmoBoxes[value] then return end
        class=value
    else return end
    local pos=ply:WorldSpaceCenter()
    local forward=Angle(0,ply:EyeAngles().y,0):Forward()
    local tr=util.TraceHull({start=pos,endpos=pos+forward*110,
        mins=Vector(-12,-12,-12),maxs=Vector(12,12,12),filter=ply,mask=MASK_SOLID})
    if tr.StartSolid or pos:DistToSqr(tr.HitPos)<44^2 or not util.IsInWorld(tr.HitPos) then
        C.Notice(ply,"No room to spawn"); return
    end
    local ent=ents.Create(class)
    if not IsValid(ent) then return end
    if model then ent:SetModel(model) end
    ent:SetPos(tr.HitPos)
    ent:SetAngles(Angle(0,ply:EyeAngles().y,0))
    ent:Spawn()
    if IsValid(ent) then
        if kind==0 and not ent:IsWeapon() then ent:Remove(); return end
        ent:Activate()
        ent:SetCreator(ply)
        -- Base is not Sandbox: AddCleanup is not guaranteed to exist.
        if cleanup and cleanup.Add then cleanup.Add(ply,"props",ent) end
        if undo and undo.Create and undo.AddEntity and undo.SetPlayer and undo.Finish then
            undo.Create("Crabmeat spawn")
            undo.AddEntity(ent)
            undo.SetPlayer(ply)
            undo.Finish()
        end
    end
end)
