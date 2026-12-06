GM.Name = "Crabmeat - GMod"
GM.Author = "LumiNinu"
GM.Email = ""
GM.Website = ""
DeriveGamemode("base")

Crabmeat = Crabmeat or {}
local C = Crabmeat
C.Version = "0.1.16"
C.Speed = 115
C.RunSpeed = 220
C.CrouchSpeed = 65
C.JumpPower = 200
C.GroundNormal = 0.60
C.Reach = 85
C.DoorReach = 33
C.EmptyWeapon = "weapon_crabmeat_empty"
C.ClickRange = 1400
C.Slots = 4
C.Items = {
    item_healthkit = {name = "Medkit", health = 25},
    item_healthvial = {name = "Health vial", health = 10},
    item_battery = {name = "Battery", armor = 15}
}
C.Usable = {
    prop_door_rotating = true, func_door = true, func_door_rotating = true,
    func_button = true, func_rot_button = true, func_healthcharger = true,
    item_healthcharger = true, item_suitcharger = true, func_recharge = true
}

C.AmmoBoxes = {
    item_ammo_pistol = "Pistol (20)", item_ammo_pistol_large = "Pistol (100)",
    item_ammo_smg1 = "SMG (45)", item_ammo_smg1_large = "SMG (225)",
    item_ammo_357 = "Revolver (6)", item_ammo_357_large = "Revolver (20)",
    item_box_buckshot = "Shotgun shells", item_ammo_ar2 = "Pulse rifle (20)",
    item_ammo_ar2_large = "Pulse rifle (100)", item_ammo_crossbow = "Crossbow bolts",
    item_ammo_smg1_grenade = "SMG grenade", item_ammo_ar2_altfire = "Pulse energy ball"
}
C.AmmoPickup = {
    item_ammo_pistol={"Pistol",20}, item_ammo_pistol_large={"Pistol",100},
    item_ammo_smg1={"SMG1",45}, item_ammo_smg1_large={"SMG1",225},
    item_ammo_357={"357",6}, item_ammo_357_large={"357",20},
    item_box_buckshot={"Buckshot",20}, item_ammo_ar2={"AR2",20},
    item_ammo_ar2_large={"AR2",100}, item_ammo_crossbow={"XBowBolt",6},
    item_ammo_smg1_grenade={"SMG1_Grenade",1}, item_ammo_ar2_altfire={"AR2AltFire",1}
}
C.WeaponClasses = {
    weapon_crowbar = "Crowbar", weapon_stunstick = "Stunstick",
    weapon_pistol = "Pistol", weapon_357 = "Revolver", weapon_smg1 = "SMG",
    weapon_ar2 = "Pulse rifle", weapon_shotgun = "Shotgun",
    weapon_crossbow = "Crossbow", weapon_frag = "Grenade"
}
C.WeaponHoldTypes = {
    weapon_crowbar="melee", weapon_stunstick="melee2",
    weapon_pistol="pistol", weapon_357="revolver",
    weapon_smg1="smg", weapon_ar2="ar2",
    weapon_shotgun="shotgun", weapon_crossbow="crossbow",
    weapon_frag="grenade"
}
function C.GetItem(class)
    if not class or class == "" or class == C.EmptyWeapon then return end
    if C.Items[class] then return C.Items[class] end
    if C.AmmoBoxes[class] then return {name=C.AmmoBoxes[class],ammo=true} end
    local swep = weapons.GetStored(class)
    if C.WeaponClasses[class] or swep then
        return {name = C.WeaponClasses[class] or swep.PrintName or class, weapon = true}
    end
end

function C.IsGroundWeapon(ent)
    return IsValid(ent) and ent:IsWeapon() and ent:GetClass() ~= C.EmptyWeapon and not IsValid(ent:GetOwner())
end

function C.CanCarry(ent)
    if not IsValid(ent) or ent:IsWorld() or ent:IsPlayer() or ent:IsNPC() or ent:IsWeapon() or ent:IsVehicle() then return false end
    if IsValid(ent:GetParent()) or IsValid(ent:GetNWEntity("CrabmeatCarrier")) then return false end
    local class=ent:GetClass()
    if C.Items[class] or C.AmmoBoxes[class] or C.Usable[class] then return false end
    if ent:GetMoveType()~=MOVETYPE_VPHYSICS then return false end
    local size=(ent:OBBMaxs()-ent:OBBMins()):Length()
    if size>100 then return false end
    if CLIENT then return true end -- physics object is not reliably available on clients
    local phys=ent:GetPhysicsObject()
    return IsValid(phys) and ent:GetPhysicsObjectCount()==1 and phys:IsMotionEnabled() and phys:GetMass()<=40
end
function C.IsInteractive(ent,ply)
    if not IsValid(ent) or ent:IsWorld() then return false end
    local class = ent:GetClass()
    return C.Items[class] ~= nil or C.AmmoBoxes[class] ~= nil or C.Usable[class] == true or C.IsGroundWeapon(ent)
        or (IsValid(ply) and ply:GetNWString("CrabmeatEquipped","")=="" and not IsValid(ply:GetNWEntity("CrabmeatCarried")) and C.CanCarry(ent))
end

-- Model height must be independent of the standard 64-unit eye offset.
-- Keep the measured height within safe standing hull limits; no hull/scale changes.
function C.ModelEyeHeight(ply)
    local mins,maxs=ply:GetModelBounds()
    local modelScale=math.max(ply:GetModelScale(),0.05)
    local height=72
    if mins and maxs and maxs.z>mins.z then height=(maxs.z-mins.z)*modelScale end
    local fallback=math.Clamp(height*0.88,12,70)
    local pos=ply:GetPos()
    local eyes=ply:LookupAttachment("eyes")
    local att=eyes and eyes>0 and ply:GetAttachment(eyes)
    local function validPoint(point)
        if not point then return false end
        local d=point-pos
        return d.z>=8 and d.z<=math.max(height*1.35,76)
            and d.x*d.x+d.y*d.y<=math.max(24,height*0.45)^2
    end
    if att and validPoint(att.Pos) then return math.Clamp(att.Pos.z-pos.z,8,70) end
    local head=ply:LookupBone("ValveBiped.Bip01_Head1")
    if head~=nil then
        local mat=ply:GetBoneMatrix(head)
        local point=mat and mat:GetTranslation()
        if validPoint(point) then return math.Clamp(point.z-pos.z+height*0.045,8,70) end
    end
    return fallback
end

function C.CursorTrace(ply, direction, origin)
    origin = origin or ply:EyePos()
    return util.TraceLine({
        start = origin,
        endpos = origin + direction * C.ClickRange,
        filter = {ply,ply:GetNWEntity("CrabmeatCarried")},
        mask = MASK_SOLID
    })
end

function C.ClearMove(mv)
    mv:SetForwardSpeed(0)
    mv:SetSideSpeed(0)
    mv:SetUpSpeed(0)
end

function C.IsRunning(ply)
    return ply:GetNW2Bool("CrabmeatMoving",false) and ply:GetNWBool("CrabmeatRunning",false)
        and not ply:Crouching() and not IsValid(ply:GetNWEntity("CrabmeatCarried"))
end

-- Shared movement keeps engine collision, stairs and client prediction.
hook.Add("SetupMove", "Crabmeat.PointMove", function(ply, mv, cmd)
    if not ply:Alive() then return end
    C.ClearMove(mv)
    if ply:GetMoveType() ~= MOVETYPE_WALK then return end
    if CLIENT and ply == LocalPlayer() and C.Aiming then return end
    if SERVER and ply.CrabmeatAimInput and ply.CrabmeatAimInput.aim and ply.CrabmeatAimInput.untilTime>CurTime() then return end
    if not ply:GetNW2Bool("CrabmeatMoving", false) then return end
    local delta = ply:GetNW2Vector("CrabmeatGoal") - mv:GetOrigin()
    delta.z = 0
    local distance = delta:Length()
    if distance <= 5 then return end
    local direction = delta / distance
    local yaw = Angle(0, mv:GetMoveAngles().y, 0)
    local crouch=cmd:KeyDown(IN_DUCK) or ply:Crouching()
    local running=C.IsRunning(ply) and not crouch
    local cap=crouch and C.CrouchSpeed or (running and C.RunSpeed or C.Speed)
    local speed=math.min(cap, math.max(32,distance*7))
    local buttons=bit.band(mv:GetButtons(),bit.bnot(IN_SPEED))
    if running then buttons=bit.bor(buttons,IN_SPEED) end
    mv:SetButtons(buttons)
    mv:SetMaxClientSpeed(cap)
    mv:SetMaxSpeed(cap)
    mv:SetForwardSpeed(direction:Dot(yaw:Forward()) * speed)
    mv:SetSideSpeed(direction:Dot(yaw:Right()) * speed)
end)

hook.Add("StartCommand", "Crabmeat.BlockDefaultControls", function(ply, cmd)
    if not ply:Alive() then return end
    cmd:ClearMovement()
    if cmd:GetImpulse()==100 then cmd:SetImpulse(0) end
    -- Never depend on VGUI-captured command buttons for the server firing state.
    cmd:RemoveKey(bit.bor(IN_ATTACK, IN_ATTACK2, IN_RELOAD, IN_WALK, IN_USE,
        IN_JUMP, IN_DUCK, IN_SPEED, IN_FORWARD, IN_BACK, IN_MOVELEFT, IN_MOVERIGHT))
    local crouch,jump
    if SERVER then
        local state=ply.CrabmeatMotion
        crouch=state and state.crouch and state.expires>CurTime()
        jump=(ply.CrabmeatJumpUntil or 0)>CurTime()
    elseif ply==LocalPlayer() then
        crouch=C.CrouchHeld
        jump=(C.LocalJumpUntil or 0)>RealTime()
    end
    if crouch then cmd:AddKey(IN_DUCK) end
    if not crouch and C.IsRunning(ply) then cmd:AddKey(IN_SPEED) end
    if jump and not crouch and ply:OnGround() then cmd:AddKey(IN_JUMP) end
    local wep=ply:GetActiveWeapon()
    if not IsValid(wep) or wep:GetClass()==C.EmptyWeapon then return end
    local aim,fire,reload=false,false,false
    if SERVER then
        local state=ply.CrabmeatAimInput
        local selected=ply:GetNWString("CrabmeatEquipped","")
        if state and state.untilTime>CurTime() and not ply.CrabmeatInventoryOpen
            and selected==wep:GetClass() and ply:HasWeapon(selected) then
            aim,fire,reload=state.aim,state.fire,state.reload
        end
        if aim and ply.CrabmeatRoute then C.Stop(ply) end
    elseif ply==LocalPlayer() then
        aim=C.Aiming and not C.InventoryOpen and ply:GetNWString("CrabmeatEquipped","")==wep:GetClass()
        fire=aim and C.AimFire
        reload=aim and C.AimReload
    end
    if aim then
        if fire then cmd:AddKey(IN_ATTACK) end
        if reload then cmd:AddKey(IN_RELOAD) end
    end
end)

-- A real, non-spawnable empty-hands weapon makes holstering reversible
-- without deleting owned weapons or reconstructing their clips.
local empty={
    Base="weapon_base",PrintName="Empty hands",Spawnable=false,AdminOnly=false,
    ViewModel="",WorldModel="",DrawAmmo=false,DrawCrosshair=false,UseHands=false,
    Primary={ClipSize=-1,DefaultClip=-1,Automatic=false,Ammo="none"},
    Secondary={ClipSize=-1,DefaultClip=-1,Automatic=false,Ammo="none"}
}
function empty:Initialize() self:SetHoldType("normal") end
function empty:PrimaryAttack() end
function empty:SecondaryAttack() end
function empty:DrawWorldModel() end
weapons.Register(empty,C.EmptyWeapon)
