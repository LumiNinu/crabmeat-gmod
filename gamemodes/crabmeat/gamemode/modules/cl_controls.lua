local C = Crabmeat
C.InventoryOpen = false
C.Inventory = {}
C.CursorActive = false
local viewAngle, lastLeft, lastRight
local rightStart, aimBlocked
local aimTurnPress=false
local aimDirection
local rightConsumed=false
local nextAimSend=0
local sentAim,sentFire,sentReload
C.AimFire=false
C.AimReload=false
C.Aiming=false
C.AimHoldTime=0.22
local savedX, savedY = 0.5, 0.5
local lastMoveID
local lastClickTime=-10
local motionLast,motionNext,lastJump,lastDrop=false,0,false,false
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
    anchorPitch = 0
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
    if not C.Aiming and ply:GetNW2Bool("CrabmeatMoving",false) and moveID~=lastMoveID then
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
    local vertical=math.Clamp((math.abs(ny)-0.16)/0.84,0,1)
    local pitchRange = ny >= 0 and 89 or 65
    local pitchOffset = (ny < 0 and -1 or 1) * vertical^1.8 * pitchRange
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
    lastClickTime=-10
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

local function sendAction(kind)
    net.Start("CrabmeatAction")
    net.WriteUInt(kind,2)
    net.SendToServer()
end
local function updateMotion(enabled)
    local crouch=enabled and not C.InventoryOpen and not C.Aiming and (input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)) or false
    C.CrouchHeld=crouch
    if crouch~=motionLast or (crouch and RealTime()>=motionNext) then
        motionLast=crouch
        motionNext=RealTime()+0.2
        net.Start("CrabmeatMotion"); net.WriteBool(crouch); net.SendToServer()
    end
    local jump=input.IsKeyDown(KEY_SPACE)
    local drop=input.IsKeyDown(KEY_G)
    if enabled and not C.InventoryOpen and not C.Aiming then
        if jump and not lastJump and not crouch then C.LocalJumpUntil=RealTime()+0.12; sendAction(0) end
        if drop and not lastDrop then sendAction(1) end
    end
    lastJump,lastDrop=jump,drop
end
local function armed(ply)
    local wep=ply:GetActiveWeapon()
    local selected=ply:GetNWString("CrabmeatEquipped","")
    return selected~="" and IsValid(wep) and wep:GetClass()==selected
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
    C.AimFire=false
    C.AimReload=false
    aimDirection=nil
    aimTurnPress=false
    if on then
        lastClickTime=-10
        rightConsumed=true
        net.Start("CrabmeatStop")
        net.SendToServer()
    end
    -- Keep screen clicker, cursor position, and camera angles unchanged.
    sendAim(true)
end
hook.Remove("InputMouseApply","Crabmeat.AimMouse")

local function updateAim(ply,x,y)
    local direction=C.GetTurnDirection(x)
    if direction~=0 then
        aimDirection=viewAngle and viewAngle:Forward()
    else
        local ray=gui.ScreenToVector(x,y)
        local origin=C.CameraOrigin or ply:EyePos()
        local trace=util.TraceLine({start=origin,endpos=origin+ray*8192,filter=ply,mask=MASK_SHOT})
        local delta=trace.HitPos-ply:GetShootPos()
        aimDirection=delta:LengthSqr()>1 and delta:GetNormalized() or ray
    end
end

hook.Add("Think", "Crabmeat.MouseInput", function()
    local enabled = active()
    updateMotion(enabled)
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
        lastClickTime=-10
        savedX, savedY = 0.5, 0.5
        lastLeft, lastRight = left, right
        return
    end
    if enabled ~= C.CursorActive then
        C.CursorActive = enabled
        gui.EnableScreenClicker(enabled)
        if not enabled then
            setAim(false)
            lastClickTime=-10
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
            local x,y=gui.MousePos()
            local direction=C.GetTurnDirection(x)
            if left and not lastLeft then
                aimTurnPress=direction~=0
                if aimTurnPress then turn(direction) end
            elseif not left then aimTurnPress=false end
            updateView(x,y)
            updateAim(ply,x,y)
            C.AimFire=left and not aimTurnPress and direction==0
            C.AimReload=input.IsKeyDown(KEY_R)
            savedX=math.Clamp(x/math.max(ScrW()-1,1),0,1)
            savedY=math.Clamp(y/math.max(ScrH()-1,1),0,1)
            sendAim(false)
        end
        lastLeft,lastRight=left,right
        return
    end
    if left and not lastLeft and not right then
        local x, y = gui.MousePos()
        if C.InventoryOpen then
            local slot = C.SlotAt and C.SlotAt(x, y)
            if C.FlashlightAt and C.FlashlightAt(x,y) then
                sendAction(2)
            elseif slot then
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
                lastClickTime=-10
                turn(direction)
            else
                net.Start("CrabmeatClick")
                net.WriteNormal(gui.ScreenToVector(x, y))
                net.WriteVector(C.CameraOrigin or ply:EyePos())
                local now=RealTime()
                local running=not input.IsKeyDown(KEY_SPACE) and now-lastClickTime<=0.48
                net.WriteBool(running)
                net.WriteBool(input.IsKeyDown(KEY_SPACE))
                net.SendToServer()
                lastClickTime=running and -10 or now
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
function C.GetViewAngle()
    return viewAngle
end
function C.GetAimDirection()
    return aimDirection
end

hook.Add("CreateMove", "Crabmeat.CameraCommand", function(cmd)
    if not viewAngle or not IsValid(LocalPlayer()) or not LocalPlayer():Alive() then return end
    local commandAngle=viewAngle
    if C.Aiming and aimDirection then
        commandAngle=aimDirection:Angle()
        commandAngle.p=math.Clamp(commandAngle.p,-89,89)
        commandAngle.r=0
    end
    cmd:SetViewAngles(commandAngle)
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
    local drawBody=show and show:GetBool() and (not C.ShouldRenderBody or C.ShouldRenderBody(ply,viewAngle))
    local nativeViewModel=C.UseNativeViewModel and C.UseNativeViewModel(ply,viewAngle) or false
    -- TPIK needs the engine's final CalcViewModelView transform (including
    -- SWEP offsets/bob). The PreDrawViewModel hook cancels the actual VM draw.
    local tpikSource=not nativeViewModel and C.TPIKAvailable and C.TPIKAvailable(ply) or false
    return {origin = origin, angles = viewAngle, fov = fov, znear = 2,
        drawviewer = drawBody or false, drawviewmodel = nativeViewModel or tpikSource}
end)

hook.Add("PlayerBindPress", "Crabmeat.BlockBinds", function(ply, bind)
    if not ply:Alive() then return end
    bind = string.lower(bind)
    if bind:find("impulse 100",1,true) or bind:find("+flashlight",1,true) then return true end
    if string.find(bind, "+menu", 1, true) then return true end
    if string.find(bind, "+attack", 1, true) or string.find(bind, "+use", 1, true)
        or string.find(bind, "invnext", 1, true) or string.find(bind, "invprev", 1, true)
        or string.find(bind, "slot", 1, true) then return true end
end)

-- Additional guards if sandbox-style menus are loaded by another addon.
hook.Add("SpawnMenuOpen", "Crabmeat.NoSpawnMenu", function() return false end)
hook.Add("ContextMenuOpen", "Crabmeat.NoContextMenu", function() return false end)
hook.Add("ShutDown", "Crabmeat.ReleaseCursor", function() gui.EnableScreenClicker(false) end)

hook.Add("PreDrawViewModel","Crabmeat.HideUnusedViewModel",function(vm,ply,wep)
    if ply~=LocalPlayer() then return end
    local selected=ply:GetNWString("CrabmeatEquipped","")
    if selected=="" or not IsValid(wep) or wep:GetClass()~=selected then return true end
    if C.UseNativeViewModel and not C.UseNativeViewModel(ply,viewAngle or ply:EyeAngles()) then return true end
end)

-- Native viewmodel fallback follows the actual camera, not a stale model bone.
-- Preserve the engine's local bob/offset and aiming direction.
hook.Add("CalcViewModelView","Crabmeat.CameraWeaponFallback",function(wep,vm,oldPos,oldAng,pos,ang)
    local ply=LocalPlayer()
    if not IsValid(ply) or not IsValid(wep) or not C.CameraOrigin or not viewAngle then return end

    -- Mirror the base gamemode's transform pipeline. hook.Add runs before the
    -- GM fallback, so the incoming pos/ang are not yet the final SWEP pose.
    local finalPos,finalAng=pos,ang
    local func=wep.GetViewModelPosition
    if func then
        local p,a=func(wep,finalPos*1,finalAng*1)
        finalPos,finalAng=p or finalPos,a or finalAng
    end
    func=wep.CalcViewModelView
    if func then
        local p,a=func(wep,vm,oldPos*1,oldAng*1,pos*1,ang*1)
        finalPos,finalAng=p or finalPos,a or finalAng
    end

    if C.TPIKAvailable and C.TPIKAvailable(ply) then
        if C.SetTPIKViewModelTransform then C.SetTPIKViewModelTransform(finalPos,finalAng) end
        return finalPos,finalAng
    end
    if not C.UseNativeViewModel or not C.UseNativeViewModel(ply,viewAngle) then return end
    if ply:GetNWString("CrabmeatEquipped","")~=wep:GetClass() then return end
    if not C.WeaponClasses[wep:GetClass()] then return end -- leave custom bases their own viewmodel transform
    local offset,rotation=WorldToLocal(finalPos,finalAng,oldPos,oldAng)
    local direction=C.Aiming and aimDirection and aimDirection:Angle() or viewAngle
    return LocalToWorld(offset,rotation,C.CameraOrigin,direction)
end)
