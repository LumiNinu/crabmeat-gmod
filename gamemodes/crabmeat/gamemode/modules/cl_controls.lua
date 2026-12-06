local C = Crabmeat
C.InventoryOpen = false
C.Inventory = {}
C.CursorActive = false
local viewAngle, lastLeft, lastRight
local anchorYaw, targetYaw, anchorPitch, lookYaw, lookPitch
C.TurnEdge = 0.075
local turnSpeed = CreateClientConVar("crabmeat_turn_speed", "180", true, false, "Click turn speed (degrees/sec)", 30, 360)
local turnAngle = CreateClientConVar("crabmeat_turn_angle", "90", true, false, "Degrees per arrow click", 30, 180)
local follow = CreateClientConVar("crabmeat_mouse_follow", "1", true, false, "Subtle mouse-driven camera movement", 0, 1)

function C.GetTurnDirection(x)
    if x <= ScrW() * C.TurnEdge then return -1 end
    if x >= ScrW() * (1 - C.TurnEdge) then return 1 end
    return 0
end

local function initView()
    local eye = LocalPlayer():EyeAngles()
    anchorYaw, targetYaw = eye.y, eye.y
    anchorPitch = math.Clamp(eye.p, -60, 60)
    lookYaw, lookPitch = 0, 0
    viewAngle = Angle(anchorPitch, anchorYaw, 0)
end

local function turn(direction)
    -- Only one step per press, never repeat merely because the mouse is at the edge.
    targetYaw = math.NormalizeAngle(targetYaw - direction * turnAngle:GetFloat())
end

local function updateView(x, y)
    local dt = math.min(FrameTime(), 0.05)
    if C.InventoryOpen then return end
    anchorYaw = math.ApproachAngle(anchorYaw, targetYaw, dt * turnSpeed:GetFloat())
    local nx = math.Clamp(x / math.max(ScrW(), 1) * 2 - 1, -1, 1)
    local ny = math.Clamp(y / math.max(ScrH(), 1) * 2 - 1, -1, 1)
    -- Absolute cursor offset around the facing direction, not accumulating rotation.
    local gain = follow:GetFloat()
    local blend = 1 - math.exp(-10 * dt)
    lookYaw = Lerp(blend, lookYaw, -nx * 12 * gain)
    lookPitch = Lerp(blend, lookPitch, ny * 9 * gain)
    viewAngle = Angle(math.Clamp(anchorPitch + lookPitch, -75, 75),
        math.NormalizeAngle(anchorYaw + lookYaw), 0)
end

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
    if not viewAngle then initView() end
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
            local direction = C.GetTurnDirection(x)
            if direction ~= 0 then
                turn(direction)
            else
                net.Start("CrabmeatClick")
                net.WriteNormal(gui.ScreenToVector(x, y))
                net.SendToServer()
            end
        end
    end
    lastLeft, lastRight = left, right

    local x, y = gui.MousePos()
    updateView(x, y)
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
