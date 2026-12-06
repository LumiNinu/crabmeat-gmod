local C=Crabmeat
util.AddNetworkString("CrabmeatAimInput")

net.Receive("CrabmeatAimInput",function(_,ply)
    local aim,fire,reload=net.ReadBool(),net.ReadBool(),net.ReadBool()
    if not aim then ply.CrabmeatAimInput=nil; return end
    if not ply:Alive() or ply.CrabmeatInventoryOpen then ply.CrabmeatAimInput=nil; return end
    local wep=ply:GetActiveWeapon()
    local selected=ply:GetNWString("CrabmeatEquipped","")
    if selected=="" or not IsValid(wep) or wep:GetClass()~=selected
        or not ply:HasWeapon(selected) then ply.CrabmeatAimInput=nil; return end
    local previous=ply.CrabmeatAimInput
    if not previous or not previous.aim then C.Stop(ply) end
    -- A lost release or disconnect cannot leave the weapon firing indefinitely.
    ply.CrabmeatAimInput={aim=true,fire=fire,reload=reload,untilTime=CurTime()+0.55}
end)
