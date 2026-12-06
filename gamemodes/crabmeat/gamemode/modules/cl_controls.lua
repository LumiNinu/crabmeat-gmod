local C = Crabmeat
C.InventoryOpen = false
C.Inventory = {}
C.CursorActive = false
local viewAngle, lastLeft, lastRight
local rightStart, aimRestoreX, aimRestoreY, aimBlocked
local rightConsumed=false
local nextAimSend=0
local sentAim,sentFire,sentReload
C.AimFire=false
C.AimReload=false
C.Aiming=false
C.AimHoldTime=0.22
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
    if C.InventoryOpen or C.Aiming then return end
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
    return IsValid(ply) and ply:Alive() and not gui.IsGameUIVisible() and not gui.IsConsoleVisible() and not IsValid(C.SpawnPanel) and not IsValid(C.ModelPanel)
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
    return C.CursorTrace(LocalPlayer(), gui.ScreenToVector(x, y),C.CameraOrigin), x, y
end

local function armed(ply)
    local wep=ply:GetActiveWeapon()
    -- Native weapons are immediately visible clientside; do not require a replicated
    -- inventory string to match on the exact frame RMB is pressed.
    return IsValid(wep) and wep:GetClass()~=C.EmptyWeapon
end

local function sendAim(force)
    local aim=C.Aiming==true
    local fire=aim and C.AimFire==true
    local reload=aim and C.AimReload==true
    local now=RealTime()
    if not force and aim==sentAim and fire==sentFire and reload==sentReload
        and (not aim or now<nextAimSend) then return end
    sentAim,sentFire,sentReload=aim,fire,reload
    nextAimSend=now+0.15
    net.Start("CrabmeatAimInput")
    net.WriteBool(aim)
    net.WriteBool(fire)
    net.WriteBool(reload)
    net.SendToServer()
end

local function setAim(on)
    if C.Aiming==on then return end
    C.Aiming=on
    C.AimFire=on and input.IsMouseDown(MOUSE_LEFT) or false
    C.AimReload=on and input.IsKeyDown(KEY_R) or false
    sendAim(true)
    if on then
        rightConsumed=true
        aimRestoreX,aimRestoreY=savedX,savedY
        gui.EnableScreenClicker(false)
        net.Start("CrabmeatStop")
        net.SendToServer()
    else
        if viewAngle then
            anchorYaw,targetYaw=viewAngle.y,viewAngle.y
            local ny=(aimRestoreY or 0.5)*2-1
            local nx=(aimRestoreX or 0.5)*2-1
            local gain=follow:GetFloat()
            lookYaw=-nx*12*gain
            anchorYaw=math.NormalizeAngle(viewAngle.y-lookYaw)
            targetYaw=anchorYaw
            local k=math.abs(ny)^1.55*gain
            local edgePitch=ny>=0 and 89 or -65
            anchorPitch=k<0.98 and math.Clamp((viewAngle.p-k*edgePitch)/(1-k),-65,89) or viewAngle.p
            lookPitch=viewAngle.p-anchorPitch
        end
        if active() then
            gui.EnableScreenClicker(true)
            input.SetCursorPos(math.floor((aimRestoreX or 0.5)*(ScrW()-1)),math.floor((aimRestoreY or 0.5)*(ScrH()-1)))
        end
    end
end

hook.Add("InputMouseApply","Crabmeat.AimMouse",function(cmd,x,y,ang)
    if not C.Aiming or not viewAngle then return end
    local sensitivity=GetConVar("sensitivity")
    local factor=0.022*(sensitivity and sensitivity:GetFloat() or 3)
    viewAngle=Angle(math.Clamp(viewAngle.p+y*factor,-89,89),
        math.NormalizeAngle(viewAngle.y-x*factor),0)
    cmd:SetViewAngles(viewAngle)
    return true
end)

hook.Add("Think", "Crabmeat.MouseInput", function()
    local enabled = active()
    local left, right = input.IsMouseDown(MOUSE_LEFT), input.IsMouseDown(MOUSE_RIGHT)
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() then
        if C.CursorActive then gui.EnableScreenClicker(false) end
        C.CursorActive = false
        if C.Aiming then setAim(false) end
        C.Aiming=false
        rightConsumed=false
        rightStart=nil
        aimBlocked=nil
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
            setAim(false)
            rightStart=nil
            rightConsumed=false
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
        rightStart=RealTime()
        rightConsumed=false
        aimBlocked=C.InventoryOpen
    end
    if right and rightStart and not aimBlocked and not C.Aiming
        and not C.InventoryOpen and armed(ply)
        and (RealTime()-rightStart>=C.AimHoldTime or left) then
        setAim(true)
    end
    if not right and lastRight then
        local held=rightStart and RealTime()-rightStart or 0
        if C.Aiming then setAim(false) end
        if rightStart and not rightConsumed and (held<C.AimHoldTime or aimBlocked) then
            C.SetInventory(not C.InventoryOpen)
        end
        rightStart=nil
        rightConsumed=false
        lastLeft,lastRight=left,right
        return
    end
    if C.Aiming then
        if not armed(ply) then
            setAim(false)
        else
            C.AimFire=left
            C.AimReload=input.IsKeyDown(KEY_R)
            sendAim(false)
        end
        lastLeft,lastRight=left,right
        return
    end
    if left and not lastLeft and not right then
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
                net.WriteVector(C.CameraOrigin or ply:EyePos())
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
    -- StartCommand supplies the attack buttons from the explicit aiming state.
    cmd:RemoveKey(bit.bor(IN_ATTACK2,IN_WALK))
    if not C.Aiming or not active() then cmd:RemoveKey(bit.bor(IN_ATTACK,IN_RELOAD)) end
end)

hook.Add("CalcView", "Crabmeat.FirstPerson", function(ply, pos, angles, fov)
    if not ply:Alive() or not viewAngle then return end
    local show = GetConVar("crabmeat_body")
    local origin=pos
    if show and show:GetBool() and C.BodyCameraOrigin then origin=C.BodyCameraOrigin(ply,pos,viewAngle) end
    -- The same head-relative camera is kept in aiming mode to avoid a body-clipping jump.
    C.CameraOrigin=origin
    return {origin = origin, angles = viewAngle, fov = fov, znear = 3, drawviewer = show and show:GetBool() or false}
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
