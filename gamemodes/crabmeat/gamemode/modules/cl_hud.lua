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
    local size = math.Clamp(math.floor(ScrH() * 0.075), 46, 100)
    local gap = math.max(4, math.floor(size * 0.09))
    return ScrW() - size * 1.65 - C.Slots * (size + gap), ScrH() - size - 36, size, gap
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

local function line(x1, y1, x2, y2, color)
    surface.SetDrawColor(color)
    surface.DrawLine(x1, y1, x2, y2)
end

local function corners(w, h)
    local s = scale()
    local inset, length = 18*s, 32*s
    for _, dx in ipairs({1,-1}) do
        for _, dy in ipairs({1,-1}) do
            local x = dx == 1 and inset or w-inset
            local y = dy == 1 and inset or h-inset
            for i = -1, 1 do
                line(x, y+i, x+dx*length, y+i, ink)
                line(x+i, y, x+i, y+dy*length, ink)
            end
            line(x, y, x+dx*length, y, bright)
            line(x, y, x, y+dy*length, bright)
            draw.RoundedBox(1, x+dx*9*s-1, y+dy*9*s-1, 3*s, 3*s, bright)
        end
    end
end

local function diamond(x, y, r, color)
    draw.NoTexture()
    surface.SetDrawColor(12, 14, 18, 210)
    surface.DrawPoly({{x=x,y=y-r},{x=x+r,y=y},{x=x,y=y+r},{x=x-r,y=y}})
    local function border(d, c)
        line(x,y-d,x+d,y,c)
        line(x+d,y,x,y+d,c)
        line(x,y+d,x-d,y,c)
        line(x-d,y,x,y-d,c)
    end
    border(r+2, ink)
    border(r, color)
    border(r-5*scale(), muted)
end

local function itemGlyph(class, x, y, size)
    local item=C.GetItem(class)
    if not item then return end
    local s = size / 64
    surface.SetDrawColor(bright)
    if item.weapon then
        surface.DrawRect(x-19*s,y-9*s,38*s,8*s)
        surface.DrawRect(x-11*s,y-1*s,9*s,15*s)
        surface.DrawOutlinedRect(x-1*s,y-1*s,12*s,7*s,1)
    elseif class == "item_healthkit" then
        surface.DrawOutlinedRect(x-18*s,y-14*s,36*s,28*s,2)
        surface.DrawRect(x-3*s,y-10*s,6*s,20*s)
        surface.DrawRect(x-10*s,y-3*s,20*s,6*s)
    elseif class == "item_healthvial" then
        surface.DrawOutlinedRect(x-8*s,y-15*s,16*s,30*s,2)
        surface.DrawRect(x-5*s,y+1*s,10*s,11*s)
        surface.DrawRect(x-6*s,y-20*s,12*s,4*s)
    else
        surface.DrawOutlinedRect(x-12*s,y-15*s,24*s,30*s,2)
        surface.DrawRect(x-6*s,y-19*s,12*s,4*s)
        surface.DrawRect(x-8*s,y+3*s,16*s,8*s)
    end
end

local function vitals(ply, w, h)
    local s = scale()
    local x, y = 52*s, h*0.49
    local ew, eh = 152*s, 58*s
    draw.RoundedBox(0,x-2,y-2,ew+4,eh+4,ink)
    draw.RoundedBox(0,x,y,ew,eh,Color(226,228,224))
    local ratio = math.Clamp(ply:Health()/math.max(ply:GetMaxHealth(),1),0,1)
    local wave = {0,0,0,-0.05,0,0,-0.6,0.35,-0.12,0,0.07,0,0,0,0,0}
    local shift = math.floor(RealTime()*(4+5*(1-ratio))) % #wave
    local px, py
    for i=0,48 do
        local v = wave[(math.floor(i*#wave/48)+shift)%#wave+1]
        local xx, yy = x+5*s+i*(ew-10*s)/48, y+eh*0.52+v*eh*0.55
        if px then line(px,py,xx,yy,Color(35,42,39)) end
        px,py=xx,yy
    end
    text("VITALS  "..math.max(0,ply:Health()).."%",x+5*s,y+3*s,Color(35,42,39))
    local by = h-105*s
    draw.RoundedBox(0,x,by,39*s,45*s,Color(15,18,22,220))
    surface.SetDrawColor(bright)
    surface.DrawOutlinedRect(x,by,39*s,45*s)
    for i=1,5 do line(x+8*s,by+(5+i*6)*s,x+31*s,by+(5+i*6)*s,bright) end
    local bx=x+54*s
    draw.RoundedBox(0,bx,by,39*s,45*s,Color(15,18,22,220))
    surface.SetDrawColor(bright)
    surface.DrawOutlinedRect(bx,by,39*s,45*s)
    ring(bx+19.5*s,by+9*s,4,bright)
    line(bx+19.5*s,by+14*s,bx+19.5*s,by+29*s,bright)
    line(bx+8*s,by+23*s,bx+31*s,by+23*s,bright)
    line(bx+19.5*s,by+29*s,bx+10*s,by+40*s,bright)
    line(bx+19.5*s,by+29*s,bx+29*s,by+40*s,bright)
end

function C.DropSlotAt(x,y)
    local sx,sy,size,gap=layout()
    local s=scale()
    for i=1,C.Slots do
        local px=sx+(i-1)*(size+gap)
        if C.Inventory[i] and C.Inventory[i]~="" and x>=px and x<=px+size and y>=sy-24*s and y<=sy-4*s then return i end
    end
end

local function flashlightRect()
    local sx,sy,size=layout()
    return sx,sy-size*1.1,size*0.85,size*0.85
end
function C.FlashlightAt(x,y)
    local a,b,w,h=flashlightRect()
    return x>=a and x<=a+w and y>=b and y<=b+h
end
local function flashlightSlot(ply)
    local x,y,w,h=flashlightRect()
    local mx,my=gui.MousePos()
    local on=ply:GetNWBool("CrabmeatLightRaised",false)
    draw.RoundedBox(2,x,y,w,h,Color(10,12,16,225))
    surface.SetDrawColor((on or C.FlashlightAt(mx,my)) and bright or muted)
    surface.DrawOutlinedRect(x,y,w,h,2)
    surface.DrawRect(x+w*0.37,y+h*0.38,w*0.26,h*0.39)
    surface.DrawRect(x+w*0.25,y+h*0.24,w*0.5,h*0.17)
    text("LIGHT",x+w/2,y+2,bright,TEXT_ALIGN_CENTER)
    text(on and "ON" or "OFF",x+w/2,y+h-14,bright,TEXT_ALIGN_CENTER)
    local battery=ply:GetNWFloat("CrabmeatLightBattery",-1)
    if battery>=0 then
        surface.SetDrawColor(ink)
        surface.DrawRect(x+5,y+h-4,w-10,3)
        surface.SetDrawColor(bright)
        surface.DrawRect(x+5,y+h-4,(w-10)*math.Clamp(battery,0,1),3)
    end
end
local function inventoryHUD(ply,w,h)
    local sx, sy, size, gap = layout()
    local mx,my = gui.MousePos()
    local selected = C.SlotAt(mx,my)
    local s=scale()
    corners(w,h)
    vitals(ply,w,h)
    local total=C.Slots*(size+gap)-gap
    surface.SetDrawColor(10,12,16,210)
    surface.DrawRect(sx-8*s,sy-7*s,total+16*s,size+14*s)
    surface.SetDrawColor(muted)
    surface.DrawOutlinedRect(sx-8*s,sy-7*s,total+16*s,size+14*s)
    local count=0
    for i=1,C.Slots do
        local x=sx+(i-1)*(size+gap)
        local class=C.Inventory[i]
        local item=C.GetItem(class)
        if item then count=count+1 end
        surface.SetDrawColor(12,15,20,190)
        surface.DrawRect(x,sy,size,size)
        local equipped=item and item.weapon and ply:GetNWString("CrabmeatEquipped","")==class
        surface.SetDrawColor((selected==i or equipped) and bright or muted)
        surface.DrawOutlinedRect(x,sy,size,size,selected==i and 2 or 1)
        surface.DrawOutlinedRect(x+4*s,sy+4*s,size-8*s,size-8*s)
        itemGlyph(class,x+size/2,sy+size/2,size)
        if equipped then text("IN HAND",x+size/2,sy+size-12*scale(),bright,TEXT_ALIGN_CENTER) end
        if item then
            draw.RoundedBox(2,x,sy-24*s,size,20*s,Color(15,18,22,220))
            draw.SimpleTextOutlined("DROP","DermaDefaultBold",x+size/2,sy-14*s,
                C.DropSlotAt(mx,my)==i and bright or muted,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER,1,ink)
            if selected==i then
                draw.SimpleTextOutlined(item.name,"DermaDefaultBold",x+size/2,sy-35*s,
                    bright,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER,1,ink)
            end
        end
    end
    local r=size*0.44
    local dx=sx-r-16*s
    diamond(dx,sy+size/2,r,bright)
    if selected then itemGlyph(C.Inventory[selected],dx,sy+size/2,size*0.85) end
    local rx=sx+total+r+16*s
    diamond(rx,sy+size/2,r,muted)
    text(count.."/"..C.Slots,rx,sy+size/2,bright,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
    draw.SimpleTextOutlined("RMB - Close Inventory","DermaDefault",sx,sy+size+11*s,
        bright,TEXT_ALIGN_LEFT,TEXT_ALIGN_TOP,1,ink)
end

hook.Add("HUDPaint", "Crabmeat.HUD", function()
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() or not C.CursorActive then return end
    local w, h = ScrW(), ScrH()
    if C.InventoryOpen then
        inventoryHUD(ply,w,h)
        flashlightSlot(ply)
    elseif C.Aiming then
        local mx,my=gui.MousePos()
        local direction=C.GetTurnDirection(mx)
        arrow(-1,direction==-1)
        arrow(1,direction==1)
        if direction==0 then
            ring(mx,my,12,bright)
            surface.SetDrawColor(bright)
            surface.DrawRect(mx-1,my-1,3,3)
        end
        local wep=ply:GetActiveWeapon()
        if IsValid(wep) then
            local ammo=wep:GetPrimaryAmmoType()
            if ammo and ammo>=0 then
                draw.SimpleTextOutlined(tostring(wep:Clip1()).." / "..tostring(ply:GetAmmoCount(ammo)), "DermaDefaultBold", w-34,h-35,bright,TEXT_ALIGN_RIGHT,TEXT_ALIGN_CENTER,1,ink)
            end
        end
    else
        local mx = gui.MousePos()
        local direction = C.GetTurnDirection(mx)
        arrow(-1, direction == -1)
        arrow(1, direction == 1)
        if direction == 0 then
            local tr, x, y = C.GetCursorTrace()
            if tr then
                if C.IsInteractive(tr.Entity,ply) then
                    ring(x, y, 17, bright)
                    local item = C.GetItem(tr.Entity:GetClass())
                    outlinedText(item and item.name or "Interact", x + 25*scale(), y + 8)
                elseif tr.Hit and not tr.HitSky and tr.HitNormal.z >= C.GroundNormal then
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
        if C.IsRunning(ply) then draw.SimpleTextOutlined("RUN", "DermaDefaultBold", w/2,h-48,bright,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER,1,ink) end
        draw.SimpleTextOutlined(IsValid(ply:GetNWEntity("CrabmeatCarried")) and "G - Put down" or "RMB - Inventory   |   Double click - Run   |   Ctrl / Space", "DermaDefault", w / 2, h - 28,
            bright, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 1, ink)
    end
    if (C.NoticeUntil or 0) > RealTime() then
        text(C.NoticeText or "", w - 25, 28, white, TEXT_ALIGN_RIGHT)
    end
end)
