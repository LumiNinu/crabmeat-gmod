local C = Crabmeat
C.InventoryOpen = false
C.Inventory = {}
C.CursorActive = false
local viewAngle, lastLeft, lastRight
local savedX, savedY = 0.5, 0.5
local lastMoveID
local anchorYaw, targetYaw, anchorPitch, lookYaw, lookPitch
C.TurnEdge = 0.075
local turnSpeed = CreateClientConVar("crabmeat_turn_speed", "260", true, false, "Click turn speed (degrees/sec)", 30, 360)
local cameraRevision = CreateClientConVar("crabmeat_camera_revision", "0", true, false)
hook.Add("InitPostEntity", "Crabmeat.CameraDefaults", function()
    if cameraRevision:GetInt() < 2 then
        if turnSpeed:GetInt() == 180 or turnSpeed:GetInt() == 100 then
            RunConsoleCommand("crabmeat_turn_speed", "260")
        end
        RunConsoleCommand("crabmeat_camera_revision", "2")
    end
end)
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
    anchorPitch = math.Clamp(eye.p, -15, 20)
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
    local ply=LocalPlayer()
    local moveID=ply:GetNW2Int("CrabmeatMoveID",0)
    if ply:GetNW2Bool("CrabmeatMoving",false) and moveID~=lastMoveID then
        local d=ply:GetNW2Vector("CrabmeatGoal")-ply:GetPos()
        d.z=0
        if d:LengthSqr()>64 then targetYaw=d:Angle().y end
        lastMoveID=moveID
    end
    anchorYaw = math.ApproachAngle(anchorYaw, targetYaw, dt * turnSpeed:GetFloat())
    local nx = math.Clamp(x / math.max(ScrW(), 1) * 2 - 1, -1, 1)
    local ny = math.Clamp(y / math.max(ScrH(), 1) * 2 - 1, -1, 1)
    -- Absolute cursor offset around the facing direction, not accumulating rotation.
    local gain = follow:GetFloat()
    local blend = 1 - math.exp(-10 * dt)
    lookYaw = Lerp(blend, lookYaw, -nx * 12 * gain)
    -- Bottom of the screen looks straight down; top looks up. No accumulation.
    local pitchRange = ny >= 0 and (89 - anchorPitch) or (anchorPitch + 65)
    local pitchOffset = (ny < 0 and -1 or 1) * math.abs(ny)^1.55 * pitchRange
    lookPitch = Lerp(blend, lookPitch, pitchOffset * gain)
    viewAngle = Angle(math.Clamp(anchorPitch + lookPitch, -65, 89),
        math.NormalizeAngle(anchorYaw + lookYaw), 0)
end

local function active()
    local ply = LocalPlayer()
    return IsValid(ply) and ply:Alive() and not gui.IsGameUIVisible() and not gui.IsConsoleVisible() and not IsValid(C.SpawnPanel)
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
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() then
        if C.CursorActive then gui.EnableScreenClicker(false) end
        C.CursorActive = false
        C.InventoryOpen = false
        viewAngle = nil
        lastMoveID = nil
        savedX, savedY = 0.5, 0.5
        lastLeft, lastRight = left, right
        return
    end
    if enabled ~= C.CursorActive then
        C.CursorActive = enabled
        gui.EnableScreenClicker(enabled)
        if not enabled then
            C.SetInventory(false)
        else
            input.SetCursorPos(math.floor(savedX * (ScrW()-1)), math.floor(savedY * (ScrH()-1)))
        end
        lastLeft, lastRight = left, right
        -- Do not process a click or read cursor coordinates during this transition.
        return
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
                net.WriteBool(input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT))
                net.SendToServer()
            elseif C.DropSlotAt then
                local dropSlot=C.DropSlotAt(x,y)
                if dropSlot then
                    net.Start("CrabmeatSlot")
                    net.WriteUInt(dropSlot,3)
                    net.WriteBool(true)
                    net.SendToServer()
                end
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
    savedX = math.Clamp(x / math.max(ScrW()-1, 1), 0, 1)
    savedY = math.Clamp(y / math.max(ScrH()-1, 1), 0, 1)
    updateView(x, y)
end)

function C.GetFacingYaw()
    return anchorYaw
end

hook.Add("CreateMove", "Crabmeat.CameraCommand", function(cmd)
    if not viewAngle or not IsValid(LocalPlayer()) or not LocalPlayer():Alive() then return end
    cmd:SetViewAngles(viewAngle)
    cmd:ClearMovement()
end)

hook.Add("CalcView", "Crabmeat.FirstPerson", function(ply, pos, angles, fov)
    if not ply:Alive() or not viewAngle then return end
    local show = GetConVar("crabmeat_body")
    return {origin = pos, angles = viewAngle, fov = fov, znear = 2, drawviewer = show and show:GetBool() or false}
end)

hook.Add("PlayerBindPress", "Crabmeat.BlockBinds", function(ply, bind)
    if not ply:Alive() then return end
    bind = string.lower(bind)
    if string.find(bind, "+menu", 1, true) then return true end
    if string.find(bind, "+attack", 1, true) or string.find(bind, "+use", 1, true)
        or string.find(bind, "invnext", 1, true) or string.find(bind, "invprev", 1, true)
        or string.find(bind, "slot", 1, true) then return true end
end)

-- Additional guards if sandbox-style menus are loaded by another addon.
hook.Add("SpawnMenuOpen", "Crabmeat.NoSpawnMenu", function() return false end)
hook.Add("ContextMenuOpen", "Crabmeat.NoContextMenu", function() return false end)
hook.Add("ShutDown", "Crabmeat.ReleaseCursor", function() gui.EnableScreenClicker(false) end)
