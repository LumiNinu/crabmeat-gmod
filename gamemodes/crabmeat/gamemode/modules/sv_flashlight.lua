-- Integrated from the user-supplied Better Flashlight (flashlight_anim.lua).
-- Raise/lower timing, delayed engine light, optional battery and damage flicker.
-- Scoped to Crabmeat; no autorun or Sandbox dependency.
local C=Crabmeat
local RAISE,ON_DELAY,OFF_DELAY,COOLDOWN=0.3,0.35,0.1,0.6
local batteryEnabled=CreateConVar("crabmeat_flashlight_battery","0",FCVAR_ARCHIVE)
local batteryTime=CreateConVar("crabmeat_flashlight_battery_time","90",FCVAR_ARCHIVE)
local rechargeTime=CreateConVar("crabmeat_flashlight_recharge_time","45",FCVAR_ARCHIVE)
local flickerEnabled=CreateConVar("crabmeat_flashlight_flicker","1",FCVAR_ARCHIVE)

-- Only the inventory controls the raised state. The engine's eye-origin light
-- stays off; the replicated beam flag drives the client projector at the lens.
local function forceLight(ply,on)
    ply:SetNWBool("CrabmeatLightBeam",on)
end

local function clearNative(ply)
    if not ply:FlashlightIsOn() then return end
    ply.CrabmeatLightBypass=true
    local ok,err=pcall(ply.Flashlight,ply,false)
    ply.CrabmeatLightBypass=nil
    if not ok then ErrorNoHalt("[Crabmeat flashlight] "..tostring(err).."\n") end
end

function C.ToggleFlashlight(ply,target)
    if not IsValid(ply) or not ply:Alive() then return false end
    if (ply.CrabmeatLightNext or 0)>CurTime() or ply.CrabmeatLightFlicker then return false end
    if target==nil then target=not ply:GetNWBool("CrabmeatLightRaised",false) end
    if target and ply:GetNWBool("CrabmeatCarryTwo",false) then C.Notice(ply,"Both hands are occupied"); return false end
    if target and not ply:CanUseFlashlight() then return false end
    if target and batteryEnabled:GetBool() and (ply.CrabmeatBattery or 1)<0.1 then C.Notice(ply,"Battery empty"); return false end
    ply.CrabmeatLightNext=CurTime()+COOLDOWN
    ply:SetNWBool("CrabmeatLightRaised",target)
    ply.CrabmeatLightToken=(ply.CrabmeatLightToken or 0)+1
    local token=ply.CrabmeatLightToken
    timer.Simple(target and ON_DELAY or OFF_DELAY,function()
        if not IsValid(ply) or not ply:Alive() or ply.CrabmeatLightToken~=token then return end
        if target and (not ply:CanUseFlashlight() or ply:GetNWBool("CrabmeatCarryTwo",false)) then
            ply:SetNWBool("CrabmeatLightRaised",false)
            return
        end
        forceLight(ply,target)
    end)
    return true
end

hook.Add("PlayerSwitchFlashlight","Crabmeat.AnimatedFlashlight",function(ply,on)
    if ply.CrabmeatLightBypass and not on then return true end
    return false
end)

local function reset(ply)
    ply.CrabmeatLightToken=(ply.CrabmeatLightToken or 0)+1
    ply.CrabmeatLightNext=0
    ply.CrabmeatLightFlicker=nil
    ply.CrabmeatBattery=1
    ply:SetNWBool("CrabmeatLightRaised",false)
    ply:SetNWFloat("CrabmeatLightBattery",batteryEnabled:GetBool() and 1 or -1)
    forceLight(ply,false)
    clearNative(ply)
end
hook.Add("PlayerSpawn","Crabmeat.ResetFlashlight",reset)
hook.Add("PostPlayerDeath","Crabmeat.ResetFlashlight",reset)

local function flicker(ply)
    if ply.CrabmeatLightFlicker or not ply:GetNWBool("CrabmeatLightBeam",false) then return end
    ply.CrabmeatLightFlicker=true
    local token=ply.CrabmeatLightToken
    local steps={{0,false},{0.08,true},{0.17,false},{0.32,true}}
    for i,step in ipairs(steps) do
        timer.Simple(step[1],function()
            if not IsValid(ply) or ply.CrabmeatLightToken~=token then return end
            if i==#steps then ply.CrabmeatLightFlicker=nil end
            if not ply:Alive() then return end
            if step[2] and (not ply:GetNWBool("CrabmeatLightRaised") or (batteryEnabled:GetBool() and (ply.CrabmeatBattery or 1)<=0)) then return end
            forceLight(ply,step[2])
        end)
    end
end
hook.Add("PlayerHurt","Crabmeat.FlashlightFlicker",function(ply,attacker,hp,damage)
    if flickerEnabled:GetBool() and hp>0 and damage>=5 and (ply.CrabmeatLightNext or 0)<CurTime() then flicker(ply) end
end)

timer.Create("Crabmeat.FlashlightBattery",0.25,0,function()
    for _,ply in ipairs(player.GetAll()) do
        if ply:Alive() then
            clearNative(ply)
            if not ply:CanUseFlashlight() and ply:GetNWBool("CrabmeatLightRaised",false) then
                ply.CrabmeatLightToken=(ply.CrabmeatLightToken or 0)+1
                ply.CrabmeatLightFlicker=nil
                ply:SetNWBool("CrabmeatLightRaised",false)
                forceLight(ply,false)
            end
            if batteryEnabled:GetBool() then
                local value=ply.CrabmeatBattery or 1
                if ply:GetNWBool("CrabmeatLightRaised") then
                    value=math.max(0,value-0.25/math.max(batteryTime:GetFloat(),1))
                    if value==0 then
                        ply.CrabmeatLightToken=(ply.CrabmeatLightToken or 0)+1
                        ply.CrabmeatLightFlicker=nil
                        ply:SetNWBool("CrabmeatLightRaised",false)
                        forceLight(ply,false)
                    elseif value<0.15 and math.random()<0.08 then flicker(ply) end
                else value=math.min(1,value+0.25/math.max(rechargeTime:GetFloat(),1)) end
                ply.CrabmeatBattery=value
                local rounded=math.floor(value*100+0.5)/100
                if ply:GetNWFloat("CrabmeatLightBattery",-1)~=rounded then ply:SetNWFloat("CrabmeatLightBattery",rounded) end
            elseif ply:GetNWFloat("CrabmeatLightBattery",-1)~=-1 then ply:SetNWFloat("CrabmeatLightBattery",-1) end
        end
    end
end)
