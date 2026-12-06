local C = Crabmeat
util.AddNetworkString("CrabmeatInventory")
util.AddNetworkString("CrabmeatSlot")
util.AddNetworkString("CrabmeatNotice")

function C.Notice(ply, message)
    net.Start("CrabmeatNotice")
    net.WriteString(message)
    net.Send(ply)
end

function C.SyncInventory(ply)
    net.Start("CrabmeatInventory")
    for i = 1, C.Slots do
        net.WriteString((ply.CrabmeatInventory or {})[i] or "")
    end
    net.Send(ply)
end

function C.ResetInventory(ply)
    ply.CrabmeatInventory = {}
    ply:SetNWString("CrabmeatEquipped","")
    C.SyncInventory(ply)
end

local function visibility(ply,class)
    for _,wep in ipairs(ply:GetWeapons()) do
        if IsValid(wep) then
            local show=class~="" and wep:GetClass()==class
            if wep:GetNoDraw()==show then wep:SetNoDraw(not show) end
        end
    end
    if ply.DrawViewModel then ply:DrawViewModel(class~="") end
    if ply.DrawWorldModel then ply:DrawWorldModel(class~="") end
end

function C.Equip(ply,class)
    class=class or ""
    if class~="" and not ply:HasWeapon(class) then return false end
    if class~="" and IsValid(ply:GetNWEntity("CrabmeatCarried")) then C.Notice(ply,"Put carried object down first"); return false end
    if class=="" and not ply:HasWeapon(C.EmptyWeapon) then ply:Give(C.EmptyWeapon,true) end
    if ply:GetNWString("CrabmeatEquipped","")~=class then ply.CrabmeatAimInput=nil end
    ply:SetNWString("CrabmeatEquipped",class)
    local desired=ply:GetWeapon(class=="" and C.EmptyWeapon or class)
    if class=="" then
        ply:SetActiveWeapon(IsValid(desired) and desired or NULL)
        ply:SetAnimation(PLAYER_IDLE)
    elseif IsValid(desired) then
        desired:SetNoDraw(false)
        local hold=C.WeaponHoldTypes and C.WeaponHoldTypes[class]
        if hold and desired.SetHoldType and desired.HoldType~=hold then desired:SetHoldType(hold) end
        desired.UseHands=true
        ply:SelectWeapon(class)
        if ply:GetActiveWeapon()~=desired then
            ply:SetActiveWeapon(desired)
            if desired.Deploy then desired:Deploy() end
        end
    end
    visibility(ply,class)
    return true
end

function C.Pickup(ply, ent)
    if not IsValid(ent) then return end
    local class = ent:GetClass()
    local item = C.GetItem(class)
    if not item and C.IsGroundWeapon(ent) then item = {name = ent:GetPrintName(), weapon = true} end
    if not item then return end
    local ammo=C.AmmoPickup[class]
    if ammo then
        local added=ply:GiveAmmo(ammo[2],ammo[1],true)
        if added and added>0 then
            ent:Remove()
            C.Notice(ply,item.name.." picked up")
        else C.Notice(ply,"Ammo full") end
        return
    end
    local inventory = ply.CrabmeatInventory or {}
    ply.CrabmeatInventory = inventory
    if item.weapon and (not C.IsGroundWeapon(ent) or ply:HasWeapon(class)) then
        C.Notice(ply,"Already carrying this weapon")
        return
    end
    for i = 1, C.Slots do
        if not inventory[i] then
            if item.weapon then
                ply.CrabmeatPickingUp = ent
                ply:PickupWeapon(ent)
                ply.CrabmeatPickingUp = nil
                if not IsValid(ent) or ent:GetOwner() ~= ply then
                    C.Notice(ply,"Cannot pick up weapon")
                    return
                end
                -- Pickup can auto-switch. Preserve the player's chosen hands state.
                C.Equip(ply,ply:GetNWString("CrabmeatEquipped",""))
            else
                ent:Remove()
            end
            inventory[i] = class
            C.SyncInventory(ply)
            C.Notice(ply, item.name .. " added to inventory")
            return
        end
    end
    C.Notice(ply, "Inventory full")
end

local function drop(ply, class, item)
    local pos = ply:WorldSpaceCenter()
    local forward = Angle(0,ply:EyeAngles().y,0):Forward()
    local tr = util.TraceHull({start=pos,endpos=pos+forward*48,
        mins=Vector(-5,-5,-5),maxs=Vector(5,5,5),filter=ply,mask=MASK_SOLID})
    if tr.StartSolid or tr.Hit or not util.IsInWorld(tr.HitPos) then
        C.Notice(ply,"No room to drop")
        return false
    end
    if item.weapon then
        local wep=ply:GetWeapon(class)
        if not IsValid(wep) then return true end
        local equipped=ply:GetNWString("CrabmeatEquipped","")==class
        if equipped then C.Equip(ply,"") end
        wep:SetNoDraw(false)
        ply:DropWeapon(wep,tr.HitPos,forward*70)
        local success=not IsValid(wep) or wep:GetOwner() ~= ply
        if not success then
            if equipped then C.Equip(ply,class) else visibility(ply,ply:GetNWString("CrabmeatEquipped","")) end
        end
        return success
    end
    local ent=ents.Create(class)
    if not IsValid(ent) then return false end
    ent:SetPos(tr.HitPos)
    ent:Spawn()
    return IsValid(ent)
end

net.Receive("CrabmeatSlot", function(_, ply)
    local slot = net.ReadUInt(3)
    local dropping = net.ReadBool()
    if not ply:Alive() or not ply.CrabmeatInventoryOpen then return end
    if (ply.CrabmeatNextSlot or 0) > CurTime() then return end
    ply.CrabmeatNextSlot = CurTime() + 0.2
    if slot < 1 or slot > C.Slots then return end
    local inventory = ply.CrabmeatInventory or {}
    local class=inventory[slot]
    local item = C.GetItem(class)
    if not item and class and ply:HasWeapon(class) then item={weapon=true,name=class} end
    if not item then return end
    if dropping then
        if not drop(ply,class,item) then return end
        inventory[slot]=nil
        C.SyncInventory(ply)
        C.Notice(ply,item.name.." dropped")
        return
    end
    if item.weapon then
        if ply:HasWeapon(class) then
            if ply:GetNWString("CrabmeatEquipped","")==class then
                C.Equip(ply,"")
                C.Notice(ply,item.name.." holstered")
            else
                C.Equip(ply,class)
                C.Notice(ply,item.name.." equipped")
            end
        else
            inventory[slot]=nil
            C.SyncInventory(ply)
        end
        return
    elseif item.health then
        if ply:Health() >= ply:GetMaxHealth() then C.Notice(ply,"Health already full"); return end
        ply:SetHealth(math.min(ply:GetMaxHealth(), ply:Health() + item.health))
    elseif item.armor then
        if ply:Armor() >= 100 then C.Notice(ply,"Armor already full"); return end
        ply:SetArmor(math.min(100, ply:Armor() + item.armor))
    end
    inventory[slot] = nil
    C.SyncInventory(ply)
    C.Notice(ply, item.name .. " used")
end)

hook.Add("Think","Crabmeat.KeepEquipped",function()
    for _,ply in ipairs(player.GetAll()) do
        if ply:Alive() and (ply.CrabmeatEquipCheck or 0)<=CurTime() then
            ply.CrabmeatEquipCheck=CurTime()+0.2
            local selected=ply:GetNWString("CrabmeatEquipped","")
            if selected~="" and not ply:HasWeapon(selected) then
                for i,class in pairs(ply.CrabmeatInventory or {}) do
                    if class==selected then ply.CrabmeatInventory[i]=nil end
                end
                selected=""
                C.SyncInventory(ply)
                C.Equip(ply,"")
            end
            local desired=selected=="" and C.EmptyWeapon or selected
            local active=ply:GetActiveWeapon()
            if not IsValid(active) or active:GetClass()~=desired then C.Equip(ply,selected)
            else visibility(ply,selected) end
        end
    end
end)
