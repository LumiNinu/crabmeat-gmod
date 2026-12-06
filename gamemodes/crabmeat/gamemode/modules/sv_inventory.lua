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
    C.SyncInventory(ply)
end

function C.Pickup(ply, ent)
    local item = C.Items[ent:GetClass()]
    if not item then return end
    local inventory = ply.CrabmeatInventory or {}
    ply.CrabmeatInventory = inventory
    for i = 1, C.Slots do
        if not inventory[i] then
            inventory[i] = ent:GetClass()
            ent:Remove()
            C.SyncInventory(ply)
            C.Notice(ply, item.name .. " added to inventory")
            return
        end
    end
    C.Notice(ply, "Inventory full")
end

net.Receive("CrabmeatSlot", function(_, ply)
    local slot = net.ReadUInt(3)
    if not ply:Alive() or not ply.CrabmeatInventoryOpen then return end
    if (ply.CrabmeatNextSlot or 0) > CurTime() then return end
    ply.CrabmeatNextSlot = CurTime() + 0.2
    if slot < 1 or slot > C.Slots then return end
    local inventory = ply.CrabmeatInventory or {}
    local item = C.Items[inventory[slot]]
    if not item then return end
    if item.health then
        if ply:Health() >= ply:GetMaxHealth() then
            C.Notice(ply, "Health already full")
            return
        end
        ply:SetHealth(math.min(ply:GetMaxHealth(), ply:Health() + item.health))
    elseif item.armor then
        if ply:Armor() >= 100 then
            C.Notice(ply, "Armor already full")
            return
        end
        ply:SetArmor(math.min(100, ply:Armor() + item.armor))
    end
    inventory[slot] = nil
    C.SyncInventory(ply)
    C.Notice(ply, item.name .. " used")
end)
