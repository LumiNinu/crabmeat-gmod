local C = Crabmeat
util.AddNetworkString("CrabmeatClick")
util.AddNetworkString("CrabmeatMenu")
util.AddNetworkString("CrabmeatReach")
util.AddNetworkString("CrabmeatStop")

function C.Stop(ply)
    ply.CrabmeatRoute = nil
    ply:SetNW2Bool("CrabmeatMoving", false)
    ply:SetNWBool("CrabmeatRunning",false)
end

local function floorAt(ply, position, up, down)
    local mins,maxs=ply:GetHull()
    if ply:Crouching() then mins,maxs=ply:GetHullDuck() end
    local tr=util.TraceHull({start=position+Vector(0,0,math.max(up,32)),
        endpos=position-Vector(0,0,down),mins=mins,maxs=maxs,filter=ply,mask=MASK_PLAYERSOLID})
    if tr.Hit and not tr.StartSolid and not tr.AllSolid and not tr.HitSky and tr.HitNormal.z>=C.GroundNormal then
        return tr.HitPos+Vector(0,0,1)
    end
    local surface=util.TraceLine({start=position+Vector(0,0,8),endpos=position-Vector(0,0,down),filter=ply,mask=MASK_PLAYERSOLID})
    if not surface.Hit or surface.HitNormal.z<C.GroundNormal then return end
    local n=surface.HitNormal
    local lift=(math.abs(n.x)*math.max(math.abs(mins.x),math.abs(maxs.x))+math.abs(n.y)*math.max(math.abs(mins.y),math.abs(maxs.y)))/math.max(n.z,0.1)
    local goal=surface.HitPos+Vector(0,0,lift+1)
    local fit=util.TraceHull({start=goal,endpos=goal,mins=mins,maxs=maxs,filter=ply,mask=MASK_PLAYERSOLID})
    if not fit.StartSolid and not fit.AllSolid then return goal end
end

local function closeEnough(ply,ent,hit)
    if C.Usable[ent:GetClass()] then
        local shoulder=ply:GetPos()+Vector(0,0,math.max(12,ply:GetViewOffset().z*0.75))
        return shoulder:DistToSqr(hit)<=C.DoorReach^2
    end
    if C.CanCarry(ent) then return ply:WorldSpaceCenter():DistToSqr(hit)<=55^2 end
    return ply:EyePos():DistToSqr(hit)<=C.Reach^2
end

local function tryUse(ply, ent, localHit)
    if not C.IsInteractive(ent,ply) then return false end
    local hit = ent:LocalToWorld(localHit)
    if not closeEnough(ply,ent,hit) then return false end
    local tr = util.TraceLine({start = ply:EyePos(), endpos = hit,
        filter = ply, mask = MASK_SOLID})
    if tr.Hit and tr.Entity ~= ent then return false end
    -- The effect starts before the door moves. All actual use remains server-side.
    local class = ent:GetClass()
    if C.Usable[class] then
        if (ply.CrabmeatReachUntil or 0) > CurTime() then return true end
        ply.CrabmeatReachUntil = CurTime() + 0.65
        net.Start("CrabmeatReach")
        net.WriteEntity(ent)
        net.WriteVector(localHit)
        net.Send(ply)
        timer.Simple(0.32,function()
            if not IsValid(ply) or not ply:Alive() or not IsValid(ent) then return end
            local current=ent:LocalToWorld(localHit)
            if ply.CrabmeatInventoryOpen or not closeEnough(ply,ent,current) then return end
            local check=util.TraceLine({start=ply:EyePos(),endpos=current,filter=ply,mask=MASK_SOLID})
            if check.Hit and check.Entity~=ent then return end
            if hook.Run("PlayerUse",ply,ent)==false then return end
            if class=="prop_door_rotating" or class=="func_door" or class=="func_door_rotating" then
                ent:Fire("Use","",0,ply,ply)
            else
                ent:Use(ply,ply,USE_ON,1)
            end
        end)
    elseif C.Items[class] or C.AmmoBoxes[class] or C.IsGroundWeapon(ent) then
        C.Pickup(ply, ent)
    elseif C.CanCarry(ent) then
        return C.StartCarry(ply,ent,hit)
    end
    return true
end

local function beginMove(ply, goal, ent, localHit, running, jumping)
    ply.CrabmeatRoute = {
        goal = goal, entity = ent, localHit = localHit,
        sample = ply:GetPos(), nextCheck = CurTime() + 0.9,
        jumping=jumping, started=CurTime(),
        expires = CurTime() + 20
    }
    ply:SetNW2Vector("CrabmeatGoal", goal)
    ply:SetNW2Int("CrabmeatMoveID", (ply:GetNW2Int("CrabmeatMoveID",0)+1)%65536)
    ply:SetNWBool("CrabmeatRunning",running==true)
    ply:SetNW2Bool("CrabmeatMoving", true)
end

net.Receive("CrabmeatMenu", function(_, ply)
    local open = net.ReadBool()
    if not ply:Alive() then return end
    ply.CrabmeatInventoryOpen = open
    if open then ply.CrabmeatAimInput=nil; ply.CrabmeatMotion=nil; ply.CrabmeatJumpUntil=0; C.Stop(ply); C.SyncInventory(ply) end
end)

net.Receive("CrabmeatStop",function(_,ply) if ply:Alive() then C.Stop(ply) end end)

net.Receive("CrabmeatClick", function(_, ply)
    local direction = net.ReadNormal()
    local origin = net.ReadVector()
    local running,jumping=net.ReadBool(),net.ReadBool()
    if not ply:Alive() or ply.CrabmeatInventoryOpen or ply:GetMoveType() ~= MOVETYPE_WALK then return end
    local aim=ply.CrabmeatAimInput
    if aim and aim.aim and aim.untilTime>CurTime() then return end
    if direction:LengthSqr()<0.8 then return end
    local now=CurTime()
    local route=ply.CrabmeatRoute
    -- A double click promotes the already validated path. Do not retrace
    -- from the newly turning camera or stop/restart the route on click #2.
    if running and not jumping and route and now-(route.started or 0)<=0.65
        and not ply:GetNWBool("CrabmeatRunning",false) then
        if not IsValid(ply:GetNWEntity("CrabmeatCarried")) then
            ply:SetNWBool("CrabmeatRunning",true)
            route.expires=now+20
        end
        return
    end
    if (ply.CrabmeatNextClick or 0)>now then return end
    ply.CrabmeatNextClick=now+0.07
    if direction:Dot(ply:EyeAngles():Forward())<0.30 then return end
    C.Stop(ply)
    local eye=ply:EyePos()
    if origin:DistToSqr(eye)>24^2 then origin=eye end
    local check=util.TraceLine({start=eye,endpos=origin,filter=ply,mask=MASK_SOLID})
    if check.Hit or check.StartSolid then origin=eye end
    local tr = C.CursorTrace(ply, direction,origin)
    if not tr.Hit or tr.HitSky then return end
    local ent = tr.Entity
    if C.IsInteractive(ent,ply) and not jumping then
        local hit=tr.HitPos
        if C.Usable[ent:GetClass()] then
            -- Aim for a reachable point on the visible surface, not the top of a tall door.
            local target=Vector(hit.x,hit.y,ply:GetPos().z+math.max(12,ply:GetViewOffset().z*0.75))
            local surface=util.TraceLine({start=target+tr.HitNormal*20,endpos=target-tr.HitNormal*12,filter=ply,mask=MASK_SOLID})
            if surface.Entity==ent then hit=surface.HitPos end
        end
        local localHit = ent:WorldToLocal(hit)
        if tryUse(ply, ent, localHit) then return end
        local away = ply:GetPos() - hit
        away.z = 0
        if away:LengthSqr() < 1 then away = -direction; away.z = 0 end
        away:Normalize()
        local stand = hit + away * (C.Usable[ent:GetClass()] and 20 or 24)
        local goal = floorAt(ply, stand, 24, 150)
        if goal then beginMove(ply, goal, ent, localHit, running, false)
        else C.Notice(ply, "Cannot reach object") end
        return
    end
    local floorPoint=tr.HitPos
    if tr.HitNormal.z < C.GroundNormal then
        -- A click on a low stair riser can target its top tread, not a vertical wall.
        local n=Vector(tr.HitNormal.x,tr.HitNormal.y,0)
        if n:LengthSqr()<0.1 then return end
        n:Normalize()
        local step=tr.HitPos-n*12
        local top=util.TraceLine({start=step+Vector(0,0,24),endpos=step-Vector(0,0,2),filter=ply,mask=MASK_PLAYERSOLID})
        if not top.Hit or top.StartSolid or top.HitNormal.z<C.GroundNormal or top.HitPos.z-tr.HitPos.z>22 then return end
        floorPoint=top.HitPos
    end
    local goal = floorAt(ply, floorPoint, 32, 24)
    if goal then beginMove(ply, goal,nil,nil,running,jumping) end
end)

hook.Add("Think", "Crabmeat.RouteThink", function()
    for _, ply in ipairs(player.GetAll()) do
        local route = ply.CrabmeatRoute
        if route then
            local now = CurTime()
            if not ply:Alive() or now > route.expires or ply:GetMoveType() ~= MOVETYPE_WALK then
                C.Stop(ply)
            elseif route.entity ~= nil and not IsValid(route.entity) then
                C.Stop(ply)
            elseif IsValid(route.entity) and tryUse(ply, route.entity, route.localHit) then
                C.Stop(ply)
            elseif ply:GetPos():DistToSqr(route.goal) <= (IsValid(route.entity) and 11 or 16) ^ 2 then
                C.Stop(ply)
                if IsValid(route.entity) then C.Notice(ply, "Cannot reach object") end
            elseif route.jumping and ply:OnGround() and (route.goal-ply:GetPos()):Length2D()<78 and not ply:Crouching() then
                route.jumping=false
                ply.CrabmeatJumpUntil=now+0.12
                route.nextCheck=now+1.25
            elseif now >= route.nextCheck then
                if ply:OnGround() and ply:GetPos():DistToSqr(route.sample) < 5 ^ 2 then
                    C.Stop(ply)
                    C.Notice(ply, "Path blocked")
                else
                    route.sample = ply:GetPos()
                    route.nextCheck = now + 0.9
                end
            end
        end
    end
end)

-- Spawn sample items for a local/admin test, no external content.
concommand.Add("crabmeat_test_items", function(ply)
    if not IsValid(ply) or not ply:IsAdmin() or not ply:Alive() then return end
    if (ply.CrabmeatNextTest or 0) > CurTime() then return end
    ply.CrabmeatNextTest = CurTime() + 5
    local tr = util.TraceLine({start = ply:EyePos(), endpos = ply:EyePos() + ply:EyeAngles():Forward() * 180,
        filter = ply, mask = MASK_SOLID})
    local right = ply:EyeAngles():Right()
    right.z = 0
    right:Normalize()
    local origin = tr.HitPos + tr.HitNormal * 20
    for i, class in ipairs({"item_healthkit", "item_healthvial", "item_battery"}) do
        local ent = ents.Create(class)
        local pos = origin + right * ((i - 2) * 32)
        if IsValid(ent) then
            if util.IsInWorld(pos) then
                ent:SetPos(pos)
                ent:Spawn()
            else ent:Remove() end
        end
    end
end)
