local C = Crabmeat
local white = Color(230, 235, 230)
local muted = Color(130, 140, 135)
local dark = Color(12, 16, 17, 225)
local function text(str, x, y, color, ax, ay)
    draw.SimpleText(str, "DermaDefaultBold", x, y, color or white, ax or TEXT_ALIGN_LEFT, ay or TEXT_ALIGN_TOP)
end

hook.Add("HUDShouldDraw", "Crabmeat.HideDefault", function(name)
    if name == "CHudHealth" or name == "CHudBattery" or name == "CHudAmmo" or
        name == "CHudSecondaryAmmo" or name == "CHudCrosshair" then return false end
end)

local function layout()
    local size = math.Clamp(math.floor(ScrH() * 0.067), 48, 86)
    local gap = 6
    return ScrW() - 34 - C.Slots * (size + gap), ScrH() - size - 54, size, gap
end

function C.SlotAt(x, y)
    local sx, sy, size, gap = layout()
    for i = 1, C.Slots do
        local px = sx + (i - 1) * (size + gap)
        if x >= px and x <= px + size and y >= sy and y <= sy + size then return i end
    end
end

local function ring(x, y, radius, color)
    surface.SetDrawColor(color)
    for i = 0, 31 do
        local a, b = i * math.pi / 16, (i + 1) * math.pi / 16
        surface.DrawLine(x + math.cos(a) * radius, y + math.sin(a) * radius,
            x + math.cos(b) * radius, y + math.sin(b) * radius)
    end
end

local function foot(x, y)
    surface.SetDrawColor(white)
    surface.DrawRect(x - 9, y - 9, 6, 12)
    surface.DrawRect(x - 8, y + 5, 5, 4)
    surface.DrawRect(x + 3, y - 14, 6, 12)
    surface.DrawRect(x + 4, y, 5, 4)
end

hook.Add("HUDPaint", "Crabmeat.HUD", function()
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() or not C.CursorActive then return end
    local w, h = ScrW(), ScrH()
    if C.InventoryOpen then
        local sx, sy, size, gap = layout()
        local mx, my = gui.MousePos()
        local selected = C.SlotAt(mx, my)
        draw.RoundedBox(3, sx - 12, sy - 30, C.Slots * (size + gap) + 18, size + 72, dark)
        text("INVENTORY", sx, sy - 22)
        for i = 1, C.Slots do
            local x = sx + (i - 1) * (size + gap)
            surface.SetDrawColor(20, 25, 28, 230)
            surface.DrawRect(x, sy, size, size)
            surface.SetDrawColor(selected == i and white or muted)
            surface.DrawOutlinedRect(x, sy, size, size)
            local item = C.Items[C.Inventory[i]]
            text(item and item.name or "-", x + size / 2, sy + size / 2, item and white or muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            text(tostring(i), x + 5, sy + 4, muted)
        end
        text("LMB: use item   /   RMB: close", sx, sy + size + 12, muted)
        draw.RoundedBox(3, 24, h - 128, 180, 90, dark)
        text("VITALS", 36, h - 117)
        text("HEALTH  " .. ply:Health(), 36, h - 93)
        text("ARMOR   " .. ply:Armor(), 36, h - 72, muted)
    else
        local tr, x, y = C.GetCursorTrace()
        if tr then
            if C.IsInteractive(tr.Entity) then
                ring(x, y, 13, white)
                local item = C.Items[tr.Entity:GetClass()]
                text(item and item.name or "Interact", x + 19, y + 8)
            elseif tr.Hit and not tr.HitSky and tr.HitNormal.z >= 0.65 then
                foot(x + 10, y + 8)
            else
                ring(x, y, 10, muted)
            end
            if x < w * 0.075 then text("<", 22, h / 2, white)
            elseif x > w * 0.925 then text(">", w - 22, h / 2, white, TEXT_ALIGN_RIGHT) end
        end
        if ply:GetNW2Bool("CrabmeatMoving", false) then
            local point = (ply:GetNW2Vector("CrabmeatGoal") + Vector(0, 0, 3)):ToScreen()
            if point.visible then ring(point.x, point.y, 13, white) end
        end
        text("RMB: inventory", w / 2, h - 28, muted, TEXT_ALIGN_CENTER)
    end
    if (C.NoticeUntil or 0) > RealTime() then
        text(C.NoticeText or "", w - 25, 28, white, TEXT_ALIGN_RIGHT)
    end
end)
