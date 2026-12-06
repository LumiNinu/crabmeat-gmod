local C=Crabmeat
util.AddNetworkString("CrabmeatModel")
local fallback="models/player/Group03/male_07.mdl"
function C.ApplyPlayerModel(ply)
    local model=ply.CrabmeatModel or ply:GetPData("crabmeat_model",fallback)
    local registered=false
    for _,path in pairs(player_manager.AllValidModels()) do if string.lower(path)==string.lower(model) then registered=true; break end end
    if not registered then model=fallback end
    if not util.IsValidModel(model) then model=fallback end
    ply:SetModel(model)
    if ply.SetupHands then ply:SetupHands() end
    -- Recalibrate on every model change and after the engine has rebuilt the skeleton.
    local function calibrate()
        if not IsValid(ply) or string.lower(ply:GetModel() or "")~=string.lower(model) then return end
        if ply.InvalidateBoneCache then ply:InvalidateBoneCache() end
        if ply.SetupBones then ply:SetupBones() end
        local height=C.ModelEyeHeight(ply)
        ply:SetNWFloat("CrabmeatEyeHeight",height)
        local offset=Vector(0,0,height)
        ply:SetViewOffset(offset)
        ply:SetViewOffsetDucked(Vector(0,0,math.min(height,28)))
        if ply.SetCurrentViewOffset then ply:SetCurrentViewOffset(offset) end
    end
    calibrate()
    timer.Simple(0.15,calibrate)
end
net.Receive("CrabmeatModel",function(_,ply)
    if not ply:Alive() or (ply.CrabmeatNextModel or 0)>CurTime() then return end
    ply.CrabmeatNextModel=CurTime()+0.5
    local name=net.ReadString()
    if #name>128 then return end
    local model=player_manager.AllValidModels()[name]
    if not model or not util.IsValidModel(model) then return end
    ply.CrabmeatModel=model
    ply:SetPData("crabmeat_model",model)
    C.ApplyPlayerModel(ply)
end)
