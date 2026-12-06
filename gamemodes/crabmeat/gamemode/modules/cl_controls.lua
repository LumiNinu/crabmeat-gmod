local C = Crabmeat
C.InventoryOpen = false
C.Inventory = {}
C.CursorActive = false
local viewAngle, lastLeft, lastRight
local edge = 0.075
local turnSpeed = CreateClientConVar("crabmeat_turn_speed", "100", true, false, "Edge turning speed", 30, 240)

local function active()
    local ply = LocalPlayer()
    return IsValid(ply) and ply:Alive() and not gui.IsGameUIVisible() and not gui.IsConsoleVisible()
end

function C.SetInventory(open)
    if C.InventoryOpen == open then return end
    C.InventoryOpen = open
    net.Start("CrabmeatMenu")
    net.WriteBool(open)
    net.SendToServer()
end

net.Receive("CrabmeatInventory", function()
    for i = 1, C.Slots do C.Inventory[i] = net.ReadString() end
end)
net.Receive("CrabmeatNotice", function()
    C.NoticeText = net.ReadString()
    C.NoticeUntil = RealTime() + 2.5
end)

function C.GetCursorTrace()
    if not active() then return end
    local x, y = gui.MousePos()
    return C.CursorTrace(LocalPlayer(), gui.ScreenToVector(x, y)), x, y
end

hook.Add("Think", "Crabmeat.MouseInput", function()
    local enabled = active()
    local left, right = input.IsMouseDown(MOUSE_LEFT), input.IsMouseDown(MOUSE_RIGHT)
    if enabled ~= C.CursorActive then
        C.CursorActive = enabled
        gui.EnableScreenClicker(enabled)
        if not enabled then
            C.SetInventory(false)
            viewAngle = nil
        else
            input.SetCursorPos(ScrW() / 2, ScrH() / 2)
        end
        lastLeft, lastRight = left, right
    end
    if not enabled then return end
    if right and not lastRight then
        C.SetInventory(not C.InventoryOpen)
    elseif left and not lastLeft then
        local x, y = gui.MousePos()
        if C.InventoryOpen then
            local slot = C.SlotAt and C.SlotAt(x, y)
            if slot then
                net.Start("CrabmeatSlot")
                net.WriteUInt(slot, 3)
                net.SendToServer()
            end
        else
            net.Start("CrabmeatClick")
            net.WriteNormal(gui.ScreenToVector(x, y))
            net.SendToServer()
        end
    end
    lastLeft, lastRight = left, right

    if not viewAngle then viewAngle = LocalPlayer():EyeAngles() end
    if not C.InventoryOpen then
        local x, y = gui.MousePos()
        local function axis(p)
            if p < edge then return -(edge - p) / edge end
            if p > 1 - edge then return (p - 1 + edge) / edge end
            return 0
        end
        local dt = math.min(FrameTime(), 0.05)
        viewAngle.y = math.NormalizeAngle(viewAngle.y - axis(x / ScrW()) * turnSpeed:GetFloat() * dt)
        viewAngle.p = math.Clamp(viewAngle.p + axis(y / ScrH()) * turnSpeed:GetFloat() * 0.7 * dt, -75, 75)
        viewAngle.r = 0
    end
end)

hook.Add("CreateMove", "Crabmeat.CameraCommand", function(cmd)
    if not C.CursorActive or not viewAngle then return end
    cmd:SetViewAngles(viewAngle)
    cmd:ClearMovement()
end)

hook.Add("CalcView", "Crabmeat.FirstPerson", function(ply, pos, angles, fov)
    if not ply:Alive() or not viewAngle then return end
    return {origin = pos, angles = viewAngle, fov = fov, drawviewer = false}
end)

hook.Add("PlayerBindPress", "Crabmeat.BlockBinds", function(ply, bind)
    if not ply:Alive() then return end
    bind = string.lower(bind)
    if string.find(bind, "+attack", 1, true) or string.find(bind, "+use", 1, true)
        or string.find(bind, "invnext", 1, true) or string.find(bind, "invprev", 1, true)
        or string.find(bind, "slot", 1, true) then return true end
end)

hook.Add("ShutDown", "Crabmeat.ReleaseCursor", function() gui.EnableScreenClicker(false) end)
