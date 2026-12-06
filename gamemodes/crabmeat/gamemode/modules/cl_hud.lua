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

local ink = Color(5, 7, 9, 245)
local bright = Color(255, 255, 255, 255)
local inactive = Color(190, 195, 199, 235)
local unit = {}
for i = 0, 48 do
    local angle = i * math.pi * 2 / 48
    unit[i] = {x = math.cos(angle), y = math.sin(angle)}
end

local function scale()
    return math.Clamp(ScrH() / 1080, 0.8, 2)
end

local function band(x, y, radius, thickness, color)
    local outer, inner = radius + thickness / 2, math.max(0, radius - thickness / 2)
    draw.NoTexture()
    surface.SetDrawColor(color)
    for i = 0, 47 do
        local a, b = unit[i], unit[i + 1]
        surface.DrawPoly({
            {x = x + a.x * outer, y = y + a.y * outer},
            {x = x + b.x * outer, y = y + b.y * outer},
            {x = x + b.x * inner, y = y + b.y * inner},
            {x = x + a.x * inner, y = y + a.y * inner}
        })
    end
end

local function ring(x, y, radius, color)
    local s = scale()
    band(x, y, radius * s, 8 * s, ink)
    band(x, y, radius * s, 3 * s, color or bright)
end

local function foot(x, y)
    local s = scale()
    -- Two rounded soles and heels, each with a dark silhouette.
    local function shoe(px, py)
        draw.RoundedBox(4 * s, px - 2*s, py - 2*s, 12*s, 17*s, ink)
        draw.RoundedBox(3 * s, px, py, 8*s, 13*s, bright)
        draw.RoundedBox(2 * s, px - 1*s, py + 14*s, 10*s, 8*s, ink)
        draw.RoundedBox(2 * s, px + 1*s, py + 16*s, 6*s, 4*s, bright)
    end
    shoe(x - 10*s, y - 8*s)
    shoe(x + 3*s, y - 14*s)
end

local function arrow(direction, hovered)
    local s = scale()
    local x = direction < 0 and 24*s or ScrW() - 24*s
    local y = ScrH() / 2
    local tip = x + direction * 7*s
    local back = x - direction * 6*s
    local function chevron(thickness, color)
        draw.NoTexture()
        surface.SetDrawColor(color)
        local function segment(ax, ay, bx, by)
            local dx, dy = bx - ax, by - ay
            local len = math.sqrt(dx*dx + dy*dy)
            local nx, ny = -dy / len * thickness / 2, dx / len * thickness / 2
            surface.DrawPoly({
                {x = ax - nx, y = ay - ny}, {x = bx - nx, y = by - ny},
                {x = bx + nx, y = by + ny}, {x = ax + nx, y = ay + ny}
            })
        end
        segment(back, y - 13*s, tip, y)
        segment(tip, y, back, y + 13*s)
    end
    chevron(10*s, ink)
    chevron(hovered and 5*s or 3*s, hovered and bright or inactive)
end

local function outlinedText(str, x, y)
    draw.SimpleTextOutlined(str, "DermaDefaultBold", x, y, bright,
        TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, 1, ink)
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
        local mx = gui.MousePos()
        local direction = C.GetTurnDirection(mx)
        arrow(-1, direction == -1)
        arrow(1, direction == 1)
        if direction == 0 then
            local tr, x, y = C.GetCursorTrace()
            if tr then
                if C.IsInteractive(tr.Entity) then
                    ring(x, y, 17, bright)
                    local item = C.Items[tr.Entity:GetClass()]
                    outlinedText(item and item.name or "Interact", x + 25*scale(), y + 8)
                elseif tr.Hit and not tr.HitSky and tr.HitNormal.z >= 0.65 then
                    foot(x + 10*scale(), y + 8*scale())
                else
                    ring(x, y, 15, inactive)
                end
            end
        end
        if ply:GetNW2Bool("CrabmeatMoving", false) then
            local point = (ply:GetNW2Vector("CrabmeatGoal") + Vector(0, 0, 3)):ToScreen()
            if point.visible then
                local pulse = 17 + math.sin(RealTime() * 5) * 2
                ring(point.x, point.y, pulse, bright)
            end
        end
        text("RMB: inventory", w / 2, h - 28, muted, TEXT_ALIGN_CENTER)
    end
    if (C.NoticeUntil or 0) > RealTime() then
        text(C.NoticeText or "", w - 25, 28, white, TEXT_ALIGN_RIGHT)
    end
end)
