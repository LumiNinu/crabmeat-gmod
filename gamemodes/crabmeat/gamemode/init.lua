AddCSLuaFile("shared.lua")
AddCSLuaFile("cl_init.lua")
AddCSLuaFile("modules/cl_controls.lua")
AddCSLuaFile("modules/cl_hud.lua")
AddCSLuaFile("modules/cl_body.lua")
AddCSLuaFile("modules/cl_spawn.lua")
AddCSLuaFile("modules/cl_models.lua")
AddCSLuaFile("modules/cl_flashlight.lua")
AddCSLuaFile("modules/cl_tpik.lua")
include("shared.lua")
include("modules/sv_inventory.lua")
include("modules/sv_movement.lua")
include("modules/sv_spawn.lua")
include("modules/sv_models.lua")
include("modules/sv_aim.lua")
include("modules/sv_carry.lua")
include("modules/sv_flashlight.lua")
include("modules/sv_actions.lua")

function GM:PlayerSpawn(ply, transition)
    self.BaseClass.PlayerSpawn(self, ply, transition)
    Crabmeat.ApplyPlayerModel(ply)
    ply:StripWeapons()
    ply:StripAmmo()
    ply:SetWalkSpeed(Crabmeat.Speed)
    ply:SetRunSpeed(Crabmeat.RunSpeed)
    ply:SetCrouchedWalkSpeed(Crabmeat.CrouchSpeed/Crabmeat.Speed)
    ply:SetStepSize(20)
    ply:SetJumpPower(Crabmeat.JumpPower)
    ply:AllowFlashlight(true)
    ply.CrabmeatMotion=nil
    ply.CrabmeatJumpUntil=0
    Crabmeat.Stop(ply)
    Crabmeat.ResetInventory(ply)
    ply:Give(Crabmeat.EmptyWeapon,true)
    ply:SelectWeapon(Crabmeat.EmptyWeapon)
    ply.CrabmeatInventoryOpen = false
    ply.CrabmeatAimInput=nil
end

function GM:PlayerCanPickupWeapon(ply, weapon)
    return ply.CrabmeatPickingUp == weapon
end
function GM:PlayerCanPickupItem() return false end
function GM:PlayerLoadout() return true end

hook.Add("PlayerDeath", "Crabmeat.StopOnDeath", function(ply)
    Crabmeat.ReleaseCarry(ply)
    Crabmeat.Stop(ply)
    ply.CrabmeatMotion=nil
    ply.CrabmeatJumpUntil=0
    ply.CrabmeatInventoryOpen = false
    ply.CrabmeatAimInput=nil
end)
