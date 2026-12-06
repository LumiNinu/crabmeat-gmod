AddCSLuaFile("shared.lua")
AddCSLuaFile("cl_init.lua")
AddCSLuaFile("modules/cl_controls.lua")
AddCSLuaFile("modules/cl_hud.lua")
AddCSLuaFile("modules/cl_body.lua")
AddCSLuaFile("modules/cl_spawn.lua")
include("shared.lua")
include("modules/sv_inventory.lua")
include("modules/sv_movement.lua")
include("modules/sv_spawn.lua")

function GM:PlayerSpawn(ply, transition)
    self.BaseClass.PlayerSpawn(self, ply, transition)
    ply:SetModel("models/player/Group03/male_07.mdl")
    ply:StripWeapons()
    ply:StripAmmo()
    ply:SetWalkSpeed(Crabmeat.Speed)
    ply:SetRunSpeed(Crabmeat.Speed)
    ply:SetJumpPower(0)
    Crabmeat.Stop(ply)
    Crabmeat.ResetInventory(ply)
    ply:Give(Crabmeat.EmptyWeapon,true)
    ply:SelectWeapon(Crabmeat.EmptyWeapon)
    ply.CrabmeatInventoryOpen = false
end

function GM:PlayerCanPickupWeapon(ply, weapon)
    return ply.CrabmeatPickingUp == weapon
end
function GM:PlayerCanPickupItem() return false end
function GM:PlayerLoadout() return true end

hook.Add("PlayerDeath", "Crabmeat.StopOnDeath", function(ply)
    Crabmeat.Stop(ply)
    ply.CrabmeatInventoryOpen = false
end)
