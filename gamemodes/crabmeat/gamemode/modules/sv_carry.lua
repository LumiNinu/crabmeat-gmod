local C=Crabmeat
local held={}
local function target(ply,state)
    local ang=Angle(0,ply:EyeAngles().y,0)
    local offset=ply.GetCurrentViewOffset and ply:GetCurrentViewOffset() or ply:GetViewOffset()
    local center=ply:GetPos()+Vector(0,0,math.max(18,offset.z*0.65))
        +ang:Forward()*state.distance+ang:Right()*(state.two and 0 or 10)
    return center,ang
end
local function sweep(ply,ent,startPos,endPos,radius,halfHeight)
    return util.TraceHull({start=startPos,endpos=endPos,
        mins=Vector(-radius,-radius,-halfHeight),maxs=Vector(radius,radius,halfHeight),
        filter={ply,ent},mask=MASK_SOLID})
end
-- Move the original physics body as well as the visible entity. Keeping
-- VPHYSICS while motion is disabled prevents the old body transform from
-- replacing the new position when the object is released.
local function place(ent,pos,ang)
    ent:SetAngles(ang)
    ent:SetPos(pos)
    local phys=ent:GetPhysicsObject()
    if IsValid(phys) then
        phys:SetAngles(ang)
        phys:SetPos(pos)
    end
end
function C.StartCarry(ply,ent,hit)
    if not ply:Alive() or ply:GetNWString("CrabmeatEquipped","")~="" or held[ply] or not C.CanCarry(ent) then return false end
    if ply:WorldSpaceCenter():DistToSqr(hit)>55^2 then return false end
    if constraint and constraint.HasConstraints and constraint.HasConstraints(ent) then return false end
    if hook.Run("PlayerUse",ply,ent)==false then return false end
    if ent:GetPhysicsObjectCount()~=1 then return false end
    local phys=ent:GetPhysicsObject()
    local size=(ent:OBBMaxs()-ent:OBBMins()):Length()
    local two=size>28 or phys:GetMass()>6
    if two and (ply:GetNWBool("CrabmeatLightBeam",false) or ply:GetNWBool("CrabmeatLightRaised",false)) then
        C.Notice(ply,"Switch flashlight off before using both hands"); return false
    end
    local dimensions=ent:OBBMaxs()-ent:OBBMins()
    local radius=math.Clamp(math.sqrt(dimensions.x^2+dimensions.y^2)*0.45,2,35)
    local halfHeight=math.max(1,dimensions.z*0.45)
    local state={entity=ent,group=ent:GetCollisionGroup(),move=ent:GetMoveType(),
        motion=phys:IsMotionEnabled(),two=two,distance=math.max(two and 36 or 26,radius+20),
        radius=radius,halfHeight=halfHeight}
    local center,ang=target(ply,state)
    local start=ent:WorldSpaceCenter()
    local lift=sweep(ply,ent,start,start+Vector(0,0,math.max(3,halfHeight*0.2)),radius,halfHeight)
    if lift.StartSolid then C.Notice(ply,"No room to lift"); return false end
    local tr=sweep(ply,ent,lift.HitPos,center,radius,halfHeight)
    if tr.Hit or tr.StartSolid then C.Notice(ply,"No room to hold"); return false end
    held[ply]=state
    ent:SetNWEntity("CrabmeatCarrier",ply)
    phys:EnableMotion(false)
    ent:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)
    ent:SetAngles(ang)
    place(ent,center-(ent:LocalToWorld(ent:OBBCenter())-ent:GetPos()),ang)
    state.lastPos=ent:GetPos()
    state.lastAng=ent:GetAngles()
    ply:SetNWEntity("CrabmeatCarried",ent)
    ply:SetNWBool("CrabmeatCarryTwo",two)
    C.Stop(ply)
    return true
end
function C.ReleaseCarry(ply)
    local state=held[ply]
    if not state then return end
    held[ply]=nil
    if IsValid(ply) then ply:SetNWEntity("CrabmeatCarried",NULL); ply:SetNWBool("CrabmeatCarryTwo",false) end
    local ent=state.entity
    if not IsValid(ent) then return end
    local pos=state.lastPos or ent:GetPos()
    local ang=state.lastAng or ent:GetAngles()
    ent:SetNWEntity("CrabmeatCarrier",NULL)
    if ent:GetMoveType()~=state.move then ent:SetMoveType(state.move) end
    ent:SetCollisionGroup(state.group)
    local phys=ent:GetPhysicsObject()
    if IsValid(phys) then phys:EnableMotion(false) end
    place(ent,pos,ang)
    if IsValid(phys) then
        phys:SetVelocity(vector_origin)
        phys:AddAngleVelocity(-phys:GetAngleVelocity())
        phys:EnableMotion(state.motion)
        if state.motion then phys:Wake() end
    end
end
hook.Add("Think","Crabmeat.Carry",function()
    for ply,state in pairs(held) do
        local ent=state.entity
        if not IsValid(ply) or not ply:Alive() or not IsValid(ent) then C.ReleaseCarry(ply)
        else
            local center,ang=target(ply,state)
            local start=ent:WorldSpaceCenter()
            local tr=sweep(ply,ent,start,center,state.radius,state.halfHeight)
            if tr.StartSolid or start:DistToSqr(center)>85^2 then C.ReleaseCarry(ply)
            else
                local nextAng=tr.Hit and ent:GetAngles() or ang
                ent:SetAngles(nextAng)
                local pos=tr.HitPos-(ent:LocalToWorld(ent:OBBCenter())-ent:GetPos())
                place(ent,pos,nextAng)
                state.lastPos=pos
                state.lastAng=nextAng
            end
        end
    end
end)
hook.Add("PlayerDisconnected","Crabmeat.ReleaseCarry",C.ReleaseCarry)
hook.Add("PreCleanupMap","Crabmeat.ReleaseAllCarry",function()
    for ply in pairs(held) do C.ReleaseCarry(ply) end
end)
