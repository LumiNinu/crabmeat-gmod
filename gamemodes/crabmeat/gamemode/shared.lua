GM.Name = "Crabmeat - GMod"
GM.Author = "LumiNinu"
GM.Email = ""
GM.Website = ""
DeriveGamemode("base")

Crabmeat = Crabmeat or {}
local C = Crabmeat
C.Version = "0.1.4"
C.Speed = 115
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

C.WeaponClasses = {
    weapon_crowbar = "Crowbar", weapon_stunstick = "Stunstick",
    weapon_pistol = "Pistol", weapon_357 = "Revolver", weapon_smg1 = "SMG",
    weapon_ar2 = "Pulse rifle", weapon_shotgun = "Shotgun",
    weapon_crossbow = "Crossbow", weapon_frag = "Grenade"
}
function C.GetItem(class)
    if not class or class == "" or class == C.EmptyWeapon then return end
    if C.Items[class] then return C.Items[class] end
    local swep = weapons.GetStored(class)
    if C.WeaponClasses[class] or swep then
        return {name = C.WeaponClasses[class] or swep.PrintName or class, weapon = true}
    end
end

function C.IsGroundWeapon(ent)
    return IsValid(ent) and ent:IsWeapon() and ent:GetClass() ~= C.EmptyWeapon and not IsValid(ent:GetOwner())
end

function C.IsInteractive(ent)
    if not IsValid(ent) or ent:IsWorld() then return false end
    local class = ent:GetClass()
    return C.Items[class] ~= nil or C.Usable[class] == true or C.IsGroundWeapon(ent)
end

function C.CursorTrace(ply, direction, origin)
    origin = origin or ply:EyePos()
    return util.TraceLine({
        start = origin,
        endpos = origin + direction * C.ClickRange,
        filter = ply,
        mask = MASK_SOLID
    })
end

function C.ClearMove(mv)
    mv:SetForwardSpeed(0)
    mv:SetSideSpeed(0)
    mv:SetUpSpeed(0)
end

-- Shared movement keeps engine collision, stairs and client prediction.
hook.Add("SetupMove", "Crabmeat.PointMove", function(ply, mv, cmd)
    if not ply:Alive() then return end
    C.ClearMove(mv)
    if ply:GetMoveType() ~= MOVETYPE_WALK then return end
    if CLIENT and ply == LocalPlayer() and C.Aiming then return end
    if not ply:GetNW2Bool("CrabmeatMoving", false) then return end
    local delta = ply:GetNW2Vector("CrabmeatGoal") - mv:GetOrigin()
    delta.z = 0
    local distance = delta:Length()
    if distance <= 10 then return end
    local direction = delta / distance
    local yaw = Angle(0, mv:GetMoveAngles().y, 0)
    local speed = math.min(C.Speed, distance * 5)
    mv:SetMaxSpeed(C.Speed)
    mv:SetMaxClientSpeed(C.Speed)
    mv:SetForwardSpeed(direction:Dot(yaw:Forward()) * speed)
    mv:SetSideSpeed(direction:Dot(yaw:Right()) * speed)
end)

hook.Add("StartCommand", "Crabmeat.BlockDefaultControls", function(ply, cmd)
    if not ply:Alive() then return end
    cmd:ClearMovement()
    local wep=ply:GetActiveWeapon()
    local selected=ply:GetNW2String("CrabmeatEquipped","")
    local armed=selected~="" and IsValid(wep) and wep:GetClass()==selected
    local aim=cmd:KeyDown(IN_WALK) and armed
    if SERVER then
        aim=aim and not ply.CrabmeatInventoryOpen
        if aim and ply.CrabmeatRoute then C.Stop(ply) end
    elseif ply==LocalPlayer() then
        aim=aim and C.Aiming and not C.InventoryOpen
    end
    if SERVER then cmd:RemoveKey(IN_WALK) end
    cmd:RemoveKey(bit.bor(IN_ATTACK2, IN_USE, IN_JUMP, IN_DUCK, IN_SPEED,
        IN_FORWARD, IN_BACK, IN_MOVELEFT, IN_MOVERIGHT))
    if not aim then cmd:RemoveKey(bit.bor(IN_ATTACK,IN_RELOAD)) end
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
