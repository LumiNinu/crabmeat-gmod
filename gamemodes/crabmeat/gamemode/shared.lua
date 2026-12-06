GM.Name = "Crabmeat - GMod"
GM.Author = "LumiNinu"
GM.Email = ""
GM.Website = ""
DeriveGamemode("base")

Crabmeat = Crabmeat or {}
local C = Crabmeat
C.Version = "0.1.3"
C.Speed = 115
C.Reach = 85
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
    if not class or class == "" then return end
    if C.Items[class] then return C.Items[class] end
    local swep = weapons.GetStored(class)
    if C.WeaponClasses[class] or swep then
        return {name = C.WeaponClasses[class] or swep.PrintName or class, weapon = true}
    end
end

function C.IsGroundWeapon(ent)
    return IsValid(ent) and ent:IsWeapon() and not IsValid(ent:GetOwner())
end

function C.IsInteractive(ent)
    if not IsValid(ent) or ent:IsWorld() then return false end
    local class = ent:GetClass()
    return C.Items[class] ~= nil or C.Usable[class] == true or C.IsGroundWeapon(ent)
end

function C.CursorTrace(ply, direction)
    return util.TraceLine({
        start = ply:EyePos(),
        endpos = ply:EyePos() + direction * C.ClickRange,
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
    cmd:RemoveKey(bit.bor(IN_ATTACK, IN_ATTACK2, IN_USE, IN_JUMP, IN_DUCK, IN_SPEED,
        IN_FORWARD, IN_BACK, IN_MOVELEFT, IN_MOVERIGHT, IN_RELOAD))
end)
