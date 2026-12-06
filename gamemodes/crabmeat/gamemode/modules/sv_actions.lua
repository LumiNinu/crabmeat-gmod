local C=Crabmeat
util.AddNetworkString("CrabmeatMotion")
util.AddNetworkString("CrabmeatAction")
net.Receive("CrabmeatMotion",function(_,ply)
    local crouch=net.ReadBool()
    if not ply:Alive() or ply.CrabmeatInventoryOpen then ply.CrabmeatMotion=nil; return end
    if crouch and (ply.CrabmeatNextMotion or 0)>CurTime() then return end
    ply.CrabmeatNextMotion=CurTime()+0.08
    ply.CrabmeatMotion={crouch=crouch,expires=CurTime()+0.7}
end)
net.Receive("CrabmeatAction",function(_,ply)
    local kind=net.ReadUInt(2)
    if not ply:Alive() then return end
    if kind==0 and not ply.CrabmeatInventoryOpen and ply:OnGround() and not ply:Crouching() then
        if (ply.CrabmeatNextJump or 0)>CurTime() then return end
        ply.CrabmeatNextJump=CurTime()+0.35
        ply.CrabmeatJumpUntil=CurTime()+0.12
    elseif kind==1 then
        C.ReleaseCarry(ply)
    elseif kind==2 and ply.CrabmeatInventoryOpen then
        if (ply.CrabmeatNextLight or 0)>CurTime() then return end
        ply.CrabmeatNextLight=CurTime()+0.65
        -- Better Flashlight intercepts this hook and toggles the light after animation.
        local target=not ply:FlashlightIsOn()
        if target and ply:GetNWBool("CrabmeatCarryTwo",false) then C.Notice(ply,"Both hands are occupied"); return end
        local allowed=hook.Run("PlayerSwitchFlashlight",ply,target)
        if allowed~=false and ply:CanUseFlashlight() then ply:Flashlight(target) end
    end
end)
