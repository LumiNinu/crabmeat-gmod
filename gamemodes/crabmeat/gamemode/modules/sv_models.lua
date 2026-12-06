local C=Crabmeat
util.AddNetworkString("CrabmeatModel")
local fallback="models/player/Group03/male_07.mdl"
function C.ApplyPlayerModel(ply)
    local model=ply.CrabmeatModel or fallback
    if not util.IsValidModel(model) then model=fallback end
    ply:SetModel(model)
    if ply.SetupHands then ply:SetupHands() end
end
net.Receive("CrabmeatModel",function(_,ply)
    if not ply:Alive() or (ply.CrabmeatNextModel or 0)>CurTime() then return end
    ply.CrabmeatNextModel=CurTime()+0.5
    local name=net.ReadString()
    if #name>128 then return end
    local model=player_manager.AllValidModels()[name]
    if not model or not util.IsValidModel(model) then return end
    ply.CrabmeatModel=model
    C.ApplyPlayerModel(ply)
end)
